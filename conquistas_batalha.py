"""Conquistas das batalhas: medalhas em 3 níveis (bronze, prata, ouro), missões do dia e a vitrine do perfil.
Módulo puro (sem rede nem banco): o servidor guarda o documento e entrega os prêmios. Os valores são provisórios (balanceamento no fim)."""
from __future__ import annotations

NIVEIS = ("bronze", "prata", "ouro")
VITRINE_MAX = 3

# id, emblema, nome, descrição (com {meta}), contador, metas por nível
MEDALHAS = (
    {"id": "vitorias", "emblema": "🏆", "nome": "Vencedor", "desc": "Vença {meta} batalhas", "cont": "vitorias", "metas": (10, 50, 200)},
    {"id": "partidas", "emblema": "⚔️", "nome": "Veterano", "desc": "Jogue {meta} batalhas", "cont": "partidas", "metas": (25, 100, 500)},
    {"id": "sequencia", "emblema": "🔥", "nome": "Imparável", "desc": "Vença {meta} batalhas seguidas", "cont": "melhor_seq", "metas": (3, 5, 10)},
    {"id": "liga", "emblema": "🛡️", "nome": "Escalador", "desc": "Chegue à liga {meta}", "cont": "liga_max", "metas": (1, 2, 3),
     "nomes_meta": ("Prata", "Ouro", "Platina")},
    {"id": "dias", "emblema": "📅", "nome": "Assíduo", "desc": "Jogue batalhas em {meta} dias diferentes", "cont": "dias", "metas": (3, 15, 60)},
)
_POR_ID = {m["id"]: m for m in MEDALHAS}
PREMIO_NIVEL = {"bronze": {"tipo": "ts", "valor": 300}, "prata": {"tipo": "fragmentos", "valor": 10}, "ouro": {"tipo": "ts", "valor": 1500}}

# missões do dia: id, nome, contador do dia, meta, pontos do Ticker Pass
MISSOES = (
    {"id": "jogar3", "nome": "Jogue 3 batalhas", "cont": "partidas", "meta": 3, "pts": 15},
    {"id": "vencer2", "nome": "Vença 2 batalhas", "cont": "vitorias", "meta": 2, "pts": 20},
    {"id": "seq2", "nome": "Vença 2 seguidas", "cont": "seq", "meta": 2, "pts": 25},
)
_MIS_ID = {m["id"]: m for m in MISSOES}


def vazio() -> dict:
    return {"cont": {"vitorias": 0, "partidas": 0, "seq": 0, "melhor_seq": 0, "liga_max": 0, "dias": 0},
            "ult_dia": "", "ids": [], "resg": [], "dia": {"d": "", "partidas": 0, "vitorias": 0, "seq": 0, "resg": []}, "vitrine": []}


def sanear(doc: dict | None, hoje: str) -> dict:
    base = vazio()
    d = doc if isinstance(doc, dict) else {}
    out = {**base, **{k: d[k] for k in base if k in d}}
    out["cont"] = {**base["cont"], **{k: int(v) for k, v in (d.get("cont") or {}).items() if k in base["cont"] and isinstance(v, (int, float))}}
    dia = d.get("dia") if isinstance(d.get("dia"), dict) else {}
    out["dia"] = {**base["dia"], **dia} if dia.get("d") == hoje else {**base["dia"], "d": hoje}
    out["vitrine"] = [v for v in out.get("vitrine") or [] if v in _POR_ID][:VITRINE_MAX]
    return out


def registrar(doc: dict, pid: str, resultado: str, nivel_liga: int, hoje: str) -> bool:
    """Conta UMA partida (uma vez por `pid`). Devolve False se já contou."""
    if pid in doc["ids"]:
        return False
    doc["ids"] = (doc["ids"] + [pid])[-100:]
    c, dd = doc["cont"], doc["dia"]
    c["partidas"] += 1
    dd["partidas"] += 1
    if doc["ult_dia"] != hoje:
        doc["ult_dia"] = hoje
        c["dias"] += 1
    if resultado == "vitoria":
        c["vitorias"] += 1
        c["seq"] += 1
        dd["vitorias"] += 1
        dd["seq"] += 1
        c["melhor_seq"] = max(c["melhor_seq"], c["seq"])
    elif resultado == "derrota":
        c["seq"] = 0
        dd["seq"] = 0
    c["liga_max"] = max(c["liga_max"], int(nivel_liga))
    return True


