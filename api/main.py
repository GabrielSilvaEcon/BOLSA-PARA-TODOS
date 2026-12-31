"""Servidor do jogo (etapa 1 do plano de migração): o motor atual do TickerHunters exposto como API para o app novo (Flutter).

Nada de regra nova aqui: cada rota só chama os módulos puros que o app em Streamlit já usa (contas, banco, trader_battle, trader_qtd,
trader_dados, trader_carteira, trader_online_dados, jogos, perfis) e devolve JSON. Mesmo banco (Supabase), mesmas contas, mesmos testes.

Login: o app novo entra pelo Supabase Auth (e-mail ou Google, pelo plugin do Flutter) e manda o token dele em toda chamada,
`Authorization: Bearer <token>`. O servidor confirma o token com o próprio Supabase e liga o e-mail à conta do jogo (criada na 1ª vez).
Também aceita o token de sessão do app atual (`POST /auth/entrar`, e-mail e senha), enquanto os dois apps existem.

Rodar localmente:  uvicorn api.main:app --reload      ·  documentação interativa em /docs
Ainda não está aqui (próximas partes da etapa 1): login com Google, XP da partida (fica no progresso de estudo) e as telas de Aprender/Analisar.
"""
from __future__ import annotations

import functools
import hashlib
import inspect
import os
import random
import re
import sqlite3
import threading
import time
import uuid

from fastapi import BackgroundTasks, Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from starlette.middleware.body_limit import RequestBodyLimitMiddleware

import json
import banco
import protecao as PT
import retorno as RET
import sentinela as SEN
import travas
from paralelo import paralelo
import contas
import cyberguard as CG
import educacao as ED
import jogos as J
import jornada as JO
import nivel as NV
import passe as PA
from sem_email import membro_do_codigo, rota_do_cla
import tickercoins as TC
import anuncio_admob as AD                                 # registra o provedor de anúncios
import trader_battle as TB
import trader_carteira as TCA
import mercado_jogo as MJ
import trader_dados as TD
import trader_grafico as TG
import trader_online_dados as OL

CORPO_MAX = 256 * 1024                                     # o maior pedido do jogo tem poucos KB; o que passa disso é recusado antes de ser lido
# a lista técnica das rotas não é pública
app = FastAPI(title="TickerHunters · servidor do jogo", version="0.1.0", docs_url=None, redoc_url=None, openapi_url=None)


def _uma_por_vez(fn, fila_max: int = 30):
    """Todo pedido que MUDA algo na conta espera a vez dela: toques repetidos e pedidos forjados em paralelo não pagam em dobro nem apagam progresso."""
    @functools.wraps(fn)
    def g(*a, **k):
        with travas.de(f"conta|{(k.get('q') or a[0]).email}", fila_max):
            return fn(*a, **k)
    return g


class _Rota(APIRoute):
    def __init__(self, path, endpoint, **k):
        if set(k.get("methods") or ()) & {"POST", "PUT", "DELETE", "PATCH"} and "q" in inspect.signature(endpoint).parameters and not inspect.iscoroutinefunction(endpoint):
            endpoint = _uma_por_vez(endpoint, 8)              # pedido de fora: fila curta, o resto é recusado
        super().__init__(path, endpoint, **k)


app.router.route_class = _Rota


@app.exception_handler(travas.Ocupada)
async def _ocupada(request: Request, e: travas.Ocupada):
    return JSONResponse({"detail": "Um pedido de cada vez. Tente de novo."}, status_code=429, headers={"Retry-After": "2"})


@app.exception_handler(banco.ErroBanco)
async def _sem_banco(request: Request, e: banco.ErroBanco):
    """O banco não respondeu: o app entende como queda e tenta de novo, em vez de mostrar um erro sem sentido."""
    banco_erro = threading.Thread(target=banco.registrar_erro, args=("api.sem_banco", e), daemon=True)
    banco_erro.start()
    return JSONResponse({"detail": "O jogo está se reconectando. Tente de novo em instantes."}, status_code=503, headers={"Retry-After": "5"})


# só a versão web do jogo (GitHub Pages) e o computador de quem desenvolve chamam a API de dentro de um navegador; o app de celular não passa por esta regra
ORIGENS = [o.strip() for o in os.environ.get("BPT_API_ORIGENS", "https://gabrielsilvaecon.github.io").split(",") if o.strip()]
app.add_middleware(CORSMiddleware, allow_origins=ORIGENS, allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?",
                   allow_methods=["GET", "POST", "PUT", "DELETE"], allow_headers=["Authorization", "Content-Type"])
app.add_middleware(GZipMiddleware, minimum_size=1024)       # respostas comprimidas: a partida manda o gráfico a cada segundo (~5x menos dados no celular)

# ------------------------------------------------------------------ limite de tentativas (em memória, por IP): freia força bruta no login e inundação nas buscas
LIMITES = {"/auth/entrar": (10, 60.0), "/social/buscar": (40, 60.0), "/mercado/busca": (60, 60.0), "/trade/vivo": (12, 60.0), "/saude/vivo": (20, 60.0)}     # rota: (pedidos, janela em segundos)
_TENTATIVAS: dict[tuple[str, str], list[float]] = {}


def _ip(request) -> str:
    """IP do cliente atrás do Render: o que o proxy dele escreveu. O COMEÇO do X-Forwarded-For vem do próprio cliente e pode ser inventado; por isso
    vale o cabeçalho que o proxy sempre reescreve e, sem ele, o ÚLTIMO endereço da lista."""
    cf = request.headers.get("cf-connecting-ip", "").strip()
    xff = [x.strip() for x in request.headers.get("x-forwarded-for", "").split(",") if x.strip()]
    return (cf or (xff[-1] if xff else "") or (request.client.host if request.client else "?"))[:60]


# limite geral, bem acima do que o jogo usa (na partida são cerca de 60 consultas por minuto): só freia inundação e robô mal feito
GERAL_CONTA, GERAL_MUDAR, GERAL_SEM_CONTA = (600, 60.0), (240, 60.0), (120, 60.0)
GERAL_DESCONHECIDO = (300, 60.0)                          # acessos ainda não reconhecidos, por endereço: trocar de token a cada pedido não dribla o limite
_JANELAS: dict[str, tuple[float, int]] = {}


def excedeu_geral(chave: str, limite: tuple[int, float], agora: float | None = None) -> int:
    """Quantos pedidos passaram do limite nesta janela (0 = dentro). Contador fixo por janela: barato mesmo com muita gente."""
    t = time.time() if agora is None else agora
    ini, n = _JANELAS.get(chave, (t, 0))
    if t - ini >= limite[1]:
        ini, n = t, 0
    _JANELAS[chave] = (ini, n + 1)
    if len(_JANELAS) > 20000:
        for k in [k for k, v in list(_JANELAS.items()) if t - v[0] > 120]:
            _JANELAS.pop(k, None)
    return max(0, n + 1 - limite[0])


def _conhecido(cabecalho: str) -> bool:
    """Este acesso já foi reconhecido por este servidor: quem está jogando não sente o bloqueio do endereço (redes de celular dividem o mesmo)."""
    return time.time() - _RECONHECIDOS.get(cabecalho.removeprefix("Bearer ").strip(), 0) < 600


_RECONHECIDOS: dict[str, float] = {}                      # vale para os dois logins (Supabase e e-mail com senha)


def _endereco_bloqueado(request) -> int:
    """Só vale para entrar no jogo: as páginas públicas continuam abertas."""
    tok = request.headers.get("authorization", "")
    if request.method == "OPTIONS" or (not tok and request.url.path != "/auth/entrar"):
        return 0
    return 0 if tok and _conhecido(tok) else CG.bloqueado(_ip(request))


def _passou_do_geral(request) -> int:
    if request.method == "OPTIONS" or request.url.path.startswith(("/saude", "/anuncio/")):
        return 0
    tok = request.headers.get("authorization", "")
    if not tok:
        return excedeu_geral("ip|" + _ip(request), GERAL_SEM_CONTA)
    if not _conhecido(tok) and (e := excedeu_geral("novo|" + _ip(request), GERAL_DESCONHECIDO)):
        return e
    c = "tk|" + hashlib.sha256(tok.encode()).hexdigest()[:20]
    n = max(excedeu_geral(c, GERAL_CONTA), excedeu_geral(c + "|m", GERAL_MUDAR) if request.method != "GET" else 0)
    if n == SEN.LIMITES["inundacao"]:                          # muito além do limite: não é toque repetido
        threading.Thread(target=_anotar_inundacao, args=(tok, n), daemon=True).start()
    return n


def _anotar_inundacao(tok: str, n: int) -> None:
    try:
        conta = _conta_do_token(tok.removeprefix("Bearer ").strip())
        if conta:
            SEN.registrar(conta["email"], "inundacao", {"recusados_em_1_min": n})
    except Exception as e:
        banco.registrar_erro("api.inundacao", e)


def excedeu_limite(rota: str, ip: str, agora: float | None = None) -> bool:
    lim = LIMITES.get(rota)
    if not lim:
        return False
    n, janela = lim
    t = agora if agora is not None else time.time()
    fila = [x for x in _TENTATIVAS.get((rota, ip), []) if t - x < janela]
    if len(fila) >= n:
        _TENTATIVAS[(rota, ip)] = fila
        return True
    fila.append(t)
    _TENTATIVAS[(rota, ip)] = fila
    if len(_TENTATIVAS) > 5000:       # nunca cresce sem limite
        for k in [k for k, v in _TENTATIVAS.items() if not v or t - v[-1] > 600]:
            _TENTATIVAS.pop(k, None)
    return False


@app.middleware("http")
async def _limitar(request, call_next):
    if falta := _endereco_bloqueado(request):
        return JSONResponse({"detail": "Muitas tentativas desta rede. Espere alguns minutos e tente de novo."}, status_code=429, headers={"Retry-After": str(falta)})
    if _passou_do_geral(request) or (request.method != "OPTIONS" and request.url.path in LIMITES and excedeu_limite(request.url.path, _ip(request))):
        CG.anotar("excesso")
        return JSONResponse({"detail": "Muitas tentativas. Espere um minuto e tente de novo."}, status_code=429, headers={"Retry-After": "60"})
    return await call_next(request)


# A Carteira (ações e moedas de mercado) está desligada: nada do jogo mostra nem consulta preço de verdade. O T$ do jogador continua igual
# (prêmios, patrimônio e saldo de trade não passam por estas rotas).
CARTEIRA_LIGADA = False
_ROTAS_CARTEIRA = ("/carteira", "/mercado", "/noticias", "/cenario", "/home/cotacoes")


def rota_da_carteira(caminho: str) -> bool:
    return any(caminho == r or caminho.startswith(r + "/") for r in _ROTAS_CARTEIRA)


@app.middleware("http")
async def _carteira_desligada(request, call_next):
    if not CARTEIRA_LIGADA and request.method != "OPTIONS" and rota_da_carteira(request.url.path):
        from fastapi.responses import JSONResponse
        return JSONResponse({"detail": "A Carteira está desligada por enquanto."}, status_code=403)
    return await call_next(request)


CHAVE_SOLO = "tb_api|{h}|{pid}"          # partida solo guardada no banco (no Streamlit ela ficava só na sessão do navegador)


def _agora() -> float:
    return time.time()


# ------------------------------------------------------------------ quem está chamando
class Quem(BaseModel):
    conta: dict
    email: str
    token: str

    @property
    def ator(self) -> banco.Ator:
        return contas.ator_de(self.conta)


_CACHE_AUTH: dict[str, tuple[float, dict | None]] = {}
CACHE_AUTH_S = 60                       # o token do Supabase é conferido no máximo 1 vez por minuto (o app chama o servidor o tempo todo)


def _token_plausivel(tok: str, url: str, agora: float | None = None) -> bool:
    """Emissor, público, papel e validade do token, sem sair do servidor: o que nem parece nosso não chega a incomodar o Supabase.
    A ASSINATURA quem confere é o próprio Supabase, logo depois: ele também sabe se a pessoa saiu da conta, o que a assinatura sozinha não mostra."""
    import base64
    try:
        cab, corpo = (json.loads(base64.urlsafe_b64decode(p + "=" * (-len(p) % 4))) for p in tok.split(".")[:2])
        aud = corpo.get("aud")
        return (str(cab.get("alg", "none")).lower() != "none" and corpo.get("iss") == f"{url}/auth/v1" and "authenticated" in (aud if isinstance(aud, list) else [aud])
                and corpo.get("role") == "authenticated" and float(corpo.get("exp") or 0) > (time.time() if agora is None else agora) - 30)
    except Exception:
        return False


def _usuario_supabase(tok: str) -> dict | None:
    """Usuário do Supabase Auth dono deste token (o próprio Supabase confirma: token falso ou vencido = None). Login fora do ar NÃO é acesso inválido:
    levanta ErroBanco, o app entende como queda e a pessoa não é tirada do jogo."""
    sb = banco._supabase()
    if not sb:
        return None
    import requests
    url, key = sb
    if not _token_plausivel(tok, url):
        return None
    try:
        r = requests.get(f"{url}/auth/v1/user", headers={"apikey": key, "Authorization": f"Bearer {tok}"}, timeout=8)
    except Exception as e:
        raise banco.ErroBanco("login sem resposta") from e
    if r.status_code == 429 or r.status_code >= 500:
        raise banco.ErroBanco(f"login HTTP {r.status_code}")
    return r.json() if r.status_code == 200 else None


def _suspensa(email: str) -> dict | None:
    """A conta suspensa é reconhecida, mas `quem` só deixa ver o motivo, contestar, copiar os dados e excluir."""
    c = banco.sis_conta_por_email(email)
    return c if c and c["status"] == "suspensa" else None


_LOGIN_EM: dict[str, float] = {}        # token -> quando o login completo (que grava "último acesso" e a auditoria) foi feito
LOGIN_S = 3600


def _reconferir(tok: str, antes: dict) -> dict | None:
    """A conferência de cada minuto de quem já entrou: as mesmas perguntas do login (o Supabase ainda aceita o token? a conta segue ativa? o aparelho foi
    desconectado?), feitas juntas e sem gravar nada. Qualquer resposta diferente de "tudo igual" devolve None, e o login completo decide."""
    sid = SEN.sid_do_token(tok)
    par = paralelo({"u": lambda: _usuario_supabase(tok), "conta": lambda: banco.sis_conta_por_email(antes["email"]), "sessao": lambda: not sid or SEN.sessao(antes["email"], sid)})
    u, conta = par["u"].get() or {}, par["conta"].get()
    igual = (contas.seg.normalizar_email(u.get("email") or "") == antes["email"] and (u.get("email_confirmed_at") or u.get("confirmed_at"))
             and conta and conta["status"] == "ativa" and conta["email_verificado"] and par["sessao"].get())
    return conta if igual else None


def _conta_do_token(tok: str) -> dict | None:
    if tok.count(".") != 2:                                         # token de sessão do app atual (e-mail e senha)
        return contas.validar_sessao(tok)
    c = _CACHE_AUTH.get(tok)
    if c and time.time() - c[0] < CACHE_AUTH_S:
        return c[1]
    try:
        with travas.de("token|" + tok, 100, 10.0):                  # o app abre com vários pedidos juntos: um confere, os outros esperam a resposta dele
            c = _CACHE_AUTH.get(tok)
            return c[1] if c and time.time() - c[0] < CACHE_AUTH_S else _conferir_token(tok, c)
    except travas.Ocupada:
        return _conferir_token(tok, c)


def _conferir_token(tok: str, c: tuple[float, dict | None] | None) -> dict | None:
    conta = _reconferir(tok, c[1]) if c and c[1] and time.time() - _LOGIN_EM.get(tok, 0) < LOGIN_S else None
    if conta:
        _CACHE_AUTH[tok] = (time.time(), conta)
        return conta
    u = _usuario_supabase(tok)
    if u and u.get("email") and (u.get("email_confirmed_at") or u.get("confirmed_at")):       # só e-mail confirmado entra no jogo
        meta = u.get("user_metadata") or {}
        r = contas.login_google(u["email"], meta.get("full_name") or meta.get("name") or "")  # cria ou reativa a conta do jogo
        conta = r.dado if r.ok else _suspensa(u["email"])
        sid = SEN.sid_do_token(tok)
        if conta and sid and not SEN.sessao(conta["email"], sid):                             # a administração desconectou este aparelho: precisa entrar de novo
            conta = None
    if len(_CACHE_AUTH) > 5000:                                     # primeiro saem os recusados: uma enxurrada de tokens falsos não derruba quem está jogando
        for k in [k for k, v in list(_CACHE_AUTH.items()) if not v[1] or time.time() - v[0] > 600]:
            _CACHE_AUTH.pop(k, None)
            _LOGIN_EM.pop(k, None)
    _CACHE_AUTH[tok] = (time.time(), conta)
    if conta and conta["status"] == "ativa":
        _LOGIN_EM[tok] = time.time()
    return conta


def _membro_cod(clan_id: str, codigo: str) -> str:
    """O app conhece os outros membros só pelo código da conta (sem_email.py)."""
    e = membro_do_codigo(clan_id, codigo)
    if not e:
        raise HTTPException(400, "Esse jogador não está no clã.")
    return e


MSG_IDADE = "O TickerHunters é para quem tem 16 anos ou mais."
SEM_IDADE = ("/idade", "/comeco", "/conta", "/auth")      # o que uma conta com menos da idade mínima ainda usa: ver a resposta, copiar os dados, sair e excluir


MSG_SUSPENSA = "Sua conta está suspensa. Feche e abra o jogo para ver o motivo e contestar."
SUSPENSA_PODE = ("/compras/confirmar", "/conta", "/conta/situacao", "/conta/contestar", "/conta/dados", "/conta/excluir")


def quem(request: Request, authorization: str = Header(default="")) -> Quem:
    tok = authorization.removeprefix("Bearer ").strip()
    conta = _conta_do_token(tok) if tok else None
    if not conta:
        if tok:
            CG.entrada_ruim(_ip(request), tok)
        raise HTTPException(401, "Sessão inválida ou expirada: entre de novo.")
    if len(_RECONHECIDOS) > 20000:
        for k in [k for k, v in list(_RECONHECIDOS.items()) if time.time() - v > 600]:
            _RECONHECIDOS.pop(k, None)
    _RECONHECIDOS[tok] = time.time()
    if conta.get("status") == "suspensa" and request.url.path not in SUSPENSA_PODE:
        raise HTTPException(403, MSG_SUSPENSA)
    if not request.url.path.startswith(SEM_IDADE) and PT.faixa(conta["email"]) == "menor":
        raise HTTPException(403, MSG_IDADE)
    RET.visita(conta["email"])
    return Quem(conta={k: v for k, v in conta.items() if k != "senha_hash"}, email=conta["email"], token=tok)


def _erro(e: Exception, status: int = 400):
    """Devolve a mensagem das regras do jogo. Falha técnica não mostra detalhe de dentro do servidor: fica registrada e a pessoa lê um texto comum."""
    if type(e) is banco.ErroBanco:
        raise e
    if isinstance(e, (LookupError, TypeError, AttributeError, sqlite3.Error, json.JSONDecodeError)) or (isinstance(e, OSError) and not isinstance(e, PermissionError)):
        banco.registrar_erro("api.tecnico", e)
        raise HTTPException(status, "Algo não funcionou. Tente de novo.")
    raise HTTPException(status, str(e) or e.__class__.__name__)


# ------------------------------------------------------------------ básico
@app.get("/saude")
async def saude() -> dict:
    """Health check do Render: responde na hora e SEM tocar no banco. Antes ele consultava o banco: com o Supabase lento, passava dos 5 s do Render,
    o serviço era dado como falho e reiniciado no meio das partidas (o app via 'connection abort')."""
    return {"ok": True}


@app.get("/saude/banco")
def saude_banco() -> dict:
    ok, msg = banco.pronto()
    return {"ok": True, "banco": bool(ok)}      # o motivo do erro fica só no log do servidor (não revela detalhes internos)


@app.get("/saude/vivo")
def saude_vivo() -> dict:
    """Diagnóstico do mercado do jogo, sem login: só diz se ele responde (nada de preço nem do segredo)."""
    try:
        moeda = next(iter(MJ.MOEDAS))
        return {"ok": len(MJ.segundos(moeda, int(_agora()) - 90, int(_agora()))) == 90}
    except MJ.SemDados as e:
        return {"ok": False, "erro": str(e)}


class Entrar(BaseModel):
    email: str
    senha: str
    lembrar: bool = True


@app.post("/auth/entrar")
def entrar(d: Entrar, request: Request) -> dict:
    r = contas.entrar(d.email, d.senha, cliente=_ip(request), lembrar=d.lembrar)
    if not r.ok:
        CG.anotar("login_bloqueado" if r.msg == contas.MSG_BLOQUEIO else "login_falha")
        raise HTTPException(401, r.msg)
    c = r.dado["conta"]
    return {"token": r.dado["token"], "conta": {"id": c.get("id"), "email": c.get("email"), "nome": c.get("nome")}}


@app.post("/auth/sair")
def sair(q: Quem = Depends(quem)) -> dict:
    contas.encerrar_sessao(q.token, q.conta.get("id"))
    return {"ok": True}


def _ranking_da_casa(a, email: str) -> dict:
    """Posição da pessoa no ranking geral, com as mesmas regras da Home do Streamlit (ranking oficial ou parcial do dia).
    Só lê o banco; nunca derruba a Home (em caso de erro devolve posição vazia)."""
    vazio = {"pos": None, "total": None, "rotulo": None, "participa": False}
    if not CARTEIRA_LIGADA or email in contas.fora_do_ranking():
        return vazio
    try:
        import competicao as C
        import home_dados as HD
        import ranking_parcial as RP
        perfil = C.sanear_perfil(banco.comp_ordens_ler(a))
        cart = banco.comp_carteira_ler(a) or {}
        est = cart if cart.get("v") == 1 else None
        rk = banco.comp_publico_ler("comp_ranking") or {}
        participa = bool(perfil.get("aceite"))
        apelido = str(perfil.get("apelido") or "")
        listas, rotulo = RP.escolher(rk)
        geral = listas.get("geral") or []
        mr = (est or {}).get("rank") or {}
        n = mr.get("n")
        total = listas.get("geral_n") if rotulo else ((n.get("geral") if isinstance(n, dict) else n) or listas.get("geral_n"))
        if rotulo:
            r = HD.ranking_resumo(geral, total, None, apelido if participa else None, None, dia=rk.get("dia"), parcial=rotulo)
        else:
            r = HD.ranking_resumo(geral, total, mr.get("geral"), apelido if participa else None, None, dia=rk.get("dia"))
        eu = r.get("eu") or {}
        return {"pos": eu.get("pos"), "total": r.get("total"), "rotulo": rotulo, "participa": participa}
    except Exception as e:
        banco.registrar_erro("api.ranking_da_casa", e)
        return vazio


@app.get("/eu")
def eu(q: Quem = Depends(quem)) -> dict:
    """O que o cabeçalho e a Home mostram: conta, perfil de jogador, carteira (caixa e patrimônio) e o placar dos jogos."""
    with banco.pre_carregar_estados(q.email, _CHAVES_ESTADO_TELAS):       # as leituras de estado desta pessoa saem de UMA consulta
        return _eu(q)


# estados da pessoa que as telas iniciais leem (tudo na tabela monitor_estado): carteira (WG), perfil de jogador, placar, ordens/carteira da competição, troféus, equipados da Loja
_CHAVES_ESTADO_TELAS = ("comp_cart", "comp_ordens", "perfil_jogador", "jogos_placar", "trofeus", "tc_equipado", "conquistas_batalha")


def _eu(q: "Quem") -> dict:
    a = q.ator
    # leituras independentes entre si: saem juntas (o tempo é o da mais lenta, não a soma). O que depende de outra coisa continua em sequência.
    par = paralelo({"dados": lambda: banco.ler_dados(a, q.email), "moedas": lambda: TC.saldo(q.conta.get("id")),
                    "alertas": lambda: _alertas_nao_lidos(a), "cart": lambda: TCA.situacao(q.email)})
    try:
        perfil = banco.perfil_jogador_ler(a) or {}
    except Exception:
        perfil = {}
    try:
        cart = par["cart"].get()
    except Exception:
        cart = None
    try:
        placar = J.estatisticas(J.sanear(banco.jogos_placar_ler(a)))
    except Exception:
        placar = None
    # progresso de estudo (XP, nível, passe) e Ticker Coins: as mesmas regras do app atual, lidas do banco
    try:
        dados = par["dados"].get() or {}
        prog = ED.normalizar(dados.get("edu_progresso"))
        xp = int(JO.resumo(prog)["xp"])
        nivel = NV.estado(xp)
    except Exception:
        prog, xp, nivel = None, None, None
    try:
        moedas = par["moedas"].get()
    except Exception:
        moedas = None
    try:
        from datetime import datetime, timedelta, timezone
        hoje = (datetime.now(timezone.utc) - timedelta(hours=3)).date()          # horário de Brasília
        passe = PA.estado(JO._jor(prog)["xp_dia"], hoje) if prog is not None else None
    except Exception:
        passe = None
    ranking = _ranking_da_casa(a, q.email)
    try:                                                   # troféus do jogo em que está melhor (a cápsula do troféu no cabeçalho)
        import trofeus as TF
        td = _trof_doc(q.email)
        trofeus = max(td[j]["t"] for j in TF.JOGOS)
    except Exception:
        trofeus = None
    _presente_setup(q)
    return {"trofeus": trofeus, "conta": {"id": q.conta.get("id"), "email": q.email, "nome": q.conta.get("nome")},
            "perfil": {k: perfil.get(k) for k in ("nome", "usuario", "avatar", "bio", "personagem") if k in perfil}, "carteira": cart, "placar": placar,
            "xp": xp, "nivel": nivel, "moedas": moedas, "passe": passe, "ranking": ranking,
            "avatar_img": _avatar_img(None, perfil.get("personagem")), "alertas": par["alertas"].get()}


def _presente_setup(q: Quem) -> None:
    """Contas antigas recebem o brinde do setup básico ao abrir o app, uma vez só: as que já passaram do tutorial e as que existem há mais de 1 dia
    (inclui quem veio do app antigo e nunca fez o tutorial novo). Conta recém-criada espera o Baú Iniciante, para a revelação não se perder.
    Qualquer falha aqui é só registrada: nunca atrapalha a abertura do app."""
    try:
        import battle_dados as BD
        import seguranca as seg
        import setups_dados as SD
        criada = seg.de_iso(q.conta.get("criado_em"))
        antiga = bool(criada) and (seg.agora() - criada).total_seconds() > 86400
        if antiga or BD.ler_pessoa(banco, q.email).get("tutorial_concluido"):
            SD.presente_inicial(q.email)
    except Exception as e:
        banco.registrar_erro("api.setups_presente_eu", e)


def _alertas_nao_lidos(a):
    """Quantos alertas ainda não lidos (o número do sino). None se o banco não responder."""
    try:
        return banco.notif_contar(a, lida=False)
    except Exception:
        return None


def _avatar_img(avatar=None, personagem=None) -> str:
    """Imagem do avatar para o app: "pg:<json>" com o personagem criado (o app desenha). Os avatares antigos de bichos saíram do jogo:
    sem personagem, volta vazio e o app mostra o mascote. `avatar` fica só por compatibilidade das chamadas."""
    try:
        import json as _json
        import personagem as PG
        cfg = PG.normalizar(personagem)
        return "pg:" + _json.dumps(cfg, separators=(",", ":"), sort_keys=True) if cfg else ""
    except Exception:
        return ""


def _avatar_bot(nome) -> str:
    import personagem as PG
    return _avatar_img(None, PG.de_bot(str(nome or "Bot")))


@app.get("/planos")
def planos_tela(q: Quem = Depends(quem)) -> dict:
    """Plano da pessoa e o que cada plano libera no jogo. Não há compra no app ainda."""
    import planos as PL
    import planos_tela as PT
    try:
        assin = PL.assinatura_de(q.email, q.conta.get("papel"))
    except Exception:
        assin = {}
    try:
        import precificacao as PR
        precos = (PR.config() or {}).get("preco") or {}
    except Exception:
        precos = {}
    out = PT.montar(assin, precos=precos)
    out["pagamento"] = False
    return out


# ------------------------------------------------------------------ carteira (posições por ativo)
@app.get("/carteira/gestao")
def carteira_gestao(q: Quem = Depends(quem)) -> dict:
    """Gestão da carteira: distribuição por classe/setor/país/moeda/fator, concentração e pontos de atenção."""
    import gestao_app as GA
    c = carteira(q)
    try:
        return GA.montar(c["posicoes"], c.get("disponivel") or 0)
    except Exception as e:
        _erro(e)


@app.get("/carteira")
def carteira(q: Quem = Depends(quem)) -> dict:
    """Carteira da pessoa: a da competição (depois de começar) ou a do jogo (antes). Mesma regra da tela do Streamlit."""
    import ativos_jogo as A
    import carteira_unica as CU
    import competicao as C
    import wallet_game as WG
    try:
        perfil = C.sanear_perfil(banco.comp_ordens_ler(q.ator))
    except Exception:
        perfil = {}
    try:
        if perfil.get("aceite"):
            cart = banco.comp_carteira_ler(q.ator) or {}
            est = cart if cart.get("v") == 1 else C.novo_estado(perfil.get("entrada") or _agora_brt().date().isoformat())
        else:
            est = WG.sincronizar(q.email)
    except Exception as e:
        _erro(e)
    r = CU.resumo(est)
    posicoes = [{"id": x["id"], "nome": A.rotulo(x["id"]), "classe": x.get("classe"), "qtd": x["qtd"], "pm": x["pm"],
                 "preco": x["preco"], "valor": x["valor"], "pct": x["pct"], "lucro_nao_realizado": x["lucro_nao_realizado"],
                "logo": _logo_ativo(x["id"])}
                for x in r["posicoes"]]
    return {"disponivel": r["disponivel"], "investido": r["investido"], "valor_atual": r["valor_atual"],
            "nao_realizado": r["nao_realizado"], "patrimonio": r["patrimonio"], "posicoes": posicoes,
            "rent_nao_realizada": r["rent_nao_realizada"], "comecou": bool(perfil.get("aceite")), "apelido": perfil.get("apelido") or "",
            "ranking": _ranking_da_casa(q.ator, q.email).get("pos"), "moedas": _moedas_seguro(q),
            "serie": _serie_patrimonio(est), "var_dia": _var_dia(est), "missao": _missao_ativa_seguro(q),
            **_carteira_periodos(est, q)}


def _carteira_periodos(est: dict, q: "Quem") -> dict:
    """Retorno da semana e total (em %), queda máxima (em %, negativa) e o saldo T$ do Trade, para a tela da Carteira. Cada um some se não houver dado."""
    out: dict = {}
    try:
        import competicao as C
        if isinstance(est, dict) and est.get("v") == 1 and est.get("hist"):
            hoje = _agora_brt().date()
            r = C.retorno_periodo(est, C.inicio_semana(hoje))
            t = C.retorno_total(est)
            out["var_semana"] = None if r is None else round(r * 100, 2)
            out["retorno_total"] = None if t is None else round(t * 100, 2)
            out["queda_maxima"] = round(C.queda_maxima(est) * 100, 2)
    except Exception:
        pass
    try:                                                   # temporada = o mês, com a mesma lista da aba Ranking
        import competicao as C
        import ranking_parcial as RP
        ap = str(C.sanear_perfil(banco.comp_ordens_ler(q.ator)).get("apelido") or "")
        mes = RP.escolher(banco.comp_publico_ler("comp_ranking") or {})[0].get("mes") or []
        eu = next((x for x in mes if ap and x.get("apelido") == ap), None)
        if eu:
            out["temporada"] = {"pos": eu["pos"], "ret": round(float(eu.get("ret") or 0) * 100, 2)}
    except Exception:
        pass
    try:
        out["saldo_trade"] = TCA.saldo_trade(q.email)
    except Exception:
        out["saldo_trade"] = None
    return out


def _logo_ativo(tk: str):
    """Logo do ativo na pasta de logos do app: 'setores/x.webp' (ação) ou 'cripto/x.webp'. None se não houver."""
    try:
        import setores as SE
        u = SE.icone_ativo(tk)
        return u.split("app/static/", 1)[1] if u and "app/static/" in u else None
    except Exception:
        return None


def _serie_patrimonio(est: dict) -> list[dict]:
    """Patrimônio de cada fechamento (sem aportes) + o de agora. Mesma conta do gráfico do Streamlit."""
    import competicao as C
    try:
        pat_liq = C.patrimonio(est) - C.aportes(est)
        pts = []
        for x in est.get("hist") or []:
            try:
                pts.append({"d": str(x["d"])[:10], "v": round(float(C._liq(x)), 2)})
            except Exception:
                continue
        if pts:
            pts.append({"d": _agora_brt().date().isoformat(), "v": round(float(pat_liq), 2)})
        return pts[-90:]
    except Exception:
        return []


def _var_dia(est: dict):
    """Variação % desde o último fechamento (o mesmo critério do cartão do Streamlit)."""
    s = _serie_patrimonio(est)
    if len(s) < 2 or not s[-2]["v"] or s[-2]["v"] <= 0:
        return None
    return round((s[-1]["v"] / s[-2]["v"] - 1) * 100, 2)


def _missao_ativa_seguro(q: "Quem"):
    """Primeira missão ainda não feita (diária, semanal ou especial), como no Streamlit. Sem efeito colateral de XP aqui."""
    try:
        import wallet_game as W
        res = W.avaliar(q.email, q.conta.get("id"), registrar_visita=False)
    except Exception:
        return None
    ms = res.get("missoes") or []
    for per in ("dia", "semana", "especial"):
        for m in ms:
            if m.get("periodo") == per and not m.get("feita"):
                return {"nome": m.get("nome"), "progresso": m.get("progresso") or 0, "meta": m.get("meta") or 1,
                        "recompensa": m.get("recompensa") or {}}
    return None


def _moedas_seguro(q: "Quem"):
    try:
        return TC.saldo(q.conta.get("id"))
    except Exception:
        return None


class ComecarIn(BaseModel):
    apelido: str
    aceito: bool = False


class OrdemIn(BaseModel):
    ativo: str
    qtd: float
    lado: str = "C"                     # "C" compra · "V" venda


def _agora_brt():
    from datetime import datetime, timedelta, timezone
    return datetime.now(timezone(timedelta(hours=-3))).replace(tzinfo=None)


@app.post("/carteira/comecar")
def carteira_comecar(body: ComecarIn, q: Quem = Depends(quem)) -> dict:
    """Entra na competição da carteira: escolhe o apelido público e confirma o regulamento (mesma regra do app antigo)."""
    import competicao as C
    a = q.ator
    perfil = C.sanear_perfil(banco.comp_ordens_ler(a))
    if perfil.get("aceite"):
        return {"ok": True, "apelido": perfil.get("apelido") or ""}
    if not body.aceito:
        raise HTTPException(400, "Marque a confirmação para participar.")
    ok, msg = C.apelido_valido(body.apelido)
    if not ok:
        raise HTTPException(400, msg)
    if not banco.comp_apelido_livre(a, C.chave_apelido(body.apelido)):
        raise HTTPException(400, "Esse apelido já está em uso. Escolha outro.")
    novo = {"apelido": body.apelido.strip(), "aceite": True, "entrada": _agora_brt().date().isoformat(), "drip": False, "pend": []}
    banco.comp_ordens_gravar(a, C.sanear_perfil(novo))
    return {"ok": True, "apelido": novo["apelido"]}


def _id_ativo(codigo: str) -> str:
    """Código digitado (ou vindo do Mercado) no id da carteira: 'btc' vira 'CRIPTO:BTC'; os demais ficam como estão."""
    import ativos_jogo as A
    import mercado_api as MA
    tk = str(codigo or "").upper().strip()
    return A.id_cripto(tk) if tk in A.CRIPTOS or tk in {c[2] for c in MA.CRIPTOS} else tk


@app.get("/carteira/preco")
def carteira_preco(ativo: str, q: Quem = Depends(quem)) -> dict:
    """Cotação atual de um ativo (B3, EUA e cripto). Fundos de investimento ainda não têm preço ao vivo aqui."""
    import ativos_jogo as A
    import cotacoes_jogo as CJ
    tk = _id_ativo(ativo)
    if not A.valido(tk):
        raise HTTPException(400, "Ativo não encontrado no jogo.")
    px = CJ.preco_agora(tk)
    if not px:
        raise HTTPException(400, "Sem cotação ao vivo para esse ativo agora.")
    return {"ativo": tk, "rotulo": A.rotulo(tk), "px": px}


@app.post("/carteira/ordem")
def carteira_ordem(body: OrdemIn, q: Quem = Depends(quem)) -> dict:
    """Compra ou venda na hora, ao preço atual. Mesmas regras do motor do jogo (caixa, limite de concentração e limite diário)."""
    import ativos_jogo as A
    import competicao as C
    import cotacoes_jogo as CJ
    import planos as PL
    a = q.ator
    perfil = C.sanear_perfil(banco.comp_ordens_ler(a))
    if not perfil.get("aceite"):
        raise HTTPException(400, "Comece a sua carteira primeiro.")
    lado = {"C": "C", "COMPRAR": "C", "V": "V", "VENDER": "V"}.get(str(body.lado or "").upper().strip())
    if not lado:
        raise HTTPException(400, "Escolha compra ou venda.")
    tk = _id_ativo(body.ativo)
    if not A.valido(tk):
        raise HTTPException(400, "Ativo não encontrado no jogo.")
    qtd = A.norm_qtd(tk, body.qtd)
    if not A.qtd_valida(tk, qtd):
        raise HTTPException(400, f"Quantidade inválida para {A.rotulo(tk)}. Esse tipo de ativo aceita múltiplos de {A.texto_qtd(tk, A.passo(tk))}.")
    liberado, info = PL.usar("comp_ordens_dia", email=q.email, papel=None)
    if not liberado:
        raise HTTPException(429, (info or {}).get("mensagem") or "Limite diário de ordens atingido.")
    px = CJ.preco_agora(tk)
    if not px:
        raise HTTPException(400, "Sem cotação ao vivo para esse ativo agora. Tente de novo em instantes.")
    agora = _agora_brt()
    atual = banco.comp_carteira_ler(a) or {}
    base = atual if atual.get("v") == 1 else C.novo_estado(perfil.get("entrada") or agora.date().isoformat())
    ok, msg, novo = C.executar_agora(base, perfil.get("pend") or [], lado, tk, qtd, px, agora)
    if not ok:
        raise HTTPException(400, msg)
    banco.comp_carteira_gravar(a, novo)
    verbo = "Compra" if lado == "C" else "Venda"
    return {"ok": True, "msg": f"{verbo} executada: {A.texto_qtd(tk, qtd)} × {A.rotulo(tk)} a R$ {px:,.2f}.".replace(",", "X").replace(".", ",").replace("X", "."),
            "px": px, "caixa": float(novo.get("caixa", 0))}


# ------------------------------------------------------------------ alertas (o sino do cabeçalho)
class LidasIn(BaseModel):
    ids: list[str] = []


@app.get("/alertas")
def alertas(q: Quem = Depends(quem)) -> dict:
    """Últimos alertas da pessoa (os mesmos da tela Alertas do app antigo), do mais novo para o mais antigo."""
    try:
        itens = _sem_repetidos(banco.notif_listar(q.ator, limite=50))
    except Exception as e:
        _erro(e)
    return {"itens": [_alerta_item(n) for n in itens]}


def _sem_repetidos(itens: list[dict]) -> list[dict]:
    """Só o aviso mais novo de cada regra (a lista vem do mais novo para o mais antigo). Limpa a caixa de quem já tinha repetidos de antes."""
    vistos, out = set(), []
    for n in itens:
        r = n.get("regra_id") or ""
        if r and r in vistos:
            continue
        vistos.add(r)
        out.append(n)
    return out


def _alerta_item(n: dict) -> dict:
    g = (n.get("dados") or {}).get("grafico")                 # aviso de linha do Gráfico: tocar nele abre o gráfico do ativo
    return {"id": n.get("id"), "titulo": n.get("titulo") or "", "texto": n.get("texto") or "", "quando": str(n.get("quando") or ""),
            "lida": bool(n.get("lida")), "importancia": n.get("importancia") or "", "ativo": n.get("ativo") or "", "pagina": n.get("pagina") or "", **({"grafico": g} if g else {})}


@app.post("/alertas/lidas")
def alertas_lidas(body: LidasIn, q: Quem = Depends(quem)) -> dict:
    """Marca os alertas como lidos (zera o número do sino para eles)."""
    try:
        n = banco.notif_marcar(q.ator, body.ids, True) if body.ids else 0
    except Exception as e:
        _erro(e)
    return {"ok": True, "marcados": n}


# ------------------------------------------------------------------ Mensagens (o sino): conversas entre amigos, avisos do clã e alertas
class MsgEnviar(BaseModel):
    para: str
    texto: str
    chave: str


class MsgDenuncia(BaseModel):
    motivo: str
    texto: str = ""


class AvisoCla(BaseModel):
    texto: str
    chave: str


def _msg(fn, *a):
    import mensagens as M
    try:
        return fn(*a)
    except M.ErroMensagem as e:
        _erro(e)


def _mensagens_nao_lidas(q) -> int | None:
    """Mensagens não lidas + avisos do clã não vistos (entra no número do sino). None se o banco não responder (ex.: migração 007 ainda não aplicada)."""
    try:
        import mensagens as M
        return M.nao_lidas(q.email)
    except Exception:
        return None


@app.get("/mensagens")
def mensagens_caixa(q: Quem = Depends(quem)) -> dict:
    """Caixa de Mensagens: conversas com amigos, avisos do meu clã e os alertas do sistema (os mesmos de /alertas)."""
    import mensagens as M
    par = paralelo({"cx": lambda: _msg(M.caixa, q.email), "sistema": lambda: banco.notif_listar(q.ator, limite=50)})
    cx = par["cx"].get()
    for c in cx["conversas"]:
        c["avatar_img"] = _avatar_img(None, c.pop("personagem", None))
    try:
        cx["sistema"] = [_alerta_item(n) for n in _sem_repetidos(par["sistema"].get())]
    except Exception:
        cx["sistema"] = []
    return cx


@app.get("/mensagens/contagem")
def mensagens_contagem(q: Quem = Depends(quem)) -> dict:
    """Número do sino que vem das Mensagens (o app soma com os alertas do /eu). Rota à parte para o /eu continuar leve; o app pede as duas juntas."""
    return {"n": _mensagens_nao_lidas(q)}


@app.get("/mensagens/conversa/{h}")
def mensagens_conversa(h: str, antes: str | None = None, q: Quem = Depends(quem)) -> dict:
    import mensagens as M
    return _msg(M.conversa, q.email, h, antes)


@app.post("/mensagens/enviar")
def mensagens_enviar(b: MsgEnviar, q: Quem = Depends(quem)) -> dict:
    import mensagens as M
    return _msg(M.enviar, q.email, b.para, b.texto, b.chave)


@app.post("/mensagens/avisos/vistos")
def mensagens_avisos_vistos(q: Quem = Depends(quem)) -> dict:
    import mensagens as M
    _msg(M.avisos_vistos, q.email)
    return {"ok": True}


class MsgDispensar(BaseModel):
    tipo: str          # conversa | aviso | sistema
    id: str


class ComecoFeito(BaseModel):
    feito: str


def _comeco_doc(q: Quem) -> tuple[dict, dict | None]:
    """(etapa da conta nova, personagem salvo). Quem já tem avatar ou já jogou não passa pelo começo."""
    import comeco as CO
    import perfis as PF
    import personagem as PG
    doc = banco.sis_estado_ler(q.email, "comeco")
    pg = PG.normalizar(PF.sanear(banco.perfil_jogador_ler(q.ator)).get("personagem"))
    veterano = pg is not None or (not doc and any(str(k).startswith("trader:") for k in TCA._estado_trade(q.email)["feitos"]))
    return CO.sanear(doc, veterano), pg


@app.get("/comeco")
def comeco_ler(q: Quem = Depends(quem)) -> dict:
    """Em que etapa do começo de jogo a conta está (partida 1, cofre, avatar, mesa, partida 2 ou fim) e o que vem no cofre."""
    import comeco as CO
    with banco.pre_carregar_estados(q.email, ("comeco", "perfil_jogador", "saldo_trade", "idade")):
        return CO.tela(_comeco_doc(q)[0]) | {"tc": int(TC.config()["inicio"])} | _idade(q)


def _idade(q: Quem) -> dict:
    import idade as ID
    return ID.situacao(banco.sis_estado_ler(q.email, "idade"), _agora_brt().date())


class Nascimento(BaseModel):
    dia: int
    mes: int
    ano: int


@app.post("/idade")
def idade_responder(b: Nascimento, q: Quem = Depends(quem)) -> dict:
    """A pergunta de idade (uma vez por conta). A data não é guardada, só o resultado."""
    import idade as ID
    doc, hoje = banco.sis_estado_ler(q.email, "idade"), _agora_brt().date()
    try:
        novo = ID.responder(doc, b.dia, b.mes, b.ano, hoje)
    except ValueError as e:
        raise HTTPException(400, str(e))
    if novo != doc:
        banco.sis_estado_gravar(q.email, "idade", novo)
        PT.esquecer(q.email)
    return ID.situacao(novo, hoje)


class SinalLoja(BaseModel):
    ate: int | None = Field(None, ge=0, le=120)


@app.post("/idade/loja")
def idade_da_loja(b: SinalLoja, q: Quem = Depends(quem)) -> dict:
    """A faixa de idade que a Google Play informou ao app (Play Age Signals). Só aperta a proteção."""
    import idade as ID
    doc, hoje = banco.sis_estado_ler(q.email, "idade"), _agora_brt().date()
    novo = ID.sinal_da_loja(doc, b.ate, hoje)
    if (novo.get("loja") or {}).get("ate") != ((doc or {}).get("loja") or {}).get("ate"):
        banco.sis_estado_gravar(q.email, "idade", novo)
        PT.esquecer(q.email)
    return ID.situacao(novo, hoje)


# ------------------------------------------------------------------ proteção dos 16 aos 17 anos e Área do Responsável (protecao.py)
class PinResp(BaseModel):
    pin: str


class SalvarResp(PinResp):
    lib: dict[str, bool]
    limite_min: int


class TrocarPin(PinResp):
    novo: str


def _resp(fn, *a):
    try:
        return fn(*a)
    except PT.ErroProtecao as e:
        _erro(e)


def _exigir_tempo(q: Quem) -> None:
    """Limite diário posto pelo responsável: não começa partida nova (a que já está em andamento termina)."""
    if PT.tempo_acabou(q.email):
        raise HTTPException(403, PT.MSG_TEMPO)


@app.get("/responsavel")
def responsavel(q: Quem = Depends(quem)) -> dict:
    """A situação da conta: protegida ou não, se há supervisão ativa e o que está ligado (a própria pessoa sempre pode ver)."""
    return PT.resumo(q.email)


@app.post("/responsavel/criar")
def responsavel_criar(b: PinResp, q: Quem = Depends(quem)) -> dict:
    return _resp(PT.criar, q.email, b.pin)


@app.post("/responsavel/entrar")
def responsavel_entrar(b: PinResp, q: Quem = Depends(quem)) -> dict:
    return _resp(PT.painel, q.email, b.pin)


@app.post("/responsavel/salvar")
def responsavel_salvar(b: SalvarResp, q: Quem = Depends(quem)) -> dict:
    return _resp(PT.salvar, q.email, b.pin, b.lib, b.limite_min)


@app.post("/responsavel/pin")
def responsavel_pin(b: TrocarPin, q: Quem = Depends(quem)) -> dict:
    _resp(PT.trocar_pin, q.email, b.pin, b.novo)
    return {"ok": True}


@app.post("/uso")
def uso_bater(q: Quem = Depends(quem)) -> dict:
    """O app está aberto (a cada 5 min, só em conta protegida): soma o tempo do dia."""
    return PT.bater(q.email)


@app.post("/comeco")
def comeco_feito(b: ComecoFeito, q: Quem = Depends(quem)) -> dict:
    """Conclui a etapa atual. O avatar e a mesa são conferidos aqui; a partida de treino roda no aparelho e não vale nada além de seguir em frente."""
    import comeco as CO
    import setups as SU
    import setups_dados as SD
    if _idade(q)["idade"] == "menor":
        raise HTTPException(403, MSG_IDADE)
    doc, pg = _comeco_doc(q)
    if doc["etapa"] == b.feito == "avatar" and pg is None:
        raise HTTPException(409, "Crie o seu avatar para continuar.")
    if doc["etapa"] == b.feito == "mesa" and len(SD.ler(q.email)["equipados"]) < SU.MAX_EQUIPADOS:
        raise HTTPException(409, "Coloque os 3 setups na sua mesa para continuar.")
    try:
        novo = CO.concluir(doc, b.feito, _agora_brt().isoformat(timespec="seconds"))
    except ValueError as e:
        raise HTTPException(409, str(e))
    if b.feito == "cofre":                                 # o TC do cofre de boas-vindas (repetir o pedido não paga de novo)
        TC.boas_vindas(q.conta.get("id"))
    if novo != doc:
        banco.sis_estado_gravar(q.email, "comeco", novo)
    return CO.tela(novo) | {"tc": int(TC.config()["inicio"])} | _idade(q)


RECORDES_CHAVES = ("lucro_partida", "seq_mesa", "seq_aprender", "patrimonio")


class RecordesEnvio(BaseModel):
    valores: dict[str, float]


def _recordes_juntar(guardado: dict, novos: dict) -> dict:
    """Fica o maior de cada recorde conhecido; ignora chaves estranhas e valores fora do razoável."""
    r = {k: float(v) for k, v in (guardado or {}).items() if k in RECORDES_CHAVES and isinstance(v, (int, float))}
    for k, v in (novos or {}).items():
        if k in RECORDES_CHAVES and isinstance(v, (int, float)) and 0 <= v < 1e12 and v > r.get(k, -1):
            r[k] = float(v)
    return r


@app.get("/recordes")
def recordes_ler(q: Quem = Depends(quem)) -> dict:
    """Recordes pessoais do jogador (guardados na conta: não se perdem ao trocar de celular)."""
    return {"valores": _recordes_juntar(banco.sis_estado_ler(q.email, "recordes"), {})}


@app.post("/recordes")
def recordes_gravar(b: RecordesEnvio, q: Quem = Depends(quem)) -> dict:
    """Junta os recordes do aparelho com os da conta (fica sempre o maior) e devolve o resultado."""
    r = _recordes_juntar(banco.sis_estado_ler(q.email, "recordes"), b.valores)
    banco.sis_estado_gravar(q.email, "recordes", r)
    return {"valores": r}


@app.post("/mensagens/dispensar")
def mensagens_dispensar(b: MsgDispensar, q: Quem = Depends(quem)) -> dict:
    """Arrastou para o lado: marca como lida e tira da caixa (não volta, a não ser conversa com mensagem nova)."""
    if b.tipo == "sistema":
        try:
            banco.notif_marcar(q.ator, [b.id], True)
            banco.notif_arquivar(q.ator, [b.id], True)
        except Exception as e:
            _erro(e)
        return {"ok": True}
    import mensagens as M
    _msg(M.dispensar, q.email, b.tipo, b.id)
    return {"ok": True}


@app.post("/mensagens/{mid}/denunciar")
def mensagens_denunciar(mid: str, d: MsgDenuncia, q: Quem = Depends(quem)) -> dict:
    """Denuncia uma mensagem (só quem a recebeu). O texto dela vai junto, copiado do banco. Mesma fila das denúncias de perfil."""
    import mensagens as M
    m = _msg(M.recebida, q.email, mid)
    ok = _social_erro(banco.denunciar, q.ator, m["de_h"], d.motivo, d.texto, m["texto"], "conversa", m["id"])
    return {"ok": True, "msg": _msg_denuncia(d.motivo) if ok else "Você já denunciou esta mensagem."}


def _msg_denuncia(motivo: str) -> str:
    import amigos as AM
    if motivo in AM.GRAVES:
        return "Denúncia enviada. Você também pode bloquear o jogador no perfil dele. Se estiver com medo, conte a um adulto de confiança."
    return "Denúncia enviada. Obrigado por avisar."


@app.post("/clas/{clan_id}/aviso")
@rota_do_cla
def clas_aviso(clan_id: str, b: AvisoCla, q: Quem = Depends(quem)) -> dict:
    """Aviso para o clã todo: só o líder. Chega na caixa de Mensagens de cada membro."""
    import mensagens as M
    return _msg(M.avisar_cla, clan_id, q.email, b.texto, b.chave)


# ------------------------------------------------------------------ Central de Jogos (o que o "Jogar agora" abre)
@app.get("/jogos/central")
def jogos_central(q: Quem = Depends(quem)) -> dict:
    """Números da Central de Jogos, com as mesmas regras do app antigo (jogos_app.pagina_central):
    vitórias e partidas (placar dos dois jogos), melhor posição nos rankings, sequência de estudo e o desafio da semana."""
    a = q.ator
    try:
        es = J.estatisticas(J.sanear(banco.jogos_placar_ler(a)))
    except Exception:
        es = {}
    pos = []
    try:
        linhas = _rk_todos(J.CH_PLACAR)
        for jogo in (J.TRADE, J.TICKER):
            rk = J.montar_ranking(jogo, linhas, q.email)
            if rk and rk.get("eu"):
                pos.append((int(rk["eu"]["pos"]), J.NOME[jogo].split()[0]))
    except Exception:
        pass
    melhor = min(pos) if pos else None
    ofensiva, desafio = 0, None
    try:
        dados = banco.ler_dados(a, q.email) or {}
        prog = ED.normalizar(dados.get("edu_progresso"))
        ofensiva = int(JO.resumo(prog).get("ofensiva") or 0)
        import jogar as JG
        d = JG.desafio_semana(prog)
        desafio = {k: d.get(k) for k in ("titulo", "texto", "atual", "alvo", "ok", "pontos")}
    except Exception:
        pass
    return {"vitorias": int(es.get("vitorias") or 0), "partidas": int(es.get("partidas") or 0),
            "melhor": {"pos": melhor[0], "jogo": melhor[1]} if melhor else None, "ofensiva": ofensiva, "desafio": desafio}


# ------------------------------------------------------------------ tela inicial do Trade Battle
@app.get("/trade/central")
def trade_central(q: Quem = Depends(quem)) -> dict:
    """O que a tela inicial do Trade Battle mostra (trader_battle_app._central): as durações,
    a sala em andamento da pessoa e a faixa do ranking do jogo."""
    corridas = []
    for f in TB.CORRIDAS_ABERTAS:
        sp = TB.CORRIDAS[f]
        corridas.append({"id": f, "rotulo": TB.ROTULO_CORRIDA[f], "grafico": TB.TIMEFRAMES[sp["tf"]]["nome"],
                         "minutos": round((TB.T_ANALISE_S + sp["n_replay"] * TB.SEG_POR_CANDLE) / 60), "reais": 1})      # "reais" > 0 abre a duração nos apps antigos
    try:
        ativa = OL.partida_ativa(q.email, _agora())
        if ativa and (((OL._row(ativa) or {}).get("dados") or {}).get("sala") or {}).get("publica") and not ((OL._row(ativa) or {}).get("dados") or {}).get("p"):
            OL.sair_da_busca(q.email)                      # uma busca de adversário que ficou para trás (app fechado) não é uma sala para voltar: cancela
            ativa = None
    except Exception:
        ativa = None
    ranking = None
    try:
        rk = J.montar_ranking(J.TRADE, _rk_todos(J.CH_PLACAR), q.email)
        if rk and rk.get("eu"):
            ranking = {"pos": int(rk["eu"]["pos"]), "total": int(rk.get("total") or 0), "valor": float(rk["eu"].get("valor") or 0),
                       "nome": rk["eu"].get("apelido") or ""}
    except Exception:
        ranking = None
    return {"corridas": corridas, "ativa": ativa, "ranking": ranking, "xp_dia": TB.XP_PARTIDAS_DIA}


# ------------------------------------------------------------------ Loja Ticker (saldo, recompensas, vitrine e extrato)
def _plano_de(q: "Quem") -> str:
    try:
        import planos
        return planos.plano_de(q.email, q.conta.get("papel"))
    except Exception:
        return "gratuito"


def _alterar_progresso(q: "Quem", alterar):
    """Altera o progresso de estudo (XP, jornada, ofensiva) sem perder outra gravação simultânea (banco.alterar_dados).
    `alterar(progresso)` devolve `(novo_progresso, resultado)`; `novo_progresso=None` = nada a gravar. Devolve o resultado."""
    def no_doc(dados: dict):
        novo, resultado = alterar(ED.normalizar(dados.get("edu_progresso")))
        if novo is None:
            return None, resultado
        dados["edu_progresso"] = novo
        return dados, resultado
    return banco.alterar_dados(q.ator, q.email, no_doc)


def _prog_estudo(q: "Quem"):
    """(dados, progresso de estudo) da conta, para os baús e o escudo de ofensiva."""
    dados = banco.ler_dados(q.ator, q.email) or {}
    return dados, ED.normalizar(dados.get("edu_progresso"))


CHAVE_COFRES = "cofres_vitoria"


def _baus_elegiveis(q: "Quem") -> list[dict]:
    """Cofres guardados na tela inicial: só os de vitória (até 4). O diário, o de ofensiva e os de marco saíram. Falha = nenhum."""
    try:
        import baus as B
        return B.elegiveis_vitoria(banco.sis_estado_ler(q.email, CHAVE_COFRES))
    except Exception:
        return []


def _cofres_hoje(q: "Quem") -> int | None:
    """Quantos cofres de vitória ainda dá para ganhar hoje (None = não deu para ler)."""
    try:
        import baus as B
        return B.restam_hoje(banco.sis_estado_ler(q.email, CHAVE_COFRES), _agora_brt().date().isoformat())
    except Exception:
        return None


def _pesos_cofre() -> dict:
    """O peso de cada raridade no cofre de vitória: o sorteio e a tela CHANCES DOS COFRES leem daqui."""
    return (TC.config().get("bau_diario") or {}).get("premios") or {"comum": {"peso": 1}}


def _cofre_vitoria(q: "Quem", ref: str) -> str | None:
    """Venceu: guarda 1 cofre (raridade sorteada fixa por partida), se houver espaço e ainda não ganhou os do dia. Se falhar, a partida continua valendo."""
    try:
        import baus as B
        rar = TC._sortear_bau(q.conta.get("id") or q.email, "vit:" + ref, _pesos_cofre())
        doc = banco.sis_estado_ler(q.email, CHAVE_COFRES) or {}
        if B.cofre_vitoria(doc, ref, rar, _agora_brt().date().isoformat()):
            banco.sis_estado_gravar(q.email, CHAVE_COFRES, doc)
            return rar
    except Exception as e:
        banco.registrar_erro("api.cofre_vitoria", e)
    return None


def _fmt_quando(iso) -> str:
    d = TC._de_iso(iso)
    return d.astimezone(TC.timezone(TC.timedelta(hours=-3))).strftime("%d/%m %H:%M") if d else ""


KINDS_LOJA = ("avatar", "velas", "fundo_batalha", "golpe", "comemoracao")  # avatar, cor dos candles, fundo da batalha, setups especiais e comemorações (tema e moldura saíram)


@app.get("/loja/visual-batalha")
def loja_visual_batalha(q: Quem = Depends(quem)) -> dict:
    """Cor dos candles e fundo da batalha que a pessoa equipou na Loja (só aparência; null = o padrão do jogo)."""
    out = {"velas": None, "fundo": None}
    try:
        eq = TC.equipado(q.email)
        for tipo, chave in (("velas", "velas"), ("fundo_batalha", "fundo")):
            p = TC._POR_ID.get(eq.get(tipo) or "")
            if p and (p.get("efeito") or {}).get("kind") == tipo:
                out[chave] = {k: v for k, v in p["efeito"].items() if k != "kind"}
    except Exception as e:
        banco.registrar_erro("api.visual_batalha", e)
    return out


@app.get("/loja")
def loja(q: Quem = Depends(quem)) -> dict:
    """Loja Ticker, como a do app antigo (tickercoins_app.pagina_economia): saldo; cofres guardados;
    Loja (itens à venda e os que você tem, com a prévia e o estado de cada um); Extrato (totais, benefícios e histórico)."""
    import baus as B
    import compras_play as CP
    import loja_vitrine as VT
    from datetime import datetime, timedelta, timezone
    CP.conferir_de_vez_em_quando(_passe_tirar)
    cid = q.conta.get("id")
    hoje = datetime.now(timezone(timedelta(hours=-3))).date()
    # leituras independentes entre si saem juntas; o que depende de outra (status dos baús) vem depois
    par = paralelo({"hist": lambda: TC.historico(cid, TC.EXTRATO_LOJA), "compras": lambda: TC.compras(cid), "eq": lambda: TC.equipado(q.email), "plano": lambda: _plano_de(q),
                    "pers": lambda: _pg_salvo(q), "elegiveis": lambda: _baus_elegiveis(q), "totais": lambda: TC.totais(cid),
                    "passe": lambda: _passe_doc(q)})
    try:
        hist_bruto = par["hist"].get()                            # a 1ª linha (a mais nova) já traz o saldo atual: uma consulta em vez de duas
        s = TC.SALDO_INFINITO if TC.infinito(cid) else int(hist_bruto[0]["saldo_apos"]) if hist_bruto else 0
    except Exception as e:
        _erro(e, 503)
    todas = par["compras"].get()                                   # os pedidos são lidos UMA vez e reaproveitados (benefícios em vigor, lista de compras, "tem" de cada item)
    ativos = TC.vigentes(todas)
    possui = {b["produto_id"] for b in ativos}
    eq = par["eq"].get()
    plano = par["plano"].get()
    pers = par["pers"].get() or {}
    itens = []
    for p in TC.produtos():
        stt = VT.status(p, possui, eq, s, hoje)
        ok = TC.pode_comprar(cid, p["id"], plano, ativos_ja_lidos=ativos)[0]
        if not (stt["tem"] or ok):
            continue
        kind = (p.get("efeito") or {}).get("kind")
        if kind not in KINDS_LOJA:
            continue
        itens.append({"id": p["id"], "nome": p["nome"], "desc": p.get("desc") or "", "preco": int(p["preco"]), "raridade": VT.raridade(p),
                      "status": stt, "kind": kind, "equipavel": VT.equipavel(p) or kind == "avatar", "previa": VT.previa(p),
                      "em_uso": pers.get(p["efeito"]["campo"]) == p["efeito"]["peca"] if kind == "avatar" else eq.get(kind) == p["id"]})
    itens.sort(key=lambda x: (x["status"]["tem"], x["preco"]))
    pend = [{"indice": i, "rotulo": el.get("rotulo", "Cofre"), "raridade": el.get("raridade")}
            for i, el in enumerate(TC.baus_status(cid, par["elegiveis"].get())) if not el["aberto"]]
    compras = [{"nome": (TC.produto(x["produto_id"]) or {}).get("nome", x["produto_id"]), "preco": int(x["preco"]),
                "quando": _fmt_quando(x["criado_em"]), "estado": TC.ROTULO_ESTADO.get(x["estado"], x["estado"])} for x in todas[:20]]
    hist = [{"descricao": x["descricao"] or x["origem"], "delta": int(x["delta"]), "pendente": x["estado"] == "pendente",
             "quando": _fmt_quando(x["criado_em"]), "estado": TC.ROTULO_ESTADO.get(x["estado"], x["estado"]), "saldo_apos": int(x["saldo_apos"]),
             "item": _item_do_extrato(x)} for x in hist_bruto]
    benef = [{"nome": (TC.produto(x["produto_id"]) or {}).get("nome", x["produto_id"]),
              "validade": "Permanente" if not x.get("expira_em") else f"até {_fmt_quando(x['expira_em'])}"} for x in ativos]
    return {"saldo": s, "baus": pend, "cofres_hoje": _cofres_hoje(q), "chances": B.chances(_pesos_cofre()), "itens": itens, "compras": compras, "totais": par["totais"].get(), "historico": hist, "beneficios": benef,
            "anuncio": _anuncio(q, hist_bruto), "combos": _combos(possui), "personagem": pers or None, "pacotes": TC.PACOTES,
            "passe": _passe_resumo(par["passe"]), "venda": CP.aberta()}


def _item_do_extrato(x: dict) -> dict | None:
    """O item comprado neste lançamento, para o Extrato mostrar a figura dele. None: não foi compra de um item (vídeo, cofre, combo...)."""
    import loja_vitrine as VT
    p = TC.produto(str(x.get("ref") or "")) if x.get("origem") == "loja" else None
    return {"id": p["id"], "nome": p["nome"], "kind": (p.get("efeito") or {}).get("kind"), "previa": VT.previa(p)} if p else None


def _combos(possui: set) -> list[dict]:
    """Os combos que a pessoa ainda não completou, já com o preço só do que falta."""
    import loja_catalogo as LC
    import loja_vitrine as VT
    out = []
    for c in LC.COMBOS:
        p = LC.preco_combo(c, possui)
        if not p["faltam"]:
            continue
        itens = [TC.produto(i) for i in c["itens"]]
        out.append({"id": c["id"], "nome": c["nome"], "kind": "combo", "preco": p["preco"], "de": p["de"],
                    "raridade": {"rotulo": f"Combo -{round(100 * (1 - p['preco'] / p['de']))}%", "cor": "#D98E1F"},
                    "itens": [{"id": i["id"], "nome": i["nome"], "kind": i["efeito"]["kind"], "previa": VT.previa(i), "tem": i["id"] in possui} for i in itens]})
    return out


def _passe_resumo(leitura) -> dict | None:
    """Preço do Passe Premium e se a pessoa já tem (o passe nunca derruba a Loja)."""
    import passe_batalha as PS
    try:
        return {"premium": bool(leitura.get()["premium"]), "reais": PS.PRECO_PREMIUM}
    except Exception as e:
        banco.registrar_erro("api.loja_passe", e)
        return None


def _anuncio(q: Quem, recentes: list[dict] | None = None) -> dict:
    """Vídeo premiado: quanto dá, quantos já viu hoje e o que o app precisa para abrir (bloco do AdMob e a conta que vai receber)."""
    try:
        return {**TC.anuncio_conta(q.conta.get("id"), recentes=recentes), "bloco": AD.BLOCO, "conta": q.conta.get("id")}
    except Exception as e:                                 # os anúncios nunca derrubam a Loja
        banco.registrar_erro("api.anuncio", e)
        return {"disponivel": False}


@app.get("/loja/anuncio")
def loja_anuncio(q: Quem = Depends(quem)) -> dict:
    """O app consulta depois do vídeo, até o aviso do Google chegar e o saldo subir."""
    return {**_anuncio(q), "saldo": TC.saldo(q.conta.get("id"))}


@app.get("/anuncio/admob")
def anuncio_admob_aviso(request: Request) -> dict:
    """Aviso do Google de que alguém assistiu ao vídeo até o fim (sem login: quem prova a origem é a assinatura). Erro aqui faz o Google repetir."""
    try:
        r = TC.creditar_anuncio("admob", {"consulta": request.url.query})
        if r and str(r.get("para") or "").startswith("mentor:"):       # vídeo no lugar dos TC: abre a análise daquela partida
            _mentor_abrir(r["email"], r["para"][7:])
    except Exception as e:
        banco.registrar_erro("api.anuncio_admob", e)
        raise HTTPException(503, "Tente de novo.")
    if r is None:
        raise HTTPException(400, "Aviso inválido.")
    return {"ok": True}


@app.post("/loja/bau/{indice}")
def loja_bau_progresso(indice: int, q: Quem = Depends(quem)) -> dict:
    """Abre um cofre guardado. Uma vez por cofre."""
    lista = _baus_elegiveis(q)
    if not 0 <= indice < len(lista):
        raise HTTPException(404, "Cofre não encontrado.")
    el = lista[indice]
    try:
        res = {**TC.abrir_bau(q.conta.get("id"), el), "rotulo": el.get("rotulo", "Cofre")}
    except TC.ErroTC as e:
        _erro(e)
    if el.get("origem") == "vitoria":                        # abriu: libera o espaço
        doc = banco.sis_estado_ler(q.email, CHAVE_COFRES) or {}
        doc["slots"] = [x for x in doc.get("slots", []) if x.get("ref") != el.get("ref")]
        banco.sis_estado_gravar(q.email, CHAVE_COFRES, doc)
    return _ct_bau(q, f"{el.get('origem')}:{el.get('ref')}", res)


class Compra(BaseModel):
    pid: str
    req: str                                # identificador do pedido (repetir o mesmo pedido não cobra de novo)


@app.post("/loja/comprar")
def loja_comprar(c: Compra, q: Quem = Depends(quem)) -> dict:
    """Compra um item com TickerCoins (mesmas regras do app antigo). O escudo de ofensiva também abre a janela de 7 dias na Jornada."""
    if ((TC.produto(c.pid) or {}).get("efeito") or {}).get("kind") not in KINDS_LOJA:
        raise HTTPException(400, "Este item não está à venda na Loja.")
    r = TC.comprar(q.conta.get("id"), c.pid, c.req[:64], _plano_de(q))
    if r.get("ok") and not r.get("duplicada") and c.pid == "escudo_ofensiva":
        try:
            _alterar_progresso(q, lambda p: (JO.registrar_escudo(p), None))
        except Exception as e:
            banco.registrar_erro("api.escudo", e)
    if not r.get("ok"):
        raise HTTPException(400, r.get("erro") or "Não foi possível concluir a compra.")
    return r


@app.post("/loja/combo")
def loja_combo(c: Compra, q: Quem = Depends(quem)) -> dict:
    """Compra o que falta de um combo, com um pagamento só."""
    r = TC.comprar_combo(q.conta.get("id"), c.pid, c.req[:64])
    if not r.get("ok"):
        raise HTTPException(400, r.get("erro") or "Não foi possível concluir a compra.")
    return r


class Equipar(BaseModel):
    pid: str | None = None                  # vazio = tirar
    tipo: str


@app.post("/loja/equipar")
def loja_equipar(e: Equipar, q: Quem = Depends(quem)) -> dict:
    """Usa (ou tira) um item que a conta possui: tema, moldura, emblema etc."""
    if e.tipo == "avatar" and e.pid:                                         # peça de avatar mora no personagem do perfil
        return colecao_usar(UsarItem(id=e.pid), q)
    try:
        return TC.equipar(q.conta.get("id"), q.email, e.pid, e.tipo)
    except TC.ErroTC as x:
        _erro(x)


@app.get("/colecao")
def colecao_ver(q: Quem = Depends(quem)) -> dict:
    """Minha Coleção: os visuais da pessoa e os que faltam, por aba e grupo, com o saldo para comprar ali mesmo."""
    import colecao as CO
    from datetime import datetime, timedelta, timezone
    cid = q.conta.get("id")
    par = paralelo({"compras": lambda: TC.compras(cid), "eq": lambda: TC.equipado(q.email), "pers": lambda: _pg_salvo(q), "saldo": lambda: TC.saldo(cid)})
    try:
        agora = datetime.now(timezone.utc)
        out = CO.montar(TC.produtos(), _pecas_do_passe(cid, TC.vigentes(par["compras"].get())), par["eq"].get(), par["pers"].get(), agora.astimezone(timezone(timedelta(hours=-3))).date(), agora, TC._de_iso)
        return {**out, "saldo": int(par["saldo"].get() or 0)}
    except Exception as e:
        _erro(e, 503)


class UsarItem(BaseModel):
    id: str
    tirar: bool = False


@app.post("/colecao/usar")
def colecao_usar(c: UsarItem, q: Quem = Depends(quem)) -> dict:
    """Usa (ou tira) um item visual da coleção. Peça de avatar e cenário vão para o personagem do perfil; o resto é equipado como na Loja."""
    import colecao as CO
    import personagem as PG
    if c.id in CO.GRATIS and not c.tirar:                                    # voltar ao grátis é tirar o que está em uso
        return loja_equipar(Equipar(pid=None, tipo=CO.GRATIS[c.id]), q)
    kind = "avatar" if CO.partes(c.id) else ((TC.produto(c.id) or {}).get("efeito") or {}).get("kind")
    if kind not in CO.KINDS or (c.tirar and not CO.da_para_tirar(c.id, kind)):
        raise HTTPException(400, "Escolha um item da sua coleção.")
    if kind != "avatar":
        return loja_equipar(Equipar(pid=None if c.tirar else c.id, tipo=kind), q)
    import perfis as PF
    campo, peca = CO.partes(c.id)
    try:                                                                     # falha de leitura não pode virar "avatar padrão" gravado por cima
        atual = PF.sanear(banco.perfil_jogador_ler(q.ator)).get("personagem")
    except Exception as e:
        _erro(e, 503)
    return perfil_personagem_salvar(PersonagemCfg(personagem={**PG.PADRAO, **(atual or {}), campo: (PG.PADRAO[campo] if campo in PG.UNIFORME else "nenhum") if c.tirar else peca}), q)


# ------------------------------------------------------------------ rankings (só partidas online contam)
@app.get("/ranking/{jogo}")
def ranking(jogo: str, metrica: str = "pts", q: Quem = Depends(quem)) -> dict:
    if jogo not in J.JOGOS:
        raise HTTPException(404, "jogo desconhecido")
    try:
        return J.montar_ranking(jogo, _rk_todos(J.CH_PLACAR), q.email, metrica=metrica)
    except ValueError as e:
        _erro(e)


def _rk_todos(chave: str) -> list[dict]:
    """As linhas de um ranking: todo mundo menos a administração (contas.fora_do_ranking)."""
    fora = contas.fora_do_ranking()
    return [x for x in banco.sis_comp_todos(chave, cache_s=15) if x["email"] not in fora]


MESES = ("janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro")


def _rk_perfis() -> dict:
    """{email: perfil saneado} de todas as contas (uma consulta)."""
    import perfis as PF
    try:
        return {r["email"]: PF.sanear(r["dados"]) for r in banco.sis_comp_todos("perfil_jogador", cache_s=30)}
    except Exception:
        return {}


def _rk_amigos(q: "Quem") -> set[str] | None:
    """Hashes de conta dos amigos (para o filtro Amigos)."""
    import amigos as AM
    try:
        return {h for h, r in banco.social_relacoes(q.ator).items() if r["estado"] == AM.AMIGOS}
    except Exception:
        return set()


def _rk_linha(pos: int, email: str, perfis: dict, eu_email: str, valor, extra: dict | None = None, apelido: str = "") -> dict:
    p = perfis.get(email) or {}
    eu = email == eu_email
    visivel = (p.get("privacidade") or {}).get("visivel") != "ninguem"
    nome = (p.get("nome") or p.get("usuario")) if (visivel or eu) else ""
    pg = p.get("personagem") if (visivel or eu) else None
    return {"pos": pos, "nome": nome or apelido or "Jogador", "usuario": p.get("usuario") if visivel else "", "valor": valor, "eu": eu,
            "h": banco._h_conta(email) if visivel and p.get("usuario") and "@" in email else None,     # tocar no rosto abre o perfil (os jogadores da casa não têm)
            "avatar_img": _avatar_img(None, pg) or _avatar_bot(nome or apelido or email[:3]), **(extra or {})}   # sem personagem: um sorteado pelo nome (nunca a arte antiga)


@app.get("/trofeus")
def trofeus_meus(q: Quem = Depends(quem)) -> dict:
    """Troféus e divisão da conta logada nos dois jogos, a temporada (mês) e a tabela de divisões com os prêmios.
    Se uma temporada acabou, vem também o resumo dela, até a pessoa abrir o cofre na tela de fim de temporada."""
    import calendar
    import trofeus as TF
    import caminho_liga as CL
    _acertar_pendentes(q)
    with banco.pre_carregar_estados(q.email, (CHAVE_TROFEUS, CHAVE_CAMINHO)):       # depois do acerto, que pode mudar os troféus
        doc = _trof_meu(q)
        caminho = CL.tela(_caminho_doc(q), CL.da_temporada(doc))
    doc.pop("aviso_fim", None)
    agora = _agora_brt()
    ult_dia = calendar.monthrange(agora.year, agora.month)[1]
    return {"temporada": {"id": doc["temp"], "rotulo": f"{MESES[agora.month - 1].capitalize()} de {agora.year}", "dias_restantes": ult_dia - agora.day + 1,
                          "restante_s": int((agora.replace(day=ult_dia, hour=23, minute=59, second=59, microsecond=0) - agora).total_seconds()) + 1},
            "jogos": {j: {"t": doc[j]["t"], "max": doc[j]["max"], "divisao": TF.divisao(doc[j]["t"]), "ultimos": doc[j].get("rec") or []} for j in TF.JOGOS},
            "divisoes": TF.tabela(), "fim_temporada": TF.fim_pendente(doc), "caminho": caminho}


class TemporadaIn(BaseModel):
    temp: str


@app.post("/trofeus/temporada")
def trofeus_temporada(corpo: TemporadaIn, q: Quem = Depends(quem)) -> dict:
    """Abre o cofre da temporada que acabou (uma vez só). Nunca dá TC."""
    import trofeus as TF
    doc = _trof_meu(q)
    fim = TF.fim_pendente(doc)
    if not fim or fim["temp"] != corpo.temp:
        raise HTTPException(400, "Você já abriu este prêmio.")
    rar = fim["premio"]
    out = _ct_bau(q, f"temporada:{fim['temp']}", {"raridade": rar, "novo": True})
    doc["premios"][fim["temp"]] = {**fim, "visto": True}
    banco.sis_estado_gravar(q.email, CHAVE_TROFEUS, doc)
    return {"tipo": "cofre", **out}


CHAVE_CAMINHO = "caminho_liga"


def _caminho_doc(q: "Quem") -> dict:
    """Prêmios do caminho da liga que a conta já pegou nesta temporada (e os cenários de arena da vida toda)."""
    import caminho_liga as CL
    return CL.sanear(banco.sis_estado_ler(q.email, CHAVE_CAMINHO), _temporada())


def _visuais_da_liga(q: "Quem", m: int) -> dict:
    """Entrega a peça de cabeça da liga do ponto `m` (e o setup especial, na Liga Baleia). Quem já tem não ganha de novo."""
    import caminho_liga as CL
    cid, out = q.conta.get("id"), {}
    if not (novos := CL.visuais(m)):
        return out
    tem = {c["produto_id"] for c in TC.beneficios_ativos(cid)}
    for onde, item in novos.items():
        if item not in tem and TC.conceder_item(cid, item, "liga_" + hashlib.sha256(f"{cid}:{item}".encode()).hexdigest()[:24], "liga"):
            out[onde] = _previa_item(TC.produto(item))
    return out


class CaminhoIn(BaseModel):
    marco: int


@app.post("/trofeus/resgatar")
def trofeus_resgatar(corpo: CaminhoIn, q: Quem = Depends(quem)) -> dict:
    """Entrega o prêmio de um ponto do caminho da liga (uma vez por temporada; o cenário da arena, uma vez na vida). T$ vai para a Carteira. Nunca dá TC."""
    import caminho_liga as CL
    import trader_carteira as TCA
    doc = _caminho_doc(q)
    rec = CL.da_temporada(_trof_meu(q))
    m = corpo.marco
    ok, msg = CL.pode_resgatar(doc, rec, m)
    if not ok:
        raise HTTPException(400, msg)
    pr = CL.premio(doc, m)
    ref = f"liga:{doc['temp']}:{m}"
    out = {"tipo": pr["tipo"], "marco": m}
    ts = float(pr["valor"]) if pr["tipo"] == "ts" else 0.0
    if pr["tipo"] == "cofre":
        out.update(_ct_bau(q, ref, {"raridade": pr["raridade"], "novo": True}))
    elif pr["tipo"] == "avatar":
        cid, item = q.conta.get("id"), f"av_cenario_{pr['cenario']}"
        if TC.conceder_item(cid, item, "liga_" + hashlib.sha256(f"{cid}:{item}".encode()).hexdigest()[:24], "liga"):
            out.update(_previa_item(TC.produto(item)))
        else:                                               # já tinha o cenário: troca por T$
            ts = float(CL.TS_NO_LUGAR["avatar"][pr["raridade"]])
    elif pr["tipo"] == "fragmentos":
        import setups_dados as SD
        r = SD.recompensa_bau(q.email, ref, "liga", int(pr["valor"])) or {}
        if r.get("fragmentos"):
            out.update({"valor": pr["valor"], "fragmentos": r["fragmentos"], "setup": r.get("setup")})
        else:                                               # nenhuma carta precisa de cópias: troca por T$
            ts = float(CL.TS_NO_LUGAR["fragmentos"] * int(pr["valor"]))
    if ts:
        TCA.premio_ts(q.email, ref, ts, f"Prêmio da liga: {m} troféus", q.conta.get("id"))
        out.update({"tipo": "ts", "valor": ts})
    out.update(_visuais_da_liga(q, m))
    doc["resg"].append(m)
    banco.sis_estado_gravar(q.email, CHAVE_CAMINHO, doc)
    return {**out, "caminho": CL.tela(doc, rec)}


@app.get("/ranking/{jogo}/tela")
def ranking_tela(jogo: str, filtro: str = "geral", periodo: str = "geral", metrica: str = "trofeus", q: Quem = Depends(quem)) -> dict:
    """Central de rankings (aba Ranking): Trade Battle e Ticker Battle por TROFÉUS da temporada (com a divisão de cada um) e a Carteira
    pelo retorno (geral, mês, semana ou ajustado ao risco), como no app antigo. filtro=amigos mostra só você e seus amigos. Sem e-mail."""
    par = paralelo({"perfis": _rk_perfis, "amigos": lambda: _rk_amigos(q) if filtro == "amigos" else None})
    perfis, amigos = par["perfis"].get(), par["amigos"].get()
    ok = (lambda email: email == q.email or banco._h_conta(email) in amigos) if amigos is not None else (lambda email: True)
    if jogo == "carteira":
        return _ranking_carteira(q, periodo, perfis, ok)
    if jogo == "clas":
        import clan_guerra_viva as GV
        return GV.ranking_lucro(q.email)
    if jogo == "semana":
        return _ranking_semana(q, perfis)
    if jogo == "estudo":
        return _ranking_estudo(q, perfis, ok)
    if jogo == "torneio":
        return _ranking_torneio(q, perfis, ok)
    if jogo not in ("trade", "ticker"):
        raise HTTPException(404, "jogo desconhecido")
    import trofeus as TF
    temp = _temporada()
    if jogo == "trade" and metrica in ("lucro", "retorno", "melhor", "pior", "top5"):
        return _ranking_trade_metrica(q, metrica, perfis, ok, temp)
    if jogo == "ticker" and metrica == "vitorias":
        return _ranking_trade_metrica(q, "pts", perfis, ok, temp, jogo="ticker")
    linhas = []
    par = paralelo({"todos": lambda: _rk_todos(CHAVE_TROFEUS), "trof": lambda: _trof_doc(q.email), "desempenho": lambda: _desempenho_trade(q) if jogo == "trade" else None})
    meu_doc = par["trof"].get()
    try:
        for r in par["todos"].get():
            d = TF.sanear(r["dados"], temp)[0]
            if (d[jogo]["t"] > 0 or any(str(x).startswith(jogo + ":") for x in d["ids"])) and ok(r["email"]):
                linhas.append((d[jogo]["t"], r["email"]))
    except Exception as e:
        _erro(e, 503)
    linhas.sort(key=lambda x: (-x[0], x[1]))
    saida = [_rk_linha(i, e, perfis, q.email, t, {"divisao": TF.divisao(t)}) for i, (t, e) in enumerate(linhas, 1)]
    meu = next((x for x in saida if x["eu"]), None)
    if not meu:
        t = meu_doc[jogo]["t"]
        meu = _rk_linha(None, q.email, perfis, q.email, t, {"divisao": TF.divisao(t)})
    meu["hoje"] = TF.pontos_dia(meu_doc, _agora_brt().date().isoformat())
    out = {"jogo": jogo, "nome": J.NOME[jogo], "total": len(saida), "linhas": saida[:100], "eu": meu, "unidade": "troféus",
           "hora": _agora_brt().strftime("%H:%M")}
    if jogo == "trade":
        out["desempenho"] = par["desempenho"].get()
    return out


def _desempenho_trade(q: "Quem") -> dict | None:
    """Card "Seu desempenho no Trade" (partidas online do placar)."""
    try:
        return J.desempenho(banco.jogos_placar_ler(q.ator))
    except Exception:
        return None


def _ranking_trade_metrica(q: "Quem", metrica: str, perfis: dict, ok, temp, jogo: str = "trade") -> dict:
    """Classificação do Trade Battle por lucro (T$ somado), retorno médio, melhor ou pior partida, ou vitórias nas últimas 5 (Top 5);
    com jogo="ticker", o Ticker Battle por vitórias nos duelos online. Troféus não fazem ranking: são da liga (cada linha leva a divisão)."""
    import trofeus as TF
    try:
        trof = {r["email"]: TF.sanear(r["dados"], temp)[0][jogo]["t"] for r in banco.sis_comp_todos(CHAVE_TROFEUS, cache_s=15)}
    except Exception:
        trof = {}
    rows = []
    dia_hoje = time.strftime("%Y-%m-%d")                     # o placar guarda "em" com time.strftime (mesmo relógio)
    try:
        for r in _rk_todos(J.CH_PLACAR):
            if not ok(r["email"]):
                continue
            ln = J.linha_metrica(J.TRADE if jogo == "trade" else J.TICKER, r["email"], r.get("dados"), metrica)
            if ln:
                rows.append((ln, r["email"], (r.get("dados") or {}).get("apelido") or "", J.desempenho(r.get("dados")) if jogo == "trade" else None,
                             J.retorno_hoje(r.get("dados"), dia_hoje) if jogo == "trade" and metrica == "retorno" else None))
    except Exception as e:
        _erro(e, 503)
    rows.sort(key=lambda x: (-x[0]["valor"], -x[0]["desempate"], x[2].lower()))
    saida = []
    for i, (ln, email, ap, dp, hj) in enumerate(rows, 1):
        t = trof.get(email, 0)
        extra = {"divisao": TF.divisao(t), "trofeus": t, "n": ln.get("n_metrica")}
        if dp:                                                   # tabela da tela: as 4 colunas de cada jogador (a ordem segue a métrica escolhida)
            extra["colunas"] = {"lucro": dp["lucro"], "retorno": dp["ret_medio"], "melhor": (dp["melhor"] or {}).get("ret"), "pior": (dp["pior"] or {}).get("ret")}
        if ln.get("ativo"):
            extra["ativo"] = ln["ativo"]
        if isinstance(ln.get("bonus"), (int, float)):
            extra["bonus"] = ln["bonus"]
        if hj is not None:
            extra["hoje"] = hj
        saida.append(_rk_linha(i, email, perfis, q.email, ln["valor"], extra, apelido=ap))
    meu = next((x for x in saida if x["eu"]), None)
    if not meu:
        t = trof.get(q.email, 0)
        meu = _rk_linha(None, q.email, perfis, q.email, None, {"divisao": TF.divisao(t), "trofeus": t})
    if jogo == "ticker":
        return {"jogo": "ticker", "nome": J.NOME["ticker"], "metrica": "vitorias", "rotulo_metrica": "Vitórias", "total": len(saida),
                "linhas": saida[:100], "eu": meu, "unidade": "vitórias", "hora": _agora_brt().strftime("%H:%M")}
    return {"jogo": "trade", "nome": J.NOME["trade"], "metrica": metrica, "rotulo_metrica": J.ROTULO_METRICA[metrica], "total": len(saida),
            "linhas": saida[:100], "eu": meu, "unidade": {"lucro": "T$", "top5": "vitórias"}.get(metrica, "%"),
            "hora": _agora_brt().strftime("%H:%M"), "desempenho": _desempenho_trade(q)}


def _ranking_carteira(q: "Quem", periodo: str, perfis: dict, ok) -> dict:
    """Ranking da Carteira (competição do app antigo): retorno no período ou Sharpe (ajustado ao risco), com os mesmos participantes."""
    import competicao as C
    import ranking_parcial as RP
    per = "mes"                       # o ranking da Carteira é só da temporada (o mês corrente); sem semana, tudo ou risco
    listas, rotulo = RP.escolher(banco.comp_publico_ler("comp_ranking") or {})
    email_de = {}
    try:
        for r in banco.sis_comp_todos("comp_ordens"):
            ap = str(((r["dados"] or {}).get("apelido")) or "")
            if ap:
                email_de[ap] = r["email"]
    except Exception:
        pass
    try:
        meu_ap = str(C.sanear_perfil(banco.comp_ordens_ler(q.ator)).get("apelido") or "")
    except Exception:
        meu_ap = ""
    saida, fora = [], contas.fora_do_ranking()
    for x in listas.get(per) or []:
        email = email_de.get(x.get("apelido"), "")
        if email in fora or (not ok(email) and x.get("apelido") != meu_ap):
            continue
        valor = x.get("sh") if per == "risco" else round(float(x.get("ret") or 0) * 100, 2)
        linha = _rk_linha(len(saida) + 1, email, perfis, q.email if x.get("apelido") != meu_ap else email, valor,
                          {"dd": round(float(x.get("dd") or 0) * 100, 2), "dias": x.get("dias"),
                           **({"hoje": round(float(x["dia"]) * 100, 2)} if isinstance(x.get("dia"), (int, float)) else {})}, apelido=x.get("apelido") or "")
        linha["eu"] = x.get("apelido") == meu_ap
        saida.append(linha)
    return {"jogo": "carteira", "nome": "Carteira", "periodo": "temporada", "total": len(saida), "linhas": saida[:100],
            "eu": next((x for x in saida if x["eu"]), None), "unidade": "% de retorno", "rotulo": rotulo,
            "hora": _agora_brt().strftime("%H:%M")}


# ------------------------------------------------------------------ troféus e temporadas (trofeus.py): só partidas online
CHAVE_TROFEUS = "trofeus"


def _temporada() -> str:
    return _agora_brt().strftime("%Y-%m")


def _trof_doc(email: str) -> dict:
    """Troféus de outra conta (para a conta Elo): só leitura, já na temporada atual."""
    import trofeus as TF
    try:
        return TF.sanear(banco.sis_estado_ler(email, CHAVE_TROFEUS), _temporada())[0]
    except Exception:
        return TF.vazio(_temporada())


def _trof_meu(q: "Quem") -> dict:
    """Troféus da conta logada, aplicando a virada de temporada (o prêmio dela fica guardado até a pessoa abrir)."""
    import trofeus as TF
    bruto = banco.sis_estado_ler(q.email, CHAVE_TROFEUS)
    doc, fim = TF.sanear(bruto, _temporada())
    if fim or not bruto or (bruto or {}).get("temp") != doc["temp"]:
        banco.sis_estado_gravar(q.email, CHAVE_TROFEUS, doc)
    return doc


def _reter_vitoria(q: "Quem", jogo: str, pid: str, adversarios: list[str], placar: float, bots: dict) -> bool:
    item = {"id": f"{jogo}:{str(pid)[:40]}", "jogo": jogo, "pid": str(pid), "placar": placar,
            "adv": [e if e in bots else banco._h_conta(e) for e in adversarios], "bots": {e: {k: bots[e].get(k) for k in ("nome", "trofeus", "nivel")} for e in adversarios if e in bots}}
    if item["id"] in _trof_doc(q.email)["ids"]:
        return True
    if not SEN.reter(q.email, item):
        return False
    doc = _trof_meu(q)
    doc["ult"] = {"jogo": jogo, "id": str(pid), "delta": 0, "t": doc[jogo]["t"], "resultado": "vitoria", "em_analise": True, "cofre": None, "passe": None, "fragmentos": None}
    banco.sis_estado_gravar(q.email, CHAVE_TROFEUS, doc)
    return True


def _pagar_retida(email: str, item: dict) -> None:
    """O jogador foi liberado: a vitória guardada paga agora o que teria pago na hora."""
    conta = banco.sis_conta_por_email(email)
    perfis = banco.sis_perfis_por_hash()
    advs = [a if a in item["bots"] else (perfis.get(a) or ("saiu-do-jogo",))[0] for a in item["adv"]]
    q = Quem(conta=conta, email=email, token="")
    _trof_registrar(q, item["jogo"], item["pid"], advs, item["placar"], item["bots"], liberado=True)
    if item["id"] not in _trof_doc(email)["ids"]:
        raise banco.ErroBanco("o prêmio guardado não foi lançado")


def _assentos(pid: str, p: dict, email: str) -> tuple[list[str], dict]:
    """(adversários, bots) da partida. O `p` público de uma sala não traz os jogadores: vêm do registro dela. Sem isto o peso do adversário nos troféus,
    o confronto direto e a revanche ficavam vazios nas partidas online."""
    jogs, bots = p.get("jogadores"), p.get("bots")
    if not jogs:
        jogs, bots = OL.jogadores_da_partida(pid, email)
    return [j for j in jogs if j != email], dict(bots or {})


def _trof_antes(email: str, jogo: str, pid: str) -> int:
    """Troféus do adversário ANTES desta partida: se o resultado dele já foi lançado, desconta. A conta não depende de quem é lançado primeiro."""
    d = _trof_doc(email)
    u = d.get("ult") or {}
    return max(0, d[jogo]["t"] - (int(u.get("delta") or 0) if u.get("id") == str(pid) else 0))


@_uma_por_vez
def _trof_registrar(q: "Quem", jogo: str, pid: str, adversarios: list[str], placar: float, bots: dict | None = None, liberado: bool = False) -> None:
    """Troféus de UMA partida online, contra a média de troféus dos adversários. Guarda o último resultado para a tela de fim.
    Vitória de conta em análise (sentinela.py) fica guardada até a administração decidir; a derrota vale sempre. `liberado`: a decisão saiu, paga agora."""
    import trofeus as TF
    try:
        if placar > 0.5 and not liberado and SEN.deve_reter(q.email):
            if _reter_vitoria(q, jogo, pid, adversarios, placar, bots or {}):
                return
        doc = _trof_meu(q)
        antes = TF.divisao(doc[jogo]["t"])
        bots = bots or {}
        deles = [(bots[e]["trofeus"] if e in bots else _trof_antes(e, jogo, pid)) for e in adversarios if e and e != q.email] or [doc[jogo]["t"]]
        hoje = _agora_brt().date()
        if f"{jogo}:{str(pid)[:40]}" in doc["ids"]:
            return
        rival = next((e for e in adversarios if e and e != q.email and e not in bots), None) if len(adversarios) == 1 else None
        vale = rival is None or TF.duelo_vale(doc, banco._h_conta(rival), hoje.isoformat())
        doc, d = TF.registrar(doc, jogo, pid, sum(deles) / len(deles), placar, vale)
        if d is None:
            return
        depois = TF.divisao(doc[jogo]["t"])
        TF.anotar_semana(doc, TF.semana_id(hoje), d)
        TF.anotar_dia(doc, hoje.isoformat(), d)
        TF.anotar_temporada(doc, _temporada(), d)
        TF.anotar_torneio(doc, TF.torneio_id(hoje), d)
        advs = [e for e in adversarios if e and e != q.email]
        for e in advs:
            if e not in bots:                                # bot não tem conta: sem confronto direto
                TF.anotar_h2h(doc, banco._h_conta(e), placar)
        rev = None
        if len(advs) == 1 and advs[0] in bots:               # contra bot: sem revanche de amigo; o nome do adversário é o do bot
            rev = {"h": "", "amigo": False, "placar": None, "nome": bots[advs[0]].get("nome") or "Bot", "avatar_img": _avatar_bot(bots[advs[0]].get("nome") or "Bot")}
        elif len(advs) == 1:                                 # duelo: dá para pedir revanche (se forem amigos)
            import amigos as AM
            h = banco._h_conta(advs[0])
            try:
                amigo = (banco.social_relacoes(q.ator).get(h) or {}).get("estado") == AM.AMIGOS
            except Exception:
                amigo = False
            try:
                import perfis as PF
                pf = PF.sanear(banco.sis_estado_ler(advs[0], "perfil_jogador"))
                nome, av = pf["nome"] or pf["usuario"] or "Adversário", _avatar_img(None, pf.get("personagem"))
            except Exception:
                nome, av = "Adversário", ""
            rev = {"h": h, "amigo": amigo, "placar": doc["h2h"].get(h), "nome": nome, "avatar_img": av}
        frag = None
        try:                                                 # fragmentos de setup da partida (vitória 2, empate 1); se falhar, os troféus continuam valendo
            import setups_dados as SD
            frag = SD.fragmentos_partida(q.email, f"{jogo}:{pid}", placar) if vale else None
        except Exception as e:
            banco.registrar_erro("api.setups_fragmentos", e)
        res_txt = "vitoria" if placar > 0.5 else ("empate" if placar == 0.5 else "derrota")
        passe = _passe_somar(q, f"{jogo}:{pid}", res_txt) if vale else None
        cofre = _cofre_vitoria(q, f"{jogo}:{pid}") if vale and res_txt == "vitoria" else None
        if vale:
            _cb_registrar(q, f"{jogo}:{pid}", res_txt, int(depois["nivel"]))
        doc["ult"] = {"jogo": jogo, "id": str(pid), "delta": d, "fragmentos": frag, "passe": passe, "cofre": cofre, "t": doc[jogo]["t"], "divisao": depois["nome"], "dv": depois,
                      "resultado": "vitoria" if placar > 0.5 else ("empate" if placar == 0.5 else "derrota"),
                      "subiu": depois["nivel"] > antes["nivel"], "caiu": depois["nivel"] < antes["nivel"], "revanche": rev,
                      **({} if vale else {"sem_premio": TF.DUELOS_MESMO_ADV})}
        banco.sis_estado_gravar(q.email, CHAVE_TROFEUS, doc)
    except Exception as e:
        banco.registrar_erro("api.trofeus", e)


# ------------------------------------------------------------------ conquistas das batalhas (medalhas, missões do dia, vitrine)
CHAVE_CB = "conquistas_batalha"


def _cb_hoje() -> str:
    return _agora_brt().date().isoformat()


def _cb_doc(email: str) -> dict:
    import conquistas_batalha as CB
    return CB.sanear(banco.sis_estado_ler(email, CHAVE_CB), _cb_hoje())


@_uma_por_vez
def _cb_registrar(q: "Quem", pid: str, resultado: str, nivel_liga: int) -> None:
    """Conta a partida nas medalhas e missões (uma vez por partida). Se falhar, a partida continua valendo."""
    import conquistas_batalha as CB
    try:
        doc = _cb_doc(q.email)
        if CB.registrar(doc, pid, resultado, nivel_liga, _cb_hoje()):
            banco.sis_estado_gravar(q.email, CHAVE_CB, doc)
    except Exception as e:
        banco.registrar_erro("api.conquistas_batalha", e)


@app.get("/batalha/conquistas")
def cb_tela(q: Quem = Depends(quem)) -> dict:
    import conquistas_batalha as CB
    return CB.tela(_cb_doc(q.email))


class CbMedalhaIn(BaseModel):
    id: str
    nivel: str


@app.post("/batalha/conquistas/resgatar")
def cb_resgatar(corpo: CbMedalhaIn, q: Quem = Depends(quem)) -> dict:
    """Prêmio de um nível de medalha (uma vez): T$ na Carteira ou fragmentos de setup (sem nada a liberar, vira T$)."""
    import conquistas_batalha as CB
    import trader_carteira as TCA
    doc = _cb_doc(q.email)
    ok, msg = CB.pode_resgatar(doc, corpo.id, corpo.nivel)
    if not ok:
        raise HTTPException(400, msg)
    pr = CB.premio(corpo.nivel)
    ref = f"medalha:{corpo.id}:{corpo.nivel}"
    out = {"tipo": pr["tipo"], "valor": pr["valor"]}
    if pr["tipo"] == "fragmentos":
        import setups_dados as SD
        fr = (SD.recompensa_bau(q.email, ref, "medalha", int(pr["valor"])) or {}).get("fragmentos")
        if fr:
            out.update({"nome": fr.get("nome"), "fragmentos": fr})
        else:
            pr = out = {"tipo": "ts", "valor": 800}
    if pr["tipo"] == "ts":
        TCA.premio_ts(q.email, ref, float(pr["valor"]), "Prêmio de medalha", q.conta.get("id"))
    doc["resg"].append(f"{corpo.id}:{corpo.nivel}")
    banco.sis_estado_gravar(q.email, CHAVE_CB, doc)
    return {**out, "conquistas": CB.tela(doc)}


class CbMissaoIn(BaseModel):
    id: str


@app.post("/batalha/missoes/resgatar")
def cb_missao(corpo: CbMissaoIn, q: Quem = Depends(quem)) -> dict:
    """Missão do dia cumprida: pontos extras do Ticker Pass (uma vez por dia)."""
    import conquistas_batalha as CB
    import passe_batalha as PS
    doc = _cb_doc(q.email)
    ok, msg = CB.missao_ok(doc, corpo.id)
    if not ok:
        raise HTTPException(400, msg)
    pts = CB.pts_missao(corpo.id)
    ps = _passe_doc(q)
    ps["pts"] = int(ps.get("pts") or 0) + pts
    banco.sis_estado_gravar(q.email, CHAVE_PASSE, ps)
    doc["dia"]["resg"].append(corpo.id)
    banco.sis_estado_gravar(q.email, CHAVE_CB, doc)
    return {"pts": pts, "nivel_passe": PS.nivel(ps["pts"]), "conquistas": CB.tela(doc)}


class CbVitrineIn(BaseModel):
    ids: list[str]


@app.post("/batalha/vitrine")
def cb_vitrine(corpo: CbVitrineIn, q: Quem = Depends(quem)) -> dict:
    """Até 3 medalhas alcançadas para mostrar no perfil e no confronto."""
    import conquistas_batalha as CB
    doc = _cb_doc(q.email)
    v = CB.definir_vitrine(doc, corpo.ids[:10])
    banco.sis_estado_gravar(q.email, CHAVE_CB, doc)
    return {"vitrine": v, "publica": CB.vitrine_publica(doc)}


def _cb_vitrine_de(email: str) -> list:
    try:
        import conquistas_batalha as CB
        return CB.vitrine_publica(_cb_doc(email))
    except Exception:
        return []


# ------------------------------------------------------------------ passe de temporada (passe.py): mesma temporada dos troféus
CHAVE_PASSE = "passe_batalha"
CHAVE_PASSE_PLANO = "passe_plano"                       # o prêmio exato de cada nível, já escolhido (_passe_plano)


def _passe_doc(q: "Quem") -> dict:
    import passe_batalha as PS
    return PS.sanear(banco.sis_estado_ler(q.email, CHAVE_PASSE), _temporada())


@_uma_por_vez
def _passe_somar(q: "Quem", pid: str, resultado: str) -> dict | None:
    """Pontos do passe de UMA partida online (uma vez por partida). Se falhar, a partida continua valendo."""
    import passe_batalha as PS
    try:
        doc = _passe_doc(q)
        antes = PS.nivel(doc["pts"])
        ganho = PS.somar(doc, pid, resultado)
        if not ganho:
            return None
        banco.sis_estado_gravar(q.email, CHAVE_PASSE, doc)
        return {"pts": ganho, "nivel": PS.nivel(doc["pts"]), "subiu": PS.nivel(doc["pts"]) > antes}
    except Exception as e:
        banco.registrar_erro("api.passe", e)
        return None


def _pecas_do_passe(cid: str, vigentes: list[dict]) -> list[dict]:
    """Os itens em vigor da pessoa, mais a jaqueta dourada se ela tem ou já teve o Passe Premium. Não é uma entrega à parte: acompanha o Trono de Ouro
    (que o Premium dá para sempre e o reembolso tira). Quem comprou com TC, antes de o Trono existir, é reconhecido pelo livro de moedas."""
    import passe_batalha as PS
    c = next((c for c in vigentes if c["produto_id"] == PS.ITEM_PREMIUM), None)
    if not c and cid:
        c = next((x for x in banco._selecionar("tc_livro", {"chave": f"passe:{cid}:2026-12"}, None, limite=1) if x.get("tipo") == "debito" and x.get("estado") == "confirmada"), None)
    return [*vigentes, {"produto_id": PS.JAQUETA, "criado_em": c.get("criado_em")}] if c else vigentes


def _passe_ref(doc: dict, trilha: str, n: int) -> str:
    return f"passe:{doc['temp']}:{trilha}{n}"


def _passe_plano(q: "Quem", doc: dict, compras: list[dict] | None = None) -> tuple[dict, dict]:
    """O prêmio exato de cada nível nas duas pistas, escolhido ANTES de a pessoa jogar ou pagar: ({ref: setup}, {ref: item de avatar}).
    Fica guardado: o que a tela mostrou é o que sai. Só muda se a pessoa completou aquele setup ou ganhou aquele item por outro caminho, ou se os
    troféus dela abriram um setup novo (setups só saem na trilha grátis: o que o Premium mostra não muda). Guardado à parte do passe, para nunca passar por cima dos pontos de uma partida.
    `compras`: as compras da pessoa, se quem chama acabou de ler."""
    import passe_batalha as PS
    import setups_dados as SD
    cid, guardado = q.conta.get("id"), banco.sis_estado_ler(q.email, CHAVE_PASSE_PLANO) or {}
    if guardado.get("temp") != doc["temp"]:
        guardado = {}
    refs = [(t, n, _passe_ref(doc, t, n), PS.premio(n, t), f"{t}{n}" in doc["resg"]) for n in range(1, PS.NIVEIS + 1) for t in ("g", "p")]
    trof = SD.trofeus(q.email)
    marco, fixos = SD.SU.marco(trof), dict(guardado.get("setups") or {})
    entregues = {r: fixos.get(r) for _t, _n, r, pr, pego in refs if pego and pr["tipo"] == "fragmentos"}
    if guardado.get("marco") != marco:
        fixos = {}
    st = SD.SU.planejar_copias(SD.ler(q.email), [(r, int(pr["valor"])) for _t, _n, r, pr, pego in refs if pr["tipo"] == "fragmentos" and not pego],
                               trof, banco._h_conta(q.email), fixos) | entregues
    av = TC.itens_avatar_previstos(cid, [(r, pr["raridade"], pego) for _t, _n, r, pr, pego in refs if pr["tipo"] == "avatar"], fixos=guardado.get("avatares"),
                                  lidas=None if compras is None else TC.vigentes(compras))
    novo = {"temp": doc["temp"], "marco": marco, "setups": st, "avatares": {r: it["id"] for r, it in av.items() if it and it.get("id")}}
    if novo != guardado:
        banco.sis_estado_gravar(q.email, CHAVE_PASSE_PLANO, novo)
    return st, av


def _passe_desenho(q: "Quem", doc: dict, compras: list[dict] | None = None) -> dict:
    """A tela do passe, com o nome e o desenho exatos de cada prêmio."""
    import passe_batalha as PS
    import setups as SU
    out = PS.tela(doc)
    setups, itens = _passe_plano(q, doc, compras)             # sem isto não há tela: nunca vender um prêmio sem dizer qual é
    for lin in out["linhas"]:
        for t in ("g", "p"):
            p, ref = lin[t], _passe_ref(doc, t, lin["nivel"])
            if p["tipo"] == "avatar":
                it = itens.get(ref)
                if it and it.get("id"):
                    pv = _previa_item(it)
                    p.update({"nome": pv["nome"], "raridade": pv["raridade"], "previa": pv["previa"]})
                elif not p["pego"]:                             # já tem todas as peças: o prêmio é outro (o mesmo do resgate)
                    p.pop("raridade")
                    p.update(PS.no_lugar())
            elif p["tipo"] == "fragmentos":
                s = SU.info(setups.get(ref) or "")
                if s:
                    p.update({"nome": s["nome"], "setup": {"id": s["id"], "nome": s["nome"], "direcao": s.get("direcao")}})
                elif not p["pego"]:                             # todos os setups completos
                    p.update({"tipo": "ts", "valor": PS.TS_SEM_SETUP})
            elif p["tipo"] == "item":
                p["nome"] = (TC.produto(p["id"]) or {}).get("nome")
    return out


@app.get("/passe")
def passe_tela(q: Quem = Depends(quem)) -> dict:
    import compras_play as CP
    cid = q.conta.get("id")
    par = paralelo({"compras": lambda: TC.compras(cid), "saldo": lambda: TC.saldo(cid)})
    with banco.pre_carregar_estados(q.email, (CHAVE_PASSE, CHAVE_PASSE_PLANO, "trofeus", "setups_colecao", "perfil_jogador")):
        return {**_passe_desenho(q, _passe_doc(q), par["compras"].get()), "avatar_img": _avatar_img(None, _pg_salvo(q)), "saldo_tc": par["saldo"].get(), "venda": CP.aberta()}


class PasseResgateIn(BaseModel):
    nivel: int
    trilha: str


@app.post("/passe/resgatar")
def passe_resgatar(corpo: PasseResgateIn, q: Quem = Depends(quem)) -> dict:
    """Entrega o prêmio de um nível (uma vez). T$ vai para a Carteira; item vai para a Loja/editor."""
    import passe_batalha as PS
    import trader_carteira as TCA
    doc = _passe_doc(q)
    ok, msg = PS.pode_resgatar(doc, corpo.nivel, corpo.trilha)
    if not ok:
        raise HTTPException(400, msg)
    pr = PS.premio(corpo.nivel, corpo.trilha)
    cid = q.conta.get("id")
    ref = _passe_ref(doc, corpo.trilha, corpo.nivel)
    out = {"tipo": pr["tipo"]}
    if pr["tipo"] == "item":
        p = TC.produto(pr["id"])
        dado = TC.conceder_item(cid, pr["id"], "passe_" + hashlib.sha256(f"{cid}:{ref}".encode()).hexdigest()[:24], "passe")
        if dado and p:
            out.update(_previa_item(p))
        else:                                               # já tinha o item
            pr = PS.no_lugar()
            out["tipo"] = pr["tipo"]
    elif pr["tipo"] == "avatar":
        it = TC.item_avatar_do_bau(cid, ref, pr["raridade"], item=_passe_plano(q, doc)[1].get(ref))
        if it:
            out.update(_previa_item(it))
        else:
            pr = PS.no_lugar()
            out["tipo"] = pr["tipo"]
    elif pr["tipo"] == "fragmentos":
        import setups_dados as SD
        sid = _passe_plano(q, doc)[0].get(ref)
        fr = (SD.recompensa_bau(q.email, ref, "passe", int(pr["valor"]), sid) or {}).get("fragmentos") if sid else None
        if fr:
            out.update({"valor": pr["valor"], "nome": fr.get("nome"), "fragmentos": fr})
        else:                                               # nada a liberar: troca por T$
            pr = {"tipo": "ts", "valor": PS.TS_SEM_SETUP}
            out["tipo"] = "ts"
    if pr["tipo"] == "tc":
        TC.creditar(cid, int(pr["valor"]), "passe", "Ticker Pass", f"passe:{cid}:{doc['temp']}:{corpo.trilha}{corpo.nivel}", ref=ref)
        out["valor"] = pr["valor"]
    if pr["tipo"] == "ts":
        TCA.premio_ts(q.email, ref, float(pr["valor"]), f"Ticker Pass: nível {corpo.nivel}", cid)
        out["valor"] = pr["valor"]
    doc["resg"].append(f"{corpo.trilha}{corpo.nivel}")
    banco.sis_estado_gravar(q.email, CHAVE_PASSE, doc)
    return {**out, "passe": _passe_desenho(q, doc)}


def _passe_liberar(q: "Quem") -> dict:
    """Libera a trilha premium desta temporada (uma vez). Só a compra em dinheiro confirmada pela Google Play chama isto; TC não compra o Passe."""
    import passe_batalha as PS
    doc = _passe_doc(q)
    if not doc["premium"]:
        doc["premium"] = True
        banco.sis_estado_gravar(q.email, CHAVE_PASSE, doc)
    cid = q.conta.get("id")                                 # fora do "if": se a entrega falhou, a próxima confirmação entrega; quem já tem não ganha outro
    c = TC.conceder_item(cid, PS.ITEM_PREMIUM, _passe_req(cid), "passe")
    if c and c["estado"] == "estornada":                    # tinha sido reembolsado e comprou de novo
        banco._atualizar("tc_compras", {"id": c["id"]}, {"estado": "confirmada"})
    return {**_passe_desenho(q, doc), "avatar_img": _avatar_img(None, _pg_salvo(q))}


def _passe_req(cid: str) -> str:
    import passe_batalha as PS
    return "premium_" + hashlib.sha256(f"{cid}:{PS.ITEM_PREMIUM}".encode()).hexdigest()[:24]


def _passe_tirar(email: str, cid: str, temp: str) -> None:
    """Passe reembolsado na Google Play: fecha a trilha premium daquela temporada e, sem outro Passe pago, tira o Trono de Ouro e a jaqueta dourada."""
    import compras_play as CP
    import passe_batalha as PS
    doc = banco.sis_estado_ler(email, CHAVE_PASSE) or {}
    if doc.get("temp") == temp and doc.get("premium"):
        banco.sis_estado_gravar(email, CHAVE_PASSE, {**doc, "premium": False})
    if not any(x.get("produto") == CP.PASSE and x.get("estado") == "entregue" and x.get("temp") != temp for x in CP.minhas(email)):
        banco._atualizar("tc_compras", {"id": f"c_{_passe_req(cid)}"}, {"estado": "estornada"})
        pf = banco.sis_estado_ler(email, "perfil_jogador") or {}
        if (pf.get("personagem") or {}).get("jaqueta") == "ouro" and not any(c["produto_id"] == PS.JAQUETA for c in _pecas_do_passe(cid, TC.beneficios_ativos(cid))):
            pf["personagem"]["jaqueta"] = "original"
            banco.sis_estado_gravar(email, "perfil_jogador", pf)


# ------------------------------------------------------------------ compras com dinheiro (compras_play.py)
class CompraPlayIn(BaseModel):
    produto: str
    codigo: str = ""


@app.post("/compras/iniciar")
def compras_iniciar(b: CompraPlayIn, q: Quem = Depends(quem)) -> dict:
    """Antes de abrir a janela da Google Play: diz se esta conta pode comprar isto agora."""
    import compras_play as CP
    try:
        return CP.iniciar(q.email, q.conta["id"], b.produto, _passe_doc(q)["premium"])
    except CP.ErroCompra as e:
        raise HTTPException(400, str(e))


@app.post("/compras/confirmar")
def compras_confirmar(b: CompraPlayIn, q: Quem = Depends(quem)) -> dict:
    """O app traz o código que a Google Play deu; aqui se confere com o Google e se entrega."""
    import compras_play as CP
    try:
        r = CP.confirmar(q.email, q.conta["id"], b.produto, b.codigo, lambda: _passe_doc(q)["premium"], lambda: _passe_liberar(q), _passe_doc(q)["temp"])
    except CP.CompraDepois as e:
        return {"pendente": True, "msg": str(e)}
    except CP.ErroCompra as e:
        CG.anotar("compra_invalida")
        SEN.contar(q.email, "compra", {"produto": b.produto})
        raise HTTPException(400, str(e))
    return {**r, "passe": {**_passe_desenho(q, _passe_doc(q)), "avatar_img": _avatar_img(None, _pg_salvo(q))}} if b.produto == CP.PASSE else r


# ------------------------------------------------------------------ avisos no celular com o jogo fechado (empurrar.py)
class PushIn(BaseModel):
    aparelho: str
    idioma: str = "pt-BR"
    ligado: bool = True


@app.post("/avisos/aparelho")
def avisos_aparelho(b: PushIn, q: Quem = Depends(quem)) -> dict:
    """Liga ou desliga, neste aparelho, os avisos mandados pelo servidor."""
    import empurrar
    try:
        empurrar.registrar(q.email, b.aparelho, b.idioma) if b.ligado else empurrar.esquecer(q.email, b.aparelho)
    except ValueError as e:
        raise HTTPException(400, str(e))
    return {"ok": True}


def _trof_ultimo(q: "Quem", pid: str) -> dict | None:
    try:
        u = (banco.sis_estado_ler(q.email, CHAVE_TROFEUS) or {}).get("ult") or {}
        return u if u.get("id") == str(pid) else None
    except Exception:
        return None


_EST_FEITAS: dict[tuple[str, str], bool] = {}          # partidas cujas estatísticas de setup já foram tratadas por este processo (não repete leitura a cada consulta)


def _registrar_estatistica_setups(q: Quem, pid: str, p: dict, res: dict | None) -> None:
    """Estatísticas pessoais dos setups (ativações, entradas, resultado). Sem nenhuma ativação na partida: não toca no banco."""
    chave = (q.email, str(pid))
    if chave in _EST_FEITAS or "setups" not in p:      # partida de sala: o `p` público não traz o estado dos setups (ver _registrar_estatistica_sala)
        return
    try:
        import setups_dados as SD
        import setups_vivo as SV
        linhas = SV.estatistica_do_jogador(p, q.email, (res or {}).get("operacoes"))
        if linhas:
            SD.registrar_estatistica(q.email, str(pid), linhas)
        if len(_EST_FEITAS) > 4000:
            _EST_FEITAS.clear()
        _EST_FEITAS[chave] = True
    except Exception as e:
        banco.registrar_erro("api.setups_estatisticas", e)


def _registrar_estatistica_sala(q: Quem, pid: str, res: dict | None) -> None:
    """Partida de SALA (BATALHAR, desafio de amigo): a resposta da sala só leva a parte pública do estado, sem os sinais dos setups, então as estatísticas
    saem do estado completo da partida, lido do banco uma vez por pessoa e partida (o fim já foi decidido)."""
    if (q.email, str(pid)) in _EST_FEITAS:
        return
    try:
        completo = ((OL._row(pid) or {}).get("dados") or {}).get("p")
    except Exception as e:
        banco.registrar_erro("api.setups_estatisticas_sala", e)
        return
    if completo:
        _registrar_estatistica_setups(q, pid, completo, res)


def _extras_batalha(q: Quem, pid: str, p: dict, fz: dict, ativo: str) -> dict:
    """O que o Histórico de batalhas mostra de um duelo: o ativo, o placar, os setups dos dois, quem era o adversário e os troféus.
    Só depois do fim: durante a partida ninguém vê o que o outro levou."""
    out: dict = {"ts": int(time.time()), "ativo": "" if "oculto" in str(ativo).lower() else str(ativo)[:20]}
    try:
        if "setups" not in p:                              # partida de sala: o `p` público não traz os setups
            p = ((OL._row(pid) or {}).get("dados") or {}).get("p") or p
        st = p.get("setups") or {}

        def lado(e: str, pontos, pct) -> dict:
            return {"placar": round(float(pontos or 0), 2), **({"pct": pct} if pct is not None else {}), "setups": [[c, int(((st.get("nivel") or {}).get(e) or {}).get(c) or 1)] for c in (st.get("equip") or {}).get(e) or []]}
        dele = next(j for j in p["jogadores"] if j != q.email)
        pt = {bool(x["voce"]): x["pontos"] for x in fz["placar"]}
        pc = {bool(x["voce"]): x.get("pct_total") for x in fz["placar"]}
        quem_e = _lado_confronto(dele, p.get("bots") or {})
        ult = _trof_ultimo(q, pid) or {}
        out.update(eu=lado(q.email, pt.get(True), pc.get(True)), adv={**lado(dele, pt.get(False), pc.get(False)), "nome": quem_e["nome"], "avatar_img": quem_e["avatar_img"]},
                   trofeus=ult.get("delta"), res=ult.get("resultado") or ("empate" if any(x.get("empate") for x in fz["placar"]) else None))
    except Exception as e:
        banco.registrar_erro("api.historico_batalha", e)
    return out


@_uma_por_vez
def _registrar_ranking(q: Quem, pid: str, p: dict, fz: dict, res: dict | None, ativo: str = "") -> None:
    """Partida terminada no placar dos jogos (a regra de só contar partida online fica em jogos.registrar_trade).
    Partida contra BOT conta como qualquer outra: o bot vale, nos troféus, os do jogador mais o bônus do nível dele (p["bots"])."""
    try:
        meu = next(x for x in fz["placar"] if x["voce"])
        n = len(fz["placar"])
        fin = (res or {}).get("fin") or {}
        doc = banco.jogos_placar_ler(q.ator)
        doc, mudou = J.registrar_trade(doc, pid, meu["pontos"], len(fz["rodadas"]), TB.cfg_de(p).get("formato") or "",
                                       meu["pos"] if n > 1 else None, n, time.strftime("%Y-%m-%d %H:%M"),
                                       lucro=fin.get("pnl"), retorno=fin.get("pct_aposta"), qualidade=(res or {}).get("qualidade_nota"),
                                       ativo="" if "oculto" in str(ativo).lower() else ativo,
                                       bonus=((res or {}).get("bonus") or {}).get("pct"), empate=bool(meu.get("empate")))
        if mudou:
            banco.jogos_placar_gravar(q.ator, doc)
    except Exception as e:
        banco.registrar_erro("api.registrar_ranking", e)
    try:
        meu = next(x for x in fz["placar"] if x["voce"])
        n = len(fz["placar"])
        if n >= 2:
            import trofeus as TF
            iid = f"trade:{str(pid)[:40]}"
            if iid not in _trof_doc(q.email)["ids"] and not SEN.retida(q.email, iid):          # já lançada ou guardada: nem lê os assentos
                advs, bots = _assentos(pid, p, q.email)
                pl = 0.5 if meu.get("empate") else TF.placar_por_posicao(meu["pos"], n)
                _trof_registrar(q, "trade", pid, advs, pl, bots)
                if n == 2 and "jogadores" not in p:                  # sala online, uma vez por partida: o Sentinela observa
                    hoje = _trof_doc(q.email).get("dia") or {}
                    SEN.partida(q.email, pid, ((OL._row(pid) or {}).get("dados") or {}).get("p", {}).get("acoes") or [], next((e for e in advs if e not in bots), None), pl > 0.5,
                                any(x.get("operou") for x in fz["placar"] if not x["voce"]), hoje.get("pts") if hoje.get("id") == _agora_brt().date().isoformat() else 0)
    except Exception as e:
        banco.registrar_erro("api.trofeus_trade", e)
    _registrar_estatistica_setups(q, pid, p, res)
    try:                                                   # histórico pessoal (solo e online), só para o jogador ver suas partidas
        import historico_jogos as HJ
        velho = banco.sis_estado_ler(q.email, HJ.CHAVE_TRADE) or {}
        if not any(isinstance(h, dict) and h.get("id") == str(pid)[:40] for h in velho.get("itens") or []):
            meu = next(x for x in fz["placar"] if x["voce"])
            n = len(fz["placar"])
            fin = (res or {}).get("fin") or {}
            doc, mudou = HJ.anotar_trade(velho, pid, time.strftime("%Y-%m-%d %H:%M"), n, meu["pontos"], meu["pos"] if n > 1 else None,
                                         TB.cfg_de(p).get("formato") or "", fin.get("pnl"), fin.get("pct_aposta"), (res or {}).get("qualidade_nota"),
                                         _extras_batalha(q, pid, p, fz, ativo) if n == 2 else None)
            if mudou:
                banco.sis_estado_gravar(q.email, HJ.CHAVE_TRADE, doc)
    except Exception as e:
        banco.registrar_erro("api.historico_trade", e)


# ------------------------------------------------------------------ Trade Battle · solo
def _chave_solo(q: Quem, pid: str) -> str:
    return CHAVE_SOLO.format(h=banco._h_conta(q.email), pid=pid)


def _sincronizar_vivo(p: dict, cen: dict) -> None:
    """Partida ao vivo: diz ao motor quantos passos o mercado já fechou (ele nunca revela além disso nem encerra antes de ter todos)."""
    if (p.get("cfg") or {}).get("vivo"):
        p["vivo_n"] = int(cen.get("_vivo_n") or 0)


def _ler_solo(q: Quem, pid: str) -> tuple[dict, dict, dict]:
    d = banco.cfg_ler(_chave_solo(q, pid))
    if not d or not d.get("p"):
        raise HTTPException(404, "partida não encontrada")
    cen = TD.resolver(d["cen"], agora=_agora())
    _sincronizar_vivo(d["p"], cen)
    return d, d["p"], cen


def _gravar_solo(q: Quem, pid: str, d: dict) -> None:
    banco.cfg_gravar(_chave_solo(q, pid), d)


class _ConflitoSolo(Exception):
    """Alguém gravou a partida no meio da operação: refazer a partir do estado novo."""


def _ler_solo_tok(q: Quem, pid: str) -> tuple[dict, dict, dict, tuple]:
    """Como `_ler_solo`, mais a marca: (`atualizado` que a leitura viu, retrato do estado lido). A gravação só vale se ninguém gravou depois
    (compare-and-set), e o retrato diz se alguma coisa mudou desde a leitura (jogada ou relógio)."""
    r = banco._selecionar("config_sistema", {"id": _chave_solo(q, pid)[:80]}, ["dados", "atualizado"], limite=1)
    d = banco._de_js(r[0]["dados"]) if r else None
    if not d or not d.get("p"):
        raise HTTPException(404, "partida não encontrada")
    retrato = banco._js(d["p"])                            # tirado ANTES de sincronizar o ao vivo: se o mercado fechou um passo novo, isso conta como mudança
    cen = TD.resolver(d["cen"], agora=_agora())
    _sincronizar_vivo(d["p"], cen)
    return d, d["p"], cen, (str(r[0]["atualizado"]), retrato)


def _gravar_solo_se(q: Quem, pid: str, d: dict, marca: tuple) -> None:
    """Grava só se o estado ainda é o que foi lido. Sem isso, a consulta de cada segundo lia, a jogada gravava e a consulta gravava de volta o estado
    velho: a jogada do jogador sumia (confirmar a estratégia 'resetava'; zerar, comprar e vender 'não faziam nada' até o 2º clique)."""
    import seguranca as seg
    marca = marca[0]
    nova = seg.iso()
    if nova == marca:                                      # duas gravações no mesmo milissegundo: a marca precisa mudar sempre
        nova = seg.iso(seg.agora() + __import__("datetime").timedelta(milliseconds=1))
    if not banco._atualizar_n("config_sistema", {"id": _chave_solo(q, pid)[:80], "atualizado": marca}, {"dados": banco._js(d), "atualizado": nova}):
        raise _ConflitoSolo()


def _com_solo(q: Quem, pid: str, op):
    """Roda `op(d, p, cen, marca)` (ler, aplicar a jogada, gravar) e, se outra requisição gravou no meio, refaz com o estado novo."""
    for _ in range(8):
        d, p, cen, marca = _ler_solo_tok(q, pid)
        try:
            return op(d, p, cen, marca)
        except _ConflitoSolo:
            continue
    raise HTTPException(409, "A partida está muito movimentada agora. Tente de novo.")


_AV_MESA: dict = {}


def _avatares_mesa(q: Quem, pid: str, p: dict) -> dict:
    """{rótulo do placar: {src, cor}}: o personagem atual de cada assento, para a mesa (iframe) desenhar no topo e no gráfico.
    Lido uma vez por partida (cache do processo); quem não criou personagem ou é bot ganha um sorteado pelo nome. Nunca vai e-mail para a tela."""
    ch = (q.email, pid)
    if ch in _AV_MESA:
        return _AV_MESA[ch]
    out = {}
    try:
        import personagem as PG
        import perfis as PF
        if not p.get("jogadores"):                       # sala online: a visão `p` vem enxuta; os assentos estão no registro da sala (lido 1x por partida)
            p = ((OL._row(pid) or {}).get("dados") or {}).get("p") or p
        rot = TB._rotulos(p, q.email)
        for j in p.get("jogadores") or []:
            cfg = None
            if "@" in str(j):
                try:
                    cfg = PF.sanear(banco.sis_estado_ler(j, "perfil_jogador")).get("personagem")
                except Exception:
                    cfg = None
            out[rot[j]] = {"src": PG.uri(cfg or PG.de_bot(str(rot[j]))), "cor": "#34E85E"}
    except Exception as e:
        banco.registrar_erro("api.avatares_mesa", e)
        return {}
    if len(_AV_MESA) > 2000:
        _AV_MESA.clear()
    _AV_MESA[ch] = out
    return out


_MENTOR_CACHE: dict = {}


def _mentor_fim(q: Quem, pid: str, res: dict | None, livre: bool = False) -> dict | None:
    """Aba Mentor: o diagnóstico da partida (calculado uma vez pelo motor) + a memória das últimas partidas da conta.
    Banco: 1 leitura e, só na primeira vez de cada partida, 1 gravação (sis_estado "mentor_hist"); depois sai do cache do processo."""
    m = (res or {}).get("mentor")
    if not m:
        return None
    ch = (q.email, pid)
    if ch in _MENTOR_CACHE:
        return _MENTOR_CACHE[ch] if livre else _mentor_trava(q, pid, _MENTOR_CACHE[ch])
    import mentor as MT
    h = []
    try:
        doc = banco.sis_estado_ler(q.email, "mentor_hist") or {}
        ops = [o.get("pct") for o in (((res or {}).get("fin") or {}).get("ops") or []) if isinstance(o, dict)]
        h, novo = MT.registrar(doc.get("h"), pid, m.get("tags") or [], m.get("notas"), m.get("tipo"), ops, m.get("av"))
        if novo:
            banco.sis_estado_gravar(q.email, "mentor_hist", {"h": h})
    except Exception as e:
        banco.registrar_erro("api.mentor_hist", e)
    out = {**m, "padroes": {**MT.padroes(h), "numeros": MT.evolucao_numeros(h)}}
    if len(_MENTOR_CACHE) > 2000:
        _MENTOR_CACHE.clear()
    _MENTOR_CACHE[ch] = out
    return out if livre else _mentor_trava(q, pid, out)       # livre: partida do tutorial


CHAVE_MENTOR = "mentor_uso"                                # {"d": dia, "n": grátis usadas no dia, "ab": [partidas já abertas]}
_MENTOR_TRAVA = threading.Lock()


def _mentor_abrir(email: str, pid: str) -> None:
    """Libera a análise da partida sem gastar consulta grátis (a pessoa assistiu a um vídeo)."""
    if not 0 < len(pid) <= 40:
        return
    with _MENTOR_TRAVA:
        u = _mentor_uso(email)
        if pid not in u["ab"]:
            u["ab"] = (u["ab"] + [pid])[-200:]
            banco.sis_estado_gravar(email, CHAVE_MENTOR, u)


def _mentor_uso(email: str) -> dict:
    """Uso do Mentor hoje (vira à meia-noite de Brasília). As partidas já abertas continuam abertas nos outros dias."""
    doc = banco.sis_estado_ler(email, CHAVE_MENTOR) or {}
    hoje = TC._dia_bau()
    return {"d": hoje, "n": int(doc.get("n") or 0) if doc.get("d") == hoje else 0, "ab": list(doc.get("ab") or [])}


def _mentor_trava(q: Quem, pid: str, m: dict) -> dict:
    """A análise completa só sai depois de consultada (`/mentor/{pid}`). Antes disso vão as notas, para o card do resultado.
    Sem o que analisar (nenhuma operação) não há o que cobrar: sai aberta e não gasta consulta."""
    if not m.get("suficiente"):
        return m
    try:
        u = _mentor_uso(q.email)
    except Exception as e:
        banco.registrar_erro("api.mentor_uso", e)
        u = {"n": 0, "ab": []}
    if pid in u["ab"]:
        return m
    c = TC.config()["mentor"]
    return {"bloqueado": True, "pid": pid, "notas": m.get("notas"), "gratis": max(0, int(c["gratis_dia"]) - u["n"])}


@app.post("/mentor/{pid}")
def mentor_consultar(pid: str, q: Quem = Depends(quem)) -> dict:
    """Consulta ao Mentor sobre uma partida: as primeiras do dia são grátis, depois cada uma pede um vídeo premiado (quem libera é o aviso do
    Google, em `/anuncio/admob`). Não se paga com TickerCoins, que só compram aparência.
    A mesma partida abre quantas vezes a pessoa quiser, sem gastar outra."""
    try:
        _d, p, _c = _ler_solo(q, pid)
        res = (p.get("resultados") or {}).get(TB._chave(1, q.email)) if p.get("fase") == "fim" else None
    except HTTPException:
        res = (_sala(OL.ler, pid, q.email, _agora()).get("v") or {}).get("resultado")
    _mentor_fim(q, pid, res)
    m = _MENTOR_CACHE.get((q.email, pid))
    if not m:
        raise HTTPException(404, "O Mentor não tem uma análise desta partida.")
    cfg = TC.config()["mentor"]
    with _MENTOR_TRAVA:
        u = _mentor_uso(q.email)
        if m.get("suficiente") and pid not in u["ab"]:
            if u["n"] < int(cfg["gratis_dia"]):
                u["n"] += 1
            else:
                return {"acabou": True, "gratis_dia": int(cfg["gratis_dia"]), "anuncio": _anuncio(q)}
            u["ab"] = (u["ab"] + [pid])[-200:]
            banco.sis_estado_gravar(q.email, CHAVE_MENTOR, u)
    return {"mentor": m, "gratis": max(0, int(cfg["gratis_dia"]) - u["n"])}


def _sem_mentor(res: dict | None) -> dict | None:
    """O resultado da partida sem a análise do Mentor (ela só sai por `_mentor_fim`)."""
    return {k: v for k, v in res.items() if k != "mentor"} if isinstance(res, dict) else res


def _pagar_xp(q: Quem, pid: str, info: dict) -> dict:
    """XP da partida no progresso de estudo da conta, no fim da partida:
    uma vez por partida, com o cansaço do dia e a primeira vitória em dobro (TB.xp_do_dia), nunca TickerCoins. Falha aqui nunca derruba a partida."""
    n = int((info or {}).get("xp") or 0)
    try:
        def pagar(p: dict):
            p = dict(p)
            tx = dict(p.get("trader_xp") or {})
            if pid in tx:
                return None, {"xp": tx[pid]["xp"], "status": "pago", "dobro": bool(tx[pid].get("dobro"))}
            if n <= 0:
                return None, {"xp": 0, "status": "zero"}
            hoje = JO.hoje().isoformat()
            do_dia = [v for v in tx.values() if v.get("d") == hoje]
            venceu = bool(info.get("venceu"))
            c = TB.xp_do_dia(n, venceu, len(do_dia), any(v.get("v") for v in do_dia))
            j = JO.normalizar_jornada(p.get("jornada"))
            j["xp"] += c["xp"]
            j["xp_dia"][hoje] = int(j["xp_dia"].get(hoje, 0)) + c["xp"]
            tx[pid] = {"d": hoje, "xp": c["xp"], "v": venceu, "dobro": c["dobro"]}
            p["jornada"], p["trader_xp"] = j, tx
            return p, {"xp": c["xp"], "status": "pago", "dobro": c["dobro"]}
        return _alterar_progresso(q, pagar)
    except Exception as e:
        banco.registrar_erro("api.pagar_xp", e)
        return {"xp": 0, "status": "erro"}


def _estado_solo(q: Quem, pid: str, d: dict, p: dict, cen: dict, marca: tuple | None = None) -> dict:
    """Avança pelo relógio do servidor e devolve o que a tela desenha. No fim: lança o resultado na Carteira e no placar (uma vez).
    Com `marca` (leitura de `_ler_solo_tok`) a gravação é condicional e só acontece se algo mudou; sem ela (partida nova) grava direto."""
    agora = _agora()
    TB.avancar(p, agora, TD.por_id([cen]))
    try:                                                   # setups equipados: prazo do evento em curso e sinais do candle que acabou de fechar
        import setups_vivo as SV
        SV.processar(p, cen, agora)
    except Exception as e:
        banco.registrar_erro("api.setups_solo", e)
    if p["fase"] == "resultado":
        TB.proxima_rodada(p, agora)
    v = TB.visao(p, cen, agora, q.email)
    fim = p["fase"] == "fim"
    fechar = fim and not d.get("fechada")
    regravar = marca is None                               # partida nova: grava direto
    if marca is not None:
        d["p"] = p
        if fechar or banco._js(p) != marca[1]:             # consulta sem novidade não regrava (menos atropelo); a versão do motor não sobe em toda jogada, então compara o conteúdo
            _gravar_solo_se(q, pid, d, marca)              # perdeu para outra gravação? refaz tudo, ainda sem nenhum efeito colateral
    if fechar and p.get("tutorial"):                      # tutorial: nada entra no saldo do Trade, no ranking nem no XP (treino é só treino)
        d["fechada"] = True
        regravar = True
    elif fim and d.get("fechada") and not p.get("tutorial"):
        TCA.liquidar_seguro(p)                             # já fechada: relança o que ficou para trás (trava ocupada no fechamento); idempotente, não duplica
    elif fechar:
        TCA.liquidar_seguro(p)
        fz = TB.resumo_final(p, q.email)
        _registrar_ranking(q, pid, p, fz, (p.get("resultados") or {}).get(TB._chave(1, q.email)))
        d["xp_pago"] = _pagar_xp(q, pid, fz.get("xp") or {})
        d["fechada"] = True
        if p.get("torneio_hora"):                         # partida ao vivo: o lucro soma no Torneio da hora
            _trh_somar(q, p["torneio_hora"], pid, (((p.get("resultados") or {}).get(TB._chave(1, q.email)) or {}).get("fin") or {}).get("pnl"))
        regravar = True                                    # grava o fechamento (a jogada já estava gravada acima)
    if regravar:
        d["p"] = p
        _gravar_solo(q, pid, d)
    try:
        import setups_vivo as SV
        pub = {**p, "setup": SV.visao(p, q.email, agora)}  # o evento e as marcas dos sinais ativados (None se a partida não tem setups)
    except Exception as e:
        banco.registrar_erro("api.setups_solo_visao", e)
        pub = p
    args = TG.args_mesa(v, pub, d.get("estado") or {}, agora)
    args["avatares"] = _avatares_mesa(q, pid, p)
    if p.get("tutorial"):
        args["tutorial"] = True
    out = {"id": pid, "fase": p["fase"], "tela": args}
    if fim:
        res = (p.get("resultados") or {}).get(TB._chave(1, q.email))
        out["fim"] = {"resultado": _sem_mentor(res), "revelado": TB.revelacao(p, cen), "final": TB.resumo_final(p, q.email), "xp": d.get("xp_pago"), "adversario": TB.leitura_adversario(p, q.email), "mentor": _mentor_fim(q, pid, res, livre=bool(p.get("tutorial")))}
    return _com_etag(out)


def _exigir_setups(q) -> None:
    """Para entrar em qualquer partida a pessoa precisa ter as 3 cartas equipadas (de qualquer tipo)."""
    try:
        import setups_dados as SD
        import setups as SU
        n = len(set(SD.equipados(q.email)))
    except Exception as e:
        banco.registrar_erro("api.exigir_setups", e)
        return                                           # falha de leitura não trava o jogo
    if n < SU.MAX_EQUIPADOS:
        raise HTTPException(409, "Complete os 3 setups da sua mesa antes de jogar (Minha Mesa).")


class NovaPartida(BaseModel):
    corrida: str = "rapida"
    tutorial: bool = False


def _cenario_tutorial(corrida: str) -> tuple[dict, int]:
    """Gráfico do tutorial: um que SOBE com clareza depois da análise (quem compra, aprende lucrando)."""
    melhor = None
    for _ in range(40):
        sem = MJ.nova_semente()
        cen = TD.escolher_corrida(corrida, sem)
        cs, n = cen["candles"], cen["n_analise"]
        if len(cs) <= n + 5:
            continue
        sobe = cs[-1]["c"] / cs[n]["o"] - 1
        if melhor is None or sobe > melhor[0]:
            melhor = (sobe, cen, sem)
        if sobe > 0.015:
            break
    if melhor is None:
        raise TB.ErroTrader("Sem gráfico para o tutorial agora.")
    return melhor[1], melhor[2]


@app.post("/trade/solo")
def trade_solo_nova(d: NovaPartida, q: Quem = Depends(quem)) -> dict:
    if d.corrida not in TB.CORRIDAS:
        raise HTTPException(400, "duração inválida")
    _exigir_tempo(q)
    corrida = TB.corrida_aberta(d.corrida)
    if d.tutorial:                                                     # tutorial: gráfico que sobe, sem dinheiro, sem setups, sem XP nem ranking
        try:
            cen, semente = _cenario_tutorial("rapida")
            pid = uuid.uuid4().hex[:10]
            p = TB.nova_partida(cen, cen["tf"], [q.email], _agora(), pid=pid, apostas={q.email: {**TCA.capital_corrida(q.email), "trade": False, "tutorial": True}}, corrida="rapida")
        except TB.ErroTrader as e:
            _erro(e, 409)
        p["tutorial"] = True
        try:                                                           # a estratégia já vem como "Subir": o tutorial começa direto no gráfico andando
            TB.salvar_estrategia(p, q.email, {"direcao": "alta", "tipo": "continuacao"}, None, cen["candles"][cen["n_analise"] - 1]["c"], _agora())
        except TB.ErroTrader as e:
            banco.registrar_erro("api.tutorial_estrategia", e)
        reg = {"p": p, "cen": TD.referencia_corrida(cen, semente), "estado": {}}
        return _estado_solo(q, pid, reg, p, cen)
    _exigir_setups(q)
    semente = MJ.nova_semente()
    try:
        cen = TD.escolher_corrida(corrida, semente)
        apostas = {q.email: TCA.capital_corrida(q.email, q.conta.get("id"))}
        pid = uuid.uuid4().hex[:10]
        p = TB.nova_partida(cen, cen["tf"], [q.email], _agora(), pid=pid, apostas=apostas, corrida=corrida)
    except TCA.SemSaldo as e:
        _erro(e, 409)
    except TB.ErroTrader as e:
        _erro(e, 409)
    try:                                                   # os setups equipados valem também no solo, congelados no começo (trocar na central não muda esta partida)
        import setups_dados as SD
        import setups_vivo as SV
        p["setups"] = SV.iniciar([q.email], {q.email: SD.equipados(q.email)}, {q.email: SD.niveis_equipados(q.email)})
    except Exception as e:
        banco.registrar_erro("api.setups_solo_inicio", e)
    reg = {"p": p, "cen": TD.referencia_corrida(cen, semente), "estado": {}}
    return _estado_solo(q, pid, reg, p, cen)


class NovaVivo(BaseModel):
    moeda: str = ""


@app.post("/trade/vivo")
def trade_vivo_nova(d: NovaVivo, q: Quem = Depends(quem)) -> dict:
    """Trade Battle AO VIVO (mercado do jogo, moedas fictícias): gráfico de 30 s, 60 candles = 30 min, cada candle se formando junto com o mercado (passos de 1 s). A largada tem 10 s
    com o gráfico rolando. Depois de criada, usa as mesmas rotas da partida solo (/trade/solo/{pid}...)."""
    _exigir_tempo(q)
    import trader_vivo as TV
    moeda = d.moeda.upper()
    if moeda not in TV.MOEDAS:                             # sem escolha (ou app antigo, com moeda de mercado): sorteia
        moeda = random.choice(TV.MOEDAS)
    _exigir_setups(q)
    hora = _trh_hora()
    if not _trh_inscrito(q, hora):
        raise HTTPException(409, f"Entre no Torneio desta hora ({TRH_ENTRADA} TC) para jogar ao vivo.")
    agora = _agora()
    M = TV.ancora(agora)
    try:
        cen = TV.cenario(moeda, M, agora)
    except MJ.SemDados as e:
        raise HTTPException(503, f"Sem dados do mercado agora ({e}). Tente de novo em instantes.")
    try:
        apostas = {q.email: TCA.capital_corrida(q.email, q.conta.get("id"))}
        pid = uuid.uuid4().hex[:10]
        p = TB.nova_partida(cen, cen["tf"], [q.email], agora, pid=pid, apostas=apostas, corrida=TV.FORMATO, t_analise_s=TB.T_ESTRATEGIA_VIVO_S, t_ancora=M)
    except TCA.SemSaldo as e:
        _erro(e, 409)
    except TB.ErroTrader as e:
        _erro(e, 409)
    p["vivo_n"] = int(cen["_vivo_n"])
    p["torneio_hora"] = hora                               # o lucro desta partida soma no Torneio da hora em que ela começou
    try:                                                   # os setups equipados valem também ao vivo (sem pausa: o mercado não para)
        import setups_dados as SD
        import setups_vivo as SV
        p["setups"] = SV.iniciar([q.email], {q.email: SD.equipados(q.email)}, {q.email: SD.niveis_equipados(q.email)})
    except Exception as e:
        banco.registrar_erro("api.setups_vivo_inicio", e)
    reg = {"p": p, "cen": TV.referencia(cen, moeda, M), "estado": {}}
    return _estado_solo(q, pid, reg, p, cen)


# ---- TORNEIO DA HORA (o modo Ao vivo): começa toda hora cheia (horário de Brasília) e termina às hh:59:59, com ou sem jogadores.
# Entrada de 10 TC por hora; dentro da hora a pessoa joga quantas partidas ao vivo quiser e o lucro delas soma. Vence quem tiver mais lucro.
TRH_ENTRADA = 10
TRH_LIMITE_MIN = 50                          # entrada só até hh:49:59; depois, "começa em breve" até a próxima hora
CHAVE_TRH = "trh|{hora}|{h}"                 # {email, lucro, partidas, pids, entrou}


def _trh_hora(delta_h: int = 0) -> str:
    from datetime import timedelta
    return (_agora_brt() + timedelta(hours=delta_h)).strftime("%Y-%m-%dT%H")


def _trh_restante_s() -> int:
    a = _agora_brt()
    return max(0, 3600 - (a.minute * 60 + a.second))


def _trh_aberto() -> bool:
    return _agora_brt().minute < TRH_LIMITE_MIN


def _trh_inscrito(q: "Quem", hora: str) -> bool:
    try:
        return bool(banco.cfg_ler(CHAVE_TRH.format(hora=hora, h=banco._h_conta(q.email))))
    except Exception:
        return False


def _trh_somar(q: "Quem", hora: str, pid: str, pnl) -> None:
    try:
        chave = CHAVE_TRH.format(hora=hora, h=banco._h_conta(q.email))
        r = banco.cfg_ler(chave) or {}
        if not r or pid in (r.get("pids") or []):
            return
        banco.cfg_gravar(chave, {**r, "lucro": round(float(r.get("lucro") or 0) + float(pnl or 0), 2), "partidas": int(r.get("partidas") or 0) + 1,
                                 "pids": [*(r.get("pids") or []), pid][-50:]})
    except Exception as e:
        banco.registrar_erro("api.torneio_hora_somar", e)


def _trh_classificacao(hora: str) -> list[dict]:
    try:
        rs = [r["dados"] for r in banco._cfg_prefixo(f"trh|{hora}|", 5000)]
    except Exception:
        rs = []
    fora = contas.fora_do_ranking()
    return sorted((r for r in rs if r.get("email") not in fora), key=lambda r: (-float(r.get("lucro") or 0), r.get("entrou") or ""))


@app.get("/torneio/hora")
def torneio_hora(q: Quem = Depends(quem)) -> dict:
    """O Torneio da hora: quanto falta, se você entrou, a classificação (lucro somado na hora) e o vencedor da hora anterior."""
    hora = _trh_hora()
    perfis = _rk_perfis()
    cl = _trh_classificacao(hora)
    linhas = [_rk_linha(i, r.get("email") or "", perfis, q.email, r.get("lucro") or 0, {"partidas": r.get("partidas") or 0}) for i, r in enumerate(cl, 1)]
    ant = _trh_classificacao(_trh_hora(-1))
    venc = _rk_linha(1, ant[0].get("email") or "", perfis, q.email, ant[0].get("lucro") or 0) if ant else None
    return {"hora": hora, "inicio": hora[-2:] + ":00", "fim": hora[-2:] + ":59:59", "restante_s": _trh_restante_s(), "entrada": TRH_ENTRADA,
            "inscrito": _trh_inscrito(q, hora), "aberto": _trh_aberto(), "limite": hora[-2:] + ":49:59", "total": len(linhas), "linhas": linhas[:100], "eu": next((x for x in linhas if x["eu"]), None),
            "anterior": venc}


@app.post("/torneio/hora/entrar")
def torneio_hora_entrar(q: Quem = Depends(quem)) -> dict:
    """Entra no Torneio desta hora pagando a entrada (uma vez por hora: a chave do débito impede cobrar duas vezes)."""
    _torneios_ligados()
    hora = _trh_hora()
    if _trh_inscrito(q, hora):
        return torneio_hora(q)
    if not _trh_aberto():
        raise HTTPException(409, "As entradas deste torneio já fecharam (até hh:49:59). O próximo começa na hora cheia.")
    cid = q.conta.get("id")
    try:
        TC.debitar(cid, TRH_ENTRADA, "torneio:hora", f"Entrada no Torneio das {hora[-2:]}h", f"trh:{cid}:{hora}", hora)
    except TC.SaldoInsuficiente:
        raise HTTPException(409, f"Você precisa de {TRH_ENTRADA} TC para entrar no Torneio.")
    banco.cfg_gravar(CHAVE_TRH.format(hora=hora, h=banco._h_conta(q.email)),
                     {"email": q.email, "lucro": 0, "partidas": 0, "pids": [], "entrou": time.strftime("%Y-%m-%dT%H:%M:%S")})
    return torneio_hora(q)


# ---- Consulta INCREMENTAL da partida (Etapa 2). O servidor sempre monta o estado completo (a verdade é dele) e decide o que ENVIAR:
#   · cliente sem parâmetros (app antigo) ........ resposta completa, igual a antes (mais o campo `e`);
#   · `e` igual ao estado atual .................. resposta mínima {sem_mudanca, e, vol:{seg, prox_ms}} (nada de candles);
#   · mudou, e o cliente declara `n`, `u`, `fk` ... estado completo, mas só com a CAUDA dos candles (a partir do último que o cliente tem);
#   · qualquer divergência (candles a menos, soma diferente, outra fase/rodada, fim da partida) ... resposta completa: o cliente nunca fica com dado incompleto.
# `e` é um hash do estado SEM os campos que mudam a cada segundo (seg, prox_ms), que vão sempre em `vol`.
_VOLATEIS_TELA = ("seg", "prox_ms")


def _etag_tela(tela: dict) -> str:
    import hashlib
    base = {k: v for k, v in tela.items() if k not in _VOLATEIS_TELA}
    return hashlib.md5(json.dumps(base, sort_keys=True, separators=(",", ":"), default=str).encode(), usedforsecurity=False).hexdigest()[:16]


def _soma_candle(c: dict) -> float:
    return round(float(c.get("o", 0)) + float(c.get("h", 0)) + float(c.get("l", 0)) + float(c.get("c", 0)), 6)


def _com_etag(out: dict) -> dict:
    """Marca a resposta completa com a versão do estado (`e`). Respostas de jogadas também levam, para o cliente já consultar de forma incremental depois."""
    tela = out.get("tela")
    if isinstance(tela, dict) and out.get("fase") != "fim" and "fim" not in out and "candles" in tela:
        out["e"] = _etag_tela(tela)
    return out


def _enxuga(out: dict, e: str | None, n: int | None, u: float | None, fk: str | None) -> dict:
    tela = out.get("tela")
    if "e" not in out or not isinstance(tela, dict):
        return out                                                 # fim da partida e telas sem candles: sempre completo
    et = out["e"]
    if e and e == et:
        return {k: out[k] for k in ("estado", "id", "fase", "e", "emotes") if k in out} | {"sem_mudanca": True, "vol": {k: tela.get(k) for k in _VOLATEIS_TELA}}
    cs = tela["candles"]
    if n and u is not None and fk and fk == tela.get("fase_key") and 2 <= n <= len(cs) and abs(_soma_candle(cs[n - 2]) - u) < 1e-4:
        t2 = {k: v for k, v in tela.items() if k not in ("candles", "avatares")}   # avatares não mudam na partida: o app guarda os da resposta completa
        t2.update(candles_desde=n - 1, candles_cauda=cs[n - 1:], candles_total=len(cs))
        return {**out, "tela": t2}
    return out


@app.get("/trade/solo/{pid}")
def trade_solo_ver(pid: str, q: Quem = Depends(quem), e: str | None = None, n: int | None = None, u: float | None = None, fk: str | None = None) -> dict:
    return _enxuga(_com_solo(q, pid, lambda d, p, cen, m: _estado_solo(q, pid, d, p, cen, m)), e, n, u, fk)


class Estrategia(BaseModel):
    """A leitura antes da partida saiu do jogo. O endereço continua para o app antigo não dar erro ao confirmar, mas a direção e os desenhos não valem
    mais nada: senão, quem não atualizou o app levaria um bônus que os outros não têm."""
    direcao: str | None = None
    tipo: str | None = None
    marcas: dict | None = None


SEM_LEITURA = {"direcao": None, "tipo": "aguardar"}


@app.post("/trade/solo/{pid}/estrategia")
def trade_solo_estrategia(pid: str, e: Estrategia, q: Quem = Depends(quem)) -> dict:
    def op(d, p, cen, m):
        TB.avancar(p, _agora())
        if p["fase"] == "analise":                                                 # depois da largada não há nada a confirmar: só devolve a partida
            TB.salvar_estrategia(p, q.email, SEM_LEITURA, None, cen["candles"][cen["n_analise"] - 1]["c"], _agora())
        return _estado_solo(q, pid, d, p, cen, m)
    return _com_solo(q, pid, op)


class Acao(BaseModel):
    dados: dict                          # mesmo formato da tela atual: {aid, tipo, direcao, q, preco, stop, alvo, dist, qual}


@app.post("/trade/solo/{pid}/acao")
def trade_solo_acao(pid: str, a: Acao, q: Quem = Depends(quem)) -> dict:
    def op(d, p, cen, m):
        try:
            TB.registrar_acao(p, cen, q.email, TG.acao_de(a.dados), _agora())
        except TB.ErroTrader as x:
            _erro(x)
        return _estado_solo(q, pid, d, p, cen, m)
    return _com_solo(q, pid, op)


class Motivo(BaseModel):
    motivo: str


@app.post("/trade/solo/{pid}/motivo")
def trade_solo_motivo(pid: str, b: Motivo, q: Quem = Depends(quem)) -> dict:
    """"Por que entrou?": resposta de um toque, guardada só para o Mentor (não muda pontuação, saldo nem ranking)."""
    def op(d, p, cen, m):
        try:
            TB.registrar_motivo(p, q.email, b.motivo, _agora())
        except TB.ErroTrader as x:
            _erro(x)
        return _estado_solo(q, pid, d, p, cen, m)
    return _com_solo(q, pid, op)


class DecisaoSetup(BaseModel):
    acao: str
    q: float | None = None


@app.post("/trade/solo/{pid}/setup")
def trade_solo_setup(pid: str, b: DecisaoSetup, q: Quem = Depends(quem)) -> dict:
    """Aceitar (ordem a mercado pelo sistema atual, na quantidade `q` da boleta) ou recusar o setup ativado. O prazo é o do servidor."""
    import setups_vivo as SV
    if b.acao not in ("aceitar", "recusar"):
        raise HTTPException(400, "Escolha aceitar ou recusar.")
    def op(d, p, cen, m):
        agora = _agora()
        TB.avancar(p, agora, TD.por_id([cen]))
        try:
            SV.decidir(p, cen, q.email, b.acao == "aceitar", b.q, agora)
        except TB.ErroTrader as x:
            _erro(x)
        return _estado_solo(q, pid, d, p, cen, m)
    return _com_solo(q, pid, op)


_ABAS_RELATORIO = """<style>
html,body{margin:0;background:transparent;font-family:'Source Sans 3','Source Sans Pro',system-ui,sans-serif;color:#fff}
section[role=dialog]{padding:14px 12px 16px;min-height:100vh;box-sizing:border-box}
.ab{display:flex;gap:6px;margin:4px 0 10px}.ab button{flex:1;padding:8px 4px;border-radius:12px;border:1.5px solid #5B4BD6;background:#1B1460;
color:#D9D4F7;font:800 13px inherit;font-family:inherit}.ab button.on{background:linear-gradient(90deg,#7C5CFF,#B06BFF);color:#fff;border-color:#B9A8FF}
.pn{display:none}.pn.on{display:block}
</style>"""


TEMPOS_VIVO = ("1m", "5m", "15m", "1h")


def _contexto_vivo(ref: dict | None, tf: str, n: int = 200) -> dict:
    """Gráfico de CONTEXTO da partida ao vivo, só para olhar: a mesma moeda e a mesma escala de preço, em outro tempo gráfico (1m, 5m, 15m ou 1h), com o candle
    em formação. Só mercado já acontecido (nada do futuro) e não toca na partida: desenhos, ordens, setups e pontuação seguem nos candles de 30 s."""
    v = (ref or {}).get("vivo")
    if not v or v["moeda"] not in MJ.MOEDAS:
        raise HTTPException(400, "O gráfico de contexto só existe no modo Ao vivo.")
    if tf not in TEMPOS_VIVO:
        raise HTTPException(400, "Tempo gráfico inválido (1m, 5m, 15m ou 1h).")
    try:
        r = MJ.candles(v["moeda"], tf, max(30, min(300, int(n))))
    except MJ.SemDados as e:
        raise HTTPException(503, f"{e}. Tente de novo em instantes.")
    e = float(v.get("escala") or 1.0)
    velas = [{"t": c["t"][11:16], "o": round(c["o"] * e, 4), "h": round(c["h"] * e, 4), "l": round(c["l"] * e, 4), "c": round(c["c"] * e, 4), "v": c["v"],
              "fechado": c["fechado"]} for c in r["candles"]]
    return {"moeda": v["moeda"], "tf": tf, "candles": velas, "atrasado": r["atrasado"]}


@app.get("/trade/solo/{pid}/contexto")
def trade_solo_contexto(pid: str, tf: str = "5m", q: Quem = Depends(quem)) -> dict:
    d = banco.cfg_ler(_chave_solo(q, pid))
    if not d or not d.get("p"):
        raise HTTPException(404, "partida não encontrada")
    return _contexto_vivo(d.get("cen"), tf)


@app.get("/trade/salas/{pid}/contexto")
def sala_contexto(pid: str, tf: str = "5m", q: Quem = Depends(quem)) -> dict:
    _sala(OL.jogadores_da_partida, pid, q.email)            # só quem está na partida
    return _contexto_vivo(((OL._row(pid) or {}).get("dados") or {}).get("cen"), tf)


@app.get("/trade/solo/{pid}/relatorio")
def trade_solo_relatorio(pid: str, q: Quem = Depends(quem)) -> dict:
    """Relatório do fim da partida corrida, o mesmo do app antigo (trader_relatorio): topo, e as abas Resumo, Operações e Raio-X.
    Devolve uma página HTML pronta para o app mostrar."""
    import trader_relatorio as TR
    d, p, cen = _ler_solo(q, pid)
    if p.get("fase") != "fim":
        raise HTTPException(400, "A partida ainda não terminou.")
    res = (p.get("resultados") or {}).get(TB._chave(1, q.email))
    if not res:
        raise HTTPException(404, "Sem resultado para esta partida.")
    xp = d.get("xp_pago") or {}
    return {"html": _pagina_relatorio(res, TB.revelacao(p, cen), xp), "dados": _dados_relatorio(res, TB.revelacao(p, cen), xp)}


def _dados_relatorio(res: dict, revelado: dict | None, xp: dict) -> dict:
    import trader_relatorio as TR
    return TR.dados(res, revelado, int(xp.get("xp") or 0) if xp.get("status") == "pago" else None, TB.explicar_mesa(res))


def _pagina_relatorio(res: dict, revelado: dict | None, xp: dict) -> str:
    """Página HTML do relatório (topo + abas Resumo, Operações e Raio-X), a mesma do app antigo."""
    import trader_relatorio as TR
    xp_txt = f"⭐ +{int(xp.get('xp') or 0)} XP nesta partida" if xp.get("status") == "pago" and xp.get("xp") else ""
    paineis = (("Resumo", TR.html_resumo(res, revelado, xp_txt)), ("Operações", TR.html_operacoes(res)), ("Raio-X", TR.html_raiox(TB.explicar_mesa(res))))
    botoes = "".join(f"<button class='{'on' if i == 0 else ''}' onclick='ab({i})'>{n}</button>" for i, (n, _) in enumerate(paineis))
    corpo = "".join(f"<div class='pn{' on' if i == 0 else ''}'>{h}</div>" for i, (_, h) in enumerate(paineis))
    js = ("<script>function ab(i){document.querySelectorAll('.ab button').forEach((b,k)=>b.classList.toggle('on',k===i));"
          "document.querySelectorAll('.pn').forEach((p,k)=>p.classList.toggle('on',k===i))}</script>")
    return ("<!doctype html><html lang='pt-BR'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>"
            + _ABAS_RELATORIO + TR.CSS + "</head><body><section role='dialog'>" + TR.html_topo()
            + f"<div class='ab'>{botoes}</div>{corpo}</section>{js}</body></html>")


# ------------------------------------------------------------------ Trade Battle · partidas online (X1)
def _sala(fn, *args):
    try:
        return fn(*args)
    except OL.ForaDaSala as e:
        intruso = next((a for a in args if isinstance(a, str) and "@" in a), None)
        if intruso:
            CG.anotar("partida_alheia")
            SEN.contar(intruso, "porta", {"onde": "partida de outra pessoa"})
        _erro(e)
    except (OL.ErroSala, TB.ErroTrader) as e:
        _erro(e)


class Busca(BaseModel):
    corrida: str = "rapida"


@app.post("/trade/fila")
def trade_fila_entrar(b: Busca, q: Quem = Depends(quem)) -> dict:
    """Procurar adversário online (1 contra 1). Quem estiver procurando a mesma duração ao mesmo tempo se encontra e a partida começa na hora."""
    _exigir_tempo(q)
    _exigir_setups(q)
    _acertar_pendentes(q)
    pergunta = SEN.precisa_validar(q.email)
    if pergunta:
        return {"estado": "validar", **pergunta}
    t0 = time.time()
    r = _sala(OL.buscar, q.email, TB.corrida_aberta(b.corrida), _agora())
    if time.time() - t0 > 3:
        print(f"[lento] POST /trade/fila levou {time.time() - t0:.1f}s -> {r.get('estado')}", flush=True)
    return r


@app.get("/trade/fila")
def trade_fila(q: Quem = Depends(quem)) -> dict:
    """Chamado a cada 2 s enquanto procura. {'estado': 'partida'|'fila'|'fora'|'expirou', 'id'?}"""
    t0 = time.time()
    r = _sala(OL.consultar_busca, q.email, _agora())
    if time.time() - t0 > 3:                                  # aparece nos logs do servidor: a busca está lenta (banco, servidor dormindo...)
        print(f"[lento] GET /trade/fila levou {time.time() - t0:.1f}s -> {r.get('estado')}", flush=True)
    return r


@app.post("/trade/fila/sair")
def trade_fila_sair(q: Quem = Depends(quem)) -> dict:
    _sala(OL.sair_da_busca, q.email, _agora())
    return {"ok": True}


def _avatares_iniciais() -> list:
    import avatares as AV
    import perfis as PF
    return [a["id"] for a in AV.CATALOGO if (a.get("desbloqueio") or {}).get("tipo") == "inicial"] or [PF.AVATAR_PADRAO]


# o que cada jogador da casa usa (um em dez para cada posição); o primeiro de cada lista é o grátis
_ANIMACOES = {"golpe": ("energia",) * 4 + ("touro",) * 2 + ("urso",) * 2 + ("foguete", "sino"),
              "comemoracao": ("punhos",) * 4 + ("grafico",) * 2 + ("dinheiro",) * 2 + ("estatua", "danca")}


def _animacoes_de(email: str, bots: dict) -> dict:
    """As animações (só visuais) da pessoa: a do setup ("golpe") e a de quando ela vence ("comemoracao"). O jogador da casa tem sempre as mesmas,
    sorteadas pelo nome."""
    if email in bots:
        return {k: v[int(hashlib.sha256(f"{k}|{bots[email].get('nome')}".encode()).hexdigest()[:8], 16) % 10] for k, v in _ANIMACOES.items()}
    try:
        em_uso = TC.equipado(email)
        return {k: str(((TC._POR_ID.get(em_uso.get(k) or "") or {}).get("efeito") or {}).get(k) or v[0]) for k, v in _ANIMACOES.items()}
    except Exception as e:
        banco.registrar_erro("api.animacoes", e)
        return {k: v[0] for k, v in _ANIMACOES.items()}


def _lado_confronto(email: str, bots: dict) -> dict:
    """Um lado da tela de confronto: nome, avatar e divisão. O adversário do jogo (bot) vem marcado em `bot`, com o nível de
    dificuldade: a tela avisa que ele não é uma pessoa. O avatar é sorteado pelo nome, sempre o mesmo para o mesmo bot."""
    import bots as BOTS
    import perfis as PF
    import trofeus as TF
    if email in bots:
        b = bots[email]
        nome = str(b.get("nome") or "Jogador")
        t = int(b.get("trofeus") or 0)
        av = _avatar_bot(nome)
    else:
        try:
            pf = PF.sanear(banco.sis_estado_ler(email, "perfil_jogador"))
            nome = pf["nome"] or pf["usuario"] or "Jogador"
            av = _avatar_img(None, pf.get("personagem"))
        except Exception:
            nome, av = "Jogador", ""
        t = int(_trof_doc(email)["trade"]["t"])
    dv = TF.divisao(t)
    return {"nome": nome, "avatar_img": av, "trofeus": t, "divisao": {k: dv[k] for k in ("id", "nome", "cor", "nivel")},
            "vitrine": [] if email in bots else _cb_vitrine_de(email), **_animacoes_de(email, bots),
            **({"bot": True, "bot_nivel": (BOTS.NIVEL.get(bots[email].get("nivel")) or {}).get("nome", "")} if email in bots else {})}


@app.get("/trade/salas/{pid}/confronto")
def sala_confronto(pid: str, q: Quem = Depends(quem)) -> dict:
    """Quem joga esta partida (para a tela de confronto antes do duelo): você e o adversário, com nome, avatar e divisão. Só para quem está nela."""
    jogs, bots = _sala(OL.jogadores_da_partida, pid, q.email)
    if q.email not in jogs:
        raise HTTPException(403, "Você não está nesta partida.")
    # o clã aparece embaixo do nome; o do adversário, só quando é público
    com_cla = lambda j: {**_lado_confronto(j, bots), "cla": None if j in bots else (_perfil_cla(j) or {}).get("nome")}
    return {"voce": com_cla(q.email), "adversarios": [com_cla(j) for j in jogs if j != q.email]}


@app.get("/trade/salas/{pid}")
def sala_ver(pid: str, tarefas: BackgroundTasks, q: Quem = Depends(quem), e: str | None = None, n: int | None = None, u: float | None = None, fk: str | None = None) -> dict:
    """Partida ("jogo": o que a mesa desenha, como na partida solo), "sala" (o adversário ainda não entrou) ou "cancelada".
    No fim: placar dos jogos e XP (uma vez por partida, como no app antigo). Parâmetros e/n/u/fk: consulta incremental (ver _enxuga)."""
    r = _sala_resposta(pid, q)
    if r.get("fase") == "fim":
        tarefas.add_task(_acertar_outros, pid, q.email)
    return _enxuga(r, e, n, u, fk)


# ---- o resultado da partida é lançado para todos, mesmo para quem saiu, fechou o app ou perdeu a internet antes do fim
_ACERTADAS: dict[tuple[str, str], bool] = {}


def _marcar_acertada(q: Quem, pid: str) -> None:
    chave = (str(pid), q.email)
    iid = f"trade:{str(pid)[:40]}"
    if chave in _ACERTADAS or (iid not in _trof_doc(q.email)["ids"] and not SEN.retida(q.email, iid)):      # se os troféus falharam, a partida continua pendente
        return
    try:
        OL.acertada(pid, q.email)
    except Exception as e:
        banco.registrar_erro("api.acertar_partida", e)
        return
    if len(_ACERTADAS) > 5000:
        _ACERTADAS.clear()
    _ACERTADAS[chave] = True


def _acertar_outros(pid: str, email: str) -> None:
    """Quem ficou até o fim viu o resultado: lança também o de quem não está mais na partida."""
    try:
        jogs, bots = OL.jogadores_da_partida(pid, email)
        for j in jogs:
            if j == email or j in bots or (str(pid), j) in _ACERTADAS:
                continue
            c = banco.sis_conta_por_email(j)
            if c:
                _sala_resposta(pid, Quem(conta=c, email=j, token=""))
    except Exception as e:
        banco.registrar_erro("api.acertar_outros", e)


def _acertar_pendentes(q: Quem) -> None:
    """Lança as partidas que acabaram enquanto a pessoa estava fora. Nunca derruba quem chamou."""
    try:
        for pid in OL.pendentes(q.email):
            r = _sala_resposta(pid, q)                     # quem lança segura a trava da conta
            if r.get("estado") == "cancelada":
                OL.acertada(pid, q.email)
    except Exception as e:
        banco.registrar_erro("api.acertar_pendentes", e)


def _sala_resposta(pid: str, q: Quem, dados: dict | None = None) -> dict:
    """Resposta da partida. `dados` = estado que uma ação acabou de gravar: a resposta sai dele (sem reler o banco), então a jogada responde mais rápido."""
    agora = _agora()
    b = _sala(OL.ler, pid, q.email, agora, dados)
    if b.get("estado") != "jogo":
        return b
    v, p = b["v"], b["p"]
    out = {"estado": "jogo", "id": pid, "fase": p["fase"], "tela": TG.args_mesa(v, p, {}, agora), "emotes": b.get("emotes") or []}
    out["tela"]["avatares"] = _avatares_mesa(q, pid, p)
    if p["fase"] == "fim" and v.get("final"):
        with travas.de(f"conta|{q.email}", 30):              # a consulta dela e a do adversário podem chegar juntas: um lançamento por vez
            _registrar_ranking(q, pid, p, v["final"], v.get("resultado"), ativo=(v.get("revelado") or {}).get("ticker") or "")
            _registrar_estatistica_sala(q, pid, v.get("resultado"))
            xp = _pagar_xp(q, pid, (v["final"] or {}).get("xp") or {})
            _marcar_acertada(q, pid)
        out["fim"] = {"xp": xp, "placar": (v["final"] or {}).get("placar"),
                      "trofeus": _trof_ultimo(q, pid),
                      # o que a tela de resultado do app lê (o mesmo da partida solo). Sem isto ela mostrava "ativo —", lucro "—", 0,0 pts e sempre "EMPATE TÉCNICO"
                      "resultado": _sem_mentor(v.get("resultado")), "revelado": v.get("revelado"), "final": v.get("final"), "adversario": b.get("adversario"),
                      "mentor": _mentor_fim(q, pid, v.get("resultado"))}
    return _com_etag(out)


@app.get("/trade/salas/{pid}/relatorio")
def sala_relatorio(pid: str, q: Quem = Depends(quem)) -> dict:
    """Relatório do fim da partida em sala (o mesmo da partida solo)."""
    b = _sala(OL.ler, pid, q.email, _agora())
    v = b.get("v") or {}
    if b.get("estado") != "jogo" or (b.get("p") or {}).get("fase") != "fim" or not v.get("resultado"):
        raise HTTPException(400, "A partida ainda não terminou.")
    xp = _pagar_xp(q, pid, (v.get("final") or {}).get("xp") or {})
    return {"html": _pagina_relatorio(v["resultado"], v.get("revelado"), xp), "dados": _dados_relatorio(v["resultado"], v.get("revelado"), xp)}


@app.post("/trade/salas/{pid}/estrategia")
def sala_estrategia(pid: str, e: Estrategia, q: Quem = Depends(quem)) -> dict:
    return _sala_resposta(pid, q, _sala(OL.confirmar, pid, q.email, SEM_LEITURA, _agora()))


@app.post("/trade/salas/{pid}/acao")
def sala_acao(pid: str, a: Acao, q: Quem = Depends(quem)) -> dict:
    return _sala_resposta(pid, q, _sala(OL.agir, pid, q.email, TG.acao_de(a.dados), _agora()))


@app.post("/trade/salas/{pid}/motivo")
def sala_motivo(pid: str, b: Motivo, q: Quem = Depends(quem)) -> dict:
    _sala(OL.motivo, pid, q.email, b.motivo, _agora())
    return {"ok": True}


@app.post("/trade/salas/{pid}/setup")
def sala_setup(pid: str, d: DecisaoSetup, q: Quem = Depends(quem)) -> dict:
    """O dono do setup ativado aceita (ordem a mercado pelo sistema atual, na quantidade `q` da boleta) ou recusa. Prazo, dono e duplicidade são do servidor."""
    if d.acao not in ("aceitar", "recusar"):
        raise HTTPException(400, "Escolha aceitar ou recusar.")
    _, estado = _sala(OL.decidir_setup_com_estado, pid, q.email, d.acao == "aceitar", d.q, _agora())
    return _sala_resposta(pid, q, estado)


class Emote(BaseModel):
    emote: str


@app.post("/trade/salas/{pid}/emote")
def sala_emote(pid: str, e: Emote, q: Quem = Depends(quem)) -> dict:
    """Manda um emote ao adversário (só visual; limite de 1 a cada 3 s)."""
    _sala(OL.enviar_emote, pid, q.email, e.emote, _agora())
    return {"ok": True}


@app.post("/trade/salas/{pid}/sair")
def sala_sair(pid: str, q: Quem = Depends(quem)) -> dict:
    _sala(OL.sair, pid, q.email, _agora())
    return {"ok": True}


@app.post("/trade/salas/{pid}/desistir")
def sala_desistir(pid: str, q: Quem = Depends(quem)) -> dict:
    """Desiste da partida (antes ou depois de começar) e fica livre para procurar outra. A partida segue para quem ficou."""
    _sala(OL.desistir, pid, q.email, _agora())
    return {"ok": True}


# ------------------------------------------------------------------ Setups colecionáveis (Meus Setups)
@app.get("/setups")
def setups_listar(q: Quem = Depends(quem)) -> dict:
    """As cartas de setup que a pessoa tem, os equipados (até 3) e quantos faltam. O que ela não desbloqueou não aparece."""
    import setups_dados as SD
    with banco.pre_carregar_estados(q.email, ("setups_colecao", "trofeus", "comp_cart", "comp_ordens")):
        return _com_saldo_ts(q, SD.listar(q.email))


def _com_saldo_ts(q: Quem, d: dict) -> dict:
    """Junta quanto T$ de prêmios a pessoa tem para evoluir (sem conseguir ler, a tela abre sem o número)."""
    import trader_carteira as TCA
    try:
        return {**d, "saldo_ts": int(TCA.saldo_premios(q.email))}
    except Exception as e:
        banco.registrar_erro("api.saldo_ts", e)
        return d


class EquiparSetup(BaseModel):
    id: str
    lugar: int | None = None                                 # 0, 1 ou 2: o monitor da mesa em que a carta entra


@app.post("/setups/equipar")
def setups_equipar(b: EquiparSetup, q: Quem = Depends(quem)) -> dict:
    """Equipa um setup para as partidas X1 (até 3, de qualquer tipo). Só quem tem a carta; a conferência é do servidor."""
    import setups as SU
    import setups_dados as SD
    try:
        SD.equipar(q.email, b.id, b.lugar)
    except SU.ErroSetup as e:
        raise HTTPException(400, str(e))
    return SD.listar(q.email)


@app.post("/setups/desequipar")
def setups_desequipar(b: EquiparSetup, q: Quem = Depends(quem)) -> dict:
    import setups_dados as SD
    SD.desequipar(q.email, b.id)
    return SD.listar(q.email)


class EvoluirSetup(BaseModel):
    id: str
    ts: int | None = None                                    # o preço em T$ que a tela mostrou


@app.post("/setups/evoluir")
def setups_evoluir(b: EvoluirSetup, q: Quem = Depends(quem)) -> dict:
    """Botão EVOLUIR: sobe a carta um nível, gastando as cartas repetidas e o T$ ganho em prêmios. Nunca custa TC."""
    import setups as SU
    import setups_dados as SD
    import wallet_game as WG
    try:
        r = SD.evoluir(q.email, b.id, b.ts, q.conta.get("id"))
    except (SU.ErroSetup, WG.TravaOcupada) as e:
        raise HTTPException(400, str(e))
    return {**_com_saldo_ts(q, SD.listar(q.email)), "evoluiu": r}


@app.post("/setups/montar")
def setups_montar(q: Quem = Depends(quem)) -> dict:
    """MONTAR PARA MIM: as melhores cartas da pessoa no plano ativo, cobrindo alta e queda."""
    import setups_dados as SD
    SD.montar(q.email)
    return SD.listar(q.email)


class TrocarDeck(BaseModel):
    n: int


@app.post("/setups/deck")
def setups_trocar_deck(b: TrocarDeck, q: Quem = Depends(quem)) -> dict:
    """Troca o deck ativo (1, 2 ou 3 no app; 0..2 aqui). O deck atual fica salvo; as cartas do escolhido passam a ir para a partida."""
    import setups as SU
    import setups_dados as SD
    try:
        SD.trocar_deck(q.email, b.n)
    except SU.ErroSetup as e:
        raise HTTPException(400, str(e))
    return SD.listar(q.email)


def _troca(fn, *a) -> dict:
    import setups as SU
    try:
        return fn(*a)
    except SU.ErroSetup as e:
        raise HTTPException(400, str(e))


class ProporTroca(BaseModel):
    da: str
    quer: str


class AceitarTroca(BaseModel):
    de: str
    troca: str


@app.get("/clas/{clan_id}/trocas")
@rota_do_cla
def clas_trocas(clan_id: str, q: Quem = Depends(quem)) -> dict:
    """Propostas de troca de setups abertas no clã (aparecem no meio do bate-papo)."""
    import setups_dados as SD
    return _troca(SD.trocas_cla, clan_id, q.email)


@app.get("/clas/{clan_id}/trocas/opcoes")
@rota_do_cla
def clas_trocas_opcoes(clan_id: str, q: Quem = Depends(quem)) -> dict:
    import setups_dados as SD
    return _troca(SD.opcoes_troca, clan_id, q.email)


@app.post("/clas/{clan_id}/trocas")
@rota_do_cla
def clas_trocas_propor(clan_id: str, b: ProporTroca, q: Quem = Depends(quem)) -> dict:
    import setups_dados as SD
    return _troca(SD.propor_troca, clan_id, q.email, b.da, b.quer)


@app.post("/clas/{clan_id}/trocas/cancelar")
@rota_do_cla
def clas_trocas_cancelar(clan_id: str, q: Quem = Depends(quem)) -> dict:
    import setups_dados as SD
    return _troca(SD.cancelar_troca, clan_id, q.email)


@app.post("/clas/{clan_id}/trocas/aceitar")
@rota_do_cla
def clas_trocas_aceitar(clan_id: str, b: AceitarTroca, q: Quem = Depends(quem)) -> dict:
    import setups_dados as SD
    return _troca(SD.aceitar_troca, clan_id, q.email, _membro_cod(clan_id, b.de), b.troca)


# ------------------------------------------------------------------ Desafio X1 no bate-papo do clã (clan_desafios.py)
def _desafio_cla(fn, *a) -> dict:
    import clan_desafios as CDF
    try:
        return _sala(getattr(CDF, fn), *a)
    except CDF.ErroDesafio as e:
        raise HTTPException(400, str(e))


class ProporDesafio(BaseModel):
    corrida: str = "rapida"


class AceitarDesafio(BaseModel):
    de: str
    desafio: str


@app.get("/clas/{clan_id}/desafios")
@rota_do_cla
def clas_desafios(clan_id: str, q: Quem = Depends(quem)) -> dict:
    """Desafios X1 abertos no clã (aparecem no meio do bate-papo)."""
    return _desafio_cla("listar", clan_id, q.email)


@app.post("/clas/{clan_id}/desafios")
@rota_do_cla
def clas_desafios_propor(clan_id: str, b: ProporDesafio, q: Quem = Depends(quem)) -> dict:
    _exigir_setups(q)
    return _desafio_cla("propor", clan_id, q.email, b.corrida)


@app.post("/clas/{clan_id}/desafios/cancelar")
@rota_do_cla
def clas_desafios_cancelar(clan_id: str, q: Quem = Depends(quem)) -> dict:
    return _desafio_cla("cancelar", clan_id, q.email)


@app.post("/clas/{clan_id}/desafios/aceitar")
@rota_do_cla
def clas_desafios_aceitar(clan_id: str, b: AceitarDesafio, q: Quem = Depends(quem)) -> dict:
    _exigir_setups(q)
    return _desafio_cla("aceitar", clan_id, q.email, _membro_cod(clan_id, b.de), b.desafio, _agora())


# ------------------------------------------------------------------ Ticker Battle: duelo contra o sistema (mesmas regras de battle.py)
# O duelo fica no banco com as cartas CONGELADAS no início (como no app antigo, onde ficava na sessão). O app só manda "qual carta" e
# "qual indicador"; o servidor escolhe a adversária (regra fixa e pública), compara os valores reais e guarda o histórico.
CHAVE_TICKER = "tk_api|{h}|{id}"
TK_INDICADORES = ("pl", "dy_12m", "roe")   # as cartas colecionáveis usam só P/L, DY e ROE


def _tk_agora():
    from datetime import datetime, timedelta, timezone
    return datetime.now(timezone(timedelta(hours=-3)))


def _tk_data(ref) -> str:
    r = str(ref or "")
    return f"{r[8:10]}/{r[5:7]}/{r[:4]}" if len(r) >= 10 else "—"


def _tk_carta(c: dict, hoje, valores: bool = True) -> dict:
    """Carta para a tela: ticker, nome, categoria, data dos dados e (se `valores`) os indicadores válidos já formatados."""
    import battle as BT
    cat = BT.CATEGORIAS.get(c.get("classe"), {"nome": "—", "cor": "#8B6CFF"})
    ok, mot = BT.jogavel(c, hoje)
    # "tk" é o id da carta NO DUELO (cópia de jogo "TK-xxxx" para as cartas da coleção); "ticker" é o código da empresa
    out = {"tk": c.get("id") or c.get("tk"), "ticker": c.get("tk"), "nome": c.get("nome") or c.get("tk"), "classe": c.get("classe"), "categoria": cat["nome"],
           "cor": cat["cor"], "ref": _tk_data(c.get("ref")), "fonte": c.get("fonte") or "", "jogavel": ok, "motivo": mot, "avisos": list(c.get("avisos") or [])}
    if c.get("nivel"):
        out.update(nivel=c["nivel"], rar=c.get("rar"), melhorias=c.get("melhorias") or {})
    if valores:
        ind, real = c.get("ind") or {}, c.get("real") or {}
        out["ind"] = [{"id": i, "v": float(ind[i]), "txt": BT.formatar(i, ind[i]), **({"real": BT.formatar(i, real[i])} if i in real and real[i] != ind[i] else {})}
                      for i in BT.indicadores_validos(c) if i in TK_INDICADORES]
    return out


def _tk_meta() -> dict:
    import battle as BT
    return {i: {k: m[k] for k in ("nome", "curto", "icone", "melhor", "regra", "significa")} for i, m in BT.INDICADORES.items() if i in TK_INDICADORES}


def _tk_snapshot(atualizar: bool = True) -> dict:
    """Cartas do snapshot compartilhado; na central renova poucas cartas vencidas por vez (dados reais, nunca no meio do duelo)."""
    import battle_dados as BD
    agora = _tk_agora().replace(tzinfo=None)
    snap = BD.ler_snapshot(banco)
    if atualizar and BD.pendentes(snap, agora):
        try:
            snap, _ = BD.atualizar(banco, agora)
        except Exception as e:
            banco.registrar_erro("api.ticker_snapshot", e)
    return snap


@app.get("/ticker/central")
def ticker_central(q: Quem = Depends(quem)) -> dict:
    """Central do Ticker Battle: todas as cartas (com os indicadores), o baralho salvo, a sugestão inicial e o histórico de duelos."""
    import battle as BT
    import battle_dados as BD
    hoje = _tk_agora().date()
    snap = _tk_snapshot()
    import cartas_dados as CD
    pes = BD.ler_pessoa(banco, q.email)
    deck, jogo = CD.cartas_do_solo(q.email, snap)
    ok, msg = BT.validar_baralho(deck, jogo, hoje)
    if not ok and len(deck) < BT.BARALHO_MIN:
        msg = f"Equipe pelo menos {BT.BARALHO_MIN} cartas na Coleção para jogar."
    hist = pes["hist"]
    conta = {"vitoria": 0, "derrota": 0, "empate": 0}
    for h in hist:
        if h.get("final") in conta:
            conta[h["final"]] += 1
    cartas = sorted((_tk_carta(c, hoje) for c in snap.values()), key=lambda c: (not c["jogavel"], c["tk"]))
    return {"cartas": cartas, "indicadores": _tk_meta(), "deck": deck, "valido": ok, "msg": msg, "min": BT.BARALHO_MIN, "max": BT.BARALHO_MAX,
            "equipadas": [_tk_carta(jogo[t], hoje) for t in deck], "rodadas": BT.RODADAS, "sugestao": [],
            "tutorial_pendente": not bool(pes.get("tutorial_concluido")),
            "historico": {**conta, "ultimos": [
                {"id": h.get("id"), "ts": str(h.get("ts") or "")[:16].replace("T", " "), "final": h.get("final"), "placar": h.get("placar")} for h in hist[:5]]}}


@app.post("/ticker/tutorial/bau")
def ticker_tutorial_bau(q: Quem = Depends(quem)) -> dict:
    """Tutorial: entrega o Baú Iniciante e marca o tutorial concluído no Battle.
    São BARALHO_MAX cartas: o baralho já nasce cheio, e como o duelo usa só RODADAS delas, dá para escolher quais entram."""
    import battle_dados as BD
    import cartas as C
    import cartas_dados as CD
    pes = BD.ler_pessoa(banco, q.email)
    if pes.get("tutorial_concluido"):
        return {"ja": True, "cartas": []}
    doc, _ = CD.garantir_inicial(q.email)
    cat, cfg = CD.catalogo(), CD.regras()
    import battle as BT
    raridades = ["comum", "comum", "rara", "rara", "epica"][:BT.BARALHO_MAX]   # baralho cheio, respeitando o teto de 1 épica
    tks = C.sortear_inicial(banco._h_conta(q.email), raridades, CD.por_raridade(cat))
    agora = CD._agora_iso()
    res = C.entregar(doc, "tutorial_battle", tks, lambda t: cat[t]["raridade_fixa"], "tutorial_battle", agora)
    if not res["ja"]:
        for t in tks:                                                       # monta o baralho com o que couber
            try: C.equipar(doc, t, agora)
            except C.ErroCarta: pass
        CD.gravar(q.email, doc)
    pes["tutorial_concluido"] = True
    BD.gravar_pessoa(banco, q.email, pes)
    out = {"ja": res["ja"], "cartas": [{**i, **CD.visao_empresa(cat.get(i["tk"]))} for i in res["itens"]]}
    try:                                                   # brinde do Baú Iniciante: a carta do setup básico (e o aviso no sino)
        import setups_dados as SD
        st = SD.presente_inicial(q.email)
        if st:
            out["setup"] = st
    except Exception as e:
        banco.registrar_erro("api.setups_presente_bau", e)
    return out


class BaralhoTk(BaseModel):
    deck: list[str]


@app.post("/ticker/baralho")
def ticker_baralho(b: BaralhoTk, q: Quem = Depends(quem)) -> dict:
    """Antigo: o baralho agora é formado pelas cartas EQUIPADAS na Coleção (o pedido é ignorado; devolve o baralho atual)."""
    import battle as BT
    import cartas_dados as CD
    deck, jogo = CD.cartas_do_solo(q.email, _tk_snapshot(False))
    ok, msg = BT.validar_baralho(deck, jogo, _tk_agora().date())
    return {"deck": deck, "valido": ok, "msg": msg or "O baralho é formado pelas cartas equipadas na Coleção."}


def _tk_chave(q: Quem, did: str) -> str:
    return CHAVE_TICKER.format(h=banco._h_conta(q.email), id=did)


def _tk_ler(q: Quem, did: str) -> dict:
    d = banco.cfg_ler(_tk_chave(q, did))
    if not d or not d.get("duelo"):
        raise HTTPException(404, "duelo não encontrado")
    return d


def _tk_estado(d: dict) -> dict:
    """O que a arena desenha: rodada, placar, as cartas que sobraram na mão (e se cada uma tem adversária) e as rodadas já reveladas."""
    import battle as BT
    hoje = _tk_agora().date()
    du, cartas = d["duelo"], d["cartas"]
    mao = []
    for t in BT.cartas_disponiveis(du):
        if t in cartas:
            c = _tk_carta(cartas[t], hoje)
            c["sem_adv"] = BT.adversaria_da_rodada(du, cartas, t, hoje) is None
            mao.append(c)
    rods = []
    for r in du["rodadas"]:
        e = BT.explicar(r, cartas)
        rods.append({**{k: r[k] for k in ("n", "ind", "va", "vb", "venc", "melhor", "barra_a")},
                     "txt_a": BT.formatar(r["ind"], r["va"]), "txt_b": BT.formatar(r["ind"], r["vb"]), "nome_ind": BT.INDICADORES[r["ind"]]["nome"],
                     "jog": _tk_carta(cartas[r["jog"]], hoje, False), "adv": _tk_carta(cartas[r["adv"]], hoje, False), "raio_x": e})
    return {"id": du["id"], "rodada": min(BT.rodada_atual(du), BT.RODADAS), "total": BT.RODADAS, "placar": du["placar"], "final": du.get("final"),
            "mao": mao, "rodadas": rods}


@app.post("/ticker/duelo")
def ticker_novo(q: Quem = Depends(quem)) -> dict:
    """Começa um Duelo Clássico (3 rodadas) contra o sistema com o baralho salvo. As cartas ficam congeladas até o fim."""
    import battle as BT
    import battle_dados as BD
    hoje = _tk_agora().date()
    import cartas_dados as CD
    snap = _tk_snapshot(False)
    deck, jogo = CD.cartas_do_solo(q.email, snap)           # baralho = cartas equipadas, com os atributos de jogo da coleção
    ok, msg = BT.validar_baralho(deck, jogo, hoje)
    if not ok:
        raise HTTPException(400, msg if len(deck) >= BT.BARALHO_MIN else f"Equipe pelo menos {BT.BARALHO_MIN} cartas na Coleção para jogar.")
    du = BT.novo_duelo(uuid.uuid4().hex[:12], uuid.uuid4().hex, deck, _tk_agora().replace(tzinfo=None), BD.referencia_dos_dados(snap, list(snap)))
    d = {"duelo": du, "cartas": jogo}
    banco.cfg_gravar(_tk_chave(q, du["id"]), d)
    return _tk_estado(d)


@app.get("/ticker/duelo/{did}")
def ticker_ver(did: str, q: Quem = Depends(quem)) -> dict:
    return _tk_estado(_tk_ler(q, did))


@app.get("/ticker/duelo/{did}/adversaria")
def ticker_adversaria(did: str, carta: str, q: Quem = Depends(quem)) -> dict:
    """A carta que o sistema usará se você jogar `carta` agora (SEM os valores dela) e os indicadores que dá para disputar."""
    import battle as BT
    hoje = _tk_agora().date()
    d = _tk_ler(q, did)
    du, cartas = d["duelo"], d["cartas"]
    adv = BT.adversaria_da_rodada(du, cartas, carta, hoje)
    if adv is None:
        raise HTTPException(409, "Não há carta adversária compatível com esta carta. Escolha outra.")
    a = cartas[carta]
    disp = BT.atributos_disputaveis(a, adv, hoje)
    bloq = {i: m for i, m in disp["bloqueados"].items() if a.get("classe") in BT.INDICADORES[i]["classes"] and i in TK_INDICADORES}
    return {"adversaria": _tk_carta(adv, hoje, False), "disputaveis": [i for i in disp["ok"] if i in TK_INDICADORES], "bloqueados": bloq}


class RodadaTk(BaseModel):
    carta: str
    ind: str


@app.post("/ticker/duelo/{did}/rodada")
def ticker_rodada(did: str, r: RodadaTk, q: Quem = Depends(quem)) -> dict:
    """Joga a rodada: o servidor escolhe a adversária, compara e grava. No fim, o duelo entra no histórico (uma vez)."""
    import battle as BT
    import battle_dados as BD
    d = _tk_ler(q, did)
    if r.ind not in TK_INDICADORES:
        raise HTTPException(400, "Indicador fora do jogo.")
    try:
        d["duelo"] = BT.jogar_rodada(d["duelo"], d["cartas"], r.carta, r.ind, _tk_agora().date())
    except (ValueError, KeyError) as e:
        raise HTTPException(400, str(e) or "Jogada inválida.")
    if d["duelo"].get("final") and not d.get("salvo"):
        try:
            reg = BD.registro_historico(d["duelo"], d["cartas"])
            BD.gravar_pessoa(banco, q.email, BD.adicionar_historico(BD.ler_pessoa(banco, q.email), reg))
            d["salvo"] = True
        except Exception as e:
            banco.registrar_erro("api.ticker_historico", e)
    banco.cfg_gravar(_tk_chave(q, did), d)
    return _tk_estado(d)


# ------------------------------------------------------------------ Ticker Battle ONLINE (mesmas regras de battle_online.py / battle_online_dados.py)
# Fila (encontrar adversário) ou sala privada com código. Cada jogador escolhe carta e indicador EM SEGREDO; quando os dois confirmam,
# o servidor revela e compara (se escolheram indicadores diferentes, cada um precisa vencer o que escolheu). Duelos online contam no ranking.
def _tk_on(fn, *a):
    import battle_online as BO
    try:
        return fn(*a)
    except BO.ErroPartida as e:
        raise HTTPException(400, str(e))
    except banco.ErroBanco as e:
        _erro(e, 503)


def _tk_on_registrar(q: Quem, v: dict) -> None:
    """Duelo online terminado entra no placar dos jogos (uma vez por duelo; repetir não soma)."""
    f = v.get("final") or {}
    if not v.get("encerrada") or f.get("resultado") not in ("vitoria", "derrota", "empate") or f.get("motivo") == "cancelada":
        return
    try:
        doc = banco.jogos_placar_ler(q.ator)
        doc, mudou = J.registrar_ticker(doc, v["id"], f["resultado"], "online", str(f.get("em") or "")[:16].replace("T", " "),
                                        apelido=(v.get("eu") or {}).get("nick") or "")
        if mudou:
            banco.jogos_placar_gravar(q.ator, doc)
    except Exception as e:
        banco.registrar_erro("api.ticker_online_placar", e)
    try:
        import battle_online_dados as BOD
        dados = (BOD._partida_row(v["id"]) or {}).get("dados") or {}
        jog = dados.get("jog") or {}
        outros = [(jog.get(k) or {}).get("email") for k in ("a", "b")]
        bot = dados.get("bot")                                  # jogador da casa: vale os troféus do nível dele (sem conta, sem confronto direto)
        _trof_registrar(q, "ticker", v["id"], [e for e in outros if e and e != q.email],
                        {"vitoria": 1.0, "empate": 0.5, "derrota": 0.0}[f["resultado"]],
                        {bot["email"]: {"trofeus": bot["trofeus"], "nome": bot.get("nome")}} if bot else None)
    except Exception as e:
        banco.registrar_erro("api.trofeus_ticker", e)


def _tk_on_visao(q: Quem, v: dict) -> dict:
    """O que a tela online desenha: a visão segura do jogador (nunca a escolha pendente do adversário), com as cartas no formato do app
    e cada comparação já formatada."""
    import battle as BT
    hoje = _tk_agora().date()
    cartas = {t: _tk_carta(c, hoje) for t, c in (v.get("cartas") or {}).items()}
    for c in cartas.values():
        c["ind"] = [i for i in c.get("ind") or [] if i["id"] in TK_INDICADORES]
    regs = []
    for r in v.get("reg") or []:
        cmp = [{**x, "nome": BT.INDICADORES.get(x["ind"], {}).get("nome", x["ind"]), "txt_a": BT.formatar(x["ind"], x["va"]), "txt_b": BT.formatar(x["ind"], x["vb"])}
               for x in r.get("cmp") or []]
        regs.append({"n": r["n"], "eu": r["eu"], "op": r["op"], "venc": r["venc"], "motivo": r.get("motivo") or "", "cmp": cmp, "lado": v["lado"]})
    _tk_on_registrar(q, v)
    return {**{k: v.get(k) for k in ("id", "fase", "lado", "rod", "rodadas", "eu", "op", "placar", "final", "encerrada")}, "cartas": cartas, "reg": regs,
            "indicadores": _tk_meta(), "trofeus": _trof_ultimo(q, v.get("id")) if v.get("encerrada") else None}


@app.post("/ticker/online/fila")
def tk_on_fila_entrar(q: Quem = Depends(quem)) -> dict:
    import battle_online_dados as BOD
    return _tk_on(BOD.entrar_na_fila, q.email)


@app.get("/ticker/online/fila")
def tk_on_fila(q: Quem = Depends(quem)) -> dict:
    """Chamado a cada 2 s enquanto procura: renova a presença na fila e tenta emparelhar. {'estado': 'partida'|'fila'|'fora'|'expirou', 'id'?}"""
    import battle_online_dados as BOD
    return _tk_on(BOD.consultar_fila, q.email)


@app.post("/ticker/online/fila/sair")
def tk_on_fila_sair(q: Quem = Depends(quem)) -> dict:
    import battle_online_dados as BOD
    _tk_on(BOD.sair_da_fila, q.email)
    return {"ok": True}


@app.post("/ticker/online/sala")
def tk_on_sala(q: Quem = Depends(quem)) -> dict:
    """Cria a sala privada (ou devolve a que já está aberta). {'id', 'codigo'}"""
    import battle_online_dados as BOD
    return _tk_on(BOD.criar_sala, q.email)


class CodigoTk(BaseModel):
    codigo: str


@app.post("/ticker/online/sala/entrar")
def tk_on_sala_entrar(c: CodigoTk, q: Quem = Depends(quem)) -> dict:
    import battle_online_dados as BOD
    return _tk_on(BOD.entrar_na_sala, q.email, c.codigo)


@app.get("/ticker/online/ativa")
def tk_on_ativa(q: Quem = Depends(quem)) -> dict:
    """Duelo online que a pessoa ainda tem aberto (para voltar a ele)."""
    import battle_online_dados as BOD
    return {"id": _tk_on(BOD.partida_ativa, q.email)}


@app.get("/ticker/online/{pid}")
def tk_on_ler(pid: str, q: Quem = Depends(quem)) -> dict:
    """Consulta de sincronização (a cada 1,5 s): presença, prazos e só o que este jogador pode ver."""
    import battle_online_dados as BOD
    v = _tk_on(BOD.ler, pid, q.email)
    out = _tk_on_visao(q, v)
    out["codigo"] = (BOD._partida_row(pid) or {}).get("codigo") or ""
    return out


@app.post("/ticker/online/{pid}/pronto")
def tk_on_pronto(pid: str, q: Quem = Depends(quem)) -> dict:
    import battle_online_dados as BOD
    return _tk_on_visao(q, _tk_on(BOD.estou_pronto, pid, q.email))


@app.post("/ticker/online/{pid}/jogar")
def tk_on_jogar(pid: str, r: RodadaTk, q: Quem = Depends(quem)) -> dict:
    """Confirma carta e indicador (não dá para mudar depois). Se o adversário já confirmou, a rodada é revelada na hora."""
    import battle_online_dados as BOD
    if r.ind not in TK_INDICADORES:
        raise HTTPException(400, "Indicador fora do jogo.")
    return _tk_on_visao(q, _tk_on(BOD.jogar, pid, q.email, r.carta, r.ind))


@app.post("/ticker/online/{pid}/sair")
def tk_on_sair(pid: str, q: Quem = Depends(quem)) -> dict:
    """Sair: sala sem jogo é cancelada; duelo em andamento = desistência (vitória do adversário)."""
    import battle_online_dados as BOD
    return _tk_on_visao(q, _tk_on(BOD.sair, pid, q.email))


# ------------------------------------------------------------------ Cartas colecionáveis (cartas.py / cartas_dados.py / cartas_catalogo.py)
# Catálogo global separado da coleção de cada pessoa. Toda regra (cópias, evolução, equipar, baús) roda AQUI no servidor; o app só pede.
def _ct_inds(c: dict | None) -> dict:
    """{ind: texto} dos 3 indicadores de uma carta do snapshot (ou cópia de jogo)."""
    import battle as BT
    ind = (c or {}).get("ind") or {}
    return {i: BT.formatar(i, ind[i]) for i in TK_INDICADORES if i in ind and BT.valor_valido(i, ind[i])}


def _ct_visao(q: Quem, doc: dict | None = None) -> dict:
    import cartas as C
    import cartas_catalogo as CAT
    import cartas_dados as CD
    cat, cfg = CD.catalogo(), CD.regras()
    doc = doc if doc is not None else CD.garantir_inicial(q.email)[0]
    snap = _tk_snapshot(False)
    lista = []
    for tk, e in cat.items():
        c = doc["cartas"].get(tk)
        item = {"tk": tk, "setor": e["setor"], "icone": e["icone"], "raridade": c["rar"] if c else e["raridade_fixa"], "possui": bool(c)}
        if c:
            pr = C.progresso(cfg, c)
            jogo = C.carta_de_jogo(snap[tk], c, cfg, tk) if tk in snap else None
            item.update(CD.visao_empresa(e), raridade=c["rar"], nivel=c["nivel"], copias=c["copias"], total=c.get("total", 1), precisa=pr["precisa"],
                        pode=pr["pode"], maximo=pr["maximo"], nivel_max=pr["nivel_max"], escolhas=list(c.get("escolhas") or []),
                        melhorias=C.bonus_das_escolhas(c.get("escolhas")), equipada=tk in doc["equip"],
                        real=_ct_inds(snap.get(tk)), jogo=_ct_inds(jogo), ref=_tk_data((snap.get(tk) or {}).get("ref")))
        lista.append(item)
    ordem = {r: i for i, r in enumerate(CAT.RARIDADES)}
    lista.sort(key=lambda x: (not x["possui"], -ordem[x["raridade"]], x["tk"]))
    bonus = {i: ("−4% no P/L" if i == "pl" else "+0,25 p.p. no DY" if i == "dy_12m" else "+1 p.p. no ROE") for i in CAT.INDICADORES}
    sinergias = C.sinergias(list(doc["equip"]), lambda t: (cat.get(t) or {}).get("setor"))
    return {"cartas": lista, "equip": doc["equip"], "equip_max": C.BARALHO_EQUIP, "equip_por_raridade": C.MAX_POR_RARIDADE, "sinergias": sinergias,
            "setores": sorted({e["setor"] for e in cat.values()}), "raridades": list(CAT.RARIDADES),
            "rotulos": CAT.ROTULO_RARIDADE, "indicadores": CAT.ROTULO_IND, "bonus": bonus,
            "descobertas": len(doc["cartas"]), "total": len(cat), "log": doc["log"][:20]}


@app.get("/cartas/colecao")
def cartas_colecao(q: Quem = Depends(quem)) -> dict:
    """A Coleção: todas as cartas do catálogo (as que você não tem vêm só com raridade e setor, para a silhueta) e os 4 espaços equipados."""
    import cartas_dados as CD
    doc, ini = CD.garantir_inicial(q.email)
    out = _ct_visao(q, doc)
    if ini and not ini["ja"]:
        out["inicial"] = [{**i, **CD.visao_empresa(CD.catalogo().get(i["tk"]))} for i in ini["itens"]]
    return out


class EvoluirCarta(BaseModel):
    tk: str
    ind: str


@app.post("/cartas/evoluir")
def cartas_evoluir(b: EvoluirCarta, q: Quem = Depends(quem)) -> dict:
    """Evolui a carta com as cópias dela mesma e grava a melhoria escolhida (P/L, DY ou ROE). Validado no servidor."""
    import cartas as C
    import cartas_dados as CD
    doc = CD.garantir_inicial(q.email)[0]
    try:
        r = C.evoluir(doc, CD.regras(), b.tk, b.ind, CD._agora_iso())
    except C.ErroCarta as e:
        raise HTTPException(400, str(e))
    CD.gravar(q.email, doc)
    return {"evolucao": r, **_ct_visao(q, doc)}


class EquiparCarta(BaseModel):
    tk: str


@app.post("/cartas/equipar")
def cartas_equipar(b: EquiparCarta, q: Quem = Depends(quem)) -> dict:
    """Equipa a carta no espaço da raridade dela (1 por raridade). Se já havia outra, ela sai (devolvida em `saiu`)."""
    import cartas as C
    import cartas_dados as CD
    doc = CD.garantir_inicial(q.email)[0]
    try:
        r = C.equipar(doc, b.tk, CD._agora_iso())
    except C.ErroCarta as e:
        raise HTTPException(400, str(e))
    CD.gravar(q.email, doc)
    return {"equipar": r, **_ct_visao(q, doc)}


class DesequiparCarta(BaseModel):
    tk: str


@app.post("/cartas/desequipar")
def cartas_desequipar(b: DesequiparCarta, q: Quem = Depends(quem)) -> dict:
    import cartas as C
    import cartas_dados as CD
    doc = CD.garantir_inicial(q.email)[0]
    try:
        C.desequipar(doc, b.tk, CD._agora_iso())
    except C.ErroCarta as e:
        raise HTTPException(400, str(e))
    CD.gravar(q.email, doc)
    return _ct_visao(q, doc)


@app.get("/cartas/catalogo")
def cartas_catalogo_app(q: Quem = Depends(quem)) -> dict:
    """Textos das cartas (nome, setor, atividade, fato, arte, raridade) para o app desenhar qualquer carta pelo ticker. Sem valores."""
    import cartas_dados as CD
    return {"empresas": {tk: CD.visao_empresa(e) for tk, e in CD.catalogo().items()}}


def _previa_item(it: dict) -> dict:
    """Nome, raridade e o desenho de um visual que a pessoa acabou de ganhar (a animação mostra o próprio item)."""
    import loja_vitrine as VT
    return {"item_id": it["id"], "nome": it["nome"], "raridade": it.get("raridade"), "previa": VT.previa(TC.produto(it["id"]) or it)}


def _ct_bau(q: Quem, ref: str, res: dict) -> dict:
    """O prêmio do cofre que acabou de abrir: UM só (baus.sortear), fixo por conta e cofre. T$ vai para a Carteira (soma no patrimônio, sem contar
    como lucro no ranking). Tudo é idempotente por cofre: repetir o pedido não entrega nem mostra de novo."""
    import baus as B
    import setups_dados as SD
    import trader_carteira as TCA
    out = {k: v for k, v in res.items() if k not in ("ts", "valor")} | {"valor": 0}
    if not res.get("novo"):
        return out
    cid = q.conta.get("id")
    pr = B.sortear(f"{cid or q.email}|{ref}", str(res.get("raridade") or "comum"))
    ts = pr["valor"] if pr["tipo"] == "ts" else 0
    try:
        if pr["tipo"] == "fragmentos":
            st = SD.recompensa_bau(q.email, ref, "cofre", int(pr["valor"]))
            if st.get("fragmentos"):
                out.update({"fragmentos": st["fragmentos"]} | ({"setup": st["setup"]} if st.get("setup") else {}))
            else:                                          # nenhum setup precisa de cópias
                ts = B.TS_NO_LUGAR["fragmentos"] * int(pr["valor"])
        elif pr["tipo"] == "golpe" and pr["valor"] not in {b["produto_id"] for b in TC.beneficios_ativos(cid)} and TC.conceder_item(cid, pr["valor"], TC._req_avatar(cid, ref), "bau"):
            out["golpe"] = _previa_item(TC.produto(pr["valor"]))
        elif pr["tipo"] in ("avatar", "golpe"):
            pr = {"tipo": "avatar", "raridade": pr.get("raridade") or "lendario"}      # já tem o golpe: vira peça lendária
            it = TC.item_avatar_do_bau(cid, ref, pr["raridade"])
            if it:
                out["avatar"] = _previa_item(it)
            else:                                          # já tem todas as peças: TC, nunca T$ (peça se compra com TC, e T$ evolui setup)
                TC.creditar(cid, B.TC_SEM_PECA, "bau", "Prêmio de cofre", f"bau_sem_peca:{cid}:{ref}", ref)
                out["tc"] = out["valor"] = B.TC_SEM_PECA
    except Exception as e:
        banco.registrar_erro("api.cofre_premio", e)
        ts = 300                                           # o cofre nunca abre vazio
    if ts:
        TCA.premio_ts(q.email, "bau:" + ref, float(ts), "Prêmio de cofre", cid)
        out["ts"] = ts
    return out


def _ct_admin(q: Quem) -> None:
    if q.conta.get("papel") != "admin":
        raise HTTPException(403, "Só a administração pode mudar o catálogo de cartas.")


@app.get("/admin/cartas")
def admin_cartas(q: Quem = Depends(quem)) -> dict:
    """Admin: catálogo completo (com pontos e raridade) e as regras de evolução e baús em vigor."""
    import cartas_dados as CD
    _ct_admin(q)
    return {"empresas": CD.catalogo(), "regras": CD.regras()}


class EmpresaCarta(BaseModel):
    tk: str
    dados: dict


@app.post("/admin/cartas/empresa")
def admin_cartas_empresa(b: EmpresaCarta, q: Quem = Depends(quem)) -> dict:
    """Admin: cadastra ou ajusta uma empresa (textos, arte, pontos de mercado/liquidez/relevância, ativo). A raridade sai dos pontos."""
    import cartas as C
    import cartas_dados as CD
    _ct_admin(q)
    try:
        return CD.admin_salvar_empresa(b.tk, b.dados)
    except C.ErroCarta as e:
        raise HTTPException(400, str(e))


@app.post("/admin/cartas/regras")
def admin_cartas_regras(b: dict, q: Quem = Depends(quem)) -> dict:
    """Admin: tabela de evolução por raridade e nível; quantidade, chances, garantia e prêmio extra de cada baú."""
    import cartas as C
    import cartas_dados as CD
    _ct_admin(q)
    try:
        return CD.admin_salvar_regras(b)
    except C.ErroCarta as e:
        raise HTTPException(400, str(e))


# ------------------------------------------------------------------ Perfil (o mesmo do app antigo: perfis.py, perfis_app.py, avatares.py)
def _pf_colecao(q: Quem, prog: dict) -> set:
    """Avatares liberados para a conta (nível real da Jornada + o que já está guardado na coleção). Guarda o que acabou de liberar."""
    import avatares as AV
    from datetime import datetime, timezone
    ctx = {"nivel": prog.get("nivel") or 1, "emblemas": set()}
    try:
        doc, novos = AV.sincronizar(banco.avatares_colecao_ler(q.ator), ctx, datetime.now(timezone.utc).date().isoformat())
        if novos:
            banco.avatares_colecao_gravar(q.ator, doc)
        return AV.liberados({**ctx, "concedidos": doc["concedidos"]}, doc["ids"])
    except Exception as e:
        banco.registrar_erro("api.perfil_colecao", e)
        return AV.liberados({"nivel": 1})


def _pf_prog(q: Quem, dados: dict | None = None) -> dict:
    """`dados`: documento de progresso que o chamador já leu (evita ler a mesma linha duas vezes na mesma requisição)."""
    import perfis as PF
    try:
        return PF.progresso(((dados if dados is not None else banco.ler_dados(q.ator, q.email)) or {}).get("edu_progresso"))
    except Exception:
        return PF.progresso({})


def _pf_loja(q: Quem, tipo: str, ativos: list | None = None, eq: dict | None = None) -> dict:
    """Itens de `tipo` (moldura ou tema) que a conta possui na Loja e o equipado agora (com a prévia para desenhar).
    `ativos`/`eq`: benefícios em vigor e equipados que o chamador já leu (o Perfil monta moldura e tema e antes lia tudo duas vezes)."""
    import loja_vitrine as VT
    try:
        donos = {c["produto_id"] for c in (ativos if ativos is not None else TC.beneficios_ativos(q.conta.get("id")))}
        itens = [{"id": p["id"], "nome": p["nome"], "previa": VT.previa(p)} for p in TC.produtos() if (p.get("efeito") or {}).get("kind") == tipo and p["id"] in donos]
        return {"itens": itens, "equipado": (eq if eq is not None else TC.equipado(q.email)).get(tipo)}
    except Exception:
        return {"itens": [], "equipado": None}


# ------------------------------------------------------------------ Minha conta (app): dados da conta, nome, atividades e cópia dos dados
_ROTULO_ACAO = {   # mesmos textos da tela Minha conta do Streamlit (conta_app._ROTULO_ACAO): (rótulo, tom)
    "conta.criada": ("Conta criada", "ok"), "conta.verificada": ("E-mail confirmado", "ok"),
    "login": ("Entrou com e-mail e senha", "info"), "login.google": ("Entrou com o Google", "info"),
    "logout": ("Saiu da conta", "na"), "senha.alterada": ("Senha alterada", "aviso"),
    "senha.redefinida": ("Senha redefinida por e-mail", "aviso"), "perfil.nome": ("Nome atualizado", "info"),
    "sessoes.encerradas": ("Outros aparelhos desconectados", "aviso"), "dados.exportados": ("Dados baixados", "info"),
    "conta.suspensa": ("Conta suspensa pela administração", "erro"), "conta.reativada": ("Conta reativada", "ok"),
    "preferencias.salvas": ("Preferências salvas", "info"),
}


@app.get("/conta")
def conta_resumo(q: Quem = Depends(quem)) -> dict:
    """Dados da própria conta (nunca hash de senha): nome, e-mail, cadastro, como entra, tipo e se o e-mail está confirmado."""
    import permissoes as perm
    c = banco.sis_conta_por_id(q.conta["id"], com_senha=True) or q.conta       # a senha guardada só serve aqui para dizer se existe uma
    return {"nome": c.get("nome") or "", "email": c.get("email") or q.email, "cadastro": str(c.get("criado_em") or "")[:10],
            "provedor": c.get("provedor") or "", "tipo": perm.ROTULOS.get(c.get("papel"), "Usuário"),
            "email_verificado": bool(c.get("email_verificado")), "com_senha": bool(c.get("senha_hash"))}


@app.get("/conta/situacao")
def conta_situacao(q: Quem = Depends(quem)) -> dict:
    """Punições da própria conta, com o motivo e a contestação. Funciona com a conta suspensa."""
    import moderacao as MO
    return MO.situacao(q.email, q.conta.get("status") == "suspensa")


class ContaContestar(BaseModel):
    id: str
    texto: str


@app.post("/conta/contestar")
def conta_contestar(d: ContaContestar, q: Quem = Depends(quem)) -> dict:
    import moderacao as MO
    try:
        MO.contestar(q.email, d.id, d.texto)
    except MO.ErroModeracao as e:
        raise HTTPException(400, str(e))
    return conta_situacao(q)


class ContaNome(BaseModel):
    nome: str


@app.post("/conta/nome")
def conta_nome(d: ContaNome, q: Quem = Depends(quem)) -> dict:
    r = contas.atualizar_nome(q.ator, d.nome)
    if not r.ok:
        raise HTTPException(400, r.msg)
    return {"ok": True, "msg": r.msg, "nome": r.dado}


class ContaExcluir(BaseModel):
    senha: str = ""
    confirmacao: str = ""


def _apagar_usuario_supabase(tok: str) -> bool:
    """Apaga também o login no Supabase Auth (sem isso a pessoa continuaria conseguindo entrar com uma conta vazia).
    False se o Supabase não confirmou: aí a conta local NÃO é apagada (a pessoa tenta de novo)."""
    if tok.count(".") != 2:
        return True
    u = _usuario_supabase(tok)
    sb = banco._supabase()
    if not u or not u.get("id") or not sb:
        return True
    import requests
    url, key = sb
    hdr = {"apikey": key}
    if not key.startswith("sb_secret_"):
        hdr["Authorization"] = f"Bearer {key}"
    try:
        r = requests.delete(f"{url}/auth/v1/admin/users/{u['id']}", headers=hdr, timeout=10)
        if r.status_code >= 300 and r.status_code != 404:
            banco.registrar_erro("api.conta_excluir.supabase", RuntimeError(f"HTTP {r.status_code}"))
            return False
        return True
    except Exception as e:
        banco.registrar_erro("api.conta_excluir.supabase", e)
        return False


@app.post("/conta/excluir")
def conta_excluir(d: ContaExcluir, q: Quem = Depends(quem)) -> dict:
    """Exclusão definitiva da conta pelo próprio dono (exigência da Google Play): dados do jogo, perfil, sessões e o login."""
    # o login no Supabase sai ANTES dos dados: assim nenhum pedido no meio do caminho recria a conta com o token antigo
    r = contas.excluir_conta(q.ator, d.senha, d.confirmacao, antes=lambda: _apagar_usuario_supabase(q.token))
    _CACHE_AUTH.pop(q.token, None)
    if not r.ok:
        raise HTTPException(400, r.msg)
    return {"ok": True, "msg": r.msg}


def _pagina_legal(nome: str, idioma: str | None, navegador: str | None):
    import paginas_legais as PL
    from fastapi.responses import HTMLResponse
    lg = PL.escolher_idioma(idioma, navegador)
    return HTMLResponse(PL.pagina(nome, lg), headers={"Content-Language": lg, "Vary": "Accept-Language"})


@app.get("/", include_in_schema=False)
def raiz():
    """O endereço puro é o "site do desenvolvedor" na Google Play: mostra a página do jogo."""
    from fastapi.responses import RedirectResponse
    return RedirectResponse("/jogar", status_code=302)


@app.get("/app-ads.txt")
def app_ads():
    """Diz ao Google (e a quem compra anúncios) que só esta conta do AdMob pode vender espaço neste app. É um arquivo público, por definição."""
    from fastapi.responses import PlainTextResponse
    return PlainTextResponse("google.com, pub-9792078855903775, DIRECT, f08c47fec0942fa0\n")


@app.get("/privacidade")
def pagina_privacidade(idioma: str | None = None, accept_language: str | None = Header(None)):
    """Política de Privacidade e Termos de Uso (página pública; o link vai na ficha da Google Play). Textos em api/legal."""
    return _pagina_legal("termos", idioma, accept_language)


@app.get("/responsaveis")
def pagina_responsaveis(idioma: str | None = None, accept_language: str | None = Header(None)):
    """Página pública para mães, pais e responsáveis: riscos, proteções e como usar a Área do Responsável."""
    return _pagina_legal("responsaveis", idioma, accept_language)


@app.get("/excluir-conta")
def pagina_excluir_conta(idioma: str | None = None, accept_language: str | None = Header(None)):
    """Página pública com o passo a passo para excluir a conta (o link vai na ficha da Google Play)."""
    return _pagina_legal("excluir", idioma, accept_language)


@app.get("/jogar")
def pagina_jogar(idioma: str | None = None, accept_language: str | None = Header(None)):
    """O link que vai em tudo o que se compartilha: apresenta o jogo e leva para a loja."""
    import pagina_convite as PC
    import paginas_legais as PL
    from fastapi.responses import HTMLResponse
    lg = PL.escolher_idioma(idioma, accept_language)
    return HTMLResponse(PC.pagina(lg), headers={"Content-Language": lg, "Vary": "Accept-Language"})


@app.get("/jogar/{arquivo}")
def pagina_jogar_imagem(arquivo: str):
    """A imagem que aparece junto do link no WhatsApp e nas redes."""
    import pagina_convite as PC
    import paginas_legais as PL
    from fastapi.responses import FileResponse
    if arquivo not in {f"{i}.jpg" for i in PL.IDIOMAS}:
        raise HTTPException(404, "Não encontrado.")
    return FileResponse(PC.IMAGENS / arquivo, media_type="image/jpeg", headers={"Cache-Control": "public, max-age=86400"})


@app.get("/conta/atividades")
def conta_atividades(q: Quem = Depends(quem)) -> dict:
    """Atividades relevantes da própria conta (entradas, mudanças de senha, preferências e downloads de dados)."""
    itens = []
    for i in banco.atividades_do_ator(q.ator, 40):
        rot, tom = _ROTULO_ACAO.get(i["acao"], (i["acao"], "info"))
        itens.append({"rotulo": rot, "tom": tom, "quando": str(i["quando"] or "")[:16]})
    return {"itens": itens}


@app.get("/conta/dados")
def conta_dados(q: Quem = Depends(quem)) -> dict:
    """Cópia de tudo o que o app guarda sobre a pessoa (direito de acesso e portabilidade). Fica registrado nas atividades."""
    import json as _json
    dados = contas.exportar_meus_dados(q.ator)
    return {"json": _json.dumps(dados, ensure_ascii=False, indent=2, default=str)}


@app.get("/perfil")
def perfil_meu(q: Quem = Depends(quem)) -> dict:
    """Tela Meu Perfil: nome, usuário, avatar (com raridade e moldura), nível e XP, sequência, ranking, moedas, patrimônio,
    desempenho nos jogos, conquistas, bio, privacidade e o que dá para usar da Loja. Só leitura das fontes reais."""
    with banco.pre_carregar_estados(q.email, _CHAVES_ESTADO_TELAS):       # os estados da pessoa saem de UMA consulta
        return _perfil_meu(q)


def _pf_medalhas(email: str) -> list:
    """As medalhas das batalhas, na ordem do catálogo, com o nível que a conta já tem (None = ainda não conquistou)."""
    import conquistas_batalha as CB
    try:
        return CB.resumo(_cb_doc(email))
    except Exception:
        return []


def _pf_liga(email: str) -> dict | None:
    """Liga e troféus do Trade nesta temporada, para a faixa do perfil. None se não der para ler."""
    import trofeus as TF
    try:
        dv = TF.divisao(int(_trof_doc(email)["trade"]["t"]))
    except Exception:
        return None
    return {k: dv[k] for k in ("id", "nome", "cor", "nivel", "trofeus", "pct", "falta")}


def _perfil_meu(q: Quem) -> dict:
    import avatares as AV
    import perfis as PF
    a, cid = q.ator, q.conta.get("id")
    par = paralelo({"dados": lambda: banco.ler_dados(a, q.email), "linhas": lambda: _rk_todos(J.CH_PLACAR), "moedas": lambda: TC.saldo(cid), "cart": lambda: TCA.situacao(q.email),
                    "loja": lambda: TC.beneficios_ativos(cid)})
    try:
        doc = PF.sanear(banco.perfil_jogador_ler(a))
    except Exception:
        doc = PF.vazio()
    try:
        dados_edu = par["dados"].get() or {}                              # lido UMA vez: serve ao progresso e à ofensiva/lições
    except Exception:
        dados_edu = {}
    prog = _pf_prog(q, dados_edu)
    ne = NV.estado(prog["xp"])
    try:
        placar = J.sanear(banco.jogos_placar_ler(a))
    except Exception:
        placar = J.sanear({})
    try:
        linhas = par["linhas"].get()
        rt, rk = J.montar_ranking(J.TRADE, linhas, q.email), J.montar_ranking(J.TICKER, linhas, q.email)
    except Exception:
        rt, rk = None, None
    try:
        res = JO.resumo(ED.normalizar(dados_edu.get("edu_progresso")))
        ofensiva, licoes = int(res.get("ofensiva") or 0), int(res.get("licoes_feitas") or 0)
    except Exception:
        ofensiva, licoes = 0, 0
    try:
        moedas = par["moedas"].get()
    except Exception:
        moedas = None
    try:
        pat = (par["cart"].get() or {}).get("patrimonio")
    except Exception:
        pat = None
    try:
        ativos_loja, eq_loja = par["loja"].get(), TC.equipado(q.email)      # uma leitura para moldura E tema
    except Exception:
        ativos_loja, eq_loja = [], {}
    av = doc["avatar"] if AV.existe(doc["avatar"]) else PF.AVATAR_PADRAO
    rar = AV.RARIDADES[AV.raridade_de(av)]
    desde = str(q.conta.get("criado_em") or "")[:10]
    return {"nome": doc["nome"] or doc["usuario"] or "Jogador", "usuario": doc["usuario"], "bio": doc["bio"], "desde": desde,
            "avatar": av, "avatar_img": _avatar_img(None, doc.get("personagem")), "avatar_nome": AV.POR_ID[av]["nome"], "personagem": doc.get("personagem"), "raridade": {"nome": rar["nome"], "cor": rar["cor"]},
            "nivel": ne, "titulo": prog["titulo"], "xp": prog["xp"], "ofensiva": ofensiva, "licoes": licoes, "moedas": moedas, "patrimonio": pat,
            "ranking": _ranking_da_casa(a, q.email), "jogos": PF.jogos(placar, rt, rk), "estat": J.estatisticas(placar), "desempenho": J.desempenho(placar),
            "conquistas": {"ok": prog["conquistas"], "total": prog["conquistas_total"], "medalhas": prog["medalhas"]},
            "vitrine": _cb_vitrine_de(q.email), "medalhas_batalha": _pf_medalhas(q.email), "liga": _pf_liga(q.email), "ultimas": J.ultimas(placar),
            "privacidade": doc["privacidade"], "moldura": _pf_loja(q, "moldura", ativos_loja, eq_loja), "tema": _pf_loja(q, "tema", ativos_loja, eq_loja),
            "opcoes": {"visivel": PF.VISIVEL, "pedidos": PF.PEDIDOS}}


@app.get("/perfil/avatares")
def perfil_avatares(q: Quem = Depends(quem)) -> dict:
    """Coleção de Avatares: todos os avatares (liberados e bloqueados, com como liberar), por raridade, e o equipado."""
    import avatares as AV
    import perfis as PF
    lib = _pf_colecao(q, _pf_prog(q))
    try:
        eq = PF.sanear(banco.perfil_jogador_ler(q.ator))["avatar"]
    except Exception:
        eq = PF.AVATAR_PADRAO
    itens = [{"id": a["id"], "nome": a["nome"], "img": _avatar_img(a["id"]), "raridade": a["raridade"], "cor": a["rar"]["cor"],
              "liberado": a["liberado"], "equipado": a["equipado"], "como": a["como"]} for a in AV.colecao(lib, eq)]
    tot = AV.totais(lib)
    return {"itens": itens, "raridades": {r: {"nome": v["plural"], "cor": v["cor"], **tot[r]} for r, v in AV.RARIDADES.items()},
            "liberados": len(lib & set(AV.POR_ID)), "total": len(AV.POR_ID)}


class PersonagemCfg(BaseModel):
    personagem: dict


def _pg_salvo(q: "Quem") -> dict | None:
    """O personagem salvo no perfil (None se ainda não criou ou se a leitura falhar)."""
    import perfis as PF
    try:
        return PF.sanear(banco.perfil_jogador_ler(q.ator)).get("personagem")
    except Exception:
        return None


def _pg_compradas(q: "Quem") -> set:
    """Peças do personagem compradas na Loja: {"campo:peça"} (compras de itens "av_..." em vigor)."""
    try:
        out = set()
        for c in _pecas_do_passe(q.conta.get("id"), TC.vigentes(TC.compras(q.conta.get("id")))):
            ef = (TC.produto(c["produto_id"]) or {}).get("efeito") or {}
            if ef.get("kind") == "avatar":
                out.add(f"{ef['campo']}:{ef['peca']}")
        return out
    except Exception as e:
        banco.registrar_erro("api.pg_compradas", e)
        return set()


@app.get("/perfil/personagem")
def perfil_personagem(q: Quem = Depends(quem)) -> dict:
    """Editor de personagem: catálogo (abas, peças, cores), a configuração atual e se criar é obrigatório (conta nova)."""
    import perfis as PF
    import personagem as PG
    par = paralelo({"perfil": lambda: banco.perfil_jogador_ler(q.ator), "compradas": lambda: _pg_compradas(q)})
    try:
        doc = PF.sanear(par["perfil"].get())
    except Exception:
        doc = PF.vazio()
    return {"catalogo": PG.catalogo_tela(PG.liberadas(par["compradas"].get(), doc.get("personagem"))), "personagem": doc.get("personagem"),
            "obrigatorio": PG.obrigatorio(str(q.conta.get("criado_em") or ""), doc.get("personagem"))}


@app.post("/perfil/personagem")
def perfil_personagem_salvar(b: PersonagemCfg, q: Quem = Depends(quem)) -> dict:
    """Salva a configuração do personagem no perfil (só a configuração: o app monta a imagem). Não mexe em XP, moedas, carteira nem ranking."""
    import perfis as PF
    import personagem as PG
    try:
        try:
            antes = PF.sanear(banco.perfil_jogador_ler(q.ator)).get("personagem")
        except Exception:
            antes = None
        # o app antigo não conhece o uniforme: o que ele não manda continua como está
        novo = {**{k: antes[k] for k in (*PG.UNIFORME, "corpo") if antes and k in antes}, **b.personagem} if isinstance(b.personagem, dict) else b.personagem
        cfg = PG.validar(novo, PG.liberadas(_pg_compradas(q), antes))
    except PG.ErroPersonagem as e:
        raise HTTPException(400, str(e))
    try:
        atual = PF.sanear(banco.perfil_jogador_ler(q.ator))
        atual["personagem"] = cfg
        atual["atualizado"] = PG.agora_iso()
        banco.perfil_jogador_gravar(q.ator, atual)
        banco.auditar(q.ator.id, "perfil_jogador.personagem", "salvo")
    except Exception as e:
        banco.registrar_erro("api.perfil_personagem", e)
        raise HTTPException(503, "Não consegui salvar seu avatar agora. Tente de novo em instantes.")
    return {"personagem": cfg, "obrigatorio": False}


class PerfilEdicao(BaseModel):
    nome: str | None = None
    usuario: str | None = None
    bio: str | None = None
    avatar: str | None = None
    privacidade: dict | None = None


@app.post("/perfil")
def perfil_salvar(f: PerfilEdicao, q: Quem = Depends(quem)) -> dict:
    """Salva o perfil com as mesmas regras do app antigo: só campos editáveis; nome de usuário único (reservado antes de liberar o antigo,
    troca no máximo a cada 7 dias); avatar só se estiver liberado na coleção. XP, pontos e conquistas nunca vêm daqui."""
    import avatares as AV
    import perfis as PF
    a = q.ator
    atual = PF.sanear(banco.perfil_jogador_ler(a))
    form = {k: v for k, v in f.model_dump().items() if v is not None}
    if form.get("avatar") not in (None, atual["avatar"]):
        if form["avatar"] == PF.FOTO or not AV.pode_equipar(form["avatar"], _pf_colecao(q, _pf_prog(q))):
            raise HTTPException(400, "Esse avatar ainda está bloqueado. " + AV.como_liberar(AV.POR_ID.get(form["avatar"]) or {"desbloqueio": {}}) + ".")
    try:
        novo, mud = PF.editar(atual, form)
    except PF.ErroPerfil as e:
        raise HTTPException(400, str(e))
    try:
        if "usuario" in mud or (novo["usuario"] and not atual["usuario"]):
            if not banco.usuario_reservar(a, novo["usuario_k"]):
                raise HTTPException(400, "Esse nome de usuário já está em uso. Escolha outro.")
            if atual["usuario_k"] and atual["usuario_k"] != novo["usuario_k"]:
                banco.usuario_liberar(a, atual["usuario_k"])
        banco.perfil_jogador_gravar(a, novo)
        banco.auditar(a.id, "perfil_jogador.salvo", ",".join(sorted(form)))
    except HTTPException:
        raise
    except Exception as e:
        banco.registrar_erro("api.perfil_salvar", e)
        raise HTTPException(503, "Não consegui salvar agora. Tente de novo em instantes.")
    return perfil_meu(q)


# ------------------------------------------------------------------ Aprender (Jornada, como no app antigo: jornada.py, jornada_player.py)
# A lição fica no servidor: o app recebe uma pergunta por vez (sem a resposta), manda a resposta e o servidor corrige. Erro volta ao fim
# da fila (sem vidas). No fim, o progresso de estudo é gravado (XP, ofensiva, revisão) e as TickerCoins da sessão são pagas uma vez.
CHAVE_LICAO = "jor_api|{h}"




def _apr_ex_tela(ex: dict) -> dict:
    """Exercício para a tela, SEM a resposta certa (ordenar e pares já vêm embaralhados)."""
    out = {"id": ex["id"], "tipo": ex["tipo"], "pergunta": ex["pergunta"]}
    if ex.get("grafico"):                                  # figura didática desenhada pelo app (candles de exemplo)
        out["grafico"] = ex["grafico"]
    if ex.get("instrucao"):                                # "Escolha apenas UMA…" / "Selecione TODAS…" (antes das alternativas)
        out["instrucao"] = ex["instrucao"]
    if ex["tipo"] in ("escolha", "completar", "multipla"):
        out["opcoes"] = list(ex["opcoes"])
        if ex.get("tocar"):                                # tocar no ponto do gráfico (app antigo: alternativas A, B, C…)
            out["tocar"] = True
    elif ex["tipo"] == "ordenar":
        out["itens"] = JO.embaralhar_itens(ex)
        if ex.get("banco"):                                # montar a frase com o banco de palavras (app antigo: ordenar)
            out["banco"] = True
    elif ex["tipo"] == "pares":
        out["esquerda"] = [a for a, _ in ex["pares"]]
        out["direita"] = JO.embaralhar_pares(ex)
    return out


def _apr_sessao(q: Quem) -> dict | None:
    return banco.cfg_ler(CHAVE_LICAO.format(h=banco._h_conta(q.email))) or None


def _apr_estado(s: dict) -> dict:
    ex = JO.exercicio_atual(s)
    return {"sessao": {"total": s["total"], "feitos": s["feitos"], "pct": JO.progresso_sessao(s), "revisao": s["revisao"],
                       "titulo": ("Simulado" if s.get("simulado") else "Teste de nivelamento") if (s.get("nivelamento") or s.get("simulado")) else ("Revisão" if s["revisao"] else jornada_conteudo().LICAO_POR_ID[s["licao"]]["titulo"])},
            "exercicio": _apr_ex_tela(ex) if ex else None}


def jornada_conteudo():
    import jornada_conteudo as JC
    return JC


@app.get("/aprender")
def aprender(q: Quem = Depends(quem)) -> dict:
    """Trilha de estudo: resumo (XP, meta do dia, ofensiva, revisão) e o mapa das unidades com o estado de cada lição (nada fica trancado)."""
    par = paralelo({"prog": lambda: _prog_estudo(q), "sessao": lambda: _apr_sessao(q)})
    (_, p), s = par["prog"].get(), par["sessao"].get()
    r = JO.resumo(p)
    ne = NV.estado(r["xp"])
    import aprender_areas as AA
    j = JO._jor(p)
    # "mapa" (todas as unidades) continua para os apps antigos; o app novo usa "areas" e abre cada área em /aprender/area/{id}
    return {"resumo": r, "nivel": ne, "mapa": JO.mapa(p), "em_andamento": bool(s and not JO.terminada(s)), "areas": AA.resumo_areas(j["licoes"], j["erros"])}


@app.get("/aprender/area/{area}")
def aprender_area(area: str, cert: str | None = None, q: Quem = Depends(quem)) -> dict:
    """Uma área do Aprender: as trilhas dela (com a próxima lição contada dentro da área) e os erros que esperam revisão ali.
    Em Certificações sem `cert`, devolve a lista de certificações; com `cert`, as trilhas daquela certificação."""
    import aprender_areas as AA
    a = AA.AREA_POR_ID.get(area)
    if not a or (cert is not None and cert not in AA.CERT_POR_ID):
        raise HTTPException(404, "área não encontrada")
    par = paralelo({"prog": lambda: _prog_estudo(q), "nivel": lambda: banco.sis_estado_ler(q.email, "apr_nivel")})
    _, p = par["prog"].get()
    j = JO._jor(p)
    out = {"resumo": JO.resumo(p), "area": a, "cert": AA.CERT_POR_ID.get(cert) if cert else None, "erros": len(AA.erros_da_area(j["erros"], area, cert)),
           "nivelamento": AA.tem_nivelamento(area) and cert is None,
           "simulado": {"questoes": AA.SIMULADO_QUESTOES, "corte": AA.SIMULADO_CORTE} if AA.tem_simulado(cert) else None}
    try:
        out["recomendada"] = (par["nivel"].get() or {}).get(area)
    except Exception:
        out["recomendada"] = None
    if area == "certificacoes" and cert is None:
        return {**out, "certificacoes": AA.certificacoes(j["licoes"]), "mapa": []}
    return {**out, "mapa": AA.mapa_area(j["licoes"], area, cert)}


@app.get("/aprender/aula/{aid}")
def aprender_aula(aid: str, q: Quem = Depends(quem)) -> dict:
    """Texto da aula ligada a uma lição (o mesmo do app antigo), no modo de leitura da pessoa."""
    import edu_conteudo as E
    a = E.POR_ID.get(aid)
    if not a:
        raise HTTPException(404, "aula não encontrada")
    _, p = _prog_estudo(q)
    return {"titulo": a["titulo"], "min": a.get("min"), "texto": ED.texto_aula(a, p.get("modo") or "iniciante"), "graficos": a.get("graficos") or []}


@app.post("/aprender/licao/{lid}")
def aprender_comecar(lid: str, q: Quem = Depends(quem)) -> dict:
    """Começa a lição (ou a revisão, com lid = 'revisao'). Devolve a 1ª pergunta."""
    import aprender_ajustes as AJ
    AJ.atualizar_se_vencido()                            # ajustes da administração (texto/fonte) valem para quem começa agora
    if lid == "revisao":
        _, p = _prog_estudo(q)
        s = JO.iniciar_revisao(p)
        if not s:
            raise HTTPException(400, "Nada para revisar agora. Bom trabalho!")
    elif lid.startswith("simulado:"):                    # simulado de uma certificação: simulado:<cert>
        import aprender_areas as AA
        s = AA.iniciar_simulado(lid.split(":", 1)[1], _agora_brt().date().isoformat())
        if not s:
            raise HTTPException(400, "Esta certificação ainda não tem simulado.")
    elif lid.startswith("nivel:"):                       # teste de nivelamento opcional da área: nivel:<area>
        import aprender_areas as AA
        s = AA.iniciar_nivelamento(lid.split(":", 1)[1])
        if not s:
            raise HTTPException(400, "Esta área ainda não tem teste de nivelamento.")
    elif lid.startswith("revisao:"):                     # revisão só de uma área (e certificação): revisao:<area>[:<cert>]
        import aprender_areas as AA
        partes = lid.split(":")
        area, cert = partes[1], (partes[2] if len(partes) > 2 else None)
        if area not in AA.AREA_POR_ID:
            raise HTTPException(404, "área não encontrada")
        _, p = _prog_estudo(q)
        s = AA.iniciar_revisao_area(JO._jor(p)["erros"], area, cert, JO.TAM_REVISAO)
        if not s:
            raise HTTPException(400, "Nada para revisar nesta área. Bom trabalho!")
    else:
        s = JO.iniciar_sessao(lid)
        if not s:
            raise HTTPException(404, "lição não encontrada")
    banco.cfg_gravar(CHAVE_LICAO.format(h=banco._h_conta(q.email)), s)
    out, l = _apr_estado(s), jornada_conteudo().LICAO_POR_ID.get(s.get("licao") or "") or {}
    if l.get("cartao"):                                    # cartão curto que abre a lição, antes da 1ª pergunta
        out["cartao"] = {"icone": l["icone"], "titulo": l["titulo"], "texto": l["cartao"]}
    return out


class RespostaApr(BaseModel):
    id: str
    resposta: object = None


@app.post("/aprender/responder")
def aprender_responder(r: RespostaApr, q: Quem = Depends(quem)) -> dict:
    """Corrige a pergunta atual (no servidor). Devolve se acertou, a explicação, a resposta certa e a próxima pergunta.
    Na última, conclui: grava o progresso (XP, ofensiva, revisão) e paga as TickerCoins da sessão (uma vez)."""
    s = _apr_sessao(q)
    if not s or JO.terminada(s):
        raise HTTPException(400, "Nenhuma lição em andamento.")
    ex = JO.exercicio_atual(s)
    if ex["id"] != r.id:
        raise HTTPException(409, "Essa pergunta já foi respondida.")
    ok, s2 = JO.responder(s, r.resposta)
    out = {"ok": ok, "explicacao": ex.get("explicacao") or "", "certa": JO.resposta_certa_texto(ex)}
    if ex["tipo"] == "multipla":                         # a tela pinta de verde cada alternativa certa
        out["certas"] = [str(ex["opcoes"][i]) for i in ex["correta"]]
    if not JO.terminada(s2):
        banco.cfg_gravar(CHAVE_LICAO.format(h=banco._h_conta(q.email)), s2)
        return {**out, **_apr_estado(s2), "fim": None}
    if s2.get("nivelamento"):                            # nivelamento: sem XP e sem mexer no progresso; guarda só a trilha recomendada
        import aprender_areas as AA
        res = AA.resultado_nivelamento(s2)
        banco.cfg_gravar(CHAVE_LICAO.format(h=banco._h_conta(q.email)), {})
        try:
            rec = banco.sis_estado_ler(q.email, "apr_nivel") or {}
            rec[res["area"]] = (res["recomendada"] or {}).get("id")
            banco.sis_estado_gravar(q.email, "apr_nivel", rec)
        except Exception as e:
            banco.registrar_erro("api.aprender_nivel", e)
        return {**out, "sessao": None, "exercicio": None, "fim": res}
    def concluir(p: dict):
        antes = {c["id"] for c in ED.conquistas(p) if c["ok"]}
        primeira_vez = bool(s2.get("licao")) and not s2.get("revisao") and not s2.get("simulado") and s2["licao"] not in JO._jor(p)["licoes"]
        p2, res = JO.concluir_sessao(p, s2)
        return p2, (p, p2, res, antes, primeira_vez)
    p, p2, res, antes, primeira_vez = _alterar_progresso(q, concluir)
    try:                                                 # ranking de estudo da semana: só a 1ª conclusão de cada lição pontua
        import estudo_ranking as ER
        pts = ER.pontos(primeira_vez, bool(res.get("perfeita")))
        if pts:
            sem = ER.semana_id(_agora_brt().date())
            banco.sis_estado_gravar(q.email, ER.CHAVE, ER.somar(banco.sis_estado_ler(q.email, ER.CHAVE), sem, pts, _agora_brt().date().isoformat()))
        res["pts_estudo"] = pts
    except Exception as e:
        banco.registrar_erro("api.estudo_ranking", e)
    banco.cfg_gravar(CHAVE_LICAO.format(h=banco._h_conta(q.email)), {})
    novas = [c for c in ED.conquistas(p2) if c["ok"] and c["id"] not in antes]
    res["conquistas_novas"] = [c["titulo"] for c in novas]
    res["tc"] = 0                                        # estudar só dá XP; o campo fica para os apps já instalados
    res["nivel_antes"], res["nivel_depois"] = NV.nivel_de(res["xp_antes"]), NV.nivel_de(res["xp_depois"])
    if s2.get("simulado"):
        import aprender_areas as AA
        res.update(AA.resultado_simulado(s2))
    return {**out, "sessao": None, "exercicio": None, "fim": res}


# ------------------------------------------------------------------ Mercado (botão Mercado da Home): Mercado hoje, busca e leitura de uma ação
_MERC_CACHE: dict = {}


_MERC_TTL_VAZIO = 60.0   # a fonte falhou: espera um pouco antes de tentar de novo


def _merc_cache(chave: str, ttl: float, f):
    """Guarda a resposta de `f()` por `ttl` segundos (cotações mudam devagar e as fontes limitam consultas).

    A falha também é guardada, por `_MERC_TTL_VAZIO`. Sem isso, uma fonte fora do ar ou lenta faz CADA
    pedido pagar a espera dela — e a Home é a primeira tela de todo mundo. Pior: como a fonte limita
    consultas, repetir a chamada a cada pedido alimenta o próprio bloqueio que causou a falha.
    HTTPException passa direto: é resposta deliberada (ex.: cripto inexistente), não fonte indisponível."""
    agora = time.time()
    c = _MERC_CACHE.get(chave)
    if c and agora - c[0] < (ttl if c[1] else _MERC_TTL_VAZIO):
        return c[1]
    try:
        v = f()
    except HTTPException:
        raise
    except Exception:
        v = None
    _MERC_CACHE[chave] = (agora, v)
    return v


def _merc_lido(chave: str) -> str | None:
    """Quando o dado guardado foi lido da fonte ('AAAA-MM-DDTHH:MM', Brasília): a tela mostra a hora verdadeira, não a de agora."""
    from datetime import datetime, timedelta, timezone
    c = _MERC_CACHE.get(chave)
    return datetime.fromtimestamp(c[0], timezone(timedelta(hours=-3))).strftime("%Y-%m-%dT%H:%M") if c else None


def _merc_empresa(e: dict) -> dict:
    return {"ticker": e["ticker"], "nome": e["nome"], "setor": e.get("setor"), "logo": _logo_ativo(e["ticker"])}


@app.get("/noticias")
def noticias_ver(tema: str | None = None, q: Quem = Depends(quem)) -> dict:
    """Notícias do mercado (Google Notícias, últimos 7 dias), agrupadas por acontecimento e ordenadas por relevância. `tema` filtra (juros, cripto…)."""
    import noticias_api as NA
    return NA.noticias(tema)


@app.get("/mercado/busca")
def mercado_busca(texto: str = "", q: Quem = Depends(quem)) -> dict:
    """Empresas do catálogo pelo nome, código ou setor (ex.: 'petro', 'VALE3', 'bancos')."""
    import recursos as R
    t = (texto or "").strip()[:40]
    if len(t) < 2:
        return {"itens": []}
    import mercado_api as MA
    acoes = [_merc_empresa(e) for e in R.buscar_catalogo(t, 12) if e.get("ticker") in R.POR_TICKER]
    return {"itens": MA.buscar_criptos(t)[:6] + MA.buscar_fundos(t)[:6] + acoes}


def _merc_tk(tk: str) -> str:
    import recursos as R
    t = (tk or "").upper().strip()
    if t not in R.POR_TICKER:
        raise HTTPException(404, "Essa ação ainda não está no Mercado do app.")
    return t


@app.get("/mercado/acao/{tk}")
def mercado_acao(tk: str, q: Quem = Depends(quem)) -> dict:
    """Tela Gráfico de uma ação: preço, variação do dia e as velas de 1 ano. A análise é do jogador (ver mercado_api.montar_acao)."""
    import mercado_api as MA
    import recursos as R
    t = _merc_tk(tk)
    serie = _merc_cache("hist:" + t + ":1a", 900, lambda: MA.historico(t, "1a")) or []
    if not serie:
        raise HTTPException(424, "Não consegui os dados dessa ação agora. Tente de novo em instantes.")  # 424 e não 5xx: o app não fica repetindo
    return {**MA.montar_acao(t, serie, R.POR_TICKER[t]), "logo": _logo_ativo(t), "lido_em": _merc_lido("hist:" + t + ":1a")}


@app.get("/mercado/acao/{tk}/historico")
def mercado_acao_historico(tk: str, periodo: str = "1a", q: Quem = Depends(quem)) -> dict:
    import mercado_api as MA
    t = _merc_tk(tk)
    p = periodo if periodo in MA.PERIODOS else "1a"
    serie = _merc_cache(f"hist:{t}:{p}", 120 if MA.PERIODOS[p][2] else 900, lambda: MA.historico(t, p)) or []
    return {"periodo": p, "serie": serie, "variacao": MA.variacao_periodo(serie)}


def _merc_fundo(tk: str) -> str:
    import mercado_api as MA
    t = (tk or "").upper().strip()
    if t not in MA.FUNDOS:
        raise HTTPException(404, "Esse fundo ainda não está no Mercado do app.")
    return t


@app.get("/mercado/fundo/{tk}")
def mercado_fundo(tk: str, q: Quem = Depends(quem)) -> dict:
    """FII ou ETF: preço, variação do dia e as velas de 1 ano (Yahoo)."""
    import mercado_api as MA
    t = _merc_fundo(tk)
    serie = _merc_cache(f"hist:{t}:1a", 900, lambda: MA.historico(t, "1a")) or []
    if not serie:
        raise HTTPException(424, "Não consegui os dados desse fundo agora. Tente de novo em instantes.")
    return {**MA.montar_fundo(t, serie), "logo": _logo_ativo(t), "lido_em": _merc_lido(f"hist:{t}:1a")}


@app.get("/mercado/fundo/{tk}/historico")
def mercado_fundo_historico(tk: str, periodo: str = "1a", q: Quem = Depends(quem)) -> dict:
    import mercado_api as MA
    t = _merc_fundo(tk)
    p = periodo if periodo in MA.PERIODOS else "1a"
    serie = _merc_cache(f"hist:{t}:{p}", 120 if MA.PERIODOS[p][2] else 900, lambda: MA.historico(t, p)) or []
    return {"periodo": p, "serie": serie, "variacao": MA.variacao_periodo(serie)}


def _merc_cripto(gid: str) -> tuple[str, str]:
    import mercado_api as MA
    c = next((c for c in MA.CRIPTOS if c[0] == (gid or "").lower().strip()), None)
    if not c:
        raise HTTPException(404, "Criptomoeda não encontrada.")
    return c[0], c[2]


@app.get("/mercado/cripto/{gid}")
def mercado_cripto(gid: str, q: Quem = Depends(quem)) -> dict:
    """Tela Gráfico de uma criptomoeda: preço em dólar, variação do dia e as velas de 1 ano (Binance)."""
    import mercado_api as MA
    g, sim = _merc_cripto(gid)
    serie = _merc_cache(f"hist:{g}:dias", 300, lambda: MA.historico_cripto(sim, "1a", juntar=False)) or []
    if not serie:
        raise HTTPException(424, "Não consegui os dados dessa criptomoeda agora. Tente de novo em instantes.")
    return {**MA.montar_cripto(g, serie), "lido_em": _merc_lido(f"hist:{g}:dias")}


@app.get("/mercado/cripto/{gid}/historico")
def mercado_cripto_historico(gid: str, periodo: str = "1a", q: Quem = Depends(quem)) -> dict:
    import mercado_api as MA
    g, sim = _merc_cripto(gid)
    p = periodo if periodo in MA.PERIODOS_CRIPTO else "1a"
    serie = _merc_cache(f"hist:{g}:{p}", 60 if MA.PERIODOS_CRIPTO[p][2] else 300, lambda: MA.historico_cripto(sim, p)) or []
    return {"periodo": p, "serie": serie, "variacao": MA.variacao_periodo(serie)}


# ---- aviso das linhas que a pessoa desenhou no Gráfico (ver linhas_aviso.py)
class LinhaIn(BaseModel):
    tipo: str
    preco: float


class LinhasIn(BaseModel):
    linhas: list[LinhaIn] = []          # vazia = parar de avisar sobre este ativo


def _linhas_ativo(tipo: str, tk: str) -> dict:
    """Confere o ativo da rota e devolve {caminho, codigo, moeda}."""
    if tipo == "acao":
        t = _merc_tk(tk)
    elif tipo == "fundo":
        t = _merc_fundo(tk)
    elif tipo == "cripto":
        t, sim = _merc_cripto(tk)
        return {"caminho": f"/mercado/cripto/{t}", "codigo": sim, "moeda": "US$"}
    else:
        raise HTTPException(404, "Ativo não encontrado.")
    return {"caminho": f"/mercado/{tipo}/{t}", "codigo": t, "moeda": "R$"}


def _linhas_serie(caminho: str, periodo: str) -> list[dict]:
    """As mesmas velas (e o mesmo cache) que a tela Gráfico usa."""
    import mercado_api as MA
    _, _, tipo, tk = caminho.split("/")
    if tipo == "cripto":
        g, sim = _merc_cripto(tk)
        if periodo == "1a":
            return _merc_cache(f"hist:{g}:dias", 300, lambda: MA.historico_cripto(sim, "1a", juntar=False)) or []
        return _merc_cache(f"hist:{g}:{periodo}", 60, lambda: MA.historico_cripto(sim, periodo)) or []
    return _merc_cache(f"hist:{tk}:{periodo}", 120 if MA.PERIODOS[periodo][2] else 900, lambda: MA.historico(tk, periodo)) or []


def _linhas_velas(caminho: str, desde: str) -> list[dict]:
    """Velas desde `desde`: as de hoje e, só se a linha for mais antiga, as da semana e as do ano."""
    import linhas_aviso as LA
    series: list[list[dict]] = []
    for p in ("1d", "1s", "1a"):
        series.append(_linhas_serie(caminho, p))
        v = LA.juntar(*series)
        if v and v[0]["t"] <= desde:
            break
    return LA.juntar(*series)


@app.post("/mercado/{tipo}/{tk}/linhas")
def mercado_linhas(tipo: str, tk: str, body: LinhasIn, q: Quem = Depends(quem)) -> dict:
    """Guarda os suportes e resistências que a pessoa marcou neste ativo, para avisar quando o preço chegar neles."""
    import linhas_aviso as LA
    ativo = _linhas_ativo(tipo, tk)
    linhas = LA.linhas_validas([x.model_dump() for x in body.linhas])
    serie = _linhas_serie(ativo["caminho"], "1d") if linhas else []
    doc = LA.guardar(banco.sis_estado_ler(q.email, LA.CHAVE), ativo, linhas, _agora_brt().strftime("%Y-%m-%dT%H:%M"), serie[-1]["c"] if serie else None)
    try:
        banco.sis_estado_gravar(q.email, LA.CHAVE, doc)
    except Exception as e:
        _erro(e)
    return {"ok": True, "vigiando": len(linhas)}


@app.post("/mercado/linhas/conferir")
def mercado_linhas_conferir(q: Quem = Depends(quem)) -> dict:
    """O app chama ao abrir e a cada 5 min: o preço chegou em alguma linha desde que ela foi feita? Cada linha avisa uma vez só."""
    import linhas_aviso as LA
    doc = banco.sis_estado_ler(q.email, LA.CHAVE)
    achados = {}
    for a in doc.get("itens") or []:
        vivas = [l for l in a["linhas"] if not l.get("tocou")]
        if not vivas:
            continue
        try:
            velas = _linhas_velas(a["caminho"], min(l["desde"] for l in vivas))
        except HTTPException:                                  # ativo que saiu do Mercado
            continue
        for l in vivas:
            t = LA.toque(velas, l)
            if t:
                achados[(a["caminho"], l["tipo"], l["preco"], l["desde"])] = (a, l, t)
    novos = []
    if achados:
        for a, l, t in achados.values():
            n = LA.notificacao(a, l, t)
            if banco.notif_inserir(q.ator, n):                 # a chave única impede aviso repetido se duas conferências correrem juntas
                novos.append({"titulo": n["titulo"], "grafico": n["dados"]["grafico"]})
        doc = banco.sis_estado_ler(q.email, LA.CHAVE)          # relê: a pessoa pode ter mexido nas linhas enquanto as cotações vinham
        for a in doc.get("itens") or []:
            for l in a["linhas"]:
                x = achados.get((a["caminho"], l["tipo"], l["preco"], l["desde"]))
                if x:
                    l["tocou"] = x[2]
        banco.sis_estado_gravar(q.email, LA.CHAVE, doc)
    return {"novos": novos}


@app.get("/treino/grafico")
def treino_grafico_novo(tarefas: BackgroundTasks, q: Quem = Depends(quem)) -> dict:
    """Cinco gráficos novos, criados pelo jogo (empresas fictícias), já com a correção (não vale prêmio, então o app corrige na hora)."""
    import treino_grafico as TG
    tarefas.add_task(TG.repor)                             # deixa os próximos prontos, depois de responder
    return {"graficos": TG.prontos()}


# ------------------------------------------------------------------ Cenário econômico (botão da tela inicial) e dados da Home
@app.get("/cenario")
def cenario(q: Quem = Depends(quem)) -> dict:
    """Cenário econômico do Brasil: o mesmo cálculo da página Economia do app antigo (macro_servico, cache de 30 min para todos)."""
    import cenario_api as CA
    import macro_servico as MS

    def ler():
        try:
            return MS.cenario_compartilhado()
        except Exception as e:
            banco.registrar_erro("api.cenario", e)
            return None
    foto = _merc_cache("cenario", 1800, ler)
    if not foto or not foto.get("indicadores"):
        raise HTTPException(424, "Não consegui os indicadores da economia agora. Tente de novo em instantes.")
    return CA.montar(foto)


@app.get("/trade/saldo")
def trade_saldo(q: Quem = Depends(quem)) -> dict:
    """Saldo do Trade Game (o T$ do cabeçalho). Leve: uma leitura."""
    return {"saldo": TCA.saldo_trade(q.email)}


def _agenda(tem_cla: bool, agora=None) -> dict:
    """As datas que viram aviso no celular (app/lib/avisos_celular.dart): fim da temporada e, para quem tem clã, a guerra. Só datas, sem consulta."""
    from datetime import datetime, timedelta, timezone
    a = (agora or datetime.now(timezone.utc)).astimezone(timezone(timedelta(hours=-3)))
    fim = (a.replace(day=1, hour=0, minute=0, second=0, microsecond=0) + timedelta(days=32)).replace(day=1)
    out = {"temporada_fim": int(fim.timestamp() * 1000), "guerras": []}
    if tem_cla:
        try:
            import clan_guerra_viva as GV
            cfg = GV.config()
            j = GV.janela(a, cfg)
            dura, prox = j["fim"] - j["inicio"], j["proxima"]
            out["guerras"] = [[int(i.timestamp() * 1000), int((i + dura).timestamp() * 1000)] for i in (j["inicio"], prox, prox + timedelta(days=7)) if i + dura > a and cfg["ativa"]]
        except Exception as e:
            banco.registrar_erro("api.agenda", e)
    return out


@app.get("/home")
def home(q: Quem = Depends(quem)) -> dict:
    """O que a tela inicial mostra além do /eu: Pregão Orbit (4 indicadores do Mercado hoje), missões do dia e o último veredito
    do cenário econômico (leitura já gravada, sem consultar as fontes)."""
    with banco.pre_carregar_estados(q.email, _CHAVES_HOME):       # os estados da pessoa saem de UMA consulta
        return _home(q)


_CHAVES_HOME = ("trofeus", "caminho_liga", "saldo_trade", "comp_ordens", "comp_cart", "passe_batalha", "setups_colecao")


def _cla_de(email: str) -> dict | None:
    """O clã da pessoa (também o fechado: é o dela), se ainda existe."""
    import clan_servico as CS
    m = CS.meu_cla(email)
    c = CS.cla(m["clan_id"]) if m else None
    return c if c and c["estado"] == "ativo" else None


def _home(q: Quem) -> dict:
    import home_game as HG
    import jogar
    import macro_servico as MS
    par = paralelo({"dados": lambda: banco.ler_dados(q.ator, q.email), "macro": MS.ler_exibicao, "rel": lambda: banco.social_relacoes(q.ator), "cla": lambda: _cla_de(q.email)})
    try:
        prog = ED.normalizar((par["dados"].get() or {}).get("edu_progresso"))
        miss = HG.resumo_missoes(jogar.resumo(prog)["missoes"])
    except Exception:
        miss = HG.resumo_missoes([])
    try:
        ex = par["macro"].get()
        ger = ((ex or {}).get("snap") or {}).get("geral") or {}
        cen = {"veredito": ger.get("v")} if ger.get("v") else None
    except Exception:
        cen = None
    try:                                                   # o topo da Home: a melhor divisão entre os dois jogos 
        import trofeus as TF
        doc = _trof_meu(q)
        jogo = max(TF.JOGOS, key=lambda j: doc[j]["t"])
        comp = {"jogo": jogo, "t": doc[jogo]["t"], "divisao": TF.divisao(doc[jogo]["t"]), "fim_temporada": TF.fim_pendente(doc),
                "jogos": {j: {"t": doc[j]["t"], "max": doc[j]["max"], "divisao": TF.divisao(doc[j]["t"])} for j in TF.JOGOS}}
        try:                                               # prêmios esperando no caminho da liga (bolinha na faixa da liga)
            import caminho_liga as CL
            comp["premios"] = CL.prontos(_caminho_doc(q), CL.da_temporada(doc))
        except Exception:
            comp["premios"] = 0
        st = _torneio_status()
        t = doc.get("trn") or {}
        trn = {"aberto": st["aberto"], "segundos": st.get("segundos"), "inscrito": bool(t.get("id") == st["id"] and t.get("insc"))}
    except Exception:
        comp, trn = None, None
    try:                                                   # pedidos de amizade esperando resposta (bolinha no botão Amigos)
        import amigos as AM
        pedidos = sum(1 for r in (par["rel"].get() or {}).values() if r.get("estado") == AM.RECEBIDA)
    except Exception:
        pedidos = 0
    try:
        st = TCA.saldo_trade(q.email)
    except Exception:
        st = None
    try:                                                   # cartão de patrimônio: Carteira + Trade
        import wallet_game as WG
        sc = TCA.situacao(q.email)["pat"] if WG._participa(q.email) else None
    except Exception:
        sc = None
    try:                                                   # o cartão do Ticker Pass: nível, pontos dentro dele e prêmios esperando
        import passe_batalha as PS
        t = PS.tela(_passe_doc(q))
        passe = {**{k: t[k] for k in ("nivel", "no_nivel", "pontos_nivel")}, "prontos": sum(1 for li in t["linhas"] for k in ("g", "p") if li[k]["pode"])}
    except Exception:
        passe = None
    try:                                                   # o clã no cartão do jogador
        c = par["cla"].get()
        cla = {"nome": c["nome"], "brasao": c.get("brasao")} if c else None
    except Exception:
        cla = None
    try:                                                   # quantos setups estão ativos na Minha Mesa
        import setups_dados as SD
        ativos = len(SD.equipados(q.email))
    except Exception:
        ativos = None
    return {"agenda": _agenda(bool(cla)), "setups": ativos, "missoes": miss, "cenario": cen, "passe": passe, "cla": cla, "competicao": comp, "torneio": trn, "amigos": {"pedidos": pedidos}, "saldo_trade": st,
            "saldo_carteira": sc}


@app.get("/trade/relatorio")
def trade_relatorio(q: Quem = Depends(quem)) -> dict:
    """Relatório do Trader: Hoje, Semana e Temporada de uma vez (a tela troca de aba sem esperar). Só leitura.
    Troféus, Carteira e Aprender entram à parte: sem dado, o campo vem None."""
    with banco.pre_carregar_estados(q.email, ("trade_relatorio", "trofeus", "estudo_semana", "comp_cart")):
        return _trade_relatorio(q)


def _trade_relatorio(q: Quem) -> dict:
    import relatorio_trader as RT
    hoje = _agora_brt().date()
    temp = _temporada()
    doc = banco.sis_estado_ler(q.email, RT.CHAVE)
    out = {p: RT.relatorio(doc, p, hoje) for p in RT.PERIODOS}
    extra: dict = {p: {"trofeus": None, "carteira": None, "aprender": None} for p in RT.PERIODOS}
    try:
        import trofeus as TF
        t = _trof_doc(q.email)
        for p, v in zip(RT.PERIODOS, (TF.pontos_dia(t, hoje.isoformat()), TF.pontos_semana(t, TF.semana_id(hoje)), TF.pontos_temporada(t, temp))):
            extra[p]["trofeus"] = v
    except Exception as e:
        banco.registrar_erro("api.relatorio_trofeus", e)
    try:
        import estudo_ranking as ER
        est = banco.sis_estado_ler(q.email, ER.CHAVE)
        for p, v in zip(RT.PERIODOS, (ER.pts_do_dia(est, hoje.isoformat()), ER.pts_da_semana(est, ER.semana_id(hoje)), ER.pts_da_temporada(est, temp))):
            extra[p]["aprender"] = v
    except Exception as e:
        banco.registrar_erro("api.relatorio_estudo", e)
    try:
        import competicao as C
        cart = banco.comp_carteira_ler(q.ator)
        if isinstance(cart, dict) and cart.get("v") == 1 and cart.get("hist"):
            for p, v in zip(RT.PERIODOS, (C.retorno_dia(cart), C.retorno_periodo(cart, C.inicio_semana(hoje)), C.retorno_periodo(cart, C.inicio_mes(hoje)))):
                extra[p]["carteira"] = None if v is None else round(v * 100, 2)
    except Exception as e:
        banco.registrar_erro("api.relatorio_carteira", e)
    return {p: {**out[p], **extra[p]} for p in RT.PERIODOS}


@app.get("/home/cotacoes")
def home_cotacoes(q: Quem = Depends(quem)) -> dict:
    """Ibovespa e dólar do dia, à parte da Home: dependem de uma fonte externa que pode demorar ou cair, e a
    primeira tela do app não pode esperar por ela. O app desenha a Home na hora e preenche quando isto chega."""
    import inicio_painel as IP
    try:
        hoje = _merc_cache("hoje", 600, IP.mercado_hoje) or []
    except Exception:
        hoje = []
    return {"hoje": hoje[:4]}


# ------------------------------------------------------------------ Histórico de partidas e Missões
@app.get("/trade/batalhas")
def trade_batalhas(q: Quem = Depends(quem)) -> dict:
    """Histórico de batalhas (dentro do Relatório do Trader): os últimos duelos, com o placar e os setups dos dois lados."""
    with banco.pre_carregar_estados(q.email, ("jogos_placar", "trade_hist", "perfil_jogador", "trofeus", "conquistas_batalha", "tc_equipado")):
        return _trade_batalhas(q)


def _trade_batalhas(q: Quem) -> dict:
    import historico_jogos as HJ
    import setups as SU
    try:
        placar = J.sanear(banco.jogos_placar_ler(q.ator))
    except Exception:
        placar = {}
    d = HJ.batalhas(banco.sis_estado_ler(q.email, HJ.CHAVE_TRADE), placar)
    for h in d["itens"]:
        for lado in (h["eu"], h["adv"]):
            if lado:
                lado["setups"] = [{"id": c, "nivel": n, "nome": (SU.info(c) or {}).get("nome") or "Setup"} for c, n in lado.get("setups") or []]
    return {**d, "avatar_img": _lado_confronto(q.email, {})["avatar_img"]}


def _batalha_de(email: str, pid: str) -> dict | None:
    """Um duelo do histórico de batalhas da pessoa."""
    import historico_jogos as HJ
    return next((h for h in HJ.batalhas(banco.sis_estado_ler(email, HJ.CHAVE_TRADE), None)["itens"] if h["id"] == pid), None)


@app.post("/trade/batalhas/{pid}/cla")
def trade_batalha_no_cla(pid: str, q: Quem = Depends(quem)) -> dict:
    """Manda o replay no chat do clã da pessoa. O placar sai do histórico dela, nunca do app. Não existe envio para amigos."""
    import clan_servico as CS
    import clan_social as K
    b = _batalha_de(q.email, pid)
    if not b or not b.get("eu") or not b.get("adv"):
        raise HTTPException(404, "O replay desta batalha não está mais disponível.")
    m = CS.meu_cla(q.email)
    if not m:
        raise HTTPException(400, "Entre em um clã para mandar o replay no chat.")
    _tela_replay(pid, q.email)                             # só manda o que dá para abrir
    _soc(K.enviar_replay, m["clan_id"], q.email, b)
    return {"ok": True}


@app.get("/clas/{clan_id}/chat/{mid}/replay")
@rota_do_cla
def clas_chat_replay(clan_id: str, mid: str, q: Quem = Depends(quem)) -> dict:
    """O replay que um membro mandou no chat, visto do lado dele. Só o que a tela do replay desenha: nada de saldo, estratégia ou conta."""
    import clan_social as K
    r = _soc(K.replay_do_chat, clan_id, q.email, mid)
    t, lado = _tela_replay(r["pid"], r["de"]), _lado_confronto(r["de"], {})
    ops = lambda l: [{k: o.get(k) for k in ("direcao", "indice_entrada", "preco_entrada", "indice_saida", "preco_saida", "pct")} for o in l or []]  # noqa: E731
    b = _batalha_de(r["de"], r["pid"]) or {}
    adv = b.get("adv") or {}
    return {"meu": r["de"] == q.email, "nome": lado["nome"], "avatar_img": lado["avatar_img"], "ativo": r["ativo"], "resultado": r["resultado"],
            "adv": {k: adv.get(k) for k in ("nome", "avatar_img") if adv.get(k)},
            "tela": {"candles": t["candles"], "revelados": t["revelados"], "mesa": {"operacoes": ops((t.get("mesa") or {}).get("operacoes"))},
                     "adversarios": [{"rotulo": a.get("rotulo"), "ops": ops(a.get("ops"))} for a in t.get("adversarios") or []],
                     "finais": [{"voce": x == "eu", "pct_total": (b.get(x) or {}).get("pct")} for x in ("eu", "adv")]}}


@app.get("/trade/batalhas/{pid}")
def trade_batalha_replay(pid: str, q: Quem = Depends(quem)) -> dict:
    """O gráfico e as operações de um duelo que já acabou, para assistir ao replay. Só leitura: não paga nem registra nada."""
    return {"tela": _tela_replay(pid, q.email)}


def _tela_replay(pid: str, email: str) -> dict:
    b = _sala(OL.ler, pid, email, _agora())
    v, p = b.get("v") or {}, b.get("p") or {}
    if b.get("estado") != "jogo" or p.get("fase") != "fim":
        raise HTTPException(404, "O replay desta batalha não está mais disponível.")
    return TG.args_mesa(v, p, {}, _agora())


@app.get("/jogos/historico")
def jogos_historico(q: Quem = Depends(quem)) -> dict:
    """Todas as partidas do jogador nos dois jogos (solo e online), da mais nova para a mais antiga (historico_jogos.py)."""
    import battle_dados as BD
    import historico_jogos as HJ
    try:
        trade = banco.sis_estado_ler(q.email, HJ.CHAVE_TRADE)
    except Exception:
        trade = {}
    try:
        placar = J.sanear(banco.jogos_placar_ler(q.ator))
    except Exception:
        placar = {}
    try:
        tk = BD.ler_pessoa(banco, q.email).get("hist") or []
    except Exception:
        tk = []
    return HJ.montar(trade, placar, tk)


@app.get("/missoes")
def missoes(q: Quem = Depends(quem)) -> dict:
    """Todas as missões: as de estudo (do dia e o desafio da semana, jogar.py) e as da carteira (do dia, da semana e especiais,
    wallet_game.py). Só leitura: quem conclui e paga é o próprio jogo, como no app antigo."""
    import jogar
    out = {"estudo": None, "carteira": [], "regra": jogar.REGRA}
    try:
        prog = ED.normalizar((banco.ler_dados(q.ator, q.email) or {}).get("edu_progresso"))
        r = jogar.resumo(prog)
        out["estudo"] = {"dia": r["missoes"], "semana": r["semanal"], "pontos": r["pontos"], "ofensiva": r["ofensiva"], "xp_hoje": r["xp_hoje"]}
    except Exception as e:
        banco.registrar_erro("api.missoes_estudo", e)
    try:
        import wallet_game as W
        res = W.avaliar(q.email, q.conta.get("id"), registrar_visita=False) if CARTEIRA_LIGADA else {}
        for m in res.get("missoes") or []:
            out["carteira"].append({"id": m.get("id"), "periodo": m.get("periodo"), "nome": m.get("nome"), "descricao": m.get("descricao"),
                                    "objetivo": m.get("objetivo"), "progresso": m.get("progresso") or 0, "meta": m.get("meta") or 1,
                                    "feita": bool(m.get("feita")), "recompensa": m.get("recompensa") or {}})
    except Exception as e:
        banco.registrar_erro("api.missoes_carteira", e)
    return out


# ------------------------------------------------------------------ Eventos e recompensas, e o glossário da Ajuda (atalhos da aba Jogos)
@app.get("/eventos")
def eventos(q: Quem = Depends(quem)) -> dict:
    """Eventos ativos e recompensas (como jogos_app.pagina_eventos do app antigo, só leitura): campanhas de TickerCoins, baú diário,
    baús de progresso, a temporada do Hunter Pass, o desafio da semana e as últimas TickerCoins ganhas. Resgates ficam na Loja."""
    from datetime import datetime, timedelta, timezone
    cid = q.conta.get("id")
    agora = datetime.now(timezone.utc)
    out = {"campanhas": [], "bau": None, "baus_pendentes": 0, "desafio": None, "recompensas": []}
    par = paralelo({"bau": lambda: TC.bau_diario(cid), "baus": lambda: TC.baus_status(cid, _baus_elegiveis(q)), "dados": lambda: banco.ler_dados(q.ator, q.email),
                    "hist": lambda: TC.historico(cid, 40) if cid else []})
    try:
        for c in TC.config().get("campanhas") or []:
            ini, fim = TC._de_iso(c.get("inicio")), TC._de_iso(c.get("fim"))
            if ini and fim and ini <= agora < fim:
                out["campanhas"].append({"rotulo": str(c.get("rotulo") or "Campanha"), "fim": (fim - timedelta(hours=3)).strftime("%d/%m %H:%M"),
                                         "multiplicador": c.get("multiplicador", 1)})
    except Exception:
        pass
    try:
        out["bau"] = par["bau"].get()
        out["baus_pendentes"] = sum(1 for el in par["baus"].get() if not el["aberto"])
    except Exception:
        pass
    try:
        prog = ED.normalizar((par["dados"].get() or {}).get("edu_progresso"))
        import jogar as JG
        d = JG.desafio_semana(prog)
        out["desafio"] = {k: d.get(k) for k in ("titulo", "texto", "atual", "alvo", "ok", "pontos")}
    except Exception:
        pass
    try:
        for r in par["hist"].get():
            if int(r.get("delta") or 0) > 0:
                out["recompensas"].append({"descricao": str(r.get("descricao") or "Ticker Coins"), "em": str(r.get("criado_em") or "")[:10],
                                           "tc": int(r["delta"])})
            if len(out["recompensas"]) >= 10:
                break
    except Exception:
        pass
    return out


@app.get("/ajuda/glossario")
def ajuda_glossario(q: Quem = Depends(quem)) -> dict:
    """Os termos do glossário central do app (o mesmo dos tooltips do app antigo): o que é e para que serve."""
    import glossario as GL
    return {"termos": [{"termo": k, "oque": v[0], "pra_que": v[1]} for k, v in sorted(GL.GLOSSARIO.items(), key=lambda x: x[0].lower())]}


@app.get("/ajuda/glossario/completo")
def ajuda_glossario_completo(q: Quem = Depends(quem)) -> dict:
    """O mesmo glossário da tela Glossário do Streamlit: glossário do app + indicadores + termos extras + glossário central (nome completo,
    níveis Iniciante/Intermediário/Avançado, fórmula, exemplo, interpretação e limitações). A rota antiga (/ajuda/glossario) continua para os apps antigos."""
    import educacao as ED
    import glossario as GL
    import glossario_central as GC
    out = []
    for it in ED.buscar_glossario("", GL.GLOSSARIO):
        d = {"termo": it["termo"], "definicao": it.get("definicao") or "", "uso": it.get("uso") or "", "formula": it.get("formula") or ""}
        if it.get("relacionados"):
            d["relacionados"] = list(it["relacionados"])
        e = GC.achar(it["central"]) if it.get("central") else None
        if e:
            niveis = {m: [{"r": r, "t": t} for r, t in (GC.explicacao(e["sigla"], m) or {}).get("linhas", [])] for m in ("iniciante", "intermediario", "avancado")}
            d["central"] = {"pt": e["pt"], "en": e["en"], "alias": list(e["alias"]),
                            "classes": ([GC.CLASSE_ROTULO[c] for c in e["classes"]] if len(e["classes"]) < len(GC.CLASSES) else ["Todas as classes de ativos"]), "niveis": niveis}
        out.append(d)
    return {"termos": out}


# ------------------------------------------------------------------ Social (atalho Amigos da aba Jogos): amigos, pedidos, classificação e desafios
# As regras são as do app antigo (amigos.py + banco.py, seção "Amigos"): tudo parte da conta logada, a outra ponta é um hash de conta
# (nunca o e-mail) que só o servidor resolve, e bloqueio esconde os perfis nos dois sentidos.
class SocialAlvo(BaseModel):
    h: str


class SocialPedido(BaseModel):
    usuario: str


class SocialResposta(BaseModel):
    h: str
    aceitar: bool


class SocialDenuncia(BaseModel):
    h: str
    motivo: str
    texto: str = ""


class SocialDesafio(BaseModel):
    h: str
    jogo: str                     # trade | ticker
    corrida: str | None = None    # só no Trade Battle (padrão: a primeira duração do jogo)


def _social_erro(fn, *a):
    import amigos as AM
    try:
        return fn(*a)
    except (AM.ErroAmigos, ValueError) as e:
        raise HTTPException(400, str(e) or "Pedido inválido.")
    except banco.SemPermissao as e:
        raise HTTPException(403, str(e))


def _social_cartao(h: str, email: str, doc: dict, placares: dict, ativos: dict, amigo: bool, estudos: dict) -> dict | None:
    """Linha da lista: nome, @usuario, avatar, nível (se mostra), atividade (só amigos) e o placar dos dois jogos (se mostra).
    `estudos`: {e-mail: dados de estudo} de todos da lista (lidos juntos)."""
    import amigos as AM
    import perfis as PF
    from datetime import datetime, timezone
    p = PF.sanear(doc)
    if not p["usuario"]:
        return None
    pv = p["privacidade"]
    x = {"h": h, "usuario": p["usuario"], "nome": p["nome"] or p["usuario"], "avatar_img": _avatar_img(None, p.get("personagem"))}
    if pv["mostrar_nivel"]:
        try:
            x["nivel"] = NV.nivel_de(PF.progresso((estudos.get(email) or {}).get("edu_progresso"))["xp"])
        except Exception:
            x["nivel"] = None
    if amigo:
        x["atividade"] = AM.atividade(ativos.get(email), datetime.now(timezone.utc))
    if pv["mostrar_jogos"]:
        d = J.sanear(placares.get(email))
        x["trade"] = {"pts": d[J.TRADE]["pts"], "vitorias": d[J.TRADE]["vitorias"], "partidas": d[J.TRADE]["partidas"]}
        x["ticker"] = {"v": d[J.TICKER]["v"], "e": d[J.TICKER]["e"], "d": d[J.TICKER]["d"]}
    return x


@app.get("/social")
def social(q: Quem = Depends(quem)) -> dict:
    """Tudo da tela Social: eu, amigos (com atividade e placar), pedidos recebidos e enviados e convites para jogar ainda válidos."""
    import amigos as AM
    from datetime import datetime, timedelta, timezone
    a = q.ator
    par = paralelo({"rel": lambda: _social_erro(banco.social_relacoes, a), "mapa": lambda: banco.sis_perfis_por_hash(30), "placares": lambda: banco.sis_comp_todos(J.CH_PLACAR, cache_s=15),
                    "ativos": lambda: banco.sis_ativos_desde((datetime.now(timezone.utc) - timedelta(days=7)).isoformat(timespec="seconds")), "trof": lambda: _trof_doc(q.email),
                    "trof_todos": _trof_todos})
    rel, mapa = par["rel"].get(), par["mapa"].get()
    placares = {r["email"]: r["dados"] for r in par["placares"].get()}
    try:
        ativos = par["ativos"].get()
    except Exception:
        ativos = {}
    eu_h = banco._h_conta(q.email)
    par2 = paralelo({"estudos": lambda: _estudos_de([mapa[h][0] for h in {eu_h, *rel} if h in mapa]), "convites": lambda: banco.convites_recebidos(a, rel)})
    estudos = par2["estudos"].get()
    out = {"eu": None, "amigos": [], "recebidos": [], "enviados": [], "convites": []}
    import trofeus as TF
    meu_trof = par["trof"].get()
    if eu_h in mapa:
        out["eu"] = _social_cartao(eu_h, q.email, mapa[eu_h][1], placares, ativos, False, estudos)
    for h, r in rel.items():
        if h not in mapa:
            continue
        c = _social_cartao(h, mapa[h][0], mapa[h][1], placares, ativos, r["estado"] == AM.AMIGOS, estudos)
        if c:
            {AM.AMIGOS: out["amigos"], AM.RECEBIDA: out["recebidos"], AM.ENVIADA: out["enviados"]}[r["estado"]].append(c)
    amigos_h = {x["h"] for x in out["amigos"]}
    riv = TF.rival(meu_trof, amigos_h)
    try:
        todos = {e: d for e, d in par["trof_todos"].get() if banco._h_conta(e) in amigos_h or e == q.email}
        coroa = _coroa_semana(q, amigos_h, todos)
    except Exception:
        coroa = None
    for x in out["amigos"]:
        x["h2h"] = meu_trof["h2h"].get(x["h"])
        x["rival"] = x["h"] == riv
        x["coroa"] = x["h"] == coroa
    if out["eu"]:
        out["eu"]["coroa"] = eu_h == coroa
    try:
        for cv in par2["convites"].get():
            de = next((x for x in out["amigos"] if x["h"] == cv["h"]), None)
            if de:
                out["convites"].append({"h": cv["h"], "usuario": de["usuario"], "nome": de["nome"], "avatar_img": de["avatar_img"],
                                        "jogo": cv["jogo"], "jogo_nome": AM.JOGOS_CONVITE.get(cv["jogo"], cv["jogo"]), "codigo": cv["codigo"]})
    except Exception:
        pass
    return out


@app.get("/social/buscar")
def social_buscar(texto: str = "", q: Quem = Depends(quem)) -> dict:
    """Jogadores pelo nome ou @usuario (sem quem bloqueou ou foi bloqueado, sem perfis invisíveis, sem contas de 16 e 17 anos que não são minhas
    amigas e sem a própria conta)."""
    import amigos as AM
    import perfis as PF
    if not PT.pode(q.email, "amigos"):
        raise HTTPException(403, PT.MSG["amigos"])
    t = (texto or "").strip()[:30]
    if len(t.lstrip("@")) < 2:
        return {"itens": []}
    a = q.ator
    eu = banco._h_conta(q.email)
    par = paralelo({"rel": lambda: _social_erro(banco.social_relacoes, a), "blq": lambda: banco.social_bloqueados(a), "por": lambda: banco.social_bloqueado_por(a)})
    rel = par["rel"].get()
    esconder = set(par["blq"].get()) | par["por"].get() | {eu}
    itens = []
    for h, (email, doc) in banco.sis_perfis_por_hash(30).items():
        p = PF.sanear(doc)
        if h in esconder or not p["usuario"] or p["privacidade"]["visivel"] == "ninguem":
            continue
        itens.append({"h": h, "email": email, "usuario": p["usuario"], "nome": p["nome"] or p["usuario"],
                      "avatar_img": _avatar_img(None, p.get("personagem")),
                      "estado": (rel.get(h) or {}).get("estado")})
    achados = [i for i in AM.buscar(itens, t)[:60] if i["estado"] == AM.AMIGOS or not PT.protegida(i["email"])]
    return {"itens": [{k: v for k, v in i.items() if k != "email"} for i in achados[:15]]}


@app.post("/social/pedir")
def social_pedir(d: SocialPedido, q: Quem = Depends(quem)) -> dict:
    r = _social_erro(banco.amigo_pedir, q.ator, d.usuario.strip().lstrip("@"))
    return {"ok": True, "resultado": r, "msg": "Agora vocês são amigos!" if r == "aceito" else "Pedido de amizade enviado."}


@app.post("/social/responder")
def social_responder(d: SocialResposta, q: Quem = Depends(quem)) -> dict:
    if not _social_erro(banco.amigo_responder, q.ator, d.h, d.aceitar):
        raise HTTPException(400, "Esse pedido não existe mais.")
    return {"ok": True}


@app.post("/social/remover")
def social_remover(d: SocialAlvo, q: Quem = Depends(quem)) -> dict:
    """Desfaz a amizade, cancela o pedido enviado ou recusa o recebido."""
    _social_erro(banco.amigo_remover, q.ator, d.h)
    return {"ok": True}


@app.post("/social/bloquear")
def social_bloquear(d: SocialAlvo, q: Quem = Depends(quem)) -> dict:
    _social_erro(banco.bloquear, q.ator, d.h)
    return {"ok": True}


@app.post("/social/denunciar")
def social_denunciar(d: SocialDenuncia, q: Quem = Depends(quem)) -> dict:
    ok = _social_erro(banco.denunciar, q.ator, d.h, d.motivo, d.texto)
    return {"ok": True, "msg": _msg_denuncia(d.motivo) if ok else "Você já denunciou este perfil hoje."}


def _vitrine(email: str) -> dict:
    """A vitrine do perfil de outro jogador: divisão (e troféus) de cada jogo e os setups que ele equipou. Só sai quando a privacidade dele já mostra os jogos."""
    try:
        import setups as SU
        import setups_dados as SD
        import trofeus as TF
        t = _trof_doc(email)
        div = {}
        for j in ("trade", "ticker"):
            d = TF.divisao(int(t[j]["t"]))
            div[j] = {**{k: d[k] for k in ("id", "nome", "cor", "nivel")}, "trofeus": int(t[j]["t"])}
        sets, nv = [], SD.niveis_equipados(email)
        for sid in SD.equipados(email)[:SU.MAX_EQUIPADOS]:
            i = SU.info(sid)
            if i:
                sets.append({**{k: i[k] for k in ("id", "nome", "subtitulo", "tipo", "direcao", "cores", "carta")}, "nivel": nv.get(sid) or 1})
        return {"divisao": div, "setups": sets}
    except Exception as e:
        banco.registrar_erro("api.vitrine", e)
        return {}


def _perfil_cla(email: str) -> dict | None:
    """O clã de quem está sendo visto (nome, nível e cargo), para a faixa do perfil. Clã escondido da busca não aparece."""
    import clan_servico as CS
    try:
        m = CS.meu_cla(email)
        c = CS.cla(m["clan_id"]) if m else None
    except Exception:
        return None
    return {**{k: c[k] for k in ("nome", "sigla", "brasao", "nivel")}, "cargo": m["cargo"]} if c and c["estado"] == "ativo" and c["publico"] else None


def _perfil_nos_dois(q: "Quem", h: str) -> dict:
    """O placar das partidas entre quem vê e quem é visto, com o meu rosto (é dado meu: não depende da privacidade do outro)."""
    try:
        meu = (banco.sis_perfis_por_hash(30).get(banco._h_conta(q.email)) or (None, {}))[1]
        import perfis as PF
        return {"h2h": _trof_doc(q.email)["h2h"].get(h), "eu_img": _avatar_img(None, PF.sanear(meu).get("personagem"))}
    except Exception:
        return {}


@app.get("/social/perfil/{h}")
def social_perfil(h: str, q: Quem = Depends(quem)) -> dict:
    """Perfil de outro jogador, filtrado pela privacidade dele (perfis.publico; amigos veem mais)."""
    import amigos as AM
    import perfis as PF
    achado = banco.sis_perfis_por_hash(30).get(str(h))                    # quem muda o perfil ou a privacidade descarta esta cópia na hora
    if not achado:
        raise HTTPException(404, "Jogador não encontrado.")
    email, doc = achado
    alvo = _social_erro(banco.perfil_alvo, q.ator, PF.sanear(doc)["usuario"], achado)
    if not alvo:
        raise HTTPException(404, "Este perfil não está disponível.")
    amigo = alvo["rel"] == AM.AMIGOS
    p = PF.sanear(doc)
    if not alvo["completo"]:
        return {**PF.restrito(doc), "h": h, "rel": alvo["rel"], "dono": False, "avatar_img": _avatar_img(None, PF.sanear(doc).get("personagem")), "restrito": True}
    with banco.pre_carregar_varios([(email, CHAVE_TROFEUS), (email, "setups_colecao"), (email, CHAVE_CB), (q.email, CHAVE_TROFEUS)]):
        return _social_perfil(q, h, email, doc, p, alvo, amigo)


def _social_perfil(q: Quem, h: str, email: str, doc: dict, p: dict, alvo: dict, amigo: bool) -> dict:
    import amigos as AM
    import perfis as PF
    par = paralelo({"dados": lambda: banco.sis_dados_de(email), "placares": lambda: banco.sis_comp_todos(J.CH_PLACAR, cache_s=15),
                    "conta": lambda: banco.sis_conta_por_email(email), "cla": lambda: _perfil_cla(email)})
    prog = PF.progresso((par["dados"].get() or {}).get("edu_progresso"))
    rt = rk = None
    try:
        linhas = par["placares"].get()
        placar = J.sanear(next((r["dados"] for r in linhas if r["email"] == email), None))
        fora = contas.fora_do_ranking()
        linhas = [r for r in linhas if r["email"] not in fora]
        rt, rk = J.montar_ranking(J.TRADE, linhas, email), J.montar_ranking(J.TICKER, linhas, email)   # posição de quem está sendo visto (igual ao Streamlit)
    except Exception:
        placar = J.sanear(None)
    try:
        conta = par["conta"].get() or {}
    except Exception:
        conta = {}
    desde = conta.get("criado_em")
    pub = PF.publico(doc, desde, prog, PF.jogos(placar, rt, rk), amigo=amigo, estat=J.estatisticas(placar), historico=PF.historico_publico(placar)) or PF.restrito(doc)
    av = p["avatar"] if p["avatar"] != PF.FOTO else PF.AVATAR_PADRAO
    extra: dict = {}
    if pub.get("xp") is not None:
        import nivel as NV
        ne = NV.estado(pub["xp"])
        extra = {"xp_pct": ne["pct"], "xp_max": bool(ne["maximo"])}        # barra de XP do perfil (o app não recalcula nível)
    if pub.get("jogos"):
        extra["vitrine"] = _vitrine(email)
    if pub.get("estat") is not None:                                       # só quem mostra as estatísticas
        try:
            extra["desempenho"] = J.desempenho(placar)
        except Exception:
            pass
    if pub.get("conquistas") is not None:
        extra["medalhas_batalha"] = _pf_medalhas(email)
    if amigo:
        from datetime import datetime, timezone
        extra["atividade"] = AM.atividade(conta.get("ultimo_login"), datetime.now(timezone.utc))
    if not alvo["dono"]:
        extra.update(_perfil_nos_dois(q, h))
    extra["cla"] = par["cla"].get()
    return {**{k: v for k, v in pub.items() if k != "foto"}, **extra, "h": h, "rel": alvo["rel"], "dono": alvo["dono"], "avatar_img": _avatar_img(None, p.get("personagem")), "restrito": False}


CHAVE_DESAFIO = "dsf|{de}|{para}"       # o desafio PvP pendente de `de` para `para`: {jogo, id} da partida escondida
DESAFIO_VALIDO_S = 180                   # quem desafia espera no máximo 3 minutos


@app.post("/social/desafiar")
def social_desafiar(d: SocialDesafio, q: Quem = Depends(quem)) -> dict:
    """Desafio PvP direto: cria a partida online escondida (o mesmo motor da sala privada, sem código na tela) e manda o convite ao
    amigo. Quem desafia espera em GET /social/desafio; quando o amigo aceita, a partida começa sozinha para os dois."""
    _exigir_tempo(q)
    import amigos as AM
    rel = (_social_erro(banco.social_relacoes, q.ator).get(d.h) or {}).get("estado")
    if rel != AM.AMIGOS:
        raise HTTPException(400, "Você só pode desafiar amigos.")
    if d.jogo == "trade":
        corrida = TB.corrida_aberta(d.corrida) if TB.spec_corrida(d.corrida or "") else "rapida"      # o mesmo X1 do BATALHAR, ou "vivo"
        s = _sala(OL.criar_sala, q.email, TB.spec_corrida(corrida)["tf"], _agora(), TB.FORMATO_PADRAO, corrida)
    elif d.jogo == "ticker":
        import battle_online_dados as BOD
        s = _tk_on(BOD.criar_sala, q.email)
    else:
        raise HTTPException(400, "Jogo inválido.")
    sid, cod = s.get("id"), s.get("codigo") or ""
    if not cod:
        raise HTTPException(400, "Você já está em uma partida em andamento. Termine ou saia dela para desafiar.")
    _social_erro(banco.convite_jogo_enviar, q.ator, d.h, d.jogo, cod)
    banco.cfg_gravar(CHAVE_DESAFIO.format(de=banco._h_conta(q.email), para=d.h), {"jogo": d.jogo, "id": sid, "em": time.time()})
    return {"jogo": d.jogo, "id": sid}


def _desafio_fase(jogo: str, pid: str, email: str) -> str:
    """'aguardando' (ninguém entrou ainda), 'comecou' (a partida está valendo) ou 'cancelada'."""
    if jogo == "trade":
        b = _sala(OL.ler, pid, email, _agora())
        if b.get("estado") == "cancelada":
            return "cancelada"
        return "comecou" if b.get("estado") == "jogo" else "aguardando"
    import battle_online_dados as BOD
    v = _tk_on(BOD.ler, pid, email)
    f = v.get("fase")
    return "aguardando" if f == "aguardando" else ("cancelada" if f == "cancelada" else "comecou")


@app.get("/social/desafio")
def social_desafio(h: str, q: Quem = Depends(quem)) -> dict:
    """Situação do desafio que a conta logada mandou para `h`: aguardando, aceito (a partida começou), recusado ou expirado."""
    eu = banco._h_conta(q.email)
    dsf = banco.cfg_ler(CHAVE_DESAFIO.format(de=eu, para=_social_erro(banco._hash_ok, h))) or {}
    if not dsf.get("id"):
        return {"estado": "expirado"}
    if dsf.get("recusado"):
        return {"estado": "recusado", "jogo": dsf["jogo"], "id": dsf["id"]}
    fase = _desafio_fase(dsf["jogo"], dsf["id"], q.email)
    if fase == "comecou":
        return {"estado": "aceito", "jogo": dsf["jogo"], "id": dsf["id"]}
    if fase == "cancelada" or time.time() - float(dsf.get("em") or 0) > DESAFIO_VALIDO_S:
        return {"estado": "expirado", "jogo": dsf["jogo"], "id": dsf["id"]}
    return {"estado": "aguardando", "jogo": dsf["jogo"], "id": dsf["id"], "resta": max(0, int(DESAFIO_VALIDO_S - (time.time() - float(dsf.get("em") or 0))))}


@app.post("/social/desafio/cancelar")
def social_desafio_cancelar(d: SocialAlvo, q: Quem = Depends(quem)) -> dict:
    """Quem desafiou desiste (ou o tempo acabou): fecha a partida escondida e apaga o convite."""
    eu, outro = banco._h_conta(q.email), _social_erro(banco._hash_ok, d.h)
    chave = CHAVE_DESAFIO.format(de=eu, para=outro)
    dsf = banco.cfg_ler(chave) or {}
    if dsf.get("id"):
        try:
            if _desafio_fase(dsf["jogo"], dsf["id"], q.email) == "aguardando":
                if dsf["jogo"] == "trade":
                    _sala(OL.sair, dsf["id"], q.email, _agora())
                else:
                    import battle_online_dados as BOD
                    _tk_on(BOD.sair, dsf["id"], q.email)
        except HTTPException:
            pass
    banco.cfg_apagar(chave)
    banco.cfg_apagar(f"cvj|{outro}|{eu}")
    return {"ok": True}


@app.post("/social/convite/entrar")
def social_convite_entrar(d: SocialAlvo, q: Quem = Depends(quem)) -> dict:
    """Aceitar o desafio: entra na partida do amigo e ela começa na hora para os dois (sem sala de espera nem código)."""
    _exigir_tempo(q)
    cv = next((c for c in _social_erro(banco.convites_recebidos, q.ator) if c["h"] == d.h), None)
    if not cv:
        raise HTTPException(400, "Esse desafio expirou.")
    try:
        if cv["jogo"] == "trade":
            s = _sala(OL.entrar_na_sala, q.email, cv["codigo"], _agora())
            criador = (((OL._row(s["id"]) or {}).get("dados") or {}).get("sala") or {}).get("criador")
            _sala(OL.iniciar, s["id"], criador, _agora())
        else:
            import battle_online_dados as BOD
            s = _tk_on(BOD.entrar_na_sala, q.email, cv["codigo"])
            dados = (BOD._partida_row(s["id"]) or {}).get("dados") or {}
            for e in (q.email, ((dados.get("jog") or {}).get("a") or {}).get("email")):
                if e:
                    _tk_on(BOD.estou_pronto, s["id"], e)
    finally:
        banco.convite_apagar(q.ator, d.h)
    return {"jogo": cv["jogo"], "id": s.get("id")}


@app.post("/social/convite/recusar")
def social_convite_recusar(d: SocialAlvo, q: Quem = Depends(quem)) -> dict:
    """Recusar o desafio: avisa quem desafiou (que está esperando) e apaga o convite."""
    eu, de = banco._h_conta(q.email), _social_erro(banco._hash_ok, d.h)
    chave = CHAVE_DESAFIO.format(de=de, para=eu)
    dsf = banco.cfg_ler(chave)
    if dsf:
        banco.cfg_gravar(chave, {**dsf, "recusado": True})
    _social_erro(banco.convite_apagar, q.ator, d.h)
    return {"ok": True}


# ------------------------------------------------------------------ ranking semanal entre amigos (com a coroa) e torneio de fim de semana
def _trof_todos() -> list[tuple[str, dict]]:
    import trofeus as TF
    temp = _temporada()
    out = []
    try:
        for r in _rk_todos(CHAVE_TROFEUS):
            out.append((r["email"], TF.sanear(r["dados"], temp)[0]))
    except Exception:
        pass
    return out


def _coroa_semana(q: "Quem", amigos_h: set[str], docs: dict) -> str | None:
    """Hash do 1º da semana PASSADA entre você e seus amigos (quem usa a coroa nesta semana). Precisa de saldo positivo."""
    import trofeus as TF
    from datetime import timedelta
    passada = TF.semana_id(_agora_brt().date() - timedelta(days=7))
    melhor, pts = None, 0
    for email, d in docs.items():
        h = banco._h_conta(email)
        if email != q.email and h not in amigos_h:
            continue
        p = TF.pontos_semana_passada(d, passada)
        if p is not None and p > pts:
            melhor, pts = h, p
    return melhor


def _ranking_estudo(q: "Quem", perfis: dict, ok) -> dict:
    """Quem mais estudou na semana: pontos só pela 1ª conclusão de cada lição. Zera toda segunda."""
    import estudo_ranking as ER
    sem = ER.semana_id(_agora_brt().date())
    linhas = []
    try:
        for r in _rk_todos(ER.CHAVE):
            v = ER.pts_da_semana(r["dados"], sem)
            if v > 0 and ok(r["email"]):
                linhas.append((v, r["email"]))
    except Exception as e:
        _erro(e, 503)
    linhas.sort(key=lambda x: (-x[0], x[1]))
    saida = [_rk_linha(i, e, perfis, q.email, v) for i, (v, e) in enumerate(linhas, 1)]
    meu = next((x for x in saida if x["eu"]), None) or _rk_linha(None, q.email, perfis, q.email, 0)
    hoje = _agora_brt().date()
    try:
        meu["hoje"] = ER.pts_do_dia(banco.sis_estado_ler(q.email, ER.CHAVE), hoje.isoformat())
    except Exception:
        meu["hoje"] = 0
    if meu.get("pos") and meu["pos"] > 1:                                  # quantos pontos faltam para passar quem está logo acima
        meu["falta"] = max(1, int(saida[meu["pos"] - 2]["valor"]) - int(meu["valor"] or 0) + 1)
    return {"jogo": "estudo", "nome": "Estudo", "total": len(saida), "linhas": saida[:100], "eu": meu, "unidade": "pontos de estudo",
            "zera_em_dias": 7 - hoje.weekday(), "hora": _agora_brt().strftime("%H:%M")}


def _ranking_semana(q: "Quem", perfis: dict) -> dict:
    """Você e seus amigos pelo saldo de troféus desta semana (os dois jogos). Zera toda segunda; o 1º da semana passada usa a coroa."""
    import trofeus as TF
    sem = TF.semana_id(_agora_brt().date())
    amigos = _rk_amigos(q) or set()
    docs = {e: d for e, d in _trof_todos() if e == q.email or banco._h_conta(e) in amigos}
    if q.email not in contas.fora_do_ranking():
        docs.setdefault(q.email, _trof_doc(q.email))
    coroa = _coroa_semana(q, amigos, docs)
    linhas = sorted(((TF.pontos_semana(d, sem), e) for e, d in docs.items()), key=lambda x: (-x[0], x[1]))
    saida = [_rk_linha(i, e, perfis, q.email, p, {"coroa": banco._h_conta(e) == coroa}) for i, (p, e) in enumerate(linhas, 1)]
    from datetime import timedelta
    hoje = _agora_brt().date()
    return {"jogo": "semana", "nome": "Semana dos amigos", "total": len(saida), "linhas": saida, "eu": next((x for x in saida if x["eu"]), None),
            "unidade": "troféus na semana", "zera_em_dias": 7 - hoje.weekday(), "hora": _agora_brt().strftime("%H:%M")}


TORNEIOS = False                            # os torneios (fim de semana e da hora) voltam depois do lançamento: ninguém entra e nada é cobrado ou pago


def _torneios_ligados() -> None:
    if not TORNEIOS:
        raise HTTPException(409, "Os torneios chegam em breve.")


def _torneio_status() -> dict:
    """O torneio atual (aberto de sexta a domingo) ou o próximo, com quanto falta para abrir ou fechar."""
    import trofeus as TF
    from datetime import datetime, timedelta
    agora = _agora_brt()
    hoje = agora.date()
    tid = TF.torneio_id(hoje)
    if tid:
        fim = datetime.combine(date_from_iso(tid) + timedelta(days=3), datetime.min.time(), tzinfo=agora.tzinfo)
        return {"id": tid, "aberto": True, "segundos": int((fim - agora).total_seconds())}
    sexta = hoje + timedelta(days=(4 - hoje.weekday()) % 7)
    ini = datetime.combine(sexta, datetime.min.time(), tzinfo=agora.tzinfo)
    return {"id": sexta.isoformat(), "aberto": False, "segundos": int((ini - agora).total_seconds())}


def date_from_iso(s: str):
    from datetime import date
    return date.fromisoformat(s)


def _torneio_classificacao(tid: str) -> list[tuple[int, str]]:
    import trofeus as TF
    out = []
    for e, d in _trof_todos():
        t = d.get("trn") or {}
        if t.get("id") == tid and t.get("insc"):
            out.append((TF.pontos_torneio(t), e))
    out.sort(key=lambda x: (-x[0], x[1]))
    return out


def _ranking_torneio(q: "Quem", perfis: dict, ok) -> dict:
    st = _torneio_status()
    cl = [(p, e) for p, e in _torneio_classificacao(st["id"]) if ok(e)]
    saida = [_rk_linha(i, e, perfis, q.email, p) for i, (p, e) in enumerate(cl, 1)]
    return {"jogo": "torneio", "nome": "Torneio de fim de semana", "total": len(saida), "linhas": saida[:100], "eu": next((x for x in saida if x["eu"]), None),
            "unidade": "pontos", "hora": _agora_brt().strftime("%H:%M")}


def _torneio_premio_anterior(q: "Quem") -> dict | None:
    """Prêmio do torneio do fim de semana passado para o top 3, pago uma vez (a chave do crédito impede pagar de novo)."""
    if not TORNEIOS:
        return None
    import trofeus as TF
    from datetime import timedelta
    hoje = _agora_brt().date()
    sexta_passada = hoje - timedelta(days=(hoje.weekday() - 4) % 7 or 7)
    tid = sexta_passada.isoformat()
    if TF.torneio_id(hoje) == tid:                         # ainda é o fim de semana dele: nada a pagar
        return None
    cl = _torneio_classificacao(tid)
    pos = next((i for i, (p, e) in enumerate(cl, 1) if e == q.email and p > 0), None)
    if not pos or pos > len(TF.TORNEIO_PREMIOS):
        return None
    tc = TF.TORNEIO_PREMIOS[pos - 1]
    try:
        lin = TC.creditar(q.conta.get("id"), tc, "bonus:torneio", f"Torneio de fim de semana {tid}: {pos}º lugar", f"trn:{q.conta.get('id')}:{tid}", tid)
        return {"id": tid, "pos": pos, "tc": tc, "novo": not (lin or {}).get("duplicado")}
    except Exception as e:
        banco.registrar_erro("api.torneio_premio", e)
        return None


@app.get("/torneio")
def torneio(q: Quem = Depends(quem)) -> dict:
    """Torneio de fim de semana: aberto de sexta a domingo, para quem se inscreve. Valem as 5 melhores partidas online (troféus
    ganhos em cada uma; perder não tira pontos). Top 3 ganha TC na segunda."""
    import trofeus as TF
    st = _torneio_status()
    doc = _trof_meu(q)
    t = doc.get("trn") or {}
    meu = t if t.get("id") == st["id"] else {}
    rk = _ranking_torneio(q, _rk_perfis(), lambda e: True)
    return {**st, "inscrito": bool(meu.get("insc")), "pontos": TF.pontos_torneio(meu), "partidas": len(meu.get("jogos") or []),
            "melhores": sorted((max(0, int(x)) for x in (meu.get("jogos") or [])), reverse=True)[:TF.TORNEIO_PARTIDAS],
            "conta": TF.TORNEIO_PARTIDAS, "premios": list(TF.TORNEIO_PREMIOS), "inscritos": rk["total"], "top": rk["linhas"][:10], "eu": rk["eu"],
            "premio_anterior": _torneio_premio_anterior(q)}


@app.post("/torneio/inscrever")
def torneio_inscrever(q: Quem = Depends(quem)) -> dict:
    """Inscreve a pessoa no torneio deste fim de semana."""
    _torneios_ligados()
    import trofeus as TF
    st = _torneio_status()
    if not st["aberto"]:
        raise HTTPException(400, "As inscrições abrem na sexta-feira.")
    doc = _trof_meu(q)
    TF.inscrever(doc, st["id"])
    banco.sis_estado_gravar(q.email, CHAVE_TROFEUS, doc)
    return {"ok": True}


@app.post("/social/revanche")
def social_revanche(d: SocialAlvo, jogo: str = "ticker", q: Quem = Depends(quem)) -> dict:
    """Revanche: o mesmo desafio PvP direto de /social/desafiar, para o adversário da última partida (só entre amigos)."""
    return social_desafiar(SocialDesafio(h=d.h, jogo=jogo), q)


# ------------------------------------------------------------------ Carteira: extrato de operações e conquistas (atalhos "Mais da sua carteira")
@app.get("/carteira/historico")
def carteira_historico(q: Quem = Depends(quem)) -> dict:
    """Extrato da carteira virtual (o mesmo 'ext' do app antigo): compras, vendas, proventos, desdobramentos e ordens recusadas,
    do mais novo para o mais antigo, com o nome e o logo de cada ativo."""
    import ativos_jogo as A
    est = banco.comp_carteira_ler(q.ator) or {}
    itens = []
    for x in reversed((est.get("ext") or [])[-200:]):
        if not isinstance(x, dict):
            continue
        tk = str(x.get("t") or "")
        try:
            rot = A.rotulo(tk)
        except Exception:
            rot = tk
        itens.append({**{k: x.get(k) for k in ("d", "tipo", "t", "q", "p", "v", "r", "m")}, "rotulo": rot, "logo": _logo_ativo(tk)})
    compras = sum(1 for x in itens if x["tipo"] in ("compra", "aporte"))
    vendas = [x for x in itens if x["tipo"] == "venda"]
    return {"itens": itens, "resumo": {"compras": compras, "vendas": len(vendas), "resultado_vendas": round(sum(float(x.get("r") or 0) for x in vendas), 2),
                                        "proventos": round(sum(float(x.get("v") or 0) for x in itens if x["tipo"] == "provento"), 2)}}


@app.get("/carteira/conquistas")
def carteira_conquistas(q: Quem = Depends(quem)) -> dict:
    """Conquistas da carteira (wallet_game do app antigo): as desbloqueadas com a data e as que faltam, com a recompensa."""
    try:
        import wallet_game as W
        res = W.avaliar(q.email, q.conta.get("id"), registrar_visita=False)
        cs = [{k: c.get(k) for k in ("id", "nome", "descricao", "emblema", "cor", "recompensa", "desbloqueada_em")} for c in res.get("conquistas") or []]
    except Exception as e:
        banco.registrar_erro("api.carteira_conquistas", e)
        cs = []
    return {"itens": cs, "ok": sum(1 for c in cs if c.get("desbloqueada_em")), "total": len(cs)}


# ------------------------------------------------------------------ Clãs (criação, entrada, cargos, convites, expulsão)
class ClaCriar(BaseModel):
    chave: str
    nome: str
    sigla: str
    lema: str = ""
    descricao: str = ""
    brasao: str = ""
    capa: str = ""
    publico: bool = True
    aprovacao_manual: bool = False


class ClaEntrar(BaseModel):
    chave: str


class ClaEmail(BaseModel):
    email: str


class ClaConvidar(BaseModel):
    h: str                        # o jogador, pelo mesmo código da tela Social (nunca pelo e-mail)


class ClaCargo(BaseModel):
    email: str
    cargo: str


class ClaSolicitar(BaseModel):
    mensagem: str = ""


class ClaDecidir(BaseModel):
    aceitar: bool


class ClaEditar(BaseModel):
    nome: str | None = None
    sigla: str | None = None
    lema: str | None = None
    descricao: str | None = None
    brasao: str | None = None
    capa: str | None = None
    publico: bool | None = None
    deposito_minimo: int | None = None
    aprovacao_manual: bool | None = None


def _cla_op(fn, *a, **k):
    import clan_base as CB
    try:
        return fn(*a, **k)
    except CB.ErroCla as e:
        raise HTTPException(400, str(e))


@app.get("/clas")
@rota_do_cla
def clas_listar(busca: str = "", pagina: int = 0, por_pagina: int = 20, ordem: str = "nivel", q: Quem = Depends(quem)) -> dict:
    """Busca e ranking de clãs (paginado). Mostra só dados públicos."""
    import clan_servico as CS
    return CS.listar(busca[:40], max(0, pagina), por_pagina, ordem, q.email)


def _cla_avatares(d: dict) -> dict:
    """Põe o avatar de cada membro na lista (o rosto no bate-papo e na aba Membros)."""
    if d.get("membros_lista"):
        perfis = _rk_perfis()
        for m in d["membros_lista"]:
            m["avatar_img"] = _avatar_img(None, (perfis.get(m["email"]) or {}).get("personagem")) or _avatar_bot(m["nome"])
            m["h"] = banco._h_conta(m["email"])                 # tocar no rosto abre o perfil
    return d


@app.get("/clas/meu")
@rota_do_cla
def clas_meu(q: Quem = Depends(quem)) -> dict:
    """Meu clã (se houver) e meus convites pendentes."""
    import clan_servico as CS
    par = paralelo({"eu": lambda: CS.meu_cla(q.email), "convites": lambda: CS.convites_meus(q.email)})
    m = par["eu"].get()
    return {"cla": _cla_avatares(CS.detalhe(m["clan_id"], q.email)) if m else None, "convites": par["convites"].get(), "eu": q.email}


@app.post("/clas")
@rota_do_cla
def clas_criar(b: ClaCriar, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    if not (8 <= len(b.chave) <= 80):
        raise HTTPException(400, "Operação sem identificador.")
    dados = {"nome": b.nome, "sigla": b.sigla, "lema": b.lema, "descricao": b.descricao, "brasao": b.brasao, "capa": b.capa, "publico": b.publico,
             "regras": {"aprovacao_manual": b.aprovacao_manual}}
    return _cla_op(CS.criar, q.email, dados, b.chave)


@app.get("/clas/{clan_id}")
@rota_do_cla
def clas_detalhe(clan_id: str, tarefas: BackgroundTasks, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    d = _cla_op(CS.detalhe, clan_id, q.email)
    if d.get("meu_cargo"):
        tarefas.add_task(_cla_presenca, clan_id, q.email)     # depois da resposta: ninguém espera por isto
    return _cla_avatares(d)


def _cla_presenca(clan_id: str, email: str) -> None:
    """Presença no clã: no máximo 1 escrita por minuto."""
    import clan_servico as CS
    try:
        CS.batimento(clan_id, email)
    except Exception as e:
        banco.registrar_erro("api.clas_batimento", e)


@app.post("/clas/{clan_id}/entrar")
@rota_do_cla
def clas_entrar(clan_id: str, b: ClaEntrar, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    if not (8 <= len(b.chave) <= 80):
        raise HTTPException(400, "Operação sem identificador.")
    return _cla_op(CS.entrar, clan_id, q.email, b.chave)


@app.post("/clas/{clan_id}/sair")
@rota_do_cla
def clas_sair(clan_id: str, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    return _cla_op(CS.sair, clan_id, q.email)


def _cla_jogador(email: str, doc: dict, estudos: dict) -> dict | None:
    """Nome, @usuario, rosto e nível (se a pessoa mostra) para as listas de Recrutar. Nunca o e-mail. `estudos`: os dados de estudo de todos da lista (_estudos_de)."""
    import perfis as PF
    p = PF.sanear(doc)
    if not p["usuario"]:
        return None
    x = {"h": banco._h_conta(email), "usuario": p["usuario"], "nome": p["nome"] or p["usuario"], "avatar_img": _avatar_img(None, p.get("personagem")) or _avatar_bot(p["nome"] or p["usuario"]), "nivel": None}
    if p["privacidade"]["mostrar_nivel"]:
        try:
            x["nivel"] = NV.nivel_de(PF.progresso((estudos.get(email) or {}).get("edu_progresso"))["xp"])
        except Exception:
            pass
    return x


def _estudos_de(emails) -> dict:
    """{e-mail: dados de estudo} de uma lista de pessoas, em uma consulta. Sem conseguir ler, a lista sai sem o nível."""
    try:
        return banco.sis_dados_de_varios(emails)
    except Exception:
        return {}


@app.get("/clas/{clan_id}/recrutar")
@rota_do_cla
def clas_recrutar(clan_id: str, texto: str = "", q: Quem = Depends(quem)) -> dict:
    """Quem dá para convidar. Sem texto: os amigos sem clã. Com texto: jogadores pelo nome ou @usuario (sem bloqueados nem perfis invisíveis)."""
    import amigos as AM
    import clan_servico as CS
    import perfis as PF
    par = paralelo({"pode": lambda: _cla_op(CS.situacao_convites, clan_id, q.email, []), "rel": lambda: _social_erro(banco.social_relacoes, q.ator),
                    "mapa": lambda: banco.sis_perfis_por_hash(30)})
    par["pode"].get()                                                      # sem permissão, nada do que foi lido sai daqui
    t = (texto or "").strip()[:30]
    busca = len(t.lstrip("@")) >= 2
    rel, mapa = par["rel"].get(), par["mapa"].get()
    if busca:
        eu = banco._h_conta(q.email)
        fora = set(banco.social_bloqueados(q.ator)) | banco.social_bloqueado_por(q.ator) | {eu}
        cand = []
        for h, (email, doc) in mapa.items():
            p = PF.sanear(doc)
            amigo = (rel.get(h) or {}).get("estado") == AM.AMIGOS
            if h not in fora and p["usuario"] and (amigo or p["privacidade"]["visivel"] != "ninguem"):
                cand.append({"email": email, "doc": doc, "usuario": p["usuario"], "nome": p["nome"] or p["usuario"]})
        amigos_h = {h for h, r in rel.items() if r["estado"] == AM.AMIGOS}
        cand = [c for c in AM.buscar(cand, t)[:60] if banco._h_conta(c["email"]) in amigos_h or not PT.protegida(c["email"])][:15]
    else:
        cand = [{"email": mapa[h][0], "doc": mapa[h][1]} for h, r in rel.items() if r["estado"] == AM.AMIGOS and h in mapa]
    sit = _cla_op(CS.situacao_convites, clan_id, q.email, [c["email"] for c in cand])
    itens = []
    cand = [c for c in cand if busca or sit[c["email"]] != "com_cla"]
    estudos = _estudos_de([c["email"] for c in cand])
    for c in cand:
        x = _cla_jogador(c["email"], c["doc"], estudos)
        if x:
            itens.append({**x, "estado": sit[c["email"]]})
    return {"itens": sorted(itens, key=lambda x: x["nome"].lower())}


@app.post("/clas/{clan_id}/convidar")
@rota_do_cla
def clas_convidar(clan_id: str, b: ClaConvidar, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    _cla_op(CS.situacao_convites, clan_id, q.email, [])
    alvo = banco.sis_perfis_por_hash().get(b.h)
    if not alvo or b.h in set(banco.social_bloqueados(q.ator)) | banco.social_bloqueado_por(q.ator):
        raise HTTPException(400, "Jogador não encontrado.")
    import amigos as AM
    if PT.protegida(alvo[0]) and (_social_erro(banco.social_relacoes, q.ator).get(b.h) or {}).get("estado") != AM.AMIGOS:
        raise HTTPException(400, "Jogador não encontrado.")
    return _cla_op(CS.convidar, clan_id, q.email, alvo[0])


@app.post("/clas/{clan_id}/convite/recusar")
@rota_do_cla
def clas_convite_recusar(clan_id: str, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    return CS.recusar_convite(clan_id, q.email)


@app.post("/clas/{clan_id}/solicitar")
@rota_do_cla
def clas_solicitar(clan_id: str, b: ClaSolicitar, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    return _cla_op(CS.solicitar, clan_id, q.email, b.mensagem if PT.pode(q.email, "cla") else "")


@app.get("/clas/{clan_id}/solicitacoes")
@rota_do_cla
def clas_solicitacoes(clan_id: str, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    itens = _cla_op(CS.solicitacoes, clan_id, q.email)
    perfis = banco.sis_perfis_por_hash(30) if itens else {}
    estudos = _estudos_de([i["email"] for i in itens])
    out = []
    for i in itens:
        email = i.pop("email")
        x = _cla_jogador(email, (perfis.get(banco._h_conta(email)) or (None, {}))[1], estudos)
        nome = "Jogador"                                                    # conta sem perfil
        out.append({**i, **(x or {"h": banco._h_conta(email), "usuario": None, "nome": nome, "nivel": None, "avatar_img": _avatar_bot(nome)})})
    return {"itens": out}


@app.post("/clas/{clan_id}/solicitacoes/{sid}")
@rota_do_cla
def clas_decidir(clan_id: str, sid: str, b: ClaDecidir, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    return _cla_op(CS.decidir_solicitacao, clan_id, q.email, sid, b.aceitar)


@app.post("/clas/{clan_id}/cargo")
@rota_do_cla
def clas_cargo(clan_id: str, b: ClaCargo, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    return _cla_op(CS.definir_cargo, clan_id, q.email, _membro_cod(clan_id, b.email), b.cargo)


@app.post("/clas/{clan_id}/lideranca")
@rota_do_cla
def clas_lideranca(clan_id: str, b: ClaEmail, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    return _cla_op(CS.transferir_lideranca, clan_id, q.email, _membro_cod(clan_id, b.email))


@app.post("/clas/{clan_id}/editar")
@rota_do_cla
def clas_editar(clan_id: str, b: ClaEditar, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    campos = {k: v for k, v in b.model_dump().items() if v is not None and k != "aprovacao_manual"}
    if b.aprovacao_manual is not None:
        campos["regras"] = {"aprovacao_manual": b.aprovacao_manual}
    return _cla_op(CS.editar, clan_id, q.email, campos)


@app.get("/clas/{clan_id}/historico")
@rota_do_cla
def clas_historico(clan_id: str, antes: str | None = None, limite: int = 50, q: Quem = Depends(quem)) -> dict:
    import clan_servico as CS
    return {"itens": _cla_op(CS.historico, clan_id, q.email, limite, antes)}


@app.post("/clas/{clan_id}/expulsar")
@rota_do_cla
def clas_expulsar(clan_id: str, b: ClaEmail, q: Quem = Depends(quem)) -> dict:
    """Só o líder, na hora. O expulso só volta com convite ou pedido aceito."""
    import clan_servico as CS
    return _cla_op(CS.expulsar, clan_id, q.email, _membro_cod(clan_id, b.email))


# ------------------------------------------------------------------ Clãs · social (chat com polling, mural, privadas, moderação, sucessão)
class SocMsg(BaseModel):
    texto: str
    chave: str | None = None


class SocPriv(BaseModel):
    para: str
    texto: str
    chave: str | None = None


class SocPub(BaseModel):
    texto: str
    titulo: str = ""
    tipo: str = "comunicado"
    fixar: bool = False
    chave: str | None = None


class SocFixar(BaseModel):
    fixado: bool


class SocDenuncia(BaseModel):
    mensagem_id: str
    motivo: str = ""


class SocDecisao(BaseModel):
    decisao: str
    horas: int = 0


class SocSilenciar(BaseModel):
    email: str
    horas: int
    motivo: str


def _soc(fn, *a, **k):
    import clan_base as CB
    try:
        return fn(*a, **k)
    except CB.ErroCla as e:
        raise HTTPException(400, str(e))


@app.get("/clas/{clan_id}/chat")
@rota_do_cla
def clas_chat(clan_id: str, depois: str | None = None, antes: str | None = None, limite: int = 30, q: Quem = Depends(quem)) -> dict:
    """Chat coletivo. O app consulta a cada `proximo_ms` (5 s) com `depois=<cursor>` SÓ com a tela aberta e em primeiro plano; `antes` pagina para trás."""
    import clan_social as K
    return _soc(K.ler_chat, clan_id, q.email, depois, antes, limite)


@app.post("/clas/{clan_id}/chat")
@rota_do_cla
def clas_chat_enviar(clan_id: str, b: SocMsg, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.enviar_chat, clan_id, q.email, b.texto, b.chave)


@app.get("/clas/{clan_id}/nao-lidas")
@rota_do_cla
def clas_nao_lidas(clan_id: str, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.nao_lidas, clan_id, q.email)


@app.post("/clas/{clan_id}/chat/lido")
@rota_do_cla
def clas_chat_lido(clan_id: str, ate: str, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    _soc(K._membro, clan_id, q.email)
    K.marcar_lido(clan_id, q.email, "chat", ate[:40])
    return {"ok": True}


@app.get("/clas/{clan_id}/privadas/{com}")
@rota_do_cla
def clas_privada(clan_id: str, com: str, antes: str | None = None, depois: str | None = None, limite: int = 30, q: Quem = Depends(quem)) -> dict:
    """Conversa privada: só o próprio par lê (a conversa é montada com o e-mail de quem pede)."""
    import clan_social as K
    return _soc(K.ler_privada, clan_id, q.email, _membro_cod(clan_id, com), antes, depois, limite)


@app.post("/clas/{clan_id}/privadas")
@rota_do_cla
def clas_privada_enviar(clan_id: str, b: SocPriv, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.enviar_privada, clan_id, q.email, _membro_cod(clan_id, b.para), b.texto, b.chave)


@app.get("/clas/{clan_id}/mural")
@rota_do_cla
def clas_mural(clan_id: str, antes: str | None = None, limite: int = 20, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.mural, clan_id, q.email, antes, limite)


@app.post("/clas/{clan_id}/mural")
@rota_do_cla
def clas_mural_publicar(clan_id: str, b: SocPub, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.publicar, clan_id, q.email, b.texto, b.titulo, b.tipo, b.fixar, b.chave)


@app.post("/clas/{clan_id}/mural/{pub_id}/fixar")
@rota_do_cla
def clas_mural_fixar(clan_id: str, pub_id: str, b: SocFixar, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.fixar, clan_id, q.email, pub_id, b.fixado)


@app.post("/clas/{clan_id}/mural/{pub_id}/remover")
@rota_do_cla
def clas_mural_remover(clan_id: str, pub_id: str, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.remover_publicacao, clan_id, q.email, pub_id)


@app.post("/clas/{clan_id}/denunciar")
@rota_do_cla
def clas_denunciar(clan_id: str, b: SocDenuncia, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.denunciar, clan_id, q.email, b.mensagem_id, b.motivo)


@app.get("/clas/{clan_id}/moderacao")
@rota_do_cla
def clas_moderacao(clan_id: str, q: Quem = Depends(quem)) -> dict:
    """Fila de denúncias abertas (só trecho denunciado, sem dizer quem denunciou). Líder e gestores."""
    import clan_social as K
    itens = _soc(K.denuncias, clan_id, q.email)
    perfis = _rk_perfis() if itens else {}
    for d in itens:
        d["avatar_img"] = _avatar_img(None, (perfis.get(d["alvo_email"]) or {}).get("personagem")) or _avatar_bot(d["nome"])
        d["h"] = banco._h_conta(d["alvo_email"])
    return {"itens": itens}


@app.post("/clas/{clan_id}/moderacao/{did}")
@rota_do_cla
def clas_moderacao_decidir(clan_id: str, did: str, b: SocDecisao, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.resolver_denuncia, clan_id, q.email, did, b.decisao, b.horas)


@app.post("/clas/{clan_id}/silenciar")
@rota_do_cla
def clas_silenciar(clan_id: str, b: SocSilenciar, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.silenciar, clan_id, q.email, _membro_cod(clan_id, b.email), b.horas, b.motivo)


@app.post("/clas/{clan_id}/chat/{mid}/remover")
@rota_do_cla
def clas_chat_remover(clan_id: str, mid: str, q: Quem = Depends(quem)) -> dict:
    import clan_social as K
    return _soc(K.remover_mensagem, clan_id, q.email, mid)


# ------------------------------------------------------------------ Guerras de Clãs (tudo decidido no servidor; o app só mostra e joga os gráficos pelas rotas /trade/solo)
def _exigir_admin(q: "Quem") -> None:
    if contas.papel_da_conta(q.conta or {}) != "admin":
        CG.anotar("sem_permissao")
        SEN.contar(q.email, "porta", {"onde": "administração"})
    _so_admin(q)
    CG.anotar("admin_acesso")


def _so_admin(q: "Quem") -> None:
    """Administrador = papel EFETIVO da conta: o gravado no banco OU elevado pela lista de admins dos secrets (contas.papel_da_conta)."""
    import contas
    if contas.papel_da_conta(q.conta or {}) != "admin":
        raise HTTPException(403, "Só administradores.")


class ErroApp(BaseModel):
    tipo: str
    onde: str = ""


@app.post("/erros/app")
def erros_app(b: ErroApp, q: Quem = Depends(quem)) -> dict:
    """Uma tela do app quebrou. Chegam só o tipo do erro e as linhas do código (app/lib/erros_app.dart): nada do jogador é guardado junto."""
    if not excedeu_geral("erro_app|" + banco._h_conta(q.email), (10, 3600)):
        tipo, onde = re.sub(r"[^\w<>?, ]", "", b.tipo)[:60], re.sub(r"[^\w/.:< ]", "", b.onde)[:200]
        if tipo:
            banco.registrar_erro("app." + tipo, onde or "sem linha do app")
    return {"ok": True}


@app.get("/admin/eu")
def admin_eu(q: Quem = Depends(quem)) -> dict:
    """O app usa isto para mostrar (ou não) os atalhos de administração. Não dá poder nenhum: cada rota de admin confere o papel de novo."""
    import contas
    return {"admin": contas.papel_da_conta(q.conta or {}) == "admin"}


def _moderar(q: "Quem", fn, *a) -> dict:
    """Roda a ação e devolve a fila de novo, com o rosto de cada um."""
    import moderacao as MO
    _exigir_admin(q)
    try:
        if fn:
            fn(q.ator, *a)
            _CACHE_AUTH.clear()                      # a suspensão (ou a volta) vale já, sem esperar o minuto do cache
        r = MO.fila(q.ator)
    except MO.ErroModeracao as e:
        raise HTTPException(400, str(e))
    except banco.SemPermissao as e:
        raise HTTPException(403, str(e))
    except banco.ErroBanco as e:
        raise HTTPException(400, str(e))
    perfis = banco.sis_perfis_por_hash() if r["denuncias"] or r["contestacoes"] else {}
    for d in r["denuncias"] + r["contestacoes"]:
        d["avatar_img"] = _avatar_img(None, ((perfis.get(d["h"]) or (None, {}))[1] or {}).get("personagem")) or _avatar_bot(d["nome"])
    return r


class ModDenuncia(BaseModel):
    id: str
    decisao: str


class ModContestacao(BaseModel):
    id: str
    aceitar: bool
    resposta: str = ""


@app.get("/admin/moderacao")
def admin_moderacao(q: Quem = Depends(quem)) -> dict:
    return _moderar(q, None)


@app.post("/admin/moderacao/denuncia")
def admin_moderacao_denuncia(d: ModDenuncia, q: Quem = Depends(quem)) -> dict:
    import moderacao as MO
    return _moderar(q, MO.decidir, d.id, d.decisao)


@app.post("/admin/moderacao/contestacao")
def admin_moderacao_contestacao(d: ModContestacao, q: Quem = Depends(quem)) -> dict:
    import moderacao as MO
    return _moderar(q, MO.responder, d.id, d.aceitar, d.resposta)


# ------------------------------------------------------------------ Sentinela: a confirmação do jogador e a central da administração
_LIGADO = time.time()


class SenResposta(BaseModel):
    resposta: int


@app.post("/sentinela/validar")
def sentinela_validar(b: SenResposta, q: Quem = Depends(quem)) -> dict:
    return {"ok": SEN.validar(q.email, b.resposta)}


class SenCaso(BaseModel):
    h: str
    acao: str
    motivo: str = ""


class SenModo(BaseModel):
    modo: str


def _central(q: "Quem", fn=None, *a) -> dict:
    _exigir_admin(q)
    try:
        if fn:
            fn(q.ator, *a)
            _CACHE_AUTH.clear()
        r = SEN.painel(q.ator, inicio=_LIGADO)
    except SEN.ErroSentinela as e:
        raise HTTPException(400, str(e))
    except banco.SemPermissao as e:
        raise HTTPException(403, str(e))
    g = CG.painel(int(r["servidor"]["tabelas"] or 0), int(r["livro"]["erradas"] or 0))
    r.update(g)
    piores = {i["nivel"] for i in g["incidentes"]}
    r["status"] = "critico" if "CRITICAL" in piores else "atencao" if "HIGH" in piores and r["status"] == "normal" else r["status"]
    perfis = banco.sis_perfis_por_hash() if r["casos"] else {}
    for c in r["casos"]:
        c["avatar_img"] = _avatar_img(None, ((perfis.get(c["h"]) or (None, {}))[1] or {}).get("personagem")) or _avatar_bot(c["nome"])
    return r


@app.get("/admin/sentinela")
def admin_sentinela(q: Quem = Depends(quem)) -> dict:
    return _central(q)


@app.post("/admin/sentinela/caso")
def admin_sentinela_caso(b: SenCaso, q: Quem = Depends(quem)) -> dict:
    return _central(q, SEN.agir, b.h, b.acao, b.motivo, _pagar_retida)


@app.post("/admin/sentinela/modo")
def admin_sentinela_modo(b: SenModo, q: Quem = Depends(quem)) -> dict:
    return _central(q, SEN.definir_modo, b.modo)


class CgEndereco(BaseModel):
    cod: str = Field(max_length=16)


@app.post("/admin/cyberguard/desbloquear")
def admin_cyberguard_desbloquear(b: CgEndereco, q: Quem = Depends(quem)) -> dict:
    _exigir_admin(q)
    try:
        CG.desbloquear(q.ator, b.cod)
    except ValueError as e:
        raise HTTPException(400, str(e))
    return _central(q)


@app.get("/admin/retorno")
def admin_retorno(q: Quem = Depends(quem)) -> dict:
    """Quantas pessoas voltam a jogar e em que ponto param (só somas)."""
    _exigir_admin(q)
    try:
        return RET.painel(q.ator)
    except banco.SemPermissao as e:
        raise HTTPException(403, str(e))


@app.post("/admin/cla/teste")
def admin_cla_teste(q: Quem = Depends(quem)) -> dict:
    """Só para testes: cria o clã fictício 'Ursos de Teste' (5 membros) e põe 5 jogadores fictícios no clã do admin."""
    _exigir_admin(q)
    import clan_servico as S
    import clan_teste
    try:
        return clan_teste.semear(q.email)
    except S.ErroCla as e:
        raise HTTPException(400, str(e))


@app.get("/admin/aprender/banco")
def admin_aprender_banco(q: Quem = Depends(quem)) -> dict:
    """Painel do banco de perguntas do Aprender: totais por área e por situação da fonte."""
    import aprender_ajustes as AJ
    import aprender_banco_admin as AB
    _exigir_admin(q)
    AJ.atualizar_se_vencido()
    return AB.resumo()


@app.get("/admin/aprender/banco/{area}")
def admin_aprender_banco_area(area: str, q: Quem = Depends(quem)) -> dict:
    """Uma área do painel: trilhas, lições e perguntas com fonte, data de conferência e situação."""
    import aprender_ajustes as AJ
    import aprender_banco_admin as AB
    _exigir_admin(q)
    AJ.atualizar_se_vencido()
    d = AB.area(area)
    if d is None:
        raise HTTPException(404, "Área não encontrada.")
    return d


class AjustePergunta(BaseModel):
    """Só estes campos podem ser ajustados (alternativas e resposta certa nunca). Campo ausente = não mexe."""
    pergunta: str | None = None
    explicacao: str | None = None
    fonte: list[str] | None = None
    validado: str | None = None


class NovaFonte(BaseModel):
    chave: str
    titulo: str
    url: str


def _ajuste_op(fn, *a):
    import aprender_ajustes as AJ
    try:
        return fn(*a)
    except KeyError:
        raise HTTPException(404, "Pergunta não encontrada.") from None
    except AJ.ErroAjuste as e:
        raise HTTPException(400, str(e)) from None


@app.get("/admin/aprender/fontes")
def admin_aprender_fontes(q: Quem = Depends(quem)) -> dict:
    """Catálogo de fontes (as do código e as cadastradas), para escolher ao ajustar uma pergunta."""
    import aprender_ajustes as AJ
    _exigir_admin(q)
    AJ.atualizar_se_vencido()
    return {"fontes": AJ.catalogo_fontes()}


@app.post("/admin/aprender/fonte")
def admin_aprender_fonte_nova(f: NovaFonte, q: Quem = Depends(quem)) -> dict:
    """Cadastra uma fonte nova (título e link https) para poder usá-la nas perguntas."""
    import aprender_ajustes as AJ
    _exigir_admin(q)
    r = _ajuste_op(AJ.cadastrar_fonte, f.chave, f.titulo, f.url, banco._h_conta(q.email))
    banco.auditar(q.ator.id, "aprender.fonte_nova", r["chave"])
    return r


@app.get("/admin/aprender/pergunta/{pid}")
def admin_aprender_pergunta(pid: str, q: Quem = Depends(quem)) -> dict:
    """Uma pergunta por inteiro: texto atual e original, fontes, alternativas (só leitura) e o histórico de ajustes."""
    import aprender_ajustes as AJ
    _exigir_admin(q)
    return _ajuste_op(AJ.detalhe, pid)


@app.put("/admin/aprender/pergunta/{pid}")
def admin_aprender_pergunta_salvar(pid: str, a: AjustePergunta, q: Quem = Depends(quem)) -> dict:
    """Ajusta texto, explicação, fontes e data de conferência. Vale na hora para quem estuda; alternativas e resposta certa não mudam."""
    import aprender_ajustes as AJ
    _exigir_admin(q)
    r = _ajuste_op(AJ.salvar, pid, a.model_dump(exclude_none=True), banco._h_conta(q.email))
    banco.auditar(q.ator.id, "aprender.pergunta_ajustada", pid)
    return r


@app.delete("/admin/aprender/pergunta/{pid}")
def admin_aprender_pergunta_original(pid: str, q: Quem = Depends(quem)) -> dict:
    """Desfaz os ajustes: a pergunta volta ao conteúdo original do código."""
    import aprender_ajustes as AJ
    _exigir_admin(q)
    r = _ajuste_op(AJ.voltar_ao_original, pid)
    banco.auditar(q.ator.id, "aprender.pergunta_original", pid)
    return r


def _guerra_op(fn, *a, **k):
    import clan_base as CB
    try:
        return fn(*a, **k)
    except CB.ErroCla as e:
        raise HTTPException(400, str(e))


# ------------------------------------------------------------------ Guerra de Clãs AO VIVO (48 h, todos contra todos, moeda do mercado do jogo; preço e placar só do servidor)
class GuerraVivaOrdem(BaseModel):
    chave: str
    moeda: str
    lado: str
    valor: int                                   # centavos de T$ da banca da guerra


class GuerraVivaFechar(BaseModel):
    posicao_id: str                              # ou "tudo"


class GuerraVivaProtecao(BaseModel):
    stop: float | None = None
    alvo: float | None = None


@app.get("/clas/{clan_id}/guerra-viva")
@rota_do_cla
def clas_guerra_viva(clan_id: str, q: Quem = Depends(quem)) -> dict:
    import clan_guerra_viva as GV
    return _guerra_op(GV.estado, clan_id, q.email)


@app.post("/clas/{clan_id}/guerra-viva/abrir")
@rota_do_cla
def clas_guerra_viva_abrir(clan_id: str, b: GuerraVivaOrdem, q: Quem = Depends(quem)) -> dict:
    _exigir_tempo(q)
    import clan_guerra_viva as GV
    if not (8 <= len(b.chave) <= 80):
        raise HTTPException(400, "Operação sem identificador.")
    return _guerra_op(GV.abrir, clan_id, q.email, b.moeda.upper(), b.lado, b.valor, b.chave)


@app.post("/clas/{clan_id}/guerra-viva/fechar")
@rota_do_cla
def clas_guerra_viva_fechar(clan_id: str, b: GuerraVivaFechar, q: Quem = Depends(quem)) -> dict:
    import clan_guerra_viva as GV
    return _guerra_op(GV.fechar, clan_id, q.email, b.posicao_id)


@app.post("/clas/{clan_id}/guerra-viva/protecao")
@rota_do_cla
def clas_guerra_viva_protecao(clan_id: str, b: GuerraVivaProtecao, q: Quem = Depends(quem)) -> dict:
    import clan_guerra_viva as GV
    return _guerra_op(GV.proteger, clan_id, q.email, b.stop, b.alvo)


@app.get("/clas/{clan_id}/guerra-viva/grafico/{moeda}")
@rota_do_cla
def clas_guerra_viva_grafico(clan_id: str, moeda: str, intervalo: str = "15m", n: int = 96, q: Quem = Depends(quem)) -> dict:
    """`n` alto traz o histórico (com as zonas de suporte e resistência); `n` baixo só atualiza os últimos candles."""
    import clan_guerra_viva as GV
    import clan_servico as CS
    if not CS.membro(clan_id, q.email):
        raise HTTPException(403, "Só membros do clã.")
    v = _guerra_op(GV.grafico, moeda.upper(), intervalo, n)
    return {"moeda": moeda.upper(), "intervalo": intervalo, "velas": v, **({"sr": GV.suportes_resistencias(v)} if n >= 50 else {})}


# por fora de tudo: os cabeçalhos valem também nas recusas
app.add_middleware(RequestBodyLimitMiddleware, max_body_size=CORPO_MAX)
app.add_middleware(CG.Cabecalhos)
CG.limpar_registros()
