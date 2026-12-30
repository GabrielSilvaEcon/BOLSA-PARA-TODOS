"""Mentor TickerHunters: o treinador que avalia as decisões do jogador, partida por partida.

Os fatos vêm do `mentor_motor` (a própria partida, refeita com as funções do jogo). Aqui eles viram avaliação, por regras fixas: os mesmos dados dão
sempre a mesma análise, com as mesmas palavras (a partida escolhe entre as frases de cada caso). Não há IA nem cotação de fora.

Princípios
- cada afirmação é um "fato" com a prova (preços, candle, momento). Sem dados, o Mentor diz que não dá para concluir;
- a qualidade de cada operação não olha o lucro dela. As notas da PARTIDA olham também o que aconteceu: quem perdeu muito não tem nota alta de risco, e a
  leitura conta quantas operações deram certo;
- a fala e os cartões falam da mesma operação, e a % é sempre a da tela do resultado (nunca a do preço);
- a decisão é julgada só com o que estava na tela naquela hora. O que veio depois é mostrado à parte e não muda nota nem erro;
- indicador desligado na tela do jogador não conta como erro de leitura.

Quatro dimensões por operação (0 a 100): entrada, risco, execução e leitura de mercado. Cada nota = BASE + soma dos pesos dos fatos daquela dimensão."""
from __future__ import annotations

import zlib

import mentor_motor as M

BASE = 55
TOL_STOP_S = 10.0      # até aqui, pôr o stop depois de entrar é o tempo normal de puxar a linha
RISCO_ALTO = 0.30      # perder mais de 30% do saldo da partida numa operação só, se o stop fosse atingido
RISCO_OK = 0.15
PERDA_ALTA = -3.0      # perder isto (%) na partida já não é "boa execução", por melhor que tenham sido as entradas
FORCA = 2.5            # movimento contrário recente que já é força contra a entrada, em candles médios
STOP_CURTO, STOP_LONGE = 0.5, 5.0      # em candles médios (amplitude média dos 14 últimos)

# id: (dimensão, peso, é grave?)
REGRAS = {
    "a_favor_tendencia": ("entrada", 15, False), "contra_tendencia": ("entrada", -30, False), "perto_apoio": ("entrada", 15, False), "colado_barreira": ("entrada", -25, False),
    "rompimento_confirmado": ("entrada", 15, False), "precipitada": ("entrada", -30, True), "entrada_atrasada": ("entrada", -20, False), "recuo": ("entrada", 10, False),
    "contra_forca": ("entrada", -30, False), "esticado": ("entrada", -20, False), "meio_faixa": ("entrada", -15, False), "com_volume": ("entrada", 10, False), "sem_volume": ("entrada", -15, False),
    "sem_stop": ("risco", -45, True), "stop_tarde": ("risco", -15, False), "stop_curto": ("risco", -15, False), "stop_longe": ("risco", -30, False), "stop_medida": ("risco", 10, False),
    "stop_atras": ("risco", 10, False), "stop_na_frente": ("risco", -15, False), "rr_baixo": ("risco", -20, False), "rr_bom": ("risco", 15, False),
    "risco_alto": ("risco", -35, True), "risco_ok": ("risco", 10, False), "limite": ("risco", -30, True),
    "stop_respeitado": ("execucao", 15, False), "stop_protegido": ("execucao", 10, False), "stop_afastado": ("execucao", -35, True), "stop_tirado": ("execucao", -35, True),
    "alvo_atingido": ("execucao", 15, False), "alvo_encurtado": ("execucao", -15, False), "saida_antecipada": ("execucao", -25, False), "saida_justificada": ("execucao", 10, False),
    "corte_justificado": ("execucao", 10, False), "corte_sem_sinal": ("execucao", -10, False), "aumentou_perdendo": ("execucao", -30, True), "demorou": ("execucao", -20, False),
    "seguiu_plano": ("execucao", 10, False), "contra_plano": ("execucao", -30, True),
    "direcao_certa": ("leitura", 20, False), "direcao_errada": ("leitura", -25, False), "falso_rompimento": ("leitura", -30, False), "padrao_a_favor": ("leitura", 15, False),
    "padrao_contra": ("leitura", -20, False), "ifr_extremo": ("leitura", -20, False), "fora_banda": ("leitura", -15, False), "macd_contra": ("leitura", -15, False),
    "macd_a_favor": ("leitura", 10, False), "motivo_confere": ("leitura", 15, False), "motivo_nao_confere": ("leitura", -20, False), "intuicao": ("leitura", -15, False),
}
# as chaves das notas são as que o histórico e o relatório do trader já guardam
DIMS = (("leitura", "tendencia", "Leitura de mercado"), ("entrada", "momento", "Qualidade da entrada"), ("risco", "risco", "Gestão de risco"), ("execucao", "disciplina", "Execução"))


def _f(v: float, casas: int = 2) -> str:
    return f"{v:,.{casas}f}".replace(",", "X").replace(".", ",").replace("X", ".")


def _p(v: float) -> str:
    """Preço, com mais casas nas moedas baratas."""
    return _f(v, 2 if abs(v) >= 1 else 4)


class _Ficha:
    """Os fatos de uma operação. `quando`: entrada, durante ou saida; `vela`: candle do replay em que a prova está."""

    def __init__(self, n: int):
        self.n, self.fatos = n, []

    def por(self, fid: str, texto: str, quando: str, vela: int | None = None, **prova) -> None:
        dim, peso, grave = REGRAS[fid]
        self.fatos.append({"id": fid, "op": self.n, "dim": dim, "peso": peso, "grave": grave, "texto": texto, "quando": quando, "vela": vela,
                           "prova": {k: round(x, 6) if isinstance(x, float) else x for k, x in prova.items()}})

    def nota(self, dim: str, texto: str) -> None:
        """Informação sem peso: explica o que não deu para concluir."""
        self.fatos.append({"id": "info", "op": self.n, "dim": dim, "peso": 0, "grave": False, "texto": texto, "quando": None, "vela": None, "prova": {}})

    def tem(self, *ids) -> bool:
        return any(x["id"] in ids for x in self.fatos)


# ------------------------------------------------------------------------------------------------------------------------------------
# os quatro olhares sobre uma operação
# ------------------------------------------------------------------------------------------------------------------------------------
def _niveis(est: dict, papel: str) -> list[float]:
    return [float(x["preco"]) for x in ((est.get("marcas") or {}).get("niveis") or []) if x.get("papel") == papel and x.get("preco") is not None]


def _regioes(est: dict, tela: list[dict], ctx: dict) -> tuple[list, list]:
    """(suportes, resistências) como [(preço, origem)]: 0 = o jogador marcou, 1 = zona do indicador da mesa, 2 = fundo ou topo dos 20 últimos candles que já
    segurou o preço (o que está sendo feito agora, numa queda ou subida forte, não é região)."""
    z = M.zonas(tela)
    return ([(x, 0) for x in _niveis(est, "suporte")] + [(x, 1) for x in z["suportes"]] + ([(ctx["fundo"], 2)] if ctx["firme"]["fundo"] else []),
            [(x, 0) for x in _niveis(est, "resistencia")] + [(x, 1) for x in z["resistencias"]] + ([(ctx["topo"], 2)] if ctx["firme"]["topo"] else []))


def _nome_zona(suporte: bool, origem: int, prep: str) -> str:
    if origem == 2:
        return ("do " if prep == "de" else "no ") + ("fundo recente" if suporte else "topo recente")
    base = {"de": ("da resistência", "do suporte"), "em": ("na resistência", "no suporte")}[prep][suporte]
    return base + (" que você marcou" if origem == 0 else "")


