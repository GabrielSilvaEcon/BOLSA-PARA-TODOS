"""O resultado da partida vale para todos e ninguém o contorna: sair não apaga a derrota, parado não vence, empate é empate e dois amigos
não acumulam prêmios sem fim."""
import pytest

import api.main as API
import banco
import bots as BOTS
import trader_battle as TB
import trader_online_dados as OL
import trofeus as TF
from test_social_api import dois  # noqa: F401

A, B = "ana@x.com", "bia@x.com"


@pytest.fixture
def jogo(dois, monkeypatch):  # noqa: F811
    t = {"a": 6_500_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["a"])
    monkeypatch.setattr(API, "_exigir_setups", lambda q: None)
    for e in (A, B):
        d = API._trof_doc(e)
        d["trade"].update(t=200, max=200)
        banco.sis_estado_gravar(e, API.CHAVE_TROFEUS, d)
    return dois[0], dois[1], t


def duelo(ana, bia, t):
    ana.post("/trade/fila", json={"corrida": "rapida"})
    t["a"] += 1
    pid = bia.post("/trade/fila", json={"corrida": "rapida"}).json()["id"]
    for c in (ana, bia):
        assert c.post(f"/trade/salas/{pid}/estrategia", json={"direcao": "alta"}).status_code == 200
    return pid


def contra_bot(ana, t):
    pid = ana.post("/trade/fila", json={"corrida": "rapida"}).json()["id"]
    t["a"] += BOTS.BOT_ESPERA_S + 1
    ana.get("/trade/fila")
    t["a"] += TB.T_ANALISE_S + 1                        # a largada passa sozinha: ninguém confirma nada antes da partida
    assert ana.get(f"/trade/salas/{pid}").json()["fase"] == "replay"
    return pid


def operar(c, pid, direcao="alta", aid="1"):
    r = c.post(f"/trade/salas/{pid}/acao", json={"dados": {"aid": aid, "tipo": "mercado", "direcao": direcao, "q": 1}})
    assert r.status_code == 200, r.text


def ate_o_fim(c, pid, t):
    for _ in range(400):
        t["a"] += 2
        v = c.get(f"/trade/salas/{pid}").json()
        if v.get("fase") == "fim":
            return v["fim"]
    raise AssertionError("a partida não terminou")


def trofeus(email):
    return API._trof_doc(email)["trade"]["t"]


@pytest.mark.parametrize("como", ["fecha_o_app", "desiste"])
def test_quem_sai_recebe_o_resultado_assim_que_a_partida_acaba(jogo, como):
    ana, bia, t = jogo
    pid = duelo(ana, bia, t)
    t["a"] += 5
    operar(bia, pid)                                     # só a Bia opera: ela vence
    if como == "desiste":
        assert ana.post(f"/trade/salas/{pid}/desistir").status_code == 200
        assert OL.partida_ativa(A, t["a"]) is None       # livre para jogar outra
    fim = ate_o_fim(bia, pid, t)
    assert fim["trofeus"]["resultado"] == "vitoria"
    assert trofeus(A) == 180 and trofeus(B) == 230       # sem a Ana voltar ao jogo
    ate_o_fim(bia, pid, t)
    ana.get("/trofeus")
    assert trofeus(A) == 180 and trofeus(B) == 230       # e uma vez só
    assert OL.pendentes(A) == [] and OL.pendentes(B) == []


def test_sair_contra_o_bot_lanca_a_derrota_quando_a_pessoa_volta(jogo):
    ana, _, t = jogo
    pid = contra_bot(ana, t)
    ana.post(f"/trade/salas/{pid}/desistir")
    t["a"] += 3600
    ana.get("/trofeus")
    d = OL._row(pid)["dados"]["p"]
    assert d["fase"] == "fim" and any(BOTS.eh_bot(a["jogador"]) for a in d["acoes"])     # o bot jogou a partida até o fim
    assert trofeus(A) == 180


def test_a_vitoria_de_quem_caiu_tambem_e_paga(jogo):
    ana, bia, t = jogo
    pid = duelo(ana, bia, t)
    t["a"] += 5
    operar(ana, pid)
    ate_o_fim(bia, pid, t)
    assert trofeus(A) == 230 and len(banco.sis_estado_ler(A, API.CHAVE_COFRES)["slots"]) == 1


def test_os_dois_sumiram_e_cada_um_acerta_ao_voltar(jogo):
    ana, bia, t = jogo
    pid = duelo(ana, bia, t)
    t["a"] += 5
    operar(ana, pid)
    t["a"] += 7200
    bia.post("/trade/fila", json={"corrida": "rapida"})
    assert trofeus(B) == 180
    ana.get("/trofeus")
    assert trofeus(A) == 230


def test_parado_nunca_vence(jogo):
    ana, _, t = jogo
    for _ in range(4):
        fim = ate_o_fim(ana, contra_bot(ana, t), t)
        assert fim["trofeus"]["resultado"] in ("derrota", "empate") and not fim["trofeus"]["cofre"]
        t["a"] += 5
    assert trofeus(A) <= 200


def test_resultado_igual_e_empate_para_os_dois(jogo):
    ana, bia, t = jogo
    pid = duelo(ana, bia, t)
    ate_o_fim(ana, pid, t)
    fim = bia.get(f"/trade/salas/{pid}").json()["fim"]
    assert {x["pos"] for x in fim["placar"]} == {1} and fim["trofeus"]["resultado"] == "empate" and fim["trofeus"]["cofre"] is None
    assert trofeus(A) == trofeus(B) == 200
    d = banco.jogos_placar_ler(API.contas.ator_de(banco.sis_conta_por_email(A)))
    assert d["trade"]["vitorias"] == 0 and d["trade"]["partidas"] == 1
    h = ana.get("/jogos/historico").json()
    assert "'resultado': 'empate'" in str(h)


def test_contra_a_mesma_pessoa_so_tres_duelos_por_dia_valem_premio(jogo):
    ana, bia, t = jogo
    fins = []
    for _ in range(TF.DUELOS_MESMO_ADV + 2):
        pid = duelo(ana, bia, t)
        t["a"] += 5
        operar(ana, pid)
        fins.append(ate_o_fim(ana, pid, t))
        t["a"] += 5
    tr = [f["trofeus"] for f in fins]
    assert [x["delta"] for x in tr[3:]] == [0, 0] and all(x["delta"] > 0 for x in tr[:3])
    assert all(x["resultado"] == "vitoria" for x in tr) and all(x.get("sem_premio") == 3 and not x["cofre"] and not x["passe"] for x in tr[3:])
    assert len(banco.sis_estado_ler(A, API.CHAVE_COFRES)["slots"]) == 3


def test_o_limite_contra_a_mesma_pessoa_recomeca_no_dia_seguinte():
    d = {"adv": {"dia": "2026-01-01", "n": {"x": 9}}}
    assert TF.duelo_vale(d, "x", "2026-01-02") and d["adv"] == {"dia": "2026-01-02", "n": {"x": 1}}
