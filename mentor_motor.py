"""Motor de análise do Mentor: os FATOS de cada operação, tirados da própria partida. Sem texto, sem nota e sem opinião (isso é do `mentor.py`).

Fonte única: os candles que o motor do jogo revelou (`passos`, com o `grupo` que diz de qual candle do gráfico é cada passo) e as ações gravadas do
jogador. A linha do tempo é refeita com as MESMAS funções que simularam a partida (`trader_qtd`), então não existe segunda conta de preço, de ordem
ou de resultado; `confere` diz se o que foi refeito bate com as operações oficiais. Nada vem de cotação de fora.

Tempo: "momento n" = n passos já revelados. `vista(n)` devolve o gráfico exatamente como estava na tela naquele instante; tudo o que julga uma decisão
usa só a vista da hora em que ela foi tomada. O que veio depois sai separado, em `depois`, e nunca entra em nota."""
from __future__ import annotations

import setups as ST

MIN_VELAS = 15
LIM_INCL = 0.8     # inclinação mínima da média (em amplitudes médias de candle, em 5 candles) para chamar de tendência
JAN_ROMPE = 20     # o rompimento é medido contra a máxima/mínima destes candles
IDADE_REGIAO = 3   # topo ou fundo feito nestes últimos candles ainda não é região
JAN_FORCA = 6      # candles que medem a força do momento
REC_ROMPE = 4      # e só interessa se aconteceu nestes últimos candles fechados


def _lado(d: str) -> int:
    return 1 if d == "alta" else -1


# ------------------------------------------------------------------------------------------------------------------------------------
# o gráfico como estava na tela
# ------------------------------------------------------------------------------------------------------------------------------------
class Grafico:
    def __init__(self, ant: list[dict], passos: list[dict], grupo: list[int] | None = None, seg_passo: float | None = None):
        self.ant, self.passos, self.grupo, self.seg = list(ant), list(passos), list(grupo) if grupo else None, seg_passo

    def vela(self, i: int) -> int:
        """Número (a partir de 0) do candle do replay em que está o passo `i`."""
        i = max(0, min(len(self.passos) - 1, i))
        return self.grupo[i] if self.grupo else i

    def fechou(self, n: int) -> bool:
        """Com n passos na tela, o último candle já fechou?"""
        return not self.grupo or n <= 0 or n >= len(self.passos) or self.grupo[n] != self.grupo[n - 1]

    def vista(self, n: int) -> tuple[list[dict], list[dict]]:
        """(candles na tela, candles já fechados) com n passos revelados."""
        n = max(0, min(int(n), len(self.passos)))
        if self.grupo:
            from trader_battle import agrupar
            tela = self.ant + agrupar(self.passos[:n], self.grupo[:n])
        else:
            tela = self.ant + self.passos[:n]
        return tela, (tela if self.fechou(n) else tela[:-1])

    def tempo(self, a: int, b: int) -> float | None:
        return None if self.seg is None else round(max(0, b - a) * self.seg, 1)


# ------------------------------------------------------------------------------------------------------------------------------------
# linha do tempo das operações
# ------------------------------------------------------------------------------------------------------------------------------------
def _nova(n: int, pos: dict, i: int, dec: int, tipo: str, ind) -> dict:
    return {"n": n, "direcao": pos["direcao"], "q": pos["q"], "entrada": pos["entrada"], "i": i, "dec": dec, "tipo": tipo, "ind": ind,
            "stop_ini": pos.get("stop"), "stop_i": i if pos.get("stop") is not None else None, "alvo_ini": pos.get("alvo"), "alvo_i": i if pos.get("alvo") is not None else None,
            "stop": pos.get("stop"), "alvo": pos.get("alvo"), "eventos": [], "saidas": [], "curva": [], "real": 0.0, "trades": []}


