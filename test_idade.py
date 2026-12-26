"""Idade mínima e modo protegido (idade.py) e as rotas /comeco e /idade."""
from datetime import date

import pytest

import api.main as API
import banco
import idade as ID
from test_api import cli  # noqa: F401  (mesma conta de teste)

HOJE = date(2026, 12, 26)


@pytest.mark.parametrize("nasc,certo", [
    ((26, 12, 2008), {"idade": "ok"}), ((1, 1, 1980), {"idade": "ok"}), ((29, 2, 2008), {"idade": "ok"}),
    ((27, 12, 2008), {"idade": "ok", "protegido": True}), ((26, 12, 2010), {"idade": "ok", "protegido": True}), ((1, 12, 2010), {"idade": "ok", "protegido": True}),
    ((27, 12, 2010), {"idade": "menor", "volta": "2027-01-01"}), ((26, 12, 2026), {"idade": "menor", "volta": "2043-01-01"})])
def test_dezesseis_joga_protegido_e_dezoito_joga_livre(nasc, certo):
    assert ID.situacao(ID.responder({}, *nasc, HOJE), HOJE) == certo


@pytest.mark.parametrize("nasc", [(31, 2, 1990), (0, 1, 1990), (1, 13, 1990), (27, 12, 2026), (1, 1, 1900), (1, 1, 2030)])
def test_data_impossivel(nasc):
    with pytest.raises(ValueError):
        ID.responder(None, *nasc, HOJE)


def test_ninguem_troca_a_resposta_e_a_protecao_acaba_sozinha():
    d = ID.responder(None, 10, 5, 2012, HOJE)
    assert d == {"maior": False, "adulto_em": "2030-06-01"}
    assert ID.responder(d, 1, 1, 1980, HOJE) == d
    assert ID.situacao(d, date(2028, 5, 31)) == {"idade": "menor", "volta": "2028-06-01"}
    assert ID.situacao(d, date(2028, 6, 1)) == ID.situacao(d, date(2030, 5, 31)) == {"idade": "ok", "protegido": True}
    assert ID.situacao(d, date(2030, 6, 1)) == {"idade": "ok"}


def test_resposta_antiga_de_quando_o_minimo_era_18():
    d = {"maior": False, "volta": "2028-02-01"}            # faz 18 em janeiro de 2028: já tem 16
    assert ID.situacao(d, HOJE) == {"idade": "ok", "protegido": True} and ID.situacao({"maior": True, "em": "2026-12-01"}, HOJE) == {"idade": "ok"}


def test_pergunta_uma_vez_e_nao_guarda_a_data(cli):  # noqa: F811
    assert cli.get("/comeco").json()["idade"] == "falta"
    assert cli.post("/idade", json={"dia": 31, "mes": 2, "ano": 1990}).status_code == 400
    assert cli.post("/idade", json={"dia": 5, "mes": 3, "ano": 1990}).json() == {"idade": "ok"}
    assert cli.get("/comeco").json()["idade"] == "ok"
    guardado = banco.sis_estado_ler(cli.get("/conta").json()["email"], "idade")
    assert "1990" not in str(guardado) and guardado["maior"] is True


def test_menor_de_16_so_sai_copia_ou_exclui(cli):  # noqa: F811
    ano = API._agora_brt().year - 14
    assert cli.get("/eu").status_code == 200
    assert cli.post("/idade", json={"dia": 5, "mes": 3, "ano": ano}).json()["idade"] == "menor"
    assert cli.post("/idade", json={"dia": 5, "mes": 3, "ano": 1980}).json()["idade"] == "menor"
    assert cli.post("/comeco", json={"feito": "partida1"}).status_code == 403
    for r in ("/eu", "/social", "/loja", "/mensagens", "/trade/fila"):
        assert cli.get(r).status_code == 403, r
    assert cli.get("/conta").status_code == cli.get("/conta/dados").status_code == cli.get("/comeco").status_code == 200
