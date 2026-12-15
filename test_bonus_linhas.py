"""Pontuação nova do Trade Game: linhas confirmadas multiplicam o lucro (e reduzem o prejuízo)."""
import trader_battle as TB
import trader_leitura as TL


def _lt(*itens, tol=0.05):
    return {"tol": tol, "itens": [{"tipo": "nivel", "papel": pa, "preco": pr, "ok": ok} for pa, pr, ok in itens]}


def test_exemplo_do_preco_100_suporte_90():
    b = TL.bonus_linhas(_lt(("suporte", 90.0, True)), 100.0)
    assert b["pct"] == 10.0
    assert TL.aplicar_bonus(200.0, b["pct"]) == 220.0          # lucro +10%
    assert TL.aplicar_bonus(-200.0, b["pct"]) == -180.0        # prejuízo −10%


def test_so_conta_linha_confirmada_e_cripto_vale_metade():
    lt = _lt(("suporte", 90.0, True), ("resistencia", 105.0, False), ("rompimento", 110.0, None))
    assert TL.bonus_linhas(lt, 100.0)["pct"] == 10.0
    assert TL.bonus_linhas(lt, 100.0, cripto=True)["pct"] == 5.0


def test_teto_de_30_por_cento():
    b = TL.bonus_linhas(_lt(("suporte", 70.0, True), ("resistencia", 120.0, True)), 100.0)
    assert b["pct"] == 30.0 and b["teto"]


def test_linhas_contraditorias_no_mesmo_nivel_se_anulam():
    b = TL.bonus_linhas(_lt(("suporte", 90.0, True), ("rompimento", 90.02, False)), 100.0)
    assert b["pct"] == 0.0 and all(x["anulada"] for x in b["linhas"])


def test_limite_por_tipo_na_estrategia():
    m = TB.validar_marcas({"niveis": [{"preco": 10 + i, "papel": "suporte"} for i in range(4)] + [{"preco": 20 + i, "papel": "rompimento"} for i in range(3)]})
    papeis = [n["papel"] for n in m["niveis"]]
    assert papeis.count("suporte") == 2 and papeis.count("rompimento") == 1


def test_acertar_a_direcao_soma_5_por_cento_dentro_do_teto():
    import trader_leitura as TL
    assert TL.bonus_linhas(None, 100.0, direcao_ok=True)["pct"] == 5.0
    assert TL.bonus_linhas(None, 100.0)["pct"] == 0.0
    leit = {"tol": 0.1, "itens": [{"tipo": "nivel", "papel": "suporte", "preco": 70.0, "ok": True}]}
    b = TL.bonus_linhas(leit, 100.0, direcao_ok=True)
    assert b["pct"] == 30.0 and b["teto"] and b["direcao_ok"]