def linha_do_tempo(passos: list[dict], acoes: list[dict], ref: float, cap: float, taxa: float, passo: float) -> tuple[list[dict], list[dict]]:
    """(operações, trades refeitos). Uma operação vai de zerado a zerado: aumentos e saídas parciais ficam dentro dela."""
    import trader_qtd as TQ
    n, st, por_i = len(passos), TQ._novo(cap, taxa, passo), {}
    for a in sorted(acoes, key=lambda x: x["ordem"]):
        por_i.setdefault(min(max(int(a["n_rev"]), 0), n), []).append(a)
    ops: list[dict] = []
    P, pend, px, ind = None, None, float(ref), None

    def saiu(antes: int, i: int, dec: int) -> None:
        nonlocal P
        for t in st["trades"][antes:]:
            P["saidas"].append({"i": i, "dec": dec, "q": t["q"], "preco": t["saida"], "motivo": t["motivo"], "pnl": t["pnl"]})
            P["trades"].append(t["n"])
            P["real"] += t["pnl"]
            P["stop"], P["alvo"] = t["stop"], t["alvo"]
        if st["pos"] is None and P["saidas"]:
            ops.append(P)
            P = None

    def entrou(q0, e0, i: int, dec: int, tipo: str, antes: int) -> None:
        """Depois de uma entrada executada: abre a operação ou anota o aumento (também se ela já saiu no mesmo passo)."""
        nonlocal P
        novo = st["pos"] or (st["trades"][-1] if len(st["trades"]) > antes else None)
        if not novo:
            return
        if P is None:
            P = _nova(len(ops) + 1, novo, i, dec, tipo, ind)
        elif novo["q"] > q0:
            dq = novo["q"] - q0
            P["eventos"].append({"i": i, "dec": dec, "id": "aumento", "q": dq, "preco": (novo["entrada"] * novo["q"] - e0 * q0) / dq, "de": e0})
            P["entrada"], P["q"] = novo["entrada"], max(P["q"], novo["q"])

    def niveis(i: int, preco: float) -> None:
        """O que mudou no stop e no alvo por decisão do jogador (se a operação já saiu no mesmo passo, vale o que o trade guardou)."""
        pos, d = st["pos"] or st["trades"][-1], _lado(P["direcao"])
        for k in ("stop", "alvo"):
            de, para = P[k], pos.get(k)
            if de == para:
                continue
            if de is None:
                P["eventos"].append({"i": i, "id": k + "_posto", "de": None, "para": para, "px": preco})
                if P[k + "_ini"] is None:
                    P[k + "_ini"], P[k + "_i"] = para, i
            elif para is None:
                P["eventos"].append({"i": i, "id": k + "_tirado", "de": de, "para": None, "px": preco})
            else:
                longe = (d * (para - de) < 0) if k == "stop" else (d * (para - de) > 0)
                P["eventos"].append({"i": i, "id": k + ("_afastado" if longe else "_aproximado"), "de": de, "para": para, "px": preco})
            P[k] = para

    for i in range(n + 1):
        for a in por_i.get(i, ()):
            if isinstance(a.get("ind"), list):
                ind = a["ind"]
            tinha = st["pend"]
            TQ._aplicar(st, a, px, i)
            if st["pend"] is not None and st["pend"] is not tinha:
                pend = {"i": i, "ind": ind}
            if P is not None and st["pos"] is not None:
                niveis(i, px)
        if i == n:
            break
        k = passos[i]
        fila, st["mkt"] = st["mkt"], []
        for o in fila:                                                          # uma por vez, na mesma ordem do motor, para saber de quem é cada efeito
            antes, p = len(st["trades"]), st["pos"]
            q0, e0 = (p["q"], p["entrada"]) if p else (0, 0.0)
            st["mkt"] = [o]
            TQ._executar_mercado(st, k, i)
            if len(st["trades"]) > antes:
                saiu(antes, i, int(o["i_env"]))
            elif st["pos"] and st["pos"]["q"] > q0:
                entrou(q0, e0, i, int(o["i_env"]), "mercado", antes)
                niveis(i, k["o"])
        antes, p, tinha = len(st["trades"]), st["pos"], st["pend"]
        q0, e0 = (p["q"], p["entrada"]) if p else (0, 0.0)
        TQ._candle(st, k, i)
        if tinha is not None and st["pend"] is None and ((st["pos"] or {}).get("q", 0) > q0 or (len(st["trades"]) > antes and st["trades"][-1]["q"] > q0)):
            entrou(q0, e0, i, (pend or {"i": i})["i"], tinha["tipo"], antes)
            niveis(i, tinha["preco"])
        if len(st["trades"]) > antes:
            saiu(antes, i, i)
        px = k["c"]
        if P is not None and st["pos"] is not None:
            P["stop"] = st["pos"].get("stop")                                   # stop móvel: anda sozinho, a favor
            P["curva"].append(round(P["real"] + TQ.aberto(st, px), 2))
    if st["pos"]:
        antes = len(st["trades"])
        TQ._fechar(st, st["pos"]["q"], px, n - 1, "fim")
        saiu(antes, n - 1, n)
    return ops, st["trades"]


