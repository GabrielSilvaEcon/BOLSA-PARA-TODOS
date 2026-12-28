"""Proteção dos 16 aos 17 anos e Área do Responsável (protecao.py e as rotas que ela guarda)."""
import pytest

import api.main as API
import banco
import mensagens as M
import protecao as PT
from test_api import cli  # noqa: F401
from test_social_api import dois  # noqa: F401
from test_clan_servico import T0, db, entrar, fundar  # noqa: F401
import clan_servico as S
import clan_social as K

ADULTO = {"maior": True, "em": "2026-01-01"}
JOVEM = {"maior": False, "adulto_em": "2999-01-01", "pode": True}
PIN = "4821"
TUDO = {"amigos": True, "conversas": True, "cla": True, "compras": True}


def idade(email, doc):
    banco.sis_estado_gravar(email, "idade", doc)
    PT.esquecer(email)


def libera(email, **lib):
    d = banco.sis_estado_ler(email, PT.CH) or {}
    banco.sis_estado_gravar(email, PT.CH, {**d, "lib": lib})


def amigos(a, b):
    for x, y in ((a, b), (b, a)):
        banco.cfg_gravar(f"amz|{banco._h_conta(x)}|{banco._h_conta(y)}", {"estado": "amigos", "em": "2026-03-01"})


# ------------------------------------------------------------------ amizade, busca e perfil
def test_jovem_nao_e_achado_nem_recebe_pedido_ate_o_responsavel_liberar(dois):  # noqa: F811
    ana, bia = dois[:2]
    idade("ana@x.com", ADULTO), idade("bia@x.com", JOVEM)
    assert ana.get("/social/buscar?texto=bia").json()["itens"] == []
    assert ana.post("/social/pedir", json={"usuario": "bia_h"}).status_code == 400
    assert bia.get("/social/buscar?texto=ana").status_code == 403
    assert "responsável" in bia.post("/social/pedir", json={"usuario": "ana_h"}).json()["detail"]
    h = banco._h_conta("bia@x.com")
    p = ana.get(f"/social/perfil/{h}").json()
    assert p["restrito"] is True and not p.get("bio") and not p.get("historico")
    libera("bia@x.com", amigos=True)
    assert bia.post("/social/pedir", json={"usuario": "ana_h"}).json()["resultado"] == "enviado"
    assert ana.post("/social/responder", json={"h": h, "aceitar": True}).status_code == 200
    assert [i["usuario"] for i in ana.get("/social/buscar?texto=bia").json()["itens"]] == ["bia_h"]


def test_quem_nao_respondeu_a_idade_tambem_e_protegido(dois):  # noqa: F811
    ana, _ = dois[:2]
    assert ana.get("/responsavel").json()["protegido"] is True
    assert ana.get("/social/buscar?texto=bia").status_code == 403


def test_busca_nao_devolve_email(dois):  # noqa: F811
    ana, _ = dois[:2]
    idade("ana@x.com", ADULTO), idade("bia@x.com", ADULTO)
    r = ana.get("/social/buscar?texto=bia")
    assert r.json()["itens"] and "@x.com" not in r.text


# ------------------------------------------------------------------ conversas com amigos
def test_conversa_com_jovem_so_com_liberacao(dois):  # noqa: F811
    a, b = "ana@x.com", "bia@x.com"
    idade(a, ADULTO), idade(b, JOVEM), amigos(a, b)
    hb, ha = banco._h_conta(b), banco._h_conta(a)
    with pytest.raises(M.ErroMensagem, match="não recebe mensagens"):
        M.enviar(a, hb, "oi", "k1")
    for f in (lambda: M.enviar(b, ha, "oi", "k2"), lambda: M.conversa(b, ha)):
        with pytest.raises(M.ErroMensagem, match="responsável"):
            f()
    assert M.caixa(b) == {"conversas": [], "avisos": []} and M.nao_lidas(b) == 0
    libera(b, conversas=True)
    assert M.enviar(a, hb, "oi", "k3")["id"] and M.enviar(b, ha, "oi", "k4")["id"]
    assert len(M.conversa(b, ha)["itens"]) == 2 and M.nao_lidas(a) == 1
    libera(b)                                               # o responsável desligou: some na hora
    assert M.nao_lidas(b) == 0 and M.caixa(b)["conversas"] == []


