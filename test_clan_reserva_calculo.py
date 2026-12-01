"""Reserva do Clã · motor de cálculo: conversão da Selic, vigência, rendimento por intervalo, divisão 90/10, juros compostos e conservação de centavos."""
import random
from decimal import ROUND_HALF_EVEN, Decimal

import pytest

import clan_reserva_calculo as RC

DIA = 86400
T0 = 1_700_006_400            # segunda 00:00 UTC (qualquer instante serve; a semana é T0..T0+7 dias)
SEMANA = (T0, T0 + 7 * DIA)
TAXA_10 = [{"vigencia": T0 - DIA, "taxa_aa": "0.10"}]


def conta(capital, entrada=T0, saida=None, eventos=None):
    return {"capital_inicial": capital if entrada <= T0 else 0, "eventos": ([(entrada, capital)] if entrada > T0 else []) + (eventos or []), "entrada": entrada, "saida": saida}


def esperado(capital_cent, dias, taxa_aa):
    return Decimal(capital_cent) * ((1 + Decimal(taxa_aa)) ** (Decimal(dias) / 365) - 1)


# ------------------------------------------------------------------ conversão da taxa
def test_taxa_do_periodo_nao_e_a_taxa_anual_dividida_por_52():
    assert RC.taxa_periodo("0.10", 365) == pytest.approx(Decimal("0.10"), abs=Decimal("1e-40"))             # 365 dias = a própria taxa anual
    sete = RC.taxa_periodo("0.10", 7)
    assert sete == pytest.approx(Decimal("0.0018295380282"), abs=Decimal("1e-12"))                            # valor conhecido de 1,10^(7/365) − 1
    assert sete < Decimal("0.10") / 52                                                                        # e é menor que a divisão simples (0,0019231)
    assert RC.taxa_periodo("0.1475", 0) == 0
    assert RC.selic_pct_para_fracao("14.75") == Decimal("0.1475")


def test_capitalizar_os_dias_do_ano_recompõe_a_taxa_anual():
    f = (1 + RC.taxa_periodo("0.1475", 100)) * (1 + RC.taxa_periodo("0.1475", 265))
    assert f - 1 == pytest.approx(Decimal("0.1475"), abs=Decimal("1e-40"))


# ------------------------------------------------------------------ vigência da taxa
def test_taxa_vigente_usa_a_ultima_conhecida_e_nunca_inventa():
    taxas = [{"vigencia": 100, "taxa_aa": "0.10"}, {"vigencia": 500, "taxa_aa": "0.12"}]
    assert RC.taxa_vigente(taxas, 100) == Decimal("0.10") and RC.taxa_vigente(taxas, 499) == Decimal("0.10")
    assert RC.taxa_vigente(taxas, 500) == Decimal("0.12") and RC.taxa_vigente(taxas, 10**9) == Decimal("0.12")      # sem taxa nova: vale a última válida
    with pytest.raises(RC.SemTaxa):
        RC.taxa_vigente(taxas, 99)                                                                              # antes da primeira vigência: não inventa
    with pytest.raises(RC.SemTaxa):
        RC.fechar_periodo({"a": conta(1000000)}, *SEMANA, [{"vigencia": SEMANA[1] + 1, "taxa_aa": "0.1"}])


def test_troca_de_taxa_no_meio_da_semana_aplica_cada_taxa_so_nos_seus_dias():
    troca = T0 + 3 * DIA                                                  # 3 dias a 10% e 4 dias a 12%
    taxas = [{"vigencia": T0 - DIA, "taxa_aa": "0.10"}, {"vigencia": troca, "taxa_aa": "0.12"}]
    r = RC.rendimento_conta(conta(10_000_00), *SEMANA, taxas)
    quer = esperado(10_000_00, 3, "0.10") + esperado(10_000_00, 4, "0.12")
    assert r["rendimento"] == pytest.approx(quer, abs=Decimal("1e-30"))
    assert r["rendimento"] != pytest.approx(esperado(10_000_00, 7, "0.12"), abs=Decimal("0.01"))               # não retroage a taxa nova
    assert r["dias_participacao"] == 7 and r["capital_tempo"] == 7 * 10_000_00


# ------------------------------------------------------------------ rendimento por intervalo (entrada, resgate, saída)
def test_entrada_no_meio_da_semana_rende_so_os_dias_de_permanencia():
    entrada = T0 + 4 * DIA                                                # 3 dias dentro da semana
    r = RC.rendimento_conta(conta(5_000_00, entrada=entrada), *SEMANA, TAXA_10)
    assert r["rendimento"] == pytest.approx(esperado(5_000_00, 3, "0.10"), abs=Decimal("1e-30"))
    assert r["dias_participacao"] == 3