def _ver_entrada(f: _Ficha, P: dict, med: dict, g: M.Grafico, est: dict) -> dict | None:
    """O que o gráfico mostrava quando ele decidiu entrar. Devolve o cenário (None: poucos candles)."""
    tela, fechados = g.vista(P["dec"])
    ctx = M.contexto(fechados)
    if ctx is None:
        f.nota("entrada", "Havia poucos candles antes da entrada: não dá para concluir.")
        f.nota("leitura", "Havia poucos candles antes da entrada: não dá para concluir.")
        return None
    alta, d, amp, v = P["direcao"] == "alta", M._lado(P["direcao"]), ctx["amplitude"], g.vela(P["dec"] - 1) + 1 if P["dec"] > 0 else 0
    aum = next((x for x in P["eventos"] if x["id"] == "aumento"), None)
    e = float(aum["de"]) if aum else float(P["entrada"])                         # a decisão avaliada é a primeira entrada
    verbo, tend = "comprou" if alta else "vendeu", ctx["tendencia"]
    if tend == P["direcao"]:
        f.por("a_favor_tendencia", f"O gráfico estava em tendência de {tend} e você {verbo}: a favor do movimento.", "entrada", v, media=ctx["media"], fechamento=ctx["fech"])
        c = ctx["correcao"]
        if c is not None and .2 <= c <= .62:
            f.por("recuo", f"Você entrou num recuo da tendência ({_f(c * 100, 0)}% do último impulso), e não no extremo do movimento.", "entrada", v, correcao=c)
    elif tend != "lateral":
        f.por("contra_tendencia", f"O gráfico estava em tendência de {tend} e você {verbo}: contra o movimento.", "entrada", v, media=ctx["media"], fechamento=ctx["fech"])

    fav = [x for x in M.padroes(fechados, amp) if x["direcao"] == P["direcao"]]
    if tend == "lateral" and d * ctx["impulso"] < -FORCA * amp and not fav:       # numa tendência a favor é recuo; com padrão de virada há um motivo
        f.por("contra_forca", f"Nos {M.JAN_FORCA} candles antes da entrada o preço andou {_f(abs(ctx['impulso']) / e * 100)}% contra a sua {'compra' if alta else 'venda'}, sem sinal de virada.", "entrada", v,
              movimento=ctx["impulso"], amplitude=amp)

    # rompimento: o que ele marcou na estratégia ou o que o gráfico acabou de fazer
    linhas = _niveis(est, "rompimento") if est.get("tipo") == "rompimento" and est.get("direcao") in (None, P["direcao"]) else []
    linha = min(linhas, key=lambda x: abs(x - e)) if linhas else None
    r = M.rompimento(fechados, amp)
    r = r if r and r["lado"] == P["direcao"] else None
    por_toque = P["tipo"] == "stop_entrada"
    if linha is not None and d * (linha - e) <= 3 * amp:
        passou = d * (ctx["fech"] - linha) > 0
        if not passou and not por_toque:
            f.por("precipitada", f"Você entrou em {_p(e)}, antes de um candle fechar além do rompimento em {_p(linha)}.", "entrada", v, entrada=e, rompimento=linha, fechamento=ctx["fech"])
        elif not passou:
            f.nota("entrada", "A ordem entrou no toque da linha, sem candle fechado além dela: não dá para dizer que o rompimento foi confirmado.")
        elif d * (e - linha) > 2 * amp:
            f.por("entrada_atrasada", f"O rompimento foi em {_p(linha)} e a sua entrada saiu em {_p(e)}: {_f(d * (e - linha) / e * 100)}% depois.", "entrada", v, entrada=e, rompimento=linha, amplitude=amp)
        else:
            f.por("rompimento_confirmado", f"Um candle fechou além de {_p(linha)} antes da sua entrada: rompimento confirmado.", "entrada", v, rompimento=linha, fechamento=ctx["fech"])
    elif r and r["falso"]:
        f.por("falso_rompimento", f"O preço passou de {_p(r['nivel'])} e voltou para dentro antes da sua entrada: o rompimento já tinha falhado.", "entrada", v, nivel=r["nivel"], fechamento=ctx["fech"])
    elif r and d * (e - r["nivel"]) > 2.5 * amp:
        f.por("entrada_atrasada", f"O rompimento foi em {_p(r['nivel'])} e a sua entrada saiu em {_p(e)}: {_f(d * (e - r['nivel']) / e * 100)}% depois.", "entrada", v, entrada=e, rompimento=r["nivel"], amplitude=amp)
    elif r:
        f.por("rompimento_confirmado", f"Um candle fechou além de {_p(r['nivel'])} antes da sua entrada: rompimento confirmado.", "entrada", v, rompimento=r["nivel"], fechamento=ctx["fech"])
    rompeu = f.tem("rompimento_confirmado")
    vr = r["vol_rel"] if r else ctx["vol_rel"]
    if rompeu and vr is not None and vr < .7:
        f.por("sem_volume", f"O volume do rompimento foi {_f(vr * 100, 0)}% da média: pouca força confirmando.", "entrada", v, volume_relativo=vr)
    elif rompeu and vr is not None and vr >= 1.5:
        f.por("com_volume", f"O volume do rompimento foi {_f(vr, 1)} vezes a média: o movimento tinha força.", "entrada", v, volume_relativo=vr)

    # região
    sup, res = _regioes(est, tela, ctx)
    apoio = [x for x in (sup if alta else res) if 0 <= d * (e - x[0]) <= amp]
    # o topo recente só é barreira com o gráfico de lado: numa tendência, comprar perto do topo é normal
    barreira = [] if rompeu or linha is not None else [x for x in (res if alta else sup) if 0 <= d * (x[0] - e) < .5 * amp and (x[1] < 2 or tend == "lateral")]
    if apoio and barreira:
        f.nota("entrada", "Suporte e resistência estavam muito próximos na entrada: não dá para dizer se o ponto era bom.")
    elif apoio:
        x = min(apoio, key=lambda x: (x[1], abs(x[0] - e)))
        f.por("perto_apoio", f"Entrada em {_p(e)}, perto {_nome_zona(alta, x[1], 'de')} em {_p(x[0])}.", "entrada", v, entrada=e, nivel=x[0], amplitude=amp)
    elif barreira:
        x = min(barreira, key=lambda x: (x[1], abs(x[0] - e)))
        f.por("colado_barreira", f"Entrada em {_p(e)}, colada {_nome_zona(not alta, x[1], 'em')} em {_p(x[0])}: quase sem espaço até lá.", "entrada", v, entrada=e, nivel=x[0], amplitude=amp)
    elif ctx["consolidado"] and .35 <= (e - ctx["fundo"]) / max(1e-9, ctx["topo"] - ctx["fundo"]) <= .65:
        f.por("meio_faixa", f"Entrada no meio de uma faixa sem direção, entre {_p(ctx['fundo'])} e {_p(ctx['topo'])}.", "entrada", v, entrada=e, fundo=ctx["fundo"], topo=ctx["topo"])
    if ctx["seq"] >= 5 and ctx["seq_dir"] == P["direcao"] and ctx["seq_mov"] > 3 * amp:
        f.por("esticado", f"Havia {ctx['seq']} candles seguidos de {P['direcao']} antes da entrada: o movimento já estava esticado.", "entrada", v, seguidos=ctx["seq"], movimento=ctx["seq_mov"], amplitude=amp)

    if not any(x["dim"] == "entrada" for x in f.fatos):
        f.nota("entrada", "Na sua entrada o gráfico estava sem tendência clara e longe de suporte e resistência: não havia sinal a favor nem contra.")

    # leitura de mercado
    dec = est.get("direcao")
    if dec in ("alta", "baixa") and tend != "lateral":
        if dec == tend:
            f.por("direcao_certa", f"Sua estratégia era de {dec} e o gráfico mostrava tendência de {tend}.", "entrada", v, media=ctx["media"], fechamento=ctx["fech"])
        else:
            f.por("direcao_errada", f"Sua estratégia era de {dec}, mas o gráfico mostrava tendência de {tend}.", "entrada", v, media=ctx["media"], fechamento=ctx["fech"])
    pads = M.padroes(fechados, amp)
    op = "compra" if alta else "venda"
    fav, con = [x for x in pads if x["direcao"] == P["direcao"]], [x for x in pads if x["direcao"] != P["direcao"]]
    if fav and not con:
        f.por("padrao_a_favor", f"{fav[0]['nome']} formado antes da entrada, a favor da sua {op}.", "entrada", v - fav[0]["ha"], padrao=fav[0]["id"])
    elif con and not fav:
        f.por("padrao_contra", f"{con[0]['nome']} formado antes da entrada, contra a sua {op}.", "entrada", v - con[0]["ha"], padrao=con[0]["id"])
    _ver_indicadores(f, P, ctx, v)
    return ctx


def _ver_indicadores(f: _Ficha, P: dict, ctx: dict, v: int) -> None:
    ind, alta, amp = ctx["ind"], P["direcao"] == "alta", ctx["amplitude"]
    ligados, op, off = P["ind"], "compra" if P["direcao"] == "alta" else "venda", []
    rsi, h, ha = ind["rsi"], ind["macd_hist"], ind["macd_hist_ant"]

    def conta(k: str, nome: str) -> bool:
        if ligados is not None and k in ligados:
            return True
        off.append(nome)
        return False
    if rsi is not None and (rsi >= 70 if alta else rsi <= 30) and conta("rsi", "RSI"):
        f.por("ifr_extremo", f"O RSI estava em {_f(rsi, 0)} na sua {op}: o preço já tinha andado rápido demais para esse lado.", "entrada", v, rsi=rsi)
    if ind["bb_sup"] is not None and (ctx["fech"] > ind["bb_sup"] if alta else ctx["fech"] < ind["bb_inf"]) and not f.tem("rompimento_confirmado") and conta("bb", "Bollinger"):
        b = ind["bb_sup"] if alta else ind["bb_inf"]
        f.por("fora_banda", f"O preço fechou fora da banda de Bollinger ({_p(b)}) antes da sua {op}.", "entrada", v, banda=b, fechamento=ctx["fech"])
    if h is not None and ha is not None and abs(h) > .2 * amp and abs(h) > abs(ha) and h * ha > 0 and conta("macd", "MACD"):
        if (h > 0) == alta:
            f.por("macd_a_favor", f"O MACD confirmava a força a favor da sua {op}.", "entrada", v, histograma=h, anterior=ha)
        else:
            f.por("macd_contra", f"O MACD estava contra a sua {op} e se afastando da linha de sinal.", "entrada", v, histograma=h, anterior=ha)
    if off and ligados is not None:
        f.nota("leitura", f"Tinha sinal em indicador desligado na sua tela ({', '.join(off)}): não conta na nota.")


def _ver_risco(f: _Ficha, P: dict, med: dict, g: M.Grafico, ctx: dict | None, est: dict) -> None:
    d, s = M._lado(P["direcao"]), P["stop_ini"]
    if s is None:
        f.por("sem_stop", "Você não pôs stop nesta operação: a perda não tinha limite definido.", "durante", med["vela_entrada"], candles=med["velas"],
              **({"entrada": float(P["entrada"]), "lado": d, "amplitude": ctx["amplitude"], "pct": med["pct"]} if ctx else {}))
        return
    aum = next((x for x in P["eventos"] if x["id"] == "aumento"), None)
    e = float(aum["de"]) if aum else float(P["entrada"])
    dist = d * (e - s)
    if med["s_sem_stop"] is not None and med["s_sem_stop"] > TOL_STOP_S:
        f.por("stop_tarde", f"O stop só entrou {_f(med['s_sem_stop'], 0)} segundos depois da entrada: até lá a perda não tinha limite.", "durante", g.vela(P["stop_i"]) + 1, segundos=med["s_sem_stop"])
    if dist > 0 and ctx:
        amp = ctx["amplitude"]
        x, pd, pa = dist / amp, _f(dist / e * 100), _f(amp / e * 100)
        prova = {"entrada": e, "stop": s, "amplitude": amp, "candles_medios": x}
        if x < STOP_CURTO:
            f.por("stop_curto", f"Stop a {pd}% da entrada, menos que meio candle médio ({pa}%): o balanço normal do preço já bate nele.", "entrada", med["vela_entrada"], **prova)
        elif x > STOP_LONGE:
            f.por("stop_longe", f"Stop a {pd}% da entrada: {_f(x, 1)} vezes o candle médio ({pa}%).", "entrada", med["vela_entrada"], **prova)
        else:
            f.por("stop_medida", f"Stop a {pd}% da entrada: {_f(x, 1)} vezes o candle médio, uma distância coerente com o balanço do preço.", "entrada", med["vela_entrada"], **prova)
        sup, res = _regioes(est, g.vista(P["dec"])[0], ctx)
        perto = [z for z in (sup if d == 1 else res) if 0 <= d * (e - z[0]) <= 3 * amp]
        if perto and x <= STOP_LONGE:
            z = min(perto, key=lambda z: abs(z[0] - e))
            if d * (z[0] - s) > 0:
                f.por("stop_atras", f"Stop em {_p(s)}, atrás {_nome_zona(d == 1, z[1], 'de')} em {_p(z[0])}.", "entrada", med["vela_entrada"], stop=s, nivel=z[0])
            elif d * (s - z[0]) > .1 * amp:
                f.por("stop_na_frente", f"Stop em {_p(s)}, antes {_nome_zona(d == 1, z[1], 'de')} em {_p(z[0])}: o preço podia bater nele sem perder a região.", "entrada", med["vela_entrada"], stop=s, nivel=z[0])
    rr = med["rr_plano"]
    if rr is not None:
        pr = {"entrada": e, "stop": s, "alvo": P["alvo_ini"], "relacao": rr}
        txt = f"Plano: buscar {_f(d * (P['alvo_ini'] - e) / e * 100)}% arriscando {_f(dist / e * 100)}%, uma relação de {_f(rr, 1)} para 1."
        if rr < 1:
            f.por("rr_baixo", txt, "entrada", med["vela_entrada"], **pr)
        elif rr >= 1.5:
            f.por("rr_bom", txt, "entrada", med["vela_entrada"], **pr)
    elif P["alvo_ini"] is None:
        f.nota("risco", "Você não definiu um alvo: não dá para medir a relação entre risco e retorno.")
    k = med["risco"]
    if k is not None and k > RISCO_ALTO:
        f.por("risco_alto", f"Se o stop fosse atingido, você perderia {_f(k * 100, 0)}% do saldo da partida numa operação só.", "entrada", med["vela_entrada"], risco=k, quantidade=P["q"])
    elif k is not None and k <= RISCO_OK:
        f.por("risco_ok", f"Se o stop fosse atingido, você perderia só {_f(k * 100, 1)}% do saldo da partida.", "entrada", med["vela_entrada"], risco=k, quantidade=P["q"])


