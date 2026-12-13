import gestao_app as GA


def _s(tk, c):
    return {"PETR4": "Petróleo", "VALE3": "Mineração"}.get(tk, "Outros")


def test_montar_distribui_e_alerta():
    ps = [{"id": "PETR4", "classe": "acao", "valor": 800}, {"id": "VALE3", "classe": "acao", "valor": 100},
          {"id": "BTC-USD", "classe": "cripto", "valor": 100}, {"id": "X", "classe": "acao", "valor": 0}]
    r = GA.montar(ps, disponivel=0, setor=_s)
    assert r["total"] == 1000
    assert r["por"]["ativo"][0] == {"nome": "PETR4", "valor": 800, "pct": 80.0}
    assert r["por"]["classe"][0]["nome"] == "Ações"
    assert r["concentracao"]["top1"] == 80.0
    assert r["alertas"]


def test_montar_vazio():
    r = GA.montar([], disponivel=0)
    assert r["total"] == 0 and r["concentracao"] is None and r["alertas"] == []
