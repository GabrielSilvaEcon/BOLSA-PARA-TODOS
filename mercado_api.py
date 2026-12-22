"""Mercado no app novo: Mercado hoje, busca de ativos e a tela Gráfico (preço, variação e velas de ações, FIIs, ETFs e criptomoedas). O app NÃO analisa o ativo: quem analisa é o jogador, desenhando no gráfico; o treino corrige só trechos antigos e sem nome
(treino_grafico.py). As funções `montar_*` são puras; `historico` e `historico_cripto` falam com as fontes (Yahoo e Binance)."""
from __future__ import annotations

import re
from datetime import datetime

AVISO = "Conteúdo educativo. Não é recomendação de investimento."

# Cartões da tela Mercado: (id, título, descrição, pronto no app novo?)
TIPOS = (
    ("acoes", "Ações", "Gráfico real para você analisar", True),
    ("cripto", "Criptomoedas", "Gráfico real, 24 horas por dia", True),
    ("fii", "FIIs", "Fundos imobiliários: aluguel que cai todo mês", True),
    ("etf", "ETFs", "Uma cesta de ativos em um só código", True),
)

# FIIs da tela Mercado: (código, nome, segmento)
FIIS = (
    ("MXRF11", "Maxi Renda", "Papel (recebíveis)"), ("HGLG11", "CSHG Logística", "Galpões logísticos"),
    ("KNRI11", "Kinea Renda Imobiliária", "Híbrido (lajes e galpões)"), ("XPML11", "XP Malls", "Shoppings"),
    ("VISC11", "Vinci Shopping Centers", "Shoppings"), ("KNCR11", "Kinea Rendimentos", "Papel (recebíveis)"),
    ("BTLG11", "BTG Logística", "Galpões logísticos"), ("HGRU11", "CSHG Renda Urbana", "Renda urbana"),
    ("CPTS11", "Capitânia Securities", "Papel (recebíveis)"), ("XPLG11", "XP Log", "Galpões logísticos"),
)
# ETFs da tela Mercado: (código, nome, o que ele acompanha)
ETFS = (
    ("BOVA11", "iShares Ibovespa", "Ibovespa: as maiores ações da B3"), ("IVVB11", "iShares S&P 500", "S&P 500: as 500 maiores dos EUA, em reais"),
    ("SMAL11", "iShares Small Cap", "Empresas menores da B3"), ("HASH11", "Hashdex Nasdaq Crypto", "Cesta de criptomoedas"),
    ("GOLD11", "Trend Ouro", "Preço do ouro"), ("DIVO11", "It Now Dividendos", "Empresas que pagam bons dividendos"),
    ("NASD11", "Trend Nasdaq 100", "Nasdaq 100: as gigantes de tecnologia dos EUA"), ("BOVV11", "It Now Ibovespa", "Ibovespa"),
)
FUNDOS = {tk: {"tipo": "fii", "ticker": tk, "nome": n, "setor": sg} for tk, n, sg in FIIS} | \
         {tk: {"tipo": "etf", "ticker": tk, "nome": n, "setor": sg} for tk, n, sg in ETFS}


def buscar_fundos(texto: str) -> list[dict]:
    t = (texto or "").strip().lower()
    return [dict(f) for f in FUNDOS.values() if t and (t in f["ticker"].lower() or t in f["nome"].lower() or t in f["setor"].lower())]


def montar_fundo(tk: str, serie: list[dict]) -> dict:
    """Resposta de GET /mercado/fundo/{tk} (puro): preço, variação do dia e velas."""
    f = FUNDOS[tk]
    return {"tipo": f["tipo"], "ticker": tk, "nome": f["nome"], "setor": f["setor"], "preco": serie[-1]["c"], "var_dia": var_dia(serie),
            "serie": serie, "fonte": "Yahoo Finance", "aviso": AVISO}


