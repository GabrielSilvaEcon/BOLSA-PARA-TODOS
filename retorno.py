"""Painel de retorno (só administração): quantas pessoas voltam a jogar e em que ponto param.

O que é guardado: em `monitor_estado`, documento "visitas" = {"dias": ["2026-12-31", ...]}, os dias (horário de Brasília) em que a conta entrou,
no máximo GUARDA dias. Some com a conta e vai na cópia dos dados da pessoa. Todo o resto sai do que o jogo já guarda.
O painel devolve só somas: nenhum nome, e-mail ou código de conta sai daqui. Contas da administração e as fictícias de teste não entram.

Como se lê "voltou em N dias": de quem criou a conta no dia D, quantos entraram exatamente no dia D+N. Só valem dias completos (hoje ainda não acabou) e
dias depois do começo da medição (o primeiro dia foi pela metade): antes disso não há como saber."""
from __future__ import annotations

import threading
import time
from datetime import date, datetime, timedelta, timezone

import banco
import seguranca as seg

CH, CH_INICIO = "visitas", "retorno_inicio"
GUARDA = 62                          # o retorno em 30 dias olha contas de até 60 dias atrás
JANELA = 30                          # contas dos últimos 30 dias que já dá para avaliar
VOLTAS = (1, 7, 30)
TENTAR_DE_NOVO_S = 600
PAINEL_S = 300                       # lê todas as contas: abrir a tela várias vezes seguidas não repete a leitura
_BRT = timezone(timedelta(hours=-3))
_TRAVA = threading.Lock()
_VISTOS: dict[str, tuple[str, float]] = {}   # conta -> (dia já anotado, quando pode tentar de novo se falhou; 0 = gravado)
_PAINEL: dict = {}


def hoje() -> date:
    return datetime.now(_BRT).date()


def _dia(iso) -> date | None:
    """O dia em Brasília de uma data guardada em UTC."""
    t = seg.de_iso(iso)
    if t is None:
        return None
    return (t if t.tzinfo else t.replace(tzinfo=timezone.utc)).astimezone(_BRT).date()


def juntar(doc, dia: date) -> dict:
    corte = (dia - timedelta(days=GUARDA - 1)).isoformat()
    ds = {str(d) for d in ((doc if isinstance(doc, dict) else {}).get("dias") or [])} | {dia.isoformat()}
    return {"dias": sorted(d for d in ds if corte <= d <= dia.isoformat())}


def visita(email: str) -> None:
    """A conta entrou hoje. Uma gravação por dia; uma falha aqui nunca atrapalha o jogo."""
    dia = hoje()
    k, t = f"{banco.ident_bd()}|{seg.normalizar_email(email)}", time.monotonic()
    with _TRAVA:                                         # o app abre com vários pedidos juntos: só um grava
        v = _VISTOS.get(k)
        if v and v[0] == dia.isoformat() and (not v[1] or t < v[1]):
            return
        if len(_VISTOS) > 50_000:
            _VISTOS.clear()
        _VISTOS[k] = (dia.isoformat(), t + TENTAR_DE_NOVO_S)
    try:
        doc = banco.sis_estado_ler(email, CH)
        novo = juntar(doc, dia)
        if novo != doc:
            banco.sis_estado_gravar(email, CH, novo)
        if not (banco.cfg_ler(CH_INICIO) or {}).get("dia"):
            banco.cfg_gravar(CH_INICIO, {"dia": dia.isoformat()})
        with _TRAVA:
            _VISTOS[k] = (dia.isoformat(), 0)
    except Exception as e:
        banco.registrar_erro("retorno.visita", e)


# ------------------------------------------------------------------ as contas (puras: listas simples entram, somas saem)
def voltas(contas: list[tuple[date, set[str]]], inicio: date, agora: date) -> list[dict]:
    """contas = [(dia em que criou, dias em que entrou)]."""
    out = []
    for n in VOLTAS:
        de = voltou = 0
        for criou, dias in contas:
            alvo = criou + timedelta(days=n)
            if inicio < alvo < agora and alvo >= agora - timedelta(days=JANELA):
                de += 1
                voltou += alvo.isoformat() in dias
        out.append({"dias": n, "de": de, "voltaram": voltou, "pct": round(100 * voltou / de) if de else None})
    return out


