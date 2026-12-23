"""Relatório do Trader: somas por dia, períodos, comparação com o período anterior e o que fica de fora."""
from datetime import date, datetime, timezone

import banco
import relatorio_trader as RT
import trader_carteira as TCA

SEX = date(2026, 12, 18)


def _semana() -> dict:
    doc = None
    n = lambda t, r: [{"id": "tendencia", "valor": t}, {"id": "risco", "valor": r}, {"id": "momento", "valor": None}]
    doc = RT.anotar(doc, "2026-12-08", 890.2, [890.2], 9_000.0)
    doc = RT.anotar(doc, "2026-12-14", 320.0, [400.0, -80.0], 10_000.0, n(90, 40))
    doc = RT.anotar(doc, "2026-12-15", -150.0, [-150.0], 10_320.0, n(80, 56))
    doc = RT.anotar(doc, "2026-12-18", 500.0, [310.0, 190.0], 10_170.0)
    return RT.anotar(doc, "2026-12-18", 70.0, [70.0], 10_670.0)


def test_semana_soma_compara_e_calcula():
    r = RT.relatorio(_semana(), "semana", SEX)
    assert (r["total"], r["partidas"], r["operacoes"], r["anterior"]) == (740.0, 4, 6, 890.2)
    assert r["pct"] == 7.4                                                       # sobre o saldo antes da primeira partida da semana
    assert r["acerto"] == 67 and r["fator"] == round(970 / 230, 2)
    assert r["ganho_medio"] == 242.5 and r["perda_media"] == 115.0 and r["melhor"] == 400.0
    assert r["barras"] == [["SEG", 320.0], ["TER", -150.0], ["QUA", None], ["QUI", None], ["SEX", 570.0], ["SÁB", None], ["DOM", None]]
    assert r["forte"] == {"id": "tendencia", "nome": "Tendência", "valor": 85} and r["melhorar"] == {"id": "risco", "nome": "Risco", "valor": 48}


def test_hoje_mostra_partida_a_partida_e_temporada_em_blocos():
    d = _semana()
    h = RT.relatorio(d, "hoje", SEX)
    assert h["barras"] == [["1ª", 500.0], ["2ª", 70.0]] and h["total"] == 570.0 and h["anterior"] is None and h["forte"] is None
    t = RT.relatorio(d, "temporada", SEX)
    assert [b[0] for b in t["barras"]] == ["1-7", "8-14", "15-21", "22-28", "29-31"]
    assert [b[1] for b in t["barras"]] == [None, 1210.2, 420.0, None, None] and t["total"] == 1630.2
    assert RT.relatorio(d, "temporada", date(2027, 1, 5))["anterior"] == 1630.2      # temporada seguinte compara com esta


def test_sem_partidas_nao_inventa_nada():
    for doc in (None, {}, {"dias": "x"}):
        for p in RT.PERIODOS:
            r = RT.relatorio(doc, p, SEX)
            assert r["total"] == 0 and r["partidas"] == 0
            assert all(r[k] is None for k in ("pct", "anterior", "acerto", "fator", "ganho_medio", "perda_media", "melhor", "forte", "melhorar"))
    so_ganho = RT.relatorio(RT.anotar(None, "2026-12-18", 50.0, [50.0]), "hoje", SEX)
    assert so_ganho["fator"] is None and so_ganho["perda_media"] is None and so_ganho["pct"] is None and so_ganho["acerto"] == 100


def test_guarda_limite_de_dias_e_partidas_so_do_dia_mais_novo():
    doc = None
    for i in range(90):
        doc = RT.anotar(doc, date.fromordinal(date(2026, 9, 1).toordinal() + i).isoformat(), 1.0, [1.0])
    assert len(doc["dias"]) == RT.DIAS_MAX and sum("v" in d for d in doc["dias"].values()) == 1
    for _ in range(9):
        doc = RT.anotar(doc, "2026-12-18", 2.0, [2.0])
    b = RT.relatorio(doc, "hoje", SEX)["barras"]
    assert len(b) == RT.BARRAS_HOJE and b[0][0] == "3ª" and b[-1][0] == "9ª"


def _partida(pid: str, pnl: float) -> dict:
    fin = {"pnl": pnl, "pat_ini": 10_000.0, "aposta": 500.0, "pct_aposta": 1.0, "n_ops": 2, "ops": [{"n": 1, "pnl": pnl + 20}, {"n": 2, "pnl": -20.0}]}
    return {"id": pid, "apostas": {"eu@x.com": {"stake": 500.0, "pat": 10_000.0, "trade": True}}, "cfg": {"rodadas": 1}, "resultados": {"1:eu@x.com": {"fin": fin, "mentor": {"notas": [{"id": "risco", "valor": 60}]}}}}


def test_liquidar_anota_uma_vez_no_dia_de_brasilia(tmp_path, monkeypatch):
    banco.usar_sqlite(str(tmp_path / "t.db"))
    banco.migrar_sqlite()
    banco._inserir("contas", {"id": "c1", "email": "eu@x.com", "nome": "Teste", "criado_em": "2026-01-01T00:00:00Z"})      # só no banco temporário
    monkeypatch.setattr(TCA.TB, "cfg_de", lambda p: p["cfg"])
    meia_noite = datetime(2026, 12, 19, 1, 0, tzinfo=timezone.utc)                    # 22h de sexta em Brasília
    p = _partida("p1", 80.0)
    assert TCA.liquidar(p, meia_noite) == 1 and TCA.liquidar(p, meia_noite) == 0
    doc = banco.sis_estado_ler("eu@x.com", RT.CHAVE)
    r = RT.relatorio(doc, "hoje", SEX)
    assert (r["total"], r["partidas"], r["operacoes"], r["pct"]) == (80.0, 1, 2, 0.8) and r["forte"]["valor"] == 60
    assert TCA.lancar_trade("eu@x.com", "outro:abc", 500.0)                           # outro lançamento não é partida
    assert RT.relatorio(banco.sis_estado_ler("eu@x.com", RT.CHAVE), "hoje", SEX)["partidas"] == 1


def test_trofeus_e_estudo_da_temporada():
    import estudo_ranking as ER
    import trofeus as TF
    d = TF.vazio("2026-12")
    TF.anotar_temporada(d, "2026-12", 30)
    TF.anotar_temporada(d, "2026-12", -8)
    assert TF.pontos_temporada(TF.sanear(d, "2026-12")[0], "2026-12") == 22 and TF.pontos_temporada(d, "2027-01") == 0
    e = ER.somar(ER.somar(None, "2026-W50", 10, "2026-12-10"), "2026-W51", 15, "2026-12-18")
    assert ER.pts_da_temporada(e, "2026-12") == 25 and ER.pts_da_semana(e, "2026-W51") == 15 and ER.pts_da_temporada(e, "2027-01") == 0
