"""AdMob no Android: confere, no servidor, a notificação de que alguém assistiu ao vídeo até o fim (server-side verification, SSV).

O app nunca credita nada: quem avisa é o Google, direto no nosso endereço, com uma assinatura (ECDSA + SHA-256, formato DER) feita com a chave
secreta dele. Aqui só entram as chaves PÚBLICAS do Google. Mesmas regras do verificador oficial (tink-java-apps, RewardedAdsVerifier):
 · `signature` e `key_id` são os dois últimos parâmetros; o que vem antes deles, já decodificado, é o texto assinado.
A assinatura só prova que veio do AdMob, não que veio do NOSSO anúncio: por isso o bloco (`ad_unit`) também é conferido.
Enquanto `BLOCO` estiver vazio, os anúncios ficam desligados no app inteiro.
"""
from __future__ import annotations

import base64
import threading
import time
from urllib.parse import unquote

import tickercoins as TC

BLOCO = ""                                  # bloco de anúncio premiado do Android: "ca-app-pub-…/…" (não é segredo; vem do painel do AdMob)
URL_CHAVES = "https://www.gstatic.com/admob/reward/verifier-keys.json"
VALE_S = 12 * 3600                          # o Google troca as chaves: não guardar por mais de 24 h
_CH: dict = {"d": {}, "t": 0.0, "tentou": 0.0}
_TRAVA = threading.Lock()


class SemChaves(Exception):
    """As chaves do Google não puderam ser lidas agora: responder com erro para ele tentar de novo."""


def _baixar() -> dict:
    import requests
    r = requests.get(URL_CHAVES, timeout=8)
    r.raise_for_status()
    return {str(k["keyId"]): k["pem"] for k in r.json()["keys"]}


def _chave(kid: str) -> str | None:
    """Chave pública `kid`. Chave desconhecida relê a lista (pode ser nova), no máximo uma vez por minuto."""
    with _TRAVA:
        agora = time.time()
        velha = agora - _CH["t"] > VALE_S
        if (velha or kid not in _CH["d"]) and agora - _CH["tentou"] > 60:
            _CH["tentou"] = agora
            try:
                _CH["d"], _CH["t"] = _baixar(), agora
                velha = False
            except Exception as e:
                raise SemChaves(str(e)) from e
        if velha:
            raise SemChaves("chaves vencidas")
        return _CH["d"].get(kid)


def verificar(consulta: str) -> dict | None:
    """Parâmetros da notificação (`consulta` = o que vem depois do "?", como chegou) se a assinatura for do Google; None se não for."""
    from cryptography.exceptions import InvalidSignature
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec
    texto = unquote(consulta or "")
    i = texto.find("&signature=")
    if i <= 0:
        return None
    assinado = texto[:i]
    sig, _, kid = texto[i + len("&signature="):].partition("&key_id=")
    if not sig or not kid.isdigit():
        return None
    pares = [p.partition("=") for p in assinado.split("&")]
    d = {k: v for k, _s, v in pares}
    if len(d) != len(pares):                                     # parâmetro repetido: alguém tentou embutir outro dentro de um valor
        return None
    pem = _chave(kid)
    if not pem:
        return None
    try:
        crua = base64.urlsafe_b64decode(sig + "=" * (-len(sig) % 4))
        serialization.load_pem_public_key(pem.encode()).verify(crua, assinado.encode(), ec.ECDSA(hashes.SHA256()))
    except (InvalidSignature, ValueError):
        return None
    return d


class AdMob(TC.ProvedorAnuncio):
    nome = "admob"

    def configurado(self) -> bool:
        return bool(BLOCO)

    def verificar(self, payload: dict) -> dict | None:
        """{"tx", "conta_id", "para"} se a notificação é do Google. `conta_id` vazio = não credita: é o teste do painel do AdMob ou um anúncio que não é nosso."""
        d = verificar(payload.get("consulta") or "")
        if d is None:
            return None
        nosso = bool(BLOCO) and d.get("ad_unit") == BLOCO.rpartition("/")[2] and bool(d.get("transaction_id"))
        return {"tx": d.get("transaction_id") or "", "conta_id": (d.get("user_id") or "") if nosso else "", "para": d.get("custom_data") or ""}


TC.registrar_provedor(AdMob())
