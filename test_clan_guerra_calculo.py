"""Guerras · cálculo puro: calendário, pontuação por gráfico, placar, desempate, anulação, divisões e suspeitas (valores conhecidos)."""
from datetime import datetime, timedelta, timezone

import pytest

import clan_guerra_calculo as G

BRT = G.BRT
CAP = 5000.0


def fin(pnl, ops):
    return {"pnl": pnl, "n_ops": len(ops), "ops": [{"pnl": x} for x in ops]}


def test_calendario_sexta_20h_fecha_e_guerra_dura_48h():
    seg = datetime(2026, 3, 2, 10, tzinfo=BRT)                                  # segunda
    j = G.semana_alvo(seg)
    assert j["sabado"] == datetime(2026, 3, 7, 0, tzinfo=BRT) and j["fim"] - j["sabado"] == timedelta(hours=48)
    assert j["fecha_escalacao"] == datetime(2026, 3, 6, 20, tzinfo=BRT)
    assert G.semana_alvo(datetime(2026, 3, 6, 19, 59, tzinfo=BRT)) is not None
    assert G.semana_alvo(datetime(2026, 3, 6, 20, 0, tzinfo=BRT)) is None       # depois da sexta 20h: sem novos desafios
    assert G.semana_alvo(datetime(2026, 3, 7, 12, tzinfo=BRT)) is None
    assert G.semana_alvo(datetime(2026, 3, 9, 0, 1, tzinfo=BRT))["sabado"] == datetime(2026, 3, 14, 0, tzinfo=BRT)       # segunda seguinte: próxima semana


def test_fases_no_tempo():
    j = G.semana_alvo(datetime(2026, 3, 2, tzinfo=BRT))
    f = lambda d: G.fase_no_tempo(j, datetime(2026, 3, d[0], d[1], tzinfo=BRT))
    assert [f((5, 12)), f((6, 21)), f((7, 0)), f((7, 23)), f((8, 0)), f((8, 23)), f((9, 0))] == ["escalacao", "pre", "sabado", "sabado", "domingo", "domingo", "apurando"]


def test_drawdown_da_curva_acumulada():
    assert G.drawdown_max([100, -50, -80, 200]) == 130.0 and G.drawdown_max([10, 20]) == 0.0 and G.drawdown_max([-30, 10]) == 30.0


def test_pontuacao_lucro_e_o_fator_principal_e_o_bonus_e_limitado_a_5_pct():
    p = G.pontuar_grafico(fin(150.0, [100, 50]), CAP)
    assert p["liquido"] == 150.0 and 0 < p["bonus"] <= CAP * 0.05 and p["total"] == pytest.approx(150.0 + p["bonus"])
    perfeito = G.pontuar_grafico(fin(500.0, [200, 150, 150]), CAP)              # 10% de retorno, 3 ops, 100% acerto, sem drawdown
    assert perfeito["bonus"] == pytest.approx(250.0) and perfeito["componentes"] == {"R": 1.0, "O": 1.0, "A": 1.0, "C": 1.0}      # teto: 5% de 5.000


def test_prejuizo_nao_ganha_bonus_e_nao_jogado_vale_zero():
    p = G.pontuar_grafico(fin(-100.0, [-60, -40]), CAP)
    assert p["bonus"] == 0.0 and p["total"] == -100.0
    n = G.pontuar_grafico(None, CAP)
    assert n["jogado"] is False and n["total"] == 0.0
    assert G.pontuar_grafico(fin(0.0, []), CAP)["bonus"] == 0.0                  # não operar não rende bônus


def test_aproveitamento_exige_duas_operacoes_e_consistencia_cai_com_drawdown():
    assert G.pontuar_grafico(fin(50.0, [50]), CAP)["aproveitamento"] == 0.0
    assert G.pontuar_grafico(fin(100.0, [100, 100]), CAP)["aproveitamento"] == 1.0
    suave = G.pontuar_grafico(fin(100.0, [60, 40]), CAP)["componentes"]["C"]
    tombo = G.pontuar_grafico(fin(100.0, [300, -200]), CAP)["componentes"]["C"]
    assert suave == 1.0 and tombo < 0.5


