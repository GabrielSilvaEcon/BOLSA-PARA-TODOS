import passe_batalha as P
from test_api import cli  # noqa: F401
from test_setups import carteira  # noqa: F401


def test_pontos_contam_uma_vez_e_sobem_nivel():
    d = P.vazio("2026-12")
    assert P.somar(d, "a", "vitoria") == 10 and P.somar(d, "a", "vitoria") == 0
    P.somar(d, "b", "vitoria"); P.somar(d, "c", "vitoria")
    assert P.nivel(d["pts"]) == 1


def test_temporada_nova_zera():
    d = P.vazio("2026-11"); d["pts"] = 99; d["premium"] = True
    assert P.sanear(d, "2026-12") == P.vazio("2026-12")


def test_resgate_regras():
    d = P.vazio("2026-12"); d["pts"] = 2 * P.PONTOS_NIVEL
    assert P.pode_resgatar(d, 2, "g")[0] and not P.pode_resgatar(d, 3, "g")[0]
    assert not P.pode_resgatar(d, 1, "p")[0]
    d["premium"] = True
    assert P.pode_resgatar(d, 1, "p")[0]
    d["resg"].append("p1")
    assert not P.pode_resgatar(d, 1, "p")[0]


def test_todos_os_premios_existem():
    import loja_catalogo as LC
    ids = {i["id"] for i in LC.TODOS}
    for n in range(1, P.NIVEIS + 1):
        for t in "gp":
            pr = P.premio(n, t)
            assert pr["tipo"] in (("ts", "fragmentos", "nada") if t == "g" else ("item", "avatar", "tc"))
            if pr["tipo"] == "item":
                assert pr["id"] in ids
    assert len(P.tela(P.vazio("x"))["linhas"]) == P.NIVEIS


def test_api_passe_premium_e_resgate(cli):
    import passe_batalha as P
    import tickercoins as TC
    import banco
    from test_api import EU
    t = cli.get("/passe").json()
    assert t["nivel"] == 0 and not t["premium"] and len(t["linhas"]) == P.NIVEIS
    assert cli.post("/passe/resgatar", json={"nivel": 1, "trilha": "g"}).status_code == 400
    d = P.sanear(None, t["temp"]); d["pts"] = 2 * P.PONTOS_NIVEL
    banco.sis_estado_gravar(EU, "passe_batalha", d)
    r = cli.post("/passe/resgatar", json={"nivel": 2, "trilha": "g"}).json()
    assert r["tipo"] == "ts" and r["valor"] == 200
    assert cli.post("/passe/resgatar", json={"nivel": 2, "trilha": "g"}).status_code == 400   # não pega duas vezes
    assert cli.post("/passe/resgatar", json={"nivel": 1, "trilha": "p"}).status_code == 400   # premium travado
    import api.main as API
    TC.creditar(banco.sis_conta_por_email(EU)["id"], 5000, "teste", "teste", "passe:t")
    assert cli.post("/passe/premium").status_code == 404                                       # TC não compra o Passe: só dinheiro, pela Google Play
    assert t["preco_reais"] == cli.get("/loja").json()["passe"]["reais"] == P.PRECO_PREMIUM and "preco_premium" not in t
    q = API.Quem(conta=banco.sis_conta_por_email(EU), email=EU, token="t")
    assert API._passe_liberar(q)["premium"] and API._passe_liberar(q)["premium"] and cli.get("/passe").json()["premium"]
    assert cli.post("/passe/resgatar", json={"nivel": 1, "trilha": "p"}).status_code == 200
    assert TC.saldo(banco.sis_conta_por_email(EU)["id"]) == 5010                               # nada de TC foi cobrado; o nível 1 do Premium dá 10


def test_avatar_do_passe_e_a_peca_que_a_tela_mostrou(cli):
    import passe_batalha as P
    import tickercoins as TC
    import banco
    from test_api import EU
    t = cli.get("/passe").json()
    d = P.sanear(None, t["temp"]); d.update(pts=P.NIVEIS * P.PONTOS_NIVEL, premium=True)
    banco.sis_estado_gravar(EU, "passe_batalha", d)

    def sombras():
        return {(x["nivel"], k): x[k] for x in cli.get("/passe").json()["linhas"] for k in "gp" if x[k]["tipo"] == "avatar"}
    antes = sombras()
    assert len(antes) == sum(P.premio(n, "p")["tipo"] == "avatar" for n in range(1, P.NIVEIS + 1)) == 16 and all(v["previa"]["peca"] for v in antes.values())
    pecas = [(v["previa"]["campo"], v["previa"]["peca"]) for v in antes.values()]
    assert len(set(pecas)) == len(pecas)                              # nenhuma repetida
    conta = banco._selecionar("tc_compras", {}, None, limite=1)
    assert conta == []                                                # olhar não entrega nada
    for (n, k) in sorted(antes, reverse=True):                        # em qualquer ordem, sai a peça mostrada e as outras não mudam
        r = cli.post("/passe/resgatar", json={"nivel": n, "trilha": k}).json()
        assert r["tipo"] == "avatar" and r["previa"] == antes[(n, k)]["previa"]
        assert {c: v["previa"] for c, v in sombras().items()} == {c: v["previa"] for c, v in antes.items()}


