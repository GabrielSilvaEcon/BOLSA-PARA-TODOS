"""banco.alterar_dados: duas ações ao mesmo tempo nos dados da conta não podem apagar uma à outra (XP perdido).
Banco SQLite temporário do teste; nenhuma conta real é criada."""
import threading

import pytest

import banco

A = banco.Ator("c1", "a@x")


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    import sqlite3
    with sqlite3.connect(tmp_path / "t.db") as c:            # a linha de perfis precisa da conta (chave estrangeira)
        c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) "
                  "values ('c1','a@x','a','usuario','ativa',1,'g','2026-01-01T00:00:00.000Z')")
    yield
    banco.usar_sqlite(None)


def somar(n):
    def f(d):
        d["xp"] = int(d.get("xp") or 0) + n
        return d, d["xp"]
    return f


def test_cria_linha_e_soma(db):
    assert banco.alterar_dados(A, "a@x", somar(5)) == 5
    assert banco.alterar_dados(A, "a@x", somar(3)) == 8
    assert banco.ler_dados(A, "a@x")["xp"] == 8


def test_nada_a_gravar_devolve_resultado_sem_gravar(db):
    banco.gravar_dados(A, "a@x", {"xp": 1})
    assert banco.alterar_dados(A, "a@x", lambda d: (None, "igual")) == "igual"
    assert banco.ler_dados(A, "a@x") == {"xp": 1}


def test_outra_gravacao_no_meio_nao_se_perde(db):
    """ANTES (ler_dados + gravar_dados): a 2ª gravação apagava a do meio. AGORA: relê e refaz a conta."""
    banco.gravar_dados(A, "a@x", {"xp": 10, "outra": 0})
    chamadas = []

    def f(d):
        chamadas.append(dict(d))
        if len(chamadas) == 1:                       # outro pedido grava enquanto este ainda está calculando
            banco.alterar_dados(A, "a@x", lambda x: ({**x, "outra": 1}, None))
        d["xp"] += 5
        return d, d["xp"]

    assert banco.alterar_dados(A, "a@x", f) == 15
    assert len(chamadas) == 2 and chamadas[1]["outra"] == 1
    assert banco.ler_dados(A, "a@x") == {"xp": 15, "outra": 1}


def test_gravacao_antiga_no_meio_tambem_conta(db):
    banco.gravar_dados(A, "a@x", {"xp": 0})
    vez = []

    def f(d):
        if not vez:
            vez.append(1)
            banco.gravar_dados(A, "a@x", {"xp": 0, "licao": "x"})     # caminho antigo (gravar_dados) mexe no meio
        d["xp"] += 2
        return d, None

    banco.alterar_dados(A, "a@x", f)
    assert banco.ler_dados(A, "a@x") == {"xp": 2, "licao": "x"}


def test_muitas_ao_mesmo_tempo_nenhum_xp_some(db):
    banco.gravar_dados(A, "a@x", {"xp": 0})
    erros = []

    def trabalho():
        try:
            for _ in range(5):
                banco.alterar_dados(A, "a@x", somar(1), tentativas=200)
        except Exception as e:                       # pragma: no cover - aparece no assert
            erros.append(e)

    ts = [threading.Thread(target=trabalho) for _ in range(8)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    assert not erros
    assert banco.ler_dados(A, "a@x")["xp"] == 40


def test_desiste_com_erro_se_nunca_consegue(db):
    banco.gravar_dados(A, "a@x", {"xp": 0})

    def sempre_atrapalha(d):
        banco.gravar_dados(A, "a@x", {"xp": 0, "n": (d.get("n") or 0) + 1})
        return {**d, "xp": 1}, None

    import itertools
    orig = banco.seg.iso
    n = itertools.count()
    iso_distinto = lambda: f"2026-01-01T00:00:00.{next(n):06d}Z"   # marcas sempre diferentes, mesmo no mesmo milissegundo

    banco.seg.iso = iso_distinto
    try:
        with pytest.raises(banco.ConflitoDados):
            banco.alterar_dados(A, "a@x", sempre_atrapalha, tentativas=3)
    finally:
        banco.seg.iso = orig


def test_conta_alheia_bloqueada(db):
    with pytest.raises(banco.SemPermissao):
        banco.alterar_dados(A, "b@x", somar(1))
