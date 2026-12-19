"""Partida X1 rápida com replay de candles reais de 15 min, Reta Final (morte súbita) e resultado em dois placares separados.

Tudo é função pura do tempo do SERVIDOR (`agora`) e da lista append-only de ordens: nada de relógio do cliente, nada guardado "meio calculado".

Regras fixas (não mudam na Reta Final):
- preços = os candles reais, sem nenhuma alteração;
- sem multiplicador de lucro, sem alavancagem extra;
- stop e alvo checados na máxima/mínima real de cada candle. Se os dois cabem no mesmo candle, conta o STOP (conservador, igual ao mercado).
Na Reta Final só muda o ritmo (candle mais rápido) e a UI recebe `isSuddenDeath` para o aviso "RETA FINAL".

Dois placares, nunca misturados:
- arenaResult  → vencedor do X1 e troféus da liga (via `trofeus.delta`, a mesma conta das outras batalhas);
- rankingPnL   → lucro/prejuízo REAL das operações, sem bônus. Só ele vai para o Ranking Geral de Traders.
"""
from __future__ import annotations

import math
from dataclasses import asdict, dataclass, field
from typing import Literal

import trofeus as TF

MATCH_DURATION_SECONDS = 120            # de 90 a 120
SUDDEN_DEATH_WINDOW_SECONDS = 30        # últimos 30 s = Reta Final
CANDLE_DURATION_MS = 3500               # 3 a 4 s por candle
SUDDEN_DEATH_SPEED = 0.75               # na Reta Final cada candle dura 0,75× (só ritmo: preços intactos)
CAPITAL_INICIAL = 10_000.0              # capital simbólico de cada jogador na partida
FRACAO_POR_ORDEM = 1.0                  # cada ordem usa 100% do capital (sem alavancagem)
CODIGO_SECRETO = "ATIVO SECRETO"

Status = Literal["WAITING", "RUNNING", "FINISHED"]
Lado = Literal["buy", "sell"]


# ------------------------------------------------------------------ estruturas
@dataclass(frozen=True)
class Candle:
    t: str          # horário original (nunca vai para o cliente durante a partida)
    o: float
    h: float
    l: float
    c: float


@dataclass(frozen=True)
class Replay:
    ticker: str
    data: str       # "14/08/2024"
    candles: tuple[Candle, ...]


@dataclass(frozen=True)
class TradeOrder:
    player_id: str
    action: Literal["open", "close"]
    candle_index: int                    # candle revelado no momento (o servidor carimba, nunca o cliente)
    side: Lado | None = None
    stop_loss: float | None = None
    take_profit: float | None = None


@dataclass
class Posicao:
    side: Lado
    entrada: float
    qtd: float
    stop_loss: float | None
    take_profit: float | None


@dataclass
class EstadoJogador:
    player_id: str
    caixa: float = CAPITAL_INICIAL
    posicao: Posicao | None = None
    trades: list[dict] = field(default_factory=list)

    def patrimonio(self, preco: float) -> float:
        return self.caixa + (_pnl_aberto(self.posicao, preco) if self.posicao else 0.0)


@dataclass
class MatchState:
    match_id: str
    players: tuple[str, str]
    replay: Replay
    started_at: float
    orders: list[TradeOrder] = field(default_factory=list)
    status: Status = "RUNNING"


@dataclass(frozen=True)
class ArenaResult:
    winnerId: str | None                 # None = empate
    arenaTrophiesDelta: dict[str, int]


@dataclass(frozen=True)
class RankingPnL:
    realPnL: dict[str, float]            # em T$ do capital simbólico
    realPnLPercent: dict[str, float]


@dataclass(frozen=True)
class MatchResult:
    status: Status
    arenaResult: ArenaResult
    rankingPnL: RankingPnL
    revealedTicker: str
    revealedDate: str
    revealedSummary: str


# ------------------------------------------------------------------ relógio do replay
def _ms_normal() -> float:
    return CANDLE_DURATION_MS / 1000


def _ms_final() -> float:
    return CANDLE_DURATION_MS * SUDDEN_DEATH_SPEED / 1000


def candles_necessarios() -> int:
    """Quantos candles a partida inteira consome (para escolher um trecho do histórico com folga)."""
    normal = MATCH_DURATION_SECONDS - SUDDEN_DEATH_WINDOW_SECONDS
    return 1 + math.floor(normal / _ms_normal()) + math.floor(SUDDEN_DEATH_WINDOW_SECONDS / _ms_final())


