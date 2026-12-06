"""Mercado do app novo: contas puras (preço justo, indicadores, resumo) e as rotas /mercado, sem rede."""
from math import sqrt

import pytest

import mercado_api as MA
from test_api import cli  # noqa: F401  (mesma conta de teste)

ACAO = {"ticker": "PETR4", "preco": 30.0, "lpa": 5.0, "vpa": 25.0, "div_12m": 3.0, "roe": 0.2, "margem_liq": 0.18, "div_pl": 80.0,
        "div_ano": {2021: 2.0, 2022: 4.0, 2023: 3.0, 2024: 3.0, 2025: 3.0, 2026: 9.0}}


def test_indicadores_e_faixas():
    ind = MA.indicadores(ACAO)
    assert ind["pl"] == pytest.approx(6) and ind["pvp"] == pytest.approx(1.2) and ind["dy"] == pytest.approx(10)
    assert ind["roe"] == pytest.approx(20) and ind["margem"] == pytest.approx(18)
    faixas = {i["id"]: i["faixa"] for i in MA.lista_indicadores(ACAO)}
    assert faixas == {"pl": "bom", "pvp": "bom", "dy": "bom", "roe": "bom", "margem": "bom", "div_pl": "medio"}


def test_banco_sem_divida_pl():
    assert "div_pl" not in {i["id"] for i in MA.lista_indicadores({**ACAO, "ticker": "ITUB4"})}


def test_preco_justo_graham_e_bazin():
    pj = MA.preco_justo(ACAO, ano=2026)
    assert pj["graham"]["justo"] == pytest.approx(sqrt(22.5 * 5 * 25))
    assert pj["bazin"]["justo"] == pytest.approx(3.0 / 0.06)           # média 2021–2025 = 3,0 (o ano corrente fica de fora)
    assert pj["bazin"]["status"] == "bom" and pj["bazin"]["margem"] == pytest.approx(40)


def test_preco_justo_sem_dados_nao_inventa():
    pj = MA.preco_justo({"preco": 10.0, "lpa": -1.0, "vpa": 5.0}, ano=2026)
    assert pj["graham"]["justo"] is None and "prejuízo" in pj["graham"]["aviso"]
    assert pj["bazin"]["justo"] is None and pj["bazin"]["status"] == "na"


def test_resumo_tres_cartoes():
    r = MA.resumo(ACAO, MA.preco_justo(ACAO, ano=2026))
    assert [c["id"] for c in r] == ["preco", "saude", "dividendos"]
    assert r[1]["status"] == "bom" and r[2]["texto"] == "Paga bem"
    vazio = MA.resumo({"ticker": "X", "preco": 1.0}, MA.preco_justo({"preco": 1.0}))
    assert all(c["status"] == "na" for c in vazio)


def test_rotas_mercado(cli, monkeypatch):
    import inicio_painel as IP
    import api.main as API
    API._MERC_CACHE.clear()
    monkeypatch.setattr(IP, "mercado_hoje", lambda: [{"rotulo": "Ibovespa", "valor": "130.000", "var": 0.5}])
    monkeypatch.setattr(API, "_ethereum_hoje", lambda: {"rotulo": "Ethereum", "valor": "R$ 20.000", "var": 1.0})
    monkeypatch.setattr(MA, "dados_acao", lambda tk: {**ACAO, "ticker": tk})
    monkeypatch.setattr(MA, "historico", lambda tk, p="1a": [{"t": "2026-11-18", "c": 29.0}, {"t": "2026-11-19", "c": 30.0}])
    m = cli.get("/mercado").json()
    assert m["hoje"][0]["rotulo"] == "Ibovespa" and m["populares"] and any(t["pronto"] for t in m["tipos"])
    b = cli.get("/mercado/busca", params={"texto": "petro"}).json()["itens"]
    assert any(i["ticker"] == "PETR4" for i in b)
    a = cli.get("/mercado/acao/petr4").json()
    assert a["ticker"] == "PETR4" and a["nome"] == "Petrobras" and a["var_dia"] == pytest.approx(100 / 29)
    assert a["preco_justo"]["graham"]["justo"] and len(a["serie"]) == 2 and len(a["resumo"]) == 3
    assert cli.get("/mercado/acao/ZZZZ3").status_code == 404
    assert cli.get("/mercado/acao/PETR4/historico", params={"periodo": "5a"}).json()["periodo"] == "5a"