def de_trades(trades: list[dict]) -> list[dict]:
    """Partidas sem a lista de ações (regras antigas): só o que o trade guardou. A hora de cada mudança fica desconhecida."""
    out = []
    for t in trades:
        i, s = t.get("i_entrada"), t.get("i_saida")
        if i is None or s is None or t.get("entrada") in (None, 0):
            continue
        ev = [{"i": None, "id": "stop_afastado", "de": t.get("stop_ini"), "para": t.get("stop"), "px": None}] * int(t.get("afrouxou") or 0)
        com = bool(t.get("com_stop"))
        ini = t.get("stop_ini", t.get("stop")) if com else None
        out.append({"n": t.get("n", len(out) + 1), "direcao": t["direcao"], "q": t.get("q"), "entrada": float(t["entrada"]), "i": i, "dec": i, "tipo": t.get("tipo_entrada", "mercado"), "ind": None,
                    "stop_ini": ini, "stop_i": None, "alvo_ini": t.get("alvo_ini", t.get("alvo")), "alvo_i": None, "stop": t.get("stop"), "alvo": t.get("alvo"), "eventos": ev,
                    "saidas": [{"i": s, "dec": s, "q": t.get("q") or 1, "preco": float(t["saida"]), "motivo": t.get("motivo"), "pnl": t.get("pnl")}], "curva": [], "real": t.get("pnl"), "trades": [t.get("n", 1)]})
    return out


def confere(oficiais: list[dict], refeitos: list[dict]) -> bool:
    """A linha do tempo refeita é a mesma da partida? (quantidade de operações, lado, preços, motivo e resultado)"""
    def k(t):
        return (t["direcao"], round(float(t["entrada"]), 6), round(float(t["saida"]), 6), t["motivo"], round(float(t.get("pnl") or 0), 2))
    return [k(t) for t in oficiais] == [k(t) for t in refeitos]


