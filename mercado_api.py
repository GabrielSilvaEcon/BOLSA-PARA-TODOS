"""Mercado no app novo: Mercado hoje, busca de empresas do catálogo e a leitura de uma ação (preço justo, indicadores e
um resumo em palavras simples). As contas são as mesmas do app antigo (app.py: graham_calc, bazin_calc, multiplos,
resumo_simples), aqui sem Streamlit para a API poder usar. Tudo educativo: nada aqui é recomendação de compra ou venda.

As funções de cálculo (`indicadores`, `preco_justo`, `resumo`, `montar_acao`) são puras e testadas sem rede; `dados_acao`
e `historico` falam com as fontes (Yahoo e Fundamentus, pelo dados.py, que já tem cache e pausa depois de falha).
"""
from __future__ import annotations

import re
from datetime import datetime
from math import sqrt

# mesmo perfil padrão do app antigo (recursos.PERFIS["Moderado"])
YIELD_ALVO = 6.0
MARGEM_ALVO = 20

FINANCEIRAS = ("ITSA", "ITUB", "BBDC", "BBAS", "BPAC", "SANB", "BBSE", "CXSE", "SULA",
               "INBR", "BRSR", "BPAN", "XPBR", "PSSA", "ROXO", "ABCB")

AVISO = "Leitura educativa com dados públicos. Não é recomendação de compra ou venda."