# Criptomoedas da tela Mercado: (id na CoinGecko, nome, símbolo). Logos em app/assets/logos/cripto/.
CRIPTOS = (
    ("bitcoin", "Bitcoin", "BTC"), ("ethereum", "Ethereum", "ETH"), ("solana", "Solana", "SOL"), ("ripple", "XRP", "XRP"),
    ("binancecoin", "BNB", "BNB"), ("cardano", "Cardano", "ADA"), ("dogecoin", "Dogecoin", "DOGE"), ("chainlink", "Chainlink", "LINK"),
    ("avalanche-2", "Avalanche", "AVAX"), ("polkadot", "Polkadot", "DOT"), ("litecoin", "Litecoin", "LTC"), ("uniswap", "Uniswap", "UNI"),
)
_LOGOS_CRIPTO = {"btc", "eth", "xrp", "bnb", "sol", "ada", "avax", "doge", "usdt", "usdc", "trx", "dot", "shib", "link", "matic", "ltc",
                 "bch", "dai", "uni", "cro"}


def logo_cripto(simbolo: str | None):
    s = str(simbolo or "").lower()
    return f"cripto/{s}.webp" if s in _LOGOS_CRIPTO else None


def cripto_item(gid: str, nome: str, simbolo: str) -> dict:
    return {"tipo": "cripto", "id": gid, "ticker": simbolo, "nome": nome, "setor": "Criptomoeda", "logo": logo_cripto(simbolo)}


def criptos_populares() -> list[dict]:
    return [cripto_item(*c) for c in CRIPTOS]


def buscar_criptos(texto: str) -> list[dict]:
    """Criptos da lista pelo nome ou símbolo (sem rede)."""
    t = (texto or "").strip().lower()
    return [cripto_item(*c) for c in CRIPTOS if t and (t in c[1].lower() or t in c[2].lower() or t == c[0])]


def montar_cripto(gid: str, serie: list[dict]) -> dict:
    """`serie` = uma vela por dia. Resposta de GET /mercado/cripto/{id} (puro): só preço, variação do dia e velas, em dólar."""
    _, nome, simbolo = next(c for c in CRIPTOS if c[0] == gid)
    return {"tipo": "cripto", "id": gid, "ticker": simbolo, "nome": nome, "simbolo": simbolo, "setor": "Criptomoeda", "logo": logo_cripto(simbolo),
            "preco": serie[-1]["c"], "var_dia": var_dia(serie), "serie": juntar_velas(serie), "fonte": "Binance", "aviso": AVISO}


# período do gráfico -> (range do Yahoo, intervalo das velas, intradiário?)
PERIODOS = {"1d": ("1d", "5m", True), "1s": ("5d", "30m", True), "1m": ("1mo", "1d", False), "3m": ("3mo", "1d", False),
            "6m": ("6mo", "1d", False), "1a": ("1y", "1d", False), "5a": ("5y", "1wk", False)}
MAX_VELAS = 370


def _f(v):
    try:
        x = float(v)
    except (TypeError, ValueError):
        return None
    return x if x == x and abs(x) != float("inf") else None


def montar_acao(tk: str, serie: list[dict], info: dict | None = None) -> dict:
    """Resposta de GET /mercado/acao/{tk} (puro). Só dado de mercado: quem analisa é o jogador, desenhando no gráfico. Nota, preço justo,
    indicadores da empresa e conclusões saíram de propósito (opinião sobre ativo real é atividade regulada pela CVM)."""
    info = info or {}
    return {"ticker": tk, "nome": info.get("nome") or tk, "setor": info.get("setor"), "preco": serie[-1]["c"], "var_dia": var_dia(serie),
            "serie": serie, "fonte": "Yahoo Finance", "aviso": AVISO}


