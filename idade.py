"""Idade no jogo: mínima de 16 anos, com modo protegido até os 18 · regras puras, sem banco e sem rede.

A pergunta é feita uma vez, depois de entrar. A data de nascimento NÃO é guardada.
Documento por conta: {"maior": True, "em": dia} para quem tem 18 ou mais; para os outros, {"maior": False, "adulto_em": "AAAA-MM-01"}, só o mês
em que a pessoa já terá 18 (e "pode": True se já tinha 16 ao responder). Com ele a proteção acaba sozinha e quem ainda não tem 16 entra na hora certa."""
from __future__ import annotations

from datetime import date

MINIMA = 16
ADULTO = 18


def situacao(doc: dict | None, hoje: date) -> dict:
    """"ok" (com "protegido": True dos 16 aos 17), "falta" (ainda não respondeu) ou "menor" (com o mês de volta)."""
    d = doc or {}
    adulto = str(d.get("adulto_em") or d.get("volta") or "")       # "volta": resposta de quando o mínimo era 18 (o mesmo mês)
    if d.get("maior") is True or (adulto and adulto <= hoje.isoformat()):
        return {"idade": "ok"}
    if not adulto:
        return {"idade": "falta"}
    volta = f"{int(adulto[:4]) - (ADULTO - MINIMA):04d}{adulto[4:]}"
    if d.get("pode") or volta <= hoje.isoformat():
        return {"idade": "ok", "protegido": True}
    return {"idade": "menor", "volta": volta}


def responder(doc: dict | None, dia: int, mes: int, ano: int, hoje: date) -> dict:
    """O documento novo. Quem já respondeu não muda a resposta. Data impossível é ValueError."""
    if situacao(doc, hoje)["idade"] != "falta":
        return doc
    try:
        n = date(ano, mes, dia)
    except ValueError:
        raise ValueError("Confira a data de nascimento.")
    if not 0 <= hoje.year - n.year <= 120 or n > hoje:
        raise ValueError("Confira a data de nascimento.")
    anos = (hoje.year - n.year) - ((hoje.month, hoje.day) < (n.month, n.day))
    if anos >= ADULTO:
        return {"maior": True, "em": hoje.isoformat()}
    m = n.year * 12 + n.month - 1 + ADULTO * 12 + 1        # o mês seguinte ao aniversário: não dá para saber o dia por ele
    return {"maior": False, "adulto_em": f"{m // 12:04d}-{m % 12 + 1:02d}-01", **({"pode": True} if anos >= MINIMA else {})}
