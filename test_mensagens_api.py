"""Rotas de Mensagens: login obrigatório, só amigos, aviso só do líder, contagem no /eu, e nenhum e-mail nas respostas."""
import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import clan_servico as S
from test_clan_api import como
from test_clan_servico import T0, db, entrar, fundar  # noqa: F401
from test_mensagens import amigos, h

A, B, C = "u00@x", "u01@x", "u02@x"


@pytest.fixture(autouse=True)
def limpar():
    yield
    API.app.dependency_overrides.clear()


def test_sem_login_401():
    c = TestClient(API.app)
    assert c.get("/mensagens").status_code == 401
    assert c.post("/mensagens/enviar", json={"para": "x", "texto": "oi", "chave": "k1"}).status_code == 401


def test_fluxo_amigos_envia_le_e_responde(db):
    amigos(A, B)
    for e, u in ((A, "ana"), (B, "bia")):
        banco.sis_estado_gravar(e, "perfil_jogador", {"usuario": u})
    a, b = como(A), como(B)
    r = a.post("/mensagens/enviar", json={"para": h(B), "texto": "bora jogar?", "chave": "msg-0001"})
    assert r.status_code == 200, r.text
    cx = b.get("/mensagens").json()
    assert cx["conversas"][0]["com_h"] == h(A) and cx["conversas"][0]["nao_lidas"] == 1 and "sistema" in cx
    assert "@" not in str(cx["conversas"]) and "@" not in str(cx["avisos"]) and cx["conversas"][0]["nome"] == "ana"
    conv = b.get(f"/mensagens/conversa/{h(A)}").json()
    assert [m["texto"] for m in conv["itens"]] == ["bora jogar?"]
    assert b.post("/mensagens/enviar", json={"para": h(A), "texto": "bora!", "chave": "msg-0002"}).status_code == 200
    assert [m["texto"] for m in a.get(f"/mensagens/conversa/{h(B)}").json()["itens"]] == ["bora jogar?", "bora!"]
    mid = conv["itens"][0]["id"]
    r = b.post(f"/mensagens/{mid}/denunciar", json={"motivo": "golpe", "texto": "chato"}); assert r.status_code == 200, r.text
    assert a.post(f"/mensagens/{mid}/denunciar", json={"motivo": "golpe", "texto": ""}).status_code == 400   # só quem recebeu denuncia


def test_nao_amigo_400(db):
    r = como(A).post("/mensagens/enviar", json={"para": h(C), "texto": "oi", "chave": "msg-0003"})
    assert r.status_code == 400 and "amigos" in r.json()["detail"]


def test_aviso_lider_200_oficial_400(db):
    cid = fundar(A)
    entrar(cid, B)
    S.definir_cargo(cid, A, B, "oficial", T0)
    assert como(B).post(f"/clas/{cid}/aviso", json={"texto": "oi", "chave": "av-0001"}).status_code == 400
    assert como(A).post(f"/clas/{cid}/aviso", json={"texto": "Guerra sábado", "chave": "av-0002"}).status_code == 200
    b = como(B)
    assert [x["texto"] for x in b.get("/mensagens").json()["avisos"]] == ["Guerra sábado"]
    assert b.post("/mensagens/avisos/vistos").status_code == 200
    assert not b.get("/mensagens").json()["avisos"][0]["novo"]


def test_contagem_em_rota_propria(db, monkeypatch):
    import mensagens as M
    a = como(A)
    monkeypatch.setattr(M, "nao_lidas", lambda e: 4)
    assert a.get("/mensagens/contagem").json() == {"n": 4}
    monkeypatch.setattr(M, "nao_lidas", lambda e: (_ for _ in ()).throw(RuntimeError("banco fora")))   # ex.: migração 007 ainda não aplicada
    assert a.get("/mensagens/contagem").json() == {"n": None}
    assert "mensagens" not in a.get("/eu").json()          # o /eu continua leve (meta de consultas ao banco)
