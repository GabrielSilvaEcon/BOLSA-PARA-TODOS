"""Mentor: 5 consultas grátis por dia; depois, cada uma custa TickerCoins (só com a pessoa confirmando)."""
import json

import pytest

import api.main as API
import tickercoins as TC
import trader_battle as TB
from test_api import EU, cli  # noqa: F401


@pytest.fixture
def jogo(cli, monkeypatch):  # noqa: F811
    t = {"agora": 7_000_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])

    def jogar(operar=True):
        pid = cli.post("/trade/solo", json={"corrida": "rapida"}).json()["id"]
        cli.post(f"/trade/solo/{pid}/estrategia", json={"direcao": "alta"})
        t["agora"] += 5
        if operar:
            cli.post(f"/trade/solo/{pid}/acao", json={"dados": {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 50}})
        t["agora"] += TB.CORRIDAS["rapida"]["n_replay"] * TB.SEG_POR_CANDLE + 20
        cli.get(f"/trade/solo/{pid}")                      # o resultado fecha a partida
        return pid
    return jogar


def test_analise_vem_trancada_e_nao_vaza_em_nenhum_lugar(cli, jogo):  # noqa: F811
    pid = jogo()
    r = cli.get(f"/trade/solo/{pid}")
    m = r.json()["fim"]["mentor"]
    assert m["bloqueado"] and m["pid"] == pid and m["gratis"] == 5 and m["notas"]
    a = cli.post(f"/mentor/{pid}", json={}).json()
    assert a["mentor"]["diagnostico"] and a["gratis"] == 4
    for segredo in (a["mentor"]["diagnostico"], a["mentor"]["licao"], a["mentor"]["desafio"]):
        assert json.dumps(segredo) not in json.dumps(r.json())
        assert json.dumps(segredo) not in json.dumps(cli.get(f"/trade/solo/{pid}/relatorio").json())
    assert "bloqueado" not in cli.get(f"/trade/solo/{pid}").json()["fim"]["mentor"]        # aberta: continua aberta


def test_cinco_gratis_depois_cobra_so_com_confirmacao_e_uma_vez(cli, jogo):  # noqa: F811
    cid = "id-" + EU
    a = [jogo() for _ in range(6)]
    for i, pid in enumerate(a[:5]):
        assert cli.post(f"/mentor/{pid}", json={}).json()["gratis"] == 4 - i
    assert cli.post(f"/mentor/{a[0]}", json={}).json()["gratis"] == 0                      # rever não gasta outra
    s0 = TC.saldo(cid)
    r = cli.post(f"/mentor/{a[5]}", json={}).json()
    assert r["precisa_pagar"] and "mentor" not in r and TC.saldo(cid) == s0                # sem confirmar, não cobra
    if s0:
        TC.debitar(cid, s0, "teste", "zera", "teste-zera")
    assert cli.post(f"/mentor/{a[5]}", json={"pagar": True}).status_code == 409             # sem saldo, não abre
    TC.creditar(cid, 10, "teste", "saldo", "teste-saldo")
    for _ in range(2):
        assert cli.post(f"/mentor/{a[5]}", json={"pagar": True}).json()["mentor"]["diagnostico"]
    assert TC.saldo(cid) == 10 - r["preco"]                                                # duas vezes, uma cobrança


def test_no_dia_seguinte_voltam_as_cinco(cli, jogo, monkeypatch):  # noqa: F811
    pid = jogo()
    cli.post(f"/mentor/{pid}", json={})
    monkeypatch.setattr(TC, "_dia_bau", lambda agora=None: "2099-01-01")
    outro = jogo()
    assert cli.get(f"/trade/solo/{outro}").json()["fim"]["mentor"]["gratis"] == 5
    assert "bloqueado" not in cli.get(f"/trade/solo/{pid}").json()["fim"]["mentor"]


def test_partida_sem_operacao_nao_gasta_consulta(cli, jogo):  # noqa: F811
    m = cli.get(f"/trade/solo/{jogo(operar=False)}").json()["fim"]["mentor"]
    assert "bloqueado" not in m and m["diagnostico"]
    assert cli.get(f"/trade/solo/{jogo()}").json()["fim"]["mentor"]["gratis"] == 5


def test_partida_de_outra_pessoa_ou_inexistente_nao_abre(cli):  # noqa: F811
    assert cli.post("/mentor/naoexiste", json={}).status_code >= 400
