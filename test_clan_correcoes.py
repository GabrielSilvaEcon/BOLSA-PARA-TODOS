"""Correções da auditoria nos Clãs: prazo de presença do novo líder, troca de liderança com falha explícita e ex-membro fora das guerras."""
import sqlite3
from datetime import timedelta

import pytest

import banco
import clan_servico as S
from test_clan_servico import DIA, T0, U, db, entrar, fundar  # noqa: F401


def bat(cid_a, cid_b, estado="sabado", bid="w1"):
    banco._inserir("clan_battles", {"id": bid, "semana": "2026-W11", "formato": 5, "a_clan": cid_a, "b_clan": cid_b, "estado": estado, "origem": "desafio", "versao": 1,
                                    "criado_em": "2026-03-09T10:00:00.000Z", "atualizado": "x", "inicio_em": "x", "dados": "{}"})


def roster(bid, cl, email, pos=1):
    banco._inserir("clan_battle_rosters", {"id": f"{bid}|{cl}|{email}", "battle_id": bid, "clan_id": cl, "email": email, "posicao": pos, "origem": "lider", "criado_em": "x", "ativo": 1})


def partida_aberta(bid, cl, email):
    banco._inserir("clan_battle_matches", {"id": f"{bid}|m|{email}", "battle_id": bid, "scenario_id": f"{bid}|sabado|1", "clan_id": cl, "email": email, "partida_id": "p", "estado": "aberta",
                                           "resultado_liquido": 0, "drawdown": 0, "ops_lucrativas": 0, "pontos_estrategicos": 0, "dados": "{}"})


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


def test_quem_sai_ou_e_expulso_sai_da_escalacao_e_perde_o_grafico_aberto(db):
    a = fundar(); [entrar(a, U[i]) for i in range(1, 4)]
    b = fundar("u10@x", "cb", dados={"nome": "Beta Clã", "sigla": "BET"})
    bat(a, b)
    for e in ("u00@x", "u02@x", "u03@x"):
        roster("w1", a, e)
    partida_aberta("w1", a, "u03@x")
    r = S._encerrar_membro(a, "u03@x", "teste", "saida:teste:u03", T0 + DIA)
    assert S.membro(a, "u03@x") is None
    assert [x["email"] for x in banco._selecionar("clan_battle_rosters", {"battle_id": "w1", "clan_id": a, "ativo": 1}, ["email"])] == ["u00@x", "u02@x"]     # ANTES: continuava escalado
    assert banco._selecionar("clan_battle_matches", {"battle_id": "w1", "email": "u03@x"}, ["estado"])[0]["estado"] == "desistiu"
    assert "escalacao_invalidada" in [h["tipo"] for h in S.historico(a, "u00@x")]
    assert S.retirar_de_guerras(a, "u03@x", "de novo", T0 + DIA) == 0                              # idempotente


def test_guerra_finalizada_nao_e_mexida_pela_saida(db):
    a = fundar(); entrar(a, "u01@x")
    b = fundar("u10@x", "cb", dados={"nome": "Beta Clã", "sigla": "BET"})
    bat(a, b, estado="finalizada")
    roster("w1", a, "u01@x")
    S.sair(a, "u01@x", T0 + DIA)
    assert banco._selecionar("clan_battle_rosters", {"battle_id": "w1", "email": "u01@x"}, ["ativo"])[0]["ativo"] == 1       # histórico preservado


def test_cla_dissolvido_cancela_as_guerras_vivas_sem_penalidade(db):
    a = fundar()
    b = fundar("u10@x", "cb", dados={"nome": "Beta Clã", "sigla": "BET"})
    bat(a, b, estado="escalacao")
    S.sair(a, "u00@x", T0 + DIA)                                                                   # último membro: o clã é dissolvido
    g = banco._selecionar("clan_battles", {"id": "w1"}, ["estado", "motivo_fim"])[0]
    assert g["estado"] == "cancelada" and "dissolvido" in g["motivo_fim"] and "sem penalidade" in g["motivo_fim"]
    assert S.cla(b)["estado"] == "ativo"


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
    # clã criado COM taxa de T$ 500 que falha no depósito: devolve T$ 500 mesmo que a configuração tenha mudado depois
    import clan_reserva as R
    real = R.depositar
    R.depositar = lambda *a, **k: (_ for _ in ()).throw(RuntimeError("queda"))
    try:
        with pytest.raises(RuntimeError):
            fundar("u03@x", "taxa1")
    finally:
        R.depositar = real
    banco.cfg_gravar("clan_regras", {"custo_criacao": 999_999})
    saldo = round(R.caixa_virtual("u03@x") * 100)
    S.reparar_orfaos(T0 + timedelta(days=1))
    assert round(R.caixa_virtual("u03@x") * 100) == saldo                                          # já tinha sido devolvida na própria falha; reparo não devolve de novo
    taxas = banco._selecionar("wg_creditos", {"tipo": "taxa", "email": "u03@x"}, ["valor"])
    assert sorted(x["valor"] for x in taxas) == [-500.0, 500.0]