def test_premium_sem_ts_e_tc_limitado():
    ps = [P.premio(n, "p") for n in range(1, P.NIVEIS + 1)]
    assert all(p["tipo"] != "ts" for p in ps)
    assert sum(p["valor"] for p in ps if p["tipo"] == "tc") == 380


def test_visual_repetido_vira_tc_e_nunca_ts(carteira, monkeypatch):
    """T$ evolui setup: quem já tem o visual (que se compra) recebe TC no lugar, nunca T$."""
    import banco
    import tickercoins as TC
    import trader_carteira as TCA
    from test_api import EU
    cli = carteira
    d = P.sanear(None, cli.get("/passe").json()["temp"]); d.update(pts=P.NIVEIS * P.PONTOS_NIVEL, premium=True)
    banco.sis_estado_gravar(EU, "passe_batalha", d)
    monkeypatch.setattr(TC, "conceder_item", lambda *a, **k: None)
    monkeypatch.setattr(TC, "item_avatar_do_bau", lambda *a, **k: None)
    ts = TCA.saldo_premios(EU)
    for n in range(1, P.NIVEIS + 1):
        assert cli.post("/passe/resgatar", json={"nivel": n, "trilha": "p"}).json()["tipo"] == "tc"
    assert TCA.saldo_premios(EU) == ts


def test_o_que_se_compra_so_muda_a_aparencia():
    """Trava da regra "sem vantagem paga": o Premium e a Loja só entregam aparência ou TC, e nenhum deles muda a partida."""
    import loja_catalogo as LC
    ps = [P.premio(n, "p") for n in range(1, P.NIVEIS + 1)]
    assert {p["tipo"] for p in ps} == {"tc", "item", "avatar"}
    assert P.ITEM_PREMIUM.startswith("com_")
    kinds = {i["efeito"]["kind"] for i in LC.TODOS}
    assert kinds == {"avatar", "fundo_batalha", "golpe", "comemoracao", "velas", "fundo", "efeito_bau", "efeito_nivel", "efeito_conquista", "selo", "escudo"}   # tipo novo na Loja: confira se ele muda a partida


def test_cofre_vitoria_ate_4_espacos():
    import baus as B
    d = {}
    for i in range(6):
        B.cofre_vitoria(d, f"p{i}", "comum", "d1")
    assert len(d["slots"]) == B.MAX_COFRES
    assert not B.cofre_vitoria(d, "p0", "comum", "d2")
    d["slots"].pop(0)
    assert B.cofre_vitoria(d, "p9", "raro", "d2") and not B.cofre_vitoria(d, "p9", "raro", "d2")
    assert B.elegiveis_vitoria(d)[-1]["origem"] == "vitoria"


def test_api_cofre_vitoria_abre_e_libera_espaco(cli):
    import banco
    from test_api import EU
    banco.sis_estado_gravar(EU, "cofres_vitoria", {"slots": [{"ref": "x:1", "raridade": "raro"}], "ids": ["x:1"]})
    lo = cli.get("/loja").json()
    assert "bau" not in lo and len(lo["baus"]) == 1 and lo["cofres_hoje"] == 4
    r = cli.post("/loja/bau/0").json()
    assert r["raridade"] == "raro"
    assert cli.get("/loja").json()["baus"] == []