def decorrido(st: MatchState, agora: float) -> float:
    return max(0.0, min(MATCH_DURATION_SECONDS, agora - st.started_at))


def is_sudden_death(st: MatchState, agora: float) -> bool:
    d = decorrido(st, agora)
    return MATCH_DURATION_SECONDS - SUDDEN_DEATH_WINDOW_SECONDS <= d < MATCH_DURATION_SECONDS


def candles_revelados(st: MatchState, agora: float) -> int:
    """Nº de candles já visíveis (≥ 1). Antes da Reta Final: 1 por CANDLE_DURATION_MS; depois, 1 a cada 0,75× disso."""
    d = decorrido(st, agora)
    corte = MATCH_DURATION_SECONDS - SUDDEN_DEATH_WINDOW_SECONDS
    n = 1 + math.floor(min(d, corte) / _ms_normal())
    if d > corte:
        n += math.floor((d - corte) / _ms_final())
    return min(n, len(st.replay.candles))


def segundos_restantes(st: MatchState, agora: float) -> int:
    return math.ceil(MATCH_DURATION_SECONDS - decorrido(st, agora))


# ------------------------------------------------------------------ PnL (fiel aos candles)
def _sinal(side: Lado) -> int:
    return 1 if side == "buy" else -1


def _pnl_aberto(p: Posicao, preco: float) -> float:
    return _sinal(p.side) * (preco - p.entrada) * p.qtd


def _fechar(e: EstadoJogador, preco: float, motivo: str, i: int) -> None:
    p = e.posicao
    pnl = _pnl_aberto(p, preco)
    e.caixa += pnl
    e.trades.append({"side": p.side, "entrada": p.entrada, "saida": preco, "pnl": round(pnl, 2), "motivo": motivo, "candle": i})
    e.posicao = None


def _checar_saidas(e: EstadoJogador, k: Candle, i: int) -> None:
    """Stop e alvo na máxima/mínima REAL do candle. Os dois no mesmo candle → conta o stop."""
    p = e.posicao
    if not p:
        return
    compra = p.side == "buy"
    if p.stop_loss is not None and (k.l <= p.stop_loss if compra else k.h >= p.stop_loss):
        _fechar(e, p.stop_loss, "stop", i)
    elif p.take_profit is not None and (k.h >= p.take_profit if compra else k.l <= p.take_profit):
        _fechar(e, p.take_profit, "alvo", i)


def validar_ordem(o: TradeOrder, preco: float) -> str | None:
    """Erro em português, ou None. Stop/alvo precisam estar do lado certo do preço atual."""
    if o.action == "close":
        return None
    if o.side not in ("buy", "sell"):
        return "Escolha comprar ou vender."
    s = _sinal(o.side)
    if o.stop_loss is not None and s * (o.stop_loss - preco) >= 0:
        return "O stop precisa ficar do lado do prejuízo."
    if o.take_profit is not None and s * (o.take_profit - preco) <= 0:
        return "O alvo precisa ficar do lado do lucro."
    return None


def simular(st: MatchState, ate: int) -> dict[str, EstadoJogador]:
    """Estado de cada jogador usando só os `ate` primeiros candles. Ordem no candle i executa no fechamento dele;
    a partir do candle i+1 o stop/alvo passam a valer."""
    est = {pid: EstadoJogador(pid) for pid in st.players}
    por_candle: dict[int, list[TradeOrder]] = {}
    for o in st.orders:
        por_candle.setdefault(o.candle_index, []).append(o)
    for i in range(ate):
        k = st.replay.candles[i]
        for e in est.values():
            _checar_saidas(e, k, i)
        for o in por_candle.get(i, ()):
            e = est[o.player_id]
            if e.posicao:
                _fechar(e, k.c, "manual", i)
            if o.action == "open":
                qtd = e.caixa * FRACAO_POR_ORDEM / k.c
                e.posicao = Posicao(o.side, k.c, qtd, o.stop_loss, o.take_profit)
    return est


def registrar_ordem(st: MatchState, player_id: str, dados: dict, agora: float) -> str | None:
    """Porta de entrada das ordens. O servidor carimba o candle atual; devolve erro ou None."""
    if st.status != "RUNNING" or decorrido(st, agora) >= MATCH_DURATION_SECONDS:
        return "A partida já acabou."
    if player_id not in st.players:
        return "Você não está nesta partida."
    i = candles_revelados(st, agora) - 1
    o = TradeOrder(player_id, dados.get("action", "open"), i, dados.get("side"), dados.get("stop_loss"), dados.get("take_profit"))
    erro = validar_ordem(o, st.replay.candles[i].c)
    if not erro:
        st.orders.append(o)
    return erro