# Cartões da tela Mercado: (id, título, descrição, pronto no app novo?)
TIPOS = (
    ("acoes", "Ações", "Preço justo, valor e saúde da empresa", True),
    ("cripto", "Criptomoedas", "Tendência, risco e diluição do token", True),
    ("fii", "FIIs", "Fundos imobiliários: aluguel que cai todo mês", True),
    ("etf", "ETFs", "Uma cesta de ativos em um só código", True),
    ("tesouro", "Tesouro", "Títulos do governo: taxa e vencimento", True),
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


def soma_proventos_12m(res: dict | None, agora: float | None = None) -> float | None:
    """Soma dos proventos (eventos 'dividends' do gráfico do Yahoo) pagos nos últimos 365 dias, por cota."""
    import time as _t
    ev = ((res or {}).get("events") or {}).get("dividends") or {}
    corte = (agora or _t.time()) - 365 * 86400
    vals = [_f(v.get("amount")) for v in ev.values() if (v.get("date") or 0) >= corte]
    vals = [v for v in vals if v]
    return round(sum(vals), 4) if vals else None


def montar_fundo(tk: str, serie: list[dict], prov12: float | None) -> dict:
    """Resposta de GET /mercado/fundo/{tk} (puro): preço, variações e, no FII, o rendimento dos últimos 12 meses."""
    f = FUNDOS[tk]
    preco = serie[-1]["c"] if serie else None
    dy = prov12 / preco * 100 if prov12 and preco else None
    var_ano = variacao_periodo(serie)
    cards = []
    if f["tipo"] == "fii":
        cards.append({"titulo": "Quanto rende por mês?", "status": "bom" if dy and dy >= 8 else ("medio" if dy else "na"),
                      "valor": f"R$ {prov12 / 12:.2f} por cota/mês".replace(".", ",") if prov12 else "Sem dado",
                      "texto": (f"Nos últimos 12 meses pagou R$ {prov12:.2f} por cota, {dy:.1f}% do preço de hoje.".replace(".", ",", 1)
                                if dy else "Não achei os rendimentos dos últimos 12 meses.") +
                               " FII paga quase todo o aluguel que recebe, mas o valor muda de mês a mês."})
        cards.append({"titulo": "Do que ele vive?", "status": "na", "valor": f["setor"],
                      "texto": "Papel = empresta para o setor imobiliário e recebe juros. Tijolo = é dono de imóveis e recebe aluguel."})
    else:
        cards.append({"titulo": "O que ele acompanha?", "status": "na", "valor": f["setor"],
                      "texto": "Comprar 1 cota é como comprar um pedacinho de cada ativo da cesta de uma vez."})
        if prov12:
            cards.append({"titulo": "Paga proventos?", "status": "bom", "valor": f"R$ {prov12:.2f} por cota em 12 meses".replace(".", ","),
                          "texto": "Este ETF repassa parte dos dividendos da cesta."})
    if var_ano is not None:
        cards.append({"titulo": "Como foi no último ano?", "status": "bom" if var_ano >= 0 else "ruim",
                      "valor": f"{var_ano:+.1f}%".replace(".", ","), "texto": "Variação da cota em 1 ano (sem contar os proventos). Passado não garante futuro."})
    return {"tipo": f["tipo"], "ticker": tk, "nome": f["nome"], "setor": f["setor"], "preco": preco, "var_dia": var_dia(serie),
            "dy12": round(dy, 2) if dy else None, "prov12": prov12, "resumo": cards, "serie": serie, "aviso": AVISO}


def tesouro_id(titulo: str, venc) -> str:
    return re.sub(r"[^a-z0-9]+", "-", str(titulo).lower()).strip("-") + "-" + venc.strftime("%Y%m%d")


_TD_EXPLICA = {"selic": "Acompanha a Selic. O preço quase não oscila: é o mais usado para reserva de emergência.",
               "prefixado": "A taxa fica travada na compra. Se os juros do país subirem, o preço cai antes do vencimento.",
               "ipca": "Paga a inflação (IPCA) mais uma taxa fixa. Protege o poder de compra no longo prazo.",
               "renda+": "Feito para aposentadoria: paga uma renda mensal por 20 anos a partir da data escolhida.",
               "educa+": "Feito para pagar estudos: paga uma renda mensal por 5 anos."}


def tesouro_explica(titulo: str) -> str:
    t = titulo.lower()
    for k in ("renda+", "educa+", "selic", "ipca", "prefixado"):
        if k in t:
            return _TD_EXPLICA[k]
    return "Título público: você empresta para o governo e recebe juros."


def tesouro_lista(tab, hoje=None) -> list[dict]:
    """Títulos à venda hoje (puro, a partir da tabela padronizada do Tesouro Transparente): a última taxa e o último preço de cada um."""
    import pandas as pd
    if tab is None or tab.empty:
        return []
    hoje = pd.Timestamp(hoje or datetime.now().date())
    ult = tab["data"].max()
    t = tab[(tab["data"] == ult) & (tab["venc"] > hoje)]
    out = []
    for _, r in t.sort_values(["titulo", "venc"]).iterrows():
        tx = _f(r.get("taxa_compra"))
        out.append({"tipo": "tesouro", "id": tesouro_id(r["titulo"], r["venc"]), "nome": f"{r['titulo']} {r['venc'].year}",
                    "titulo": r["titulo"], "vencimento": r["venc"].strftime("%Y-%m-%d"), "taxa": tx, "pu": round(float(r["pu"]), 2),
                    "data": ult.strftime("%Y-%m-%d")})
    return out


def tesouro_detalhe(tab, tid: str) -> dict | None:
    """Um título: a série de preço (PU) e de taxa no último ano, mais a explicação (puro)."""
    import pandas as pd
    if tab is None or tab.empty:
        return None
    for (titulo, venc), g in tab.groupby(["titulo", "venc"]):
        if tesouro_id(titulo, venc) != tid:
            continue
        g = g.drop_duplicates("data", keep="last").sort_values("data")
        g = g[g["data"] >= g["data"].max() - pd.Timedelta(days=366)]
        serie = [{"t": d.strftime("%Y-%m-%d"), "c": round(float(p), 2), "taxa": _f(x)} for d, p, x in zip(g["data"], g["pu"], g["taxa_compra"])]
        u = serie[-1]
        return {"tipo": "tesouro", "id": tid, "nome": f"{titulo} {venc.year}", "titulo": titulo, "vencimento": venc.strftime("%Y-%m-%d"),
                "taxa": u["taxa"], "pu": u["c"], "data": u["t"], "variacao": variacao_periodo(serie), "explica": tesouro_explica(titulo),
                "serie": serie, "aviso": "Dados do Tesouro Transparente. Preço e taxa da manhã do último dia útil. Não é recomendação."}
    return None

# Criptomoedas da tela Mercado: (id na CoinGecko, nome, símbolo). Logos em app/assets/logos/cripto/.
CRIPTOS = (
    ("bitcoin", "Bitcoin", "BTC"), ("ethereum", "Ethereum", "ETH"), ("solana", "Solana", "SOL"), ("ripple", "XRP", "XRP"),
    ("binancecoin", "BNB", "BNB"), ("cardano", "Cardano", "ADA"), ("dogecoin", "Dogecoin", "DOGE"), ("chainlink", "Chainlink", "LINK"),
    ("avalanche-2", "Avalanche", "AVAX"), ("polkadot", "Polkadot", "DOT"), ("litecoin", "Litecoin", "LTC"), ("uniswap", "Uniswap", "UNI"),
)
_LOGOS_CRIPTO = {"btc", "eth", "xrp", "bnb", "sol", "ada", "avax", "doge", "usdt", "usdc", "trx", "dot", "shib", "link", "matic", "ltc",
                 "bch", "dai", "uni", "cro"}
ID_CRIPTO = re.compile(r"^[a-z0-9][a-z0-9-]{1,60}$")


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


_STATUS_CRIPTO = {"good": "bom", "fair": "medio", "bad": "ruim", "na": "na"}


def montar_cripto(m: dict) -> dict:
    """Resposta de GET /mercado/cripto/{id} a partir de cripto.analisar_moeda (puro, sem rede). Os seis quadros são os do
    app antigo (cripto.indicadores_moeda): tendência, desempenho, volatilidade, queda desde a máxima, diluição e porte."""
    import cripto as CR
    cards = []
    for c in CR.indicadores_moeda(m):
        cards.append({"titulo": c["titulo"], "icone": c["icone"], "status": _STATUS_CRIPTO.get(c["cls"], "na"), "selo": c["status"],
                      "texto": c["texto"], "linhas": [[str(a), str(b)] for a, b in c["linhas"]], "nota": c.get("nota", "")})
    hist = m.get("hist") or []
    passo = max(1, len(hist) // 260)
    hist = hist[::-1][::passo][::-1]
    serie = [{"t": t.strftime("%Y-%m-%d"), "c": round(float(v), 8)} for t, v in hist]
    return {"tipo": "cripto", "id": m.get("id"), "nome": m.get("nome"), "simbolo": m.get("simbolo"), "rank": m.get("rank"),
            "logo": logo_cripto(m.get("simbolo")), "preco": _f(m.get("preco")), "var7": _f(m.get("var7")), "var30": _f(m.get("var30")),
            "var1a": _f(m.get("var1a")), "mcap": _f(m.get("mcap")), "categorias": list(m.get("categorias") or [])[:3],
            "indicadores": cards, "serie": serie, "alertas": [a for a in (m.get("avisos") or []) if isinstance(a, str)][:3],
            "aviso": "Leitura educativa com dados públicos (CoinGecko). Cripto oscila muito. Não é recomendação de compra ou venda."}

# período do gráfico -> (range do Yahoo, intervalo das velas, intradiário?)
PERIODOS = {"1d": ("1d", "5m", True), "1s": ("5d", "30m", True), "1m": ("1mo", "1d", False), "3m": ("3mo", "1d", False),
            "6m": ("6mo", "1d", False), "1a": ("1y", "1d", False), "5a": ("5y", "1wk", False)}
MAX_VELAS = 260


def eh_financeiro(tk: str) -> bool:
    return str(tk).upper().startswith(FINANCEIRAS)


def _f(v):
    try:
        x = float(v)
    except (TypeError, ValueError):
        return None
    return x if x == x and abs(x) != float("inf") else None


def _margem(justo, preco):
    """Margem de segurança = (justo − preço) ÷ justo, em %."""
    return (justo - preco) / justo * 100 if justo and justo > 0 and preco else None


def _status(margem, alvo=MARGEM_ALVO) -> str:
    if margem is None:
        return "na"
    if margem >= alvo:
        return "bom"
    return "medio" if margem >= 0 else "ruim"


def base_bazin(div_ano: dict | None, div_medio=None, ano: int | None = None):
    """Dividendo anual médio dos últimos 5 anos completos (o ano em curso fica de fora; anos sem pagamento contam zero).
    Devolve (média, nº de anos, ano atípico?). Sem série por ano, usa o dividendo médio da fonte."""
    ano = ano or datetime.now().year
    try:
        serie = {int(a): float(v) for a, v in (div_ano or {}).items() if v is not None}
        serie = {a: v for a, v in serie.items() if a < ano}
        if serie:
            ini = max(min(serie), ano - 5)
            vals = [serie.get(a, 0.0) for a in range(ini, ano)]
            if len(vals) >= 2:
                s = sorted(vals)
                med = (s[len(s) // 2] + s[(len(s) - 1) // 2]) / 2
                return sum(vals) / len(vals), len(vals), med > 0 and max(vals) > 2 * med
    except (TypeError, ValueError):
        pass
    dm = _f(div_medio)
    return dm, None, False


def indicadores(d: dict) -> dict:
    """P/L, P/VP, dividend yield (12 meses), ROE, margem líquida (em %) e dívida/patrimônio, como no app antigo."""
    p, lpa, vpa = _f(d.get("preco")), _f(d.get("lpa")), _f(d.get("vpa"))
    d12, roe, ml = _f(d.get("div_12m")), _f(d.get("roe")), _f(d.get("margem_liq"))
    return {
        "pl": p / lpa if p and lpa and lpa > 0 else None,
        "pvp": p / vpa if p and vpa and vpa > 0 else None,
        "dy": d12 / p * 100 if p and p > 0 and d12 is not None else None,
        "roe": roe * 100 if roe is not None else None,
        "margem": ml * 100 if ml is not None else None,
        "div_pl": _f(d.get("div_pl")),
    }


def preco_justo(d: dict, ano: int | None = None) -> dict:
    """Graham (√(22,5 × LPA × VPA), só com LPA e VPA positivos) e Bazin (dividendo médio ÷ yield desejado), cada um por si."""
    preco, lpa, vpa = _f(d.get("preco")), _f(d.get("lpa")), _f(d.get("vpa"))
    if lpa is None or vpa is None:
        g = {"justo": None, "aviso": "Faltam lucro por ação ou patrimônio por ação na fonte."}
    elif lpa <= 0 or vpa <= 0:
        g = {"justo": None, "aviso": "A empresa teve prejuízo ou patrimônio negativo: Graham não se aplica."}
    else:
        g = {"justo": sqrt(22.5 * lpa * vpa), "aviso": None}
    base, anos, atipico = base_bazin(d.get("div_ano"), d.get("div_medio"), ano)
    if base is None or base <= 0:
        b = {"justo": None, "aviso": "Sem dividendos nos últimos anos: Bazin não se aplica."}
    else:
        b = {"justo": base / (YIELD_ALVO / 100),
             "aviso": "Um dos anos pagou bem mais que os outros: a média pode estar inflada." if atipico else None}
    for m in (g, b):
        m["margem"] = _margem(m["justo"], preco)
        m["status"] = _status(m["margem"])
    g["como"] = "Usa o lucro e o patrimônio da empresa por ação."
    b["como"] = f"Quanto pagar para receber {YIELD_ALVO:.0f}% ao ano em dividendos (média dos últimos anos)."
    return {"graham": g, "bazin": b, "margem_alvo": MARGEM_ALVO, "yield_alvo": YIELD_ALVO}


def _faixa(chave: str, v, fin: bool) -> str:
    """Faixa de referência geral (bom, medio, ruim ou na). Cada setor tem seus patamares; é só um norte para iniciante."""
    if v is None:
        return "na"
    if chave == "pl":
        return "bom" if 0 < v <= 10 else "medio" if v <= 20 else "ruim"
    if chave == "pvp":
        return "bom" if v <= 1.5 else "medio" if v <= 3 else "ruim"
    if chave == "dy":
        return "bom" if v >= 6 else "medio" if v >= 3 else "ruim"
    if chave == "roe":
        return "bom" if v >= 15 else "medio" if v >= 8 else "ruim"
    if chave == "margem":
        return "bom" if v >= 15 else "medio" if v >= 5 else "ruim"
    if chave == "div_pl":
        return "na" if fin else ("bom" if v <= 50 else "medio" if v <= 100 else "ruim")
    return "na"


EXPLICA = {
    "pl": ("P/L", "Em quantos anos o lucro de hoje paga o preço da ação."),
    "pvp": ("P/VP", "Quanto o mercado paga por cada R$ 1 de patrimônio da empresa."),
    "dy": ("Dividendos (12m)", "Quanto a empresa pagou em dividendos no último ano, para cada R$ 100 na ação."),
    "roe": ("ROE", "Lucro a cada R$ 100 que os donos colocaram na empresa."),
    "margem": ("Margem líquida", "Lucro a cada R$ 100 vendidos."),
    "div_pl": ("Dívida/Patrimônio", "Quanto a empresa deve em relação ao que ela tem. Em bancos, dívida faz parte do negócio."),
}


def lista_indicadores(d: dict) -> list[dict]:
    fin = eh_financeiro(d.get("ticker", ""))
    ind = indicadores(d)
    out = []
    for k, (nome, explica) in EXPLICA.items():
        v = ind.get(k)
        if k == "div_pl" and fin:
            continue
        pct = k in ("dy", "roe", "margem", "div_pl")
        out.append({"id": k, "nome": nome, "valor": v, "pct": pct, "faixa": _faixa(k, v, fin), "explica": explica})
    return out


def resumo(d: dict, pj: dict) -> list[dict]:
    """Os três cartões em palavras simples do app antigo: o preço está bom, a empresa é saudável, ela paga dividendos."""
    preco = _f(d.get("preco"))
    ind = indicadores(d)
    fin = eh_financeiro(d.get("ticker", ""))
    justos = [m["justo"] for m in (pj["graham"], pj["bazin"]) if m["justo"]]
    if justos and preco:
        v = sum(justos) / len(justos)
        dif = (v - preco) / v * 100
        st = "bom" if dif >= MARGEM_ALVO else "medio" if dif >= 0 else "ruim"
        txt = {"bom": "Mais barata que o valor estimado", "medio": "Perto do valor estimado", "ruim": "Mais cara que o valor estimado"}[st]
        c1 = {"id": "preco", "titulo": "O preço está bom?", "status": st, "texto": txt, "linhas": [["Preço hoje", preco], ["Quanto parece valer", v]],
              "nota": "Comparamos o preço de hoje com uma estimativa do valor, feita com o lucro e os dividendos da empresa."}
    else:
        c1 = {"id": "preco", "titulo": "O preço está bom?", "status": "na", "texto": "Sem dados", "linhas": [["Preço hoje", preco]],
              "nota": "Não deu para estimar quanto a empresa vale: faltam dados de lucro ou de dividendos."}
    roe, ml, dpl = ind["roe"], ind["margem"], ind["div_pl"]
    if roe is None and ml is None:
        c2 = {"id": "saude", "titulo": "A empresa é saudável?", "status": "na", "texto": "Sem dados suficientes", "linhas": [], "nota": ""}
    else:
        ok = int(roe is not None and roe >= 10) + int(ml is not None and ml >= 8) + int(fin or dpl is None or dpl <= 100)
        st = {3: "bom", 2: "medio"}.get(ok, "ruim")
        linhas = [["Lucro a cada R$ 100 dos donos", roe], ["Lucro a cada R$ 100 vendidos", ml]]
        c2 = {"id": "saude", "titulo": "A empresa é saudável?", "status": st, "texto": {"bom": "Saudável", "medio": "Meio a meio", "ruim": "Atenção"}[st],
              "linhas": linhas, "nota": "Quanto a empresa lucra e quanto ela deve. Lucrar bem e dever pouco é bom sinal."}
        if not fin and dpl is not None:
            c2["nivel_divida"] = "Baixo" if dpl <= 50 else "Médio" if dpl <= 100 else "Alto"
    dy = ind["dy"]
    if dy is None:
        c3 = {"id": "dividendos", "titulo": "Ela paga dividendos?", "status": "na", "texto": "Sem dados", "linhas": [], "nota": ""}
    else:
        st = "bom" if dy >= 6 else "medio" if dy >= 3 else "na"
        c3 = {"id": "dividendos", "titulo": "Ela paga dividendos?", "status": st,
              "texto": {"bom": "Paga bem", "medio": "Paga um pouco", "na": "Paga pouco"}[st],
              "linhas": [["A cada R$ 100 investidos, pagou", dy]],
              "nota": "Dividendo é a parte do lucro que a empresa divide com quem tem ações dela."}
    return [c1, c2, c3]


_PONTOS = {"bom": 100, "medio": 55, "ruim": 15}


def nota_indicadores(ind: list[dict], res: list[dict]) -> dict | None:
    """Nota 0–100 só dos números mostrados na tela: média das faixas dos indicadores e dos três cartões do resumo
    (bom 100, médio 55, ruim 15; sem dado não conta). É uma leitura dos números de hoje, não uma recomendação."""
    st = [i["faixa"] for i in ind] + [c["status"] for c in res]
    pts = [_PONTOS[s] for s in st if s in _PONTOS]
    if len(pts) < 4:
        return None
    n = round(sum(pts) / len(pts))
    fortes = [i["nome"] for i in ind if i["faixa"] == "bom"][:3]
    fracos = [i["nome"] for i in ind if i["faixa"] == "ruim"][:3]
    txt = []
    if fortes:
        txt.append("Pontos fortes nos números: " + ", ".join(fortes) + ".")
    if fracos:
        txt.append("Pontos de atenção: " + ", ".join(fracos) + ".")
    return {"valor": n, "base": len(pts), "faixa": "bom" if n >= 70 else "medio" if n >= 45 else "ruim",
            "rotulo": "Números fortes" if n >= 70 else "Números medianos" if n >= 45 else "Números fracos",
            "texto": " ".join(txt) or "Os números estão no meio do caminho.",
            "nota": "Nota calculada só com os indicadores e o resumo desta tela. Não diz se a ação vai subir."}


def montar_acao(tk: str, d: dict, info: dict | None = None, ano: int | None = None) -> dict:
    """Resposta de GET /mercado/acao/{tk} a partir dos dados da fonte (puro, sem rede)."""
    info = info or {}
    pj = preco_justo(d, ano)
    ind, res = lista_indicadores(d), resumo(d, pj)
    return {
        "ticker": tk, "nome": info.get("nome") or d.get("nome") or tk, "setor": info.get("setor") or d.get("setor"),
        "preco": _f(d.get("preco")), "var_dia": _f(d.get("var_dia")),
        "indicadores": ind, "preco_justo": pj, "resumo": res, "nota": nota_indicadores(ind, res),
        "alertas": [a for a in (d.get("alertas") or []) if isinstance(a, str)][:4], "fonte": d.get("fonte"), "aviso": AVISO,
    }


# ------------------------------------------------------------------ fontes (rede)
def dados_acao(tk: str) -> dict:
    """Yahoo primeiro; sem preço ou sem lucro e patrimônio por ação, completa com o Fundamentus (como o app antigo)."""
    import dados as DA
    d = dict(DA.buscar_yahoo(tk))
    d["alertas"] = [a for a in d.get("alertas", []) if not str(a).startswith("Yahoo parcial")]
    if not d.get("preco") or (d.get("lpa") is None and d.get("vpa") is None):
        try:
            f = DA.buscar_fundamentus(tk)
            if f.get("preco"):
                if not d.get("preco"):
                    d = {**f, "alertas": list(f.get("alertas", []))}
                else:
                    for k in ("lpa", "vpa", "roe", "margem_liq", "div_pl", "div_12m", "div_ano", "div_medio"):
                        if d.get(k) is None and f.get(k) is not None:
                            d[k] = f[k]
        except Exception:
            pass
    if (d.get("moeda_balanco") or "BRL") == "USD" and (d.get("moeda") or "BRL") == "BRL":
        d["lpa"] = d["vpa"] = None             # balanço em dólar: sem câmbio confiável aqui, não arrisca preço justo errado
        d.setdefault("alertas", []).append("Balanço em dólar: preço justo por Graham fica de fora.")
    d["div_ano"] = _serie_dict(d.get("div_ano"))
    d["ticker"] = tk
    return d


def _serie_dict(s) -> dict:
    try:
        return {int(k): float(v) for k, v in dict(s).items()} if s is not None else {}
    except Exception:
        return {}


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
    if len(out) > MAX_VELAS:                           # junta grupos de velas, de trás pra frente
        n = -(-len(out) // MAX_VELAS)
        grupos, r = [], out[::-1]
        for a in range(0, len(r), n):
            g = r[a:a + n][::-1]
            grupos.append({"t": g[-1]["t"], "o": g[0]["o"], "h": max(x["h"] for x in g), "l": min(x["l"] for x in g),
                           "c": g[-1]["c"], "v": sum(x["v"] for x in g)})
        out = grupos[::-1]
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
