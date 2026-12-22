"""Mercado do app novo: contas puras e as rotas /mercado, sem rede."""
import pytest

import mercado_api as MA
from test_api import cli  # noqa: F401  (mesma conta de teste)

def test_rotas_mercado(cli, monkeypatch):
    import inicio_painel as IP
    import api.main as API
    API._MERC_CACHE.clear()
    monkeypatch.setattr(IP, "mercado_hoje", lambda: [{"rotulo": "Ibovespa", "valor": "130.000", "var": 0.5}])
    monkeypatch.setattr(API, "_ethereum_hoje", lambda: {"rotulo": "Ethereum", "valor": "R$ 20.000", "var": 1.0})
    monkeypatch.setattr(MA, "historico", lambda tk, p="1a": [{"t": "2026-11-18", "c": 29.0}, {"t": "2026-11-19", "c": 30.0}])
    m = cli.get("/mercado").json()
    assert m["hoje"][0]["rotulo"] == "Ibovespa" and m["populares"] and any(t["pronto"] for t in m["tipos"])
    b = cli.get("/mercado/busca", params={"texto": "petro"}).json()["itens"]
    assert any(i["ticker"] == "PETR4" for i in b)
    a = cli.get("/mercado/acao/petr4").json()
    assert a["ticker"] == "PETR4" and a["nome"] == "Petrobras" and a["var_dia"] == pytest.approx(100 / 29)
    assert a["preco"] == 30.0 and len(a["serie"]) == 2 and a["fonte"] and len(a["lido_em"]) == 16
    assert not {"nota", "preco_justo", "resumo", "indicadores", "bloqueios"} & set(a)      # o app não dá opinião sobre ativo real
    assert cli.get("/mercado/acao/ZZZZ3").status_code == 404
    assert cli.get("/mercado/acao/PETR4/historico", params={"periodo": "5a"}).json()["periodo"] == "5a"


def _klines(n):
    return [[1735689600000 + 86400000 * i, "100", str(110 + i), "90", str(100 + i), "5", 0] for i in range(n)]


def test_cripto_montar_e_rota(cli, monkeypatch):
    import cripto_vivo as CV
    import api.main as API
    dias = MA.historico_cripto("BTC", "1a", buscar=lambda s, i, n: _klines(n), juntar=False)
    r = MA.montar_cripto("bitcoin", dias)
    assert r["logo"] == "cripto/btc.webp" and len(dias) == 365 and len(r["serie"]) <= MA.MAX_VELAS
    assert r["var_dia"] == pytest.approx(100 / 463)                       # variação de UM dia, mesmo com as velas juntadas no gráfico
    API._MERC_CACHE.clear()
    monkeypatch.setattr(CV, "_buscar_binance", lambda s, i, n, fim=None: _klines(n))
    a = cli.get("/mercado/cripto/bitcoin").json()
    assert a["nome"] == "Bitcoin" and a["preco"] == 464.0 and "indicadores" not in a
    assert cli.get("/mercado/cripto/bitcoin/historico", params={"periodo": "1m"}).json()["variacao"] == pytest.approx(29)
    assert cli.get("/mercado/cripto/BTC!!").status_code == 404
    b = cli.get("/mercado/busca", params={"texto": "bit"}).json()["itens"]
    assert b[0]["tipo"] == "cripto" and b[0]["id"] == "bitcoin"
    import inicio_painel as IP
    monkeypatch.setattr(IP, "mercado_hoje", lambda: [])
    m = cli.get("/mercado").json()
    assert [t["id"] for t in m["tipos"]] == ["acoes", "cripto", "fii", "etf"] and m["criptos"][0]["id"] == "bitcoin"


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


def test_rotas_fundo(cli, monkeypatch):
    import api.main as API
    API._MERC_CACHE.clear()
    serie = [{"t": "2026-11-18", "o": 9.0, "h": 10.0, "l": 9.0, "c": 9.5, "v": 1}, {"t": "2026-11-19", "o": 9.5, "h": 10.0, "l": 9.0, "c": 10.0, "v": 2}]
    monkeypatch.setattr(MA, "historico", lambda tk, p="1a": serie)
    m = cli.get("/mercado").json()
    assert m["fiis"][0]["ticker"] == "MXRF11" and m["etfs"] and "tesouro" not in {t["id"] for t in m["tipos"]}
    assert any(i["ticker"] == "HGLG11" for i in cli.get("/mercado/busca", params={"texto": "logística"}).json()["itens"])
    f = cli.get("/mercado/fundo/mxrf11").json()
    assert f["preco"] == 10.0 and f["tipo"] == "fii"
    assert cli.get("/mercado/fundo/mxrf11/historico", params={"periodo": "1d"}).json()["variacao"] == pytest.approx(100 / 9)
    assert cli.get("/mercado/fundo/ZZZZ11").status_code == 404



def test_cripto_do_mercado_vira_ativo_da_carteira():
    import api.main as API
    import ativos_jogo as A
    for _, _, simbolo in MA.CRIPTOS:                     # o botão "Simular compra" manda só o símbolo
        assert A.classe(API._id_ativo(simbolo)) == "cripto"
    assert API._id_ativo("petr4 ") == "PETR4" and API._id_ativo("CRIPTO:BTC") == "CRIPTO:BTC"
    for tk in MA.FUNDOS:
        assert A.valido(API._id_ativo(tk))