def _limite(d: int, e: float, stop: float | None, pct: float) -> dict:
    """Quanto a operação perderia no stop que ele tinha e quanto perdeu de fato, em % do preço. Só quando a saída foi pior que o stop."""
    lim = d * (e - stop) / e * 100 if stop is not None else 0.0
    return {"limite_pct": lim, "perda_pct": -pct} if lim > 0 and -pct >= lim + .01 else {}


_SINAL = {"tendencia": "a tendência contra você", "rompimento": "um rompimento contra você", "padrao": "um padrão de candle contra você", "forca": "força contra você nos últimos candles"}


def _ver_execucao(f: _Ficha, P: dict, med: dict, g: M.Grafico, est: dict) -> None:
    d, e, ev, ult = M._lado(P["direcao"]), float(P["entrada"]), P["eventos"], P["saidas"][-1]
    dec = est.get("direcao")
    if dec in ("alta", "baixa"):
        op = "compra" if d == 1 else "venda"
        if dec == P["direcao"]:
            f.por("seguiu_plano", f"A operação foi de {op}, como a sua estratégia de {dec} pedia.", "entrada", med["vela_entrada"], estrategia=dec)
        else:
            f.por("contra_plano", f"A operação foi de {op}, mas a sua estratégia era de {dec}.", "entrada", med["vela_entrada"], estrategia=dec)
    onde = lambda x: None if x["i"] is None else g.vela(x["i"] - 1) + 1  # noqa: E731
    longe = [x for x in ev if x["id"] == "stop_afastado"]
    tirou = [x for x in ev if x["id"] == "stop_tirado"]
    favor = [x for x in ev if x["id"] == "stop_aproximado"]
    if longe:
        f.por("stop_afastado", f"Você afastou o stop de {_p(longe[0]['de'])} para {_p(longe[-1]['para'])} com a operação aberta." if longe[0]["de"] is not None and longe[-1]["para"] is not None
              else "Você afastou o stop com a operação aberta.", "durante", onde(longe[0]), vezes=len(longe), de=longe[0]["de"], para=longe[-1]["para"], **_limite(d, e, longe[0]["de"], med["pct"]))
    if tirou:
        f.por("stop_tirado", f"Você tirou o stop de {_p(tirou[0]['de'])} com a operação aberta.", "durante", onde(tirou[0]), de=tirou[0]["de"], **_limite(d, e, tirou[0]["de"], med["pct"]))
    if P["stop_ini"] is not None and not longe and not tirou:
        if ult["motivo"] == "stop" and P["stop"] == P["stop_ini"]:
            f.por("stop_respeitado", f"O stop saiu em {_p(ult['preco'])}, no limite que você planejou.", "saida", med["vela_saida"], stop=P["stop_ini"], saida=ult["preco"])
        else:
            f.por("stop_respeitado", "Você manteve o stop na operação inteira e não o afastou.", "durante", med["vela_entrada"], stop=P["stop_ini"])
        if favor:
            f.por("stop_protegido", f"Você moveu o stop a favor, de {_p(favor[0]['de'])} para {_p(favor[-1]['para'])}.", "durante", onde(favor[0]), de=favor[0]["de"], para=favor[-1]["para"])
    ruim = next((x for x in ev if x["id"] == "aumento" and d * (x["preco"] - x["de"]) < 0), None)
    if ruim:
        f.por("aumentou_perdendo", f"Você aumentou a posição em {_p(ruim['preco'])} com o preço contra a sua entrada em {_p(ruim['de'])}.", "durante", onde({"i": ruim["i"] + 1}), preco=ruim["preco"], entrada=ruim["de"])

    # alvo e saída: só o que dava para ver na hora
    perto = next((x for x in ev if x["id"] == "alvo_aproximado"), None)
    if perto and not M.viu_virar(g.vista(perto["i"])[1], P["direcao"]):
        f.por("alvo_encurtado", f"Você aproximou o alvo de {_p(perto['de'])} para {_p(perto['para'])}, sem sinal contrário no gráfico.", "durante", onde(perto), de=perto["de"], para=perto["para"])
    alvo, ganho = P["alvo"] if P["alvo"] is not None else P["alvo_ini"], d * (ult["preco"] - e)
    if ult["motivo"] == "alvo":
        f.por("alvo_atingido", f"A operação saiu no alvo em {_p(ult['preco'])}.", "saida", med["vela_saida"], alvo=ult["preco"])
    elif ult["motivo"] == "manual":
        fech = g.vista(ult["dec"])[1]
        ctx = M.contexto(fech)
        viu, vs = M.viu_virar(fech, P["direcao"], ctx), med["vela_saida"]
        if ctx is None:
            f.nota("execucao", "Havia poucos candles até a saída: não dá para dizer se ela foi na hora certa.")
        elif ganho > 0 and alvo is not None and d * (alvo - e) > 0:
            anda = ganho / (d * (alvo - e))
            if viu:
                f.por("saida_justificada", f"Você saiu antes do alvo, mas o gráfico já mostrava {_SINAL[viu]}.", "saida", vs, saida=ult["preco"], alvo=alvo, sinal=viu)
            elif anda < .7:
                f.por("saida_antecipada", f"Você saiu em {_p(ult['preco'])} com {_f(anda * 100, 0)}% do caminho até o alvo em {_p(alvo)}, sem sinal contrário no gráfico.", "saida", vs, saida=ult["preco"], alvo=alvo, caminho=anda)
        elif ganho > 0:
            f.nota("execucao", "Você saiu com lucro sem ter um alvo: não dá para dizer se foi cedo ou tarde.")
        elif ganho < 0 and viu:
            f.por("corte_justificado", f"Você cortou a perda quando o gráfico já mostrava {_SINAL[viu]}.", "saida", vs, saida=ult["preco"], sinal=viu)
        elif ganho < 0 and P["stop"] is not None:
            f.por("corte_sem_sinal", f"Você saiu no prejuízo em {_p(ult['preco'])}, antes do stop em {_p(P['stop'])} e sem sinal contrário no gráfico.", "saida", vs, saida=ult["preco"], stop=P["stop"])
    if P["stop_ini"] is None or tirou:
        _ver_demora(f, P, g, ult, ganho)


def _ver_demora(f: _Ficha, P: dict, g: M.Grafico, ult: dict, ganho: float) -> None:
    """Sem stop, com a tendência virada contra ele e no prejuízo: por quantos candles ainda ficou?"""
    if ganho >= 0:
        return
    ini = M.contexto(g.vista(P["dec"])[1])
    contra = "baixa" if P["direcao"] == "alta" else "alta"
    if not ini or ini["tendencia"] == contra:
        return
    fim = min(ult["dec"], len(g.passos))
    for n in range(P["i"] + 1, fim + 1):
        if g.fechou(n) and M.contexto(g.vista(n)[1])["tendencia"] == contra:
            k = g.vela(fim - 1) - g.vela(n - 1)
            if k >= 4:
                f.por("demorou", f"A tendência virou contra você no candle {g.vela(n - 1) + 1}, e a operação ficou aberta por mais {k} candles sem stop.", "durante", g.vela(n - 1) + 1, candles=k)
            return


NOME_MOTIVO = {"tendencia": "pela tendência", "rompimento": "pelo rompimento", "suporte": "pelo suporte/resistência", "intuicao": "por intuição"}


def _ver_motivo(f: _Ficha, P: dict, motivos: list[dict] | None, ctx: dict | None, est: dict, v: int) -> None:
    """"Por que entrou?": a resposta dada logo depois da entrada, comparada com o que o gráfico mostrava."""
    perto = [m for m in motivos or [] if isinstance(m, dict) and isinstance(m.get("n"), int) and -1 <= m["n"] - P["i"] <= 4]
    if not perto:
        return
    mt = min(perto, key=lambda m: abs(m["n"] - P["i"]))["m"]
    disse, alta = f"Você disse que entrou {NOME_MOTIVO.get(mt, mt)}", P["direcao"] == "alta"
    if mt == "intuicao":
        return f.por("intuicao", f"{disse}: sem um sinal do gráfico, fica difícil repetir o acerto.", "entrada", v, motivo=mt)
    if ctx is None:
        return f.nota("leitura", f"{disse}, mas havia poucos candles para conferir.")
    e, amp = float(P["entrada"]), ctx["amplitude"]
    if mt == "tendencia":
        ok = ctx["tendencia"] == P["direcao"]
    elif mt == "rompimento":
        linhas = _niveis(est, "rompimento") + _niveis(est, "resistencia" if alta else "suporte")
        ok = (ctx["fech"] > ctx["topo_antes"]) if alta else (ctx["fech"] < ctx["fundo_antes"])
        ok = ok or any((ctx["fech"] > x >= ctx["abre"]) if alta else (ctx["fech"] < x <= ctx["abre"]) for x in linhas)
    else:
        ok = abs(e - (ctx["fundo"] if alta else ctx["topo"])) <= amp
    if ok:
        f.por("motivo_confere", f"{disse}, e o gráfico confirmava.", "entrada", v, motivo=mt)
    else:
        f.por("motivo_nao_confere", f"{disse}, mas o gráfico não mostrava isso.", "entrada", v, motivo=mt)