def test_resgate_parcial_muda_o_capital_a_partir_do_instante_do_resgate():
    c = conta(10_000_00, eventos=[(T0 + 2 * DIA, 6_000_00)])              # 2 dias com 10.000 e 5 dias com 6.000
    r = RC.rendimento_conta(c, *SEMANA, TAXA_10)
    assert r["rendimento"] == pytest.approx(esperado(10_000_00, 2, "0.10") + esperado(6_000_00, 5, "0.10"), abs=Decimal("1e-30"))
    assert r["capital_tempo"] == 2 * 10_000_00 + 5 * 6_000_00


def test_saida_no_meio_da_semana_para_de_render_e_de_participar():
    r = RC.rendimento_conta(conta(8_000_00, saida=T0 + 2 * DIA + DIA // 2), *SEMANA, TAXA_10)             # 2,5 dias
    assert r["rendimento"] == pytest.approx(esperado(8_000_00, Decimal("2.5"), "0.10"), abs=Decimal("1e-30"))
    assert r["dias_participacao"] == Decimal("2.5")


def test_horario_conta_nao_so_o_dia():
    meio = RC.rendimento_conta(conta(1_000_00, entrada=T0 + 6 * DIA + 12 * 3600), *SEMANA, TAXA_10)           # entrou 12 h antes do fim
    assert meio["dias_participacao"] == Decimal("0.5")


# ------------------------------------------------------------------ divisão 90/10
def test_divisao_90_10_individual_pelo_capital_e_dividendo_igual_para_todos():
    contas = {"ana": conta(10_000_00), "bia": conta(30_000_00), "caio": conta(60_000_00)}
    f = RC.fechar_periodo(contas, *SEMANA, TAXA_10)
    W = int(esperado(100_000_00, 7, "0.10").to_integral_value(rounding=ROUND_HALF_EVEN))
    a = f["auditoria"]
    assert a["W"] == W and a["individual_total"] == int(Decimal(W) * Decimal("0.9")) and a["dividendos_total"] == W - a["individual_total"]
    c = f["contas"]
    assert sum(x["individual"] + x["dividendo"] for x in c.values()) == W                                      # nenhum centavo nasce nem some
    assert c["ana"]["individual"] * 3 == pytest.approx(c["bia"]["individual"], abs=2)                          # individual proporcional ao capital (1:3:6)
    assert c["caio"]["individual"] == pytest.approx(c["ana"]["individual"] * 6, abs=3)
    assert max(x["dividendo"] for x in c.values()) - min(x["dividendo"] for x in c.values()) <= 1              # dividendo igual (a diferença é de no máximo 1 centavo do arredondamento)


def test_dividendo_nao_depende_do_tamanho_do_deposito():
    f = RC.fechar_periodo({"pequeno": conta(1_000_00), "grande": conta(500_000_00)}, *SEMANA, TAXA_10)
    d = f["contas"]
    assert abs(d["pequeno"]["dividendo"] - d["grande"]["dividendo"]) <= 1
    assert d["grande"]["individual"] > 400 * d["pequeno"]["individual"]


def test_dividendo_pondera_pelo_tempo_de_participacao_e_nao_pelo_capital():
    contas = {"cheia": conta(10_000_00), "metade": conta(10_000_00, entrada=T0 + int(3.5 * DIA)), "grande_curta": conta(900_000_00, entrada=T0 + int(3.5 * DIA))}
    f = RC.fechar_periodo(contas, *SEMANA, TAXA_10)
    d = {k: v["dividendo"] for k, v in f["contas"].items()}
    assert d["cheia"] == pytest.approx(2 * d["metade"], abs=1)                                                # presença de 7 dias vale o dobro de 3,5
    assert d["metade"] == pytest.approx(d["grande_curta"], abs=1)                                             # o mesmo tempo, o mesmo dividendo, mesmo com 90x o capital


def test_percentuais_sao_configuraveis():
    a = RC.fechar_periodo({"x": conta(10_000_00), "y": conta(10_000_00)}, *SEMANA, TAXA_10, pct_individual=100)["auditoria"]
    assert a["dividendos_total"] == 0 and a["individual_total"] == a["W"]
    b = RC.fechar_periodo({"x": conta(10_000_00), "y": conta(10_000_00)}, *SEMANA, TAXA_10, pct_individual=70)["auditoria"]
    assert b["individual_total"] == int(Decimal(b["W"]) * Decimal("0.7"))


def test_teto_opcional_por_conta_limita_o_rendimento():
    sem = RC.rendimento_conta(conta(100_000_00), *SEMANA, TAXA_10)["rendimento"]
    f = RC.fechar_periodo({"x": conta(100_000_00)}, *SEMANA, TAXA_10, teto_pct_conta="0.0005")
    assert f["auditoria"]["W"] == 50_00 and f["auditoria"]["W"] < sem                                          # 0,05% de 100.000,00 = 50,00


# ------------------------------------------------------------------ juros compostos (reinvestimento semana a semana)
def test_reinvestir_todo_rendimento_semana_a_semana_recompoe_o_juro_composto():
    capital, inicio = 100_000_00, T0
    for sem in range(52):
        ini = inicio + sem * 7 * DIA
        f = RC.fechar_periodo({"a": {"capital_inicial": capital, "eventos": [], "entrada": ini - 10 * DIA, "saida": None}}, ini, ini + 7 * DIA, TAXA_10, pct_individual=100)
        capital += f["contas"]["a"]["individual"]                                                              # reinveste 100% do rendimento
    alvo = Decimal(100_000_00) * (1 + Decimal("0.10")) ** (Decimal(364) / 365)
    assert abs(Decimal(capital) - alvo) <= 52                                                                  # 52 fechamentos: no máximo 1 centavo de arredondamento cada


# ------------------------------------------------------------------ conservação, determinismo e ordem
def test_soma_paga_e_exatamente_o_rendimento_em_muitos_cenarios_aleatorios():
    rnd = random.Random(2026)
    for _ in range(200):
        n = rnd.randint(1, 20)
        contas = {}
        for k in range(n):
            ent = T0 + rnd.randint(-5, 6) * DIA + rnd.randint(0, 86399)
            sai = None if rnd.random() < .7 else T0 + rnd.randint(1, 7) * DIA
            if sai is not None and sai <= max(ent, T0):
                sai = None
            cap = rnd.randint(1_00, 5_000_000_00)
            ev = [(T0 + rnd.randint(1, 6) * DIA, rnd.randint(1_00, cap))] if rnd.random() < .3 and ent <= T0 else []
            contas[f"c{k:02d}"] = {"capital_inicial": cap if ent <= T0 else 0, "eventos": ([(ent, cap)] if ent > T0 else []) + ev, "entrada": ent, "saida": sai}
        taxas = [{"vigencia": T0 - DIA, "taxa_aa": "0.1075"}] + ([{"vigencia": T0 + rnd.randint(1, 6) * DIA, "taxa_aa": "0.1050"}] if rnd.random() < .5 else [])
        f = RC.fechar_periodo(contas, *SEMANA, taxas, pct_individual=rnd.choice([90, 90, 80, 100]))
        out = f["contas"]
        assert sum(v["individual"] + v["dividendo"] for v in out.values()) == f["auditoria"]["W"]
        assert all(isinstance(v["individual"], int) and v["individual"] >= 0 and isinstance(v["dividendo"], int) and v["dividendo"] >= 0 for v in out.values())
        assert sum(v["individual"] for v in out.values()) == f["auditoria"]["individual_total"]


def test_resultado_nao_depende_da_ordem_das_contas_e_e_reproduzivel():
    contas = {f"c{k}": conta(1_000_00 * (k + 1), entrada=T0 + k * 3600) for k in range(9)}
    a = RC.fechar_periodo(contas, *SEMANA, TAXA_10)
    b = RC.fechar_periodo(dict(reversed(list(contas.items()))), *SEMANA, TAXA_10)
    assert a == b and a == RC.fechar_periodo(contas, *SEMANA, TAXA_10)


def test_maior_resto_reparte_sem_sobrar_nem_faltar():
    r = RC.maior_resto(100, {"a": Decimal(1), "b": Decimal(1), "c": Decimal(1)})
    assert sum(r.values()) == 100 and sorted(r.values()) == [33, 33, 34] and r["a"] == 34                      # o resto vai para o menor id
    assert RC.maior_resto(0, {"a": Decimal(1)}) == {"a": 0} and RC.maior_resto(5, {"a": Decimal(0)}) == {"a": 0}


def test_sem_contas_ou_periodo_invalido():
    f = RC.fechar_periodo({}, *SEMANA, TAXA_10)
    assert f["auditoria"]["W"] == 0 and f["contas"] == {}
    with pytest.raises(ValueError):
        RC.fechar_periodo({}, SEMANA[1], SEMANA[0], TAXA_10)


def test_teto_total_limita_a_emissao_e_a_divisao_vale_sobre_o_w_limitado():
    f = RC.fechar_periodo({"x": conta(100_000_00), "y": conta(100_000_00)}, *SEMANA, TAXA_10, teto_total=1_000)
    a = f["auditoria"]
    assert a["W_bruto"] > 1_000 and a["W"] == 1_000 and a["individual_total"] == 900 and a["dividendos_total"] == 100
    assert sum(v["individual"] + v["dividendo"] for v in f["contas"].values()) == 1_000
