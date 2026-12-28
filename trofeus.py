"""Troféus, ligas e temporadas dos jogos online (Trade Battle e Ticker Battle) · regras puras, sem banco e sem rede.

Cada jogo tem os seus troféus (`t`, sem teto). Só partida ONLINE vale troféu (contra o sistema é treino). Vitória dá ~+30, derrota tira ~-20,
ajustados pela força do adversário (ganhar de quem tem mais troféus vale mais; perder para ele custa menos). Empate não muda.
Cada liga começa num número de troféus (DIVISOES); ao entrar numa liga, a pessoa não cai mais abaixo do início dela (piso).
Temporada = mês do calendário (horário de Brasília). Na virada, TODOS voltam para a primeira liga, com zero troféus, e quem jogou online na
temporada ganha um cofre, melhor conforme a MAIOR liga alcançada nela (ele abre na tela Fim da temporada). Nunca dá TickerCoins (TC é moeda paga).
Documento por conta: {"v": 2, "temp": "2026-11", "trade": {"t", "max", "n"}, "ticker": {...}, "ids": [...], "premios": {temp: {...}}}
Documentos antigos (v1, `t` = degrau 0..59) são convertidos na leitura para os troféus equivalentes.
"""
from __future__ import annotations

JOGOS = ("trade", "ticker")
VITORIA, DERROTA = 30, 20       # troféus de uma vitória / derrota contra alguém com os mesmos troféus
AJUSTE_POR = 40                # a cada 40 troféus de diferença para o adversário, 1 troféu a mais (ou a menos)
FAIXA_VITORIA = (20, 40)
FAIXA_DERROTA = (10, 30)
DEGRAUS_LIGA = 10              # só para converter documentos antigos (degraus por liga)
IDS_MAX = 300
ULTIMOS_MAX = 10               # últimos resultados online guardados por jogo (para a tela da liga)

# (id, nome, troféus onde a liga começa, cor, cofre do fim da temporada)
DIVISOES = (
    ("bronze", "Sardinha", 0, "#E0803A", "comum"),
    ("prata", "Atum", 400, "#C0C7D4", "raro"),
    ("ouro", "Peixe-Espada", 1000, "#F2B84B", "raro"),
    ("platina", "Tubarão", 1800, "#9FC3E6", "epico"),
    ("diamante", "Orca", 2800, "#35D6E8", "epico"),
    ("lenda", "Baleia", 4000, "#FFC93C", "lendario"),
)
LARGURA_LENDA = 1200           # só para converter degraus antigos da última liga e desenhar a barra (a última não tem teto)


def _nivel(t: int) -> int:
    return max(i for i, d in enumerate(DIVISOES) if t >= d[2])


def piso(t: int) -> int:
    """Troféus abaixo dos quais a pessoa não desce mais: o início da liga em que ela está."""
    return DIVISOES[_nivel(max(0, int(t or 0)))][2]


def divisao(t: int) -> dict:
    """A liga de quem tem `t` troféus, com a próxima liga, quantos troféus faltam e o progresso dentro da liga (0..1)."""
    t = max(0, int(t or 0))
    i = _nivel(t)
    d = DIVISOES[i]
    prox = DIVISOES[i + 1] if i + 1 < len(DIVISOES) else None
    fim = prox[2] if prox else d[2] + LARGURA_LENDA
    return {"id": d[0], "nome": d[1], "min": d[2], "cor": d[3], "premio": d[4], "nivel": i, "trofeus": t, "piso": d[2],
            "prox": ({"id": prox[0], "nome": prox[1], "min": prox[2]} if prox else None),
            "falta": (prox[2] - t) if prox else 0, "pct": round(min(1.0, (t - d[2]) / (fim - d[2])), 4)}


def tabela() -> list[dict]:
    return [{"id": i, "nome": n, "min": m, "cor": c, "premio": p} for i, n, m, c, p in DIVISOES]


def delta(meus: int, deles: float, placar: float) -> int:
    """Troféus ganhos ou perdidos numa partida. Contra quem tem mais troféus, ganhar vale mais e perder custa menos. Perder no piso não desce."""
    meus = max(0, int(meus or 0))
    ajuste = round((float(deles if deles is not None else meus) - meus) / AJUSTE_POR)
    if placar > 0.5:
        return max(FAIXA_VITORIA[0], min(FAIXA_VITORIA[1], VITORIA + ajuste))
    if placar < 0.5:
        perde = max(FAIXA_DERROTA[0], min(FAIXA_DERROTA[1], DERROTA - ajuste))
        return -min(perde, meus - piso(meus))
    return 0


def de_degrau(t: int) -> int:
    """Degrau absoluto antigo (0..59) → troféus equivalentes (o mesmo ponto dentro da mesma liga)."""
    t = max(0, min(len(DIVISOES) * DEGRAUS_LIGA - 1, int(t or 0)))
    i, deg = divmod(t, DEGRAUS_LIGA)
    ini = DIVISOES[i][2]
    fim = DIVISOES[i + 1][2] if i + 1 < len(DIVISOES) else ini + LARGURA_LENDA
    return ini + (fim - ini) * deg // DEGRAUS_LIGA


def placar_por_posicao(pos: int, n: int) -> float:
    """Partida com vários jogadores (Trade Battle): 1º = 1, último = 0, os do meio em proporção."""
    n = max(2, int(n))
    return max(0.0, min(1.0, (n - int(pos)) / (n - 1)))


def vazio(temp: str) -> dict:
    return {"v": 2, "temp": temp, "trade": {"t": 0, "max": 0, "n": 0}, "ticker": {"t": 0, "max": 0, "n": 0}, "ids": [], "premios": {}, "h2h": {}}


