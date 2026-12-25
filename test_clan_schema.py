"""Fundação de dados de Clãs/Guerras/Reserva: criação, restrições, índices únicos e livros imutáveis (SQLite; o SQL do Supabase é o mesmo DDL)."""
import sqlite3

import pytest

import banco
import clan_schema as S

AGORA = "2026-01-05T12:00:00.000Z"


@pytest.fixture
def con(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    c = sqlite3.connect(tmp_path / "t.db")
    c.execute("pragma foreign_keys=on")
    for e in ("a@x", "b@x", "c@x"):
        c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) values (?,?,?,?,?,?,?,?)",
                  (e, e, e, "usuario", "ativa", 1, "google", AGORA))
    c.commit()
    yield c
    c.close()
    banco.usar_sqlite(None)


def clan(c, id, nome, sigla, lider="a@x"):
    c.execute("insert into clan_clans (id,nome,nome_norm,sigla,sigla_norm,lider,criado_em,atualizado) values (?,?,?,?,?,?,?,?)",
              (id, nome, nome.lower(), sigla, sigla.lower(), lider, AGORA, AGORA))


def membro(c, clan_id, email, cargo="membro"):
    c.execute("insert into clan_members (id,clan_id,email,cargo,entrada_em) values (?,?,?,?,?)", (f"{clan_id}|{email}", clan_id, email, cargo, AGORA))


def test_todas_as_tabelas_e_versao_do_esquema(con):
    for t in S.TABELAS_CLA:
        con.execute(f"select count(*) from {t}")
    assert con.execute("select count(*) from schema_versao where versao=?", (S.SCHEMA_CLA,)).fetchone()[0] == 1
    sql = banco.sql_supabase()
    assert all(f"alter table {t} enable row level security" in sql for t in S.TABELAS_CLA)      # RLS em todas
    assert "livro imutavel" in sql and str(S.SCHEMA_CLA) in sql


def test_migracao_e_idempotente(con):
    con.commit()
    banco.migrar_sqlite(); banco.migrar_sqlite()


def test_nome_e_sigla_unicos_sem_diferenca_de_maiusculas(con):
    clan(con, "1", "Lobos", "LBS")
    with pytest.raises(sqlite3.IntegrityError):
        clan(con, "2", "lobos", "XYZ")
    with pytest.raises(sqlite3.IntegrityError):
        clan(con, "3", "Outro", "lbs")


def test_um_membro_so_em_um_cla_e_um_unico_lider(con):
    clan(con, "1", "A", "AAA"); clan(con, "2", "B", "BBB", "b@x")
    membro(con, "1", "a@x", "lider")
    with pytest.raises(sqlite3.IntegrityError):
        membro(con, "2", "a@x")                                    # já está em outro clã
    membro(con, "1", "b@x")
    with pytest.raises(sqlite3.IntegrityError):
        membro(con, "1", "c@x", "lider")                           # segundo líder no mesmo clã
    con.execute("update clan_members set ativo=0 where email='b@x'")
    membro(con, "2", "b@x")                                        # saindo, pode entrar em outro


def test_cargo_e_formato_invalidos_sao_barrados(con):
    clan(con, "1", "A", "AAA")
    with pytest.raises(sqlite3.IntegrityError):
        con.execute("insert into clan_members (id,clan_id,email,cargo,entrada_em) values ('x','1','a@x','rei',?)", (AGORA,))
    clan(con, "2", "B", "BBB")
    with pytest.raises(sqlite3.IntegrityError):
        con.execute("insert into clan_battles (id,semana,formato,a_clan,b_clan,criado_em,atualizado) values ('b','2026-W02',7,'1','2',?,?)", (AGORA, AGORA))


def lancar(con, seq, chave, conta="1|a@x", delta=100):
    con.execute("insert into clan_reserve_ledger (id,conta_id,clan_id,email,seq,tipo,delta_capital,capital_apos,disponivel_apos,chave,criado_em) "
                "values (?,?,?,?,?,?,?,?,?,?,?)", (f"L{seq}{chave}", conta, "1", "a@x", seq, "deposito", delta, delta, 0, chave, AGORA))


