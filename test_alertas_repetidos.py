"""Alertas repetidos: o aviso novo de uma regra substitui os antigos (arquivados e lidos); a lista da API mostra só o mais novo de cada regra."""
import pytest

import banco


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    yield
    banco.usar_sqlite(None)


def _n(i, regra, quando):
    return {"dedup": f"d{i}", "titulo": f"Concentração {i}", "texto": "t", "regra_id": regra, "quando": quando, "categoria": "carteira"}


def test_aviso_novo_arquiva_os_antigos_da_mesma_regra(db):
    e = "eu@x.com"
    banco._inserir("contas", {"id": "c1", "email": e, "nome": "Teste", "criado_em": "2026-01-01T00:00:00Z"})   # só no banco temporário do teste
    banco.sis_notif_inserir(e, _n(1, "carteira:conc_ativo", "2026-12-01T10:00:00"))
    banco.sis_notif_inserir(e, _n(2, "carteira:volatilidade", "2026-12-02T10:00:00"))
    banco.sis_notif_inserir(e, _n(3, "carteira:conc_ativo", "2026-12-03T10:00:00"))
    banco.sis_notif_inserir(e, _n(4, "", "2026-12-04T10:00:00"))                        # sem regra: nunca substitui nada
    banco.sis_notif_inserir(e, _n(5, "", "2026-12-05T10:00:00"))
    abertos = banco._selecionar("notificacoes", {"email": e, "arquivada": 0}, ["titulo", "lida"])
    assert sorted(r["titulo"] for r in abertos) == ["Concentração 2", "Concentração 3", "Concentração 4", "Concentração 5"]
    (velho,) = banco._selecionar("notificacoes", {"email": e, "arquivada": 1}, ["titulo", "lida"])
    assert velho["titulo"] == "Concentração 1" and velho["lida"]


def test_lista_da_api_mostra_so_o_mais_novo_de_cada_regra():
    import api.main as A
    itens = [{"regra_id": "a", "t": 3}, {"regra_id": "b", "t": 2}, {"regra_id": "a", "t": 1}, {"regra_id": "", "t": 0}, {"regra_id": "", "t": -1}]
    assert [n["t"] for n in A._sem_repetidos(itens)] == [3, 2, 0, -1]                        # sem regra: todos ficam
