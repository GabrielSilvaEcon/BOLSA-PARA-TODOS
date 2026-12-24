"""Combos da Loja: um pagamento só, todos os itens ou nenhum, sem cobrar pelo que a pessoa já tem."""
import pytest

import banco
import loja_catalogo as LC
import tickercoins as TC


@pytest.fixture(autouse=True)
def _base(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    yield
    banco.usar_sqlite(None)


def _conta(cid, tc):
    TC.creditar(cid, tc, "teste", "teste", f"ini:{cid}")
    return cid


def test_catalogo_dos_combos_valido():
    assert not [e for e in LC.validar() if e.startswith("combo")]
    assert all(.6 < c["preco"] / sum(LC.POR_ID[i]["preco"] for i in c["itens"]) < .8 for c in LC.COMBOS)


def test_compra_entrega_tudo_com_um_debito():
    c, k = _conta("cb1", 1000), LC.combo("combo_touro")
    r = TC.comprar_combo(c, "combo_touro", "p1")
    assert r["ok"] and sorted(r["itens"]) == sorted(k["itens"])
    assert TC.saldo(c) == 1000 - k["preco"]
    assert {b["produto_id"] for b in TC.beneficios_ativos(c)} == set(k["itens"])
    assert TC.comprar_combo(c, "combo_touro", "p1")["duplicada"]
    assert not TC.comprar_combo(c, "combo_touro", "p2")["ok"]
    assert TC.saldo(c) == 1000 - k["preco"]


def test_desconta_o_que_ja_tem():
    c = _conta("cb2", 2000)
    assert TC.comprar(c, "fbat_vulcao", "x1")["ok"]
    antes, p = TC.saldo(c), LC.preco_combo(LC.combo("combo_touro"), {"fbat_vulcao"})
    assert p["faltam"] == ["av_cenario_touro", "av_chapeu_touro"] and p["preco"] < p["de"] == 500
    assert TC.comprar_combo(c, "combo_touro", "x2")["ok"] and TC.saldo(c) == antes - p["preco"]


def test_sem_saldo_ou_combo_invalido():
    c = _conta("cb3", 10)
    assert not TC.comprar_combo(c, "combo_touro", "a")["ok"]
    assert not TC.comprar_combo(c, "nada", "b")["ok"]
    assert TC.saldo(c) == 10 and not TC.beneficios_ativos(c)


def test_falha_na_entrega_devolve_tudo(monkeypatch):
    c = _conta("cb4", 1000)
    monkeypatch.setattr(banco, "_inserir_todas", lambda *a: (_ for _ in ()).throw(banco.ErroBanco("x")))
    assert not TC.comprar_combo(c, "combo_lua", "a")["ok"]
    assert TC.saldo(c) == 1000 and not TC.beneficios_ativos(c)
    monkeypatch.undo()
    assert not TC.comprar_combo(c, "combo_lua", "a")["ok"]   # o pedido desfeito não entrega de graça


def test_estorno_devolve_o_combo_inteiro_uma_vez(monkeypatch):
    c = _conta("cb5", 1000)
    TC.comprar_combo(c, "combo_gelo", "a")
    ids = [x["id"] for x in banco._selecionar("tc_compras", {"conta_id": c}, ["id"])]
    assert len(ids) == 3
    adm = type("A", (), {"id": "adm", "papel": "superadmin", "ativa": True})()
    monkeypatch.setattr(TC, "exigir", lambda *a: None)
    monkeypatch.setattr(banco, "auditar", lambda *a, **k: None)
    for i in ids:
        TC.estornar_compra(adm, i, "teste")
    assert TC.saldo(c) == 1000 and not TC.beneficios_ativos(c)
