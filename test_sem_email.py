"""O e-mail de um jogador não chega ao aparelho de outro pelas rotas do clã; o código da conta serve para agir sobre ele."""
import inspect
import json

import api.main as API
import banco
from sem_email import esconder
from test_clan_api import como, corpo, limpar  # noqa: F401
from test_clan_servico import db  # noqa: F401

EU, B, C = "u00@x", "u01@x", "u02@x"


def h(e):
    return banco._h_conta(e)


def test_todas_as_rotas_do_cla_escondem():
    rotas = [r for r in API.app.routes if getattr(r, "path", "").startswith("/clas")]
    assert len(rotas) > 40 and all(hasattr(r.endpoint, "__wrapped__") and "q" in inspect.signature(r.endpoint).parameters for r in rotas)


def test_esconder_so_o_que_e_dos_outros():
    d = {"eu": EU, "de": B, "texto": B, "membros": [{"email": B}, (C, 1)], B: {"n": 2}, "x": None}
    assert esconder(d, EU) == {"eu": EU, "de": h(B), "texto": B, "membros": [{"email": h(B)}, [h(C), 1]], h(B): {"n": 2}, "x": None}


def test_nenhuma_tela_do_cla_mostra_o_email_de_outro(db):
    a, b, c = como(EU), como(B), como(C)
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    for x, k in ((b, "entrada-001"), (c, "entrada-002")):
        assert x.post(f"/clas/{cid}/entrar", json={"chave": k}).status_code == 200
    u = f"/clas/{cid}"
    assert a.post(u + "/cargo", json={"email": h(C), "cargo": "oficial"}).status_code == 200                     # age pelo código
    assert a.post(u + "/chat", json={"texto": "oi", "chave": "m-00000001"}).status_code == 200
    m = b.post(u + "/chat", json={"texto": "olá", "chave": "m-00000002"}).json()
    assert b.post(u + "/privadas", json={"para": h(EU), "texto": "oi líder", "chave": "p-00000001"}).status_code == 200
    assert a.post(u + "/denunciar", json={"mensagem_id": m["id"], "motivo": "ofensa grave"}).status_code == 200
    for quem, eu, outros in ((a, EU, (B, C)), (b, B, (EU, C))):
        for rota in ("/clas/meu", "/clas", u, u + "/historico", u + "/chat", u + "/mural", u + "/moderacao", u + "/trocas", u + "/desafios", u + "/guerra-viva",
                     u + "/solicitacoes", f"{u}/privadas/{h(EU if eu == B else B)}"):
            r = quem.get(rota)
            assert not [o for o in outros if o in r.text], (eu, rota, r.text[:300])
    assert a.get(f"{u}/privadas/{h(B)}").json()["itens"][0]["texto"] == "oi líder"
    membros = json.loads(b.get(u).text)["membros_lista"]
    assert {x["email"] for x in membros} == {h(EU), B, h(C)}                                                      # o próprio continua: é o "sou eu" do app
    assert a.post(u + "/silenciar", json={"email": h(B), "horas": 1, "motivo": "motivo do silêncio"}).status_code == 200
    assert a.post(u + "/expulsar", json={"email": "f" * 24}).status_code == 400
    assert a.post(u + "/expulsar", json={"email": h(B)}).status_code == 200
    assert a.post(u + "/lideranca", json={"email": h(C)}).status_code == 200
