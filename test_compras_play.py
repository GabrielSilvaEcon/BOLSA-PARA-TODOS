"""Compras pela Google Play: só entrega o que o Google confirma, uma vez, para a conta certa; menor só com o responsável; reembolso desfaz."""
import pytest

import banco
import compras_play as CP
import google_conta as G
import idade as ID
import protecao as PT
import tickercoins as TC
from test_api import EU, cli  # noqa: F401

COD = "codigo-da-google-play-1"


class R:
    def __init__(self, status=200, d=None):
        self.status_code, self._d, self.text = status, d or {}, ""

    def json(self):
        return self._d


@pytest.fixture
def play(cli, monkeypatch):
    """A Google Play de mentira: {código: compra}. Guarda os avisos de entrega."""
    estado = {"compras": {}, "consumidas": [], "voltas": [], "fora": False}

    def pedir(metodo, url, escopo, corpo=None, params=None):
        assert escopo == CP.ESCOPO and url.startswith(CP.BASE)
        if estado["fora"]:
            raise G.SemGoogle("fora")
        if url.endswith("/voidedpurchases"):
            return R(d={"voidedPurchases": [{"purchaseToken": c} for c in estado["voltas"]]})
        produto, _, cod = url[len(CP.BASE + "/products/"):].partition("/tokens/")
        if cod.endswith(":consume"):
            estado["consumidas"].append(cod[:-8])
            return R(204)
        c = estado["compras"].get((produto, cod))
        return R(d=c) if c else R(404)
    monkeypatch.setattr(G, "pedir", pedir)
    monkeypatch.setattr(G, "conta", lambda: {"client_email": "x", "private_key": "y", "project_id": "p"})
    monkeypatch.setenv("VENDA_LIGADA", "sim")
    monkeypatch.setitem(CP._REEMB, "t", __import__("time").monotonic())
    monkeypatch.setattr(PT, "SEM_RESPOSTA_PROTEGE", False)
    estado["conta"] = _conta()
    return estado


def _conta():
    return banco.sis_conta_por_email(EU)["id"]


def _paga(play, produto="tc_120", cod=COD, **m):
    play["compras"][(produto, cod)] = {"purchaseState": 0, "consumptionState": 0, "orderId": "GPA.1", "obfuscatedExternalAccountId": CP.marca(play["conta"]), **m}


def _confirma(cli, produto="tc_120", cod=COD):
    return cli.post("/compras/confirmar", json={"produto": produto, "codigo": cod})


def test_fechada_sem_as_duas_chaves(cli, monkeypatch):
    monkeypatch.delenv("VENDA_LIGADA", raising=False)
    monkeypatch.delenv(G.VARIAVEL, raising=False)
    assert cli.get("/loja").json()["venda"] is False and cli.get("/passe").json()["venda"] is False
    assert cli.post("/compras/iniciar", json={"produto": "tc_120"}).status_code == 400
    monkeypatch.setenv("VENDA_LIGADA", "sim")                              # sem a conta de serviço continua fechada
    assert cli.get("/loja").json()["venda"] is False
    assert _confirma(cli).json()["pendente"] is True and TC.saldo(_conta()) == TC.saldo(_conta())


def test_entrega_uma_vez_e_avisa_o_google(cli, play):
    antes = TC.saldo(play["conta"])
    i = cli.post("/compras/iniciar", json={"produto": "tc_120"}).json()
    assert i["marca"] == CP.marca(play["conta"]) and EU not in str(i)
    _paga(play)
    assert _confirma(cli).json()["tc"] == 120
    assert _confirma(cli).status_code == 200                                # o app repete: não dá de novo
    assert TC.saldo(play["conta"]) == antes + 120 and play["consumidas"][0] == COD
    assert CP.minhas(EU)[0]["ordem"] == "GPA.1" and len(CP.minhas(EU)) == 1


def test_o_que_nao_e_entregue(cli, play):
    antes = TC.saldo(play["conta"])
    assert _confirma(cli).status_code == 400                                # código inventado
    _paga(play, obfuscatedExternalAccountId=CP.marca("outra"))
    assert "outra conta" in _confirma(cli).json()["detail"]
    _paga(play, purchaseState=1)
    assert _confirma(cli).status_code == 400
    _paga(play, purchaseState=2)                                            # Pix ou boleto ainda não pago
    assert _confirma(cli).json()["pendente"] is True
    play["fora"] = True
    _paga(play)
    assert _confirma(cli).json()["pendente"] is True
    assert _confirma(cli, produto="tc_999").status_code == 400
    assert TC.saldo(play["conta"]) == antes and not play["consumidas"]
    play["fora"] = False
    assert _confirma(cli).json()["tc"] == 120                               # o Google voltou: entrega


