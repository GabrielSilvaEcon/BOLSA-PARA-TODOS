import passe_batalha as P
from test_api import cli  # noqa: F401


def test_pontos_contam_uma_vez_e_sobem_nivel():
    d = P.vazio("2026-12")
    assert P.somar(d, "a", "vitoria") == 10 and P.somar(d, "a", "vitoria") == 0
    P.somar(d, "b", "vitoria"); P.somar(d, "c", "vitoria")
    assert P.nivel(d["pts"]) == 1


def test_temporada_nova_zera():
    d = P.vazio("2026-11"); d["pts"] = 99; d["premium"] = True
    assert P.sanear(d, "2026-12") == P.vazio("2026-12")


def test_resgate_regras():
    d = P.vazio("2026-12"); d["pts"] = 2 * P.PONTOS_NIVEL
    assert P.pode_resgatar(d, 2, "g")[0] and not P.pode_resgatar(d, 3, "g")[0]
    assert not P.pode_resgatar(d, 1, "p")[0]
    d["premium"] = True
    assert P.pode_resgatar(d, 1, "p")[0]
    d["resg"].append("p1")
    assert not P.pode_resgatar(d, 1, "p")[0]


def test_todos_os_premios_existem():
    import loja_catalogo as LC
    ids = {i["id"] for i in LC.TODOS}
    for n in range(1, P.NIVEIS + 1):
        for t in "gp":
            pr = P.premio(n, t)
            assert pr["tipo"] in ("ts", "item", "avatar", "fragmentos", "tc")
            if pr["tipo"] == "item":
                assert pr["id"] in ids
    assert len(P.tela(P.vazio("x"))["linhas"]) == P.NIVEIS


def test_api_passe_premium_e_resgate(cli):
    import passe_batalha as P
    import tickercoins as TC
    import banco
    from test_api import EU
    t = cli.get("/passe").json()
    assert t["nivel"] == 0 and not t["premium"] and len(t["linhas"]) == P.NIVEIS
    assert cli.post("/passe/resgatar", json={"nivel": 1, "trilha": "g"}).status_code == 400
    d = P.sanear(None, t["temp"]); d["pts"] = 2 * P.PONTOS_NIVEL
    banco.sis_estado_gravar(EU, "passe_batalha", d)
    r = cli.post("/passe/resgatar", json={"nivel": 2, "trilha": "g"}).json()
    assert r["tipo"] == "ts" and r["valor"] == 200
    assert cli.post("/passe/resgatar", json={"nivel": 2, "trilha": "g"}).status_code == 400   # não pega duas vezes
    assert cli.post("/passe/resgatar", json={"nivel": 1, "trilha": "p"}).status_code == 400   # premium travado


def test_premium_sem_ts_e_tc_limitado():
    ps = [P.premio(n, "p") for n in range(1, P.NIVEIS + 1)]
    assert all(p["tipo"] != "ts" for p in ps)
    assert sum(p["valor"] for p in ps if p["tipo"] == "tc") < P.PRECO_PREMIUM_TC