def caminho(linhas: list[dict]) -> list[dict]:
    """Dos novatos, quantos chegaram a cada ponto. linhas = [{comeco, partidas, licao, voltou}]."""
    pontos = (("conta", "Criaram a conta", lambda l: True),
              ("comeco", "Terminaram o começo", lambda l: l["comeco"] == "fim"),
              ("partida1", "Jogaram 1 partida", lambda l: l["partidas"] >= 1),
              ("partida3", "Jogaram 3 partidas", lambda l: l["partidas"] >= 3),
              ("licao", "Fizeram uma lição", lambda l: l["licao"]),
              ("voltou", "Voltaram em outro dia", lambda l: l["voltou"]))
    return [{"id": i, "nome": nome, "n": (n := sum(1 for l in linhas if f(l))), "pct": round(100 * n / len(linhas)) if linhas else None} for i, nome, f in pontos]


PARADAS = {"partida1": "Na primeira partida", "cofre": "No cofre de boas-vindas", "avatar": "Criando o avatar", "mesa": "Montando a mesa", "partida2": "Na segunda partida"}


def paradas(linhas: list[dict]) -> list[dict]:
    """Quem não terminou o começo: em que etapa está parado."""
    return [{"id": e, "nome": nome, "n": sum(1 for l in linhas if l["comeco"] == e)} for e, nome in PARADAS.items()]


def por_dia(contas: list[tuple[date, set[str]]], inicio: date, agora: date, n: int = 14) -> list[dict]:
    dias = [agora - timedelta(days=i) for i in range(n - 1, -1, -1)]
    return [{"dia": d.isoformat(), "jogadores": sum(1 for _, v in contas if d.isoformat() in v), "novos": sum(1 for c, _ in contas if c == d)} for d in dias if d >= inicio]


# ------------------------------------------------------------------ o painel
def _docs(chave: str) -> dict[str, dict]:
    return {r["email"]: (banco._de_js(r["dados"]) or {}) for r in banco._selecionar_todos("monitor_estado", {"chave": chave}, ["id", "email", "dados"])}


def _partidas(doc: dict) -> int:
    try:
        return int((doc.get("trade") or {}).get("partidas") or 0)
    except (TypeError, ValueError):
        return 0


def painel(ator) -> dict:
    banco._exigir(ator, "admin.seguranca")
    agora, k = hoje(), banco.ident_bd()
    g = _PAINEL.get(k)
    if g and g[1] == agora and time.monotonic() - g[0] < PAINEL_S:
        return g[2]
    import contas as CT
    from clan_teste import DOMINIO
    inicio = date.fromisoformat((banco.cfg_ler(CH_INICIO) or {}).get("dia") or agora.isoformat())
    vis, placar, comeco, estudo = (_docs(c) for c in (CH, "jogos_placar", "comeco", "estudo_semana"))
    todas, novatos = [], []
    for c in banco._selecionar_todos("contas", None, ["id", "email", "papel", "criado_em"]):
        e, criou = c["email"], _dia(c["criado_em"])
        if criou is None or e.endswith(DOMINIO) or CT.papel_da_conta(c) == "admin":
            continue
        dias = {str(d) for d in (vis.get(e) or {}).get("dias") or []}
        todas.append((criou, dias))
        if criou > agora - timedelta(days=JANELA):
            partidas = _partidas(placar.get(e) or {})
            etapa = (comeco.get(e) or {}).get("etapa")
            novatos.append({"comeco": etapa or ("fim" if partidas else "partida1"), "partidas": partidas, "licao": e in estudo, "voltou": any(d > criou.isoformat() for d in dias)})

    def ativos(n: int) -> int:
        corte = (agora - timedelta(days=n - 1)).isoformat()
        return sum(1 for _, d in todas if any(x >= corte for x in d))
    r = {"desde": inicio.isoformat(), "contas": len(todas), "ativos": {"hoje": ativos(1), "semana": ativos(7), "mes": ativos(30)},
         "voltas": voltas(todas, inicio, agora), "caminho": caminho(novatos), "paradas": paradas(novatos), "por_dia": por_dia(todas, inicio, agora)}
    _PAINEL[k] = (time.monotonic(), agora, r)
    return r
