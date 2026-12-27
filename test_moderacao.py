"""Moderação central: fila única, punições, contestação e o que a conta suspensa ainda pode fazer."""
from datetime import datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

import admin_jogo as AJ
import api.main as API
import banco
import clan_servico as S
import clan_social as K
import filtro_texto as FT
import mensagens as M
import moderacao as MO
from test_clan_api import como
from test_clan_servico import db, entrar, fundar  # noqa: F401
from test_mensagens import amigos, h

A, B, C, CHEFE = "u00@x", "u01@x", "u02@x", "u09@x"
AGORA = datetime(2026, 12, 27, 15, tzinfo=timezone.utc)
ADM = banco.Ator(id=CHEFE, email=CHEFE, papel="admin")


@pytest.fixture(autouse=True)
def mundo(db):  # noqa: F811
    banco._atualizar("contas", {"id": CHEFE}, {"papel": "admin"})
    for e, u in ((A, "ana"), (B, "bia"), (C, "caio")):
        banco.sis_estado_gravar(e, "perfil_jogador", {"usuario": u})
    yield
    API.app.dependency_overrides.clear()


def recado(de=A, para=B, texto="me passa seu endereço, gatinha", chave="k-1"):
    amigos(de, para)
    return M.enviar(de, h(para), texto, chave, AGORA)["id"]


def test_mensagem_denunciada_chega_com_o_texto_e_a_grave_vem_primeiro():
    b = como(B)
    assert b.post(f"/mensagens/{recado(texto='chato')}/denunciar", json={"motivo": "ofensa"}).status_code == 200
    r = b.post(f"/mensagens/{recado(chave='k-2')}/denunciar", json={"motivo": "menor"})
    assert "adulto de confiança" in r.json()["msg"]
    f = MO.fila(ADM)["denuncias"]
    assert [(d["trecho"], d["grave"], d["origem"], d["pessoas"]) for d in f] == [("me passa seu endereço, gatinha", True, "conversa", 1), ("chato", False, "conversa", 1)]
    assert "u01@x" not in str(f) and "u00@x" not in str(f) and h(B) not in str([{k: v for k, v in d.items() if k != "id"} for d in f])
    mid = recado(chave="k-3")
    assert b.post(f"/mensagens/{mid}/denunciar", json={"motivo": "ofensa"}).json()["msg"].startswith("Denúncia enviada")
    assert b.post(f"/mensagens/{mid}/denunciar", json={"motivo": "ofensa"}).json()["msg"] == "Você já denunciou esta mensagem."
    assert sorted(n["titulo"][:5] for n in banco.notif_listar(ADM, None, False, limite=9)) == ["Denún", "Denún", "GRAVE"]


def test_silencio_vale_em_toda_conversa_e_acaba_sozinho():
    como(B).post(f"/mensagens/{recado()}/denunciar", json={"motivo": "assedio"})
    MO.decidir(ADM, MO.fila(ADM)["denuncias"][0]["id"], "silenciar", AGORA)
    assert not MO.fila(ADM)["denuncias"] and not M.conversa(B, h(A))["itens"]                         # a mensagem saiu do ar
    cid = fundar(A)
    entrar(cid, B)
    for f in (lambda t: M.enviar(A, h(B), "oi", "k-9", t), lambda t: K.enviar_chat(cid, A, "oi", None, t), lambda t: K.publicar(cid, A, "oi", agora=t), lambda t: K.enviar_privada(cid, A, B, "olá", None, t)):
        with pytest.raises((M.ErroMensagem, S.ErroCla), match="bloqueadas até 03/01"):
            f(AGORA + timedelta(days=1))
        f(AGORA + timedelta(days=8))
    assert K.enviar_chat(cid, B, "eu posso", None, AGORA + timedelta(days=1))["id"]


