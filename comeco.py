"""Começo de jogo da conta nova · regras puras, sem banco e sem rede.

A pessoa joga antes de tudo: partida 1 (só Subir ou Cair) → cofre de boas-vindas → cria o avatar com o que ganhou → põe os setups na mesa →
partida 2 (estratégia e setup) → tela inicial. O servidor guarda só a etapa, que anda uma por vez e nunca volta: por isso o cofre sai uma vez só.
Documento por conta: {"etapa": str, "cofre": iso | None}
"""
from __future__ import annotations

import setups as SU

ETAPAS = ("partida1", "cofre", "avatar", "mesa", "partida2", "fim")
TS = 10_000                                        # o T$ com que toda conta começa: o cofre o apresenta, não soma nada a mais
# peças que vêm no cofre: o bastante para montar um rosto simples (pele, olhos, boca e sobrancelhas: os grátis de personagem.py)
KIT = {"cabelo": ("short04", "short17", "long01", "long10"), "oculos": ("nenhum", "variant02")}


def sanear(doc: dict | None, veterano: bool) -> dict:
    """Quem já tinha avatar ou já jogou antes de o começo existir (veterano) não passa por ele."""
    d = dict(doc or {})
    etapa = d.get("etapa") if d.get("etapa") in ETAPAS else ("fim" if veterano else ETAPAS[0])
    return {"etapa": etapa, "cofre": d.get("cofre")}


def concluir(doc: dict, feita: str, agora: str) -> dict:
    """Conclui uma etapa. Repetir uma que já passou não muda nada; pular etapa é erro (ValueError)."""
    if feita not in ETAPAS[:-1]:
        raise ValueError("Etapa inválida.")
    i, atual = ETAPAS.index(feita), ETAPAS.index(doc["etapa"])
    if i > atual:
        raise ValueError("Ainda falta terminar a etapa anterior.")
    if i < atual:
        return doc
    return {"etapa": ETAPAS[i + 1], "cofre": agora if feita == "cofre" else doc.get("cofre")}


def tela(doc: dict) -> dict:
    """O que o app recebe: a etapa e o que há no cofre."""
    return {"etapa": doc["etapa"], "ativo": doc["etapa"] != "fim", "ts": TS, "kit": {k: list(v) for k, v in KIT.items()},
            "setups": [{k: s.get(k) for k in ("id", "nome", "resumo")} for s in map(SU.info, SU.INICIAIS) if s]}