# ------------------------------------------------------------------------------------------------------------------------------------
# textos dos erros: título, por que é um erro, o que fazer NAQUELA situação (com os números da prova) e o treino para a próxima partida
# ------------------------------------------------------------------------------------------------------------------------------------
def _preco_a(p: dict, k: float) -> str:
    """Preço a `k` candles médios da entrada, do lado do stop."""
    return _p(p["entrada"] + (1 if p["stop"] > p["entrada"] else -1) * k * p["amplitude"])


def _como_sem_stop(p: dict) -> str:
    if not p.get("amplitude"):
        return "Defina o stop junto com a entrada, no ponto onde a sua ideia deixa de fazer sentido."
    dist = 1.5 * p["amplitude"]
    s, lim = _p(p["entrada"] - p["lado"] * dist), dist / p["entrada"] * 100
    if -p["pct"] >= lim + .01:
        return f"Um stop em {s} teria fechado a operação antes, com uma perda menor."
    return f"Um stop em {s} daria espaço ao preço e seguraria a perda se ele virasse."


def _como_afastado(p: dict) -> str:
    if p.get("de") is None:
        return "Stop só se move a favor (para proteger lucro), nunca contra."
    if "limite_pct" in p:
        return f"Com o stop mantido em {_p(p['de'])}, a perda teria sido menor."
    return f"O limite era {_p(p['de'])}. Se o preço chega lá, a ideia falhou: deixe o stop sair."


def _como_tirado(p: dict) -> str:
    if "limite_pct" in p:
        return f"Com o stop mantido em {_p(p['de'])}, a perda teria sido menor."
    return f"Mantenha o stop em {_p(p['de'])} até a operação acabar, ou saia de vez se não acredita mais nela."


TXT = {
    "contra_tendencia": ("Operação contra a tendência", "O movimento principal tende a continuar: contra ele, a operação precisa que o mercado vire logo depois da sua entrada.",
                         lambda p: f"Com a média em {_p(p['media'])} e o preço em {_p(p['fechamento'])}, o lado a favor era o outro. Opere nele ou espere topos e fundos mudarem de direção.",
                         "Na próxima partida, antes de cada entrada, diga para si: a tendência é de alta, de baixa ou de lado? Só entre a favor dela."),
    "colado_barreira": ("Entrada colada numa barreira", "Comprar logo abaixo de uma resistência (ou vender logo acima de um suporte) deixa pouco espaço para o preço andar a seu favor.",
                        lambda p: f"Espere um candle fechar além de {_p(p['nivel'])} ou o preço voltar para o outro lado da faixa antes de entrar.",
                        "Na próxima partida, antes de entrar, procure a barreira mais próxima e só entre se houver espaço até ela."),
    "precipitada": ("Entrada antes da confirmação", "O preço pode tocar a linha e voltar. Até um candle fechar além dela, o rompimento ainda não aconteceu.",
                    lambda p: f"Aguarde o fechamento de um candle além de {_p(p['rompimento'])} antes de considerar uma entrada semelhante.",
                    "Na próxima partida de rompimento, entre só depois que um candle fechar além da linha marcada."),
    "entrada_atrasada": ("Entrada atrasada no rompimento", "Longe do rompimento, o stop precisa ficar mais distante e sobra menos caminho até o alvo.",
                         lambda p: f"O melhor ponto era perto de {_p(p['rompimento'])}. Se passou, espere o preço voltar para perto dessa região.",
                         "Na próxima partida, se o preço já correu depois do rompimento, espere o recuo em vez de ir atrás."),
    "esticado": ("Entrada depois de um movimento esticado", "Depois de muitos candles seguidos na mesma direção, é comum o preço parar ou voltar um pouco.",
                 lambda p: f"Depois de {p['seguidos']} candles seguidos, espere uma pausa ou um recuo e entre na retomada, com stop mais curto.",
                 "Na próxima partida, se houver 5 candles seguidos na mesma cor, espere um recuo antes de entrar."),
    "contra_forca": ("Entrada contra a força do momento", "Comprar no meio de uma queda forte (ou vender no meio de uma subida) é tentar adivinhar o ponto da virada: o movimento pode continuar.",
                     lambda p: "Espere o preço parar: um candle de virada ou um fechamento que volte a andar para o seu lado antes de entrar.",
                     "Na próxima partida, se o preço estiver correndo contra a sua ideia, espere um sinal de virada antes de entrar."),
    "meio_faixa": ("Entrada no meio da faixa", "Sem tendência, o preço tende a ir e voltar entre os extremos: no meio, os dois lados têm a mesma chance e o risco não compensa.",
                   lambda p: f"Numa faixa entre {_p(p['fundo'])} e {_p(p['topo'])}, espere o preço chegar a uma das pontas ou romper uma delas.",
                   "Na próxima partida, com o gráfico de lado, só entre perto das pontas da faixa ou depois do rompimento."),
    "sem_volume": ("Rompimento sem volume", "Rompimento com volume baixo mostra pouca gente participando: é o tipo que mais vira falso rompimento.",
                   lambda p: f"O volume estava em {_f(p['volume_relativo'] * 100, 0)}% da média. Espere um candle de rompimento com volume acima dos anteriores.",
                   "Na próxima partida de rompimento, só entre se o volume estiver acima da média."),
    "sem_stop": ("Operação sem stop", "Sem stop, não existe limite para a perda: um movimento contra pode levar muito mais do que você imagina.",
                 _como_sem_stop,
                 "Na próxima partida, toda operação nasce com stop."),
    "stop_tarde": ("Stop colocado tarde", "Enquanto o stop não está no lugar, um movimento rápido contra você não tem limite.",
                   lambda p: f"Foram {_f(p['segundos'], 0)} segundos sem proteção. Decida o preço do stop antes de clicar e ponha a linha logo em seguida.",
                   "Na próxima partida, ponha o stop nos primeiros segundos de cada operação."),
    "stop_curto": ("Stop curto demais", "Um stop menor que o balanço normal do preço tira você da operação mesmo quando a ideia está certa.",
                   lambda p: f"Pelo tamanho dos candles, um stop perto de {_preco_a(p, 1.5)} daria espaço para o preço respirar.",
                   "Na próxima partida, ligue o ATR e ponha o stop a pelo menos um candle médio da entrada."),
    "stop_longe": ("Stop longe demais", "Um stop muito distante aceita uma perda grande antes de reconhecer que a ideia falhou.",
                   lambda p: f"Pelo tamanho dos candles, um stop entre {_preco_a(p, 1.5)} e {_preco_a(p, 3)} já mostraria que a ideia falhou.",
                   "Na próxima partida, ponha o stop logo depois do suporte ou da resistência que sustenta a sua ideia."),
    "stop_na_frente": ("Stop antes da região", "Se o preço só tocar a região e voltar, você é tirado de uma operação que ainda fazia sentido.",
                       lambda p: f"Com a região em {_p(p['nivel'])}, o stop deveria ficar um pouco depois dela, e não em {_p(p['stop'])}.",
                       "Na próxima partida, ponha o stop do outro lado do suporte ou da resistência, não antes."),
    "rr_baixo": ("Risco maior que o retorno", "Com o alvo mais perto que o stop, você precisa acertar muito mais vezes do que erra para não perder dinheiro.",
                 lambda p: f"Com entrada em {_p(p['entrada'])} e stop em {_p(p['stop'])}, o alvo precisaria estar em {_p(2 * p['entrada'] - p['stop'])} ou além para igualar o risco.",
                 "Na próxima partida, coloque o alvo pelo menos tão longe quanto o stop."),
    "risco_alto": ("Posição grande demais para o stop", "Arriscar uma fatia grande do saldo numa operação só faz duas ou três perdas seguidas acabarem com a partida, mesmo com uma boa estratégia.",
                   lambda p: f"Com esse stop, usar cerca de {_f(RISCO_OK / p['risco'] * 100, 0)}% do tamanho da posição manteria o risco em {_f(RISCO_OK * 100, 0)}% do saldo.",
                   "Na próxima partida, ajuste a quantidade para que cada stop custe no máximo 15% do saldo."),
    "limite": ("Limite de perda atingido", "Chegar ao limite de perda da partida mostra exposição alta demais para o movimento do ativo.",
               lambda p: "Use valores menores por operação e stops mais próximos: perder pouco quando erra mantém você no jogo.",
               "Na próxima partida, use no máximo metade do valor que você usou nesta."),
    "stop_afastado": ("Stop afastado durante a operação", "Afastar o stop é aceitar uma perda maior do que a planejada. É o erro que mais destrói contas.",
                      _como_afastado,
                      "Na próxima partida, não afaste nenhum stop: se quiser mexer, só para perto da entrada ou a favor."),
    "stop_tirado": ("Stop retirado durante a operação", "Tirar o stop com a operação aberta deixa a perda sem limite justamente quando você está exposto.",
                    _como_tirado,
                    "Na próxima partida, não tire o stop de nenhuma operação aberta."),
    "alvo_encurtado": ("Alvo encurtado sem motivo", "Trazer o alvo para perto sem um sinal do gráfico corta o ganho que o seu próprio plano previa.",
                       lambda p: f"Sem sinal contrário, mantenha o alvo em {_p(p['de'])} e proteja o lucro movendo o stop a favor.",
                       "Na próxima partida, só mexa no alvo se o gráfico mostrar um sinal contra você."),
    "saida_antecipada": ("Saída antes do alvo", "Sair antes do plano, sem um sinal do gráfico, deixa o seu ganho médio menor que a sua perda média.",
                         lambda p: f"Com {_f(p['caminho'] * 100, 0)}% do caminho andado e sem sinal contrário, era melhor mover o stop a favor e deixar o alvo em {_p(p['alvo'])} trabalhar.",
                         "Na próxima partida, só encerre antes do alvo se algo do gráfico invalidar a sua estratégia."),
    "corte_sem_sinal": ("Saída no prejuízo antes do stop", "Sair antes do stop sem um sinal do gráfico troca o plano pelo susto do momento.",
                        lambda p: f"O stop em {_p(p['stop'])} já limitava a perda. Saia antes dele só se o gráfico mostrar que a ideia falhou.",
                        "Na próxima partida, deixe o stop decidir a saída, a menos que o gráfico mostre um sinal contra você."),
    "aumentou_perdendo": ("Posição aumentada no prejuízo", "Aumentar uma operação que está perdendo faz o mesmo erro custar mais caro.",
                          lambda p: f"Em {_p(p['preco'])} a operação já estava contra você. Só aumente quando o preço andar a favor de {_p(p['entrada'])}.",
                          "Na próxima partida, não aumente nenhuma posição que esteja no prejuízo."),
    "demorou": ("Tempo demais numa operação perdedora", "Quando a tendência vira contra a posição, o motivo da entrada deixa de existir.",
                lambda p: f"Foram {p['candles']} candles depois da virada. Ao ver topos e fundos mudarem de direção, encerre ou tenha um stop que faça isso por você.",
                "Na próxima partida, saia quando a tendência virar contra a sua posição."),
    "contra_plano": ("Operação contra a própria estratégia", "Mudar de direção no meio do jogo sem um motivo no gráfico transforma a estratégia em palpite.",
                     lambda p: "Se o mercado mudou, anote para si o motivo antes de operar ao contrário. Sem motivo claro, siga o plano ou fique de fora.",
                     "Na próxima partida, opere só na direção da estratégia que você escolheu."),
    "direcao_errada": ("Tendência lida ao contrário", "A estratégia inteira parte da direção: se ela está trocada, as entradas nascem contra o movimento.",
                       lambda p: f"O preço em {_p(p['fechamento'])} e a média em {_p(p['media'])} mostravam o lado do movimento. Confira também se topos e fundos sobem ou descem.",
                       "Na próxima partida, compare os dois últimos topos e fundos antes de escolher a direção."),
    "falso_rompimento": ("Entrada num falso rompimento", "Quando o preço passa de um nível e volta para dentro, quem entrou no rompimento fica preso do lado errado.",
                         lambda p: f"Com o preço de volta para dentro de {_p(p['nivel'])}, o certo era esperar um novo fechamento além desse nível.",
                         "Na próxima partida, confira se o último candle continua do lado de fora do nível antes de entrar."),
    "padrao_contra": ("Padrão de candle contra a operação", "O padrão mostrava força do lado oposto ao da sua entrada, bem na hora da decisão.",
                      lambda p: "Espere o preço passar do extremo desse padrão antes de entrar: aí ele deixa de valer.",
                      "Na próxima partida, olhe os dois últimos candles antes de clicar e procure um padrão contra você."),
    "ifr_extremo": ("Entrada com o RSI no extremo", "RSI acima de 70 (ou abaixo de 30) mostra que o preço andou rápido demais para um lado: é comum ele parar ou voltar logo depois.",
                    lambda p: f"Com o RSI em {_f(p['rsi'], 0)}, espere ele voltar para perto de 50 numa pausa e entre na retomada.",
                    "Na próxima partida, não compre com o RSI acima de 70 nem venda com ele abaixo de 30."),
    "fora_banda": ("Entrada fora das Bandas de Bollinger", "As bandas marcam a faixa normal do preço. Fora delas o preço está esticado e tende a voltar para dentro.",
                   lambda p: f"Espere o preço voltar para dentro da banda em {_p(p['banda'])} antes de entrar.",
                   "Na próxima partida, só entre com o preço dentro das bandas."),
    "macd_contra": ("MACD contra a operação", "Quando o MACD está do lado oposto da linha de sinal e se afastando, a força do preço está contra você.",
                    lambda p: "Espere as barras do MACD virarem a favor da sua direção antes de entrar.",
                    "Na próxima partida, só entre quando as barras do MACD estiverem a favor da sua direção."),
    "motivo_nao_confere": ("O motivo não bateu com o gráfico", "Entrar por um sinal que ainda não apareceu (ou que já tinha passado) é operar pela expectativa, não pelo que o preço mostra.",
                           lambda p: "Antes de clicar, aponte no gráfico o sinal que você está usando. Se não conseguir apontar, espere.",
                           "Na próxima partida, só entre quando conseguir apontar no gráfico o motivo da entrada."),
    "intuicao": ("Entrada por intuição", "Intuição não dá para medir nem repetir: quando acerta, você não sabe o porquê; quando erra, também não.",
                 lambda p: "Escolha um gatilho simples (tendência, rompimento ou suporte) e use só ele por algumas partidas.",
                 "Na próxima partida, entre só com um motivo que dê para ver no gráfico."),
}
BOM = {"stop_respeitado": "Stop definido e respeitado", "rompimento_confirmado": "Esperou a confirmação do rompimento", "recuo": "Entrou no recuo, não no extremo", "a_favor_tendencia": "Operou a favor da tendência",
       "perto_apoio": "Entrou numa região importante", "alvo_atingido": "Saiu no alvo planejado", "rr_bom": "Planejou um ganho maior que o risco", "stop_protegido": "Protegeu o lucro com o stop",
       "saida_justificada": "Saiu com motivo no gráfico", "corte_justificado": "Cortou a perda na hora certa", "stop_atras": "Stop bem posicionado", "direcao_certa": "Leu bem a tendência",
       "padrao_a_favor": "Entrou com um padrão a favor", "motivo_confere": "O motivo batia com o gráfico", "com_volume": "Rompimento com volume", "macd_a_favor": "MACD a favor da entrada",
       "risco_ok": "Tamanho da posição sob controle", "stop_medida": "Stop na distância certa", "seguiu_plano": "Seguiu a própria estratégia"}   # em ordem de importância
