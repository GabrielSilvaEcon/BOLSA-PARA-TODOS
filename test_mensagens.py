"""Mensagens: só entre amigos, sem bloqueio, limite de envio, idempotência, conversa paginada, caixa e avisos do clã (só o líder)."""
from datetime import timedelta

import pytest

import banco
import clan_servico as S
import mensagens as M
from test_clan_servico import T0, db, entrar, fundar  # noqa: F401

SEG, HORA = timedelta(seconds=1), timedelta(hours=1)
A, B, C = "u00@x", "u01@x", "u02@x"


def h(e):
    return banco._h_conta(e)


def amigos(x, y):
    banco.cfg_gravar(f"amz|{h(x)}|{h(y)}", {"estado": "amigos", "em": "2026-03-01"})
    banco.cfg_gravar(f"amz|{h(y)}|{h(x)}", {"estado": "amigos", "em": "2026-03-01"})


def bloquear(x, y):
    banco.cfg_gravar(f"blq|{h(x)}|{h(y)}", {"em": "2026-03-01"})


def enviar(de, para, texto="oi", chave=None, quando=T0):
    return M.enviar(de, h(para), texto, chave or f"k-{texto}-{quando.isoformat()}", quando)


# ------------------------------------------------------------------ envio
def test_envia_so_para_amigo(db):
    with pytest.raises(M.ErroMensagem):
        enviar(A, B)
    amigos(A, B)
    assert enviar(A, B)["id"]


def test_bloqueio_impede_nos_dois_sentidos(db):
    amigos(A, B)
    bloquear(B, A)
    with pytest.raises(M.ErroMensagem):
        enviar(A, B)
    with pytest.raises(M.ErroMensagem):
        enviar(B, A)


def test_texto_vazio_e_longo_recusados(db):
    amigos(A, B)
    for t in ("", "   ", "x" * 1001):
        with pytest.raises(M.ErroMensagem):
            enviar(A, B, t)
    assert enviar(A, B, "x" * 1000)["id"]


def test_limite_30_por_hora(db):
    amigos(A, B)
    for i in range(30):
        enviar(A, B, f"m{i}", quando=T0 + i * SEG)
    with pytest.raises(M.ErroMensagem):
        enviar(A, B, "a mais", quando=T0 + 40 * SEG)
    assert enviar(A, B, "depois", quando=T0 + HORA + 40 * SEG)["id"]


def test_mesma_chave_nao_duplica(db):
    amigos(A, B)
    r1 = enviar(A, B, "oi", chave="kkk-1")
    r2 = enviar(A, B, "oi", chave="kkk-1")
    assert r2["replay"] and r2["id"] == r1["id"]
    assert len(M.conversa(B, h(A))["itens"]) == 1


def test_ex_amigo_conversa_legivel_mas_nao_envia(db):
    amigos(A, B)
    enviar(A, B, "antes")
    banco.cfg_gravar(f"amz|{h(A)}|{h(B)}", {"estado": "enviada", "em": "x"})      # desfez a amizade
    with pytest.raises(M.ErroMensagem):
        enviar(A, B, "depois")
    assert [m["texto"] for m in M.conversa(A, h(B))["itens"]] == ["antes"]


# ------------------------------------------------------------------ leitura
def test_conversa_marca_lidas_e_pagina(db):
    amigos(A, B)
    for i in range(35):
        enviar(A, B, f"m{i:02d}", quando=T0 + i * 3 * 60 * SEG)   # a cada 3 min: não bate no limite de 30/h
    assert M.nao_lidas(B) == 35
    p1 = M.conversa(B, h(A))
    assert len(p1["itens"]) == 30 and p1["tem_mais"] and p1["itens"][-1]["texto"] == "m34" and not p1["itens"][-1]["meu"]
    p2 = M.conversa(B, h(A), antes=p1["itens"][0]["em"])
    assert [m["texto"] for m in p2["itens"]] == [f"m{i:02d}" for i in range(5)] and not p2["tem_mais"]
    assert M.nao_lidas(B) == 0                                                   # abrir a conversa marca as recebidas como lidas
    assert M.conversa(A, h(B))["itens"][-1]["meu"]


