"""Setups especiais e comemorações: itens só visuais, de onde vem cada um e o que chega à partida."""
import baus as B
import loja_catalogo as LC
import tickercoins as TC
from test_api import EU, cli  # noqa: F401
from test_economia import _cid


def _golpes(cli):
    return {i["id"]: i for a in cli.get("/colecao").json()["abas"] if a["id"] == "golpe" for g in a["grupos"] for i in g["itens"]}


def test_so_touro_e_urso_se_vendem_sozinhos(cli):
    cid = _cid()
    TC.creditar(cid, 5000, "teste", "teste", "golpes:ini")
    na_loja = {i["id"] for i in cli.get("/loja").json()["itens"] if i["kind"] == "golpe"}
    assert na_loja == {"golpe_touro", "golpe_urso"}
    for pid in ("golpe_foguete", "golpe_sino"):
        r = cli.post("/loja/comprar", json={"pid": pid, "req": pid})
        assert r.status_code == 400 and "não se vende sozinho" in r.json()["detail"]
    assert TC.saldo(cid) == 5000
    assert cli.post("/loja/combo", json={"pid": "combo_lua", "req": "c"}).status_code == 200
    g = _golpes(cli)
    assert g["golpe_foguete"]["tem"] and not g["golpe_sino"]["tem"] and g["golpe_sino"]["so_em"]["texto"] == "Cofre Lendário"


def test_usar_trocar_e_voltar_para_a_energia(cli):
    import api.main as API
    cid = _cid()
    assert _golpes(cli)["golpe_energia"]["em_uso"] and API._animacoes_de(EU, {})["golpe"] == "energia"
    assert cli.post("/colecao/usar", json={"id": "golpe_touro"}).status_code == 400            # ainda não é da pessoa
    TC.conceder_item(cid, "golpe_touro", "g1")
    assert cli.post("/colecao/usar", json={"id": "golpe_touro"}).status_code == 200
    assert API._animacoes_de(EU, {})["golpe"] == "touro" and API._lado_confronto(EU, {})["golpe"] == "touro"
    g = _golpes(cli)
    assert g["golpe_touro"]["em_uso"] and not g["golpe_energia"]["em_uso"] and g["golpe_energia"]["tem"]
    assert cli.post("/colecao/usar", json={"id": "golpe_energia"}).status_code == 200
    assert API._animacoes_de(EU, {})["golpe"] == "energia" and _golpes(cli)["golpe_energia"]["em_uso"]


def test_jogador_da_casa_usa_sempre_o_mesmo_golpe():
    import api.main as API
    todos = {n: API._animacoes_de(n, {n: {"nome": n}})["golpe"] for n in (f"Bot {k}" for k in range(300))}
    assert set(todos.values()) == {"energia"} | {i["efeito"]["golpe"] for i in LC.ITENS if i["efeito"]["kind"] == "golpe" and not i.get("so_liga")}   # o da Liga Baleia é só de quem chega lá
    assert all(API._animacoes_de(n, {n: {"nome": n}})["golpe"] == g for n, g in todos.items())


def test_sino_sai_do_cofre_lendario_uma_vez(cli, monkeypatch):
    import api.main as API
    from types import SimpleNamespace
    cid = _cid()
    assert [p for r in B.PREMIOS for p in B.PREMIOS[r] if p[0] == "golpe"] == [("golpe", "golpe_sino", 12)] and B.PREMIOS["lendario"][-1][0] == "golpe"
    monkeypatch.setattr(B, "sortear", lambda *a: {"tipo": "golpe", "valor": "golpe_sino"})
    q = SimpleNamespace(conta={"id": cid}, email=EU)
    r = API._ct_bau(q, "l1", {"novo": True, "raridade": "lendario"})
    assert r["golpe"]["item_id"] == "golpe_sino" and r["golpe"]["previa"]["golpe"] == "sino" and "ts" not in r and "avatar" not in r
    r = API._ct_bau(q, "l2", {"novo": True, "raridade": "lendario"})                            # já tem: vira peça de avatar lendária
    assert "golpe" not in r and r["avatar"]["raridade"] == "lendario"


def _comemoracoes(cli):
    return {i["id"]: i for a in cli.get("/colecao").json()["abas"] if a["id"] == "fundo_batalha" for g in a["grupos"] if g["nome"] == "Comemorações" for i in g["itens"]}


def test_comemoracoes_compra_usa_e_volta_para_a_gratis(cli):
    import api.main as API
    cid = _cid()
    TC.creditar(cid, 5000, "teste", "teste", "com:ini")
    antes = TC.saldo(cid)
    assert {i["id"]: i["preco"] for i in cli.get("/loja").json()["itens"] if i["kind"] == "comemoracao"} == {"com_grafico": 350, "com_danca": 400, "com_dinheiro": 450, "com_estatua": 600}
    assert _comemoracoes(cli)["com_punhos"]["em_uso"] and API._lado_confronto(EU, {})["comemoracao"] == "punhos"
    assert cli.post("/colecao/usar", json={"id": "com_estatua"}).status_code == 400            # ainda não é da pessoa
    assert cli.post("/loja/comprar", json={"pid": "com_estatua", "req": "com-1"}).status_code == 200
    assert TC.saldo(cid) == antes - 600
    TC.conceder_item(cid, "golpe_urso", "g2")
    for pid in ("com_estatua", "golpe_urso"):                                                   # cada tipo tem o seu lugar
        assert cli.post("/colecao/usar", json={"id": pid}).status_code == 200
    lado = API._lado_confronto(EU, {})
    assert (lado["comemoracao"], lado["golpe"]) == ("estatua", "urso")
    assert cli.post("/colecao/usar", json={"id": "com_punhos"}).status_code == 200
    lado = API._lado_confronto(EU, {})
    assert (lado["comemoracao"], lado["golpe"]) == ("punhos", "urso") and _comemoracoes(cli)["com_punhos"]["em_uso"]