def test_trilha_gratis_e_bem_menor_que_a_premium(cli):
    """Decisão do dono: a grátis só tem prêmio nos níveis pares e nenhum visual nem TC; a premium tem prêmio em todos."""
    g = [P.premio(n, "g") for n in range(1, P.NIVEIS + 1)]
    assert [p["tipo"] != "nada" for p in g] == [n % 2 == 0 for n in range(1, P.NIVEIS + 1)]
    assert sum(p.get("valor", 0) for p in g if p["tipo"] == "ts") == 2600 and sum(p.get("valor", 0) for p in g if p["tipo"] == "fragmentos") == 60
    d = P.vazio("t"); d.update(pts=P.NIVEIS * P.PONTOS_NIVEL, premium=True)
    assert not P.pode_resgatar(d, 1, "g")[0] and all(P.pode_resgatar(d, n, "p")[0] for n in range(1, P.NIVEIS + 1))
    assert not P.tela(d)["linhas"][0]["g"]["pode"]


def test_50_niveis_com_o_melhor_no_fim():
    assert P.NIVEIS == 50
    assert P.premio(P.NIVEIS, "p") == {"tipo": "avatar", "raridade": "lendario"}
    assert sum(P.premio(n, "p") == {"tipo": "avatar", "raridade": "lendario"} for n in range(1, P.NIVEIS + 1)) == 1
    assert sum(P.premio(n, "p").get("valor", 0) for n in range(1, 51) if P.premio(n, "p")["tipo"] == "tc") == 380
    itens = [P.premio(n, "p")["id"] for n in range(1, 51) if P.premio(n, "p")["tipo"] == "item"]
    assert len(itens) == len(set(itens)) == 8


def _veste(cli, cor="ouro"):
    import personagem as PG
    return cli.post("/perfil/personagem", json={"personagem": {**PG.PADRAO, "jaqueta": cor}})


def _na_colecao(cli):
    return next(i for a in cli.get("/colecao").json()["abas"] for g in a["grupos"] for i in g["itens"] if i["id"] == P.JAQUETA)


def test_jaqueta_dourada_e_de_quem_tem_ou_ja_teve_o_premium(cli):
    """Não se vende nem sai de cofre. Vem com o Premium e continua nas outras temporadas; o reembolso tira, também do corpo."""
    import api.main as API
    import banco
    import loja_catalogo as LC
    import tickercoins as TC
    from test_api import EU
    conta = banco.sis_conta_por_email(EU)
    cid = conta["id"]
    TC.creditar(cid, 5000, "teste", "teste", "jaqueta:ini")
    assert P.JAQUETA not in {i["id"] for i in LC.ITENS_AVATAR} | {i["id"] for i in cli.get("/loja").json()["itens"]} and not TC.pode_comprar(cid, P.JAQUETA)[0]
    assert _veste(cli).status_code == 400 and "Pass Premium" in _veste(cli).json()["detail"]
    assert not _na_colecao(cli)["tem"] and _na_colecao(cli)["so_em"]["texto"] == "Pass Premium"
    q = API.Quem(conta=conta, email=EU, token="t")
    temp = API._passe_doc(q)["temp"]
    API._passe_liberar(q)
    assert _na_colecao(cli)["tem"] and _veste(cli).status_code == 200
    banco.sis_estado_gravar(EU, API.CHAVE_PASSE, P.vazio("2020-01"))                              # virou a temporada
    assert _veste(cli, "original").status_code == 200 and _veste(cli).status_code == 200
    assert '"vip"' not in cli.get("/passe").json()["avatar_img"]                                  # a borda roxa saiu do jogo
    API._passe_tirar(EU, cid, temp)
    assert '"jaqueta": "ouro"' not in cli.get("/eu").json()["avatar_img"].replace('":"', '": "') and _veste(cli).status_code == 400 and not _na_colecao(cli)["tem"]


def test_jaqueta_dourada_de_quem_comprou_o_premium_com_tc(cli):
    """Nos primeiros dias o Premium se comprava com TC e ainda não dava o Trono: essas pessoas também já tiveram o Passe."""
    import banco
    import tickercoins as TC
    from test_api import EU
    cid = banco.sis_conta_por_email(EU)["id"]
    TC.creditar(cid, 5000, "teste", "teste", "jaqueta:ini")
    TC.creditar(cid, 10, "passe", "Ticker Pass", f"passe:{cid}:2026-12:g3")                       # só ganhou prêmio do Passe grátis
    assert _veste(cli).status_code == 400
    TC.debitar(cid, 300, "loja", "Passe Premium 2026-12", f"passe:{cid}:2026-12", "2026-12")
    assert _na_colecao(cli)["tem"] and _veste(cli).status_code == 200


def _mostrado(cli):
    return {(x["nivel"], k): x[k] for x in cli.get("/passe").json()["linhas"] for k in "gp"}