# ------------------------------------------------------------------------------------------------------------------------------------
# medidas de cada operação
# ------------------------------------------------------------------------------------------------------------------------------------
def medidas(P: dict, g: Grafico, cap: float | None) -> dict:
    d, e, ult = _lado(P["direcao"]), float(P["entrada"]), P["saidas"][-1]
    qt = sum(s["q"] for s in P["saidas"]) or 1
    sai = sum(s["preco"] * s["q"] for s in P["saidas"]) / qt
    fav, con = 0.0, 0.0                                                          # maior movimento a favor e contra, por unidade
    for j in range(P["i"], ult["i"] + 1):
        if j >= len(g.passos):
            break
        k = g.passos[j]
        if j == ult["i"] and ult["motivo"] == "manual":
            xs = [ult["preco"]]                                                 # saiu na abertura: o resto do passo já não era dele
        elif j == ult["i"] and ult["motivo"] != "fim":
            xs = [ult["preco"]]                                                 # dentro do passo não dá para saber o que veio antes: conta só o preço da saída
        elif j == P["i"] and P["tipo"] != "mercado":
            xs = [k["c"]]                                                       # ordem executada no meio do passo: idem
        else:
            xs = [k["h"], k["l"]]
        for x in xs:
            fav, con = max(fav, d * (x - e)), max(con, d * (e - x))
    pico, queda = 0.0, 0.0
    for v in [*P["curva"], P["real"]] if P["curva"] else []:
        pico = max(pico, v)
        queda = max(queda, pico - v)
    s0, a0, s_ev = P["stop_ini"], P["alvo_ini"], [x for x in P["eventos"] if x["id"] == "aumento"]
    e0 = float(s_ev[0]["de"]) if s_ev else e                                     # o plano é o da primeira entrada, antes do preço médio
    risco = d * (e0 - s0) if s0 is not None and d * (e0 - s0) > 0 else None
    premio = d * (a0 - e0) if a0 is not None and d * (a0 - e0) > 0 else None
    cap = float(cap) if cap and cap > 0 else None
    q = P["q"]
    return {"direcao": P["direcao"], "entrada": e, "saida": sai, "stop_ini": s0, "alvo_ini": a0, "stop_fim": P["stop"], "alvo_fim": P["alvo"], "q": q,
            "vela_entrada": g.vela(P["i"]) + 1, "vela_saida": g.vela(ult["i"]) + 1, "s_entrada": g.tempo(0, P["i"]), "s_saida": g.tempo(0, ult["i"]),
            "duracao_s": g.tempo(P["i"], ult["i"]), "velas": g.vela(ult["i"]) - g.vela(P["i"]) + 1, "motivo": ult["motivo"], "partes": len(P["saidas"]),
            "pnl": None if P["real"] is None else round(P["real"], 2), "pct": round(d * (sai - e) / e * 100, 3),
            "rr_plano": round(premio / risco, 2) if risco and premio else None, "r_real": round(d * (sai - e) / risco, 2) if risco else None,
            "favor_pct": round(fav / e * 100, 3), "contra_pct": round(con / e * 100, 3), "queda": round(queda, 2) if P["curva"] else None,
            "uso": q * e / cap if cap and q else None, "risco": q * risco / cap if cap and q and risco else None,
            "s_sem_stop": g.tempo(P["i"], P["stop_i"]) if P["stop_i"] is not None else None}


# ------------------------------------------------------------------------------------------------------------------------------------
# leitura do gráfico: recebe SÓ candles que já estavam na tela
# ------------------------------------------------------------------------------------------------------------------------------------
def indicadores(velas: list[dict]) -> dict:
    """RSI 14, Bollinger 20/2 e MACD 12/26/9 no último candle, com as contas da tela (`mesa/indicadores.dart`). None sem candles suficientes."""
    c = [float(v["c"]) for v in velas]
    out = {"rsi": None, "bb_sup": None, "bb_inf": None, "macd_hist": None, "macd_hist_ant": None}
    if len(c) >= 15:
        g = p = 0.0
        for i in range(1, 15):
            d = c[i] - c[i - 1]
            g, p = g + max(d, 0), p + max(-d, 0)
        g, p = g / 14, p / 14
        for i in range(15, len(c)):
            d = c[i] - c[i - 1]
            g, p = (g * 13 + max(d, 0)) / 14, (p * 13 + max(-d, 0)) / 14
        out["rsi"] = 100.0 if p == 0 else 100 - 100 / (1 + g / p)
    if len(c) >= 20:
        m = sum(c[-20:]) / 20
        dp = (sum((x - m) ** 2 for x in c[-20:]) / 20) ** 0.5
        out["bb_sup"], out["bb_inf"] = m + 2 * dp, m - 2 * dp
    if len(c) >= 35:
        linha = [a - b for a, b in zip(ST._ema(c, 12), ST._ema(c, 26)) if a is not None and b is not None]
        sinal = ST._ema(linha, 9)
        out["macd_hist"], out["macd_hist_ant"] = linha[-1] - sinal[-1], linha[-2] - sinal[-2]
    return out


