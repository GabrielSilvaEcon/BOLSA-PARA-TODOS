"""Degraus, ligas e temporadas dos jogos online (Trade Battle e Ticker Battle) · regras puras, sem banco e sem rede.

Cada jogo tem os seus degraus. Só partida ONLINE vale degrau (contra o sistema é treino). Vitória sobe 1 degrau, derrota desce 1, empate não muda.
Cada liga tem 10 degraus e, a cada 5, há um DEGRAU DE OURO (5 e 10): ao chegar nele, a pessoa nunca mais desce abaixo dele na temporada.
O campo `t` guardado é o degrau absoluto (0 a 59): liga = t // 10, degrau na liga = t % 10 + 1. (O nome do campo vem do tempo dos troféus.)
Temporada = mês do calendário (horário de Brasília). Na virada, todo mundo volta ao degrau 1 e recebe uma vez o prêmio da MAIOR liga
alcançada na temporada que acabou.
Documento por conta: {"temp": "2026-11", "trade": {"t", "max"}, "ticker": {...}, "ids": [...], "premios": {temp: {...}}}
"""
from __future__ import annotations

JOGOS = ("trade", "ticker")
DEGRAUS_LIGA = 10              # degraus em cada liga
OURO_A_CADA = 5                # degrau de ouro: o 5 e o 10 de cada liga
IDS_MAX = 300
ULTIMOS_MAX = 10               # últimos resultados online guardados por jogo (para a tela da liga)

# (id, nome, degrau absoluto onde a liga começa, cor, prêmio em TC no fim da temporada)
DIVISOES = (
    ("bronze", "Bronze", 0, "#E0803A", 10),
    ("prata", "Prata", 10, "#C0C7D4", 25),
    ("ouro", "Ouro", 20, "#F2B84B", 50),
    ("platina", "Platina", 30, "#9FC3E6", 80),
    ("diamante", "Diamante", 40, "#3D8BFF", 120),
    ("lenda", "Lenda", 50, "#FFC93C", 200),
)
TOPO = len(DIVISOES) * DEGRAUS_LIGA - 1      # último degrau (59)
PISO_RESET = 0


def eh_ouro(t: int) -> bool:
    return (int(t) % DEGRAUS_LIGA + 1) % OURO_A_CADA == 0


