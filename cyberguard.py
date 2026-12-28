"""CyberGuard: o diário de segurança do servidor e o bloqueio temporário de endereços abusivos. Complementa o Sentinela, que cuida das CONTAS.

Regras fixas, sem IA: o mesmo fato dá sempre a mesma gravidade. Nenhuma conta é punida aqui; o bloqueio é do ENDEREÇO, dura minutos, não atinge quem já
está jogando e a administração pode desfazer.

Guardado em config_sistema, sem tabela nova: `cg|<dia>|<evento>` a soma do dia, `cgb|<endereço em código>` o bloqueio (vale depois de reiniciar o servidor).
Nunca se guarda e-mail, senha, token nem o endereço em si: só um código que depende de uma chave do servidor. Os contadores de 1 minuto continuam na
memória, porque zerar um minuto não muda nada; o que precisa durar vai para o banco."""
from __future__ import annotations

import hashlib
import hmac
import json
import logging
import threading
import time
import traceback
from datetime import datetime, timedelta, timezone

import banco
import seguranca as seg

NIVEIS = ("INFO", "LOW", "MEDIUM", "HIGH", "CRITICAL")
NOME_NIVEL = {"INFO": "Informação", "LOW": "Baixa", "MEDIUM": "Moderada", "HIGH": "Alta", "CRITICAL": "Crítica"}
GUARDAR_DIAS, MOSTRAR_DIAS = 90, 7
ESPERA_S = 30                       # os eventos se somam na memória e vão juntos para o banco
TOKENS_RUINS, JANELA_S = 40, 600    # entradas inválidas DIFERENTES do mesmo endereço em 10 minutos: gente não faz isso, nem numa rede compartilhada
BLOQUEIO_S, BLOQUEIO_MAX_S = 900, 3600

# evento: (gravidade de partida, vezes no dia para MEDIUM, vezes no dia para HIGH, nome, o que quer dizer, o que fazer)
EVENTOS = {
    "login_falha": ("LOW", 100, 1000, "Senha errada", "Alguém errou a senha ao entrar.", "Nada a fazer se forem poucas. O jogo já trava quem insiste."),
    "login_bloqueado": ("MEDIUM", 1, 200, "Login travado por insistência", "Muitas senhas erradas seguidas: o jogo parou de aceitar por alguns minutos.", "Se um jogador reclamar que não entra, peça para ele trocar a senha."),
    "token_invalido": ("LOW", 200, 2000, "Entrada falsa ou vencida", "Pedidos com um acesso que o login não reconhece.", "Nada a fazer: todos foram recusados."),
    "excesso": ("LOW", 500, 5000, "Pedidos demais", "Pedidos recusados por passarem do limite por minuto.", "Se aparecer todo dia, veja se o jogo está lento para alguém."),
    "endereco_bloqueado": ("HIGH", 1, 1, "Endereço bloqueado", "Um endereço da internet tentou muitas entradas falsas e ficou bloqueado por alguns minutos.", "Só desbloqueie se um jogador de verdade reclamar."),
    "sem_permissao": ("MEDIUM", 1, 20, "Tentou entrar na administração", "Uma conta comum pediu uma tela da administração e foi recusada.", "Veja o jogador em análise, se houver."),
    "partida_alheia": ("MEDIUM", 1, 50, "Tentou mexer em partida alheia", "Alguém pediu uma partida da qual não participa e foi recusado.", "Veja o jogador em análise, se houver."),
    "partida_manipulada": ("MEDIUM", 1, 20, "Suspeita em partidas", "O Sentinela viu ritmo de robô, resultado combinado ou horas demais.", "Decida em Jogadores em análise."),
    "economia": ("MEDIUM", 1, 20, "Ganho fora do normal", "Alguém ganhou muito mais do que o jogo costuma dar.", "Decida em Jogadores em análise."),
    "compra_invalida": ("MEDIUM", 1, 20, "Compra inválida", "Um código de compra que a loja não reconhece. Nada foi entregue.", "Decida em Jogadores em análise."),
    "pedido_gigante": ("LOW", 50, 500, "Pedido grande demais", "Um pedido muito maior do que o jogo manda foi recusado.", "Nada a fazer."),
    "erro_interno": ("LOW", 20, 200, "Erro do servidor", "O servidor falhou ao responder.", "Se passar de 20 por dia, mostre esta tela a quem cuida do servidor."),
    "admin_acesso": ("INFO", 0, 0, "Uso da administração", "Alguém com permissão abriu a administração.", "Confira se foi você."),
    "livro_errado": ("CRITICAL", 1, 1, "Extrato de TC com erro", "A soma do extrato não bate com o saldo de alguma conta.", "Antes de abrir novas vendas, mostre esta tela a quem cuida do servidor."),
    "tabela_aberta": ("CRITICAL", 1, 1, "Tabela aberta para estranhos", "O banco respondeu dados sem login.", "Feche a tabela no Supabase o quanto antes."),
}
DO_SENTINELA = {"ritmo": "partida_manipulada", "combinado": "partida_manipulada", "maratona": "partida_manipulada", "ganho": "economia"}