# ------------------------------------------------------------------ visão ao vivo (o que vai para o cliente)
def visao(st: MatchState, player_id: str, agora: float) -> dict:
    n = candles_revelados(st, agora)
    vis = st.replay.candles[:n]
    est = simular(st, n)
    preco = vis[-1].c
    eu = est[player_id]
    pnl = eu.patrimonio(preco) - CAPITAL_INICIAL
    return {
        "ticker": CODIGO_SECRETO,                                              # nome e data ficam ocultos
        "candles": [{"o": k.o, "h": k.h, "l": k.l, "c": k.c} for k in vis],    # sem horário
        "isSuddenDeath": is_sudden_death(st, agora),
        "segundosRestantes": segundos_restantes(st, agora),
        "candleMs": round((_ms_final() if is_sudden_death(st, agora) else _ms_normal()) * 1000),
        "posicao": asdict(eu.posicao) if eu.posicao else None,
        "pnl": round(pnl, 2),
        "pnlPercent": round(pnl / CAPITAL_INICIAL * 100, 2),
    }


# ------------------------------------------------------------------ encerramento
def resumo_replay(r: Replay, n: int) -> str:
    vis = r.candles[:n]
    a, f = vis[0].o, vis[-1].c
    var = (f - a) / a * 100
    sent = "subiu" if var > 0.05 else "caiu" if var < -0.05 else "ficou de lado"
    return (f"{r.ticker} {sent} {abs(var):.2f}% nesses {n} candles de 15 min "
            f"(de R$ {a:.2f} para R$ {f:.2f}; máx R$ {max(k.h for k in vis):.2f}, mín R$ {min(k.l for k in vis):.2f}).")


def finalizar(st: MatchState, agora: float, trofeus_atuais: dict[str, int]) -> MatchResult:
    """Fecha a partida: zera posições no último fechamento revelado e separa os dois placares.
    Arena: vence o maior saldo final (empate se a diferença < 1 centavo). Ranking: só o PnL real."""
    n = candles_revelados(st, agora)
    est = simular(st, n)
    preco = st.replay.candles[n - 1].c
    for e in est.values():
        if e.posicao:
            _fechar(e, preco, "fim", n - 1)
    pnl = {pid: round(e.caixa - CAPITAL_INICIAL, 2) for pid, e in est.items()}
    a, b = st.players
    vencedor = None if abs(pnl[a] - pnl[b]) < 0.01 else (a if pnl[a] > pnl[b] else b)
    trof = {}
    for eu, ele in ((a, b), (b, a)):
        placar = 0.5 if vencedor is None else 1.0 if vencedor == eu else 0.0
        trof[eu] = TF.delta(trofeus_atuais.get(eu, 0), trofeus_atuais.get(ele, 0), placar)
    st.status = "FINISHED"
    return MatchResult(
        status="FINISHED",
        arenaResult=ArenaResult(vencedor, trof),
        rankingPnL=RankingPnL(pnl, {pid: round(v / CAPITAL_INICIAL * 100, 2) for pid, v in pnl.items()}),
        revealedTicker=st.replay.ticker,
        revealedDate=st.replay.data,
        revealedSummary=resumo_replay(st.replay, n),
    )


def payload_jogador(res: MatchResult, player_id: str) -> dict:
    """O que a tela de resultado recebe: os dois placares em blocos separados."""
    adv = next(p for p in res.rankingPnL.realPnL if p != player_id)
    w = res.arenaResult.winnerId
    return {
        "arena": {"resultado": "empate" if w is None else "vitoria" if w == player_id else "derrota",
                  "trofeus": res.arenaResult.arenaTrophiesDelta[player_id]},
        "pnl": {"meu": res.rankingPnL.realPnL[player_id], "meuPct": res.rankingPnL.realPnLPercent[player_id],
                "adversario": res.rankingPnL.realPnL[adv], "adversarioPct": res.rankingPnL.realPnLPercent[adv]},
        "revelado": {"ticker": res.revealedTicker, "data": res.revealedDate, "resumo": res.revealedSummary},
    }
