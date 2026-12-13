"""Clãs · dados de teste do admin: cria o clã rival com 5 e põe 5 fictícios no clã do admin, sem duplicar ao repetir."""
import sqlite3
from datetime import datetime, timezone

import pytest

import banco
import clan_reserva as R
import clan_servico as S
import clan_teste as CT

T0 = datetime(2026, 3, 1, 15, tzinfo=timezone.utc)


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    with sqlite3.connect(tmp_path / "t.db") as c:
        c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) values ('a','adm@x','Adm','admin','ativa',1,'google','2026-01-01T00:00:00Z')")
    R.registrar_taxa("2026-01-01T03:00:00.000Z", "0.10", "teste")
    yield
    banco.usar_sqlite(None)


def test_semear_cria_rival_e_completa_meu_cla(db, monkeypatch):
    import clan_guerra as W
    monkeypatch.setattr(W, "fonte_cenarios", lambda corrida: [{"id": f"c{i}"} for i in range(120)])
    cid = S.criar("adm@x", {"nome": "Caramelos", "sigla": "WALL", "publico": False, "deposito_minimo": 10_000}, 50_000, "c1", T0)["clan_id"]
    r = CT.semear("adm@x", T0)
    assert r["novos_no_meu_cla"] == 5 and S.cla(cid)["membros"] == 6 and r["rival_procurando"]
    assert S.cla(r["cla_rival"])["membros"] == 5
    r2 = CT.semear("adm@x", T0)
    assert r2["novos_no_meu_cla"] == 0 and r2["cla_rival"] == r["cla_rival"] and S.cla(cid)["membros"] == 6


def test_semear_sem_cla_avisa(db):
    with pytest.raises(S.ErroCla):
        CT.semear("adm@x", T0)
