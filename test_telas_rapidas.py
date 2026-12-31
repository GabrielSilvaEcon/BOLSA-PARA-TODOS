"""As telas abrem depressa: conferência de sessão leve, leituras juntas e listas que não consultam uma pessoa de cada vez."""
import threading
import time

import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import paralelo as PAR
from test_social_api import dois  # noqa: F401

JWT = "aaa.bbb.ccc"


# ------------------------------------------------------------------ sessão
@pytest.fixture
def sessao(monkeypatch):
    """Uma pessoa que entrou pelo Supabase há mais de um minuto: o próximo pedido confere a sessão de novo."""
    from test_trader_mesa import banco_isolado
    u = {JWT: {"email": "nova@x.com", "email_confirmed_at": "2026-11-19T10:00:00Z", "user_metadata": {}}}
    viva = {"ok": True}
    monkeypatch.setattr(API, "_usuario_supabase", lambda t: u.get(t))
    monkeypatch.setattr(API.SEN, "sid_do_token", lambda t: "sid1")
    monkeypatch.setattr(API.SEN, "sessao", lambda e, s: viva["ok"])
    API._CACHE_AUTH.clear()
    API._LOGIN_EM.clear()
    with banco_isolado():
        c = TestClient(API.app)
        c.headers["Authorization"] = f"Bearer {JWT}"
        assert c.get("/admin/eu").status_code == 200

        def passou_um_minuto():
            API._CACHE_AUTH[JWT] = (time.time() - API.CACHE_AUTH_S - 1, API._CACHE_AUTH[JWT][1])
        passou_um_minuto()
        yield c, u, viva
    API._CACHE_AUTH.clear()
    API._LOGIN_EM.clear()


def test_a_conferencia_de_cada_minuto_nao_grava_nada(sessao, monkeypatch):
    c, _, _ = sessao
    monkeypatch.setattr(API.contas, "login_google", lambda *a: pytest.fail("refez o login inteiro"))
    antes = banco.sis_conta_por_email("nova@x.com")
    assert c.get("/admin/eu").status_code == 200
    assert banco.sis_conta_por_email("nova@x.com") == antes


def test_token_que_o_supabase_recusou_sai_na_conferencia(sessao):
    c, u, _ = sessao
    u.clear()
    assert c.get("/admin/eu").status_code == 401


def test_aparelho_desconectado_sai_na_conferencia(sessao):
    c, _, viva = sessao
    viva["ok"] = False
    assert c.get("/admin/eu").status_code == 401


def test_conta_suspensa_para_na_conferencia(sessao):
    c, _, _ = sessao
    banco.sis_atualizar_conta(banco.sis_conta_por_email("nova@x.com")["id"], {"status": "suspensa"})
    assert c.get("/loja").status_code in (401, 403)


def test_token_trocado_de_pessoa_nao_herda_a_conta(sessao):
    c, u, _ = sessao
    u[JWT] = {**u[JWT], "email": "outra@x.com"}
    assert c.get("/eu").json()["conta"]["email"] == "outra@x.com"


# ------------------------------------------------------------------ leituras juntas
def test_leituras_dentro_de_leituras_nao_travam():
    def fora(i):
        return sum(r.get() for r in PAR.paralelo({str(k): lambda k=k: (time.sleep(.005), k)[1] for k in range(4)}).values()) + i
    saida = {}

    def pedido(n):
        saida[n] = sum(r.get() for r in PAR.paralelo({str(i): lambda i=i: fora(i) for i in range(6)}).values())
    ts = [threading.Thread(target=pedido, args=(n,), daemon=True) for n in range(12)]
    [t.start() for t in ts]
    [t.join(20) for t in ts]
    assert saida == {n: 6 * 6 + 15 for n in range(12)}


def _idas(monkeypatch, cli, rota):
    """Quantas consultas a rota faz na segunda visita."""
    conta = API.contas.validar_sessao(cli.headers["Authorization"].split()[1])
    n, orig, trava = [0], banco._con, threading.Lock()

    def con(*a, **k):
        with trava:
            n[0] += 1
        return orig(*a, **k)
    with monkeypatch.context() as m:
        m.setattr(API, "_conta_do_token", lambda tok: conta)
        assert cli.get(rota).status_code == 200, rota
        m.setattr(banco, "_con", con)
        assert cli.get(rota).status_code == 200, rota
    return n[0]


@pytest.mark.parametrize("rota,limite", [("/home", 9), ("/comeco", 3), ("/aprender", 3), ("/setups", 4), ("/passe", 6), ("/eventos", 6), ("/conta", 1), ("/mensagens", 10),
                                         ("/social", 8), ("/trade/batalhas", 3), ("/trade/relatorio", 3), ("/trofeus", 4), ("/ranking/clas/tela", 4)])
def test_idas_ao_banco_de_cada_tela(dois, monkeypatch, rota, limite):
    assert _idas(monkeypatch, dois[0], rota) <= limite


def test_guerra_e_trocas_nao_consultam_um_membro_de_cada_vez(dois, monkeypatch):
    ana, bia = dois
    assert ana.post("/clas", json={"nome": "Lobos do Teste", "sigla": "LBT", "lema": "Oi", "descricao": "teste", "publico": True, "chave": "criar-0001"}).status_code == 200
    cid = ana.get("/clas/meu").json()["cla"]["id"]
    rotas = [f"/clas/{cid}/guerra-viva", f"/clas/{cid}/trocas", f"/clas/{cid}"]
    um = [_idas(monkeypatch, ana, r) for r in rotas]
    assert bia.post(f"/clas/{cid}/entrar", json={"chave": "entrar-0001"}).status_code == 200
    assert [_idas(monkeypatch, ana, r) for r in rotas] == um


def test_abrir_a_conversa_marca_a_pagina_inteira_como_lida_de_uma_vez(dois, monkeypatch):
    ana, bia = dois
    ha, hb = banco._h_conta("ana@x.com"), banco._h_conta("bia@x.com")
    assert ana.post("/social/pedir", json={"usuario": "bia_h"}).status_code == 200
    assert bia.post("/social/responder", json={"h": ha, "aceitar": True}).status_code == 200
    for i in range(5):
        assert ana.post("/mensagens/enviar", json={"para": hb, "texto": f"oi {i}", "chave": f"chave-000{i}"}).status_code == 200
    vezes, orig = [], banco._atualizar_n
    monkeypatch.setattr(banco, "_atualizar_n", lambda t, f, c: (vezes.append(t), orig(t, f, c))[1])
    assert len(bia.get(f"/mensagens/conversa/{ha}").json()["itens"]) == 5
    assert vezes.count("msg_mensagens") == 1
    assert all(r["lida_em"] for r in banco._selecionar("msg_mensagens", {"para_h": hb}, ["lida_em"]))