_ORDEM_ERRO = ["stop_tirado", "stop_afastado", "sem_stop", "risco_alto", "limite", "aumentou_perdendo", "contra_plano", "precipitada", "falso_rompimento", "contra_tendencia"]
LICAO = {"risco": "Stop é o cinto de segurança do trade: você define antes onde vai sair se errar. Assim, um erro nunca vira um desastre.",
         "execucao": "Plano é: onde entro, onde saio se errar (stop) e onde saio se acertar (alvo). Seguir o plano vale mais que adivinhar.",
         "entrada": "Escolha uma ideia (subir ou cair), espere o sinal e só então entre. Trocar de ideia no meio costuma sair caro.",
         "leitura": "Primeiro a tendência, depois a região, por último o sinal. Quando os três apontam para o mesmo lado, a entrada tem fundamento.",
         "ok": "Você seguiu o seu plano. Repetir esse processo é o que faz alguém ganhar com o tempo."}
EVOLUIR = {"leitura": "Treine reconhecer a tendência: compare os últimos topos e fundos antes de escolher o lado.",
           "entrada": "Treine esperar: um candle fechado confirmando vale mais que chegar primeiro.",
           "risco": "Treine o risco: decida o stop antes, e depois o tamanho da posição.",
           "execucao": "Treine seguir o plano: depois de entrar, só o gráfico pode mudar o stop, o alvo ou a saída."}
_NOME = {d: n for d, _, n in DIMS}
# outras formas de dizer o mesmo, para quem joga muito não ler sempre a mesma frase
PORQUE_2 = {
    "contra_tendencia": "Contra a tendência você rema contra a corrente: até uma entrada bem feita tem menos espaço para dar certo.",
    "colado_barreira": "Perto de uma barreira o preço costuma travar ou voltar: você corre o risco inteiro para buscar um ganho pequeno.",
    "precipitada": "Muitos toques na linha não viram rompimento. Quem entra antes do fechamento paga por um sinal que ainda não existe.",
    "entrada_atrasada": "Quem chega tarde entra quando os primeiros já estão saindo com lucro, e qualquer recuo pesa mais.",
    "esticado": "Um preço que correu sem parar precisa respirar: entrar no fim da corrida é pegar justo a hora da pausa.",
    "contra_forca": "Uma corrida forte raramente para no primeiro candle. Sem sinal de virada, o mais provável é entrar cedo demais.",
    "meio_faixa": "No meio da faixa não há nada segurando o preço: ele pode ir para qualquer lado sem avisar.",
    "sem_volume": "O volume é a força por trás do movimento. Sem ele, o preço passa da linha e costuma voltar.",
    "sem_stop": "Sem stop, quem decide o tamanho da perda é o mercado, e não você.",
    "stop_tarde": "Os primeiros segundos também contam: um candle forte pode vir antes de você se proteger.",
    "stop_curto": "Colado na entrada, o stop é acionado pelo vaivém comum do preço, e não por um erro da sua ideia.",
    "stop_longe": "Quanto mais longe o stop, mais cada erro custa e mais acertos você precisa para recuperar.",
    "stop_na_frente": "A região é a sua proteção: com o stop antes dela, você sai justo onde o preço costuma reagir.",
    "rr_baixo": "Quando a perda possível é maior que o ganho, um erro apaga mais do que um acerto constrói.",
    "risco_alto": "Com uma posição tão grande, um único stop já muda a partida inteira.",
    "limite": "Depois do limite não dá mais para entrar, mesmo que apareça uma boa chance.",
    "stop_afastado": "O stop foi decidido com calma. Mudar com o preço contra você é trocar o plano pela esperança.",
    "stop_tirado": "O stop existe para a hora ruim. Tirar nessa hora é soltar o cinto no meio da curva.",
    "alvo_encurtado": "Encurtar o alvo por medo muda a conta que fazia a operação valer o risco.",
    "saida_antecipada": "Se os ganhos saem cedo e as perdas vão até o stop, a conta não fecha, mesmo acertando mais do que errando.",
    "corte_sem_sinal": "O stop já marcava onde a ideia deixaria de valer. Antes dele, o preço ainda podia estar só balançando.",
    "aumentou_perdendo": "Com mais quantidade, cada passo do preço contra você passa a pesar mais do que no começo.",
    "demorou": "Segurar na esperança de voltar ao preço de entrada é a forma mais comum de uma perda pequena crescer.",
    "contra_plano": "A estratégia serve para decidir antes da pressão. Operar ao contrário dela joga fora esse cuidado.",
    "direcao_errada": "Com a direção trocada, até uma boa entrada trabalha contra você.",
    "falso_rompimento": "O preço testou o nível e não ficou lá fora: a força que faria o movimento seguir não apareceu.",
    "padrao_contra": "Quem olhava os últimos candles via o outro lado ganhando força justo quando você entrou.",
    "ifr_extremo": "Com o RSI no extremo, boa parte do movimento já aconteceu: sobra menos espaço e mais chance de pausa.",
    "fora_banda": "Entrar fora das bandas é entrar longe do preço médio, onde um recuo é mais provável.",
    "macd_contra": "O MACD mostrava o embalo do preço indo para o outro lado, e ainda aumentando.",
    "motivo_nao_confere": "Quando o motivo não está no gráfico, você não sabe a hora de entrar nem a hora de sair.",
    "intuicao": "Sem um motivo claro, não dá para saber quando a ideia deixou de valer, e a saída vira outro palpite.",
}
LICAO_2 = {
    "risco": ("Antes de pensar em quanto pode ganhar, decida quanto aceita perder. Essa ordem muda tudo.",
              "Perder pouco quando erra vale tanto quanto ganhar bem quando acerta. É o stop que cuida da primeira parte."),
    "execucao": ("A decisão mais difícil não é entrar: é não mexer no plano quando o preço balança.",
                 "Com a operação aberta, a emoção fala mais alto. Por isso o plano é feito antes."),
    "entrada": ("Você não precisa pegar todo movimento. Esperar o ponto certo também é operar.",
                "Uma boa entrada tem três respostas prontas: por que aqui, onde saio se errar e onde saio se acertar."),
    "leitura": ("O gráfico conta uma história: topos e fundos subindo, descendo ou de lado. Leia essa história antes de clicar.",
                "Um sinal sozinho engana. Dois ou três sinais na mesma direção valem muito mais."),
    "ok": ("Boa decisão é a que você consegue explicar depois, com lucro ou sem. Esta você consegue.",
           "Processo bom não acerta sempre, mas erra pequeno. Continue assim."),
}