def test_bonus_nunca_inverte_o_resultado_financeiro():
    """Mesmo com bônus máximo (5% do capital), quem perdeu mais de 5% do capital em outro gráfico não compensa com 'qualidade' num gráfico lucrativo pequeno."""
    ruim = G.pontuar_grafico(fin(-300.0, [-300]), CAP)["total"]
    otimo_pequeno = G.pontuar_grafico(fin(10.0, [5, 5, 5]), CAP)["total"]
    assert ruim + otimo_pequeno < 0


def clube(totais):
    return G.placar_cla([G.pontuar_grafico(fin(t, [t]), CAP) if t is not None else {"jogado": False} for t in totais], len(totais))


def test_resultado_vitoria_empate_e_anulacao_por_participacao():
    a, b = clube([100, 100, 100, 100, 100]), clube([50, 50, 50, 50, 50])
    assert G.resultado(a, b)["vencedor"] == "a" and G.resultado(b, a)["vencedor"] == "b"
    ausente = clube([200, None, None, None, None])                               # jogou só 20% (mínimo é 60%)
    r = G.resultado(clube([10, 10, 10, 10, 10]), ausente)
    assert r["estado"] == "anulada" and r["vencedor"] is None                    # quem apareceu NÃO ganha por ausência do outro
    assert G.resultado(a, a)["estado"] == "empate"


def test_desempate_por_liquido_depois_drawdown_depois_operacoes():
    base = {"total": 100.0, "liquido": 100.0, "drawdown": 10.0, "ops_lucrativas": 3, "participacao": 100.0}
    assert G.resultado({**base, "liquido": 90.0}, base)["vencedor"] == "b"
    assert G.resultado({**base, "drawdown": 5.0}, base) == {"estado": "vitoria", "vencedor": "a", "criterio": "menor drawdown médio"}
    assert G.resultado({**base, "ops_lucrativas": 2}, base)["vencedor"] == "b"
    assert G.resultado({**base, "total": 120.0, "liquido": 50.0}, base)["vencedor"] == "a"           # a pontuação total vem antes do desempate


def test_divisoes_e_conquistas():
    assert [G.divisao(p) for p in (0, 5, 6, 15, 30, 59, 60, 500)] == ["Bronze", "Bronze", "Prata", "Ouro", "Platina", "Platina", "Diamante", "Diamante"]
    assert G.conquistas({}) == [] and set(G.conquistas({"guerras": 1, "vitorias": 1})) == {"primeira_guerra", "primeira_vitoria"}
    assert {"cinco_vitorias", "tres_seguidas", "guerra_perfeita"} <= set(G.conquistas({"guerras": 6, "vitorias": 5, "melhor_sequencia": 3, "participacao_total": 1}))


def part(liq):
    return G.pontuar_grafico(fin(liq, [liq]), CAP)


def test_suspeitas_par_repetido_outlier_e_resultados_espelhados():
    a = {i: part(200.0) for i in range(8)}
    b = {i: part(-200.0) for i in range(8)}                                      # sempre o oposto: parece combinado
    assert "resultados_espelhados" in G.suspeitas(a, b, CAP, 0)
    assert "par_repetido" in G.suspeitas({0: part(10.0)}, {0: part(5.0)}, CAP, 2) and "par_repetido" not in G.suspeitas({0: part(10.0)}, {0: part(5.0)}, CAP, 1)
    assert "resultado_outlier" in G.suspeitas({0: part(3000.0)}, {0: part(1.0)}, CAP, 0)
    normal_a, normal_b = {i: part(float(i * 7 - 20)) for i in range(8)}, {i: part(float(30 - i * 11)) for i in range(8)}
    assert G.suspeitas(normal_a, normal_b, CAP, 0) == []
