"""Caminho da liga: um prêmio a cada 100 troféus, uma vez só, melhorando a cada liga e nunca em TC."""
import pytest
from fastapi.testclient import TestClient

import api.main as API
import caminho_liga as CL
import trofeus as TF

EU = "eu@x.com"


@pytest.fixture
def cli():
    """Conta de teste com a Carteira de verdade (o livro de créditos não é trocado por um de mentira)."""
    import banco
    import contas
    from test_perfil_foto import _contas
    from test_trader_mesa import banco_isolado
    with banco_isolado():
        _contas(banco, EU)
        banco.sis_atualizar_conta("id-" + EU, {"status": "ativa"})
        c = TestClient(API.app)
        c.headers["Authorization"] = f"Bearer {contas.criar_sessao('id-' + EU)}"
        yield c


def test_um_premio_a_cada_100_e_o_portal_no_comeco_de_cada_liga():
    ms = [p["m"] for p in CL.PASSOS]
    assert ms[:40] == list(range(100, 4100, 100)) and ms[40:] == list(range(4200, 6200, 200))
    assert [p["m"] for p in CL.PASSOS if p["portal"]] == [d[2] for d in TF.DIVISOES[1:]]
    for p in CL.PASSOS:
        assert TF.divisao(p["m"])["nivel"] == p["liga"]


def test_os_premios_melhoram_a_cada_liga_e_nunca_dao_tc():
    peso = {"comum": 1, "raro": 2, "epico": 3, "lendario": 4}
    por_liga = {}
    for p in CL.PASSOS:
        pr = p["premio"]
        assert pr["tipo"] in ("ts", "fragmentos", "cofre", "avatar")
        por_liga.setdefault(pr["tipo"], {}).setdefault(p["liga"], []).append(pr["valor"] if "valor" in pr else peso[pr["raridade"]])
    for tipo, ligas in por_liga.items():
        ordem = [ligas[k] for k in sorted(ligas)]
        for a, b in zip(ordem, ordem[1:]):
            assert min(b) >= min(a) and max(b) >= max(a), tipo
            assert tipo == "avatar" or sum(b) / len(b) > sum(a) / len(a), tipo


def test_recorde_da_vida_e_da_temporada():
    d = TF.vazio("2026-11")
    for i in range(50):
        d, _ = TF.registrar(d, "trade", f"p{i}", d["trade"]["t"], 1)
    assert CL.recorde(d) == 1500
    d2, _ = TF.sanear(d, "2026-12")
    assert d2["trade"]["max"] == 0 and CL.recorde(d2) == 1500
    assert CL.da_temporada(d) == 1500 and CL.da_temporada(d2) == 0           # os prêmios do caminho recomeçam com a temporada
    assert CL.recorde(None) == CL.da_temporada(None) == 0


def _trofeus(t):
    import banco
    from api.main import CHAVE_TROFEUS, _temporada
    d = TF.vazio(_temporada())
    d["trade"] = {"t": t, "max": t, "n": 40}
    banco.sis_estado_gravar(EU, CHAVE_TROFEUS, d)


def test_api_resgatar_cada_tipo_uma_vez(cli):
    import tickercoins as TC
    import trader_carteira as TCA
    assert cli.get("/trofeus").json()["caminho"]["prontos"] == 0
    assert cli.post("/trofeus/resgatar", json={"marco": 100}).status_code == 400          # ainda não chegou
    _trofeus(430)
    assert cli.get("/trofeus").json()["caminho"]["prontos"] == 4
    tc, ts, pat = TC.saldo("id-" + EU), TCA.saldo_trade(EU), TCA.situacao(EU)["pat"]
    r = cli.post("/trofeus/resgatar", json={"marco": 100}).json()
    assert (r["tipo"], r["valor"]) == ("ts", 200)
    assert TCA.situacao(EU)["pat"] == pat + 200 and TCA.saldo_trade(EU) == ts              # vai para a Carteira, nunca para o saldo do Trade
    assert r["caminho"]["prontos"] == 3 and r["caminho"]["passos"][0]["pego"]
    assert cli.post("/trofeus/resgatar", json={"marco": 100}).status_code == 400          # uma vez só
    assert TCA.situacao(EU)["pat"] == pat + 200
    r = cli.post("/trofeus/resgatar", json={"marco": 200}).json()
    assert r["tipo"] == "fragmentos" and r["fragmentos"]["n"] == 3
    r = cli.post("/trofeus/resgatar", json={"marco": 300}).json()
    assert r["tipo"] == "cofre" and r["raridade"] == "comum" and sum(bool(r.get(k)) for k in ("ts", "fragmentos", "avatar")) == 1
    assert TCA.situacao(EU)["pat"] == pat + 200 + r.get("ts", 0) and TCA.saldo_trade(EU) == ts
    r = cli.post("/trofeus/resgatar", json={"marco": 400}).json()                         # entrou na Liga Atum
    assert r["tipo"] == "avatar" and r["nome"] == "Arena do Atum"
    assert r["caminho"]["prontos"] == 0 and TC.saldo("id-" + EU) == tc                    # nada de TC
    for m in (150, 500, -100, 99999):
        assert cli.post("/trofeus/resgatar", json={"marco": m}).status_code == 400


def test_api_todos_os_premios_ate_o_fim(cli):
    import tickercoins as TC
    _trofeus(6100)
    tc = TC.saldo("id-" + EU)
    for p in CL.PASSOS:
        r = cli.post("/trofeus/resgatar", json={"marco": p["m"]})
        assert r.status_code == 200, (p, r.text)
        assert r.json().get("nome") or r.json().get("valor") or r.json().get("ts") or r.json().get("fragmentos") or r.json().get("avatar") or r.json().get("golpe"), p
    assert r.json()["caminho"]["prontos"] == 0 and TC.saldo("id-" + EU) == tc


