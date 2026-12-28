"""Ataques reais contra o servidor: pedidos ao mesmo tempo, endereço falso, inundação, banco fora do ar."""
import random
import threading
import time
from collections import Counter

import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import passe_batalha as PS
import tickercoins as TC
import travas
from test_regras_resultado import A, B, ate_o_fim, duelo, jogo, operar, trofeus  # noqa: F401
from test_social_api import dois  # noqa: F401


@pytest.fixture
def banco_lento(monkeypatch):
    """Uma demora pequena entre ler e gravar, como na internet: sem trava, é aqui que os pedidos se atropelam."""
    ler = banco.sis_estado_ler

    def f(*a, **k):
        r = ler(*a, **k)
        time.sleep(random.random() * .015)
        return r
    monkeypatch.setattr(banco, "sis_estado_ler", f)


def juntos(n, fn):
    out, largada = [None] * n, threading.Barrier(n)

    def g(i):
        largada.wait()
        out[i] = fn(i)
    ts = [threading.Thread(target=g, args=(i,)) for i in range(n)]
    [t.start() for t in ts]
    [t.join() for t in ts]
    return out


def q_de(email):
    return API.Quem(conta=banco.sis_conta_por_email(email), email=email, token="")


def test_missao_e_passe_nao_pagam_em_dobro(dois, banco_lento):  # noqa: F811
    q = q_de(A)
    for _ in range(4):
        d = API._cb_doc(A)
        d["dia"].update(partidas=3, vitorias=2, seq=2, resg=[])
        banco.sis_estado_gravar(A, API.CHAVE_CB, d)
        banco.sis_estado_gravar(A, API.CHAVE_PASSE, {**API._passe_doc(q), "pts": 0})
        r = juntos(8, lambda i: dois[0].post("/batalha/missoes/resgatar", json={"id": "vencer2"}).status_code)
        assert API._passe_doc(q)["pts"] == 20 and Counter(r)[200] == 1
    banco.sis_estado_gravar(A, API.CHAVE_PASSE, {**API._passe_doc(q), "pts": 0, "ids": []})
    juntos(8, lambda i: API._passe_somar(q, f"trade:p{i}", "vitoria"))
    assert API._passe_doc(q)["pts"] == PS.PONTOS["vitoria"] * 8


def test_saldo_do_trade_nao_duplica_nem_perde(dois, banco_lento):  # noqa: F811
    s = API.TCA.saldo_trade(A)
    juntos(8, lambda i: API.TCA.lancar_trade(A, f"k{i}", 100.0))
    assert API.TCA.saldo_trade(A) == s + 800
    juntos(8, lambda i: API.TCA.lancar_trade(A, "igual", 100.0))
    assert API.TCA.saldo_trade(A) == s + 900


def test_loja_e_cofre_ao_mesmo_tempo(dois, banco_lento):  # noqa: F811
    cid = "id-" + A
    p = min((x for x in TC.produtos() if (x.get("efeito") or {}).get("kind") in API.KINDS_LOJA and x.get("preco", 0) > 0), key=lambda x: x["preco"])
    if TC.saldo(cid) < p["preco"]:
        TC.creditar(cid, p["preco"] - TC.saldo(cid), "teste", "teste", "t1")
    s = TC.saldo(cid)
    assert s < 2 * p["preco"]
    r = juntos(8, lambda i: dois[0].post("/loja/comprar", json={"pid": p["id"], "req": f"r{i}"}).status_code)
    assert Counter(r)[200] == 1 and TC.saldo(cid) == s - p["preco"] and TC.conferir_saldo(cid)["ok"]
    API._cofre_vitoria(q_de(A), "trade:zz")
    r = juntos(8, lambda i: dois[0].post("/loja/bau/0"))
    assert sum(1 for x in r if x.status_code == 200 and x.json().get("novo")) == 1


