"""Desafio X1 pelo bate-papo do clã: um aberto por membro, some sem sinal de quem desafiou, o primeiro que aceita joga e a partida começa para os dois."""
import threading

import pytest

import api.main as API
import banco
import clan_desafios as CDF
import trader_dados as TD
import trader_online_dados as OL
from test_clan_api import como, corpo, limpar  # noqa: F401
from test_clan_servico import db  # noqa: F401


@pytest.fixture
def cla(db, monkeypatch):
    monkeypatch.setattr(TD, "escolher_corrida", lambda f, s, banco=None, permitir_demo=False: TD.demo_corrida(f, s))
    monkeypatch.setattr(API, "_exigir_setups", lambda q: None)
    a, b, c = como("u00@x"), como("u01@x"), como("u02@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    for i, m in enumerate((b, c)):
        assert m.post(f"/clas/{cid}/entrar", json={"chave": f"entrada-00{i}", "deposito": 30_000}).status_code == 200
    return a, b, c, f"/clas/{cid}/desafios", cid


def test_desafio_aparece_para_o_cla_e_quem_aceita_joga(cla):
    a, b, c, url, _ = cla
    r = a.post(url, json={"corrida": "rapida"})
    assert r.status_code == 200, r.text
    meu = r.json()["desafios"][0]
    assert meu["meu"] and meu["corrida"] == "rapida" and 170 < meu["resta"] <= 180 and meu["desde"].endswith("Z")
    assert a.post(url, json={"corrida": "rapida"}).status_code == 400                       # um por vez
    visto = b.get(url).json()
    assert not visto["desafios"][0]["meu"] and visto["desafios"][0]["de"] == banco._h_conta("u00@x") and visto["comecou"] is None
    pedido = {"de": "u00@x", "desafio": meu["id"]}
    assert a.post(url + "/aceitar", json=pedido).status_code == 400                         # o próprio
    r = b.post(url + "/aceitar", json=pedido)
    assert r.status_code == 200, r.text
    pid = r.json()["id"]
    r = a.get(url).json()
    assert r["comecou"] == pid and r["desafios"] == []                                      # quem desafiou fica sabendo
    for x in (a, b):
        t = x.get(f"/trade/salas/{pid}").json()
        assert t["estado"] == "jogo" and t["tela"]["multi"] is True
    r = c.post(url + "/aceitar", json=pedido)
    assert r.status_code == 400 and "primeiro" in r.json()["detail"]
    assert c.get(url).json()["desafios"] == []
    OL.desistir(pid, "u00@x")
    assert a.get(url).json()["comecou"] is None                                             # saiu da partida: não é chamado de volta


def test_cancelar_vencer_e_sumir_sem_sinal(cla, monkeypatch):
    a, b, _, url, cid = cla
    t = [1_000_000.0]
    monkeypatch.setattr(CDF.time, "time", lambda: t[0])
    did = a.post(url, json={"corrida": "rapida"}).json()["desafios"][0]["id"]
    t[0] += 14
    assert len(b.get(url).json()["desafios"]) == 1
    t[0] += 5
    assert b.get(url).json()["desafios"] == []                                              # o app de quem desafiou fechou
    assert b.post(url + "/aceitar", json={"de": "u00@x", "desafio": did}).status_code == 400
    a.get(url)
    assert len(b.get(url).json()["desafios"]) == 1                                          # voltou
    t[0] += 170
    assert a.get(url).json()["desafios"] == [] and not banco._cfg_prefixo(f"cdf|{cid}|")    # passou dos 3 minutos: apagado
    did = a.post(url, json={"corrida": "vivo"}).json()["desafios"][0]["id"]
    assert a.post(url + "/cancelar").json()["desafios"] == []
    assert b.post(url + "/aceitar", json={"de": "u00@x", "desafio": did}).status_code == 400
    assert OL.partida_ativa("u00@x") is None and OL.partida_ativa("u01@x") is None


def test_so_membros_sem_bloqueio_e_com_modo_valido(cla):
    a, b, _, url, _ = cla
    fora = como("u05@x")
    assert a.post(url, json={"corrida": "longa"}).status_code == 400
    did = a.post(url, json={}).json()["desafios"][0]["id"]
    pedido = {"de": "u00@x", "desafio": did}
    assert fora.get(url).status_code == 400 and fora.post(url, json={}).status_code == 400 and fora.post(url + "/aceitar", json=pedido).status_code == 400
    banco.cfg_gravar(f"blq|{banco._h_conta('u00@x')}|{banco._h_conta('u01@x')}", {"em": "x"})
    assert b.get(url).json()["desafios"] == [] and b.post(url + "/aceitar", json=pedido).status_code == 400


def test_se_a_partida_nao_comecar_ninguem_fica_preso(cla, monkeypatch):
    a, b, _, url, _ = cla
    did = a.post(url, json={}).json()["desafios"][0]["id"]
    pedido = {"de": "u00@x", "desafio": did}
    certo = OL.iniciar

    def quebra(*x, **k):
        raise OL.ErroSala("sem gráfico agora")
    monkeypatch.setattr(OL, "iniciar", quebra)
    assert b.post(url + "/aceitar", json=pedido).status_code == 400
    assert OL.partida_ativa("u00@x") is None and OL.partida_ativa("u01@x") is None
    monkeypatch.setattr(OL, "iniciar", certo)
    assert b.post(url + "/aceitar", json=pedido).status_code == 200                         # o desafio continua valendo


def test_dois_aceites_ao_mesmo_tempo_abrem_uma_partida_so(cla):
    a, _, _, url, cid = cla
    did = a.post(url, json={}).json()["desafios"][0]["id"]
    saida, largada = [], threading.Barrier(2)

    def vai(e):
        largada.wait()
        try:
            saida.append(CDF.aceitar(cid, e, "u00@x", did, API._agora())["id"])
        except CDF.ErroDesafio as x:
            saida.append(x)
    ts = [threading.Thread(target=vai, args=(e,)) for e in ("u01@x", "u02@x")]
    [x.start() for x in ts]; [x.join() for x in ts]
    assert sorted(type(x).__name__ for x in saida) == ["ErroDesafio", "str"]
    assert len(banco._selecionar("tb_partidas", {}, ["id"])) == 1
