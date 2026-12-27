"""Excluir conta: sai tudo o que é da pessoa, também do clã, das conversas e das moedas, e o clã continua com outro líder."""
import sqlite3

import banco
import clan_servico as S
import clan_social as CS
import contas
import mensagens
from test_clan_servico import cargos, db, entrar, fundar  # noqa: F401


def _sobras(email: str) -> dict:
    """Onde o e-mail ou o código da conta ainda aparece, em qualquer tabela do banco."""
    h, achou = banco._h_conta(email), {}
    with sqlite3.connect(banco._caminho_sqlite) as c:
        for (t,) in c.execute("select name from sqlite_master where type = 'table'").fetchall():
            for linha in c.execute(f'select * from "{t}"'):
                if any(email in str(x) or h in str(x) for x in linha):
                    achou[t] = achou.get(t, 0) + 1
    achou.pop("auditoria", None)                         # fica só o código interno (aqui ele é igual ao e-mail)
    return achou


def _excluir(email: str) -> contas.Res:
    ator = banco.Ator(id=email, email=email)
    return contas.excluir_conta(ator, confirmacao="EXCLUIR")


def _vida_no_cla(eu: str, outro: str, terceiro: str) -> str:
    """`eu` funda um clã e deixa rastro em tudo: bate-papo, conversa, aviso, denúncia, silêncio, convite, cargo e moedas."""
    cid = fundar(eu)
    entrar(cid, outro)
    entrar(cid, terceiro)
    S.definir_cargo(cid, eu, terceiro, "oficial")
    CS.enviar_chat(cid, eu, "oi do líder", "c1")
    m = CS.enviar_chat(cid, outro, "oi do membro", "c2")
    CS.enviar_privada(cid, eu, outro, "só para você", "p1")
    CS.publicar(cid, eu, "aviso do líder", "Aviso", chave="a1")
    CS.denunciar(cid, eu, m["id"], "motivo da denúncia")
    CS.silenciar(cid, eu, outro, 1, "motivo do silêncio")
    S.convidar(cid, eu, "u09@x")
    h, ho = banco._h_conta(eu), banco._h_conta(outro)
    for a, b in ((h, ho), (ho, h)):
        banco.cfg_gravar(f"amz|{a}|{b}", {"estado": "amigos", "em": "2026-01-01"})
    banco.cfg_gravar(f"cdf|{cid}|{h}", {"id": "d1", "de": eu, "em": 1})
    banco.cfg_gravar(f"resgate|CUPOM|{h}", {"quando": "2026-01-01"})
    mensagens.enviar(eu, ho, "mensagem de amigo", "m1")
    banco._inserir("tc_livro", {"id": "l1", "conta_id": eu, "seq": 1, "delta": 100, "saldo_apos": 100, "tipo": "credito", "chave": "ini:" + eu, "criado_em": "2026-01-01"})
    return cid


def test_lider_exclui_a_conta_e_nada_dele_fica(db):
    cid = _vida_no_cla("u00@x", "u01@x", "u02@x")
    r = _excluir("u00@x")
    assert r.ok, r.msg
    assert _sobras("u00@x") == {"config_sistema": 1}                     # só o código do cupom usado, sem nome nem e-mail
    assert cargos(cid) == {"u01@x": "membro", "u02@x": "lider"}          # o de maior cargo assume
    c = S.cla(cid)
    assert c["lider"] == "u02@x" and int(c["membros"]) == 2 and c["estado"] == "ativo"
    textos = [m["texto"] for m in banco._selecionar("clan_messages", {"clan_id": cid}, ["texto"])]
    assert textos == ["oi do membro"]                                    # a conversa dos outros continua


def test_membro_comum_exclui_e_o_cla_segue_igual(db):
    cid = _vida_no_cla("u00@x", "u01@x", "u02@x")
    assert _excluir("u01@x").ok
    assert _sobras("u01@x") == {}
    assert cargos(cid) == {"u00@x": "lider", "u02@x": "oficial"} and int(S.cla(cid)["membros"]) == 2


def test_lider_sozinho_leva_o_cla_junto(db):
    cid = fundar("u00@x")
    assert _excluir("u00@x").ok
    assert S.cla(cid) is None and _sobras("u00@x") == {}
    assert fundar("u01@x", "criar-2")                                    # o nome e a sigla ficam livres


def test_quem_ja_saiu_do_cla_tambem_consegue_excluir(db):
    cid = _vida_no_cla("u00@x", "u01@x", "u02@x")
    S.sair(cid, "u01@x")
    assert _excluir("u01@x").ok and _sobras("u01@x") == {}
    assert int(S.cla(cid)["membros"]) == 2


def test_cla_encerrado_nao_prende_a_conta_do_antigo_lider(db):
    cid = fundar("u00@x")
    entrar(cid, "u01@x")
    S.sair(cid, "u01@x")
    S.sair(cid, "u00@x")
    assert _excluir("u00@x").ok and S.cla(cid) is None and _sobras("u00@x") == {}


def test_duelo_continua_para_o_adversario_sem_dizer_quem_era(db):
    a, b = "u00@x", "u01@x"
    d = {"sala": {"criador": b, "ultimo": a, "jogadores": [{"email": a, "nick": "ana"}, {"email": b, "nick": "beto"}]}, "p": {"resultados": {a: 1, b: 2}, "ordem": [a, b]}}
    banco._inserir("tb_partidas", {"id": "p1", "codigo": None, "status": "finalizada", "criador": b, "versao": 3, "criado_em": "x", "atualizado": "x", "finalizada_em": "x", "dados": banco._js(d)})
    for e in (a, b):
        banco._inserir("tb_jogadores", {"id": f"p1|{e}", "partida_id": "p1", "email": e, "entrou_em": "x", "ativo": 0})
    assert _excluir(a).ok
    assert _sobras(a) == {}
    n = banco._de_js(banco._selecionar("tb_partidas", {"id": "p1"}, ["dados"])[0]["dados"])
    quem = n["sala"]["ultimo"]
    assert quem.startswith("conta-excluida-") and n["sala"]["jogadores"] == [{"email": quem, "nick": "Jogador"}, {"email": b, "nick": "beto"}]
    assert n["p"] == {"resultados": {quem: 1, b: 2}, "ordem": [quem, b]}
