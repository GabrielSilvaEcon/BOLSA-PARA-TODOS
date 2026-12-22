"""Aviso das linhas desenhadas no Gráfico: conta pura e rotas, sem rede."""
import linhas_aviso as LA
import mercado_api as MA
from test_api import cli  # noqa: F401


def v(t, l, h, c):
    return {"t": t, "o": c, "l": l, "h": h, "c": c, "v": 1}


def linha(preco, px, desde="2026-12-22T10:07"):
    return {"tipo": "resistencia", "preco": preco, "desde": desde, "px": px}


def test_toque():
    velas = [v("2026-12-22T10:00", 39, 45, 40.2), v("2026-12-22T10:05", 39.9, 45, 40.5), v("2026-12-22T10:10", 40.4, 41, 40.9), v("2026-12-22T10:15", 40.8, 42.2, 42)]
    assert LA.toque(velas, linha(42, 40)) == "2026-12-22T10:15"          # as velas de antes do desenho (máxima 45) não contam
    assert LA.toque(velas, linha(43, 40)) is None
    assert LA.toque(velas, linha(40.3, 40)) == "2026-12-22T10:07"        # passou pela linha ainda dentro da vela em que foi feita
    # linha feita em cima do preço: só avisa depois que o preço se afasta e volta
    assert LA.toque(velas, linha(40.5, 40.5)) is None
    assert LA.toque(velas + [v("2026-12-22T10:20", 40.1, 42, 40.4)], linha(40.5, 40.5)) == "2026-12-22T10:20"
    # abriu no dia seguinte já do outro lado (salto)
    assert LA.toque(velas + [v("2026-12-23T10:00", 47, 48, 47.5)], linha(45, 40)) == "2026-12-23T10:00"
    assert LA.toque([], linha(42, 40)) is None


def test_guardar_mantem_as_antigas_e_junta_series():
    a = {"caminho": "/mercado/acao/PETR4", "codigo": "PETR4", "moeda": "R$"}
    ls = LA.linhas_validas([{"tipo": "suporte", "preco": 38}, {"tipo": "suporte", "preco": 38}, {"tipo": "tendencia", "preco": 5}, {"tipo": "suporte", "preco": float("nan")}, "x"])
    assert ls == [("suporte", 38.0)]
    d = LA.guardar({}, a, ls, "2026-12-22T10:00", 40)
    d["itens"][0]["linhas"][0]["tocou"] = "x"
    d = LA.guardar(d, a, [("suporte", 38.0), ("resistencia", 42.0)], "2026-12-23T10:00", 41)
    assert [(l["desde"][:10], l.get("tocou")) for l in d["itens"][0]["linhas"]] == [("2026-12-22", "x"), ("2026-12-23", None)]
    assert LA.guardar(d, a, [], "2026-12-23T10:00", 41)["itens"] == []
    j = LA.juntar([v("2026-12-22T10:00", 1, 1, 1)], [v("2026-12-21T10:00", 1, 1, 1), v("2026-12-22T10:00", 1, 1, 1)], [v("2026-12-20", 1, 1, 1), v("2026-12-21", 1, 1, 1)])
    assert [x["t"] for x in j] == ["2026-12-20", "2026-12-21T10:00", "2026-12-22T10:00"]


def test_rotas(cli, monkeypatch):
    import api.main as API
    from datetime import datetime
    API._MERC_CACHE.clear()
    hora = {"n": datetime(2026, 12, 22, 10, 7)}
    velas = [v("2026-12-22T10:00", 39, 41, 40)]
    monkeypatch.setattr(API, "_agora_brt", lambda: hora["n"])
    monkeypatch.setattr(MA, "historico", lambda tk, p="1a": list(velas) if p != "1a" else [v("2026-12-21", 39, 60, 40)])
    monkeypatch.setattr(MA, "historico_cripto", lambda s, p="1a", juntar=True: [v("2026-12-22T10:00", 99, 101, 100)])
    antes = len(cli.get("/alertas").json()["itens"])
    ls = [{"tipo": "resistencia", "preco": 42.0}, {"tipo": "suporte", "preco": 30.0}]
    assert cli.post("/mercado/acao/petr4/linhas", json={"linhas": ls}).json()["vigiando"] == 2
    assert cli.post("/mercado/cripto/bitcoin/linhas", json={"linhas": [{"tipo": "suporte", "preco": 50}]}).json()["vigiando"] == 1
    assert cli.post("/mercado/fundo/HGLG11/linhas", json={"linhas": []}).json()["vigiando"] == 0
    assert cli.post("/mercado/acao/ZZZZ3/linhas", json={"linhas": ls}).status_code == 404
    assert cli.post("/mercado/linhas/conferir").json() == {"novos": []}
    velas.append(v("2026-12-22T14:30", 41, 42.3, 42.1))
    API._MERC_CACHE.clear()
    n = cli.post("/mercado/linhas/conferir").json()["novos"]
    assert n == [{"titulo": "PETR4 chegou na sua resistência", "grafico": {"caminho": "/mercado/acao/PETR4", "codigo": "PETR4", "moeda": "R$"}}]
    assert cli.post("/mercado/linhas/conferir").json() == {"novos": []}       # uma vez só
    cli.post("/mercado/acao/PETR4/linhas", json={"linhas": ls})              # reenviar a mesma linha não avisa de novo
    assert cli.post("/mercado/linhas/conferir").json() == {"novos": []}
    it = cli.get("/alertas").json()["itens"]
    assert len(it) == antes + 1
    a = next(x for x in it if x["ativo"] == "PETR4" and x.get("grafico"))
    assert "R$ 42,00" in a["texto"] and "22/12 às 14:30" in a["texto"] and not a["lida"]
    for ruim in ("compre", "venda", "oportunidade", "vai subir", "vai cair"):
        assert ruim not in (a["titulo"] + a["texto"]).lower()
