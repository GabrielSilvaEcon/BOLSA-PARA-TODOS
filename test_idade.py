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


def test_faixa_da_loja_so_aperta():
    adulto = {"maior": True, "em": "2026-12-01"}
    d15, d17 = ID.sinal_da_loja(adulto, 15, HOJE), ID.sinal_da_loja(adulto, 17, HOJE)
    assert ID.situacao(d15, HOJE) == {"idade": "menor", "loja": True} and ID.situacao(d17, HOJE) == {"idade": "ok", "protegido": True}
    assert ID.sinal_da_loja(d15, None, HOJE) == adulto                       # a loja passou a dizer 18 ou mais
    protegido = {"maior": False, "adulto_em": "2027-06-01", "pode": True}
    assert ID.situacao(ID.sinal_da_loja(protegido, None, HOJE), HOJE) == {"idade": "ok", "protegido": True}      # nunca afrouxa
    antes = ID.sinal_da_loja(None, 17, HOJE)                                 # chegou antes da resposta: a pergunta continua e o sinal fica
    assert ID.situacao(antes, HOJE) == {"idade": "falta"}
    assert ID.situacao(ID.responder(antes, 1, 1, 1990, HOJE), HOJE) == {"idade": "ok", "protegido": True}


def test_faixa_da_loja_no_servidor(cli):  # noqa: F811
    cli.post("/idade", json={"dia": 5, "mes": 3, "ano": 1990})
    assert cli.post("/idade/loja", json={"ate": 15}).json() == {"idade": "menor", "loja": True}
    assert cli.get("/eu").status_code == 403 and cli.get("/comeco").json()["idade"] == "menor"
    assert cli.post("/idade/loja", json={"ate": None}).json() == {"idade": "ok"} and cli.get("/eu").status_code == 200
    assert cli.post("/idade/loja", json={"ate": -1}).status_code == 422


def test_app_ads(cli):  # noqa: F811
    r = cli.get("/app-ads.txt")
    assert r.status_code == 200 and r.text.startswith("google.com, pub-9792078855903775, DIRECT") and r.headers["content-type"].startswith("text/plain")
    assert cli.get("/", follow_redirects=False).headers["location"] == "/jogar"
