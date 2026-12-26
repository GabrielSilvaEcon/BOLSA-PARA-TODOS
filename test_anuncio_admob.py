"""Vídeo premiado: só credita com a assinatura do Google, no nosso bloco, uma vez por visualização e até o limite do dia."""
import base64
from datetime import datetime, timedelta, timezone
from urllib.parse import quote

import pytest
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec

import anuncio_admob as AD
import tickercoins as TC
from test_api import EU, cli  # noqa: F401

CID = "id-" + EU
PRIV = ec.generate_private_key(ec.SECP256R1())


@pytest.fixture
def ligado(cli, monkeypatch):  # noqa: F811
    pem = PRIV.public_key().public_bytes(serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo).decode()
    monkeypatch.setattr(AD, "BLOCO", "ca-app-pub-1/222")
    monkeypatch.setattr(AD, "_baixar", lambda: {"77": pem})
    monkeypatch.setattr(AD, "_CH", {"d": {}, "t": 0.0, "tentou": 0.0})
    return cli


def aviso(tx="t1", bloco="222", conta=CID, priv=PRIV, kid="77", extra=""):
    q = f"ad_network=1&ad_unit={bloco}&reward_amount=999&reward_item=Ticker Coins&timestamp=1&transaction_id={tx}" + (f"&user_id={conta}" if conta else "") + extra
    sig = base64.urlsafe_b64encode(priv.sign(q.encode(), ec.ECDSA(hashes.SHA256()))).decode().rstrip("=")
    return "/anuncio/admob?" + quote(q, safe="=&") + f"&signature={sig}&key_id={kid}"


def test_credita_o_valor_da_configuracao_uma_vez_por_visualizacao(ligado):
    s0, v = TC.saldo(CID), TC.config()["anuncios"]["valor"]
    for _ in range(2):
        assert ligado.get(aviso()).status_code == 200
    assert TC.saldo(CID) == s0 + v                                       # nunca o reward_amount que veio na notificação
    a = ligado.get("/loja/anuncio").json()
    assert a["vistos"] == 1 and a["espera_s"] > 0 and a["saldo"] == s0 + v and a["conta"] == CID
    da_loja = ligado.get("/loja").json()["anuncio"]                      # a Loja aproveita o extrato já lido e chega ao mesmo resultado
    assert {**da_loja, "espera_s": 0} == {k: v for k, v in {**a, "espera_s": 0}.items() if k != "saldo"} and abs(da_loja["espera_s"] - a["espera_s"]) <= 2


def test_extrato_cheio_so_de_hoje_consulta_o_livro(ligado):
    assert ligado.get(aviso()).status_code == 200
    cheio = [{"criado_em": datetime.now(timezone.utc).isoformat(), "origem": "loja"}] * TC.EXTRATO_LOJA
    assert TC.anuncio_conta(CID, recentes=cheio)["vistos"] == 1          # o vídeo pode ter ficado para trás das linhas lidas


def test_assinatura_falsa_ou_mexida_nao_credita(ligado):
    s0 = TC.saldo(CID)
    falsa = ec.generate_private_key(ec.SECP256R1())
    for url in (aviso(priv=falsa), aviso().replace("transaction_id=t1", "transaction_id=t2"), aviso(kid="99"), "/anuncio/admob", "/anuncio/admob?signature=x&key_id=77",
                aviso().replace("&key_id=77", ""), aviso(extra="&ad_unit=222")):
        assert ligado.get(url).status_code in (400, 503), url
    assert TC.saldo(CID) == s0


def test_anuncio_de_outra_pessoa_e_teste_do_painel_respondem_ok_sem_creditar(ligado):
    s0 = TC.saldo(CID)
    assert ligado.get(aviso(bloco="333")).status_code == 200             # assinatura do Google, mas de outro bloco
    assert ligado.get(aviso(conta="")).status_code == 200                # botão de verificar o endereço no painel do AdMob
    assert ligado.get(aviso(conta="nao-existe")).status_code == 200
    assert TC.saldo(CID) == s0


def test_limite_do_dia_e_intervalo(ligado):
    a = TC.config()["anuncios"]
    s0 = TC.saldo(CID)
    for i in range(a["limite_dia"] + 2):
        assert ligado.get(aviso(tx=f"n{i}")).status_code == 200
    assert TC.saldo(CID) == s0 + a["valor"] * a["limite_dia"]
    depois = datetime.now(timezone.utc) + timedelta(minutes=a["intervalo_min"] + 1)
    assert TC.anuncio_conta(CID, depois)["espera_s"] == 0
    assert TC.anuncio_conta(CID, depois + timedelta(days=1))["vistos"] == 0


def test_sem_as_chaves_do_google_pede_para_repetir(ligado, monkeypatch):
    def cai():
        raise OSError("fora do ar")
    monkeypatch.setattr(AD, "_baixar", cai)
    assert ligado.get(aviso()).status_code == 503


def test_video_do_mentor_abre_a_analise_sem_cobrar_nem_creditar(ligado, monkeypatch):
    import api.main as API
    import trader_battle as TB
    t = {"agora": 8_000_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    cfg = TC._mesclar(TC.CFG_PADRAO, {"mentor": {"gratis_dia": 0}})
    monkeypatch.setattr(TC, "config", lambda forcar=False: cfg)
    pid = ligado.post("/trade/solo", json={"corrida": "rapida"}).json()["id"]
    ligado.post(f"/trade/solo/{pid}/estrategia", json={"direcao": "alta"})
    t["agora"] += 5
    ligado.post(f"/trade/solo/{pid}/acao", json={"dados": {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 50}})
    t["agora"] += TB.CORRIDAS["rapida"]["n_replay"] * TB.SEG_POR_CANDLE + 20
    assert ligado.get(f"/trade/solo/{pid}").json()["fim"]["mentor"]["bloqueado"]
    s0 = TC.saldo(CID)
    r = ligado.post(f"/mentor/{pid}", json={}).json()
    assert r["acabou"] and r["anuncio"]["disponivel"] and r["anuncio"]["bloco"] == AD.BLOCO
    falsa = ec.generate_private_key(ec.SECP256R1())
    assert ligado.get(aviso(priv=falsa, extra=f"&custom_data=mentor:{pid}")).status_code == 400
    assert ligado.post(f"/mentor/{pid}", json={}).json()["acabou"]
    assert ligado.get(aviso(tx="m1", extra=f"&custom_data=mentor:{pid}")).status_code == 200
    assert ligado.post(f"/mentor/{pid}", json={}).json()["mentor"]["diagnostico"]
    assert "bloqueado" not in ligado.get(f"/trade/solo/{pid}").json()["fim"]["mentor"]
    assert TC.saldo(CID) == s0 and TC.anuncio_conta(CID)["vistos"] == 0      # não cobra, não dá TC e não gasta os vídeos de TC do dia


def test_sem_bloco_fica_desligado(cli, monkeypatch):  # noqa: F811
    monkeypatch.setattr(AD, "BLOCO", "")
    assert cli.get("/loja").json()["anuncio"]["disponivel"] is False
