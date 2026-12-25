"""Treino Gráfico: níveis, toques, desfecho e a rota (sem rede)."""
import random

import treino_grafico as TG
from test_api import cli  # noqa: F401


def onda(futuro, vol=10.0):
    """Zigue-zague entre 100 e 110 (3 topos) e depois os fechamentos de `futuro`."""
    c = ([101, 103, 105, 107, 109, 107, 105, 103] * 5)[:TG.VISIVEIS] + futuro
    assert len(c) == TG.VISIVEIS + TG.FUTURAS
    v = []
    for i, x in enumerate(c):
        o = c[i - 1] if i else x
        v.append({"o": o, "c": x, "h": max(o, x) + 1, "l": min(o, x) - 1, "v": vol if i < TG.VISIVEIS else vol * 3, "t": str(i)})
    return v


def test_sobe_desce_e_lado():
    e = TG.montar(onda([104, 107, 113] + [116] * 11))
    assert e["desfecho"] == "cima" and e["rompeu_em"] == TG.VISIVEIS + 2 and e["volume_alto"] and not e["voltou"]
    assert len(e["resistencia"]["toques"]) >= 3 and e["resistencia"]["nivel"] > e["suporte"]["nivel"]
    assert "t" not in e["velas"][0]                                       # sem data: não dá para reconhecer o trecho
    assert TG.montar(onda([102, 99, 95] + [92] * 11))["desfecho"] == "baixo"
    assert TG.montar(onda([105] * 14))["desfecho"] == "lado"


def test_falso_rompimento_e_trecho_ruim():
    e = TG.montar(onda([107, 113, 114] + [106] * 11))
    assert e["voltou"] and "falso rompimento" in e["porque"]
    assert TG.montar(onda([107, 113, 100, 92] + [92] * 10)) is None       # rompeu dos dois lados
    reta = [{"o": 100 + i, "c": 101 + i, "h": 101.5 + i, "l": 99.5 + i, "v": 1, "t": ""} for i in range(TG.VISIVEIS + TG.FUTURAS)]
    assert TG.montar(reta) is None                                        # só sobe: não há teto e piso


def test_sorteio_varia_o_desfecho():
    todos = [{"desfecho": "lado"}] * 30 + [{"desfecho": "cima"}] * 3 + [{"desfecho": "baixo"}] * 3
    for s in range(20):
        assert {e["desfecho"] for e in TG.sortear(todos, 5, random.Random(s))} == {"lado", "cima", "baixo"}


def test_rota(cli, monkeypatch):
    import api.main as API
    import cripto_vivo as CV
    API._MERC_CACHE.clear()
    v = onda([104, 107, 113] + [116] * 11) + onda([105] * 14)
    fins = []

    def falso(s, i, n, fim=None):
        fins.append(fim)
        return [[86400000 * k, x["o"], x["h"], x["l"], x["c"], x["v"], 0] for k, x in enumerate(v)]
    monkeypatch.setattr(CV, "_buscar_binance", falso)
    g = cli.get("/treino/grafico").json()["graficos"]
    assert len(g) == 5 and all(len(x["velas"]) == 48 and x["corte"] == 34 for x in g)
    import time
    assert max(fins) <= (time.time() - 89 * 86400) * 1000                 # só trecho antigo
    API._MERC_CACHE.clear()
    monkeypatch.setattr(CV, "_buscar_binance", lambda *a, **k: [])
    assert cli.get("/treino/grafico").status_code == 424


def test_rota_do_ativo_escolhido(cli, monkeypatch):
    import api.main as API
    import cripto_vivo as CV
    import dados as DA
    trecho = onda([104, 107, 113] + [116] * 11) + onda([105] * 14)
    linhas = [[86400000 * k, x["o"], x["h"], x["l"], x["c"], x["v"], 0] for k, x in enumerate(trecho * 6)]
    API._MERC_CACHE.clear()
    monkeypatch.setattr(CV, "_buscar_binance", lambda *a, **k: linhas)
    g = cli.get("/treino/grafico?ativo=cripto/bitcoin").json()["graficos"]
    assert len(g) == 5 and all(len(x["velas"]) == 48 and x["quando"] for x in g)
    # ações: 10 anos, sem juntar velas, e nada dos últimos 90 dias
    import time
    ini, pedidos = int(time.time()) - 700 * 86400, []

    def chart(tk, periodo, intervalo, eventos=""):
        pedidos.append((tk, periodo, intervalo))
        v = trecho * 8
        q = {n: [x[k] for x in v[:700]] for n, k in (("open", "o"), ("high", "h"), ("low", "l"), ("close", "c"), ("volume", "v"))}
        return {"timestamp": [ini + 86400 * i for i in range(len(v[:700]))], "indicators": {"quote": [q]}}, None
    monkeypatch.setattr(DA, "_chart_yahoo", chart)
    g = cli.get("/treino/grafico?ativo=acao/PETR4").json()["graficos"]
    assert len(g) == 5 and pedidos == [("PETR4", "10y", "1d")]
    assert max(x["quando"] for x in g) < time.strftime("%Y-%m-%d", time.gmtime(time.time() - 90 * 86400))
    cli.get("/treino/grafico?ativo=acao/PETR4")
    assert len(pedidos) == 1                                              # guardado por um dia
    assert cli.get("/treino/grafico?ativo=acao/NAOEXISTE").status_code == 404 and cli.get("/treino/grafico?ativo=x").status_code == 404
    monkeypatch.setattr(DA, "_chart_yahoo", lambda *a, **k: (None, "erro"))
    assert cli.get("/treino/grafico?ativo=acao/VALE3").status_code == 424
    API._MERC_CACHE.clear()
