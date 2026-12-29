"""Replay no chat do clã: só o clã vê, o placar sai do servidor, abre do lado de quem mandou e não existe envio para amigos."""
import json

import pytest

import api.main as API
import banco
import clan_social as K
import historico_jogos as HJ
import trader_dados as TD
import trader_online_dados as OL
from test_clan_api import como, corpo, limpar  # noqa: F401
from test_clan_servico import db  # noqa: F401


@pytest.fixture
def cla(db, monkeypatch):  # noqa: F811
    """a e b no clã, com um duelo terminado entre os dois; c está fora."""
    monkeypatch.setattr(TD, "escolher_corrida", lambda f, s, banco=None, permitir_demo=False: TD.demo_corrida(f, s))
    monkeypatch.setattr(API, "_exigir_setups", lambda q: None)
    a, b, c = como("u00@x"), como("u01@x"), como("u02@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001", "deposito": 30_000}).status_code == 200
    d = a.post(f"/clas/{cid}/desafios", json={"corrida": "rapida"}).json()["desafios"][0]
    pid = b.post(f"/clas/{cid}/desafios/aceitar", json={"de": "u00@x", "desafio": d["id"]}).json()["id"]
    return a, b, c, cid, pid


def _anota(email, pid, eu=24.1, adv=-15.6):
    doc, _ = HJ.anotar_trade(banco.sis_estado_ler(email, HJ.CHAVE_TRADE), pid, "2026-12-20 11:00", 2, 8, 1, extras={
        "ts": 1766230000, "ativo": "Nuvorim", "res": "vitoria", "eu": {"placar": eu, "pct": 2.41, "setups": []}, "adv": {"placar": adv, "pct": -1.56, "setups": [], "nome": "rival1"}})
    banco.sis_estado_gravar(email, HJ.CHAVE_TRADE, doc)


def _termina(pid, email="u01@x"):
    OL.desistir(pid, email)
    for e in ("u00@x", "u01@x"):
        OL.ler(pid, e, API._agora() + 3600)


def test_manda_no_cla_e_o_cla_assiste(cla):
    a, b, c, cid, pid = cla
    _anota("u00@x", pid)
    assert a.post(f"/trade/batalhas/{pid}/cla").status_code == 404                     # ainda em andamento: nada de mostrar a partida
    _termina(pid)
    r = a.post(f"/trade/batalhas/{pid}/cla")
    assert r.status_code == 200, r.text
    r = b.get(f"/clas/{cid}/chat").json()
    m = r["itens"][-1]
    assert m["replay"] == {"resultado": "vitoria", "eu": 24.1, "adv": -15.6, "ativo": "Nuvorim"} and pid not in json.dumps(m)
    assert m["texto"] == "🎬 Replay em Nuvorim: Vitória, T$ 24,10 contra −T$ 15,60"        # app antigo mostra isto
    v = b.get(f"/clas/{cid}/chat/{m['id']}/replay")
    assert v.status_code == 200, v.text
    d = v.json()
    assert d["tela"]["candles"] and not d["meu"] and d["resultado"] == "vitoria" and d["adv"]["nome"] == "rival1"
    assert set(d["tela"]) == {"candles", "revelados", "mesa", "adversarios", "finais"} and "@" not in v.text       # nada de saldo, estratégia ou e-mail
    assert d["tela"]["finais"] == [{"voce": True, "pct_total": 2.41}, {"voce": False, "pct_total": -1.56}]        # a % do resultado, com a Reta Final 2x
    assert a.get(f"/clas/{cid}/chat/{m['id']}/replay").json()["meu"]
    assert c.get(f"/clas/{cid}/chat/{m['id']}/replay").status_code == 400                  # fora do clã
    r = a.post(f"/trade/batalhas/{pid}/cla")
    assert r.status_code == 400 and "já mandou" in r.json()["detail"]


def test_quem_nao_pode(cla):
    a, b, c, cid, pid = cla
    _termina(pid)
    assert b.post(f"/trade/batalhas/{pid}/cla").status_code == 404                         # não está no histórico dele
    _anota("u02@x", pid)
    assert c.post(f"/trade/batalhas/{pid}/cla").status_code == 400                         # sem clã
    _anota("u00@x", pid)
    assert a.post(f"/trade/batalhas/{pid}/cla").status_code == 200
    mid = b.get(f"/clas/{cid}/chat").json()["itens"][-1]["id"]
    a.post(f"/clas/{cid}/chat/{mid}/remover")
    assert b.get(f"/clas/{cid}/chat/{mid}/replay").status_code == 400                      # removido: ninguém abre mais
    K._ULTIMA_CONSULTA.clear()
    m = b.get(f"/clas/{cid}/chat").json()["itens"][-1]
    assert m["removida"] and "replay" not in m


def test_texto_comum_nao_vira_cartao_falso(cla):
    a, b, _, cid, pid = cla
    a.post(f"/clas/{cid}/chat", json={"texto": "olha", "chave": f"replay|{pid}|vitoria|999999|0|Nuvorim"})
    assert "replay" not in b.get(f"/clas/{cid}/chat").json()["itens"][-1]


def test_nao_existe_envio_para_amigo():
    rotas = [r.path for r in API.app.routes]
    assert [r for r in rotas if "batalhas" in r and "{pid}" in r] == ["/trade/batalhas/{pid}/cla", "/trade/batalhas/{pid}"]