_trava = threading.RLock()
_mem: dict[tuple[str, str], int] = {}
_ruins: dict[str, dict[str, float]] = {}
_bloq: dict[str, dict] = {}
_estado = {"timer": None, "lido": 0.0, "chave": None}


def _dia(agora: float | None = None) -> str:
    return (datetime.fromtimestamp(time.time() if agora is None else agora, timezone.utc) - timedelta(hours=3)).date().isoformat()


def _em_fundo(fn, *a) -> None:
    """No servidor de verdade o banco demora: quem está jogando não espera. Nos testes (SQLite) é na hora."""
    if banco.backend() == "supabase":
        threading.Thread(target=fn, args=a, daemon=True).start()
    else:
        fn(*a)


def codigo(ip: str) -> str:
    """O endereço vira um código com a chave do servidor: serve para reconhecer, não para descobrir de quem é."""
    if _estado["chave"] is None:
        sb = banco._supabase()
        _estado["chave"] = hashlib.sha256(b"cyberguard v1|" + (sb[1] if sb else "local").encode()).digest()
    return hmac.new(_estado["chave"], str(ip).encode(), hashlib.sha256).hexdigest()[:16]


def nivel(evento: str, n: int) -> str:
    base, medio, alto = EVENTOS[evento][:3]
    if base in ("INFO", "CRITICAL"):
        return base
    return NIVEIS[max(NIVEIS.index(base), 3 if n >= alto else 2 if n >= medio else 0)]


# ------------------------------------------------------------------ o diário
def anotar(evento: str, vezes: int = 1) -> None:
    """Nunca derruba quem chamou e nunca espera o banco."""
    try:
        if evento not in EVENTOS:
            raise ValueError(evento)
        with _trava:
            k = (_dia(), evento)
            _mem[k] = _mem.get(k, 0) + vezes
            if _estado["timer"] is None and banco.backend() == "supabase":
                _estado["timer"] = threading.Timer(1 if EVENTOS[evento][0] in ("HIGH", "CRITICAL") else ESPERA_S, descarregar)
                _estado["timer"].daemon = True
                _estado["timer"].start()
    except Exception as e:
        banco.registrar_erro("cyberguard.anotar", e)


def descarregar() -> None:
    with _trava:
        lote, _estado["timer"] = dict(_mem), None
        _mem.clear()
    for (dia, ev), n in lote.items():
        try:
            with _gravando:
                ch, em = f"cg|{dia}|{ev}", seg.iso()
                velho = banco.cfg_ler(ch) or {}
                antes = int(velho.get("n") or 0)
                nv = nivel(ev, antes + n)
                banco.cfg_gravar(ch, {"n": antes + n, "nivel": nv, "desde": velho.get("desde") or em, "em": em})
            _log(ev, nv, n)
            if NIVEIS.index(nv) >= 3 and velho.get("nivel") != nv:
                _avisar(dia, ev, nv)
        except Exception as e:                                         # o banco caiu: volta para a memória e tenta na próxima
            banco.registrar_erro("cyberguard.descarregar", e)
            with _trava:
                _mem[(dia, ev)] = _mem.get((dia, ev), 0) + n


_gravando = threading.Lock()


