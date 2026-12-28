"""Conta de serviço do Google: a identidade do NOSSO servidor nas APIs da Google Play (compras) e do Firebase (avisos no celular).

O arquivo JSON da conta de serviço é SEGREDO e fica só na variável GOOGLE_CONTA_SERVICO do Render (o texto do JSON, inteiro). Sem ela, compras e
avisos do servidor ficam desligados e o resto do jogo funciona igual. Nada aqui aparece em log, resposta ou erro."""
from __future__ import annotations

import base64
import json
import os
import threading
import time

VARIAVEL = "GOOGLE_CONTA_SERVICO"
URL_TOKEN = "https://oauth2.googleapis.com/token"
_TOKENS: dict[str, tuple[float, str]] = {}
_TRAVA = threading.Lock()


class SemGoogle(Exception):
    """O Google não respondeu ou a conta de serviço não serve: tentar de novo depois."""


def conta() -> dict | None:
    """Os dados da conta de serviço, ou None se a variável não existe ou está estragada."""
    try:
        d = json.loads(os.environ.get(VARIAVEL) or "")
        return d if d.get("client_email") and d.get("private_key") else None
    except (ValueError, AttributeError):
        return None


def _b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def _assinado(c: dict, escopo: str, agora: int) -> str:
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import padding
    corpo = ".".join(_b64(json.dumps(x, separators=(",", ":")).encode()) for x in (
        {"alg": "RS256", "typ": "JWT"}, {"iss": c["client_email"], "scope": escopo, "aud": URL_TOKEN, "iat": agora, "exp": agora + 3600}))
    k = serialization.load_pem_private_key(c["private_key"].encode(), password=None)
    return corpo + "." + _b64(k.sign(corpo.encode(), padding.PKCS1v15(), hashes.SHA256()))


def token(escopo: str) -> str:
    """Chave de acesso de 1 hora para `escopo` (guardada na memória até perto de vencer)."""
    import requests
    c = conta()
    if not c:
        raise SemGoogle("conta de serviço ausente")
    with _TRAVA:
        g = _TOKENS.get(escopo)
        if g and g[0] > time.time() + 60:
            return g[1]
        try:
            r = requests.post(URL_TOKEN, data={"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": _assinado(c, escopo, int(time.time()))}, timeout=10)
            r.raise_for_status()
            d = r.json()
            _TOKENS[escopo] = (time.time() + float(d.get("expires_in") or 3600), d["access_token"])
        except Exception as e:
            raise SemGoogle(f"acesso recusado ({type(e).__name__})") from None      # sem o texto original: ele pode trazer a assinatura
        return _TOKENS[escopo][1]


def pedir(metodo: str, url: str, escopo: str, corpo: dict | None = None, params: dict | None = None):
    """Pedido autenticado. Devolve a resposta (quem chama confere o status)."""
    import requests
    chave = token(escopo)
    try:
        return requests.request(metodo, url, json=corpo, params=params, headers={"Authorization": f"Bearer {chave}"}, timeout=12)
    except requests.RequestException as e:
        raise SemGoogle(type(e).__name__) from None
