"""Recordes pessoais na conta: fica sempre o maior de cada um; chaves e valores estranhos são ignorados."""
import importlib


def test_juntar_fica_o_maior_e_ignora_lixo():
    M = importlib.import_module("api.main")
    r = M._recordes_juntar({"lucro_partida": 100.0, "seq_mesa": 4}, {"lucro_partida": 80, "seq_mesa": 6, "patrimonio": 5000, "hack": 9, "seq_aprender": -1})
    assert r == {"lucro_partida": 100.0, "seq_mesa": 6.0, "patrimonio": 5000.0}
    assert M._recordes_juntar({}, {"lucro_partida": 1e13}) == {}