def _varia(semente: int, sal: str, *frases: str) -> str:
    return frases[zlib.crc32(f"{semente}:{sal}".encode()) % len(frases)]


# ------------------------------------------------------------------------------------------------------------------------------------
# avaliação
# ------------------------------------------------------------------------------------------------------------------------------------
def _clamp(v: float) -> int:
    return int(round(max(0, min(100, v))))


def _notas_da_ficha(fatos: list[dict]) -> dict:
    """Dimensão → nota, ou None quando não há fato que permita concluir."""
    out = {}
    for d, _, _ in DIMS:
        ps = [x["peso"] for x in fatos if x["dim"] == d and x["peso"]]
        out[d] = _clamp(BASE + sum(ps)) if ps else None
    return out


def _qualidade(notas: dict, graves: bool, fundamento: bool) -> str | None:
    """boa, regular ou ruim. Olha só a decisão: o resultado em dinheiro não entra nesta conta. `fundamento`: havia algo no gráfico a favor da entrada?
    Sem isso a operação não passa de regular, por melhor que tenha sido o stop (senão um clique ao acaso com stop viraria boa decisão)."""
    vals = [v for v in notas.values() if v is not None]
    if len(vals) < 2:
        return "ruim" if graves else None
    m = sum(vals) / len(vals)
    if graves or m < 45:
        return "ruim"
    return "boa" if fundamento and m >= 68 and min(vals) >= 45 else "regular"


_VEREDITO = {
    ("boa", "lucro"): "Boa operação com lucro: a decisão tinha fundamento e o resultado veio.",
    ("boa", "prejuizo"): "Boa operação com prejuízo: a decisão tinha fundamento, e perder faz parte.",
    ("boa", "zero"): "Boa operação, sem ganho nem perda: a decisão tinha fundamento.",
    ("regular", "lucro"): "Operação regular com lucro: teve acertos e falhas.",
    ("regular", "prejuizo"): "Operação regular com prejuízo: teve acertos e falhas.",
    ("regular", "zero"): "Operação regular, sem ganho nem perda: teve acertos e falhas.",
    ("ruim", "lucro"): "Operação tecnicamente ruim com lucro: o resultado veio apesar da decisão.",
    ("ruim", "prejuizo"): "Operação tecnicamente ruim com prejuízo: veja os erros abaixo.",
    ("ruim", "zero"): "Operação tecnicamente ruim, sem ganho nem perda: veja os erros abaixo.",
}
# o fecho da fala. Numa derrota com falhas não há fecho: o cartão do erro, logo abaixo, já diz o que corrigir
_GERAL = {
    ("boa", "lucro"): "Lucro com boa execução: suas decisões tinham fundamento. É assim que o resultado se repete.",
    ("boa", "prejuizo"): "Prejuízo com boa execução: suas decisões tinham fundamento e a perda ficou controlada. Isso faz parte do jogo.",
    ("boa", "zero"): "Resultado zerado com boa execução: suas decisões tinham fundamento.",
    ("regular", "lucro"): "Lucro com execução regular: houve boas decisões, mas também falhas que podem custar caro na próxima.",
    ("regular", "zero"): "Resultado zerado com execução regular: houve boas decisões e algumas falhas.",
    ("ruim", "lucro"): "Você lucrou, mas a execução teve falhas. Ganhar desta vez não quer dizer que a decisão foi boa.",
    ("ruim", "zero"): "Resultado zerado com falhas de execução: corrigir os pontos abaixo é o caminho mais rápido para melhorar.",
}


_GERAL_2 = {
    ("boa", "lucro"): ("Decisões bem fundamentadas, e o resultado acompanhou. Guarde este processo.", "Você tinha motivo para entrar e cuidou do risco. O lucro foi consequência."),
    ("boa", "prejuizo"): ("Você fez a sua parte e o mercado foi para o outro lado. A perda veio dentro do que uma boa decisão aceita.", "O resultado foi negativo, mas a decisão foi boa. Não mude o que está certo por causa de uma partida."),
    ("boa", "zero"): ("Você decidiu bem e o preço não ajudou nem atrapalhou.", "Sem ganho nem perda, mas com decisões que valem repetir."),
    ("regular", "lucro"): ("O lucro veio, mas parte do caminho foi arriscada. Veja o que ajustar.", "Você acertou em pontos importantes e deixou brechas em outros. Desta vez não custou caro."),
    ("regular", "zero"): ("Empate com você mesmo: uma parte certa, outra a corrigir.", "Nada ganho, nada perdido, e alguns pontos para ajustar."),
    ("ruim", "lucro"): ("O dinheiro veio, o processo não. Repetir estas decisões tende a dar errado.", "Lucro com sorte também conta no placar, mas não ensina. Veja o que corrigir."),
    ("ruim", "zero"): ("Você saiu ileso, mas as decisões foram arriscadas. Veja o que corrigir.", "O zero a zero escondeu alguns erros. Vale olhar com calma."),
}


def _res(v: float | None) -> str:
    return "zero" if not v else ("lucro" if v > 0 else "prejuizo")


def _cenario(ctx: dict | None) -> list[str]:
    """O mercado na hora da entrada, em frases curtas."""
    if not ctx:
        return []
    t, out = ctx["tendencia"], []
    out.append(f"Tendência de {t}" if t != "lateral" else ("Preço consolidado numa faixa" if ctx["consolidado"] else "Sem tendência clara"))
    if ctx["volatilidade"] in ("alta", "baixa"):
        out.append(f"Volatilidade {ctx['volatilidade']}")
    c = ctx["correcao"]
    if c is not None:
        out.append("Em impulso" if c < .2 else ("Em correção" if c <= .62 else "Correção profunda"))
    if ctx["ind"]["rsi"] is not None:
        out.append(f"RSI {_f(ctx['ind']['rsi'], 0)}")
    return out


def _mini(P: dict, g: M.Grafico, ctx: dict | None) -> dict:
    """O gráfico como estava na tela na hora da decisão, com o plano. Nenhum candle posterior entra."""
    return {"velas": [[round(float(v[k]), 4) for k in "ohlc"] for v in g.vista(P["dec"])[0][-30:]], "entrada": round(P["entrada"], 4), "direcao": P["direcao"],
            "stop": P["stop_ini"], "alvo": P["alvo_ini"], "media": round(ctx["media"], 4) if ctx else None}


def _texto_depois(x: dict | None, P: dict) -> str | None:
    if not x:
        return None
    if x["chegou_alvo"] and P["saidas"][-1]["motivo"] != "alvo":
        return f"Depois da sua saída, o preço chegou ao alvo em {_p(x['alvo'])}. Isso não muda a nota: na hora não dava para saber."
    return f"Depois da sua saída, o preço foi até {_p(x['melhor'])} a favor e {_p(x['pior'])} contra. Isso não muda a nota."


def analisar_operacao(P: dict, g: M.Grafico, est: dict, cap: float | None, motivos: list[dict] | None = None) -> dict:
    med, f = M.medidas(P, g, cap), _Ficha(P["n"])
    ctx = _ver_entrada(f, P, med, g, est)
    _ver_risco(f, P, med, g, ctx, est)
    _ver_execucao(f, P, med, g, est)
    _ver_motivo(f, P, motivos, ctx, est, med["vela_entrada"])
    notas = _notas_da_ficha(f.fatos)
    q, r = _qualidade(notas, any(x["grave"] for x in f.fatos), any(x["dim"] in ("entrada", "leitura") and x["peso"] > 0 for x in f.fatos)), _res(med["pnl"] if med["pnl"] is not None else med["pct"])
    return {"n": P["n"], "trades": P["trades"], "med": med, "cenario": _cenario(ctx), "fatos": f.fatos, "notas": notas, "qualidade": q, "resultado": r,
            "veredito": _VEREDITO[(q, r)] if q else "Os dados desta operação não permitem avaliar a qualidade da decisão.", "mini": _mini(P, g, ctx), "depois": _texto_depois(M.depois(P, g), P),
            "amp_pct": ctx["amplitude"] / float(P["entrada"]) * 100 if ctx else None}


_SAIDA = {"stop": "o stop fechou a operação em {}", "stop_movel": "o stop móvel fechou a operação em {}", "alvo": "a operação saiu no alvo em {}", "fim": "ficou até o fim da partida, em {}"}


def _sinal(v: float) -> str:
    return f"{'+' if v > 0 else '−' if v < 0 else ''}{_f(abs(v))}%"


def _peso(o: dict) -> float:
    """Quanto a operação pesou no resultado, em % do dinheiro da partida (sem ele, regras antigas, a % do preço)."""
    return o["med"]["peso_pct"] if o["med"]["peso_pct"] is not None else o["med"]["pct"]


def _central(ops: list[dict], total: float) -> dict:
    """A operação que explica o resultado: na derrota, a que mais perdeu; na vitória, a que mais rendeu; no zero a zero, a que mais mexeu."""
    return min(ops, key=lambda o: ((_peso(o) if total < 0 else -_peso(o) if total > 0 else -abs(_peso(o))), o["n"]))


