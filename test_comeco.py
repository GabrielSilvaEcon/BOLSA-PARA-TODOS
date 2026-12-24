"""Começo de jogo da conta nova (comeco.py) e as rotas /comeco."""
import pytest

import comeco as CO
import personagem as PG
import setups as SU
from test_api import cli  # noqa: F401  (mesma conta de teste)


def test_etapas_andam_uma_por_vez_e_nunca_voltam():
    d = CO.sanear(None, veterano=False)
    assert d == {"etapa": "partida1", "cofre": None}
    with pytest.raises(ValueError):
        CO.concluir(d, "cofre", "x")                                  # não dá para abrir o cofre sem vencer a partida 1
    with pytest.raises(ValueError):
        CO.concluir(d, "fim", "x")
    for e in CO.ETAPAS[:-1]:
        d = CO.concluir(d, e, "agora")
    assert d == {"etapa": "fim", "cofre": "agora"}
    assert CO.concluir(d, "cofre", "depois") == d                     # abrir de novo não muda nada
    assert CO.sanear(None, veterano=True)["etapa"] == "fim"
    assert CO.sanear({"etapa": "mesa"}, veterano=True)["etapa"] == "mesa"   # quem está no meio continua do meio


def test_kit_e_setups_do_cofre_existem_e_sao_gratis():
    for campo, ids in CO.KIT.items():
        pecas = PG._ids(campo)
        assert all(pecas[i]["preco_tc"] == 0 and pecas[i]["disponivel"] for i in ids)
    assert PG.validar({**PG.PADRAO, "cabelo": CO.KIT["cabelo"][0], "oculos": CO.KIT["oculos"][1]})
    assert [s["id"] for s in CO.tela(CO.sanear(None, False))["setups"]] == list(SU.INICIAIS)


def test_conta_nova_vai_do_treino_ao_jogo(cli):  # noqa: F811
    r = cli.get("/comeco").json()
    assert r["etapa"] == "partida1" and r["ativo"] and r["ts"] == 10_000 and len(r["setups"]) == 3
    feito = lambda e: cli.post("/comeco", json={"feito": e})          # noqa: E731
    assert feito("cofre").status_code == 409
    assert feito("partida1").json()["etapa"] == "cofre"
    assert feito("cofre").json()["etapa"] == "avatar"
    assert feito("cofre").json()["etapa"] == "avatar"                 # repetir (rede caiu) não anda nem dá de novo
    assert feito("avatar").status_code == 409                         # sem avatar criado não passa
    assert cli.post("/perfil/personagem", json={"personagem": {**PG.PADRAO, "cabelo": r["kit"]["cabelo"][1]}}).status_code == 200
    assert feito("avatar").json()["etapa"] == "mesa"
    assert feito("mesa").status_code == 409                           # a mesa precisa dos 3 setups
    cli.post("/setups/montar")
    assert feito("mesa").json()["etapa"] == "partida2"
    r = feito("partida2").json()
    assert r["etapa"] == "fim" and not r["ativo"]
    assert cli.get("/comeco").json()["etapa"] == "fim"


def test_quem_ja_tinha_avatar_nao_passa_pelo_comeco(cli):  # noqa: F811
    cli.post("/perfil/personagem", json={"personagem": PG.PADRAO})
    assert not cli.get("/comeco").json()["ativo"]