def test_cada_liga_da_a_peca_de_cabeca_dela_uma_vez(cli):
    """A da Sardinha vem no primeiro ponto; as outras, na entrada da liga, junto com o cenário. Não se vendem e só quem ganhou usa."""
    import personagem as PG
    import tickercoins as TC
    cid = "id-" + EU
    assert [CL.CABECAS[m] for m in sorted(CL.CABECAS)] == [c[0] for c in PG.CABECAS_LIGA] and [c[3] for c in PG.CABECAS_LIGA] == [d[1] for d in TF.DIVISOES]
    TC.creditar(cid, 5000, "teste", "teste", "cab:1")
    r = cli.post("/loja/comprar", json={"pid": "av_chapeu_liga_orca", "req": "cab-1"})
    assert r.status_code == 400 and "Liga Orca" in r.text and TC.saldo(cid) >= 5000
    assert "junte 100 troféus" in cli.post("/loja/comprar", json={"pid": "av_chapeu_liga_sardinha", "req": "cab-2"}).text
    assert cli.post("/colecao/usar", json={"id": "av_chapeu_liga_sardinha"}).status_code == 400
    _trofeus(4000)
    for m, peca in CL.CABECAS.items():
        r = cli.post("/trofeus/resgatar", json={"marco": m}).json()
        assert r["avatar"]["item_id"] == f"av_chapeu_{peca}" and r["avatar"]["previa"]["peca"] == peca
        assert r["tipo"] == ("ts" if m == 100 else "avatar")
        assert cli.post("/colecao/usar", json={"id": f"av_chapeu_{peca}"}).json()["personagem"]["chapeu"] == peca
    passos = {p["m"]: p["premio"] for p in cli.get("/trofeus").json()["caminho"]["passos"]}
    assert passos[200].get("cabeca") is None
    import banco
    from api.main import CHAVE_CAMINHO
    banco.sis_estado_gravar(EU, CHAVE_CAMINHO, {**banco.sis_estado_ler(EU, CHAVE_CAMINHO), "temp": "2020-01"})       # outra temporada: só o T$
    passos = {p["m"]: p["premio"] for p in cli.get("/trofeus").json()["caminho"]["passos"]}
    assert not any("cabeca" in p for p in passos.values())
    for m in CL.CABECAS:
        r = cli.post("/trofeus/resgatar", json={"marco": m}).json()
        assert r["tipo"] == "ts" and "avatar" not in r
    assert sum(c["produto_id"].startswith("av_chapeu_liga_") for c in TC.compras(cid)) == 6


def test_home_avisa_quantos_premios_esperam(cli):
    _trofeus(250)
    assert next(r for r in [cli.get(c) for c in ("/home", "/inicio")] if r.status_code == 200).json()["competicao"]["premios"] == 2


def test_home_mostra_o_passe_e_o_cla(cli, monkeypatch):
    """O cartão do Ticker Pass (nível, pontos e prêmios prontos) e o nome do clã no cartão do jogador, mesmo com o clã fechado."""
    import clan_servico as CS
    import passe_batalha as PS
    p = cli.get("/home").json()
    assert p["passe"] == {"nivel": 0, "no_nivel": 0, "pontos_nivel": PS.PONTOS_NIVEL, "prontos": 0} and p["cla"] is None and p["setups"] == 0
    monkeypatch.setattr(API, "_passe_doc", lambda q: {**PS.sanear({}, "t"), "pts": PS.PONTOS_NIVEL * 2 + 3})
    monkeypatch.setattr(CS, "meu_cla", lambda e: {"clan_id": "c1", "cargo": "membro"})
    monkeypatch.setattr(CS, "cla", lambda i: {"nome": "Touros", "brasao": "touro", "estado": "ativo", "publico": False})
    p = cli.get("/home").json()
    assert p["passe"]["nivel"] == 2 and p["passe"]["no_nivel"] == 3 and p["passe"]["prontos"] == 2 and p["cla"] == {"nome": "Touros", "brasao": "touro"}


def test_so_o_resultado_das_partidas_mexe_no_saldo_do_trade():
    """Regra do jogo: T$ de prêmio vai para a Carteira; o saldo do Trade muda só com lucro e prejuízo das operações."""
    import pathlib
    raiz = pathlib.Path(__file__).parent
    usos = [f.name for f in [*raiz.glob("*.py"), raiz / "api" / "main.py"] if not f.name.startswith("test_") and "lancar_trade(" in f.read_text(encoding="utf-8")]
    assert usos == ["trader_carteira.py"]


def test_premio_na_carteira_e_aporte_e_nao_lucro(cli):
    import competicao as C
    import trader_carteira as TCA
    import wallet_game as WG
    assert TCA.premio_ts(EU, "x:1", 500, "Prêmio") and not TCA.premio_ts(EU, "x:1", 500, "Prêmio")
    antes = C.novo_estado("2026-12-01")
    est, n = C.aplicar_creditos(antes, WG.creditos_do_email(EU))
    assert n == 1 and C.patrimonio(est) == C.patrimonio(antes) + 500                      # soma no patrimônio
    assert C.aportes(est) == 500 and WG.resultado_liquido(est) == WG.resultado_liquido(antes)   # e não vira lucro
    assert est["ext"][-1]["m"] == "Prêmio" and est["ext"][-1]["v"] == 500
