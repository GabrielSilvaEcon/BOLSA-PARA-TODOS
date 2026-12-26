"""Economia do jogo: um prêmio por cofre, limite de cofres por dia, prêmios da liga por temporada com o cenário da arena, XP e TC inicial."""
import baus as B
import caminho_liga as CL
import loja_catalogo as LC
import personagem as PG
import tickercoins as TC
import trader_battle as TB
import trofeus as TF
from test_api import EU, cli  # noqa: F401


def _cid():
    import banco
    return banco._selecionar("contas", {"email": EU}, ["id"], limite=1)[0]["id"]


def _trofeus(t, temp=None):
    import api.main as API
    import banco
    banco.sis_estado_gravar(EU, "trofeus", {**TF.vazio(temp or API._temporada()), "trade": {"t": t, "max": t, "n": 5}})


def test_cada_cofre_tem_um_premio_e_o_sorteio_e_fixo():
    for rar, lista in B.PREMIOS.items():
        assert sum(x[2] for x in lista) == 100, rar
        for k in range(300):
            p = B.sortear(f"c{k}", rar)
            assert p == B.sortear(f"c{k}", rar) and (p["tipo"], p.get("valor", p.get("raridade"))) in [x[:2] for x in lista]
    n = [sum(B.sortear(f"x{k}", r)["tipo"] == "avatar" for k in range(4000)) / 40 for r in B.PREMIOS]
    assert all(abs(a - b) < 3 for a, b in zip(n, (3, 12, 30, 50)))


def test_as_chances_mostradas_sao_as_do_sorteio(cli):
    """A tela CHANCES DOS COFRES lê a mesma tabela do sorteio: abrindo muitos cofres, cada prêmio e cada raridade sai na chance anunciada."""
    import api.main as API
    ch = cli.get("/loja").json()["chances"]
    pesos = API._pesos_cofre()
    assert set(ch["premios"]) == set(ch["vitoria"]) == set(B.PREMIOS) and sum(ch["vitoria"].values()) == 100
    n = 20000
    saiu = [TC._sortear_bau("c", f"vit:{k}", pesos) for k in range(n)]
    for r, pct in ch["vitoria"].items():
        assert abs(100 * saiu.count(r) / n - pct) < 1.5, r
    for r, linhas in ch["premios"].items():
        assert sum(x["pct"] for x in linhas) == 100
        abertos = [B.sortear(f"k{k}", r)["tipo"] for k in range(n)]
        for x in linhas:
            assert abs(100 * abertos.count(x["tipo"]) / n - x["pct"]) < 1.5, (r, x)


def test_quatro_cofres_de_vitoria_por_dia():
    doc = {}
    for k in range(4):
        assert B.restam_hoje(doc, "2026-12-24") == 4 - k and B.cofre_vitoria(doc, f"p{k}", "comum", "2026-12-24")
        doc["slots"] = []                                      # abriu: libera o espaço
    assert B.restam_hoje(doc, "2026-12-24") == 0 and not B.cofre_vitoria(doc, "p9", "comum", "2026-12-24")
    assert B.restam_hoje(doc, "2026-12-25") == 4 and B.cofre_vitoria(doc, "p9", "comum", "2026-12-25") and not B.cofre_vitoria(doc, "p9", "comum", "2026-12-25")


def test_cofre_da_api_entrega_so_um_premio_uma_vez(cli, monkeypatch):
    import api.main as API
    import banco
    cli.get("/eu")
    vistos = set()
    monkeypatch.setattr(API, "_agora_brt", lambda: __import__("datetime").datetime(2026, 12, 24, 12, tzinfo=__import__("datetime").timezone.utc))
    for k, (tipo, rar) in enumerate([("fragmentos", "comum"), ("ts", "raro"), ("avatar", "epico")]):
        valor = {"fragmentos": 5, "ts": 600}.get(tipo)
        monkeypatch.setattr(B, "sortear", lambda s, r, t=tipo, v=valor: {"tipo": t, "raridade": "epico"} if t == "avatar" else {"tipo": t, "valor": v})
        banco.sis_estado_gravar(EU, API.CHAVE_COFRES, {"slots": [{"ref": f"trade:{k}", "raridade": rar}], "ids": []})
        antes = TC.saldo(_cid())
        r = cli.post("/loja/bau/0").json()
        achou = {c for c in ("fragmentos", "ts", "avatar") if r.get(c)}
        assert achou == {tipo}, r
        vistos |= achou
        assert TC.saldo(_cid()) == antes and "cartas" not in r and cli.get("/loja").json()["baus"] == []
    assert len(vistos) == 3 and cli.post("/loja/bau").status_code in (404, 405)       # o cofre diário não existe mais


def test_cofre_de_quem_ja_tem_todas_as_pecas_da_tc_e_nunca_ts(cli, monkeypatch):
    """Peça de avatar se compra com TC e T$ evolui setup: T$ no lugar da peça seria vantagem para quem paga."""
    import api.main as API
    import banco
    import trader_carteira as TCA
    cli.get("/eu")
    monkeypatch.setattr(B, "sortear", lambda s, r: {"tipo": "avatar", "raridade": "epico"})
    monkeypatch.setattr(TC, "item_avatar_do_bau", lambda *a, **k: None)
    monkeypatch.setattr(TCA, "premio_ts", lambda *a, **k: (_ for _ in ()).throw(AssertionError("não pode dar T$")))
    antes = TC.saldo(_cid())
    banco.sis_estado_gravar(EU, API.CHAVE_COFRES, {"slots": [{"ref": "trade:x", "raridade": "epico"}], "ids": []})
    r = cli.post("/loja/bau/0").json()
    assert r["tc"] == r["valor"] == B.TC_SEM_PECA and not r.get("ts") and TC.saldo(_cid()) == antes + B.TC_SEM_PECA