def test_jogador_da_casa_comemora_sempre_igual():
    import api.main as API
    todos = {n: API._animacoes_de(n, {n: {"nome": n}})["comemoracao"] for n in (f"Bot {k}" for k in range(300))}
    assert set(todos.values()) == {"punhos"} | {i["efeito"]["comemoracao"] for i in LC.ITENS if i["efeito"]["kind"] == "comemoracao" and not i.get("so_em")}   # o que é só do Pass Premium, eles não usam
    assert all(API._animacoes_de(n, {n: {"nome": n}})["comemoracao"] == c for n, c in todos.items())


def test_trono_de_ouro_so_com_o_pass_premium(cli):
    """Quem ativa o Premium ganha o Trono na hora, uma vez, e fica com ele nas outras temporadas. Não se compra com TC e não aparece à venda."""
    import api.main as API
    import banco
    import passe_batalha as PS
    cid = _cid()
    TC.creditar(cid, 5000, "teste", "teste", "trono:ini")
    assert "com_trono" not in {i["id"] for i in cli.get("/loja").json()["itens"]}
    assert not TC.pode_comprar(cid, "com_trono")[0] and TC.saldo(cid) == cli.get("/loja").json()["saldo"]
    x = _comemoracoes(cli)["com_trono"]
    assert not x["tem"] and x["so_em"]["texto"] == "Pass Premium"
    assert cli.post("/colecao/usar", json={"id": "com_trono"}).status_code == 400
    q = API.Quem(conta=banco.sis_conta_por_email(EU), email=EU, token="t")
    API._passe_liberar(q); API._passe_liberar(q)
    assert [c["produto_id"] for c in TC.compras(cid)].count("com_trono") == 1
    assert cli.post("/colecao/usar", json={"id": "com_trono"}).status_code == 200
    assert API._lado_confronto(EU, {})["comemoracao"] == "trono"
    banco.sis_estado_gravar(EU, API.CHAVE_PASSE, PS.vazio("2020-01"))                            # virou a temporada: o Premium acaba, o Trono fica
    assert not cli.get("/passe").json()["premium"] and _comemoracoes(cli)["com_trono"]["em_uso"]
    API._passe_liberar(q)
    assert [c["produto_id"] for c in TC.compras(cid)].count("com_trono") == 1


def test_salto_da_baleia_so_ao_entrar_na_ultima_liga(cli):
    """Vem uma vez na vida, junto com o cenário da Liga Baleia. Não se compra, não sai de cofre e continua da pessoa na outra temporada."""
    import api.main as API
    import banco
    import caminho_liga as CL
    import trofeus as TF
    cid = _cid()
    TC.creditar(cid, 5000, "teste", "teste", "baleia:ini")
    assert "golpe_baleia" not in {i["id"] for i in cli.get("/loja").json()["itens"]} and not TC.pode_comprar(cid, "golpe_baleia")[0]
    assert "golpe_baleia" not in str(B.PREMIOS)
    x = _golpes(cli)["golpe_baleia"]
    assert not x["tem"] and x["so_liga"] == "Baleia"
    assert cli.post("/colecao/usar", json={"id": "golpe_baleia"}).status_code == 400

    def trofeus(n):
        d = TF.vazio(API._temporada())
        d["trade"] = {"t": n, "max": n, "n": 40}
        banco.sis_estado_gravar(EU, API.CHAVE_TROFEUS, d)
    trofeus(3999)
    assert cli.post("/trofeus/resgatar", json={"marco": 4000}).status_code == 400
    trofeus(4000)
    assert [p["m"] for p in cli.get("/trofeus").json()["caminho"]["passos"] if p["premio"].get("setup")] == [4000] == [CL.MARCO_BALEIA]
    r = cli.post("/trofeus/resgatar", json={"marco": 4000}).json()
    assert r["tipo"] == "avatar" and r["golpe"]["item_id"] == "golpe_baleia" and r["golpe"]["previa"]["golpe"] == "baleia"
    assert cli.post("/colecao/usar", json={"id": "golpe_baleia"}).status_code == 200 and API._animacoes_de(EU, {})["golpe"] == "baleia"
    doc = banco.sis_estado_ler(EU, API.CHAVE_CAMINHO)                                             # outra temporada: o mesmo ponto dá só T$
    banco.sis_estado_gravar(EU, API.CHAVE_CAMINHO, {**doc, "temp": "2020-01"})
    r = cli.post("/trofeus/resgatar", json={"marco": 4000}).json()
    assert r["tipo"] == "ts" and "golpe" not in r and "avatar" not in r and _golpes(cli)["golpe_baleia"]["em_uso"]
    assert [c["produto_id"] for c in TC.compras(cid)].count("golpe_baleia") == 1
