"""Os planos do app antigo não se compram mais pelo servidor do jogo."""
from test_api import cli  # noqa: F401  (fixture)


def test_compra_antiga_nao_existe(cli):
    assert cli.get("/planos").json()["pagamento"] is False
    assert cli.post("/planos/assinar", json={"plano": "plus"}).status_code == 404
    assert cli.post("/planos/verificar").status_code == 404
