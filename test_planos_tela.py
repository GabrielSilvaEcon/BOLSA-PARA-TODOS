import planos_tela as PT


def test_montar_planos():
    r = PT.montar({"plano": "plus", "dias": 12}, limite=lambda p, r: {"gratuito": 1, "plus": 2, "premium": 3}[p], precos={"plus": 9.9})
    assert r["meu"] == "plus" and r["dias"] == 12
    assert [p["id"] for p in r["planos"]] == ["gratuito", "plus", "premium"]
    assert r["planos"][1]["preco"] == 9.9 and r["planos"][2]["preco"] is None
    assert r["planos"][2]["recursos"][0]["valor"] == 3


def test_sem_assinatura():
    r = PT.montar({}, limite=lambda p, r: 0)
    assert r["meu"] == "gratuito"
