import conquistas_batalha as CB
from test_api import cli  # noqa: F401


def test_contagem_medalhas_e_missoes():
    d = CB.sanear(None, "2026-12-18")
    for i, r in enumerate(["vitoria", "vitoria", "vitoria", "derrota", "vitoria"]):
        assert CB.registrar(d, f"p{i}", r, 1, "2026-12-18")
    assert not CB.registrar(d, "p0", "vitoria", 1, "2026-12-18")
    c = d["cont"]
    assert (c["partidas"], c["vitorias"], c["melhor_seq"], c["seq"], c["dias"], c["liga_max"]) == (5, 4, 3, 1, 1, 1)
    assert CB.pode_resgatar(d, "sequencia", "bronze")[0] and not CB.pode_resgatar(d, "sequencia", "prata")[0]
    assert CB.missao_ok(d, "jogar3")[0] and CB.missao_ok(d, "vencer2")[0]
    d2 = CB.sanear(d, "2026-12-19")
    assert d2["dia"]["partidas"] == 0 and d2["cont"]["partidas"] == 5


def test_vitrine_so_medalhas_alcancadas():
    d = CB.sanear(None, "x")
    d["cont"]["vitorias"] = 10
    assert CB.definir_vitrine(d, ["vitorias", "partidas", "hack", "vitorias"]) == ["vitorias"]
    assert CB.vitrine_publica(d)[0]["nivel"] == "bronze"
    assert len(CB.tela(d)["medalhas"]) == len(CB.MEDALHAS)


def test_api_resgates(cli):
    import banco
    import passe_batalha as PS
    from test_api import EU
    import api.main as M
    d = CB.sanear(None, M._cb_hoje())
    for i in range(3):
        CB.registrar(d, f"x{i}", "vitoria", 0, M._cb_hoje())
    banco.sis_estado_gravar(EU, "conquistas_batalha", d)
    t = cli.get("/batalha/conquistas").json()
    assert t["recordes"]["melhor_seq"] == 3
    r = cli.post("/batalha/conquistas/resgatar", json={"id": "sequencia", "nivel": "bronze"}).json()
    assert r["tipo"] == "ts" and r["valor"] == 300
    assert cli.post("/batalha/conquistas/resgatar", json={"id": "sequencia", "nivel": "bronze"}).status_code == 400
    antes = PS.sanear(banco.sis_estado_ler(EU, "passe_batalha"), M._temporada())["pts"]
    assert cli.post("/batalha/missoes/resgatar", json={"id": "jogar3"}).json()["pts"] == 15
    assert banco.sis_estado_ler(EU, "passe_batalha")["pts"] == antes + 15
    assert cli.post("/batalha/missoes/resgatar", json={"id": "jogar3"}).status_code == 400
    assert cli.post("/batalha/vitrine", json={"ids": ["sequencia", "liga"]}).json()["vitrine"] == ["sequencia"]
    assert cli.get("/perfil").json().get("vitrine", [{}])[0]["id"] == "sequencia"
