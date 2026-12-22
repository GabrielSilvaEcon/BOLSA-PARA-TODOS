"""Correções da auditoria nos Clãs: prazo de presença do novo líder, troca de liderança com falha explícita e ex-membro fora das guerras."""
import sqlite3
from datetime import timedelta

import pytest

import banco
import clan_servico as S
from test_clan_servico import DIA, T0, U, db, entrar, fundar  # noqa: F401


def ultimo_acesso(cid, email):
    return banco._selecionar("clan_members", {"clan_id": cid, "email": email}, ["ultimo_acesso"])[0]["ultimo_acesso"]


def test_novo_lider_ganha_prazo_novo_de_presenca_em_qualquer_troca(db):
    cid = fundar(); entrar(cid, "u01@x")
    banco._atualizar("clan_members", {"clan_id": cid, "email": "u01@x"}, {"ultimo_acesso": "2026-01-01T00:00:00.000Z"})     # sumido há meses
    agora = T0 + 40 * DIA
    S.transferir_lideranca(cid, "u00@x", "u01@x", agora)
    assert ultimo_acesso(cid, "u01@x") == agora.strftime("%Y-%m-%dT%H:%M:%S.000Z")                 # ANTES: continuava "2026-01-01" e a sucessão o depunha logo em seguida


def test_troca_para_quem_nao_e_mais_membro_falha_sem_deixar_o_cla_sem_lider(db):
    cid = fundar(); entrar(cid, "u01@x")
    S.sair(cid, "u01@x", T0 + DIA)
    with pytest.raises(S.ErroCla):
        S._trocar_lider(cid, "u00@x", "u01@x", "teste", T0 + 2 * DIA)                               # u01 já saiu
    assert {m["email"]: m["cargo"] for m in banco._selecionar("clan_members", {"clan_id": cid, "ativo": 1}, ["email", "cargo"])} == {"u00@x": "lider"}      # ANTES: ficava sem líder
    assert S.cla(cid)["lider"] == "u00@x"


def test_reparo_de_orfaos_le_todos_os_clas_acima_de_1000(db):
    with sqlite3.connect(banco._caminho_sqlite) as c:
        c.executemany("insert into clan_clans (id,nome,nome_norm,sigla,sigla_norm,lider,criado_em,atualizado,membros) values (?,?,?,?,?,?,?,?,?)",
                      ((f"c{i}", f"n{i}", f"n{i}", f"s{i}", f"s{i}", "u00@x", "2026-01-01T00:00:00.000Z", "x", 0) for i in range(1_300)))
    banco.TETO_LINHAS_SIMULADO = 1000
    try:
        r = S.reparar_orfaos(T0)
    finally:
        banco.TETO_LINHAS_SIMULADO = None
    assert r["clas_desfeitos"] == 1_300                                                            # ANTES: 1000 (os demais "clãs sem fundador" ficavam para sempre)


def test_reparo_nao_devolve_taxa_que_nunca_foi_cobrada_e_devolve_exatamente_o_valor_cobrado(db):
    with sqlite3.connect(banco._caminho_sqlite) as c:                                              # clã sem membros e sem cobrança (ex.: inserido por fora)
        c.execute("insert into clan_clans (id,nome,nome_norm,sigla,sigla_norm,lider,criado_em,atualizado,membros) values ('fantasma','f','f','f','f','u02@x','2026-01-01T00:00:00.000Z','x',0)")
    antes = banco._selecionar("wg_creditos", None, ["id"])
    S.reparar_orfaos(T0)
    assert banco._selecionar("wg_creditos", None, ["id"]) == antes                                 # ANTES: creditava a taxa atual da configuração ao "líder" sem ter cobrado nada