def test_contestar_uma_vez_e_aceitar_devolve_a_voz():
    como(B).post(f"/mensagens/{recado()}/denunciar", json={"motivo": "ofensa"})
    MO.decidir(ADM, MO.fila(ADM)["denuncias"][0]["id"], "silenciar")
    a = como(A)
    p = a.get("/conta/situacao").json()["itens"][0]
    assert (p["punicao"], p["motivo"], p["ativa"], p["contestacao"]) == ("Conversas bloqueadas", "Ofensa", True, "")
    assert a.post("/conta/contestar", json={"id": p["id"], "texto": "oi"}).status_code == 400
    assert a.post("/conta/contestar", json={"id": p["id"], "texto": "Era uma brincadeira entre amigos."}).json()["itens"][0]["contestacao"] == "aberta"
    assert a.post("/conta/contestar", json={"id": p["id"], "texto": "De novo, por favor, leiam."}).status_code == 400
    assert como(B).post("/conta/contestar", json={"id": p["id"], "texto": "Não é minha punição."}).status_code == 400
    r = MO.fila(ADM)["contestacoes"]
    assert r[0]["texto"].startswith("Era uma") and r[0]["nome"] == "ana"
    MO.responder(ADM, r[0]["id"], True, "Tudo certo.")
    p = a.get("/conta/situacao").json()["itens"][0]
    assert (p["ativa"], p["anulada"], p["contestacao"], p["resposta"]) == (False, True, "aceita", "Tudo certo.")
    assert MO.silenciado_ate(A) is None and not MO.fila(ADM)["contestacoes"]
    with pytest.raises(MO.ErroModeracao):
        MO.responder(ADM, r[0]["id"], False)


def test_conta_suspensa_so_ve_o_motivo_contesta_e_volta(monkeypatch):
    como(B).post(f"/mensagens/{recado()}/denunciar", json={"motivo": "golpe"})
    como(B).post("/social/denunciar", json={"h": h(A), "motivo": "nome"})
    d = next(x for x in MO.fila(ADM)["denuncias"] if x["origem"] == "conversa")
    assert como(A).post("/admin/moderacao/denuncia", json={"id": d["id"], "decisao": "suspender"}).status_code == 403
    r = como(CHEFE)
    monkeypatch.setattr(API.contas, "papel_da_conta", lambda c: "admin" if c.get("email") == CHEFE else "usuario")
    assert r.post("/admin/moderacao/denuncia", json={"id": d["id"], "decisao": "suspender"}).json()["denuncias"] == []       # fecha as outras contra a mesma conta
    API.app.dependency_overrides.clear()
    monkeypatch.setattr(API, "_usuario_supabase", lambda tok: {"email": A, "email_confirmed_at": "2026"})
    c, cab = TestClient(API.app), {"Authorization": "Bearer a.b.c"}
    for rota in ("/comeco", "/mensagens", "/clas", "/perfil"):
        x = c.get(rota, headers=cab)
        assert x.status_code == 403 and "suspensa" in x.json()["detail"], rota
    s = c.get("/conta/situacao", headers=cab).json()
    assert s["suspensa"] and s["itens"][0]["punicao"] == "Conta suspensa" and s["itens"][0]["motivo"] == "Golpe, spam ou divulgação"
    assert c.get("/conta/dados", headers=cab).status_code == 200
    assert c.post("/conta/contestar", headers=cab, json={"id": s["itens"][0]["id"], "texto": "Não fui eu, invadiram a conta."}).status_code == 200
    assert r.post("/admin/moderacao/contestacao", json={"id": MO.fila(ADM)["contestacoes"][0]["id"], "aceitar": True}).json()["contestacoes"] == []
    API.app.dependency_overrides.clear()
    assert c.get("/mensagens", headers=cab).status_code == 200
    AJ.definir_status(ADM, A, "suspensa", "")                                                       # pelo painel antigo também dá para contestar
    API._CACHE_AUTH.clear()
    assert [(i["ativa"], i["motivo"]) for i in c.get("/conta/situacao", headers=cab).json()["itens"]].count((True, MO.SEM_MOTIVO)) == 1
    API._CACHE_AUTH.clear()
    banco._atualizar("contas", {"id": A}, {"senha_hash": None})
    monkeypatch.setattr(API, "_apagar_usuario_supabase", lambda tok: True)
    assert c.post("/conta/excluir", headers=cab, json={"confirmacao": "EXCLUIR"}).status_code == 200
    assert not banco._cfg_prefixo(f"pun|{h(A)}|") and not banco.sis_conta_por_email(A)
    API._CACHE_AUTH.clear()


