"""Idade mínima do jogo (18 anos) · regras puras, sem banco e sem rede.

A pergunta é feita uma vez, depois de entrar. A data de nascimento NÃO é guardada: fica só o resultado.
Documento por conta: {"maior": True, "em": dia} ou {"maior": False, "volta": "AAAA-MM-01"} (o mês em que a conta pode ser usada)."""
from __future__ import annotations

from datetime import date

MINIMA = 18


def situacao(doc: dict | None, hoje: date) -> dict:
    """"ok", "falta" (ainda não respondeu, ou já passou o mês de volta: pergunta de novo) ou "menor"."""
    d = doc or {}
    if d.get("maior") is True:
        return {"idade": "ok"}
    if str(d.get("volta") or "") > hoje.isoformat():
        return {"idade": "menor", "volta": d["volta"]}
    return {"idade": "falta"}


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
    if (hoje.year - n.year) - ((hoje.month, hoje.day) < (n.month, n.day)) >= MINIMA:
        return {"maior": True, "em": hoje.isoformat()}
    m = n.year * 12 + n.month - 1 + MINIMA * 12 + 1        # o mês seguinte ao aniversário: não dá para saber o dia por ele
    return {"maior": False, "volta": f"{m // 12:04d}-{m % 12 + 1:02d}-01"}
