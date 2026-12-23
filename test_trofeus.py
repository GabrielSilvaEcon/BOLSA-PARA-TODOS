"""Troféus, divisões e temporadas (trofeus.py) e a central de rankings (/trofeus e /ranking/*/tela)."""
import trofeus as TF
from test_social_api import dois  # noqa: F401  (duas contas)


def test_vitoria_da_30_derrota_tira_20_e_o_adversario_mais_forte_ajusta():
    assert TF.delta(500, 500, 1) == 30 and TF.delta(500, 500, 0) == -20 and TF.delta(500, 500, 0.5) == 0
    assert TF.delta(500, 900, 1) == 40 and TF.delta(500, 900, 0) == -10            # mais forte: ganha mais, perde menos
    assert TF.delta(900, 500, 1) == 20 and TF.delta(900, 500, 0) == -30
    assert TF.delta(500, 9999, 1) == 40 and TF.delta(500, 0, 1) == 20                # dentro da faixa
    assert TF.placar_por_posicao(1, 4) == 1 and TF.placar_por_posicao(4, 4) == 0


def test_piso_no_inicio_de_cada_liga():
    assert TF.delta(0, 0, 0) == 0 and TF.delta(10, 10, 0) == -10                       # nunca abaixo de 0
    assert TF.piso(399) == 0 and TF.piso(400) == 400 and TF.piso(1500) == 1000
    assert TF.delta(400, 400, 0) == 0 and TF.delta(410, 410, 0) == -10                # entrou na Prata: não cai mais para o Bronze


def test_ligas_e_registro_sem_repetir():
    assert TF.divisao(0)["nome"] == "Sardinha" and TF.divisao(1240)["nome"] == "Peixe-Espada" and TF.divisao(1240)["falta"] == 560
    assert TF.divisao(1800)["nome"] == "Tubarão" and TF.divisao(99999)["prox"] is None and TF.divisao(99999)["pct"] == 1.0
    assert TF.divisao(200)["pct"] == 0.5
    d = TF.vazio("2026-11")
    d, x = TF.registrar(d, "ticker", "p1", 0, 1)
    assert x == 30 and d["ticker"]["t"] == 30 and d["ticker"]["n"] == 1
    d, x = TF.registrar(d, "ticker", "p1", 0, 1)
    assert x is None and d["ticker"]["t"] == 30
    d, x = TF.registrar(d, "ticker", "p2", 30, 0)
    assert d["ticker"]["t"] == 10 and d["ticker"]["max"] == 30 and d["ticker"]["rec"] == [30, -20]


def test_degraus_antigos_viram_trofeus_equivalentes():
    d = {"temp": "2026-11", "trade": {"t": 25, "max": 27, "rec": [1, -1, 0]}, "ticker": {"t": 0, "max": 0}, "ids": [], "premios": {}}
    n, fim = TF.sanear(d, "2026-11")
    assert fim is None and n["v"] == 2 and n["trade"]["t"] == 1400 and n["trade"]["max"] == 1560      # Ouro degrau 6 = metade do Ouro
    assert TF.divisao(n["trade"]["t"])["nome"] == "Peixe-Espada" and n["trade"]["rec"] == [30, -20, 0]
    assert TF.de_degrau(59) == 4000 + 1080 and TF.de_degrau(0) == 0
    assert TF.sanear(n, "2026-11")[0]["trade"]["t"] == 1400                                             # não converte duas vezes


def test_virada_de_temporada_volta_metade_acima_do_ouro_e_paga_quem_jogou():
    d = {"v": 2, "temp": "2026-10", "trade": {"t": 2000, "max": 2100, "n": 3}, "ticker": {"t": 600, "max": 600, "n": 0}, "ids": [], "premios": {}}
    n, fim = TF.sanear(d, "2026-11")
    assert n["temp"] == "2026-11" and n["trade"]["t"] == 1500 and n["ticker"]["t"] == 600 and n["trade"]["max"] == 1500 and n["trade"]["n"] == 0
    assert fim["premio"] == 80 and fim["jogos"]["trade"]["divisao"] == "Tubarão"
    assert TF.sanear(n, "2026-11")[1] is None
    parado = {"v": 2, "temp": "2026-10", "trade": {"t": 2000, "max": 2000, "n": 0}, "ticker": {"t": 0, "max": 0, "n": 0}, "ids": [], "premios": {}}
    assert TF.sanear(parado, "2026-11")[1] is None                                                      # não jogou: sem prêmio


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
    assert t["jogos"]["ticker"]["t"] > 0 and t["jogos"]["ticker"]["divisao"]["nome"] == "Sardinha" and len(t["divisoes"]) == 6
    rk = ana.get("/ranking/ticker/tela").json()
    assert any(l["eu"] and l["valor"] > 0 for l in rk["linhas"]) and rk["unidade"] == "troféus"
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