def test_no_cla_a_grave_e_a_contra_o_lider_vao_para_a_administracao():
    cid = fundar(A)
    entrar(cid, B)
    entrar(cid, C)
    ids = [K.enviar_chat(cid, e, t, None, AGORA + timedelta(seconds=60 * i))["id"] for i, (e, t) in enumerate(((B, "bobo"), (B, "vem no privado"), (A, "eu mando aqui")))]
    for m, motivo in zip(ids, ("ofensa", "menor", "ofensa")):
        K.denunciar(cid, C, m, motivo)
    f = MO.fila(ADM)["denuncias"]
    assert sorted((d["trecho"], d["origem"]) for d in f) == [("eu mando aqui", "cla"), ("vem no privado", "cla")]
    assert {d["trecho"]: d["motivo"] for d in K.denuncias(cid, A)} == {"bobo": "Ofensa", "vem no privado": "Conversa imprópria com menor de idade"}
    MO.decidir(ADM, f[0]["id"], "advertir")
    assert [d["trecho"] for d in K.denuncias(cid, A)] == ["bobo"]
    assert [m["removida"] for m in K.ler_chat(cid, C)["itens"]] == [False, True, False]
    K.denunciar(cid, C, K.enviar_chat(cid, B, "outra", None, AGORA + timedelta(hours=1))["id"], "ofensa grave")          # app antigo manda o texto
    MO.decidir(ADM, MO.fila(ADM)["denuncias"][0]["id"], "ok")
    assert not MO.fila(ADM)["denuncias"]
    with pytest.raises(MO.ErroModeracao):
        MO.decidir(ADM, f[0]["id"], "ok")


def test_filtro_nas_conversas_nos_nomes_e_no_cla():
    amigos(A, B)
    M.enviar(A, h(B), "que merda de stop", "f-1", AGORA)
    assert M.conversa(B, h(A))["itens"][0]["texto"] == "que m**** de stop"
    cid = fundar(A)
    entrar(cid, B)
    for f in (lambda t: M.enviar(A, h(B), t, "f-2", AGORA), lambda t: K.enviar_chat(cid, A, t), lambda t: K.publicar(cid, A, t), lambda t: K.publicar(cid, A, "oi", titulo=t),
              lambda t: K.enviar_privada(cid, A, B, t), lambda t: M.avisar_cla(cid, A, t, "f-3")):
        with pytest.raises((M.ErroMensagem, S.ErroCla), match="Para sua segurança"):
            f("me chama no zap 11987654321")
    with pytest.raises((M.ErroMensagem, S.ErroCla), match="ofensa grave"):
        K.enviar_chat(cid, A, "manda nudes")
    with pytest.raises(S.ErroCla):
        S.criar(C, {"nome": "Clã Merda", "sigla": "CLM"}, "c-1", AGORA)
    with pytest.raises(S.ErroCla, match="lema"):
        S.criar(C, {"nome": "Clã Bom", "sigla": "CLB", "lema": "me chama no zap"}, "c-2", AGORA)
    import perfis as PF
    for f, t in ((PF.validar_nome, "Cuzão"), (PF.validar_usuario, "m3rda"), (PF.validar_bio, "insta: ana")):
        with pytest.raises(PF.ErroPerfil):
            f(t)
    assert FT.recusa("Rompeu a máxima, bora!") is None