def _log(ev: str, nv: str, n: int) -> None:
    """Uma linha por evento, em JSON, sem nenhum dado de pessoa: aparece nos registros do servidor."""
    print(json.dumps({"seguranca": ev, "nivel": nv, "vezes": n, "em": seg.iso()}), flush=True)


def _avisar(dia: str, ev: str, nv: str) -> None:
    import sentinela as SEN
    for e in SEN._admins():
        try:
            banco.sis_notif_inserir(e, {"dedup": f"cg|{dia}|{ev}|{nv}", "categoria": "sistema", "importancia": "alta", "titulo": "Alerta de segurança",
                                        "texto": f"{EVENTOS[ev][3]}. Abra a Central de segurança.", "origem": "cyberguard", "pagina": "conta"})
        except Exception as e2:
            banco.registrar_erro("cyberguard.avisar", e2)


# ------------------------------------------------------------------ bloqueio temporário de endereço
def carregar() -> None:
    """Os bloqueios que valem agora, do banco. É o que faz o bloqueio sobreviver a um reinício e valer em mais de um servidor."""
    try:
        novos = {r["id"].split("|")[1]: r["dados"] for r in banco._cfg_prefixo("cgb|", 1000) if float(r["dados"].get("ate") or 0) > time.time()}
        with _trava:
            _bloq.clear()
            _bloq.update(novos)
    except Exception as e:
        banco.registrar_erro("cyberguard.carregar", e)


def bloqueado(ip: str) -> int:
    """Quantos segundos faltam (0 = livre)."""
    if ip in ("", "?"):
        return 0
    if time.time() - _estado["lido"] > 60:
        _estado["lido"] = time.time()
        _em_fundo(carregar)
    b = _bloq.get(codigo(ip)) if _bloq else None
    return max(0, int(float(b.get("ate") or 0) - time.time())) if b else 0


def entrada_ruim(ip: str, tok: str, agora: float | None = None) -> None:
    """Uma entrada que o login recusou. Só conta entradas DIFERENTES: um celular com o acesso vencido repete sempre a mesma e nunca é bloqueado."""
    anotar("token_invalido")
    if ip in ("", "?"):
        return
    t, c = time.time() if agora is None else agora, codigo(ip)
    with _trava:
        if len(_ruins) > 5000:
            _ruins.clear()
        d = {k: v for k, v in _ruins.get(c, {}).items() if t - v < JANELA_S}
        d[hashlib.sha256(tok.encode()).hexdigest()[:12]] = t
        _ruins[c] = d
        if len(d) < TOKENS_RUINS:
            return
        _ruins.pop(c)
        _bloq[c] = {"ate": time.time() + BLOQUEIO_S, "em": seg.iso(), "motivo": f"{len(d)} entradas falsas em 10 minutos", "vezes": 1}
    _em_fundo(_guardar_bloqueio, c)


def _guardar_bloqueio(c: str) -> None:
    try:
        velho = banco.cfg_ler("cgb|" + c) or {}
        b = _bloq.get(c)
        if not b:
            return
        b["vezes"] = int(velho.get("vezes") or 0) + 1                   # reincidente fica mais tempo, até 1 hora
        b["ate"] = time.time() + min(BLOQUEIO_MAX_S, BLOQUEIO_S * b["vezes"])
        banco.cfg_gravar("cgb|" + c, b)
        banco.auditar(None, "cyberguard.bloqueio", c, {"motivo": b["motivo"], "vezes": b["vezes"]})
    except Exception as e:
        banco.registrar_erro("cyberguard.bloquear", e)
    anotar("endereco_bloqueado")


def desbloquear(ator, c: str) -> None:
    banco._exigir(ator, "admin.usuarios.suspender")
    if not banco.cfg_ler("cgb|" + str(c)[:16]):
        raise ValueError("Este endereço não está bloqueado.")
    banco.auditar(ator.id, "cyberguard.desbloqueio", str(c)[:16], {}, obrigatorio=True)
    banco.cfg_apagar("cgb|" + str(c)[:16])
    with _trava:
        _bloq.pop(str(c)[:16], None)


