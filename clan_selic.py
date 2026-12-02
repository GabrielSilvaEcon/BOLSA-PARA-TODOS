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

URL = "https://api.bcb.gov.br/dados/serie/bcdata.sgs.432/dados/ultimos/{n}?formato=json"          # formato antigo (o BCB passou a responder 400 a ele)
URL_PERIODO = "https://api.bcb.gov.br/dados/serie/bcdata.sgs.432/dados?formato=json&dataInicial={ini}&dataFinal={fim}"   # formato por intervalo de datas
FONTE = "BCB SGS 432 (meta Selic, % a.a.)"
BRT = timezone(timedelta(hours=-3))


class FonteIndisponivel(Exception):
    """A fonte respondeu com erro (ou não respondeu); `detalhe` diz o código HTTP / tipo de falha para o diagnóstico."""
    def __init__(self, detalhe: str):
        super().__init__(detalhe)
        self.detalhe = detalhe


TENTATIVAS = 3
ESPERA_S = (2.0, 6.0)          # espera antes da 2ª e da 3ª tentativa


def _urls(n: int, agora: datetime | None = None) -> list[str]:
    """Primeiro o intervalo de datas (últimos ~`n` dias, bem abaixo do limite de 10 anos do BCB); depois o formato antigo `ultimos/N`."""
    fim = (agora or datetime.now(timezone.utc)).astimezone(BRT)
    ini = fim - timedelta(days=n)
    return [URL_PERIODO.format(ini=ini.strftime("%d/%m/%Y"), fim=fim.strftime("%d/%m/%Y")), URL.format(n=n)]


def _buscar(n: int = 400, http_get=None, dormir=None) -> list[dict]:
    """Busca as metas dos últimos ~`n` dias. Por endereço: repete só falhas passageiras (rede, timeout, 429, 5xx);
    4xx (exceto 429) é definitivo para aquele endereço e passa ao próximo. O erro final traz o código HTTP de cada tentativa."""
    import time
    import requests
    http_get = http_get or requests.get
    dormir = dormir or time.sleep
    falhas = []
    for url in _urls(n):
        detalhe = "sem resposta"
        for i in range(TENTATIVAS):
            try:
                r = http_get(url, timeout=20, headers={"User-Agent": "tickerhunters-reserva", "Accept": "application/json"})
                if r.status_code == 200:
                    return r.json()
                detalhe = f"HTTP {r.status_code}"
                if r.status_code != 429 and r.status_code < 500:
                    break                                         # recusa definitiva deste endereço: não repete
            except Exception as e:                                # rede, timeout, JSON inválido
                detalhe = e.__class__.__name__
            if i < TENTATIVAS - 1:
                dormir(ESPERA_S[min(i, len(ESPERA_S) - 1)])
        falhas.append(detalhe)
    raise FonteIndisponivel(" / ".join(falhas))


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
        motivo = getattr(e, "detalhe", e.__class__.__name__)
        return {"gravadas": 0, "erro": f"fonte indisponível ({motivo}); mantida a última taxa válida"}
    pts = interpretar(linhas)
    if not pts:
        return {"gravadas": 0, "erro": "resposta sem taxas válidas; mantida a última taxa válida"}
    n = sum(1 for vig, taxa in pts if R.registrar_taxa(vig, taxa, FONTE, agora))
    return {"gravadas": n, "ultima": {"vigencia": pts[-1][0], "taxa_aa": pts[-1][1]}}
