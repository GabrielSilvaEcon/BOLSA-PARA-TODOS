"""Paginação real e cache de configuração (banco.py). O Supabase corta a resposta em `max_rows` (padrão 1.000) sem avisar: aqui o corte é simulado."""
import sqlite3

import pytest

import banco


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    yield tmp_path / "t.db"
    banco.TETO_LINHAS_SIMULADO = None
    banco.usar_sqlite(None)


def popular(caminho, n):
    with sqlite3.connect(caminho) as c:
        c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) values ('u','u@x','u','usuario','ativa',1,'g','2026-01-01T00:00:00.000Z')")
        c.executemany("insert into wg_creditos (id,email,conta_id,chave,tipo,valor,dia,descricao,criado_em) values (?,?,?,?,?,?,?,?,?)",
                      ((f"id{i:07d}", "u@x", "u", f"k{i}", "bonus", 1.0, "2026-01-01", "", "2026-01-01T00:00:00.000Z") for i in range(n)))


@pytest.mark.parametrize("n", [999, 1000, 1001, 10_000, 100_000])
def test_leitura_com_corte_do_servidor_so_vem_completa_pela_paginacao(db, n):
    popular(db, n)
    banco.TETO_LINHAS_SIMULADO = 1000
    ingenua = banco._selecionar("wg_creditos", {"email": "u@x"}, ["chave"], limite=100_000)
    assert len(ingenua) == min(n, 1000)                                  # ANTES: a leitura comum perde linhas em silêncio quando n > 1000
    todas = banco._selecionar_todos("wg_creditos", {"email": "u@x"}, ["chave"])
    assert len(todas) == n and len({r["chave"] for r in todas}) == n     # DEPOIS: todas, sem repetir


def test_ordem_filtro_e_colunas_sao_respeitados(db):
    popular(db, 2500)
    banco.TETO_LINHAS_SIMULADO = 1000
    r = banco._selecionar_todos("wg_creditos", {"email": "u@x", "chave": ("in", ["k5", "k2400", "k1500"])}, ["chave"], ordem="chave", desc=True)
    assert [x["chave"] for x in r] == ["k5", "k2400", "k1500"] and list(r[0]) == ["chave"]      # a chave primária auxiliar não vaza para o resultado


def test_linha_inserida_no_meio_da_leitura_nao_duplica(db, monkeypatch):
    popular(db, 3000)
    banco.TETO_LINHAS_SIMULADO = 1000
    original = banco._selecionar
    estado = {"n": 0}

    def com_insercao(*a, **k):
        estado["n"] += 1
        if estado["n"] == 2:                                           # entre a 1ª e a 2ª página alguém grava uma linha com id pequeno
            with sqlite3.connect(db) as c:
                c.execute("insert into wg_creditos (id,email,conta_id,chave,tipo,valor,dia,descricao,criado_em) values ('id0000000a','u@x','u','nova','bonus',1,'d','','x')")
        return original(*a, **k)
    monkeypatch.setattr(banco, "_selecionar", com_insercao)
    r = banco._selecionar_todos("wg_creditos", {"email": "u@x"}, ["chave"])
    assert len(r) == len({x["chave"] for x in r}) and {f"k{i}" for i in range(3000)} <= {x["chave"] for x in r}   # todas as originais, nenhuma repetida


def test_acima_do_maximo_levanta_erro_em_vez_de_devolver_parcial(db):
    popular(db, 3000)
    with pytest.raises(banco.ErroBanco, match="passou de"):
        banco._selecionar_todos("wg_creditos", {"email": "u@x"}, ["chave"], lote=500, maximo=1000)


def test_cache_de_config_vale_por_pouco_tempo_e_a_gravacao_invalida(db):
    banco.cfg_gravar("t_cfg", {"a": 1})
    assert banco.cfg_ler_cache("t_cfg") == {"a": 1}
    with sqlite3.connect(db) as c:                                       # mudança "por fora" (outro processo) só aparece depois do TTL
        c.execute("update config_sistema set dados='{\"a\": 2}' where id='t_cfg'")
    assert banco.cfg_ler_cache("t_cfg") == {"a": 1}
    banco.cfg_gravar("t_cfg", {"a": 3})                                  # gravação neste processo invalida na hora
    assert banco.cfg_ler_cache("t_cfg") == {"a": 3}
    assert banco.cfg_ler_cache("t_cfg", ttl_s=0) == {"a": 3}
    banco.cfg_apagar("t_cfg")
    assert banco.cfg_ler_cache("t_cfg") == {}


def test_ordenar_por_coluna_repetida_nao_embaralha_as_paginas(db):
    with sqlite3.connect(db) as c:
        c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) values ('u','u@x','u','usuario','ativa',1,'g','2026-01-01T00:00:00.000Z')")
        c.executemany("insert into wg_creditos (id,email,conta_id,chave,tipo,valor,dia,descricao,criado_em) values (?,?,?,?,?,?,?,?,?)",
                      ((f"id{i:06d}", "u@x", "u", f"k{i}", "bonus", 1.0, f"2026-01-{(i % 5) + 1:02d}", "", "x") for i in range(3500)))   # `dia` só tem 5 valores
    banco.TETO_LINHAS_SIMULADO = 1000
    r = banco._selecionar_todos("wg_creditos", {"email": "u@x"}, ["chave"], ordem="dia")
    assert len(r) == 3500 and len({x["chave"] for x in r}) == 3500 and list(r[0]) == ["chave"]
