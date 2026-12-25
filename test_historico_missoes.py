"""Histórico de partidas (historico_jogos.py) e as rotas /jogos/historico e /missoes."""
import historico_jogos as HJ
from test_api import cli  # noqa: F401  (mesma conta de teste)


def test_anotar_trade_sem_duplicar():
    d, m = HJ.anotar_trade({}, "p1", "2026-11-20 10:00", 1, 12.34, None, "corrida", 150.0, 1.5, 70)
    assert m and d["itens"][0]["modo"] == "solo" and d["itens"][0]["pos"] is None and d["itens"][0]["pontos"] == 12.3
    d, m = HJ.anotar_trade(d, "p1", "2026-11-20 10:05", 1, 5)
    assert not m and len(d["itens"]) == 1
    d, _ = HJ.anotar_trade(d, "p2", "2026-11-20 11:00", 3, -4, 1)
    assert d["itens"][0]["id"] == "p2" and d["itens"][0]["modo"] == "online"


def test_montar_junta_os_dois_jogos():
    trade = {"itens": [{"id": "p2", "em": "2026-11-20 11:00", "modo": "online", "n": 3, "pos": 1, "pontos": 8.0},
                       {"id": "p1", "em": "2026-11-20 10:00", "modo": "solo", "n": 1, "pos": None, "pontos": 3.0}]}
    placar = {"trade": {"hist": [{"id": "velho", "em": "2026-11-01 09:00", "pts": 5.0, "pos": 2, "n": 2}]},
              "ticker": {"hist": [{"id": "on1", "em": "2026-11-19 20:00", "r": "v", "modo": "online"}]}}
    tk = [{"id": "s1", "ts": "2026-11-20T12:00:00", "modo": "solo", "final": "derrota", "placar": {"jogador": 1, "adversario": 2},
           "rodadas": [{"jog": "PETR4", "adv": "VALE3", "nome_jog": "Petrobras", "nome_adv": "Vale", "ind": "roe", "venc": "adversario"}]}]
    r = HJ.montar(trade, placar, tk)
    assert [h["id"] for h in r["trade"]] == ["p2", "p1", "velho"]
    assert r["trade"][0]["resultado"] == "vitoria" and r["trade"][1]["resultado"] is None and r["trade"][2]["resultado"] == "derrota"
    assert [h["id"] for h in r["ticker"]] == ["s1", "on1"] and r["ticker"][1]["resultado"] == "vitoria"
    assert r["ticker"][0]["rodadas"][0]["jog"] == "Petrobras"
    assert r["resumo"]["trade"]["total"] == 3 and r["resumo"]["trade"]["melhor"] == 8.0 and r["resumo"]["ticker"]["vitoria"] == 1


def test_rotas(cli):
    h = cli.get("/jogos/historico")
    assert h.status_code == 200 and {"trade", "ticker", "resumo"} <= set(h.json())
    m = cli.get("/missoes").json()
    assert len(m["estudo"]["dia"]) == 3 and m["estudo"]["semana"]["alvo"] > 0
    assert {x["periodo"] for x in m["carteira"]} <= {"dia", "semana", "especial"}


def test_eventos_e_glossario(cli):
    e = cli.get("/eventos")
    assert e.status_code == 200 and {"campanhas", "bau", "desafio", "recompensas"} <= set(e.json()) and "passe" not in e.json()
    g = cli.get("/ajuda/glossario").json()["termos"]
    assert len(g) > 20 and all(t["oque"] for t in g)


def test_carteira_historico_e_conquistas(cli):
    h = cli.get("/carteira/historico")
    assert h.status_code == 200 and {"itens", "resumo"} <= set(h.json())
    c = cli.get("/carteira/conquistas")
    assert c.status_code == 200 and "total" in c.json()


def test_batalhas_so_duelos_com_placar_e_setups():
    d, _ = HJ.anotar_trade({}, "solo", "2026-12-20 10:00", 1, 3)
    d, _ = HJ.anotar_trade(d, "p1", "2026-12-20 11:00", 2, 8, 1, extras={"ts": 1766230000, "ativo": "PETR4", "res": "vitoria", "trofeus": 30,
                           "eu": {"placar": 24.1, "setups": [["martelo", 2]]}, "adv": {"placar": -15.6, "setups": [], "nome": "aline_bull"}})
    d, _ = HJ.anotar_trade(d, "p2", "2026-12-20 12:00", 2, -4, 2)
    r = HJ.batalhas(d, {})
    assert [x["id"] for x in r["itens"]] == ["p2", "p1"]                            # a mais nova primeiro, e o treino fica fora
    assert r["resumo"] == {"vitoria": 1, "empate": 0, "derrota": 1}
    assert r["itens"][1]["ativo"] == "PETR4" and r["itens"][1]["adv"]["nome"] == "aline_bull" and r["itens"][1]["trofeus"] == 30
    assert HJ.batalhas(None, None) == {"itens": [], "resumo": {"vitoria": 0, "empate": 0, "derrota": 0}}


def test_rota_batalhas_nao_mostra_email(cli, monkeypatch):
    import json

    import api.main as M
    d, _ = HJ.anotar_trade({}, "p1", "2026-12-20 11:00", 2, 8, 1, extras={"ts": 1766230000, "ativo": "PETR4", "res": "vitoria", "trofeus": 30,
                           "eu": {"placar": 24.1, "setups": [["martelo", 2]]}, "adv": {"placar": -15.6, "setups": [["engolfo_alta", 1]], "nome": "aline_bull", "avatar_img": ""}})
    ler = M.banco.sis_estado_ler
    monkeypatch.setattr(M.banco, "sis_estado_ler", lambda e, c, *a, **k: json.loads(json.dumps(d)) if c == HJ.CHAVE_TRADE else ler(e, c, *a, **k))
    r = cli.get("/trade/batalhas")
    assert r.status_code == 200 and "@" not in r.text
    it = r.json()["itens"][0]
    assert it["eu"]["setups"][0]["id"] == "martelo" and it["eu"]["setups"][0]["nivel"] == 2 and it["eu"]["setups"][0]["nome"] == "Martelo"
    assert cli.get("/trade/batalhas/nao-existe").status_code in (400, 404)


def test_pagina_do_convite(cli):
    for lg, imagem in (("pt-BR", "pt-BR.jpg"), ("en", "en.jpg"), ("es", "es.jpg"), ("pt-PT", "pt-PT.jpg")):
        r = cli.get(f"/jogar?idioma={lg}")
        assert r.status_code == 200 and r.headers["content-language"] == lg and imagem in r.text and "og:image" in r.text
        f = cli.get(f"/jogar/{imagem}")
        assert f.status_code == 200 and f.headers["content-type"] == "image/jpeg" and len(f.content) > 10_000
    assert cli.get("/jogar/../main.py").status_code == 404 and cli.get("/jogar/main.py").status_code == 404
