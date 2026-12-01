"""Trava compartilhada da Carteira nos caminhos que gastam ou lançam T$: liquidação de partidas e fechamento diário."""
import pytest

import banco
import competicao as C
import competicao_job as J
import wallet_game as WG
import trader_carteira as TCA
from test_clan_servico import db, U  # noqa: F401


def partida():
    return {"id": "p1", "apostas": {"u00@x": {"stake": 100.0, "pat": 1000.0, "conta": "c1"}},
            "resultados": {"1:u00@x": {"fin": {"aposta": 100.0, "pnl": -50.0, "pct_aposta": -50.0, "n_ops": 1}}}, "formato": "rapida", "cfg": {"rodadas": 3}}


def test_liquidacao_nao_fura_a_trava_e_grava_depois(db, monkeypatch):
    monkeypatch.setattr(TCA.TB, "cfg_de", lambda p: {"rodadas": 3})
    monkeypatch.setattr(TCA.TB, "qtd_de", lambda p: True)
    original = WG.trava
    def curta(email, espera=4.0, ttl=20.0):
        return original(email, 0.1, ttl)
    monkeypatch.setattr(WG, "trava", curta)
    with original("u00@x"):
        assert TCA.liquidar(partida()) == 0 and not banco._selecionar("wg_creditos", {"tipo": "trader"}, ["chave"])
    assert TCA.liquidar(partida()) == 1                                  # liberada a trava, o mesmo lançamento entra (idempotente)
    assert TCA.liquidar(partida()) == 0 and len(banco._selecionar("wg_creditos", {"tipo": "trader"}, ["chave"])) == 1


def test_fechamento_so_usa_trava_de_quem_gasta_caixa():
    assert J.gasta_caixa({"pend": [{"l": "C"}], "drip": False}) and J.gasta_caixa({"pend": [], "drip": True})
    assert not J.gasta_caixa({"pend": [{"l": "V"}], "drip": False}) and not J.gasta_caixa({"pend": [], "drip": False})


def test_fechamento_aplica_debito_que_entrou_depois_do_instantaneo(db):
    est = WG.sincronizar("u00@x")
    antes = est["caixa"]
    WG._inserir_credito("u00@x", "u00@x", "reserva:db:teste", "reserva", -1000.0, "2026-03-01", "Depósito", {}, __import__("datetime").datetime(2026, 3, 1, tzinfo=__import__("datetime").timezone.utc))
    novo = J.guardar_estado("u00@x", dict(est), {"drip": False, "pend": [{"l": "C", "t": "PETR4", "q": 1}]})
    assert novo["caixa"] == antes - 1000.0 and "reserva:db:teste" in novo["cred"]
    assert banco.sis_estado_ler("u00@x", "comp_cart")["caixa"] == antes - 1000.0           # o que foi gravado já inclui o débito
    sem = J.guardar_estado("u01@x", dict(WG.sincronizar("u01@x")), {"drip": False, "pend": []})
    assert sem["caixa"] == WG.sincronizar("u01@x")["caixa"]