def premio(nivel: str) -> dict:
    return dict(PREMIO_NIVEL[nivel])


def pode_resgatar(doc: dict, mid: str, nivel: str) -> tuple[bool, str]:
    m = _POR_ID.get(mid)
    if not m or nivel not in NIVEIS:
        return False, "Medalha não encontrada."
    if f"{mid}:{nivel}" in doc["resg"]:
        return False, "Você já pegou este prêmio."
    if doc["cont"][m["cont"]] < m["metas"][NIVEIS.index(nivel)]:
        return False, "Ainda falta para esta medalha."
    return True, ""


def missao_ok(doc: dict, mid: str) -> tuple[bool, str]:
    m = _MIS_ID.get(mid)
    if not m:
        return False, "Missão não encontrada."
    if mid in doc["dia"]["resg"]:
        return False, "Você já pegou esta missão hoje."
    if doc["dia"][m["cont"]] < m["meta"]:
        return False, "Ainda falta para esta missão."
    return True, ""


def pts_missao(mid: str) -> int:
    return int(_MIS_ID[mid]["pts"])


def nivel_atual(doc: dict, m: dict) -> int:
    """Quantos níveis (0..3) a medalha já alcançou."""
    v = doc["cont"][m["cont"]]
    return sum(1 for x in m["metas"] if v >= x)


def definir_vitrine(doc: dict, ids: list) -> list:
    """Até 3 medalhas já alcançadas (pelo menos bronze), sem repetir."""
    out = []
    for i in ids or []:
        m = _POR_ID.get(str(i))
        if m and m["id"] not in out and nivel_atual(doc, m) > 0:
            out.append(m["id"])
    doc["vitrine"] = out[:VITRINE_MAX]
    return doc["vitrine"]


def vitrine_publica(doc: dict) -> list[dict]:
    out = []
    for i in doc.get("vitrine") or []:
        m = _POR_ID[i]
        n = nivel_atual(doc, m)
        if n:
            out.append({"id": i, "emblema": m["emblema"], "nome": m["nome"], "nivel": NIVEIS[n - 1]})
    return out


def resumo(doc: dict) -> list[dict]:
    """Todas as medalhas com o nível alcançado (None = nenhum ainda) e quantos níveis já foram: é o painel do Meu Perfil."""
    out = []
    for m in MEDALHAS:
        n = nivel_atual(doc, m)
        out.append({"id": m["id"], "emblema": m["emblema"], "nome": m["nome"], "nivel": NIVEIS[n - 1] if n else None, "feitos": n, "total": len(NIVEIS)})
    return out


def tela(doc: dict) -> dict:
    meds = []
    for m in MEDALHAS:
        v = doc["cont"][m["cont"]]
        niveis = []
        for i, n in enumerate(NIVEIS):
            meta = m["metas"][i]
            alvo = m["nomes_meta"][i] if m.get("nomes_meta") else meta
            niveis.append({"nivel": n, "meta": meta, "desc": m["desc"].format(meta=alvo), "ok": v >= meta,
                           "pego": f"{m['id']}:{n}" in doc["resg"], "premio": premio(n)})
        meds.append({"id": m["id"], "emblema": m["emblema"], "nome": m["nome"], "valor": v, "alcancado": nivel_atual(doc, m), "niveis": niveis})
    mis = [{"id": m["id"], "nome": m["nome"], "meta": m["meta"], "progresso": min(doc["dia"][m["cont"]], m["meta"]),
            "pts": m["pts"], "pego": m["id"] in doc["dia"]["resg"]} for m in MISSOES]
    return {"medalhas": meds, "missoes": mis, "vitrine": doc["vitrine"], "recordes": {"melhor_seq": doc["cont"]["melhor_seq"], "vitorias": doc["cont"]["vitorias"]}}
