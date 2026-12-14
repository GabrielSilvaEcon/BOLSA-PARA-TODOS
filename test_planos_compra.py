"""Compra do plano pelo app (Mercado Pago, o mesmo do app antigo)."""
import pagamentos as PAG
from test_api import cli, EU  # noqa: F401  (fixture)


def test_sem_chave_nao_vende(cli, monkeypatch):
    monkeypatch.setattr(PAG, "ligado", lambda: False)
    assert cli.get("/planos").json()["pagamento"] is False
    assert cli.post("/planos/assinar", json={"plano": "plus", "periodo": "mensal"}).status_code == 503
    assert cli.post("/planos/verificar").json()["liberadas"] == []


def test_assinar_devolve_o_link_do_servidor(cli, monkeypatch):
    monkeypatch.setattr(PAG, "ligado", lambda: True)
    pedidos = []

    def criar(email, plano, periodo):
        pedidos.append((email, plano, periodo))
        return {"link": "https://mp.exemplo/pagar", "valor": 9.9, "plano": plano, "periodo": periodo}
    monkeypatch.setattr(PAG, "criar_cobranca", criar)
    j = cli.post("/planos/assinar", json={"plano": "plus", "periodo": "anual"}).json()
    assert j["link"].startswith("https://") and pedidos == [(EU, "plus", "anual")]


def test_plano_invalido_vira_erro_claro(cli, monkeypatch):
    monkeypatch.setattr(PAG, "ligado", lambda: True)

    def criar(*a):
        raise PAG.ErroPagamento("Plano ou período inválido.")
    monkeypatch.setattr(PAG, "criar_cobranca", criar)
    r = cli.post("/planos/assinar", json={"plano": "ouro", "periodo": "mensal"})
    assert r.status_code == 400 and "inválido" in r.json()["detail"]
