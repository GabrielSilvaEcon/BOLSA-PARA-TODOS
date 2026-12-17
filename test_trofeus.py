"""Troféus, divisões e temporadas (trofeus.py) e a central de rankings (/trofeus e /ranking/*/tela)."""
import trofeus as TF
from test_social_api import dois  # noqa: F401  (duas contas)


def test_degrau_vitoria_sobe_derrota_desce_empate_nao_muda():
    assert TF.delta(0, 0, 1) == 1 and TF.delta(7, 999, 1) == 1 and TF.delta(7, 0, 0.5) == 0
    assert TF.delta(7, 0, 0) == -1 and TF.delta(0, 0, 0) == 0                 # nunca abaixo do degrau 1
    assert TF.delta(TF.TOPO, 0, 1) == 0                                        # no topo da Lenda não passa
    assert TF.placar_por_posicao(1, 4) == 1 and TF.placar_por_posicao(4, 4) == 0


def test_degrau_de_ouro_nao_desce_de_liga():
    assert TF.eh_ouro(4) and TF.eh_ouro(9) and not TF.eh_ouro(3) and not TF.eh_ouro(10)
    assert TF.piso(3) == 0 and TF.piso(4) == 4 and TF.piso(8) == 4 and TF.piso(9) == 9 and TF.piso(10) == 9 and TF.piso(14) == 14
    assert TF.delta(4, 0, 0) == 0 and TF.delta(5, 0, 0) == -1 and TF.delta(9, 0, 0) == 0
    assert TF.delta(10, 0, 0) == -1 and TF.delta(9, 0, 0) == 0                  # degrau 1 da Prata desce até o ouro da Bronze e para lá


def test_ligas_e_registro_sem_repetir():
    assert TF.divisao(0)["nome"] == "Bronze" and TF.divisao(0)["degrau"] == 1 and TF.divisao(25)["nome"] == "Ouro" and TF.divisao(25)["degrau"] == 6
    assert TF.divisao(30)["nome"] == "Platina" and TF.divisao(9999)["prox"] is None and TF.divisao(4)["ouro"]
    d = TF.vazio("2026-11")
    d, x = TF.registrar(d, "ticker", "p1", 0, 1)
    assert x == 1 and d["ticker"]["t"] == 1
    d, x = TF.registrar(d, "ticker", "p1", 0, 1)
    assert x is None and d["ticker"]["t"] == 1
    d, x = TF.registrar(d, "ticker", "p2", 0, 0)
    assert d["ticker"]["t"] == 0 and d["ticker"]["max"] == 1


def test_virada_de_temporada_todos_voltam_ao_degrau_1():
    d = {"temp": "2026-10", "trade": {"t": 35, "max": 38}, "ticker": {"t": 4, "max": 6}, "ids": [], "premios": {}}
    n, fim = TF.sanear(d, "2026-11")
    assert n["temp"] == "2026-11" and n["trade"]["t"] == 0 and n["ticker"]["t"] == 0 and n["trade"]["max"] == 0
    assert fim["premio"] == 80 and fim["jogos"]["trade"]["divisao"] == "Platina"
    assert TF.sanear(n, "2026-11")[1] is None


def test_partida_online_da_trofeus_e_ranking(dois):
    ana, bia = dois
    ana.post("/social/pedir", json={"usuario": "bia_h"})
    h_ana = bia.get("/social").json()["recebidos"][0]["h"]
    bia.post("/social/responder", json={"h": h_ana, "aceitar": True})
    h_bia = ana.get("/social").json()["amigos"][0]["h"]
    pid = ana.post("/social/desafiar", json={"h": h_bia, "jogo": "ticker"}).json()["id"]
    bia.post("/social/convite/entrar", json={"h": h_ana})
    assert bia.post(f"/ticker/online/{pid}/sair").status_code == 200      # bia desiste: vitória da ana
    v = ana.get(f"/ticker/online/{pid}").json()
    assert v["encerrada"] and v["trofeus"]["delta"] > 0
    bia.get(f"/ticker/online/{pid}")
    t = ana.get("/trofeus").json()
    assert t["jogos"]["ticker"]["t"] > 0 and t["jogos"]["ticker"]["divisao"]["nome"] == "Bronze" and len(t["divisoes"]) == 6
    rk = ana.get("/ranking/ticker/tela").json()
    assert any(l["eu"] and l["valor"] > 0 for l in rk["linhas"]) and rk["unidade"] == "degraus"
    assert [x["nome"] for x in ana.get("/ranking/ticker/tela", params={"filtro": "amigos"}).json()["linhas"]] == ["ANA_H", "BIA_H"]
    assert bia.get("/trofeus").json()["jogos"]["ticker"]["t"] == 0
    c = ana.get("/ranking/carteira/tela", params={"periodo": "mes"})
    assert c.status_code == 200 and c.json()["jogo"] == "carteira"


def test_ultimos_resultados_online_ficam_guardados():
    import trofeus as TF
    doc = TF.vazio("2026-12")
    for k, (meus, placar) in enumerate([(0, 1.0), (0, 0.0), (0, 1.0)]):
        doc, _ = TF.registrar(doc, "trade", f"p{k}", meus, placar)
    rec = doc["trade"]["rec"]
    assert len(rec) == 3 and rec[0] > 0 and rec[1] <= 0
    doc2, _ = TF.sanear(doc, "2026-12")
    assert doc2["trade"]["rec"] == rec
    for k in range(20):
        doc, _ = TF.registrar(doc, "trade", f"q{k}", 0, 1.0)
    assert len(doc["trade"]["rec"]) == TF.ULTIMOS_MAX
