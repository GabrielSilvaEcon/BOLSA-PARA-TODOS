"""Coleta da taxa Selic para a Reserva do Clã.

Fonte: Banco Central do Brasil, SGS série 432 (meta da taxa Selic, % ao ano) — https://api.bcb.gov.br/dados/serie/bcdata.sgs.432/dados
A taxa é guardada como fração anual efetiva (14,75 → 0.1475) com vigência a partir de 00:00 (Brasília) da data publicada. Só se grava quando o valor MUDA.
· Fonte fora do ar: nada é gravado e o sistema segue com a última taxa válida; nunca se inventa taxa.
· Vigências já gravadas nunca são alteradas (a semana fechada não é recalculada).
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

import clan_reserva as R
import clan_reserva_calculo as RC

URL = "https://api.bcb.gov.br/dados/serie/bcdata.sgs.432/dados/ultimos/{n}?formato=json"
FONTE = "BCB SGS 432 (meta Selic, % a.a.)"
BRT = timezone(timedelta(hours=-3))


def _buscar(n: int = 400) -> list[dict]:
    import requests
    r = requests.get(URL.format(n=n), timeout=20, headers={"User-Agent": "tickerhunters-reserva"})
    r.raise_for_status()
    return r.json()


def interpretar(linhas: list[dict]) -> list[tuple[str, str]]:
    """[{data: 'dd/mm/aaaa', valor: '14.75'}] → [(vigência ISO UTC, fração anual)] só nos dias em que a taxa mudou. Ignora linhas inválidas."""
    pts = []
    for x in linhas or []:
        try:
            d = datetime.strptime(str(x["data"]), "%d/%m/%Y").replace(tzinfo=BRT)
            v = RC.selic_pct_para_fracao(str(x["valor"]).replace(",", "."))
        except Exception:
            continue
        if 0 < v <= RC.D("1.0"):
            pts.append((d, v))
    pts.sort()
    out, anterior = [], None
    for d, v in pts:
        if v != anterior:
            out.append((d.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z"), str(v)))
            anterior = v
    return out


def coletar(buscar=None, agora: datetime | None = None) -> dict:
    try:
        linhas = (buscar or _buscar)()
    except Exception as e:
        return {"gravadas": 0, "erro": f"fonte indisponível ({e.__class__.__name__}); mantida a última taxa válida"}
    pts = interpretar(linhas)
    if not pts:
        return {"gravadas": 0, "erro": "resposta sem taxas válidas; mantida a última taxa válida"}
    n = sum(1 for vig, taxa in pts if R.registrar_taxa(vig, taxa, FONTE, agora))
    return {"gravadas": n, "ultima": {"vigencia": pts[-1][0], "taxa_aa": pts[-1][1]}}