def test_premios_da_liga_voltam_na_temporada_e_o_cenario_e_uma_vez_na_vida(cli):
    import banco
    cli.get("/eu")
    _trofeus(450)
    r = cli.post("/trofeus/resgatar", json={"marco": 400}).json()
    assert r["tipo"] == "avatar" and r["item_id"] == "av_cenario_liga_atum" and r["previa"]["peca"] == "liga_atum"
    assert cli.post("/trofeus/resgatar", json={"marco": 400}).status_code == 400
    assert cli.post("/colecao/usar", json={"id": "av_cenario_liga_atum"}).status_code == 200
    assert cli.post("/trofeus/resgatar", json={"marco": 100}).json()["tipo"] == "ts"
    doc = banco.sis_estado_ler(EU, "caminho_liga")
    banco.sis_estado_gravar(EU, "caminho_liga", {**doc, "temp": "2020-01"})            # virou a temporada
    c = {p["m"]: p for p in cli.get("/trofeus").json()["caminho"]["passos"]}
    assert not c[100]["pego"] and c[100]["pode"] and c[400]["premio"] == {"tipo": "ts", "valor": 800} and c[1000]["premio"]["cenario"] == "liga_espada"
    r = cli.post("/trofeus/resgatar", json={"marco": 400}).json()
    assert r["tipo"] == "ts" and r["valor"] == 800
    assert cli.post("/trofeus/resgatar", json={"marco": 100}).status_code == 200
    assert banco.sis_estado_ler(EU, "caminho_liga")["arenas"] == [100, 400]


def test_cenario_de_arena_nao_se_compra_nem_sai_de_cofre(cli):
    cli.get("/eu")
    todos = {i["id"] for i in LC.ITENS_LIGA}
    ids = {i for i in todos if i.startswith("av_cenario_")}
    assert todos - ids == {f"av_chapeu_{c}" for c in CL.CABECAS.values()}
    assert ids == {f"av_cenario_{c}" for c, _ in CL._ARENAS} == {f"av_cenario_{c}" for c in PG.SO_LIGA} and not ids & {i["id"] for i in LC.ITENS_AVATAR}
    assert [PG.SO_LIGA[c] for c, _ in CL._ARENAS] == [d[1] for d in TF.DIVISOES[1:]]
    TC.creditar(_cid(), 2000, "teste", "teste", "eco:1")
    r = cli.post("/loja/comprar", json={"pid": "av_cenario_liga_baleia", "req": "eco-1"})
    assert r.status_code == 400 and "Liga Baleia" in r.text and TC.saldo(_cid()) == 2000
    loja = {i["id"] for i in cli.get("/loja").json()["itens"]}
    assert loja and not loja & todos
    col = {x["id"]: x for a in cli.get("/colecao").json()["abas"] for g in a["grupos"] for x in g["itens"]}
    assert col["av_cenario_liga_orca"]["so_liga"] == "Orca" and not col["av_cenario_liga_orca"]["tem"]


def test_xp_pelo_retorno_cansaco_e_primeira_vitoria():
    assert [next((x for a, x in TB.XP_RETORNO if r > a), 0) for r in (-2, 0, 0.5, 1, 2, 4, 5.1, 80)] == [0, 0, 5, 5, 10, 15, 20, 20]
    assert TB.xp_do_dia(30, True, 0, False) == {"xp": 60, "fator": 1.0, "dobro": True}
    assert TB.xp_do_dia(30, True, 2, True)["xp"] == 30 and TB.xp_do_dia(30, True, 3, True)["xp"] == 15
    assert TB.xp_do_dia(10, False, 9, False) == {"xp": 2, "fator": 0.25, "dobro": False} and TB.xp_do_dia(0, True, 0, False)["xp"] == 0


def test_xp_pago_uma_vez_por_partida(cli):
    import api.main as API
    cli.get("/eu")
    import banco
    q = API.Quem(conta=banco.sis_conta_por_email(EU), email=EU, token="t")
    a = API._pagar_xp(q, "z1", {"xp": 30, "venceu": True})
    assert a["xp"] == 60 and a["dobro"] and API._pagar_xp(q, "z1", {"xp": 30, "venceu": True}) == a
    assert API._pagar_xp(q, "z2", {"xp": 30, "venceu": True})["xp"] == 30 and API._pagar_xp(q, "z3", {"xp": 0})["xp"] == 0


def test_torneios_desligados_e_desafio_do_dia_fora(cli):
    cli.get("/eu")
    assert cli.get("/desafio").status_code == 404 and cli.post("/desafio/jogar").status_code == 404
    assert cli.post("/torneio/inscrever").status_code == 409 and cli.post("/torneio/hora/entrar").status_code == 409
    hm = cli.get("/home").json()
    assert "desafio" not in hm and set(hm["torneio"]) == {"aberto", "segundos", "inscrito"} and hm["competicao"]["divisao"]["nome"] == "Sardinha"


def test_tc_inicial_uma_vez_na_vida(cli):
    cli.get("/eu")
    cid, antes = _cid(), TC.saldo(_cid())
    TC.boas_vindas(cid), TC.boas_vindas(cid)
    assert TC.saldo(cid) == antes + TC.CFG_PADRAO["inicio"] == antes + 100


def test_catalogo_sem_preco_fora_da_faixa():
    assert LC.validar() == []
