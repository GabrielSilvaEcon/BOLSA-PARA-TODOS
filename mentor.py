"""Mentor TickerHunters: diagnóstico educativo da partida, feito só com regras determinísticas sobre o que aconteceu de verdade.

Entrada: as operações encerradas (trader_battle._fechar), os candles do replay (mesmo eixo de índices das operações), a estratégia
declarada e o resultado da partida. Nada é inventado: cada achado guarda os números que o provam ("prova").
Saída: cards para a aba Mentor + `tags` (comportamentos) que a memória de várias partidas usa (`padroes`).

Princípios:
- resultado financeiro e qualidade da execução são avaliados SEPARADAMENTE (quadrante lucro/prejuízo × boa/má execução);
- saída antes do alvo só é apontada quando o preço DEPOIS chegou ao alvo; se o preço voltou contra, a saída é reconhecida como proteção;
- nenhum desafio pede para segurar posição a qualquer custo.
"""
from __future__ import annotations

NIVEIS = ("iniciante", "intermediario", "avancado")

# ------------------------------------------------------------------------------------------------------------------------------------
# achados por operação
# ------------------------------------------------------------------------------------------------------------------------------------


def _f(v: float, casas: int = 2) -> str:
    return f"{v:,.{casas}f}".replace(",", "X").replace(".", ",").replace("X", ".")


def _depois(rep: list[dict], i: int) -> list[dict]:
    return rep[i + 1:] if i is not None else []


def _tocou(c: dict, preco: float, alta: bool, lado_alvo: bool) -> bool:
    """O candle chegou ao preço? Alvo de compra / stop de venda: máxima; o contrário: mínima."""
    return (c["h"] >= preco) if (alta == lado_alvo) else (c["l"] <= preco)


def _achados_op(t: dict, rep: list[dict], est: dict, linhas_romp: list[float]) -> list[dict]:
    out = []
    alta = t["direcao"] == "alta"
    lado = 1 if alta else -1
    e, sai = float(t["entrada"]), float(t["saida"])
    ret = lado * (sai - e) / e
    n = t.get("n", 1)
    alvo, stop = t.get("alvo"), t.get("stop")
    pos = _depois(rep, t.get("i_saida"))

    # plano contra a leitura declarada
    decl = est.get("direcao")
    if decl in ("alta", "baixa") and decl != t["direcao"]:
        out.append({"id": "contra_plano", "neg": True, "op": n,
                    "prova": f"Sua estratégia previa {decl}, mas a operação {n} foi {'de compra' if alta else 'de venda'}."})
    elif decl in ("alta", "baixa"):
        out.append({"id": "seguiu_plano", "neg": False, "op": n, "prova": f"A operação {n} seguiu a direção da sua estratégia ({decl})."})

    # entrada antes do rompimento confirmado
    if est.get("tipo") == "rompimento" and linhas_romp:
        alvo_rp = min(linhas_romp, key=lambda x: abs(x - e))
        if (alta and e < alvo_rp) or (not alta and e > alvo_rp):
            out.append({"id": "precipitada", "neg": True, "op": n,
                        "prova": f"Você entrou em {_f(e)} e o rompimento que você marcou estava em {_f(alvo_rp)}: o preço ainda não tinha rompido."})
        else:
            out.append({"id": "entrada_confirmada", "neg": False, "op": n, "prova": f"Você esperou o preço passar do rompimento em {_f(alvo_rp)} antes de entrar."})

    # stop
    if not t.get("com_stop"):
        out.append({"id": "sem_stop", "neg": True, "op": n, "prova": f"A operação {n} ficou aberta sem stop."})
    elif t.get("afrouxou"):
        ini = t.get("stop_ini")
        out.append({"id": "stop_afastado", "neg": True, "op": n,
                    "prova": f"O stop da operação {n} começou em {_f(ini)} e foi afastado {t['afrouxou']} vez(es), até {_f(stop)}." if ini is not None and stop is not None
                    else f"O stop da operação {n} foi afastado {t['afrouxou']} vez(es)."})
    else:
        out.append({"id": "stop_respeitado", "neg": False, "op": n,
                    "prova": "Seu stop foi executado no nível planejado: a perda ficou limitada." if t.get("motivo") == "stop"
                    else f"A operação {n} teve stop o tempo todo e você não o afastou."})

    # relação risco/retorno planejada
    if stop is not None and alvo is not None and abs(e - stop) > 0:
        rr = abs(alvo - e) / abs(e - stop)
        if rr < 1:
            out.append({"id": "rr_baixo", "neg": True, "op": n, "rr": round(rr, 2),
                        "prova": f"Na operação {n}, o alvo estava a {_f(abs(alvo - e))} e o stop a {_f(abs(e - stop))}: arriscou mais do que buscava ganhar (1 : {_f(rr, 1)})."})
        elif rr >= 1.5:
            out.append({"id": "rr_bom", "neg": False, "op": n, "rr": round(rr, 2),
                        "prova": f"Na operação {n}, o alvo era {_f(rr, 1)} vezes o risco até o stop."})

    # saída
    motivo = t.get("motivo")
    if motivo == "alvo":
        out.append({"id": "alvo_atingido", "neg": False, "op": n, "prova": f"A operação {n} saiu no alvo que você planejou ({_f(sai)})."})
    elif motivo == "manual" and alvo is not None and ret > 0:
        chegou = next((k for k, c in enumerate(pos) if _tocou(c, alvo, alta, True)), None)
        voltou = next((k for k, c in enumerate(pos) if (c["l"] <= e if alta else c["h"] >= e)), None)
        if chegou is not None and (voltou is None or chegou < voltou):
            out.append({"id": "saida_antecipada", "neg": True, "op": n,
                        "prova": f"Você saiu em {_f(sai)} ({_f(ret * 100, 1)}%). Depois, o preço chegou ao seu alvo em {_f(alvo)} ({_f(lado * (alvo - e) / e * 100, 1)}%)."})
        elif voltou is not None:
            out.append({"id": "saida_protegeu", "neg": False, "op": n,
                        "prova": f"Você saiu em {_f(sai)} com lucro antes do alvo, e depois o preço voltou até a sua entrada ({_f(e)}): a saída protegeu o ganho."})
    elif motivo == "manual" and ret > 0 and pos:
        melhor = max(c["h"] for c in pos) if alta else min(c["l"] for c in pos)
        extra = lado * (melhor - sai) / e
        if extra > abs(ret) and extra > 0.003:
            out.append({"id": "oportunidade", "neg": True, "op": n,
                        "prova": f"Depois da sua saída em {_f(sai)}, o preço ainda andou mais {_f(extra * 100, 1)}% a seu favor (até {_f(melhor)})."})
    return out


