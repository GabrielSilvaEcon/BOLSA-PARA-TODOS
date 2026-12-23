"""Relatório do Trader (Hoje, Semana e Temporada): os números das partidas do Trade Battle, guardados por dia.

Regras puras, sem banco e sem rede. O documento da conta é {"dias": {"2026-12-23": {...}}} e cada dia guarda só somas:
  t resultado (T$) · n partidas · o operações · g/gn soma e número de ganhos · p/pn soma e número de perdas · m melhor operação ·
  s saldo do Trade antes da primeira partida do dia · nt notas do Mentor (id → [soma, quantas]) · v resultado de cada partida (só do dia mais novo)
É estatística: nada aqui mexe em saldo, troféus ou XP."""
from __future__ import annotations

from datetime import date, timedelta

CHAVE = "trade_relatorio"
DIAS_MAX = 70                      # a temporada é o mês: cobre a atual e a passada inteiras
PARTIDAS_DIA = 60                  # resultados guardados um a um no dia
BARRAS_HOJE = 7                    # barras do gráfico de Hoje: as últimas partidas
PERIODOS = ("hoje", "semana", "temporada")
NOTAS = {"tendencia": "Tendência", "momento": "Entrada", "risco": "Risco", "disciplina": "Disciplina"}
_SEMANA = ("SEG", "TER", "QUA", "QUI", "SEX", "SÁB", "DOM")


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _dias(doc) -> dict:
    d = (doc or {}).get("dias") if isinstance(doc, dict) else None
    return {k: v for k, v in d.items() if isinstance(v, dict)} if isinstance(d, dict) else {}


def anotar(doc, dia: str, pnl: float, ops: list[float], saldo_antes: float | None = None, notas: list | None = None) -> dict:
    """Soma UMA partida no dia. Quem chama garante que a partida entra uma vez só. Devolve o documento novo."""
    dias = {k: dict(v) for k, v in _dias(doc).items()}
    d = dias.get(dia) or {"t": 0.0, "n": 0, "o": 0, "g": 0.0, "gn": 0, "p": 0.0, "pn": 0, "m": None, "s": saldo_antes if _num(saldo_antes) else None, "nt": {}, "v": []}
    ops = [float(x) for x in ops if _num(x)]
    ganhos, perdas = [x for x in ops if x > 0], [-x for x in ops if x < 0]
    d["t"], d["n"], d["o"] = round(d["t"] + float(pnl), 2), d["n"] + 1, d["o"] + len(ops)
    d["g"], d["gn"] = round(d["g"] + sum(ganhos), 2), d["gn"] + len(ganhos)
    d["p"], d["pn"] = round(d["p"] + sum(perdas), 2), d["pn"] + len(perdas)
    if ops:
        d["m"] = round(max(ops) if d["m"] is None else max(d["m"], max(ops)), 2)
    nt = {k: list(v) for k, v in (d.get("nt") or {}).items()}
    for x in notas or []:
        if isinstance(x, dict) and x.get("id") in NOTAS and _num(x.get("valor")):
            s, q = nt.get(x["id"]) or (0, 0)
            nt[x["id"]] = [s + x["valor"], q + 1]
    d["nt"], d["v"] = nt, ((d.get("v") or []) + [round(float(pnl), 2)])[-PARTIDAS_DIA:]
    dias[dia] = d
    dias = {k: dias[k] for k in sorted(dias)[-DIAS_MAX:]}
    for k in list(dias)[:-1]:                                     # partida a partida só interessa no dia mais novo
        dias[k].pop("v", None)
    return {"dias": dias}


def intervalo(periodo: str, hoje: date) -> tuple[date, date, date]:
    """(início, início do período anterior, fim exclusivo) do período em que `hoje` está."""
    um = timedelta(days=1)
    if periodo == "hoje":
        return hoje, hoje - um, hoje + um
    if periodo == "semana":
        ini = hoje - timedelta(days=hoje.weekday())
        return ini, ini - timedelta(days=7), ini + timedelta(days=7)
    ini = hoje.replace(day=1)
    return ini, (ini - um).replace(day=1), (ini + timedelta(days=32)).replace(day=1)


def _barras(periodo: str, dias: dict, ini: date, fim: date) -> list[list]:
    """[rótulo, valor ou None]: partidas de hoje, dias da semana ou blocos de sete dias da temporada."""
    if periodo == "hoje":
        v = (dias.get(ini.isoformat()) or {}).get("v") or []
        n0 = max(0, len(v) - BARRAS_HOJE)
        return [[f"{n0 + i + 1}ª", x] for i, x in enumerate(v[n0:])]
    if periodo == "semana":
        return [[_SEMANA[i], (dias.get((ini + timedelta(days=i)).isoformat()) or {}).get("t")] for i in range(7)]
    out, total = [], (fim - ini).days
    for a in range(0, total, 7):
        b = min(a + 7, total)
        ts = [dias[k]["t"] for k in ((ini + timedelta(days=i)).isoformat() for i in range(a, b)) if k in dias]
        out.append([f"{a + 1}-{b}" if b > a + 1 else f"{b}", round(sum(ts), 2) if ts else None])
    return out


def relatorio(doc, periodo: str, hoje: date) -> dict:
    """Os números de um período. O que não dá para calcular vem None (a tela mostra um traço), nunca um valor inventado."""
    dias = _dias(doc)
    ini, ant, fim = intervalo(periodo, hoje)
    ds = [dias[k] for k in sorted(dias) if ini.isoformat() <= k < fim.isoformat()]
    da = [dias[k] for k in dias if ant.isoformat() <= k < ini.isoformat()]

    def soma(c: str) -> float:
        return sum(d.get(c) or 0 for d in ds)

    total, o, g, gn, p, pn = round(soma("t"), 2), int(soma("o")), soma("g"), int(soma("gn")), soma("p"), int(soma("pn"))
    base = ds[0].get("s") if ds else None
    nt: dict = {}
    for d in ds:
        for k, (s, q) in (d.get("nt") or {}).items():
            a, b = nt.get(k) or (0, 0)
            nt[k] = (a + s, b + q)
    notas = sorted(({"id": k, "nome": NOTAS[k], "valor": round(s / q)} for k, (s, q) in nt.items() if k in NOTAS and q), key=lambda x: -x["valor"])
    ms = [d["m"] for d in ds if _num(d.get("m"))]
    return {"total": total, "partidas": int(soma("n")), "pct": round(total / base * 100, 2) if _num(base) and base > 0 else None,
            "anterior": round(sum(d["t"] for d in da), 2) if da else None, "barras": _barras(periodo, dias, ini, fim),
            "operacoes": o, "acerto": round(gn / o * 100) if o else None, "fator": round(g / p, 2) if p > 0 else None,
            "ganho_medio": round(g / gn, 2) if gn else None, "perda_media": round(p / pn, 2) if pn else None, "melhor": max(ms) if ms else None,
            "forte": notas[0] if notas else None, "melhorar": notas[-1] if len(notas) > 1 else None}
