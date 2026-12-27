"""Pontuação nova do Trade Game: linhas confirmadas multiplicam o lucro (e reduzem o prejuízo)."""
import trader_battle as TB
import trader_leitura as TL


def _lt(*itens, tol=0.05, plena=100.0):
    return {"tol": tol, "plena": plena, "itens": [{"tipo": "nivel", "papel": pa, "preco": pr, "ok": ok} for pa, pr, ok in itens]}


def test_exemplo_do_preco_100_suporte_90():
    b = TL.bonus_linhas(_lt(("suporte", 90.0, True)), 100.0)
    assert b["pct"] == 10.0
    assert TL.aplicar_bonus(200.0, b["pct"], b["alivio_pct"]) == 220.0     # lucro +10%
    assert TL.aplicar_bonus(-200.0, b["pct"], b["alivio_pct"]) == -200.0   # prejuízo: sem acertar a direção, fica igual


def test_linha_errada_desconta_e_nao_alcancada_nao_conta():
    b = TL.bonus_linhas(_lt(("suporte", 90.0, True), ("resistencia", 105.0, False), ("rompimento", 110.0, None)), 100.0)
    assert b["pct"] == 5.0                                               # +10 −5, rompimento não testado
    assert TL.bonus_linhas(_lt(("suporte", 90.0, True), ("resistencia", 105.0, False), ("rompimento", 110.0, None)), 100.0, cripto=True)["pct"] == 2.5
    assert TL.aplicar_bonus(100.0, -10.0) == 90.0                        # só linhas erradas tiram do lucro


def test_distancia_para_de_render_em_2_atr():
    assert TL.bonus_linhas(_lt(("suporte", 70.0, True), plena=8.0), 100.0)["pct"] == 8.0
    assert TL.bonus_linhas(_lt(("suporte", 70.0, False), plena=8.0), 100.0)["pct"] == -8.0


def test_teto_de_30_por_cento_nos_dois_lados():
    b = TL.bonus_linhas(_lt(("suporte", 70.0, True), ("resistencia", 130.0, True)), 100.0)
    assert b["pct"] == 30.0 and b["teto"]
    assert TL.bonus_linhas(_lt(("suporte", 70.0, False), ("resistencia", 130.0, False)), 100.0)["pct"] == -30.0


def test_linhas_contraditorias_no_mesmo_nivel_se_anulam():
    b = TL.bonus_linhas(_lt(("suporte", 90.0, True), ("rompimento", 90.02, False)), 100.0)
    assert b["pct"] == 0.0 and all(x["anulada"] for x in b["linhas"]), b
    assert b["pct"] == 0.0 and all(x["anulada"] for x in b["linhas"])


def test_linha_repetida_na_mesma_zona_vale_uma_vez():
    b = TL.bonus_linhas(_lt(("suporte", 90.0, True), ("suporte", 90.03, True)), 100.0)
    assert b["pct"] == 10.0 and [x["duplicada"] for x in b["linhas"]] == [False, True]
    assert TL.bonus_linhas(_lt(("suporte", 90.0, True), ("suporte", 85.0, True)), 100.0)["pct"] == 25.0      # zonas diferentes somam


def test_posicao_invalida_nao_pontua_nem_desconta():
    for papel, preco in (("suporte", 110.0), ("resistencia", 90.0), ("rompimento", 100.03)):
        for ok in (True, False):
            b = TL.bonus_linhas(_lt((papel, preco, ok)), 100.0)
            assert b["pct"] == 0.0 and b["linhas"][0]["invalida"]


def test_limite_por_tipo_na_estrategia():
    m = TB.validar_marcas({"niveis": [{"preco": 10 + i, "papel": "suporte"} for i in range(4)] + [{"preco": 20 + i, "papel": "rompimento"} for i in range(3)]})
    papeis = [n["papel"] for n in m["niveis"]]
    assert papeis.count("suporte") == 2 and papeis.count("rompimento") == 1


def test_acertar_a_direcao_soma_5_por_cento_dentro_do_teto():
    assert TL.bonus_linhas(None, 100.0, direcao_ok=True)["pct"] == 5.0
    assert TL.bonus_linhas(None, 100.0)["pct"] == 0.0
    b = TL.bonus_linhas(_lt(("suporte", 70.0, True)), 100.0, direcao_ok=True)
    assert b["pct"] == 30.0 and b["teto"] and b["direcao_ok"]


def test_alivio_no_prejuizo_so_com_direcao_certa_e_linhas_positivas():
    b = TL.bonus_linhas(_lt(("suporte", 90.0, True)), 100.0, direcao_ok=True)          # linhas +10, direção +5 = 15
    assert b["alivio_pct"] == 15.0 and TL.aplicar_bonus(-200.0, b["pct"], b["alivio_pct"]) == -170.0
    b = TL.bonus_linhas(_lt(("suporte", 70.0, True)), 100.0, direcao_ok=True)          # total 30, alívio capado em 15
    assert b["alivio_pct"] == 15.0
    assert TL.bonus_linhas(None, 100.0, direcao_ok=True)["alivio_pct"] == 0.0           # só a direção não alivia
    assert TL.bonus_linhas(_lt(("suporte", 90.0, True)), 100.0)["alivio_pct"] == 0.0    # linhas certas, direção errada
    assert TL.bonus_linhas(_lt(("suporte", 90.0, False)), 100.0, direcao_ok=True)["alivio_pct"] == 0.0


def test_rompimento_que_o_preco_nao_alcanca_desconta_e_o_resultado_diz_o_lado():
    """O aviso da tela promete isso: só suporte e resistência ficam de fora da conta quando o preço nem chega."""
    parado = [{"h": 100.5, "l": 99.5, "c": 100.0}] * 5
    marcas = {"niveis": [{"preco": 105.0, "papel": "rompimento"}, {"preco": 108.0, "papel": "resistencia"}]}
    lt = TL.avaliar_desenhos(marcas, 0, parado, 100.0, 1.0)
    assert [x["ok"] for x in lt["itens"]] == [False, None]
    assert [x["bonus_pct"] < 0 for x in TL.bonus_linhas(lt, 100.0)["linhas"]] == [True, False]
    b = TL.bonus_linhas(_lt(("rompimento", 105.0, True), ("rompimento", 95.0, True)), 100.0)
    assert [x["acima"] for x in b["linhas"]] == [True, False]