# ------------------------------------------------------------------------------------------------------------------------------------
# leitura do gráfico NO MOMENTO da entrada (só velas anteriores à vela da entrada: nada do futuro entra na nota)
# ------------------------------------------------------------------------------------------------------------------------------------
MIN_VELAS = 15
LIM_INCL = 0.8     # inclinação mínima da média (em amplitudes médias de vela, em 5 velas) para chamar de tendência


def _sma(xs: list[float], n: int) -> float | None:
    return sum(xs[-n:]) / n if len(xs) >= n else None


def _ema(xs: list[float], n: int) -> list[float]:
    k, out = 2 / (n + 1), []
    for x in xs:
        out.append(x if not out else out[-1] + k * (x - out[-1]))
    return out


def indicadores(velas: list[dict]) -> dict:
    """Os mesmos indicadores da mesa (RSI 14, Bollinger 20/2, MACD 12/26/9) na última vela. Cada um é None sem velas suficientes."""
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
        linha = [a - b for a, b in zip(_ema(c, 12), _ema(c, 26))]
        sinal = _ema(linha[25:], 9)
        out["macd_hist"], out["macd_hist_ant"] = linha[-1] - sinal[-1], linha[-2] - sinal[-2]
    return out


def contexto(velas: list[dict]) -> dict | None:
    """Fatos do gráfico até aqui. None quando há poucas velas para uma leitura honesta."""
    if len(velas) < MIN_VELAS:
        return None
    c = [float(v["c"]) for v in velas]
    n = min(20, len(velas))
    ult, ant = velas[-n // 2:], velas[-n:-n // 2]
    mm = _sma(c, n)
    mm_antes = sum(c[-n - 5:-5]) / n if len(c) >= n + 5 else None
    amp = sum(v["h"] - v["l"] for v in velas[-14:]) / min(14, len(velas)) or 1e-9
    incl = (mm - mm_antes) / amp if mm_antes else 0.0          # quanto a média andou em 5 velas, medido em "velas médias"
    topo_sobe = max(v["h"] for v in ult) > max(v["h"] for v in ant)
    fundo_sobe = min(v["l"] for v in ult) > min(v["l"] for v in ant)
    topo_cai = max(v["h"] for v in ult) < max(v["h"] for v in ant)
    fundo_cai = min(v["l"] for v in ult) < min(v["l"] for v in ant)
    if topo_sobe and fundo_sobe and incl > LIM_INCL:
        tend = "alta"
    elif topo_cai and fundo_cai and incl < -LIM_INCL:
        tend = "baixa"
    else:
        tend = "lateral"
    vols = [float(v.get("v") or 0) for v in velas[-n:]]
    vmed = sum(vols[:-1]) / max(1, len(vols) - 1)
    vrel = (vols[-1] / vmed) if vmed > 0 else None
    seq, cor = 0, None
    for v in reversed(velas):
        k = "alta" if v["c"] > v["o"] else ("baixa" if v["c"] < v["o"] else None)
        if k is None or (cor and k != cor):
            break
        cor, seq = k, seq + 1
    janela = velas[-n:]
    return {"tendencia": tend, "media": mm, "acima_media": c[-1] > mm, "amplitude": amp, "vol_rel": vrel,
            "seq": seq, "seq_dir": cor, "seq_mov": abs(c[-1] - float(velas[-seq]["o"])) if seq else 0.0,
            "topo": max(v["h"] for v in janela), "fundo": min(v["l"] for v in janela), "n": len(velas),
            "topo_antes": max(v["h"] for v in velas[-n - 1:-1]), "fundo_antes": min(v["l"] for v in velas[-n - 1:-1]),
            "fech": c[-1], "abre": float(velas[-1]["o"]), "ind": indicadores(velas)}


_NOME_TEND = {"alta": "de alta (topos e fundos subindo, média inclinada para cima)", "baixa": "de baixa (topos e fundos caindo, média inclinada para baixo)",
              "lateral": "sem tendência clara (preço andando de lado)"}


def _achados_contexto(t: dict, ctx: dict | None, est: dict, velas_ate: list[dict] | None = None) -> tuple[list[dict], dict]:
    """Achados da DECISÃO de entrar, com o que estava na tela. Devolve (achados, resumo para a tela)."""
    n = t.get("n", 1)
    if ctx is None:
        return [], {"op": n, "suficiente": False, "texto": f"Operação {n}: poucas velas antes da entrada para ler o gráfico com segurança."}
    alta = t["direcao"] == "alta"
    e = float(t["entrada"])
    amp = ctx["amplitude"]
    out = []
    tend = ctx["tendencia"]
    if tend != "lateral":
        if (tend == "alta") == alta:
            out.append({"id": "a_favor_tendencia", "neg": False, "op": n, "prova": f"Quando você entrou, o gráfico estava {_NOME_TEND[tend]} e a operação {n} foi a favor."})
        else:
            out.append({"id": "contra_tendencia", "neg": True, "op": n,
                        "prova": f"Quando você entrou, o gráfico estava {_NOME_TEND[tend]}, mas a operação {n} foi {'de compra' if alta else 'de venda'}."})
    niveis = (est.get("marcas") or {}).get("niveis") or []
    sup = [float(x["preco"]) for x in niveis if x.get("papel") == "suporte" and x.get("preco") is not None]
    res = [float(x["preco"]) for x in niveis if x.get("papel") == "resistencia" and x.get("preco") is not None]
    marcado = bool(sup if not alta else res)
    teto = min([r for r in res if r >= e], default=None) if alta else None
    piso = max([s for s in sup if s <= e], default=None) if not alta else None
    if alta and teto is None and tend == "lateral":
        teto = ctx["topo"] if ctx["topo"] >= e else None
    if not alta and piso is None and tend == "lateral":
        piso = ctx["fundo"] if ctx["fundo"] <= e else None
    rompe = est.get("tipo") == "rompimento"
    if alta and teto is not None and 0 <= teto - e < 0.5 * amp and not rompe:
        out.append({"id": "colado_barreira", "neg": True, "op": n,
                    "prova": f"Você comprou em {_f(e)}, logo abaixo de {'a resistência que você marcou' if marcado else 'o topo recente'} em {_f(teto)}: pouco espaço até o preço encontrar vendedores."})
    if not alta and piso is not None and 0 <= e - piso < 0.5 * amp and not rompe:
        out.append({"id": "colado_barreira", "neg": True, "op": n,
                    "prova": f"Você vendeu em {_f(e)}, logo acima de {'o suporte que você marcou' if marcado else 'o fundo recente'} em {_f(piso)}: pouco espaço até o preço encontrar compradores."})
    stop = t.get("stop_ini", t.get("stop"))
    if alta and sup and stop is not None:
        s = max([x for x in sup if x <= e], default=None)
        if s is not None and e - s <= 1.0 * amp and stop < s:
            out.append({"id": "perto_apoio", "neg": False, "op": n, "prova": f"Comprou em {_f(e)}, perto do suporte em {_f(s)}, com o stop abaixo dele ({_f(stop)})."})
    if not alta and res and stop is not None:
        r = min([x for x in res if x >= e], default=None)
        if r is not None and r - e <= 1.0 * amp and stop > r:
            out.append({"id": "perto_apoio", "neg": False, "op": n, "prova": f"Vendeu em {_f(e)}, perto da resistência em {_f(r)}, com o stop acima dela ({_f(stop)})."})
    vr = ctx["vol_rel"]
    if rompe and vr is not None:
        if vr < 0.7:
            out.append({"id": "sem_volume", "neg": True, "op": n, "prova": f"No rompimento, o volume da última vela antes da entrada era {_f(vr * 100, 0)}% da média: pouca força confirmando."})
        elif vr >= 1.5:
            out.append({"id": "com_volume", "neg": False, "op": n, "prova": f"O volume antes da entrada estava {_f(vr, 1)} vezes acima da média: o movimento tinha força."})
    if ctx["seq"] >= 5 and ctx["seq_dir"] == t["direcao"] and ctx["seq_mov"] > 3 * amp:
        out.append({"id": "esticado", "neg": True, "op": n,
                    "prova": f"Antes da entrada houve {ctx['seq']} velas seguidas {'de alta' if alta else 'de baixa'}: o movimento já estava esticado e costuma respirar."})
    esticado = any(a["id"] == "esticado" for a in out)
    ind = ctx.get("ind") or {}
    rsi, hist, hist_a = ind.get("rsi"), ind.get("macd_hist"), ind.get("macd_hist_ant")
    if rsi is not None and not esticado and ((alta and rsi >= 70) or (not alta and rsi <= 30)):
        out.append({"id": "ifr_extremo", "neg": True, "op": n,
                    "prova": f"O RSI estava em {_f(rsi, 0)} quando você {'comprou' if alta else 'vendeu'}: {'acima de 70, o preço já tinha subido demais' if alta else 'abaixo de 30, o preço já tinha caído demais'} e costuma respirar."})
    elif ind.get("bb_sup") is not None and not esticado and not rompe and ((alta and ctx["fech"] > ind["bb_sup"]) or (not alta and ctx["fech"] < ind["bb_inf"])):
        out.append({"id": "fora_banda", "neg": True, "op": n,
                    "prova": f"O preço fechou {'acima da banda de cima' if alta else 'abaixo da banda de baixo'} de Bollinger ({_f(ind['bb_sup'] if alta else ind['bb_inf'])}) antes da entrada: longe do normal, costuma voltar para dentro."})
    if hist is not None and hist_a is not None and abs(hist) > 0.2 * amp and abs(hist) > abs(hist_a):   # força clara e crescendo (em gráfico aleatório dispara ~9%)
        if (hist < 0 and hist < hist_a) if alta else (hist > 0 and hist > hist_a):
            out.append({"id": "macd_contra", "neg": True, "op": n,
                        "prova": f"O MACD estava {'abaixo' if alta else 'acima'} da linha de sinal e se afastando: a força do preço ia {'para baixo' if alta else 'para cima'}, contra a sua {'compra' if alta else 'venda'}."})
        elif (hist > 0 and hist > hist_a) if alta else (hist < 0 and hist < hist_a):
            out.append({"id": "macd_a_favor", "neg": False, "op": n, "prova": f"O MACD confirmava a força {'de alta' if alta else 'de baixa'} quando você entrou."})
    mini = None
    if velas_ate:
        mini = {"velas": [[round(float(v["o"]), 4), round(float(v["h"]), 4), round(float(v["l"]), 4), round(float(v["c"]), 4)] for v in velas_ate[-30:]],
                "entrada": round(e, 4), "direcao": t["direcao"], "media": round(ctx["media"], 4)}
    txt = f"Operação {n}: gráfico {_NOME_TEND[tend]}, preço {'acima' if ctx['acima_media'] else 'abaixo'} da média de {_f(ctx['media'])}"
    if vr is not None:
        txt += f", volume {_f(vr * 100, 0)}% da média"
    if rsi is not None:
        txt += f", RSI {_f(rsi, 0)}"
    return out, {"op": n, "suficiente": True, "tendencia": tend, "texto": txt + ".", "mini": mini}


def _fora(rep: list[dict], ant: list[dict], trades: list[dict]) -> dict | None:
    """Primeiro rompimento com volume, a favor da tendência, num momento SEM operação aberta. Só aprendizado: não entra em nota nem em tag."""
    aberto = set()
    for t in trades:
        a, b = t.get("i_entrada"), t.get("i_saida")
        if a is not None:
            aberto.update(range(a, (b if b is not None else len(rep) - 1) + 1))
    for k in range(len(rep)):
        if k in aberto:
            continue
        ctx = contexto(ant + rep[:k])
        if not ctx or ctx["tendencia"] == "lateral" or ctx["vol_rel"] is None:
            continue
        v = rep[k]
        vols = [float(x.get("v") or 0) for x in (ant + rep[:k])[-19:]]
        m = sum(vols) / len(vols) if vols else 0
        if m <= 0 or float(v.get("v") or 0) < 1.5 * m:
            continue
        if ctx["tendencia"] == "alta" and v["c"] > ctx["topo"]:
            return {"vela": k + 1, "texto": f"Na vela {k + 1}, o preço rompeu o topo recente ({_f(ctx['topo'])}) com volume forte, a favor da tendência de alta, e você estava de fora. Não era garantia, mas era um sinal a observar."}
        if ctx["tendencia"] == "baixa" and v["c"] < ctx["fundo"]:
            return {"vela": k + 1, "texto": f"Na vela {k + 1}, o preço perdeu o fundo recente ({_f(ctx['fundo'])}) com volume forte, a favor da tendência de baixa, e você estava de fora. Não era garantia, mas era um sinal a observar."}
    return None


# ------------------------------------------------------------------------------------------------------------------------------------
# tamanho da posição (etapa 2): quanto do saldo da partida cada operação arriscava, medido NA ENTRADA (stop inicial × quantidade)
# ------------------------------------------------------------------------------------------------------------------------------------
RISCO_ALTO = 0.30      # perder mais de 30% do saldo da partida numa operação só, se o stop fosse atingido
RISCO_OK = 0.15


def _achados_tamanho(t: dict, cap: float | None) -> tuple[list[dict], str | None]:
    q, e = t.get("q"), t.get("entrada")
    if not cap or cap <= 0 or not q or not e:
        return [], None
    n = t.get("n", 1)
    uso = q * float(e) / cap
    stop = t.get("stop_ini", t.get("stop")) if t.get("com_stop") else None
    if stop is None:
        return [], f"Operação {n}: usou {_f(uso * 100, 0)}% do saldo da partida, sem stop (não dá para medir quanto arriscava)."
    risco = q * abs(float(e) - float(stop)) / cap
    txt = f"Operação {n}: usou {_f(uso * 100, 0)}% do saldo; se o stop fosse atingido, perderia cerca de {_f(risco * 100, 0)}% do saldo da partida."
    if risco > RISCO_ALTO:
        return [{"id": "risco_alto", "neg": True, "op": n, "risco": round(risco, 4),
                 "prova": f"Na operação {n}, entre a entrada ({_f(e)}) e o stop ({_f(stop)}), com {q} unidade(s), o risco era de {_f(risco * 100, 0)}% do saldo da partida."}], txt
    if risco <= RISCO_OK:
        return [{"id": "risco_ok", "neg": False, "op": n, "risco": round(risco, 4),
                 "prova": f"Na operação {n}, se o stop fosse atingido você perderia só cerca de {_f(risco * 100, 0)}% do saldo da partida."}], txt
    return [], txt


# ------------------------------------------------------------------------------------------------------------------------------------
# "Por que entrou?": a resposta de um toque comparada com o que o gráfico mostrava (só velas até a entrada)
# ------------------------------------------------------------------------------------------------------------------------------------
NOME_MOTIVO = {"tendencia": "pela tendência", "rompimento": "pelo rompimento", "suporte": "pelo suporte/resistência", "intuicao": "por intuição"}


def _motivo_da_op(t: dict, motivos: list[dict] | None) -> str | None:
    """A resposta dada logo depois da entrada: o passo anotado tem de estar colado no passo da entrada (mesmo eixo de passos)."""
    if not motivos:
        return None
    i = t.get("p_entrada", t.get("i_entrada"))
    if i is None:
        return None
    perto = [m for m in motivos if isinstance(m, dict) and isinstance(m.get("n"), int) and -1 <= m["n"] - i <= 4]
    return min(perto, key=lambda m: abs(m["n"] - i))["m"] if perto else None


def _confere_motivo(t: dict, mt: str, ctx: dict | None, est: dict) -> tuple[list[dict], str]:
    n = t.get("n", 1)
    alta = t["direcao"] == "alta"
    disse = f"Você disse que entrou {NOME_MOTIVO.get(mt, mt)}"
    if mt == "intuicao":
        return [{"id": "intuicao", "neg": True, "op": n, "prova": f"Na operação {n}, você marcou que entrou por intuição: sem um sinal do gráfico, fica difícil repetir o acerto."}], \
            disse + ": vale treinar um motivo que dê para ver no gráfico."
    if ctx is None:
        return [], disse + ", mas havia poucas velas para conferir."
    e, amp = float(t["entrada"]), ctx["amplitude"]
    if mt == "tendencia":
        ok = ctx["tendencia"] == t["direcao"]
        porque = f"o gráfico estava {_NOME_TEND[ctx['tendencia']]}"
    elif mt == "rompimento":
        linhas = [float(x["preco"]) for x in ((est.get("marcas") or {}).get("niveis") or []) if x.get("papel") in ("rompimento", "resistencia", "suporte") and x.get("preco") is not None]
        ref = ctx["topo_antes"] if alta else ctx["fundo_antes"]
        ok = (ctx["fech"] > ref) if alta else (ctx["fech"] < ref)
        ok = ok or any((ctx["fech"] > l >= ctx["abre"]) if alta else (ctx["fech"] < l <= ctx["abre"]) for l in linhas)
        porque = (f"a última vela fechou {'acima do topo' if alta else 'abaixo do fundo'} anterior ({_f(ref)})" if ok
                  else f"a última vela ainda não tinha passado {'o topo' if alta else 'o fundo'} anterior ({_f(ref)})")
    else:
        apoio = ctx["fundo"] if alta else ctx["topo"]
        ok = abs(e - apoio) <= 1.0 * amp
        porque = f"{'o fundo' if alta else 'o topo'} recente estava em {_f(apoio)}, {'perto' if ok else 'longe'} da sua entrada em {_f(e)}"
    if ok:
        return [{"id": "motivo_confere", "neg": False, "op": n, "prova": f"{disse}, e o gráfico confirma: {porque}."}], f"{disse}: confere ({porque})."
    return [{"id": "motivo_nao_confere", "neg": True, "op": n, "prova": f"{disse}, mas {porque}."}], f"{disse}: não confere ({porque})."


# ------------------------------------------------------------------------------------------------------------------------------------
# textos (variam com o nível; o "como" é sempre prático)
# ------------------------------------------------------------------------------------------------------------------------------------
TXT = {
    "motivo_nao_confere": {"titulo": "O motivo não bateu com o gráfico",
                           "porque": "Entrar por um sinal que ainda não apareceu (ou que já tinha passado) é operar pela expectativa, não pelo que o preço mostra.",
                           "como": "Antes de clicar, aponte no gráfico o sinal que você está usando. Se não conseguir apontar, espere.",
                           "desafio": "Na próxima partida, só entre quando conseguir apontar no gráfico o motivo da entrada."},
    "intuicao": {"titulo": "Entrada por intuição",
                 "porque": "Intuição não dá para medir nem repetir: quando acerta, você não sabe o porquê; quando erra, também não.",
                 "como": "Escolha um gatilho simples (tendência, rompimento ou suporte) e use só ele por algumas partidas.",
                 "desafio": "Na próxima partida, entre só com um motivo que dê para ver no gráfico."},
    "risco_alto": {"titulo": "Posição grande demais para o stop",
                   "porque": "Arriscar uma fatia grande do saldo numa operação só faz duas ou três perdas seguidas acabarem com a partida, mesmo com uma boa estratégia.",
                   "como": "Escolha o stop primeiro e depois a quantidade: o tamanho certo é aquele em que, se o stop for atingido, você perde pouco do saldo.",
                   "desafio": "Na próxima partida, ajuste a quantidade para que cada stop custe no máximo 15% do saldo."},
    "contra_tendencia": {"titulo": "Operação contra a tendência",
                         "porque": "Contra a tendência você nada contra a correnteza: o movimento principal tende a continuar e a operação precisa de muita sorte.",
                         "como": "Antes de entrar, olhe topos, fundos e a inclinação da média. Opere a favor deles ou espere uma reversão clara.",
                         "desafio": "Na próxima partida, antes de cada entrada, diga para si: a tendência é de alta, de baixa ou de lado? Só entre a favor dela."},
    "colado_barreira": {"titulo": "Entrada colada numa barreira",
                        "porque": "Comprar logo abaixo de uma resistência (ou vender logo acima de um suporte) deixa pouco espaço para o preço andar a seu favor.",
                        "como": "Espere o preço romper a barreira ou voltar para perto do apoio do outro lado antes de entrar.",
                        "desafio": "Na próxima partida, antes de entrar, procure a barreira mais próxima e só entre se houver espaço até ela."},
    "sem_volume": {"titulo": "Rompimento sem volume",
                   "porque": "Rompimento com volume baixo mostra pouca gente participando: é o tipo que mais vira falso rompimento.",
                   "como": "Olhe as barras de volume: no rompimento, elas devem ficar acima das anteriores.",
                   "desafio": "Na próxima partida de rompimento, só entre se o volume estiver acima da média."},
    "esticado": {"titulo": "Entrada depois de um movimento esticado",
                 "porque": "Depois de muitas velas seguidas na mesma direção, o preço costuma parar ou voltar um pouco: entrar ali é comprar caro ou vender barato.",
                 "como": "Espere uma pausa ou um recuo (pullback) e entre na retomada, com stop mais curto.",
                 "desafio": "Na próxima partida, se houver 5 velas seguidas na mesma cor, espere um recuo antes de entrar."},
    "ifr_extremo": {"titulo": "Entrada com o RSI no extremo",
                    "porque": "RSI acima de 70 (ou abaixo de 30) mostra que o preço andou rápido demais para um lado: é comum ele parar ou voltar logo depois.",
                    "como": "Ligue o RSI na mesa. Com ele no extremo, espere ele voltar para perto de 50 numa pausa e entre na retomada.",
                    "desafio": "Na próxima partida, não compre com o RSI acima de 70 nem venda com ele abaixo de 30."},
    "fora_banda": {"titulo": "Entrada fora das Bandas de Bollinger",
                   "porque": "As bandas marcam a faixa normal do preço. Fora delas o preço está esticado e tende a voltar para dentro.",
                   "como": "Ligue as Bandas de Bollinger na mesa e prefira entrar quando o preço volta para perto da linha do meio.",
                   "desafio": "Na próxima partida, só entre com o preço dentro das bandas."},
    "macd_contra": {"titulo": "MACD contra a operação",
                    "porque": "Quando o MACD está do lado oposto da linha de sinal e se afastando, a força do preço está contra você.",
                    "como": "Ligue o MACD na mesa e espere as barras dele virarem a favor da sua direção antes de entrar.",
                    "desafio": "Na próxima partida, só entre quando as barras do MACD estiverem a favor da sua direção."},
    "saida_antecipada": {"titulo": "Saída antes do alvo",
                         "porque": "Sair antes do plano corta o ganho que a sua própria análise previa. Repetido, isso deixa o lucro médio menor que a perda média.",
                         "como": "Antes de encerrar, pergunte: a razão da entrada ainda vale? Se vale, deixe o alvo trabalhar. Se mudou, saia sem culpa.",
                         "desafio": "Na próxima partida, só encerre antes do alvo se algo do gráfico invalidar a sua estratégia."},
    "stop_afastado": {"titulo": "Stop afastado durante a operação",
                      "porque": "Afastar o stop é aceitar uma perda maior do que a planejada. É o erro que mais destrói contas.",
                      "como": "Stop só se move a favor (para proteger lucro), nunca contra.",
                      "desafio": "Na próxima partida, não afaste nenhum stop: se quiser mexer, só para perto da entrada ou a favor."},
    "sem_stop": {"titulo": "Operação sem stop",
                 "porque": "Sem stop, não existe limite para a perda: um movimento contra pode levar muito mais do que você imagina.",
                 "como": "Defina o stop junto com a entrada, no ponto onde a sua ideia deixa de fazer sentido.",
                 "desafio": "Na próxima partida, toda operação nasce com stop."},
    "precipitada": {"titulo": "Entrada antes da confirmação",
                    "porque": "Num rompimento, entrar antes do preço passar a linha é apostar num sinal que ainda não aconteceu.",
                    "como": "Espere o preço fechar além da linha de rompimento; uma ordem stop de entrada faz isso por você.",
                    "desafio": "Na próxima partida de rompimento, entre só depois que o preço passar a linha marcada."},
    "contra_plano": {"titulo": "Operação contra a própria estratégia",
                     "porque": "Mudar de direção no meio do jogo sem um motivo no gráfico transforma a estratégia em palpite.",
                     "como": "Se o mercado mudou, anote para si o motivo antes de operar ao contrário. Sem motivo claro, siga o plano ou fique de fora.",
                     "desafio": "Na próxima partida, opere só na direção da estratégia que você escolheu."},
    "rr_baixo": {"titulo": "Risco maior que o retorno",
                 "porque": "Com o alvo mais perto que o stop, você precisa acertar muito mais vezes do que erra para não perder dinheiro.",
                 "como": "Busque alvos pelo menos do tamanho do risco até o stop (1 : 1 ou melhor).",
                 "desafio": "Na próxima partida, coloque o alvo pelo menos tão longe quanto o stop."},
    "oportunidade": {"titulo": "O movimento continuou depois da saída",
                     "porque": "Vale conferir se a saída estava no plano ou foi ansiedade.",
                     "como": "Defina um alvo ao entrar: ele diz até onde a sua leitura vai, e evita sair só por medo de devolver o lucro.",
                     "desafio": "Na próxima partida, entre já com um alvo definido."},
    "limite": {"titulo": "Limite de perda atingido",
               "porque": "Chegar ao limite de perda da partida mostra exposição alta demais para o movimento do ativo.",
               "como": "Use valores menores por operação e stops mais próximos: perder pouco quando erra mantém você no jogo.",
               "desafio": "Na próxima partida, use no máximo metade do valor que você usou nesta."},
}
BOM = {"alvo_atingido": "Saiu no alvo planejado: disciplina de saída.", "stop_respeitado": "Stop definido e respeitado: risco sob controle.",
       "entrada_confirmada": "Esperou a confirmação do rompimento para entrar.", "saida_protegeu": "Saída que protegeu o lucro antes de o preço voltar.",
       "a_favor_tendencia": "Operou a favor da tendência.", "perto_apoio": "Entrou perto de um apoio, com stop protegido atrás dele.", "com_volume": "Entrou com volume confirmando.", "macd_a_favor": "O MACD confirmava a sua direção.", "risco_ok": "Tamanho da posição proporcional ao stop.", "motivo_confere": "O motivo que você deu bate com o gráfico.", "seguiu_plano": "Operou na direção da sua estratégia.", "rr_bom": "Planejou um ganho maior que o risco."}   # em ordem de importância
LICAO = {
    "iniciante": {"risco": "Stop é o cinto de segurança do trade: você define antes onde vai sair se errar. Assim, um erro nunca vira um desastre.",
                  "saida": "Plano é: onde entro, onde saio se errar (stop) e onde saio se acertar (alvo). Seguir o plano vale mais que adivinhar.",
                  "plano": "Escolha uma ideia (subir ou cair), espere o sinal e só então entre. Trocar de ideia no meio costuma sair caro.",
                  "ok": "Você seguiu o seu plano. Repetir esse processo é o que faz alguém ganhar com o tempo."},
    "intermediario": {"risco": "Controle o tamanho da perda antes de pensar no ganho: stop fixo e alvo pelo menos do tamanho do risco (1 : 1 ou mais).",
                      "saida": "O resultado de muitas operações depende da relação entre o ganho médio e a perda média. Sair cedo dos ganhos e tarde das perdas inverte essa conta.",
                      "plano": "Estratégia é um conjunto de regras: direção, gatilho de entrada, stop e alvo. Mudar uma delas no meio, sem um sinal, quebra a vantagem estatística.",
                      "ok": "Boa execução: planejou, respeitou stop e alvo. Mantenha o processo mesmo nas partidas de prejuízo."},
    "avancado": {"risco": "Expectativa = acerto × ganho médio − erro × perda média. Afastar stop ou operar sem ele aumenta a cauda de perda e piora a expectativa mesmo com bom acerto.",
                 "saida": "Saídas discricionárias antes do alvo reduzem o R médio por trade. Meça: quanto das suas saídas manuais teria chegado ao alvo?",
                 "plano": "Consistência: as entradas precisam vir do mesmo gatilho para que o resultado mostre se a estratégia funciona. Entradas fora do gatilho misturam amostras.",
                 "ok": "Execução consistente. O próximo passo é otimizar a eficiência: entrar mais perto do invalidante e dimensionar a posição pelo risco."},
}
# desafio → onde treinar na Escola do Caçador (módulo e passo de onde começar)
ESCOLA = {"ifr_extremo": ("grafico", "g_ind"), "fora_banda": ("grafico", "g_ind"), "macd_contra": ("grafico", "g_ind"), "contra_tendencia": ("grafico", "g_media"), "esticado": ("grafico", "g_media"), "colado_barreira": ("grafico", "g_sr"),
          "sem_volume": ("grafico", "g_ind"), "precipitada": ("grafico", "g_romp"),
          "sem_stop": ("partida", "p_stop"), "stop_afastado": ("partida", "p_stop"), "risco_alto": ("partida", "p_valor"), "rr_baixo": ("partida", "p_alvo"),
          "limite": ("partida", "p_valor"), "motivo_nao_confere": ("grafico", "g_media"), "intuicao": ("grafico", "g_media"), "contra_plano": ("partida", "p_dir"), "saida_antecipada": ("partida", "p_alvo"), "oportunidade": ("partida", "p_alvo")}
_GRUPO = {"ifr_extremo": "plano", "fora_banda": "plano", "macd_contra": "plano", "saida_antecipada": "saida", "oportunidade": "saida", "stop_afastado": "risco", "sem_stop": "risco", "rr_baixo": "risco", "limite": "risco",
          "precipitada": "plano", "contra_plano": "plano", "contra_tendencia": "plano", "colado_barreira": "plano", "sem_volume": "plano", "esticado": "plano", "risco_alto": "risco", "motivo_nao_confere": "plano", "intuicao": "plano"}
_PRIORIDADE = ["stop_afastado", "limite", "risco_alto", "sem_stop", "contra_plano", "precipitada", "contra_tendencia", "colado_barreira", "sem_volume", "esticado", "ifr_extremo", "fora_banda", "macd_contra", "motivo_nao_confere", "intuicao", "saida_antecipada", "rr_baixo", "oportunidade"]


def nivel_por_partidas(n: int) -> str:
    """Nível de explicação pelo número de partidas já analisadas pelo Mentor (sem consulta extra ao banco)."""
    return "iniciante" if n < 5 else ("intermediario" if n < 30 else "avancado")


# ------------------------------------------------------------------------------------------------------------------------------------
# diagnóstico da partida
# ------------------------------------------------------------------------------------------------------------------------------------
def diagnosticar(trades: list[dict], rep: list[dict], est: dict | None, res: dict | None = None, nivel: str = "iniciante", ant: list[dict] | None = None,
                motivos: list[dict] | None = None) -> dict:
    """`ant`: velas de análise mostradas antes do replay (o gráfico desde o início da partida)."""
    est, res, ant = est or {}, res or {}, list(ant or [])
    if nivel not in NIVEIS:
        nivel = "iniciante"
    if not trades:
        return {"v": 1, "nivel": nivel, "suficiente": False, "tags": ["sem_operacao"], "quadrante": None,
                "diagnostico": "Nenhuma operação foi executada nesta partida, então não há decisões de entrada e saída para analisar.",
                "atencao": None, "bem": [], "diferente": [],
                "licao": "Ficar de fora também é uma decisão válida quando o gráfico não mostra o seu sinal. Mas, para treinar, procure ao menos uma entrada que siga a sua estratégia.",
                "desafio": "Na próxima partida, faça pelo menos uma operação com stop e alvo definidos."}
    linhas_romp = [float(n["preco"]) for n in ((est.get("marcas") or {}).get("niveis") or []) if n.get("papel") == "rompimento" and n.get("preco") is not None]
    ach, leitura = [], []
    cap = (res.get("fin") or {}).get("aposta")
    for t in trades:
        if t.get("i_saida") is None or t.get("entrada") in (None, 0):
            continue
        ach += _achados_op(t, rep, est, linhas_romp)
        ate = ant + rep[:t.get("i_entrada") or 0]
        ctx = contexto(ate)
        a, resumo = _achados_contexto(t, ctx, est, ate)
        ach += a
        mt = _motivo_da_op(t, motivos)
        if mt:
            a, frase = _confere_motivo(t, mt, ctx, est)
            ach += a
            resumo = {**resumo, "motivo": mt, "texto": resumo["texto"] + "\n" + frase}
        a, tam = _achados_tamanho(t, cap)
        ach += a
        if tam:
            resumo = {**resumo, "texto": resumo["texto"] + "\n" + tam}
        leitura.append(resumo)
    if res.get("limite_atingido"):
        ach.append({"id": "limite", "neg": True, "op": None, "prova": "Você atingiu o limite de perda da partida e as novas entradas foram bloqueadas."})
    if not ach:
        return {"v": 1, "nivel": nivel, "suficiente": False, "tags": ["sem_dados"], "quadrante": None,
                "diagnostico": "Esta partida não tem dados suficientes para um diagnóstico confiável.", "atencao": None, "bem": [], "diferente": [],
                "licao": LICAO[nivel]["saida"], "desafio": "Na próxima partida, entre com stop e alvo definidos para o Mentor conseguir avaliar a execução."}

    negs = [a for a in ach if a["neg"]]
    poss = [a for a in ach if not a["neg"]]
    fin = res.get("fin") or {}
    lucro = fin.get("pnl_bruto", fin.get("pnl"))
    if lucro is None:
        lucro = sum((1 if t["direcao"] == "alta" else -1) * (t["saida"] - t["entrada"]) / t["entrada"] for t in trades)
    graves = [a for a in negs if a["id"] in ("stop_afastado", "sem_stop", "contra_plano", "precipitada", "limite", "risco_alto")]
    boa = not graves and len(poss) >= len(negs)
    ganhou = lucro > 0
    quad = ("lucro" if ganhou else "prejuizo") + "_" + ("boa" if boa else "ma")
    frase = {
        "lucro_boa": "Lucro com boa execução: você ganhou seguindo o próprio plano. É assim que o resultado se repete.",
        "lucro_ma": "Você lucrou, mas a execução teve falhas. Ganhar desta vez não quer dizer que a decisão foi boa: o mesmo comportamento pode custar caro na próxima.",
        "prejuizo_boa": "Prejuízo com boa execução: você respeitou o plano e limitou a perda. Isso faz parte do jogo, e a disciplina foi o ponto alto.",
        "prejuizo_ma": "Prejuízo com falhas de execução: corrigir os pontos abaixo é o caminho mais rápido para melhorar.",
    }[quad]
    if not ganhou and lucro == 0:
        frase = frase.replace("Prejuízo", "Resultado zerado", 1)

    principal = None
    for pid in _PRIORIDADE:
        principal = next((a for a in negs if a["id"] == pid), None)
        if principal:
            break
    atencao = None
    if principal:
        tx = TXT[principal["id"]]
        atencao = {"id": principal["id"], "titulo": tx["titulo"], "o_que": principal["prova"], "porque": tx["porque"], "como": tx["como"]}
    vistos, bem = set(), []
    _ord = list(BOM)
    for a in sorted(poss, key=lambda a: _ord.index(a["id"])):
        if a["id"] in vistos:
            continue
        vistos.add(a["id"])
        bem.append({"id": a["id"], "titulo": BOM[a["id"]], "texto": a["prova"]})
    diferente = [{"id": a["id"], "titulo": TXT[a["id"]]["titulo"], "texto": a["prova"]} for a in negs if a is not principal][:3]
    grupo = _GRUPO.get(principal["id"]) if principal else "ok"
    return {"v": 1, "nivel": nivel, "suficiente": True, "quadrante": quad, "diagnostico": frase, "atencao": atencao, "bem": bem[:4], "diferente": diferente,
            "licao": LICAO[nivel][grupo or "ok"], "licoes": {n: LICAO[n][grupo or "ok"] for n in NIVEIS}, "desafio": TXT[principal["id"]]["desafio"] if principal else "Na próxima partida, repita o processo: entrada com stop e alvo, sem afastar o stop.",
            "tags": sorted({a["id"] for a in negs} | ({"boa_execucao"} if boa else set())),
            "leitura": leitura, "fora": _fora(rep, ant, trades), "tipo": est.get("tipo"),
            "escola": ({"modulo": ESCOLA[principal["id"]][0], "passo": ESCOLA[principal["id"]][1]} if principal and principal["id"] in ESCOLA else None), "notas": notas(trades, ach, leitura, bool(res.get("limite_atingido")))}


# ------------------------------------------------------------------------------------------------------------------------------------
# notas de 0 a 100 (etapa 3): qualidade da DECISÃO, nunca o lucro. Cada nota é a média das operações que dão para avaliar; sem base, None ("—").
# ------------------------------------------------------------------------------------------------------------------------------------
NOTAS = (("tendencia", "Leitura de tendência"), ("momento", "Momento da entrada"), ("risco", "Gestão de risco"), ("disciplina", "Disciplina"))
_PESOS = {
    "momento": {"base": 70, "colado_barreira": -40, "esticado": -35, "sem_volume": -35, "precipitada": -45, "ifr_extremo": -30, "fora_banda": -30, "macd_contra": -20, "macd_a_favor": 10,
                "perto_apoio": 15, "com_volume": 15, "entrada_confirmada": 15},
    "risco": {"base": 60, "risco_alto": -40, "rr_baixo": -20, "stop_afastado": -35, "risco_ok": 25, "rr_bom": 15},
    "disciplina": {"base": 70, "motivo_nao_confere": -20, "intuicao": -10, "motivo_confere": 10, "contra_plano": -40, "stop_afastado": -30, "saida_antecipada": -25, "seguiu_plano": 15, "alvo_atingido": 15, "stop_respeitado": 10},
}


def _clamp(v: float) -> int:
    return int(round(max(0, min(100, v))))


def notas(trades: list[dict], ach: list[dict], leitura: list[dict], limite: bool = False) -> list[dict]:
    por_op: dict = {}
    for a in ach:
        if a.get("op") is not None:
            por_op.setdefault(a["op"], set()).add(a["id"])
    ns = [t.get("n", 1) for t in trades if t.get("i_saida") is not None and t.get("entrada") not in (None, 0)]
    ctx_ok = {l["op"] for l in leitura if l.get("suficiente")}
    out = []
    for chave, nome in NOTAS:
        vals, motivo = [], None
        if chave == "tendencia":
            fav = [n for n in ns if "a_favor_tendencia" in por_op.get(n, ())]
            con = [n for n in ns if "contra_tendencia" in por_op.get(n, ())]
            vals = [100] * len(fav) + [15] * len(con)
            if vals:
                motivo = f"{len(fav)} de {len(vals)} operação(ões) a favor da tendência que o gráfico mostrava na hora."
            else:
                motivo = "O gráfico estava sem tendência clara (ou com poucas velas) nas suas entradas: não dá para avaliar." if ns else None
        else:
            pesos = _PESOS[chave]
            pos, neg = set(), set()
            for n in ns:
                ids_op = por_op.get(n, set())
                if chave == "momento" and n not in ctx_ok and not ({"precipitada", "entrada_confirmada"} & ids_op):
                    continue
                if chave == "risco" and not next((t for t in trades if t.get("n", 1) == n and t.get("com_stop")), None):
                    vals.append(10)
                    neg.add("sem_stop")
                    continue
                v = pesos["base"] + sum(pesos.get(i, 0) for i in ids_op)
                pos |= {i for i in ids_op if pesos.get(i, 0) > 0}
                neg |= {i for i in ids_op if pesos.get(i, 0) < 0}
                vals.append(v)
            if chave == "risco" and limite and vals:
                vals = [v - 30 for v in vals]
                neg.add("limite")
            if vals:
                partes = [TXT[i]["titulo"].lower() for i in sorted(neg) if i in TXT] + [BOM[i].rstrip(".").lower() for i in sorted(pos) if i in BOM]
                motivo = ("Pesou: " + "; ".join(partes) + ".") if partes else "Nada fora do comum: nem erro nem acerto marcante neste ponto."
            elif chave == "momento" and ns:
                motivo = "Poucas velas antes das entradas para avaliar o momento."
        out.append({"id": chave, "nome": nome, "valor": _clamp(sum(vals) / len(vals)) if vals else None, "motivo": motivo})
    return out


# ------------------------------------------------------------------------------------------------------------------------------------
# memória de comportamento (várias partidas)
# ------------------------------------------------------------------------------------------------------------------------------------
HIST_MAX = 30
JANELA = 5
_NOME_HABITO = {"saida_antecipada": "encerrar operações antes do alvo planejado", "stop_afastado": "afastar o stop durante a operação",
                "sem_stop": "operar sem stop", "precipitada": "entrar antes da confirmação", "contra_plano": "operar contra a própria estratégia",
                "rr_baixo": "arriscar mais do que busca ganhar", "oportunidade": "sair antes de o movimento terminar", "limite": "chegar ao limite de perda", "contra_tendencia": "operar contra a tendência",
                "colado_barreira": "entrar colado em suporte ou resistência", "sem_volume": "entrar em rompimento sem volume", "esticado": "entrar depois de movimentos esticados", "risco_alto": "arriscar uma fatia grande do saldo numa operação",
                "motivo_nao_confere": "dar um motivo de entrada que o gráfico não mostrava", "intuicao": "entrar por intuição",
                "ifr_extremo": "entrar com o RSI no extremo", "fora_banda": "entrar fora das Bandas de Bollinger", "macd_contra": "entrar com o MACD contra"}


def registrar(hist: list | None, pid: str, tags: list[str], notas_p: list | None = None, tipo: str | None = None, ops: list | None = None) -> tuple[list, bool]:
    """Acrescenta a partida `pid` ao histórico (no máximo HIST_MAX). Idempotente: a mesma partida nunca entra duas vezes.
    Guarda também as notas (id → valor), o tipo de estratégia e o resultado % de cada operação (para acerto/expectativa)."""
    h = [x for x in (hist or []) if isinstance(x, dict) and x.get("pid")]
    if any(x["pid"] == pid for x in h):
        return h, False
    item = {"pid": pid, "tags": sorted(set(tags or []))}
    nt = {n["id"]: n["valor"] for n in (notas_p or []) if isinstance(n, dict) and isinstance(n.get("valor"), (int, float))}
    if nt:
        item["n"] = nt
    if tipo:
        item["tipo"] = tipo
    if ops:
        item["ops"] = [round(float(o), 3) for o in ops if isinstance(o, (int, float))][:20]
    h.append(item)
    return h[-HIST_MAX:], True


_NOME_TIPO = {"rompimento": "rompimento", "continuacao": "continuação de tendência", "reversao": "reversão"}
MIN_OPS_EXPECT = 20


def evolucao_numeros(hist: list | None) -> dict:
    """Números de várias partidas: notas (3 últimas × 3 anteriores), estratégia com melhor resultado e acerto/expectativa. Só com base suficiente."""
    h = [x for x in (hist or []) if isinstance(x, dict)]
    out = {"notas": [], "estrategia": None, "expectativa": None}
    for chave, nome in NOTAS:
        vals = [x["n"][chave] for x in h if chave in (x.get("n") or {})]
        if len(vals) < 6:
            continue
        a, b = sum(vals[-6:-3]) / 3, sum(vals[-3:]) / 3
        if abs(b - a) >= 15:
            sobe = b > a
            out["notas"].append({"id": chave, "de": round(a), "para": round(b), "sobe": sobe,
                                 "texto": f"Sua nota de {nome.lower()} {'subiu' if sobe else 'caiu'} de {round(a)} para {round(b)} (média das 3 últimas partidas contra as 3 anteriores)."
                                          + ("" if sobe else " Vale rever esse ponto.")})
    por_tipo: dict = {}
    for x in h:
        if x.get("tipo") in _NOME_TIPO and x.get("ops"):
            por_tipo.setdefault(x["tipo"], []).append(sum(x["ops"]))
    base = {k: v for k, v in por_tipo.items() if len(v) >= 3}
    if len(base) >= 2:
        k = max(base, key=lambda t: sum(base[t]) / len(base[t]))
        med = sum(base[k]) / len(base[k])
        if med > 0:
            out["estrategia"] = {"id": k, "texto": f"Seu melhor resultado médio vem de {_NOME_TIPO[k]}: {_f(med, 1)}% por partida em {len(base[k])} partidas. "
                                                   "É resultado, não garantia: continue medindo."}
    rets = [r for x in h for r in (x.get("ops") or [])]
    if len(rets) >= MIN_OPS_EXPECT:
        g = [r for r in rets if r > 0]
        pr = [-r for r in rets if r < 0]
        ac = len(g) / len(rets)
        gm = sum(g) / len(g) if g else 0.0
        pm = sum(pr) / len(pr) if pr else 0.0
        ex = ac * gm - (1 - ac) * pm
        out["expectativa"] = {"ops": len(rets), "acerto": round(ac * 100), "ganho_medio": round(gm, 2), "perda_media": round(pm, 2), "valor": round(ex, 2),
                              "texto": f"Nas suas últimas {len(rets)} operações: acertou {round(ac * 100)}%, ganho médio {_f(gm)}%, perda média {_f(pm)}%. "
                                       f"Expectativa: {'+' if ex >= 0 else '−'}{_f(abs(ex))}% por operação"
                                       + (" — positiva: o processo está pagando." if ex > 0 else " — negativa: reduzir a perda média é o caminho mais rápido.")}
    return out


def padroes(hist: list | None) -> dict:
    """Hábitos (comportamento em 2+ das últimas JANELA partidas com dados) e evolução (erro que sumiu nas 2 últimas depois de aparecer antes)."""
    h = [x for x in (hist or []) if not set(x.get("tags") or []) & {"sem_operacao", "sem_dados"}]
    ult = h[-JANELA:]
    out = {"partidas": len(ult), "habitos": [], "evolucao": []}
    if len(ult) < 3:
        return out
    cont = {}
    for x in ult:
        for t in x["tags"]:
            if t in _NOME_HABITO:
                cont[t] = cont.get(t, 0) + 1
    for t, c in sorted(cont.items(), key=lambda kv: -kv[1]):
        if c >= 2 and t in {y for x in ult[-2:] for y in x["tags"]}:
            out["habitos"].append({"id": t, "vezes": c, "de": len(ult),
                                   "texto": f"Percebi que você costuma {_NOME_HABITO[t]}: apareceu em {c} das últimas {len(ult)} partidas analisadas. Vamos trabalhar isso?"})
    recentes = {y for x in ult[-2:] for y in x["tags"]}
    antes = [x for x in ult[:-2]]
    for t in _NOME_HABITO:
        if sum(1 for x in antes if t in x["tags"]) >= 2 and t not in recentes and len(ult) >= 4:
            out["evolucao"].append({"id": t, "texto": f"Evolução: você parou de {_NOME_HABITO[t]} nas duas últimas partidas. Continue assim!"})
    if not out["evolucao"] and len(ult) >= 2 and all("boa_execucao" in x["tags"] for x in ult[-2:]):
        out["evolucao"].append({"id": "boa_execucao", "texto": "Duas partidas seguidas com boa execução. Disciplina é hábito, e você está construindo o seu."})
    return out
