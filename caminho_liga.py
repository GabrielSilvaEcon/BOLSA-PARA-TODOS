"""Caminho da liga · regras puras, sem banco e sem rede.

A cada PASSO troféus há um prêmio, resgatado no toque e uma vez só na vida da conta. Vale o RECORDE de troféus: cair ou virar a temporada
não tira o que já foi alcançado. O começo de cada liga (400, 1.000, ...) é o portal: dá um item de avatar. Os prêmios melhoram a cada liga.
Nunca dá TickerCoins (TC é moeda paga). Valores provisórios: o balanceamento da economia fica para o fim do app.
Documento por conta: {"resg": [100, 200, ...]}. O recorde sai do documento de troféus (a temporada atual e as que já acabaram).
"""
from __future__ import annotations

import trofeus as TF

PASSO = 100
PASSO_LENDA, FIM = 200, 6000            # na Lenda (sem teto) os prêmios vêm de 200 em 200, até aqui
TS_NO_LUGAR = {"fragmentos": 60, "avatar": {"raro": 800, "epico": 1500, "lendario": 3000}}     # sem carta ou item novo para dar: vira T$

# prêmios de cada liga, na ordem do caminho ("ts" valor · "c" cópias de uma carta · nome = cofre dessa raridade)
_LIGAS = (
    (("ts", 200), ("c", 3), "comum"),                                                                                          # Bronze 100-300
    (("ts", 300), ("c", 5), "comum", ("ts", 400), "raro"),                                                                     # Prata 500-900
    ("raro", ("ts", 500), ("c", 10), "epico", ("ts", 800), ("c", 12), "epico"),                                                # Ouro 1.100-1.700
    (("ts", 1000), ("c", 15), "epico", ("ts", 1200), ("c", 15), "epico", ("ts", 1500), ("c", 18), "lendario"),                 # Platina 1.900-2.700
    (("ts", 2000), ("c", 20), "epico", ("ts", 2500), ("c", 20), "lendario", ("ts", 3000), ("c", 25), "epico", ("ts", 3500), "lendario"),  # Diamante 2.900-3.900
    (("ts", 5000), ("c", 30), "lendario", ("ts", 5500), ("c", 30), "lendario", ("ts", 6000), ("c", 35), ("ts", 8000), "lendario"),  # Lenda 4.200-6.000
)
_PORTAIS = ("raro", "raro", "epico", "epico", "lendario")                                                                       # Prata, Ouro, Platina, Diamante, Lenda


def _premio(p) -> dict:
    if isinstance(p, str):
        return {"tipo": "cofre", "raridade": p}
    return {"tipo": "ts" if p[0] == "ts" else "fragmentos", "valor": p[1]}


def _montar() -> list[dict]:
    out = []
    for i, (premios, d) in enumerate(zip(_LIGAS, TF.DIVISOES)):
        if i:
            out.append({"m": d[2], "liga": i, "portal": True, "premio": {"tipo": "avatar", "raridade": _PORTAIS[i - 1]}})
        passo = PASSO_LENDA if i == len(TF.DIVISOES) - 1 else PASSO
        for k, p in enumerate(premios):
            out.append({"m": d[2] + passo * (k + 1), "liga": i, "portal": False, "premio": _premio(p)})
    return out


PASSOS = _montar()
_POR_M = {p["m"]: p for p in PASSOS}


def sanear(doc: dict | None) -> dict:
    return {"resg": sorted({int(x) for x in ((doc or {}).get("resg") or []) if isinstance(x, (int, float)) and int(x) in _POR_M})}


def recorde(trof: dict | None, jogo: str = "trade") -> int:
    """O maior número de troféus que a conta já teve: o da temporada atual ou o de alguma que já acabou."""
    t = trof or {}
    vals = [(t.get(jogo) or {}).get("max"), (t.get(jogo) or {}).get("t")]
    vals += [((f.get("jogos") or {}).get(jogo) or {}).get("max") for f in (t.get("premios") or {}).values() if isinstance(f, dict)]
    return max([int(v) for v in vals if isinstance(v, (int, float))] or [0])


def pode_resgatar(doc: dict, rec: int, m: int) -> tuple[bool, str]:
    if m not in _POR_M:
        return False, "Prêmio inválido."
    if m in doc["resg"]:
        return False, "Você já pegou este prêmio."
    if rec < m:
        return False, f"Chegue a {m} troféus para pegar este prêmio."
    return True, ""


def premio(m: int) -> dict:
    return dict(_POR_M[m]["premio"])


def prontos(doc: dict, rec: int) -> int:
    """Quantos prêmios já podem ser resgatados (a bolinha vermelha da tela inicial)."""
    return sum(1 for p in PASSOS if p["m"] <= rec and p["m"] not in doc["resg"])


def tela(doc: dict, rec: int) -> dict:
    return {"recorde": rec, "prontos": prontos(doc, rec),
            "passos": [{**p, "pego": p["m"] in doc["resg"], "pode": p["m"] <= rec and p["m"] not in doc["resg"]} for p in PASSOS]}
