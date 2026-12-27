"""Idade no jogo: mínima de 16 anos, com modo protegido até os 18 · regras puras, sem banco e sem rede.

A pergunta é feita uma vez, depois de entrar. A data de nascimento NÃO é guardada.
Documento por conta: {"maior": True, "em": dia} para quem tem 18 ou mais; para os outros, {"maior": False, "adulto_em": "AAAA-MM-01"}, só o mês
em que a pessoa já terá 18 (e "pode": True se já tinha 16 ao responder). Com ele a proteção acaba sozinha e quem ainda não tem 16 entra na hora certa.
"loja": {"ate": 15} é a faixa que a Google Play informou, quando informa. Ela só aperta a proteção, nunca afrouxa; some quando a loja diz 18 ou mais."""
from __future__ import annotations

from datetime import date

MINIMA = 16
ADULTO = 18


def situacao(doc: dict | None, hoje: date) -> dict:
    """O que a pessoa informou, apertado pelo que a loja informou."""
    s = _informada(doc, hoje)
    ate = ((doc or {}).get("loja") or {}).get("ate")
    if ate is None or s["idade"] != "ok":
        return s
    return {"idade": "menor", "loja": True} if ate < MINIMA else {"idade": "ok", "protegido": True}


def sinal_da_loja(doc: dict | None, ate: int | None, hoje: date) -> dict:
    """O documento com a faixa da Google Play: `ate` é a maior idade possível da pessoa, ou None quando ela tem 18 ou mais."""
    d = {k: v for k, v in (doc or {}).items() if k != "loja"}
    return d if ate is None or ate >= ADULTO else {**d, "loja": {"ate": int(ate), "em": hoje.isoformat()}}


def _informada(doc: dict | None, hoje: date) -> dict:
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
    if _informada(doc, hoje)["idade"] != "falta":
        return doc
    try:
        n = date(ano, mes, dia)
    except ValueError:
        raise ValueError("Confira a data de nascimento.")
    if not 0 <= hoje.year - n.year <= 120 or n > hoje:
        raise ValueError("Confira a data de nascimento.")
    loja = {k: v for k, v in (doc or {}).items() if k == "loja"}
    anos = (hoje.year - n.year) - ((hoje.month, hoje.day) < (n.month, n.day))
    if anos >= ADULTO:
        return {**loja, "maior": True, "em": hoje.isoformat()}
    m = n.year * 12 + n.month - 1 + ADULTO * 12 + 1        # o mês seguinte ao aniversário: não dá para saber o dia por ele
    return {**loja, "maior": False, "adulto_em": f"{m // 12:04d}-{m % 12 + 1:02d}-01", **({"pode": True} if anos >= MINIMA else {})}
