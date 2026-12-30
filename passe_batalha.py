"""Passe de temporada · regras puras, sem banco e sem rede.

Uma temporada = um mês (a mesma dos troféus). Cada partida online dá pontos (vitória 10, empate 6, derrota 4);
a cada PONTOS_NIVEL pontos sobe um nível, até NIVEIS. Cada nível tem um prêmio na trilha grátis e outro na premium.
A trilha premium é liberada uma vez por temporada (só com dinheiro, pela Google Play; nunca com TC).
Documento por conta: {"temp": "2026-12", "pts": 0, "premium": False, "resg": ["g1", "p1", ...], "ids": [partidas já contadas]}
"""
from __future__ import annotations

NIVEIS = 50
PONTOS_NIVEL = 30
PONTOS = {"vitoria": 10, "empate": 6, "derrota": 4}
PRECO_PREMIUM = "19,90"                            # em reais, por temporada; a compra ainda não está ligada (falta a cobrança da Google Play)
IDS_MAX = 300
ITEM_PREMIUM = "com_trono"                         # quem ativa o Premium ganha na hora e fica com ele para sempre
JAQUETA = "av_jaqueta_ouro"                        # a outra peça exclusiva: é de quem tem ou já teve o Premium (vale enquanto ITEM_PREMIUM for da pessoa)
TS_SEM_SETUP = 200                                 # quem já completou todos os setups recebe T$ no lugar

# A grátis é bem menor que a premium (decisão do dono): prêmio só nos níveis pares, setups e T$ se alternando, e nenhum visual.
# A premium tem prêmio em todos os níveis: estes são os especiais; nos outros alterna TC e peças de avatar.
# A premium é paga: só dá aparência e TC (que só compra aparência). Nunca setups, que mudam o resultado da partida.
_AVATAR_P = {25: "epico", 40: "epico", 45: "epico", 50: "lendario"}
_TC_P = {10: 50, 20: 50, 30: 50}
TC_NIVEL_P = 10
_ITENS_P = {4: "velas_retro", 8: "fbat_cidade", 12: "velas_gelo", 16: "fbat_espaco", 24: "velas_neon", 28: "fbat_wallstreet", 32: "velas_ouro", 36: "fbat_vulcao"}


def vazio(temp: str) -> dict:
    return {"temp": temp, "pts": 0, "premium": False, "resg": [], "ids": []}


def sanear(doc: dict | None, temp: str) -> dict:
    """Documento válido da temporada `temp` (temporada nova = passe novo, do zero)."""
    d = doc or {}
    if d.get("temp") != temp:
        return vazio(temp)
    return {"temp": temp, "pts": max(0, int(d.get("pts") or 0)), "premium": bool(d.get("premium")),
            "resg": [str(x) for x in (d.get("resg") or [])], "ids": [str(x) for x in (d.get("ids") or [])][-IDS_MAX:]}


def nivel(pts: int) -> int:
    return min(NIVEIS, pts // PONTOS_NIVEL)


def premio(n: int, trilha: str) -> dict:
    """Prêmio do nível `n` (1..NIVEIS) na trilha 'g' (grátis) ou 'p' (premium).
    Premium = só estilo (visuais, avatares e TC), nunca T$ nem setups.
    {"tipo": "ts", "valor"} · {"tipo": "fragmentos", "valor"} · {"tipo": "tc", "valor"} · {"tipo": "item", "id"} · {"tipo": "avatar", "raridade"} · {"tipo": "nada"} (nível sem prêmio na grátis)."""
    if trilha == "g":
        if n % 2:
            return {"tipo": "nada"}
        return {"tipo": "ts", "valor": 200} if n % 4 else {"tipo": "fragmentos", "valor": 5}
    if n in _AVATAR_P:
        return {"tipo": "avatar", "raridade": _AVATAR_P[n]}
    if n in _TC_P:
        return {"tipo": "tc", "valor": _TC_P[n]}
    if n in _ITENS_P:
        return {"tipo": "item", "id": _ITENS_P[n]}
    return {"tipo": "tc", "valor": TC_NIVEL_P} if n % 2 else {"tipo": "avatar", "raridade": "raro"}


def no_lugar() -> dict:
    """O que entra no lugar de um visual que a pessoa já tem: TC, nunca T$. Visual se compra, T$ evolui setup, e o que se paga não pode mudar a partida."""
    return {"tipo": "tc", "valor": TC_NIVEL_P}


def somar(doc: dict, pid: str, resultado: str) -> int:
    """Conta os pontos de UMA partida (uma vez por id). Devolve os pontos ganhos (0 se já contou)."""
    pid = str(pid)
    if not pid or pid in doc["ids"] or resultado not in PONTOS:
        return 0
    doc["ids"] = (doc["ids"] + [pid])[-IDS_MAX:]
    ganho = PONTOS[resultado]
    doc["pts"] += ganho
    return ganho


def pode_resgatar(doc: dict, n: int, trilha: str) -> tuple[bool, str]:
    if trilha not in ("g", "p") or not (1 <= n <= NIVEIS):
        return False, "Prêmio inválido."
    if premio(n, trilha)["tipo"] == "nada":
        return False, "Este nível só tem prêmio no Passe Premium."
    if f"{trilha}{n}" in doc["resg"]:
        return False, "Você já pegou este prêmio."
    if nivel(doc["pts"]) < n:
        return False, f"Chegue ao nível {n} do passe."
    if trilha == "p" and not doc["premium"]:
        return False, "Este prêmio é do Passe Premium."
    return True, ""


def tela(doc: dict) -> dict:
    """O que o app desenha: nível, barra, e a lista de níveis com os prêmios das duas trilhas e o estado de cada um."""
    nv = nivel(doc["pts"])
    linhas = []
    for n in range(1, NIVEIS + 1):
        lin = {"nivel": n}
        for t in ("g", "p"):
            ok, _ = pode_resgatar(doc, n, t)
            lin[t] = {**premio(n, t), "pego": f"{t}{n}" in doc["resg"], "pode": ok}
        linhas.append(lin)
    return {"temp": doc["temp"], "pts": doc["pts"], "nivel": nv, "niveis": NIVEIS, "pontos_nivel": PONTOS_NIVEL,
            "no_nivel": doc["pts"] - nv * PONTOS_NIVEL if nv < NIVEIS else PONTOS_NIVEL,
            "premium": doc["premium"], "preco_reais": PRECO_PREMIUM, "pontos": dict(PONTOS), "linhas": linhas}