def test_caixa_agrupa_por_amigo_e_conta_nao_lidas(db):
    amigos(A, B); amigos(A, C)
    enviar(B, A, "oi de B", quando=T0)
    enviar(C, A, "oi de C 1", quando=T0 + SEG)
    enviar(C, A, "oi de C 2", quando=T0 + 2 * SEG)
    cx = M.caixa(A)
    assert [c["com_h"] for c in cx["conversas"]] == [h(C), h(B)]               # mais recente primeiro
    assert cx["conversas"][0]["ultima"] == "oi de C 2" and cx["conversas"][0]["nao_lidas"] == 2
    assert "@" not in str(cx)                                                    # nenhum e-mail sai
    assert not cx["conversas"][0]["minha"]
    enviar(A, B, "minha resposta", quando=T0 + 3 * SEG)
    c = M.caixa(A)["conversas"][0]
    assert c["minha"] and c["ultima"] == "minha resposta" and "personagem" in c      # "Você: ..." e o rosto do amigo


# ------------------------------------------------------------------ avisos do clã
def test_avisar_cla_so_lider(db):
    cid = fundar(A)
    entrar(cid, B); entrar(cid, C)
    S.definir_cargo(cid, A, B, "oficial", T0)
    for quem in (B, C):
        with pytest.raises(M.ErroMensagem):
            M.avisar_cla(cid, quem, "aviso", f"av-{quem}")
    assert M.avisar_cla(cid, A, "Guerra sábado 20h", "av-1")["id"]


def test_avisos_so_do_meu_cla_e_vistos(db):
    cid = fundar(A)
    entrar(cid, B)
    M.avisar_cla(cid, A, "Guerra sábado 20h", "av-1")
    av = M.caixa(B)["avisos"]
    assert [a["texto"] for a in av] == ["Guerra sábado 20h"] and av[0]["novo"]
    assert M.nao_lidas(B) == 1
    M.avisos_vistos(B)
    assert not M.caixa(B)["avisos"][0]["novo"] and M.nao_lidas(B) == 0
    assert M.caixa(C)["avisos"] == []                                            # quem não é do clã não vê
    S.sair(cid, B, T0 + HORA)
    assert M.caixa(B)["avisos"] == [] and M.nao_lidas(B) == 0                    # quem saiu não vê mais


# ------------------------------------------------------------------ arrastar para o lado (dispensar)
def test_dispensar_conversa_some_le_e_volta_com_mensagem_nova(db):
    amigos(A, B)
    enviar(B, A, "oi 1", quando=T0)
    M.dispensar(A, "conversa", h(B), T0 + SEG)
    assert M.caixa(A)["conversas"] == [] and M.nao_lidas(A) == 0                  # some e fica lida
    enviar(B, A, "oi 2", quando=T0 + 2 * SEG)
    (c,) = M.caixa(A)["conversas"]
    assert c["ultima"] == "oi 2" and c["nao_lidas"] == 1                           # mensagem nova: a conversa volta


def test_dispensar_aviso_some_e_nao_conta_no_sino(db):
    cid = fundar(A)
    entrar(cid, B)
    M.avisar_cla(cid, A, "aviso 1", "k1")
    (a,) = M.caixa(B)["avisos"]
    assert M.nao_lidas(B) == 1
    M.dispensar(B, "aviso", str(a["id"]))
    assert M.caixa(B)["avisos"] == [] and M.nao_lidas(B) == 0
    M.avisar_cla(cid, A, "aviso 2", "k2")
    assert [x["texto"] for x in M.caixa(B)["avisos"]] == ["aviso 2"]               # aviso novo aparece


def test_dispensar_tipo_invalido(db):
    with pytest.raises(M.ErroMensagem):
        M.dispensar(A, "outro", "x")
