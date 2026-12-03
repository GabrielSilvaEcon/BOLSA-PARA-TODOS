"""Migração 007 (Mensagens): tabelas no banco de teste e SQL de produção aditivo, idempotente, com RLS e sem acesso público."""
import sqlite3

import banco
import msg_schema as M
from test_clan_servico import db  # noqa: F401


def test_tabelas_criadas_no_sqlite(db, tmp_path):
    with sqlite3.connect(tmp_path / "t.db") as c:
        nomes = {r[0] for r in c.execute("select name from sqlite_master where type='table'")}
    assert {"msg_mensagens", "msg_leituras"} <= nomes


def test_sql_subida_tem_rls_revoke_e_versao_7():
    s = M.sql_subida()
    for t in ("msg_mensagens", "msg_leituras"):
        assert f"alter table {t} enable row level security;" in s
    assert "revoke all" in s and "(7," in s and s.rstrip().endswith("commit;")


def test_subida_idempotente():
    s = M.sql_subida().lower()
    assert s.count("create table") == s.count("create table if not exists") == 2
    assert s.count("create index") + s.count("create unique index") == s.count("if not exists") - 2


def test_reversao_so_apaga_msg():
    drops = [l for l in M.sql_reversao().splitlines() if l.lower().startswith("drop")]
    assert drops and all(l.startswith("drop table if exists msg_") for l in drops)


def test_validacao_espera_2_tabelas_e_versao_7():
    v = M.sql_validacao()
    assert "2 as esperado" in v and "versao = 7" in v