def test_valores_forjados_na_jogada_sao_ignorados(jogo):  # noqa: F811
    ana, bia, t = jogo
    pid = duelo(ana, bia, t)
    t["a"] += 5
    ruim = lambda **d: ana.post(f"/trade/salas/{pid}/acao", json={"dados": {"aid": str(d)[:20], "tipo": "mercado", "direcao": "alta", "q": 1, **d}}).status_code  # noqa: E731
    assert ruim(q=1e9) == ruim(q=-5) == ruim(q=0) == 400
    assert ruim(pnl=99999, pontos=99999, jogador=B, preco=0.01, n_rev=999) == 200
    ac = API.OL._row(pid)["dados"]["p"]["acoes"]
    assert [a["jogador"] for a in ac] == [A] and "pnl" not in ac[0] and ac[0]["n_rev"] < 100
    assert abs(next(x["pontos"] for x in ate_o_fim(ana, pid, t)["placar"] if x["voce"])) < 1000
    antes = trofeus(A), API.TCA.saldo_trade(A)
    juntos(8, lambda i: ana.get(f"/trade/salas/{pid}").status_code)
    assert (trofeus(A), API.TCA.saldo_trade(A)) == antes


def test_endereco_falso_nao_escapa_do_limite_nem_trava_outra_pessoa(dois):  # noqa: F811
    API._TENTATIVAS.clear()
    c = TestClient(API.app)

    def entrar(i, email="n@x.com", senha="errada", real="9.9.9.9"):
        return c.post("/auth/entrar", json={"email": email, "senha": senha}, headers={"x-forwarded-for": f"8.8.8.{i}, {real}"}).status_code
    assert Counter(entrar(i, f"n{i}@x.com") for i in range(20)) == {401: 10, 429: 10}
    banco.sis_atualizar_conta("id-" + B, {"senha_hash": API.contas.seg.hash_senha("Senha-Boa-123")})
    assert entrar(1, B, "Senha-Boa-123", "7.7.7.7") == 200


def test_inundacao_e_freada_por_conta(dois, monkeypatch):  # noqa: F811
    monkeypatch.setattr(API, "GERAL_CONTA", (30, 60.0))
    API._JANELAS.clear()
    assert Counter(dois[0].get("/trade/saldo").status_code for _ in range(40)) == {200: 30, 429: 10}
    assert dois[1].get("/trade/saldo").status_code == 200                      # a outra conta não sente


def test_lista_de_rotas_fechada_e_banco_fora_do_ar_vira_aviso(dois, monkeypatch):  # noqa: F811
    c = TestClient(API.app)
    assert {c.get(u).status_code for u in ("/docs", "/redoc", "/openapi.json")} == {404}

    def caiu(*a, **k):
        raise banco.ErroBanco("fora")
    monkeypatch.setattr(banco, "_selecionar", caiu)
    r = dois[0].get("/trofeus")
    assert r.status_code == 503 and "reconectando" in r.json()["detail"]


def test_toda_rota_que_muda_a_conta_espera_a_vez():
    soltas = [r.path for r in API.app.routes if set(getattr(r, "methods", None) or ()) & {"POST", "PUT", "DELETE"} and not hasattr(r.endpoint, "__wrapped__")]
    assert soltas == ["/auth/entrar"]


def test_trava_e_reentrante_e_recusa_fila_longa():
    with travas.de("x"), travas.de("x"):
        pass
    with travas.de("y", 1), pytest.raises(travas.Ocupada), travas.de("y", 1):
        pass
    assert not travas._travas


def test_trofeus_pesam_o_adversario_e_o_confronto_direto_conta(jogo):  # noqa: F811
    ana, bia, t = jogo
    d = API._trof_doc(B)
    d["trade"].update(t=600, max=600)
    banco.sis_estado_gravar(B, API.CHAVE_TROFEUS, d)
    pid = duelo(ana, bia, t)
    t["a"] += 5
    operar(ana, pid)
    fim = ate_o_fim(ana, pid, t)["trofeus"]
    assert fim["delta"] == 40 and trofeus(B) in (570, 571)                     # 400 de diferença: +10 para quem venceu e o favorito perde mais (a conta usa os troféus do momento)
    assert fim["revanche"]["placar"]
