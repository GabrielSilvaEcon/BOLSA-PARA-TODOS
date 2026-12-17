"""Resumo da semana do Trade Game: soma, partidas e melhor partida da semana; a semana passada só conta se for a imediatamente anterior."""
from datetime import datetime, timezone

import banco
import trader_carteira as TCA


def _db(tmp_path):
    banco.usar_sqlite(str(tmp_path / "t.db"))
    banco.migrar_sqlite()
    banco._inserir("contas", {"id": "c1", "email": "eu@x.com", "nome": "Teste", "criado_em": "2026-01-01T00:00:00Z"})  # só no banco temporário


def test_soma_partidas_e_melhor_da_semana(tmp_path):
    _db(tmp_path)
    seg = datetime(2026, 12, 14, 12, tzinfo=timezone.utc)
    for v in (120.0, -40.0, 300.0):
        TCA.anotar_semana("eu@x.com", v, seg)
    r = TCA.resumo_semana("eu@x.com", datetime(2026, 12, 17, tzinfo=timezone.utc))
    assert r == {"total": 380.0, "partidas": 3, "melhor": 300.0, "anterior": None}


def test_semana_nova_guarda_a_passada(tmp_path):
    _db(tmp_path)
    TCA.anotar_semana("eu@x.com", 50.0, datetime(2026, 12, 9, tzinfo=timezone.utc))
    r = TCA.resumo_semana("eu@x.com", datetime(2026, 12, 15, tzinfo=timezone.utc))      # ninguém jogou nesta semana ainda
    assert r["partidas"] == 0 and r["anterior"] == 50.0
    TCA.anotar_semana("eu@x.com", 10.0, datetime(2026, 12, 16, tzinfo=timezone.utc))
    r = TCA.resumo_semana("eu@x.com", datetime(2026, 12, 16, tzinfo=timezone.utc))
    assert r["total"] == 10.0 and r["anterior"] == 50.0
    assert TCA.resumo_semana("eu@x.com", datetime(2026, 12, 30, tzinfo=timezone.utc))["anterior"] is None  # duas semanas depois: não compara


def test_lancamento_de_partida_anota_e_ponte_nao(tmp_path):
    _db(tmp_path)
    TCA.lancar_trade("eu@x.com", "trader:p1:1:eu@x.com", 75.0)
    TCA.lancar_trade("eu@x.com", "ponte:abc", 500.0)
    r = TCA.resumo_semana("eu@x.com")
    assert r["partidas"] == 1 and r["total"] == 75.0