# ------------------------------------------------------------------ clã
def _cla(*emails):
    c = fundar(emails[0])
    for e in emails[1:]:
        entrar(c, e)
    return c


def test_chat_e_mural_do_cla_desligados_para_o_jovem(db):  # noqa: F811
    a, b = "u00@x", "u01@x"
    idade(a, ADULTO), idade(b, JOVEM)
    c = _cla(a, b)
    K.enviar_chat(c, a, "bom dia", "k1", T0)
    K.publicar(c, a, "leiam", chave="m1", agora=T0)
    for f in (lambda: K.ler_chat(c, b), lambda: K.enviar_chat(c, b, "oi", "k2", T0), lambda: K.mural(c, b), lambda: K.ler_privada(c, b, a), lambda: K.enviar_privada(c, b, a, "oi")):
        with pytest.raises(S.ErroCla, match="responsável"):
            f()
    assert K.nao_lidas(c, b) == {"chat": 0, "privadas": {}}
    libera(b, cla=True)
    assert len(K.ler_chat(c, b)["itens"]) == 1 and K.mural(c, b)["itens"]


def test_privada_do_cla_com_jovem_so_entre_amigos_e_com_liberacao(db):  # noqa: F811
    a, b = "u00@x", "u01@x"
    idade(a, ADULTO), idade(b, JOVEM)
    c = _cla(a, b)
    libera(b, cla=True, conversas=True)
    with pytest.raises(S.ErroCla, match="não recebe"):
        K.enviar_privada(c, a, b, "oi", "p1", T0)
    amigos(a, b)
    assert K.enviar_privada(c, a, b, "oi", "p2", T0)["id"]
    libera(b, cla=True)
    with pytest.raises(S.ErroCla, match="não recebe"):
        K.enviar_privada(c, a, b, "oi de novo", "p3", T0)


def test_bloqueio_vale_no_cla(db):  # noqa: F811
    a, b, d = "u00@x", "u01@x", "u02@x"
    for e in (a, b, d):
        idade(e, ADULTO)
    c = _cla(a, b, d)
    assert K.enviar_privada(c, a, b, "oi", "p1", T0)["id"]                       # entre adultos do clã continua sem precisar ser amigo
    banco.cfg_gravar(f"blq|{banco._h_conta(b)}|{banco._h_conta(a)}", {"em": "2026-03-01"})
    for de, para in ((a, b), (b, a)):
        with pytest.raises(S.ErroCla, match="não recebe"):
            K.enviar_privada(c, de, para, "oi 2", None, T0)
    K.enviar_chat(c, a, "do bloqueado", "k1", T0), K.enviar_chat(c, d, "do outro", "k2", T0)
    assert [m["texto"] for m in K.ler_chat(c, b)["itens"]] == ["do outro"]
    assert len(K.ler_chat(c, d)["itens"]) == 2


# ------------------------------------------------------------------ Área do Responsável
def test_pin_libera_e_limita(cli):  # noqa: F811
    e = cli.get("/conta").json()["email"]
    assert cli.post("/responsavel/criar", json={"pin": PIN}).status_code == 400                                   # ainda não respondeu a idade
    idade(e, JOVEM)
    assert cli.get("/responsavel").json() == {"protegido": True, "supervisao": False, "lib": {k: False for k in TUDO}, "limite_min": 0, "hoje_min": 0, "acabou": False}
    for ruim in ("12", "1234", "7777", "abcd", "1234567"):
        assert cli.post("/responsavel/criar", json={"pin": ruim}).status_code == 400, ruim
    assert cli.post("/responsavel/criar", json={"pin": PIN}).status_code == 200
    assert PIN not in str(banco.sis_estado_ler(e, PT.CH))
    assert cli.post("/responsavel/criar", json={"pin": "9182"}).status_code == 400                                # quem não sabe o PIN não troca
    assert cli.post("/responsavel/salvar", json={"pin": "0000", "lib": TUDO, "limite_min": 0}).status_code == 400
    p = cli.post("/responsavel/salvar", json={"pin": PIN, "lib": {"amigos": True, "invento": True}, "limite_min": 60}).json()
    assert p["lib"] == {"amigos": True, "conversas": False, "cla": False, "compras": False} and p["limite_min"] == 60 and len(p["uso"]) == 7
    assert cli.post("/responsavel/salvar", json={"pin": PIN, "lib": {}, "limite_min": 7}).status_code == 400
    assert cli.get("/responsavel").json()["supervisao"] is True
    assert cli.post("/responsavel/pin", json={"pin": PIN, "novo": "9182"}).status_code == 200
    assert cli.post("/responsavel/entrar", json={"pin": PIN}).status_code == 400 and cli.post("/responsavel/entrar", json={"pin": "9182"}).status_code == 200