def test_o_pacote_e_o_que_o_google_vendeu(cli, play):
    """Pagar o de R$ 4,90 e pedir o de R$ 39,90 não funciona: o código só vale no produto dele."""
    _paga(play)
    assert _confirma(cli, produto="tc_1300").status_code == 400


def test_passe_premium_e_reembolso(cli, play):
    _paga(play, CP.PASSE)
    r = _confirma(cli, CP.PASSE).json()
    assert r["passe"]["premium"] is True
    item = lambda: [c["estado"] for c in TC.compras(play["conta"]) if c["produto_id"] == __import__("passe_batalha").ITEM_PREMIUM]  # noqa: E731
    assert item() == ["confirmada"]
    assert cli.post("/compras/iniciar", json={"produto": CP.PASSE}).status_code == 400
    _paga(play, CP.PASSE, "segundo-codigo-pago-por-engano")
    assert "devolve" in _confirma(cli, CP.PASSE, "segundo-codigo-pago-por-engano").json()["detail"]
    assert "segundo-codigo-pago-por-engano" not in play["consumidas"]       # sem o aviso de entrega o Google devolve o dinheiro
    play["voltas"] = [COD, "de-outro-app"]
    import api.main as API
    assert CP.conferir_reembolsos(API._passe_tirar) == 1 and CP.conferir_reembolsos(API._passe_tirar) == 0
    assert cli.get("/passe").json()["premium"] is False and item() == ["estornada"]
    assert _confirma(cli, CP.PASSE).status_code == 400                      # reembolsada não entrega mais
    _paga(play, CP.PASSE, "comprou-de-novo-depois")
    assert _confirma(cli, CP.PASSE, "comprou-de-novo-depois").json()["passe"]["premium"] is True and item() == ["confirmada"]


def test_reembolso_de_tc_tira_so_o_que_ha(cli, play):
    c = play["conta"]
    _paga(play)
    _confirma(cli)
    TC.debitar(c, TC.saldo(c) - 50, "loja", "gastou", "g1")
    play["voltas"] = [COD]
    CP.conferir_reembolsos(lambda *a: None)
    assert TC.saldo(c) == 0 and CP.minhas(EU)[0]["estado"] == "estornada"


def test_menor_so_com_o_responsavel(cli, play, monkeypatch):
    monkeypatch.setattr(PT, "faixa", lambda e: "protegido")
    r = cli.post("/compras/iniciar", json={"produto": "tc_120"})
    assert r.status_code == 400 and "responsável" in r.json()["detail"]
    PT.criar(EU, "4826")
    PT.salvar(EU, "4826", {"compras": True}, 0)
    assert cli.post("/compras/iniciar", json={"produto": "tc_120"}).status_code == 200
    PT.salvar(EU, "4826", {}, 0)
    _paga(play)
    assert _confirma(cli).json()["tc"] == 120                               # já foi pago: entrega


def test_o_que_se_vende_nao_muda_partida():
    assert set(CP.PRODUTOS) == {"tc_120", "tc_600", "tc_1300", CP.PASSE}


def test_chave_do_google(monkeypatch):
    import base64
    import json
    import requests
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import padding, rsa
    k = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    pem = k.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()).decode()
    monkeypatch.setenv(G.VARIAVEL, json.dumps({"client_email": "s@p", "private_key": pem}))
    G._TOKENS.clear()
    pedidos = []

    class T:
        def raise_for_status(self): pass
        def json(self): return {"access_token": "abc", "expires_in": 3600}

    monkeypatch.setattr(requests, "post", lambda url, data, timeout: (pedidos.append(data), T())[1])
    assert G.token("escopo") == G.token("escopo") == "abc" and len(pedidos) == 1
    cab, corpo, sig = pedidos[0]["assertion"].split(".")
    d = lambda x: base64.urlsafe_b64decode(x + "=" * (-len(x) % 4))  # noqa: E731
    k.public_key().verify(d(sig), f"{cab}.{corpo}".encode(), padding.PKCS1v15(), hashes.SHA256())
    assert json.loads(d(corpo))["scope"] == "escopo"
    G._TOKENS.clear()
    monkeypatch.setenv(G.VARIAVEL, "{estragado")
    assert G.conta() is None
    with pytest.raises(G.SemGoogle):
        G.token("escopo")