def velas_do_chart(res: dict | None, intradia: bool = False) -> list[dict]:
    """Velas do gráfico do Yahoo (puro, sem rede): [{t, o, h, l, c, v}]. `t` é 'AAAA-MM-DD' ou, no intradiário,
    'AAAA-MM-DDTHH:MM' no horário de Brasília. Velas sem preço ficam de fora; no máximo MAX_VELAS (as mais recentes
    sempre ficam, juntando velas vizinhas quando há muitas)."""
    from datetime import timedelta, timezone
    if not res:
        return []
    ts = res.get("timestamp") or []
    q = ((res.get("indicators") or {}).get("quote") or [{}])[0]
    br = timezone(timedelta(hours=-3))
    out = []
    for k, t in enumerate(ts):
        try:
            o, h, l, c = (_f((q.get(x) or [])[k]) for x in ("open", "high", "low", "close"))
        except IndexError:
            continue
        if None in (o, h, l, c):
            continue
        v = _f((q.get("volume") or [None] * len(ts))[k]) or 0
        d = datetime.fromtimestamp(int(t), br)
        out.append({"t": d.strftime("%Y-%m-%dT%H:%M" if intradia else "%Y-%m-%d"), "o": round(o, 4), "h": round(max(h, o, c), 4),
                    "l": round(min(l, o, c), 4), "c": round(c, 4), "v": int(v)})
    if not intradia:                                   # um ponto por dia (o Yahoo às vezes repete o dia de hoje)
        dia = {}
        for x in out:
            dia[x["t"]] = x
        out = list(dia.values())
    return juntar_velas(out)


def juntar_velas(out: list[dict]) -> list[dict]:
    """No máximo MAX_VELAS: junta velas vizinhas, de trás para a frente (as mais recentes sempre ficam)."""
    if len(out) > MAX_VELAS:
        n = -(-len(out) // MAX_VELAS)
        grupos, r = [], out[::-1]
        for a in range(0, len(r), n):
            g = r[a:a + n][::-1]
            grupos.append({"t": g[-1]["t"], "o": g[0]["o"], "h": max(x["h"] for x in g), "l": min(x["l"] for x in g),
                           "c": g[-1]["c"], "v": sum(x["v"] for x in g)})
        out = grupos[::-1]
    return out


# período do gráfico -> (intervalo da Binance, quantas velas, intradiário?)
PERIODOS_CRIPTO = {"1d": ("15m", 96, True), "1s": ("1h", 168, True), "1m": ("1d", 30, False), "3m": ("1d", 90, False), "6m": ("1d", 180, False),
                   "1a": ("1d", 365, False), "5a": ("1w", 260, False)}


def historico_cripto(simbolo: str, periodo: str = "1a", buscar=None, juntar: bool = True) -> list[dict]:
    """Velas reais da moeda em dólar (Binance, dados públicos): [{t, o, h, l, c, v}], no horário de Brasília quando é intradiário."""
    import cripto_vivo as CV
    intv, n, intra = PERIODOS_CRIPTO.get(periodo, PERIODOS_CRIPTO["1a"])
    v = velas_binance((buscar or CV._buscar_binance)(simbolo + "USDT", intv, n), intra)
    return juntar_velas(v) if juntar else v


def velas_binance(brutas: list | None, intra: bool = False) -> list[dict]:
    """Linhas da Binance -> [{t, o, h, l, c, v}] (puro)."""
    from datetime import timedelta, timezone
    br = timezone(timedelta(hours=-3))
    out = []
    for k in brutas or []:
        o, h, l, c, v = (_f(x) for x in k[1:6])
        if None in (o, h, l, c) or c <= 0:
            continue
        d = datetime.fromtimestamp(int(k[0]) / 1000, br if intra else timezone.utc)
        out.append({"t": d.strftime("%Y-%m-%dT%H:%M" if intra else "%Y-%m-%d"), "o": o, "h": h, "l": l, "c": c, "v": v or 0})
    return out


def historico(tk: str, periodo: str = "1a", chart=None) -> list[dict]:
    """Velas reais do ativo para o gráfico (Yahoo): [{t, o, h, l, c, v}]."""
    import dados as DA
    rng, intv, intra = PERIODOS.get(periodo, PERIODOS["1a"])
    res, _err = (chart or DA._chart_yahoo)(tk, rng, intv)
    return velas_do_chart(res, intra)


def variacao_periodo(serie: list[dict]):
    """Retorno do período mostrado no gráfico: do primeiro preço de abertura ao último fechamento, em %."""
    if len(serie) >= 2:
        a = serie[0].get("o") or serie[0].get("c")
        if a:
            return (serie[-1]["c"] / a - 1) * 100
    return None


def var_dia(serie: list[dict]):
    if len(serie) >= 2 and serie[-2]["c"]:
        return (serie[-1]["c"] / serie[-2]["c"] - 1) * 100
    return None