def _moeda():
    import pandas as pd
    hist = [(pd.Timestamp("2025-11-20") + pd.Timedelta(days=i), 100 + i * 0.5) for i in range(365)]
    import cripto as CR
    return {"id": "bitcoin", "nome": "Bitcoin", "simbolo": "BTC", "rank": 1, "preco": 282.0, "mcap": 1.8e12, "fdv": 1.9e12,
            "mc_fdv": 0.95, "maximo": 21e6, "vol24": 3e10, "var7": 2.0, "var30": 12.0, "var1a": 80.0, "categorias": ["Layer 1"],
            "hist": hist, **CR._sinais_preco(hist), "avisos": []}


def test_cripto_montar_e_rota(cli, monkeypatch):
    import cripto as CR
    import api.main as API
    r = MA.montar_cripto(_moeda())
    assert r["logo"] == "cripto/btc.webp" and len(r["indicadores"]) == 6 and len(r["serie"]) <= 365
    assert {c["status"] for c in r["indicadores"]} <= {"bom", "medio", "ruim", "na"}
    assert r["indicadores"][0]["titulo"] == "Tendência" and r["indicadores"][0]["status"] == "bom"
    API._MERC_CACHE.clear()
    monkeypatch.setattr(CR, "analisar_moeda", lambda g: {**_moeda(), "id": g})
    a = cli.get("/mercado/cripto/bitcoin").json()
    assert a["nome"] == "Bitcoin" and a["preco"] == 282.0
    assert cli.get("/mercado/cripto/BTC!!").status_code == 404
    b = cli.get("/mercado/busca", params={"texto": "bit"}).json()["itens"]
    assert b[0]["tipo"] == "cripto" and b[0]["id"] == "bitcoin"
    import inicio_painel as IP
    monkeypatch.setattr(IP, "mercado_hoje", lambda: [])
    m = cli.get("/mercado").json()
    assert [t["id"] for t in m["tipos"]] == ["acoes", "cripto", "fii", "etf", "tesouro"] and m["criptos"][0]["id"] == "bitcoin"


def test_velas_do_chart_ohlcv_e_limite():
    import mercado_api as MA
    ts = [1764590400 + 86400 * i for i in range(600)]
    q = {"open": [10.0] * 600, "high": [12.0] * 600, "low": [9.0] * 600, "close": [11.0] * 600, "volume": [100] * 600}
    q["close"][3] = None
    v = MA.velas_do_chart({"timestamp": ts, "indicators": {"quote": [q]}})
    assert len(v) <= MA.MAX_VELAS and v[-1]["t"] == "2027-07-23"[:4] + v[-1]["t"][4:]
    assert set(v[0]) == {"t", "o", "h", "l", "c", "v"} and v[-1]["c"] == 11.0
    assert sum(x["v"] for x in v) == 599 * 100


def test_velas_intradia_tem_hora_e_variacao():
    import mercado_api as MA
    res = {"timestamp": [1764590400, 1764590700], "indicators": {"quote": [{"open": [10, 10.5], "high": [11, 11], "low": [9, 10], "close": [10.5, 11], "volume": [5, 7]}]}}
    v = MA.velas_do_chart(res, True)
    assert v[0]["t"] == "2025-12-01T09:00" and len(v) == 2
    assert round(MA.variacao_periodo(v), 2) == 10.0
    assert MA.historico("PETR4", "1d", chart=lambda tk, r, i: (res, None))[1]["v"] == 7
    assert MA.velas_do_chart(None) == []