def test_livro_da_reserva_e_imutavel_idempotente_e_serializado(con):
    lancar(con, 1, "k1")
    with pytest.raises(sqlite3.IntegrityError):
        lancar(con, 2, "k1")                                       # mesma chave: lançamento duplicado barrado
    with pytest.raises(sqlite3.IntegrityError):
        lancar(con, 1, "k2")                                       # mesmo seq na conta: corrida barrada
    with pytest.raises(sqlite3.DatabaseError):
        con.execute("update clan_reserve_ledger set delta_capital=999")
    with pytest.raises(sqlite3.DatabaseError):
        con.execute("delete from clan_reserve_ledger")
    assert con.execute("select delta_capital from clan_reserve_ledger").fetchone()[0] == 100


def test_saldo_negativo_e_barrado_na_conta(con):
    with pytest.raises(sqlite3.IntegrityError):
        con.execute("insert into clan_reserve_accounts (id,clan_id,email,capital,aberta_em,atualizado) values ('1|a@x','1','a@x',-1,?,?)", (AGORA, AGORA))


def test_fechamento_semanal_nao_paga_duas_vezes_e_recompensa_e_idempotente(con):
    con.execute("insert into clan_reserve_runs (id,clan_id,semana,periodo_ini,periodo_fim,criado_em) values ('2026-W02|1','1','2026-W02',?,?,?)", (AGORA, AGORA, AGORA))
    with pytest.raises(sqlite3.IntegrityError):
        con.execute("insert into clan_reserve_runs (id,clan_id,semana,periodo_ini,periodo_fim,criado_em) values ('2026-W02|1','1','2026-W02',?,?,?)", (AGORA, AGORA, AGORA))
    con.execute("insert into clan_battle_rewards (id,battle_id,clan_id,tipo,valor,chave,criado_em) values ('r1','b','1','ts',100,'b|1|ts',?)", (AGORA,))
    with pytest.raises(sqlite3.IntegrityError):
        con.execute("insert into clan_battle_rewards (id,battle_id,clan_id,tipo,valor,chave,criado_em) values ('r2','b','1','ts',100,'b|1|ts',?)", (AGORA,))
    with pytest.raises(sqlite3.DatabaseError):
        con.execute("delete from clan_battle_rewards")


def test_voto_de_expulsao_um_por_membro_e_uma_votacao_aberta_por_alvo(con):
    clan(con, "1", "A", "AAA")
    v = "insert into clan_expulsion_votes (id,clan_id,alvo_email,aberta_por,motivo,defesa_ate,encerra_em,criado_em) values (?,?,?,?,?,?,?,?)"
    con.execute(v, ("v1", "1", "b@x", "a@x", "m", AGORA, AGORA, AGORA))
    with pytest.raises(sqlite3.IntegrityError):
        con.execute(v, ("v2", "1", "b@x", "c@x", "m2", AGORA, AGORA, AGORA))
    con.execute("insert into clan_expulsion_ballots (id,votacao_id,email,voto,criado_em) values ('1','v1','a@x','sim',?)", (AGORA,))
    with pytest.raises(sqlite3.IntegrityError):
        con.execute("insert into clan_expulsion_ballots (id,votacao_id,email,voto,criado_em) values ('2','v1','a@x','nao',?)", (AGORA,))


def test_uma_batalha_ativa_por_cla(con):
    clan(con, "1", "A", "AAA"); clan(con, "2", "B", "BBB", "b@x"); clan(con, "3", "C", "CCC", "c@x")
    b = "insert into clan_battles (id,semana,formato,a_clan,b_clan,criado_em,atualizado) values (?,?,?,?,?,?,?)"
    con.execute(b, ("x1", "2026-W02", 5, "1", "2", AGORA, AGORA))
    with pytest.raises(sqlite3.IntegrityError):
        con.execute(b, ("x2", "2026-W02", 5, "1", "3", AGORA, AGORA))


def test_arquivos_de_migracao_estao_em_dia_e_cobrem_tudo():
    import pathlib
    d = pathlib.Path(__file__).with_name("docs") / "migracoes"
    assert (d / "clas_006_subir.sql").read_text() == S.sql_subida()
    assert (d / "clas_006_validar.sql").read_text() == S.sql_validacao()
    assert (d / "clas_006_reverter.sql").read_text() == S.sql_reversao()
    assert (d / "conta_009_subir.sql").read_text() == S.sql_009()
    sub, rev = S.sql_subida(), S.sql_reversao()
    assert all(f"create table if not exists {t} " in sub and f"drop table if exists {t} cascade" in rev for t in S.TABELAS_CLA)
    assert "drop table if exists contas" not in rev and "tc_livro" not in rev        # nada anterior é tocado
