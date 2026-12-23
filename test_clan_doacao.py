"""Doação de fragmentos no clã: pedido (1 a cada 8 h, só de carta que tem), doação de 1 em 1, limite por dia, só entre membros."""
import pytest

import api.main as API
import setups as SU
import setups_dados as SD
from test_clan_api import como, corpo, limpar  # noqa: F401
from test_clan_servico import db  # noqa: F401

AG = "2026-12-17T10:00:00"


def test_regras_puras_do_pedido_e_da_doacao():
    a, b = SU.colecao_vazia(), SU.colecao_vazia()
    with pytest.raises(SU.ErroSetup, match="já tem"):
        SU.pedir(a, "turtle_trading", "c1", "p1", AG)                          # não tem a carta
    p = SU.pedir(a, "martelo", "c1", "p1", AG)
    assert p["max"] == SU.DOACAO_PEDIDO["comum"] and p["rec"] == 0
    with pytest.raises(SU.ErroSetup, match="outro pedido"):
        SU.pedir(a, "martelo", "c1", "p2", "2026-12-17T15:00:00")              # antes de 8 h
    with pytest.raises(SU.ErroSetup, match="não tem cartas repetidas"):
        SU.doar(b, a, "p1", "c1", AG)
    b["frag"]["martelo"] = 3
    r = SU.doar(b, a, "p1", "c1", AG)
    assert r["rec"] == 1 and b["frag"]["martelo"] == 2 and a["frag"]["martelo"] == 1 and b["doados"] == 1 and a["recebidos"] == 1
    with pytest.raises(SU.ErroSetup, match="não existe"):
        SU.doar(b, a, "outro", "c1", AG)
    with pytest.raises(SU.ErroSetup, match="não existe"):
        SU.doar(b, a, "p1", "c2", AG)                                          # pedido de outro clã
    b["doa"] = {"dia": AG[:10], "n": SU.DOACAO_DIA_MAX}
    with pytest.raises(SU.ErroSetup, match="hoje"):
        SU.doar(b, a, "p1", "c1", AG)
    b["doa"] = {"dia": "2026-12-16", "n": SU.DOACAO_DIA_MAX}                   # outro dia: zera
    SU.doar(b, a, "p1", "c1", AG)
    a["pedido"]["rec"] = a["pedido"]["max"]
    with pytest.raises(SU.ErroSetup, match="completado"):
        SU.doar(b, a, "p1", "c1", AG)
    n = SU.normalizar(a)
    assert n["pedido"]["id"] == "p1" and n["recebidos"] == 2 and n["pedido_ult"] == AG
    assert SU.pedir(a, "martelo", "c1", "p3", "2026-12-17T18:01:00")["id"] == "p3"


def test_doacao_deixa_a_carta_pronta_para_evoluir():
    a, b = SU.colecao_vazia(), SU.colecao_vazia()
    SU.pedir(a, "martelo", "c1", "p1", AG)
    a["frag"]["martelo"] = SU.custo_nivel("martelo", 1) - 1
    b["frag"]["martelo"] = 1
    assert SU.doar(b, a, "p1", "c1", AG)["pronta"] is True and SU.nivel(a, "martelo") == 1
    assert SU.evoluir(a, "martelo", AG)["nivel"] == 2


def test_fluxo_pela_api(db):
    a, b, fora = como("u00@x"), como("u01@x"), como("u05@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001", "deposito": 30_000}).status_code == 200
    r = a.post(f"/clas/{cid}/pedidos", json={"setup": "martelo"})
    assert r.status_code == 200, r.text
    ped = r.json()["pedidos"][0]
    assert ped["meu"] and ped["de"] == "u00@x" and ped["max"] == 10
    assert a.post(f"/clas/{cid}/pedidos", json={"setup": "martelo"}).status_code == 400       # 1 a cada 8 h
    assert b.post(f"/clas/{cid}/doar", json={"para": "u00@x", "pedido": ped["id"]}).status_code == 400   # b não tem fragmentos
    doc = SD.ler_para_gravar("u01@x"); doc["frag"]["martelo"] = 4; SD.gravar("u01@x", doc)
    v = b.get(f"/clas/{cid}/pedidos").json()
    assert v["pedidos"][0]["tenho"] == 4 and not v["pedidos"][0]["meu"]
    r = b.post(f"/clas/{cid}/doar", json={"para": "u00@x", "pedido": ped["id"]}).json()
    assert r["doacao"]["rec"] == 1 and r["doados_hoje"] == 1 and r["pedidos"][0]["tenho"] == 3
    assert SD.ler("u00@x")["frag"]["martelo"] == 1
    assert a.post(f"/clas/{cid}/doar", json={"para": "u00@x", "pedido": ped["id"]}).status_code == 400  # não doa para si
    assert fora.get(f"/clas/{cid}/pedidos").status_code == 400
    assert fora.post(f"/clas/{cid}/doar", json={"para": "u00@x", "pedido": ped["id"]}).status_code == 400