# ------------------------------------------------------------------ o que a central mostra
def painel(tabelas_abertas: int = 0, extratos_errados: int = 0) -> dict:
    descarregar()
    corte = _dia(time.time() - (MOSTRAR_DIAS - 1) * 86400)
    por: dict[str, dict] = {}
    for r in banco._cfg_prefixo("cg|", 3000):
        _, dia, ev = r["id"].split("|")
        if dia < corte or ev not in EVENTOS:
            continue
        x, d = por.setdefault(ev, {"n": 0, "nivel": "INFO", "em": ""}), r["dados"]
        x["n"] += int(d.get("n") or 0)
        x["nivel"] = max(x["nivel"], d.get("nivel") if d.get("nivel") in NIVEIS else "INFO", key=NIVEIS.index)
        x["em"] = max(x["em"], str(d.get("em") or ""))
    for ev, n in (("tabela_aberta", tabelas_abertas), ("livro_errado", extratos_errados)):
        if n:
            por[ev] = {"n": n, "nivel": "CRITICAL", "em": seg.iso()}
    inc = [{"evento": ev, "nome": EVENTOS[ev][3], "explica": EVENTOS[ev][4], "fazer": EVENTOS[ev][5], "nivel_nome": NOME_NIVEL[x["nivel"]], **x} for ev, x in por.items()]
    inc.sort(key=lambda x: (-NIVEIS.index(x["nivel"]), -x["n"]))
    carregar()
    return {"incidentes": inc, "bloqueios": [{"cod": c, "motivo": b.get("motivo") or "", "minutos": max(1, round((b["ate"] - time.time()) / 60))} for c, b in sorted(_bloq.items())][:50]}


def limpar() -> int:
    corte, n = _dia(time.time() - GUARDAR_DIAS * 86400), 0
    velhos = [r["id"] for r in banco._cfg_prefixo("cg|", 5000) if r["id"].split("|")[1] < corte]
    velhos += [r["id"] for r in banco._cfg_prefixo("cgb|", 5000) if float(r["dados"].get("ate") or 0) < time.time() - 7 * 86400]
    for i in velhos:
        banco.cfg_apagar(i)
        n += 1
    return n


# ------------------------------------------------------------------ respostas e registros do servidor
CABECALHOS = [(b"x-content-type-options", b"nosniff"), (b"x-frame-options", b"DENY"), (b"referrer-policy", b"no-referrer"),
              (b"strict-transport-security", b"max-age=31536000"), (b"permissions-policy", b"camera=(), microphone=(), geolocation=()"),
              (b"content-security-policy", b"default-src 'none'; img-src 'self' data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")]


class Cabecalhos:
    """Cabeçalhos de segurança em toda resposta, inclusive nas recusas. O que é da conta não fica guardado no caminho."""

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        privado = any(k == b"authorization" for k, _ in scope["headers"])

        async def enviar(m):
            if m["type"] == "http.response.start":
                h = list(m.get("headers") or [])
                tem = {k.lower() for k, _ in h}
                h += [x for x in CABECALHOS if x[0] not in tem]
                if privado and b"cache-control" not in tem:
                    h.append((b"cache-control", b"no-store"))
                m = {**m, "headers": h}
                if m["status"] in (413, 500):
                    anotar("pedido_gigante" if m["status"] == 413 else "erro_interno")
            await send(m)
        await self.app(scope, receive, enviar)


class _SemSegredos(logging.Filter):
    """Os registros do uvicorn: o endereço pedido perde o que vem depois do "?" e o erro perde e-mails, senhas e chaves."""

    def filter(self, r):
        try:
            if r.name == "uvicorn.access" and isinstance(r.args, tuple) and len(r.args) >= 3:
                r.args = (codigo(str(r.args[0]).rsplit(":", 1)[0]), r.args[1], str(r.args[2]).split("?")[0], *r.args[3:])
            elif r.exc_info and r.exc_info[0]:
                r.exc_text = seg.limpar_para_log("".join(traceback.format_exception(*r.exc_info)), 8000)
                r.exc_info = None
        except Exception:
            r.args, r.exc_info, r.exc_text, r.msg = (), None, None, "registro omitido"
        return True


def limpar_registros() -> None:
    for n in ("uvicorn.access", "uvicorn.error"):
        lg = logging.getLogger(n)
        if not any(isinstance(f, _SemSegredos) for f in lg.filters):
            lg.addFilter(_SemSegredos())