def test_cinco_erros_travam_por_15_minutos(cli):  # noqa: F811
    e = cli.get("/conta").json()["email"]
    idade(e, JOVEM)
    PT.criar(e, PIN)
    for i in range(5):
        with pytest.raises(PT.ErroProtecao, match="Espere" if i == 4 else "errado"):
            PT._conferir(e, "0000", 1000.0)
    with pytest.raises(PT.ErroProtecao, match="Espere"):
        PT._conferir(e, PIN, 1000.0 + PT.TRAVA_S - 1)
    assert PT._conferir(e, PIN, 1000.0 + PT.TRAVA_S + 1)


def test_tempo_contado_no_servidor_e_limite_nao_deixa_comecar_partida(cli):  # noqa: F811
    e = cli.get("/conta").json()["email"]
    idade(e, JOVEM)
    PT.criar(e, PIN), PT.salvar(e, PIN, {}, 30)
    for i in range(6):
        PT.bater(e, 1000.0 + i * 300)
    assert PT.bater(e, 1000.0 + 1500 + 7200)["hoje_min"] == 25                  # duas horas com o app fechado não contam
    assert not PT.tempo_acabou(e)
    assert PT.bater(e, 1000.0 + 1500 + 7200 + 300)["acabou"] is True
    for rota, corpo in (("/trade/fila", {}), ("/trade/solo", {})):
        r = cli.post(rota, json=corpo)
        assert (r.status_code, r.json()["detail"]) == (403, PT.MSG_TEMPO)
    PT.salvar(e, PIN, {}, 60)
    assert not PT.tempo_acabou(e)


def test_adulto_nao_tem_tempo_guardado_nem_area(cli):  # noqa: F811
    e = cli.get("/conta").json()["email"]
    idade(e, ADULTO)
    assert cli.get("/responsavel").json() == cli.post("/uso").json() == {"protegido": False}
    assert banco.sis_estado_ler(e, PT.CH_USO) == {} and cli.post("/responsavel/criar", json={"pin": PIN}).status_code == 400


def test_responsavel_ve_com_quem_mas_nao_o_que(dois):  # noqa: F811
    a, b = "ana@x.com", "bia@x.com"
    idade(a, ADULTO), idade(b, JOVEM), amigos(a, b), libera(b, conversas=True)
    M.enviar(a, banco._h_conta(b), "segredo", "k1")
    PT.criar(b, PIN)
    c = PT.painel(b, PIN)["contatos"]
    assert len(c) == 1 and c[0]["adulto"] is True and c[0]["ultima"] and "segredo" not in str(c) and "@x" not in str(c)


def test_administracao_zera_o_pin_e_volta_ao_mais_protegido(cli):  # noqa: F811
    e = cli.get("/conta").json()["email"]
    idade(e, JOVEM)
    PT.criar(e, PIN), PT.salvar(e, PIN, TUDO, 60)
    PT.zerar_pin(e)
    assert cli.get("/responsavel").json() | {"hoje_min": 0} == {"protegido": True, "supervisao": False, "lib": {k: False for k in TUDO}, "limite_min": 60, "hoje_min": 0, "acabou": False}
