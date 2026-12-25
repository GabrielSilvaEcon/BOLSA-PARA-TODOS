"""Migração 006 num Postgres REAL (se houver binários no ambiente): idempotência, imutabilidade (UPDATE/DELETE/TRUNCATE), trava da reversão e corrida de lançamentos."""
import os
import pathlib
import shutil
import subprocess
import tempfile
import threading
import time

import pytest

PGBIN = next((p for p in ("/usr/lib/postgresql/16/bin", "/usr/lib/postgresql/15/bin", "/usr/lib/postgresql/14/bin") if os.path.exists(p + "/initdb")), None)
pytestmark = pytest.mark.skipif(PGBIN is None or shutil.which("psql") is None, reason="Postgres não instalado")
MIG = pathlib.Path(__file__).with_name("docs") / "migracoes"
PORTA = "5545"


def _como_postgres(cmd: str):
    if os.geteuid() == 0:
        return subprocess.run(["su", "postgres", "-c", cmd], capture_output=True, text=True)
    return subprocess.run(cmd, shell=True, capture_output=True, text=True)


@pytest.fixture(scope="module")
def pg():
    base = tempfile.mkdtemp(prefix="pgt")
    os.chmod(base, 0o777)
    r = _como_postgres(f"{PGBIN}/initdb -D {base}/d -A trust >/dev/null && {PGBIN}/pg_ctl -D {base}/d -o '-p {PORTA} -k {base}' -l {base}/log -w start >/dev/null")
    assert r.returncode == 0, r.stderr
    def psql(sql=None, arq=None, check=False):
        cmd = ["psql", "-h", base, "-p", PORTA, "-U", "postgres", "-q", "-At", "-v", "ON_ERROR_STOP=1"] + (["-f", str(arq)] if arq else ["-c", sql])
        res = subprocess.run(cmd, capture_output=True, text=True)
        if check:
            assert res.returncode == 0, res.stderr
        return res
    psql("create table contas(email text primary key); create table schema_versao(versao int primary key, aplicada_em text, descricao text);", check=True)
    yield psql
    _como_postgres(f"{PGBIN}/pg_ctl -D {base}/d stop >/dev/null")
    shutil.rmtree(base, ignore_errors=True)


def test_sobe_duas_vezes_e_valida(pg):
    pg(arq=MIG / "clas_006_subir.sql", check=True)
    pg(arq=MIG / "clas_006_subir.sql", check=True)
    v = pg(arq=MIG / "clas_006_validar.sql", check=True).stdout.splitlines()
    import clan_schema as _S; assert f"{len(_S.TABELAS_CLA)}|{len(_S.TABELAS_CLA)}" in v          # tabelas criadas = esperado
    assert pg("select count(*) from pg_tables where schemaname='public' and (tablename like 'clan\\_%' or tablename='wg_trava') and not rowsecurity").stdout.strip() == "0"
    assert pg("select count(*) from pg_policies where tablename like 'clan\\_%'").stdout.strip() == "0"


def test_livros_imutaveis_inclusive_truncate(pg):
    pg("insert into clan_reserve_ledger (id,conta_id,clan_id,email,seq,tipo,capital_apos,disponivel_apos,chave,criado_em) values ('l1','c','k','e',1,'deposito',100,0,'ch1','t')", check=True)
    for sql in ("update clan_reserve_ledger set capital_apos=1", "delete from clan_reserve_ledger", "truncate clan_reserve_ledger", "truncate clan_reserve_ledger cascade"):
        r = pg(sql)
        assert r.returncode != 0 and "imutavel" in r.stderr, sql
    assert pg("select capital_apos from clan_reserve_ledger").stdout.strip() == "100"


def test_009_deixa_o_historico_sair_com_a_conta_mas_nunca_ser_editado(pg):
    for t in ("clan_history", "clan_leader_log"):                    # como está hoje em produção (006 antiga): nem apagar pode
        pg(f"drop trigger tr_{t}_imutavel on {t}; create trigger tr_{t}_imutavel before update or delete on {t} for each row execute function fn_{t}_imutavel();", check=True)
    pg("insert into clan_history (id,clan_id,email,tipo,criado_em) values ('h1','c','e','entrou','t')", check=True)
    assert "imutavel" in pg("delete from clan_history").stderr
    for _ in range(2):
        assert pg(arq=MIG / "conta_009_subir.sql", check=True).stdout.strip().splitlines()[-1] == "2"
    assert "imutavel" in pg("update clan_history set email='x'").stderr and "imutavel" in pg("truncate clan_history").stderr
    pg("delete from clan_history where email='e'", check=True)
    assert pg("select count(*) from clan_history").stdout.strip() == "0"


def test_corrida_de_lancamentos_so_um_vence_por_seq_e_por_chave(pg):
    pg("insert into clan_reserve_ledger (id,conta_id,clan_id,email,seq,tipo,capital_apos,disponivel_apos,chave,criado_em) values ('base','cc','k','e',1,'deposito',100,0,'base','t')", check=True)
    res = []

    def tenta(i):
        r = pg(f"insert into clan_reserve_ledger (id,conta_id,clan_id,email,seq,tipo,capital_apos,disponivel_apos,chave,criado_em) values ('r{i}','cc','k','e',2,'rendimento_individual',100,5,'chave{i}','t')")
        res.append(r.returncode)
    ts = [threading.Thread(target=tenta, args=(i,)) for i in range(12)]
    [t.start() for t in ts]
    [t.join() for t in ts]
    assert res.count(0) == 1 and len(res) == 12                      # 12 tentativas simultâneas do mesmo seq: exatamente 1 grava
    assert pg("select count(*) from clan_reserve_ledger where conta_id='cc'").stdout.strip() == "2"


def test_reversao_recusada_com_lancamentos_e_liberada_com_forcar(pg):
    r = pg(arq=MIG / "clas_006_reverter.sql")
    assert r.returncode != 0 and "reversao recusada" in r.stderr
    assert pg("select count(*) from clan_reserve_ledger").stdout.strip() == "3"      # nada foi apagado
    forcado = MIG / "_forcado.sql"
    forcado.write_text("set clan.forcar = 'sim';\n" + (MIG / "clas_006_reverter.sql").read_text())
    try:
        pg(arq=forcado, check=True)
    finally:
        forcado.unlink()
    assert pg("select count(*) from information_schema.tables where table_name like 'clan\\_%' or table_name='wg_trava'").stdout.strip() == "0"
    assert pg("select count(*) from schema_versao where versao=6").stdout.strip() == "0"
