"""O e-mail de um jogador nunca vai para o aparelho de outro: nas rotas do clã ele sai trocado pelo código da conta (banco._h_conta).

O próprio e-mail de quem pediu continua indo (é assim que o app sabe "este sou eu"). Os códigos voltam em pedidos como expulsar ou silenciar,
e `membro_do_codigo` descobre a conta entre as pessoas daquele clã."""
from __future__ import annotations

import functools
import re

import banco

_EMAIL = re.compile(r"[^\s@|]+@[^\s@|]+")
_LIVRES = ("texto", "titulo", "mensagem", "trecho", "motivo", "lema", "descricao")        # o que uma pessoa escreveu fica como ela escreveu


def esconder(x, eu: str):
    if isinstance(x, dict):
        return {esconder(k, eu): v if k in _LIVRES else esconder(v, eu) for k, v in x.items()}
    if isinstance(x, (list, tuple)):
        return [esconder(v, eu) for v in x]
    if isinstance(x, str) and x != eu and _EMAIL.fullmatch(x):
        return banco._h_conta(x)
    return x


def rota_do_cla(f):
    """Para as rotas /clas (todas recebem `q`): esconde os e-mails na saída, depois de tudo pronto."""
    @functools.wraps(f)
    def g(*a, **k):
        return esconder(f(*a, **k), k["q"].email)
    return g


def membro_do_codigo(clan_id: str, codigo: str) -> str | None:
    """Quem é (ou foi) do clã com este código. E-mail passa direto: é o da própria pessoa."""
    if "@" in codigo:
        return codigo
    for r in banco._selecionar("clan_members", {"clan_id": clan_id}, ["email"], ordem="ativo", desc=True, limite=2000):
        if banco._h_conta(r["email"]) == codigo:
            return r["email"]
    return None
