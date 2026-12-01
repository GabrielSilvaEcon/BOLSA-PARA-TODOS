"""Endpoints da Reserva do Clã: só o dono mexe na própria Reserva; operações idempotentes; erros de regra viram 400."""
import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import clan_reserva as R
from test_clan_reserva import ANTES, db, entrar  # noqa: F401


@pytest.fixture
def cli(db):
    API.app.dependency_overrides[API.quem] = lambda: API.Quem(conta={"email": "a@x", "id": "a@x"}, email="a@x", token="t")
    yield TestClient(API.app)
    API.app.dependency_overrides.clear()


def test_sem_login_nao_entra():
    assert TestClient(API.app).get("/clas/k1/reserva").status_code == 401


def test_resumo_extrato_e_operacoes_idempotentes(cli):
    entrar("k1", "a@x", 100_000)
    r = cli.get("/clas/k1/reserva").json()
    assert r["minha"]["capital"] == 100_000 and "email" not in str(r["cla"]) and r["cla"]["contas"] == 1
    assert r["selic"]["taxa_aa"] == "0.10" and r["selic"]["fonte"] == "teste"
    assert len(cli.get("/clas/k1/reserva/extrato").json()["itens"]) == 1
    for _ in range(3):
        x = cli.post("/clas/k1/reserva/resgatar", json={"chave": "clique-0001", "valor": 20_000})
        assert x.status_code == 200
    assert cli.get("/clas/k1/reserva").json()["minha"]["capital"] == 80_000
    assert cli.post("/clas/k1/reserva/resgatar", json={"chave": "clique-0002", "valor": 79_000}).status_code == 400    # fura o saldo mínimo
    assert cli.post("/clas/k1/reserva/resgatar", json={"chave": "x", "valor": 1}).status_code == 400                    # sem identificador válido
    assert cli.post("/clas/k1/reserva/reinvestir-auto", json={"ligado": True}).json()["reinvestir"] is True


def test_nao_ve_nem_mexe_na_reserva_de_outro(cli):
    entrar("k1", "b@x", 100_000)
    assert cli.get("/clas/k1/reserva").json()["minha"]["aberta"] is False
    assert cli.post("/clas/k1/reserva/sacar", json={"chave": "clique-0003"}).status_code == 400
    assert R.resumo("k1", "b@x")["capital"] == 100_000
