"""Caminho da liga · regras puras, sem banco e sem rede.

A cada PASSO troféus há um prêmio, resgatado no toque. Vale o recorde de troféus DA TEMPORADA: cair não tira o que já foi alcançado. Na virada do
mês todos voltam para a primeira liga e os prêmios voltam junto; o que não foi resgatado se perde. O começo de cada liga (400, 1.000, ...) é o
portal: na primeira vez da vida dá o CENÁRIO DA ARENA e a PEÇA DE CABEÇA daquela liga (não se vendem na Loja; a da Sardinha vem no ponto 100); nas outras temporadas dá T$. Os prêmios melhoram a
cada liga. Nunca dá TickerCoins (TC é moeda paga).
Documento por conta: {"temp": "2026-12", "resg": [100, 200, ...], "arenas": [400, ...]}. O recorde sai do documento de troféus.
"""
from __future__ import annotations

import trofeus as TF
from baus import TS_NO_LUGAR

PASSO = 100
PASSO_LENDA, FIM = 200, 6000            # na Lenda (sem teto) os prêmios vêm de 200 em 200, até aqui

# prêmios de cada liga, na ordem do caminho ("ts" valor · "c" cópias de uma carta · nome = cofre dessa raridade)
_LIGAS = (
    (("ts", 200), ("c", 3), "comum"),                                                                                          # Bronze 100-300
    (("ts", 300), ("c", 5), "comum", ("ts", 400), "raro"),                                                                     # Prata 500-900
    ("raro", ("ts", 500), ("c", 10), "epico", ("ts", 800), ("c", 12), "epico"),                                                # Ouro 1.100-1.700
    (("ts", 1000), ("c", 15), "epico", ("ts", 1200), ("c", 15), "epico", ("ts", 1500), ("c", 18), "lendario"),                 # Platina 1.900-2.700
    (("ts", 2000), ("c", 20), "epico", ("ts", 2500), ("c", 20), "lendario", ("ts", 3000), ("c", 25), "epico", ("ts", 3500), "lendario"),  # Diamante 2.900-3.900
    (("ts", 5000), ("c", 30), "lendario", ("ts", 5500), ("c", 30), "lendario", ("ts", 6000), ("c", 35), ("ts", 8000), "lendario"),  # Lenda 4.200-6.000
)
# o cenário da arena de cada liga (id em personagem.CENARIOS) e a raridade dele: Atum, Peixe-Espada, Tubarão, Orca e Baleia
_ARENAS = (("liga_atum", "raro"), ("liga_espada", "raro"), ("liga_tubarao", "epico"), ("liga_orca", "epico"), ("liga_baleia", "lendario"))
SETUP_BALEIA, MARCO_BALEIA = "golpe_baleia", TF.DIVISOES[-1][2]       # quem entra na última liga ganha também o setup especial dela, uma vez na vida
# a peça de cabeça de cada liga (personagem.CABECAS_LIGA), uma vez na vida: a da Sardinha no primeiro ponto do caminho, as outras na entrada da liga
CABECAS = {PASSO: "liga_sardinha", **{d[2]: a[0] for d, a in zip(TF.DIVISOES[1:], _ARENAS)}}


def _premio(p) -> dict:
    if isinstance(p, str):
        return {"tipo": "cofre", "raridade": p}
    return {"tipo": "ts" if p[0] == "ts" else "fragmentos", "valor": p[1]}


def _montar() -> list[dict]:
    out = []
    for i, (premios, d) in enumerate(zip(_LIGAS, TF.DIVISOES)):
        if i:
            out.append({"m": d[2], "liga": i, "portal": True, "premio": {"tipo": "avatar", "raridade": _ARENAS[i - 1][1], "cenario": _ARENAS[i - 1][0], "cabeca": CABECAS[d[2]], **({"setup": SETUP_BALEIA} if d[2] == MARCO_BALEIA else {})}})
        passo = PASSO_LENDA if i == len(TF.DIVISOES) - 1 else PASSO
        for k, p in enumerate(premios):
            out.append({"m": d[2] + passo * (k + 1), "liga": i, "portal": False, "premio": {**_premio(p), **({"cabeca": CABECAS[PASSO]} if i == k == 0 else {})}})
    return out


PASSOS = _montar()
_POR_M = {p["m"]: p for p in PASSOS}


def sanear(doc: dict | None, temp: str) -> dict:
    """Documento da temporada `temp`: na virada os prêmios voltam; os visuais das ligas já ganhos ("arenas") ficam anotados para sempre."""
    d = doc or {}
    lista = lambda k: sorted({int(x) for x in (d.get(k) or []) if isinstance(x, (int, float)) and int(x) in _POR_M})
    resg = lista("resg")
    if d.get("temp") == temp:
        return {"temp": temp, "resg": resg, "arenas": lista("arenas")}
    return {"temp": temp, "resg": [], "arenas": sorted(set(lista("arenas")) | {m for m in resg if m in CABECAS})}


def recorde(trof: dict | None, jogo: str = "trade") -> int:
    """O maior número de troféus que a conta já teve na vida: abre os setups de cada liga, que não fecham mais."""
    t = trof or {}
    vals = [da_temporada(t, jogo)]
    vals += [((f.get("jogos") or {}).get(jogo) or {}).get("max") for f in (t.get("premios") or {}).values() if isinstance(f, dict)]
    return max(int(v) for v in vals if isinstance(v, (int, float)))


def da_temporada(trof: dict | None, jogo: str = "trade") -> int:
    """O maior número de troféus nesta temporada: é o que vale para os prêmios do caminho."""
    g = (trof or {}).get(jogo) or {}
    return max([int(v) for v in (g.get("max"), g.get("t")) if isinstance(v, (int, float))] or [0])


def pode_resgatar(doc: dict, rec: int, m: int) -> tuple[bool, str]:
    if m not in _POR_M:
        return False, "Prêmio inválido."
    if m in doc["resg"]:
        return False, "Você já pegou este prêmio."
    if rec < m:
        return False, f"Chegue a {m} troféus para pegar este prêmio."
    return True, ""


def premio(doc: dict, m: int) -> dict:
    """O prêmio do ponto `m` para esta conta: o portal cujo cenário a pessoa já ganhou numa temporada passada dá T$."""
    p = dict(_POR_M[m]["premio"])
    if p["tipo"] == "avatar" and m in doc["arenas"]:
        return {"tipo": "ts", "valor": TS_NO_LUGAR["avatar"][p["raridade"]]}
    if m in doc["arenas"]:
        p.pop("cabeca", None)
    return p


def visuais(m: int) -> dict:
    """O que o ponto `m` dá além do prêmio dele, uma vez na vida: {onde vai na resposta: id do item}."""
    return {**({"avatar": f"av_chapeu_{CABECAS[m]}"} if m in CABECAS else {}), **({"golpe": SETUP_BALEIA} if m == MARCO_BALEIA else {})}


def prontos(doc: dict, rec: int) -> int:
    """Quantos prêmios já podem ser resgatados (a bolinha vermelha da tela inicial)."""
    return sum(1 for p in PASSOS if p["m"] <= rec and p["m"] not in doc["resg"])


def tela(doc: dict, rec: int) -> dict:
    return {"recorde": rec, "prontos": prontos(doc, rec),
            "passos": [{**p, "premio": premio(doc, p["m"]), "pego": p["m"] in doc["resg"], "pode": p["m"] <= rec and p["m"] not in doc["resg"]} for p in PASSOS]}
