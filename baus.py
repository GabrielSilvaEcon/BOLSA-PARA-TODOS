"""Cofres: os de vitória e o que sai de cada um; e os baús por progresso do app antigo (marcos do passe e semana de ofensiva).
Módulo puro, sem Streamlit, rede ou banco: só decide QUAIS baús a pessoa tem direito a abrir, a partir do estado já derivado do estudo. Quem sorteia, credita e impede abrir duas vezes é o servidor (tickercoins.py).
O passe continua gratuito e sem pagar nada por si: o baú é um bônus separado, aberto por ação da pessoa, em TC (XP e T$ seguem independentes)."""
from __future__ import annotations

import hashlib
from datetime import date

ORIGENS = ("marco", "semanal", "vitoria")
VITORIAS_DIA = 4                    # só as 4 primeiras vitórias do dia dão cofre
MAX_COFRES = 4                      # espaços de cofre de vitória na tela inicial: com os 4 cheios, a vitória não dá cofre
DIAS_SEMANA_OFENSIVA = 7
# raridade do baú de cada marco do passe (1 a 10): quanto mais longe, mais raro
RARIDADE_MARCO = {1: "comum", 2: "comum", 3: "comum", 4: "raro", 5: "raro", 6: "raro", 7: "epico", 8: "epico", 9: "epico", 10: "lendario"}


# Cada cofre traz UM prêmio só: (tipo, valor ou raridade da peça, chance em %). As chances de cada cofre somam 100.
# "golpe" = um golpe que só sai do cofre (quem já tem ganha uma peça de avatar lendária). "fragmentos" = cópias de um setup · "ts" = T$ na Carteira · "avatar" = uma peça de avatar que a pessoa ainda não tem.
PREMIOS = {
    "comum": (("fragmentos", 5, 72), ("ts", 300, 25), ("avatar", "comum", 3)),
    "raro": (("fragmentos", 10, 62), ("ts", 600, 26), ("avatar", "raro", 12)),
    "epico": (("fragmentos", 15, 50), ("ts", 1200, 20), ("avatar", "epico", 30)),
    "lendario": (("fragmentos", 30, 38), ("avatar", "lendario", 50), ("golpe", "golpe_sino", 12)),
}
TS_NO_LUGAR = {"fragmentos": 60, "avatar": {"raro": 800, "epico": 1500, "lendario": 3000}}     # sem setup ou peça nova para dar: vira T$ (por cópia / por peça)
TC_SEM_PECA = 10                                    # cofre de quem já tem todas as peças de avatar: TC, nunca T$ ("avatar" acima só vale para os cenários da liga, que não se compram)


def sortear(semente: str, raridade: str) -> dict:
    """O prêmio do cofre: sempre o mesmo para a mesma semente (conta + cofre). {"tipo", "valor"} ou {"tipo": "avatar", "raridade"}."""
    x = int(hashlib.sha256(f"cofre|{semente}".encode()).hexdigest()[:12], 16) % 10_000 / 100
    for tipo, v, chance in PREMIOS.get(raridade, PREMIOS["comum"]):
        if x < chance:
            break
        x -= chance
    return {"tipo": tipo, "raridade" if tipo == "avatar" else "valor": v}


def chances(pesos: dict) -> dict:
    """O que o app mostra em CHANCES DOS COFRES, tirado das mesmas tabelas do sorteio. `pesos` = raridade -> {"peso"} do cofre de vitória.
    {"vitoria": {raridade: %}, "premios": {raridade: [{"tipo", "valor" ou "raridade", "pct"}]}}"""
    p = {r: int(o.get("peso", 0)) for r, o in (pesos or {}).items() if int(o.get("peso", 0)) > 0}
    soma = sum(p.values())
    return {"vitoria": {r: round(100 * v / soma, 1) for r, v in p.items()},
            "premios": {r: [{"tipo": t, "raridade" if t == "avatar" else "valor": v, "pct": c} for t, v, c in linhas] for r, linhas in PREMIOS.items()}}


def baus_do_passe(estado: dict) -> list[dict]:
    """Um baú por marco já alcançado na temporada (`passe.estado`). `ref` = temporada + número do marco: único por temporada."""
    out = []
    for m in (estado or {}).get("marcos", []):
        if m.get("ok"):
            n = int(m["n"])
            out.append({"origem": "marco", "ref": f"{estado['id']}:{n}", "raridade": RARIDADE_MARCO.get(n, "comum"), "rotulo": f"Cofre da Temporada {n}"})
    return out


def bau_semanal(ofensiva: int, hoje: date) -> dict | None:
    """Um baú por semana (ISO) em que a ofensiva atual está em 7 dias ou mais. A raridade só sai no sorteio, ao abrir."""
    if int(ofensiva) < DIAS_SEMANA_OFENSIVA:
        return None
    ano, sem, _ = hoje.isocalendar()
    return {"origem": "semanal", "ref": f"{ano}-W{sem:02d}", "raridade": None, "rotulo": "Cofre da Ofensiva"}


def todos(estado_passe: dict, ofensiva: int, hoje: date) -> list[dict]:
    b = baus_do_passe(estado_passe)
    s = bau_semanal(ofensiva, hoje)
    return b + ([s] if s else [])


def cofre_vitoria(doc: dict | None, ref: str, raridade: str, dia: str) -> bool:
    """Guarda 1 cofre pela vitória `ref` (uma vez por partida, até VITORIAS_DIA por dia). Com os espaços cheios não guarda. True = ganhou."""
    if ref in doc.setdefault("ids", []) or len(doc.setdefault("slots", [])) >= MAX_COFRES or restam_hoje(doc, dia) <= 0:
        return False
    doc["hoje"] = {"dia": dia, "n": VITORIAS_DIA - restam_hoje(doc, dia) + 1}
    doc["ids"] = (doc["ids"] + [ref])[-200:]
    doc["slots"].append({"ref": ref, "raridade": raridade})
    return True


def restam_hoje(doc: dict | None, dia: str) -> int:
    """Quantos cofres de vitória ainda dá para ganhar no dia."""
    h = (doc or {}).get("hoje") or {}
    return VITORIAS_DIA - (int(h.get("n") or 0) if h.get("dia") == dia else 0)


def elegiveis_vitoria(doc: dict | None) -> list[dict]:
    return [{"origem": "vitoria", "ref": s["ref"], "raridade": s["raridade"], "rotulo": "Cofre da Vitória"} for s in (doc or {}).get("slots", [])]