def _historia(ops: list[dict], total: float) -> list[str]:
    """O resultado da partida e a operação que o explica: quando entrou, como saiu e o que o preço fez. Uma frase por linha (o app traduz linha a linha).
    A única % é a da tela do resultado: a variação do preço ao lado dela só confundia."""
    o = _central(ops, total)
    m, ganhos, perdas = o["med"], sum(_peso(x) > 0 for x in ops), sum(_peso(x) < 0 for x in ops)
    if len(ops) == 1:
        out = [f"Você fez uma operação e terminou com {_sinal(total)}."]
    else:
        out = [f"Você terminou com {_sinal(total)} em {len(ops)} operações: {ganhos} com ganho e {perdas} com perda."]
        out.append(f"A que mais tirou foi a operação {o['n']}, com {_sinal(_peso(o))}." if _peso(o) < 0 else
                   f"A que mais rendeu foi a operação {o['n']}, com {_sinal(_peso(o))}." if _peso(o) > 0 else f"Veja a operação {o['n']}.")
    verbo, saida, t = "comprou" if m["direcao"] == "alta" else "vendeu", _SAIDA.get(m["motivo"], "saiu em {}").format(_p(m["saida"])), m["s_entrada"]
    if t is not None and t < 5:
        out.append(f"Logo no começo da partida, você {verbo} a {_p(m['entrada'])} e {saida}.")
    elif t is not None:
        out.append(f"Aos {int(t) // 60}:{int(t) % 60:02d} de partida, você {verbo} a {_p(m['entrada'])} e {saida}.")
    else:
        out.append(f"No candle {m['vela_entrada']}, você {verbo} a {_p(m['entrada'])} e {saida}.")
    pct, fav, con = m["pct"], m["favor_pct"], m["contra_pct"]
    vale = max(o["amp_pct"] if o["amp_pct"] is not None else abs(pct) / 2, .05)             # menos que um candle médio é só balanço
    if abs(pct) < .005:
        out.append("O preço terminou no mesmo lugar da sua entrada.")
    elif pct < 0:
        out.append("O preço chegou a ir a seu favor, mas virou antes de você sair." if fav >= vale else "O preço foi contra você desde a entrada.")
    elif fav - pct >= vale and fav >= 2 * pct:
        out.append("O preço foi bem a seu favor, mas você saiu com menos da metade desse ganho.")
    elif con >= vale:
        out.append("O preço chegou a ficar contra você, mas virou a seu favor.")
    else:
        out.append("O preço foi a seu favor desde a entrada.")
    return out


def _vazio(texto: str, tag: str, licao: str, desafio: str) -> dict:
    return {"v": 2, "suficiente": False, "tags": [tag], "av": [], "quadrante": None, "qualidade": None, "diagnostico": texto, "atencao": None, "acerto": None, "erro": None,
            "evolucao": None, "ops": [], "licao": licao, "desafio": desafio}


def diagnosticar(trades: list[dict], rep: list[dict], est: dict | None, res: dict | None = None, ant: list[dict] | None = None, motivos: list[dict] | None = None,
                 fonte: dict | None = None, placar: dict | None = None) -> dict:
    """`rep` e `ant`: candles do replay e os mostrados antes dele. `fonte`: {passos, grupo, acoes, ref, cap, taxa, passo, seg} do motor da partida; com ela a
    linha do tempo é refeita passo a passo. Sem ela (regras antigas) valem só os dados guardados em cada trade.
    `placar`: {pct, ops: {nº da operação: %}}, a % do resultado e quanto cada operação pesou nela; sem ele, sai do dinheiro de cada operação."""
    est, res, ant = est or {}, res or {}, list(ant or [])
    if not trades:
        return _vazio("Nenhuma operação foi executada nesta partida, então não há decisões de entrada e saída para analisar.", "sem_operacao",
                      "Ficar de fora também é uma decisão válida quando o gráfico não mostra o seu sinal. Mas, para treinar, procure ao menos uma entrada que siga a sua estratégia.",
                      "Na próxima partida, faça pelo menos uma operação com stop e alvo definidos.")
    cap = (res.get("fin") or {}).get("aposta")
    if fonte:
        pos, refeitos = M.linha_do_tempo(fonte["passos"], fonte["acoes"], fonte["ref"], fonte["cap"], fonte["taxa"], fonte["passo"])
        cap, g = fonte["cap"], M.Grafico(ant, fonte["passos"], fonte.get("grupo"), fonte.get("seg"))
        if not M.confere(trades, refeitos):
            return _vazio("O registro desta partida não bate com as operações dela. Prefiro não avaliar a arriscar uma conclusão errada.", "sem_dados", LICAO["execucao"],
                          "Na próxima partida, entre com stop e alvo definidos para o Mentor conseguir avaliar a execução.")
    else:
        pos, g = M.de_trades(trades), M.Grafico(ant, rep)
    ops = [analisar_operacao(P, g, est, cap, motivos) for P in pos]
    if not ops:
        return _vazio("Esta partida não tem dados suficientes para um diagnóstico confiável.", "sem_dados", LICAO["execucao"],
                      "Na próxima partida, entre com stop e alvo definidos para o Mentor conseguir avaliar a execução.")
    for o in ops:
        o["med"]["peso_pct"] = (round(sum(placar["ops"].get(n, 0.0) for n in o["trades"]), 2) if placar else round(o["med"]["pnl"] / cap * 100, 2) if cap and o["med"]["pnl"] is not None else None)
    total = placar["pct"] if placar else sum(_peso(o) for o in ops)
    if len(ops) == 1:
        ops[0]["med"]["peso_pct"] = round(total, 2)                              # uma operação só: ela é o resultado
    fatos = [x for o in ops for x in o["fatos"]]
    if res.get("limite_atingido"):
        f = _Ficha(ops[-1]["n"])
        f.por("limite", "Você atingiu o limite de perda da partida e as novas entradas foram bloqueadas.", "saida", ops[-1]["med"]["vela_saida"])
        fatos += f.fatos
    notas, por_dim = _notas_da_partida(ops, fatos, total)
    quais = [o["qualidade"] for o in ops if o["qualidade"]]
    ruins, vals = quais.count("ruim"), [v for v in por_dim.values() if v is not None]
    media = sum(vals) / len(vals) if vals else 0
    if res.get("limite_atingido") or (quais and ruins * 2 >= len(quais)):
        q = "ruim"
    elif quais:
        q = "boa" if not ruins and media >= 68 and quais.count("boa") * 2 >= len(quais) else "regular"
    else:
        q = None
    if q == "boa" and total <= PERDA_ALTA:
        q = "regular"
    r = _res(round(total, 2))
    sem = zlib.crc32(f"{pos[0]['i']}:{pos[0]['direcao']}:{pos[0]['entrada']:.6f}".encode())      # a primeira entrada escolhe as palavras: nada do futuro entra
    falas = _historia(ops, total)
    if not q:
        falas.append("Os dados desta partida não permitem avaliar a qualidade das suas decisões.")
    elif (q, r) in _GERAL:
        falas.append(_varia(sem, "geral", _GERAL[(q, r)], *_GERAL_2[(q, r)]))
    # o erro sai da operação que mais tirou (a mesma da fala na derrota); se ela foi bem montada, da próxima que perdeu. Sem perdas com erro, vale o mais grave
    erro = next((e for o in sorted((o for o in ops if _peso(o) < 0), key=lambda o: (_peso(o), o["n"])) if (e := _principal([x for x in fatos if x["op"] == o["n"] or x["id"] == "limite"], False, sem))), None) or _principal(fatos, False, sem)
    if erro and len(ops) > 1 and erro["op"] != _central(ops, total)["n"]:
        falas.append(f"O erro principal foi em outra operação: a {erro['op']}.")
    frase = "\n".join(falas)
    acerto = _acerto(fatos, ops, erro)
    evo = _evolucao(por_dim, erro)
    tema = REGRAS[erro["id"]][0] if erro else "ok"
    desafio = TXT[erro["id"]][3] if erro else "Na próxima partida, repita o processo: entrada com stop e alvo, sem afastar o stop."
    return {"v": 2, "suficiente": True, "qualidade": q, "quadrante": f"{r}_{q}" if q else None, "diagnostico": frase, "notas": notas, "acerto": acerto, "erro": erro, "evolucao": evo,
            "atencao": {k: erro[k] for k in ("id", "titulo", "o_que", "porque", "como")} if erro else None,
            "licao": _varia(sem, "licao", LICAO[tema], *LICAO_2[tema]), "area": "risco" if tema in ("risco", "execucao") else "tecnica", "desafio": desafio, "ops": [_op_da_tela(o) for o in ops],
            "tags": sorted({x["id"] for x in fatos if x["peso"] < 0} | ({"boa_execucao"} if q == "boa" else set())), "av": [d for d, v in por_dim.items() if v is not None],
            "fora": _fora(rep, ant, trades), "tipo": est.get("tipo")}


_SEM_BASE = {"leitura": "Não havia tendência, padrão de candle nem sinal de indicador para avaliar a sua leitura.", "entrada": "Os dados desta entrada não permitem concluir nada.",
             "risco": "Os dados desta operação não permitem medir o risco.", "execucao": "Os dados desta operação não permitem avaliar a execução."}


def _op_da_tela(o: dict) -> dict:
    """A operação como vai para o app: medidas, veredito e os fatos por dimensão (cada um com o candle da prova)."""
    dims = []
    for d, _, nome in DIMS:
        fs = sorted((x for x in o["fatos"] if x["dim"] == d), key=lambda x: (x["peso"] == 0, x["peso"]))
        dims.append({"id": d, "nome": nome, "nota": o["notas"][d],
                     "fatos": [{"id": x["id"], "s": "+" if x["peso"] > 0 else ("-" if x["peso"] < 0 else "i"), "texto": x["texto"], "vela": x["vela"], "quando": x["quando"], "prova": x["prova"]} for x in fs]
                     or [{"id": "info", "s": "i", "texto": _SEM_BASE[d], "vela": None, "quando": None, "prova": {}}]})
    return {k: o[k] for k in ("n", "trades", "med", "cenario", "qualidade", "resultado", "veredito", "mini", "depois")} | {"dims": dims}