def sanear(doc: dict | None, temp: str) -> tuple[dict, dict | None]:
    """Documento válido para a temporada `temp`. Se ele era de uma temporada anterior, aplica a virada e devolve também o
    resumo dela ({temp, jogos: {jogo: {t, max, divisao, id}}, premio: raridade do cofre}); quem não jogou online não ganha nada e recebe None. Sem virada: (doc, None)."""
    d = dict(doc or {})
    if not d.get("temp"):
        return vazio(temp), None
    antigo = d.get("v") != 2                                      # degraus (v1): converte para troféus
    out = {"v": 2, "temp": d["temp"], "ids": [str(x) for x in (d.get("ids") or [])][-IDS_MAX:], "premios": dict(d.get("premios") or {})}
    for k in ("sem", "sem_ant", "trn", "ult", "dia", "tmp", "adv"):                    # semana, semana passada, torneio e última partida
        if isinstance(d.get(k), dict):
            out[k] = dict(d[k])
    out["h2h"] = {str(h): dict(v) for h, v in (d.get("h2h") or {}).items() if isinstance(v, dict)}
    for j in JOGOS:
        g = d.get(j) or {}
        t, mx = max(0, int(g.get("t") or 0)), max(0, int(g.get("max") or 0))
        if antigo:
            t, mx = de_degrau(t), de_degrau(mx)
        out[j] = {"t": t, "max": max(mx, t), "n": max(0, int(g.get("n") or (1 if antigo and mx > 0 else 0)))}
        rec = [int(x) for x in (g.get("rec") or []) if isinstance(x, (int, float))][-ULTIMOS_MAX:]
        if antigo:
            rec = [VITORIA if x > 0 else (-DERROTA if x < 0 else 0) for x in rec]
        if rec:
            out[j]["rec"] = rec
    if out["temp"] == temp:
        return out, None
    fim = {"temp": out["temp"], "jogos": {}}
    melhor = -1
    for j in JOGOS:
        dv = divisao(out[j]["max"])
        fim["jogos"][j] = {"t": out[j]["t"], "max": out[j]["max"], "divisao": dv["nome"], "id": dv["id"]}
        melhor = max(melhor, dv["nivel"]) if out[j]["n"] > 0 else melhor            # prêmio só para quem jogou online na temporada
        out[j] = {"t": 0, "max": 0, "n": 0}                                          # todos recomeçam na primeira liga
    fim["premio"] = DIVISOES[melhor][4] if melhor >= 0 else ""
    out["premios"][fim["temp"]] = fim
    out["temp"] = temp
    return out, (fim if melhor >= 0 else None)


def fim_pendente(doc: dict) -> dict | None:
    """A temporada que acabou e cujo cofre ainda não foi aberto (a mais nova)."""
    cofres = {d[4] for d in DIVISOES}                                                # as antigas pagavam moedas (número): já foram entregues
    return next((v for _, v in sorted(doc["premios"].items(), reverse=True) if isinstance(v, dict) and not v.get("visto") and v.get("premio") in cofres), None)


DUELOS_MESMO_ADV = 3                # por dia, contra a mesma pessoa, só estes valem troféus e prêmios (dois amigos não combinam resultados sem fim)


def duelo_vale(doc: dict, h: str, dia: str) -> bool:
    """Conta mais um duelo de hoje contra a pessoa `h` e diz se ele ainda vale prêmio."""
    a = doc.get("adv") if isinstance(doc.get("adv"), dict) else {}
    n = dict(a.get("n") or {}) if a.get("dia") == dia else {}
    n[h] = int(n.get(h) or 0) + 1
    doc["adv"] = {"dia": dia, "n": n}
    return n[h] <= DUELOS_MESMO_ADV


def registrar(doc: dict, jogo: str, pid: str, meus_deles: float, placar: float, vale: bool = True) -> tuple[dict, int | None]:
    """Soma o resultado de UMA partida online (repetir o mesmo `pid` não soma). Devolve (doc, troféus ganhos/perdidos ou None).
    `vale=False`: a partida fica anotada, mas não mexe nos troféus."""
    if jogo not in JOGOS:
        raise ValueError("jogo inválido")
    pid = f"{jogo}:{str(pid)[:40]}"
    if pid in doc["ids"]:
        return doc, None
    if not vale:
        doc["ids"] = (doc["ids"] + [pid])[-IDS_MAX:]
        return doc, 0
    g = doc[jogo]
    d = delta(g["t"], meus_deles, placar)
    g["t"] = max(0, g["t"] + d)
    g["max"] = max(g["max"], g["t"])
    g["n"] = int(g.get("n") or 0) + 1
    g["rec"] = (list(g.get("rec") or []) + [d])[-ULTIMOS_MAX:]      # últimas partidas online: troféus ganhos (+) ou perdidos (-)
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


def anotar_dia(doc: dict, dia: str, delta: int) -> None:
    """Saldo de troféus de HOJE (nos dois jogos), para o "+N hoje" do Ranking. Zera sozinho quando o dia muda."""
    s = doc.get("dia") or {}
    if s.get("id") != dia:
        s = {"id": dia, "pts": 0}
    s["pts"] = int(s.get("pts") or 0) + int(delta)
    doc["dia"] = s


def anotar_temporada(doc: dict, temp: str, delta: int) -> None:
    """Saldo de troféus da temporada (para o Relatório do Trader). Zera sozinho quando a temporada muda."""
    doc["tmp"] = {"id": temp, "pts": pontos_temporada(doc, temp) + int(delta)}


def pontos_temporada(doc: dict, temp: str) -> int:
    s = doc.get("tmp") or {}
    return int(s.get("pts") or 0) if s.get("id") == temp else 0


def pontos_dia(doc: dict, dia: str) -> int:
    s = doc.get("dia") or {}
    return int(s.get("pts") or 0) if s.get("id") == dia else 0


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
