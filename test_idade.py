"""Idade mínima (idade.py) e as rotas /comeco e /idade."""
from datetime import date

import pytest

import api.main as API
import banco
import idade as ID
from test_api import cli  # noqa: F401  (mesma conta de teste)

HOJE = date(2026, 12, 26)


@pytest.mark.parametrize("nasc,certo", [
    ((26, 12, 2008), "ok"), ((27, 12, 2008), "menor"), ((1, 1, 1980), "ok"), ((29, 2, 2008), "ok"), ((26, 12, 2026), "menor")])
def test_dezoito_anos_no_dia_do_aniversario(nasc, certo):
    assert ID.situacao(ID.responder({}, *nasc, HOJE), HOJE)["idade"] == certo


@pytest.mark.parametrize("nasc", [(31, 2, 1990), (0, 1, 1990), (1, 13, 1990), (27, 12, 2026), (1, 1, 1900), (1, 1, 2030)])
def test_data_impossivel(nasc):
    with pytest.raises(ValueError):
        ID.responder(None, *nasc, HOJE)


def test_menor_nao_troca_a_resposta_e_volta_quando_faz_18():
    d = ID.responder(None, 10, 5, 2012, HOJE)
    assert d == {"maior": False, "volta": "2030-06-01"}
    assert ID.responder(d, 1, 1, 1980, HOJE) == d
    assert ID.situacao(d, date(2030, 5, 31))["idade"] == "menor" and ID.situacao(d, date(2030, 6, 1)) == {"idade": "falta"}
    assert ID.responder(None, 10, 12, 2010, HOJE)["volta"] == "2029-01-01"


def test_pergunta_uma_vez_e_nao_guarda_a_data(cli):  # noqa: F811
    assert cli.get("/comeco").json()["idade"] == "falta"
    assert cli.post("/idade", json={"dia": 31, "mes": 2, "ano": 1990}).status_code == 400
    assert cli.post("/idade", json={"dia": 5, "mes": 3, "ano": 1990}).json() == {"idade": "ok"}
    assert cli.get("/comeco").json()["idade"] == "ok"
    guardado = [v for v in banco.sis_estado_ler(cli.get("/conta").json()["email"], "idade").items()]
    assert "1990" not in str(guardado) and dict(guardado)["maior"] is True


def test_menor_nao_comeca_o_jogo(cli):  # noqa: F811
    ano = API._agora_brt().year - 14
    assert cli.post("/idade", json={"dia": 5, "mes": 3, "ano": ano}).json()["idade"] == "menor"
    assert cli.post("/idade", json={"dia": 5, "mes": 3, "ano": 1980}).json()["idade"] == "menor"
    assert cli.post("/comeco", json={"feito": "partida1"}).status_code == 403