def _notas_da_partida(ops: list[dict], fatos: list[dict], total: float) -> tuple[list[dict], dict]:
    """As notas da partida: a média das operações, corrigida pelo que aconteceu. Leitura: metade é quantas operações deram certo.
    Risco: cada 1% perdido na partida tira 8 pontos do máximo possível."""
    out, por_dim = [], {}
    for d, chave, nome in DIMS:
        vals = [o["notas"][d] for o in ops if o["notas"][d] is not None]
        v = _clamp(sum(vals) / len(vals)) if vals else None
        if d == "risco" and v is not None and any(x["id"] == "limite" for x in fatos):
            v = _clamp(v + REGRAS["limite"][1])
        if d == "leitura" and v is not None:
            v = _clamp((v + 100 * sum(_peso(o) > 0 for o in ops) / len(ops)) / 2)
        if d == "risco" and v is not None and total < 0:
            v = min(v, _clamp(100 + 8 * total))
        por_dim[d] = v
        out.append({"id": chave, "nome": nome, "valor": v})
    return out, por_dim


def _principal(fatos: list[dict], bom: bool, sem: int = 0) -> dict | None:
    """O acerto ou o erro de mais peso. Empate: a ordem fixa das listas, e depois a primeira operação."""
    fs = [x for x in fatos if (x["peso"] > 0 if bom else x["peso"] < 0)]
    if not fs:
        return None
    if bom:
        ordem = list(BOM)
        x = min(fs, key=lambda x: (ordem.index(x["id"]), x["op"]))
        return {"id": x["id"], "op": x["op"], "titulo": BOM[x["id"]], "texto": x["texto"], "vela": x["vela"]}
    x = min(fs, key=lambda x: (not x["grave"], _ORDEM_ERRO.index(x["id"]) if x["id"] in _ORDEM_ERRO else 99, x["peso"], x["op"], x["id"]))
    t, porque, como, _ = TXT[x["id"]]
    return {"id": x["id"], "op": x["op"], "titulo": t, "o_que": x["texto"], "porque": _varia(sem, "porque", porque, PORQUE_2[x["id"]]), "como": como(x["prova"]), "vela": x["vela"]}


def _acerto(fatos: list[dict], ops: list[dict], erro: dict | None) -> dict | None:
    """O principal acerto, da operação que mais rendeu para a que menos rendeu. Nunca do mesmo assunto do erro: "stop respeitado" ao lado de
    "operação sem stop", de operações diferentes, parece contradição."""
    def assunto(fid: str) -> str:
        return "stop" if "stop" in fid else REGRAS[fid][0]
    livres = [x for x in fatos if x["peso"] > 0 and (not erro or assunto(x["id"]) != assunto(erro["id"]))]
    for o in sorted(ops, key=lambda o: (-_peso(o), o["n"])):
        a = _principal([x for x in livres if x["op"] == o["n"]], True)
        if a:
            return a
    return None


def _evolucao(por_dim: dict, erro: dict | None) -> dict | None:
    """O aspecto que mais precisa de treino: o do principal erro; sem erro, a menor nota entre as que deram para avaliar."""
    vals = {d: v for d, v in por_dim.items() if v is not None}
    if not vals:
        return None
    d = REGRAS[erro["id"]][0] if erro and REGRAS[erro["id"]][0] in vals else min(vals, key=lambda k: vals[k])
    if not erro and vals[d] >= 75:
        return {"dim": None, "titulo": "Manter o padrão", "nota": vals[d], "texto": "Nenhuma área ficou fraca nesta partida. O próximo passo é repetir o mesmo processo."}
    return {"dim": d, "titulo": _NOME[d], "nota": vals[d], "texto": EVOLUIR[d]}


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
        ctx = M.contexto(ant + rep[:k])
        if not ctx or ctx["tendencia"] == "lateral" or ctx["vol_rel"] is None:
            continue
        v = rep[k]
        vols = [float(x.get("v") or 0) for x in (ant + rep[:k])[-19:]]
        m = sum(vols) / len(vols) if vols else 0
        if m <= 0 or float(v.get("v") or 0) < 1.5 * m:
            continue
        if ctx["tendencia"] == "alta" and v["c"] > ctx["topo"]:
            return {"vela": k + 1, "texto": f"No candle {k + 1}, o preço rompeu o topo recente ({_p(ctx['topo'])}) com volume forte, a favor da tendência de alta, e você estava de fora. Não era garantia, mas era um sinal a observar."}
        if ctx["tendencia"] == "baixa" and v["c"] < ctx["fundo"]:
            return {"vela": k + 1, "texto": f"No candle {k + 1}, o preço perdeu o fundo recente ({_p(ctx['fundo'])}) com volume forte, a favor da tendência de baixa, e você estava de fora. Não era garantia, mas era um sinal a observar."}
    return None


# ------------------------------------------------------------------------------------------------------------------------------------
# memória de comportamento (várias partidas)
# ------------------------------------------------------------------------------------------------------------------------------------
HIST_MAX = 30
_NOME_HABITO = {"saida_antecipada": "encerrar operações antes do alvo planejado", "stop_afastado": "afastar o stop durante a operação", "stop_tirado": "tirar o stop com a operação aberta",
                "sem_stop": "operar sem stop", "stop_tarde": "demorar para pôr o stop", "stop_curto": "usar stops curtos demais", "stop_longe": "usar stops longe demais", "stop_na_frente": "pôr o stop antes da região",
                "precipitada": "entrar antes da confirmação", "contra_forca": "entrar contra a força do momento", "entrada_atrasada": "entrar atrasado nos rompimentos", "contra_plano": "operar contra a própria estratégia", "rr_baixo": "arriscar mais do que busca ganhar",
                "limite": "chegar ao limite de perda", "contra_tendencia": "operar contra a tendência", "direcao_errada": "ler a tendência ao contrário", "falso_rompimento": "entrar em falsos rompimentos",
                "colado_barreira": "entrar colado em suporte ou resistência", "meio_faixa": "entrar no meio da faixa", "sem_volume": "entrar em rompimento sem volume", "esticado": "entrar depois de movimentos esticados",
                "risco_alto": "arriscar uma fatia grande do saldo numa operação", "aumentou_perdendo": "aumentar posições no prejuízo", "alvo_encurtado": "encurtar o alvo sem motivo", "corte_sem_sinal": "sair no prejuízo antes do stop",
                "demorou": "segurar operações perdedoras", "padrao_contra": "entrar com um padrão de candle contra", "motivo_nao_confere": "dar um motivo de entrada que o gráfico não mostrava", "intuicao": "entrar por intuição",
                "ifr_extremo": "entrar com o RSI no extremo", "fora_banda": "entrar fora das Bandas de Bollinger", "macd_contra": "entrar com o MACD contra"}


def registrar(hist: list | None, pid: str, tags: list[str], notas_p: list | None = None, tipo: str | None = None, ops: list | None = None, av: list | None = None) -> tuple[list, bool]:
    """Acrescenta a partida `pid` ao histórico (no máximo HIST_MAX). Idempotente: a mesma partida nunca entra duas vezes.
    Guarda também as dimensões que deram para avaliar (`av`), as notas (id → valor), o tipo de estratégia e o resultado % de cada operação (para acerto/expectativa)."""
    h = [x for x in (hist or []) if isinstance(x, dict) and x.get("pid")]
    if any(x["pid"] == pid for x in h):
        return h, False
    item = {"pid": pid, "v": 2, "tags": sorted(set(tags or [])), "av": list(av or [])}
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
    for _, chave, nome in DIMS:
        vals = [x["n"][chave] for x in h if x.get("v") == 2 and chave in (x.get("n") or {})]        # notas de antes eram outra conta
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


MIN_PARTIDAS, JANELA = 5, 10      # hábito: pelo menos 5 partidas em que dava para avaliar, das 10 últimas
MIN_VEZES, MIN_TAXA = 3, 0.4


def padroes(hist: list | None) -> dict:
    """Hábitos, evolução e perfil. Um comportamento só vira hábito se apareceu em 3 ou mais partidas, em 40% ou mais das que davam para avaliar e ainda é recente."""
    h = [x for x in (hist or []) if isinstance(x, dict) and x.get("v") == 2 and not set(x.get("tags") or []) & {"sem_operacao", "sem_dados"}]
    ult = h[-JANELA:]
    out = {"partidas": len(ult), "faltam": max(0, MIN_PARTIDAS - len(ult)), "habitos": [], "evolucao": [], "perfil": None, "foco": None}
    if len(ult) < MIN_PARTIDAS:
        return out
    for t, nome in _NOME_HABITO.items():
        base = [t in x["tags"] for x in ult if REGRAS[t][0] in (x.get("av") or [])]
        if len(base) < MIN_PARTIDAS:
            continue
        vezes = sum(base)
        if vezes >= MIN_VEZES and vezes / len(base) >= MIN_TAXA and any(base[-3:]):
            out["habitos"].append({"id": t, "vezes": vezes, "de": len(base), "texto": f"Você costuma {nome}: apareceu em {vezes} das últimas {len(base)} partidas avaliadas."})
        antes = base[:-3]
        if len(antes) >= 3 and sum(antes) >= 2 and sum(antes) / len(antes) >= .5 and not any(base[-3:]):
            out["evolucao"].append({"id": t, "texto": f"Evolução: você parou de {nome} nas três últimas partidas."})
    out["habitos"].sort(key=lambda x: (-x["vezes"] / x["de"], -abs(REGRAS[x["id"]][1]), x["id"]))
    if len(ult) >= 3 and all("boa_execucao" in x["tags"] for x in ult[-3:]):
        out["evolucao"].append({"id": "boa_execucao", "texto": "Três partidas seguidas com boa execução. Disciplina é hábito, e você está construindo o seu."})
    med = {}
    for d, chave, _ in DIMS:
        vs = [x["n"][chave] for x in ult if chave in (x.get("n") or {})]
        if len(vs) >= MIN_PARTIDAS:
            med[d] = sum(vs) / len(vs)
    if len(med) >= 2:
        a, b = max(med, key=lambda k: med[k]), min(med, key=lambda k: med[k])
        if med[a] - med[b] >= 15 and med[a] >= 60:                                # 55 não é ponto forte de ninguém
            out["perfil"] = {"forte": a, "fraco": b, "texto": f"Seu ponto forte é {_NOME[a].lower()} (nota média {round(med[a])}). O ponto a treinar é {_NOME[b].lower()} (nota média {round(med[b])})."}
    if out["habitos"]:
        out["foco"] = {"id": out["habitos"][0]["id"], "texto": TXT[out["habitos"][0]["id"]][3]}
    elif out["perfil"]:
        out["foco"] = {"id": out["perfil"]["fraco"], "texto": EVOLUIR[out["perfil"]["fraco"]]}
    return out