def piso(t: int) -> int:
    """O degrau abaixo do qual a pessoa não desce mais: o último degrau de ouro em que ela já está (ou o 1º degrau)."""
    t = max(0, min(TOPO, int(t or 0)))
    return max(0, (t + 1) // OURO_A_CADA * OURO_A_CADA - 1)


def divisao(t: int) -> dict:
    """A liga e o degrau de quem está no degrau absoluto `t`, com a próxima liga e quantos degraus faltam."""
    t = max(0, min(TOPO, int(t or 0)))
    i = t // DEGRAUS_LIGA
    d = DIVISOES[i]
    prox = DIVISOES[i + 1] if i + 1 < len(DIVISOES) else None
    deg = t % DEGRAUS_LIGA + 1
    return {"id": d[0], "nome": d[1], "min": d[2], "cor": d[3], "premio": d[4], "nivel": i,
            "degrau": deg, "degraus": DEGRAUS_LIGA, "ouro": eh_ouro(t), "piso": piso(t),
            "prox": ({"id": prox[0], "nome": prox[1], "min": prox[2]} if prox else None),
            "falta": (prox[2] - t) if prox else 0, "pct": round(deg / DEGRAUS_LIGA, 4)}


def tabela() -> list[dict]:
    return [{"id": i, "nome": n, "min": m, "cor": c, "premio": p, "degraus": DEGRAUS_LIGA} for i, n, m, c, p in DIVISOES]


def delta(meus: int, deles: float, placar: float) -> int:
    """Degraus ganhos (+1), perdidos (-1) ou 0 (empate). `deles` não conta mais (todo mundo vale 1 degrau). Perder no piso não desce."""
    meus = max(0, min(TOPO, int(meus or 0)))
    if placar > 0.5:
        return min(1, TOPO - meus)
    if placar < 0.5:
        return -min(1, meus - piso(meus))
    return 0


def placar_por_posicao(pos: int, n: int) -> float:
    """Partida com vários jogadores (Trade Battle): 1º = 1, último = 0, os do meio em proporção."""
    n = max(2, int(n))
    return max(0.0, min(1.0, (n - int(pos)) / (n - 1)))


def vazio(temp: str) -> dict:
    return {"temp": temp, "trade": {"t": 0, "max": 0}, "ticker": {"t": 0, "max": 0}, "ids": [], "premios": {}, "h2h": {}}


def sanear(doc: dict | None, temp: str) -> tuple[dict, dict | None]:
    """Documento válido para a temporada `temp`. Se ele era de uma temporada anterior, aplica a virada e devolve também o
    resumo dela ({temp, jogos: {jogo: {max, divisao}}, premio}) para o servidor pagar uma vez. Sem virada: (doc, None)."""
    d = dict(doc or {})
    if not d.get("temp"):
        return vazio(temp), None
    out = {"temp": d["temp"], "ids": [str(x) for x in (d.get("ids") or [])][-IDS_MAX:], "premios": dict(d.get("premios") or {})}
    for k in ("sem", "sem_ant", "trn", "ult"):                    # semana, semana passada, torneio e última partida
        if isinstance(d.get(k), dict):
            out[k] = dict(d[k])
    out["h2h"] = {str(h): dict(v) for h, v in (d.get("h2h") or {}).items() if isinstance(v, dict)}
    if isinstance(d.get("dsd_max"), (int, float)):            # melhor nota no Desafio do dia (de todos os tempos)
        out["dsd_max"] = float(d["dsd_max"])
    for j in JOGOS:
        g = d.get(j) or {}
        out[j] = {"t": max(0, int(g.get("t") or 0)), "max": max(0, int(g.get("max") or 0))}
        rec = [int(x) for x in (g.get("rec") or []) if isinstance(x, (int, float))][-ULTIMOS_MAX:]
        if rec:
            out[j]["rec"] = rec
    if out["temp"] == temp:
        return out, None
    fim = {"temp": out["temp"], "jogos": {}}
    melhor = 0
    for j in JOGOS:
        dv = divisao(out[j]["max"])
        fim["jogos"][j] = {"max": out[j]["max"], "divisao": dv["nome"], "id": dv["id"]}
        melhor = max(melhor, dv["premio"]) if out[j]["max"] > 0 else melhor
        out[j] = {"t": 0, "max": 0, **({"rec": out[j]["rec"]} if out[j].get("rec") else {})}   # todo mundo recomeça no degrau 1 (os últimos resultados ficam)
    fim["premio"] = melhor
    out["premios"][fim["temp"]] = fim
    out["temp"] = temp
    return out, (fim if melhor > 0 else None)


def registrar(doc: dict, jogo: str, pid: str, meus_deles: float, placar: float) -> tuple[dict, int | None]:
    """Soma o resultado de UMA partida online (repetir o mesmo `pid` não soma). Devolve (doc, troféus ganhos/perdidos ou None)."""
    if jogo not in JOGOS:
        raise ValueError("jogo inválido")
    pid = f"{jogo}:{str(pid)[:40]}"
    if pid in doc["ids"]:
        return doc, None
    g = doc[jogo]
    d = delta(g["t"], meus_deles, placar)
    g["t"] = max(0, min(TOPO, g["t"] + d))
    g["max"] = max(g["max"], g["t"])
    g["rec"] = (list(g.get("rec") or []) + [d])[-ULTIMOS_MAX:]      # últimas partidas online: +1 subiu, -1 desceu, 0 ficou
    doc["ids"] = (doc["ids"] + [pid])[-IDS_MAX:]
    return doc, d


# ------------------------------------------------------------------ semana, confronto direto (rival) e torneio de fim de semana
TORNEIO_PARTIDAS = 5                                     # valem as 5 melhores partidas online do fim de semana
TORNEIO_PREMIOS = (100, 60, 30)                          # TC para o 1º, 2º e 3º lugar


def semana_id(dia) -> str:
    ano, sem, _ = dia.isocalendar()
    return f"{ano}-W{sem:02d}"


def torneio_id(dia) -> str | None:
    """Id do torneio do fim de semana (a data da sexta) se `dia` é sexta, sábado ou domingo; senão None."""
    from datetime import timedelta
    wd = dia.weekday()
    return (dia - timedelta(days=wd - 4)).isoformat() if wd >= 4 else None


def anotar_semana(doc: dict, sem: str, delta: int) -> None:
    """Troféus ganhos (saldo) na semana, nos dois jogos. Na virada, a semana atual vira a passada (a da coroa)."""
    s = doc.get("sem") or {}
    if s.get("id") != sem:
        if s.get("id"):
            doc["sem_ant"] = {"id": s["id"], "pts": int(s.get("pts") or 0)}
        s = {"id": sem, "pts": 0}
    s["pts"] = int(s.get("pts") or 0) + int(delta)
    doc["sem"] = s


def pontos_semana(doc: dict, sem: str) -> int:
    s = doc.get("sem") or {}
    return int(s.get("pts") or 0) if s.get("id") == sem else 0


def pontos_semana_passada(doc: dict, sem_passada: str) -> int | None:
    for k in ("sem", "sem_ant"):
        s = doc.get(k) or {}
        if s.get("id") == sem_passada:
            return int(s.get("pts") or 0)
    return None


def anotar_h2h(doc: dict, h_adv: str, placar: float) -> None:
    """Confronto direto com um adversário (pelo hash da conta): vitórias, empates e derrotas."""
    r = doc.setdefault("h2h", {}).setdefault(str(h_adv), {"v": 0, "e": 0, "d": 0})
    r["v" if placar > 0.5 else ("e" if placar == 0.5 else "d")] += 1


def rival(doc: dict, candidatos: set[str] | None = None) -> str | None:
    """O adversário mais enfrentado (entre os candidatos, se vierem). Precisa de pelo menos 3 partidas."""
    melhor, n = None, 0
    for h, r in (doc.get("h2h") or {}).items():
        if candidatos is not None and h not in candidatos:
            continue
        t = int(r.get("v", 0)) + int(r.get("e", 0)) + int(r.get("d", 0))
        if t > n:
            melhor, n = h, t
    return melhor if n >= 3 else None


def inscrever(doc: dict, tid: str) -> None:
    t = doc.get("trn") or {}
    if t.get("id") != tid:
        t = {"id": tid, "jogos": []}
    t["insc"] = True
    doc["trn"] = t


def anotar_torneio(doc: dict, tid: str | None, delta: int) -> None:
    """Partida online durante o fim de semana de quem se inscreveu: o saldo de troféus da partida entra na lista do torneio."""
    t = doc.get("trn") or {}
    if not tid or t.get("id") != tid or not t.get("insc"):
        return
    t["jogos"] = (list(t.get("jogos") or []) + [int(delta)])[-60:]
    doc["trn"] = t


def pontos_torneio(trn: dict | None) -> int:
    """Soma das 5 melhores partidas (só ganhos contam: perder não tira pontos do torneio)."""
    js = sorted((max(0, int(x)) for x in ((trn or {}).get("jogos") or [])), reverse=True)
    return sum(js[:TORNEIO_PARTIDAS])