def test_todo_premio_diz_o_que_e_antes_da_compra(cli):
    m = _mostrado(cli)
    assert len(m) == 2 * P.NIVEIS
    for p in m.values():
        if p["tipo"] == "fragmentos":
            assert p["setup"]["id"] and p["nome"] == p["setup"]["nome"]
        elif p["tipo"] == "avatar":
            assert p["nome"] and p["previa"]["peca"]
        elif p["tipo"] == "item":
            assert p["nome"]
        elif p["tipo"] != "nada":
            assert p["valor"] > 0


def test_sai_exatamente_o_que_foi_mostrado(cli):
    import banco
    from test_api import EU
    antes = _mostrado(cli)
    d = P.sanear(None, cli.get("/passe").json()["temp"]); d.update(pts=P.NIVEIS * P.PONTOS_NIVEL, premium=True)
    banco.sis_estado_gravar(EU, "passe_batalha", d)                    # ativou e chegou ao fim: nada do que foi mostrado muda
    limpo = lambda m: {c: {k: v for k, v in p.items() if k not in ("pego", "pode")} for c, p in m.items()}
    assert limpo(_mostrado(cli)) == limpo(antes)
    for n, k in sorted((c for c in antes if antes[c]["tipo"] in ("fragmentos", "item")), key=lambda c: (c[0] * 7 % 50, c[1])):
        r = cli.post("/passe/resgatar", json={"nivel": n, "trilha": k}).json()
        a = antes[(n, k)]
        if a["tipo"] == "fragmentos":
            assert (r["fragmentos"]["id"], r["fragmentos"]["n"]) == (a["setup"]["id"], a["valor"])
        else:
            assert r["nome"] == a["nome"]
    assert limpo(_mostrado(cli)) == limpo(antes)                       # e o que já saiu continua escrito igual


def test_setup_novo_aberto_entra_na_trilha_gratis(cli, monkeypatch):
    import setups_dados as SD
    import banco
    from test_api import EU
    ids = lambda: {c: p["setup"]["id"] for c, p in _mostrado(cli).items() if p["tipo"] == "fragmentos"}
    monkeypatch.setattr(SD, "trofeus", lambda e: 100)
    a = ids()
    assert all(SD.SU.trofeus_de(x) <= 100 for x in a.values()) and ids() == a
    monkeypatch.setattr(SD, "trofeus", lambda e: 5000)
    b = ids()
    assert b != a
    d = P.sanear(None, cli.get("/passe").json()["temp"]); d["premium"] = True
    banco.sis_estado_gravar(EU, "passe_batalha", d)
    assert ids() == b                                                  # pagar o Premium não muda os setups da trilha grátis


def test_setup_completo_e_avatar_ganho_dao_lugar_a_outro_a_vista(cli):
    import setups_dados as SD
    import tickercoins as TC
    import banco
    from test_api import EU
    m = _mostrado(cli)
    c = next(c for c in m if m[c]["tipo"] == "fragmentos"); sid = m[c]["setup"]["id"]
    doc = SD.ler_para_gravar(EU); doc["itens"][sid] = {"desde": None, "origem": "x"}; doc["frag"][sid] = sum(SD.SU.CARTAS_NIVEL); SD.gravar(EU, doc)
    av = next(x for x in m if m[x]["tipo"] == "avatar")
    plano = banco.sis_estado_ler(EU, "passe_plano"); ref = f"passe:{plano['temp']}:{av[1]}{av[0]}"
    TC.conceder_item(banco.sis_conta_por_email(EU)["id"], plano["avatares"][ref], "outro_caminho", "teste")
    n = _mostrado(cli)
    assert all(p["setup"]["id"] != sid for p in n.values() if p["tipo"] == "fragmentos")
    assert n[av]["previa"] != m[av]["previa"] and n[av]["nome"]
    assert {k: v["nome"] for k, v in n.items() if v["tipo"] == "avatar" and k != av} == {k: v["nome"] for k, v in m.items() if v["tipo"] == "avatar" and k != av}


def test_os_setups_a_mostra_variam(cli, monkeypatch):
    import setups_dados as SD
    monkeypatch.setattr(SD, "trofeus", lambda e: 500)                              # abre 5 além dos 3 do começo
    m = _mostrado(cli)
    ids = [p["setup"]["id"] for _c, p in sorted(m.items()) if p["tipo"] == "fragmentos"]
    vezes = {x: ids.count(x) for x in ids}
    assert len(vezes) == 8 and max(vezes.values()) - min(vezes.values()) <= 1       # os 8 abertos, por igual
    assert len(set(ids[:8])) == 8
