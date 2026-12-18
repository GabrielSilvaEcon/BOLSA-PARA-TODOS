import importlib


def test_loja_vende_candles_e_fundos():
    m = importlib.import_module("api.main")
    assert "velas" in m.KINDS_LOJA and "fundo_batalha" in m.KINDS_LOJA
    assert "tema" not in m.KINDS_LOJA and "moldura" not in m.KINDS_LOJA