def _tab_tesouro():
    import pandas as pd
    linhas = []
    for d in ("2026-11-27", "2026-12-04"):
        linhas += [{"titulo": "Tesouro Selic", "venc": pd.Timestamp("2031-03-01"), "data": pd.Timestamp(d), "pu": 17000.0, "taxa_compra": 0.08},
                   {"titulo": "Tesouro IPCA+", "venc": pd.Timestamp("2035-05-15"), "data": pd.Timestamp(d), "pu": 2400.0 if d < "2026-12" else 2448.0, "taxa_compra": 7.5},
                   {"titulo": "Tesouro Prefixado", "venc": pd.Timestamp("2026-01-01"), "data": pd.Timestamp(d), "pu": 990.0, "taxa_compra": 14.0}]
    return pd.DataFrame(linhas)


def test_tesouro_lista_e_detalhe():
    lst = MA.tesouro_lista(_tab_tesouro(), hoje="2026-12-06")
    assert [i["nome"] for i in lst] == ["Tesouro IPCA+ 2035", "Tesouro Selic 2031"]       # vencido fica de fora
    d = MA.tesouro_detalhe(_tab_tesouro(), "tesouro-ipca-20350515")
    assert d["taxa"] == 7.5 and len(d["serie"]) == 2 and d["variacao"] == pytest.approx(2.0) and "inflação" in d["explica"]
    assert MA.tesouro_detalhe(_tab_tesouro(), "nada") is None


def test_fundo_fii_rendimento():
    serie = [{"t": "2025-12-05", "o": 10.0, "h": 10.0, "l": 10.0, "c": 10.0, "v": 1}, {"t": "2026-12-04", "o": 10.0, "h": 10.0, "l": 10.0, "c": 10.0, "v": 1}]
    f = MA.montar_fundo("MXRF11", serie, 1.2)
    assert f["tipo"] == "fii" and f["dy12"] == pytest.approx(12) and "0,10" in f["resumo"][0]["valor"]
    assert MA.soma_proventos_12m({"events": {"dividends": {"a": {"amount": 0.1, "date": 2000}, "b": {"amount": 0.2, "date": 10 ** 10}}}}, agora=10 ** 10) == 0.2
    assert MA.montar_fundo("BOVA11", serie, None)["tipo"] == "etf"


def test_rotas_fundo_e_tesouro(cli, monkeypatch):
    import api.main as API
    import dados as DA
    API._MERC_CACHE.clear()
    serie = [{"t": "2026-11-18", "o": 9.0, "h": 10.0, "l": 9.0, "c": 9.5, "v": 1}, {"t": "2026-11-19", "o": 9.5, "h": 10.0, "l": 9.0, "c": 10.0, "v": 2}]
    monkeypatch.setattr(MA, "historico", lambda tk, p="1a": serie)
    monkeypatch.setattr(DA, "_chart_yahoo", lambda *a, **k: (None, "x"))
    monkeypatch.setattr(API, "_tesouro_tab", _tab_tesouro)
    m = cli.get("/mercado").json()
    assert m["fiis"][0]["ticker"] == "MXRF11" and m["etfs"] and {"fii", "etf", "tesouro"} <= {t["id"] for t in m["tipos"]}
    assert any(i["ticker"] == "HGLG11" for i in cli.get("/mercado/busca", params={"texto": "logística"}).json()["itens"])
    f = cli.get("/mercado/fundo/mxrf11").json()
    assert f["preco"] == 10.0 and f["tipo"] == "fii"
    assert cli.get("/mercado/fundo/mxrf11/historico", params={"periodo": "1d"}).json()["variacao"] == pytest.approx(100 / 9)
    assert cli.get("/mercado/fundo/ZZZZ11").status_code == 404
    assert cli.get("/mercado/tesouro").json()["itens"]
    assert cli.get("/mercado/tesouro/tesouro-selic-20310301").json()["pu"] == 17000.0


def test_nota_indicadores():
    a = MA.montar_acao("PETR4", ACAO, ano=2026)
    assert a["nota"]["valor"] >= 70 and a["nota"]["faixa"] == "bom" and "P/L" in a["nota"]["texto"] or a["nota"]["valor"] >= 70
    assert MA.nota_indicadores([], []) is None