def contexto(velas: list[dict]) -> dict | None:
    """Tendência, volatilidade e força até aqui. None quando há poucos candles para uma leitura honesta."""
    if len(velas) < MIN_VELAS:
        return None
    c = [float(v["c"]) for v in velas]
    n = min(20, len(velas))
    ult, ant = velas[-n // 2:], velas[-n:-n // 2]
    mm = sum(c[-n:]) / n
    mm_antes = sum(c[-n - 5:-5]) / n if len(c) >= n + 5 else None
    amp = sum(v["h"] - v["l"] for v in velas[-14:]) / min(14, len(velas)) or 1e-9
    incl = (mm - mm_antes) / amp if mm_antes else 0.0                            # quanto a média andou em 5 candles, medido em "candles médios"
    tu, ta, fu, fa = max(v["h"] for v in ult), max(v["h"] for v in ant), min(v["l"] for v in ult), min(v["l"] for v in ant)
    tend = "alta" if tu > ta and fu > fa and incl > LIM_INCL else ("baixa" if tu < ta and fu < fa and incl < -LIM_INCL else "lateral")
    vols = [float(v.get("v") or 0) for v in velas[-n:]]
    vmed = sum(vols[:-1]) / max(1, len(vols) - 1)
    seq, cor = 0, None
    for v in reversed(velas):
        k = "alta" if v["c"] > v["o"] else ("baixa" if v["c"] < v["o"] else None)
        if k is None or (cor and k != cor):
            break
        cor, seq = k, seq + 1
    jan = velas[-n:]
    topo, fundo = max(v["h"] for v in jan), min(v["l"] for v in jan)
    # um topo ou fundo só vale como região se já segurou o preço antes dos últimos IDADE_REGIAO candles; feito agora, numa corrida, ainda não é nada
    firme = {"topo": max(v["h"] for v in jan[:-IDADE_REGIAO]) >= topo - .25 * amp, "fundo": min(v["l"] for v in jan[:-IDADE_REGIAO]) <= fundo + .25 * amp}
    longa = velas[-34:-14]
    amp_ant = sum(v["h"] - v["l"] for v in longa) / len(longa) if len(longa) >= 10 else None
    vola = None if not amp_ant else ("alta" if amp > 1.4 * amp_ant else ("baixa" if amp < 0.7 * amp_ant else "normal"))
    doze = velas[-12:]
    return {"tendencia": tend, "media": mm, "acima_media": c[-1] > mm, "amplitude": amp, "vol_rel": (vols[-1] / vmed) if vmed > 0 else None, "volatilidade": vola,
            "consolidado": tend == "lateral" and max(v["h"] for v in doze) - min(v["l"] for v in doze) <= 3.5 * amp,
            "seq": seq, "seq_dir": cor, "seq_mov": abs(c[-1] - float(velas[-seq]["o"])) if seq else 0.0, "topo": topo, "fundo": fundo, "n": len(velas), "firme": firme,
            "impulso": c[-1] - c[-1 - JAN_FORCA],                                 # quanto o fechamento andou nos últimos candles, com sinal
            "topo_antes": max(v["h"] for v in velas[-n - 1:-1]), "fundo_antes": min(v["l"] for v in velas[-n - 1:-1]), "fech": c[-1], "abre": float(velas[-1]["o"]),
            "correcao": _correcao(jan, tend, topo, fundo, c[-1]), "ind": indicadores(velas)}


def _correcao(jan: list[dict], tend: str, topo: float, fundo: float, fech: float) -> float | None:
    """Numa tendência, quanto do último impulso o preço já devolveu (0 a 1). None fora de tendência."""
    if tend == "lateral" or topo <= fundo:
        return None
    if tend == "alta":
        k = max(range(len(jan)), key=lambda i: jan[i]["h"])
        base = min(v["l"] for v in jan[:k + 1])
        return (topo - fech) / (topo - base) if topo > base else None
    k = min(range(len(jan)), key=lambda i: jan[i]["l"])
    base = max(v["h"] for v in jan[:k + 1])
    return (fech - fundo) / (base - fundo) if base > fundo else None


def _rompeu(fechados: list[dict], j: int, amp: float) -> tuple[str | None, float, float]:
    """O candle j fechou além da máxima/mínima dos JAN_ROMPE anteriores? (lado, nível, volume médio de antes)"""
    base, c = fechados[j - JAN_ROMPE:j], fechados[j]["c"]
    topo, fundo = max(x["h"] for x in base), min(x["l"] for x in base)
    lado = "alta" if c > topo + .05 * amp else ("baixa" if c < fundo - .05 * amp else None)
    return lado, topo if lado == "alta" else fundo, sum(float(x.get("v") or 0) for x in base) / len(base)


def rompimento(fechados: list[dict], amp: float) -> dict | None:
    """O rompimento recente (algum dos últimos REC_ROMPE candles FECHADOS foi além do nível) e se ele se sustentou. Vale o candle que rompeu primeiro:
    quem entra candles depois entrou atrasado em relação a ele, e não ao último topo."""
    fim = len(fechados)
    for j in range(fim - 1, max(JAN_ROMPE, fim - REC_ROMPE) - 1, -1):
        lado, nivel, vm = _rompeu(fechados, j, amp)
        if not lado:
            continue
        for m in range(j - 1, max(JAN_ROMPE, fim - 2 * REC_ROMPE) - 1, -1):
            la, na, va = _rompeu(fechados, m, amp)
            if la == lado:
                j, nivel, vm = m, na, va
        ult = fechados[-1]["c"]
        return {"lado": lado, "nivel": nivel, "ha": fim - 1 - j, "falso": (ult < nivel) if lado == "alta" else (ult > nivel), "vol_rel": float(fechados[j].get("v") or 0) / vm if vm > 0 else None}
    return None


def padroes(fechados: list[dict], amp: float) -> list[dict]:
    """Padrões de candle que o jogo ensina, formados no último candle fechado ou no anterior, e grandes o bastante para contar."""
    out = []
    for ha in (0, 1):
        v = fechados[:len(fechados) - ha]
        if len(v) < 8:
            break
        for sid, s in ST.PADROES.items():
            if v[-1]["h"] - v[-1]["l"] >= .8 * amp and s["criterio"](v) and ST._tendencia(v[:len(v) - s["n"] + 1], alta=s["direcao"] == "baixa"):
                out.append({"id": sid, "nome": s["nome"], "direcao": s["direcao"], "ha": ha})
        if out:
            break
    return out


def zonas(tela: list[dict]) -> dict:
    """Suportes e resistências do gráfico: as mesmas zonas do indicador da mesa."""
    import trader_battle as TB
    try:
        z = TB.indicadores(tela, {"sma": 0, "ema": 0, "rsi": 0, "sr": True})["sr"]
        return {k: [float(x["preco"]) for x in z[k][:3]] for k in ("suportes", "resistencias")}
    except Exception:
        return {"suportes": [], "resistencias": []}


def viu_virar(fechados: list[dict], direcao: str, ctx: dict | None = None) -> str | None:
    """Já havia, nestes candles, um sinal contra a posição? Devolve qual: 'tendencia', 'rompimento', 'padrao' ou 'forca'."""
    ctx = ctx or contexto(fechados)
    if not ctx:
        return None
    contra, amp = "baixa" if direcao == "alta" else "alta", ctx["amplitude"]
    r = rompimento(fechados, amp)
    if ctx["tendencia"] == contra:
        return "tendencia"
    if r and r["lado"] == contra and not r["falso"]:
        return "rompimento"
    if any(p["direcao"] == contra for p in padroes(fechados, amp)):
        return "padrao"
    if ctx["seq_dir"] == contra and ctx["seq"] >= 2 and ctx["seq_mov"] >= 1.2 * amp:
        return "forca"
    return None


def depois(P: dict, g: Grafico) -> dict | None:
    """O que o preço fez DEPOIS da saída. É só informação: nada daqui entra em nota nem em erro."""
    d, ult = _lado(P["direcao"]), P["saidas"][-1]
    resto = g.passos[ult["i"] + 1:]
    if not resto or ult["motivo"] == "fim":
        return None
    melhor = max(k["h"] for k in resto) if d == 1 else min(k["l"] for k in resto)
    pior = min(k["l"] for k in resto) if d == 1 else max(k["h"] for k in resto)
    alvo = P["alvo"] if P["alvo"] is not None else P["alvo_ini"]
    return {"melhor": melhor, "pior": pior, "fim": resto[-1]["c"], "chegou_alvo": None if alvo is None else d * (melhor - alvo) >= 0, "alvo": alvo}
