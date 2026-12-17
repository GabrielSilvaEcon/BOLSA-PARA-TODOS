"""Cartas de INDICADOR: cada uma ensina um indicador e dá UM tipo de sinal, que não repete nenhum setup.

Regras de cada sinal (só olham candles já fechados; o sinal é o do ÚLTIMO candle e só acontece no candle em que o evento ocorre):
- mm_cruzamento: a média exponencial de 9 cruza a de 21 (o Larry Williams usa a VIRADA da 9, não o cruzamento).
- ifr: o IFR(14) VOLTA da sobrevenda (cruza 30 para cima) ou da sobrecompra (cruza 70 para baixo).
- vwap: em tendência (10 velas do mesmo lado da VWAP de 50), o preço volta até a VWAP e repica a favor.
- tendencia: o primeiro fechamento do outro lado da LTA (2 fundos subindo) ou da LTB (2 topos descendo).
- poc: o preço volta ao POC do Volume Profile (100 velas) depois de 10 velas longe e repica.
- volume: depois de 5 velas no mesmo sentido, volume 3× acima da média: exaustão (clímax).
Fora da lista por repetirem outras cartas nos testes com gráficos reais: Bollinger (dispara junto com o IFR ou com o Turtle),
ATR de explosão (junto com o Turtle), cruzamento da VWAP (junto com o cruzamento de médias), Estocástico (mesmo papel do IFR),
Média de 200 (Minervini), Parabolic SAR (junto com a linha de tendência), Heikin Ashi (junto com o IFR),
Aroon (junto com o Turtle), Pivot Points (raro e junto com VWAP/Fibonacci). Gap que continua ("gap and go"): junto com o Turtle (48% nas ações).
- gap: o candle abre com um buraco além da máxima (ou mínima) do anterior e fecha de volta dentro dele: o gap falhou (testado em ações; cripto não tem gap).
- macd_div: o preço faz o maior fechamento das últimas 30 velas, mas o MACD fica abaixo do pico anterior (e o inverso): força acabando.
- adx: o ADX(14) passa de 25 (a tendência ganhou força); o lado é dado pelo +DI e -DI.
- obv: o OBV faz o maior valor das últimas 20 velas e o preço NÃO (o volume chegou antes); e o inverso.
- ichimoku: o fechamento atravessa a nuvem (Senkou A e B de 26 velas atrás), saindo dela pelo outro lado.
- fibonacci: depois de uma perna de pelo menos 3 ATR, o preço toca pela primeira vez a retração de 61,8% e fecha reagindo a favor da perna.
Stop: 1,5 ATR além do extremo do candle do sinal; alvo: 2 vezes o risco.
"""
from __future__ import annotations

STOP_ATR = 1.5
ALVO_R = 2.0


# ------------------------------------------------------------------ contas básicas
def ema(v: list[float], n: int) -> list[float | None]:
    out: list[float | None] = [None] * len(v)
    if len(v) < n:
        return out
    k = 2 / (n + 1)
    e = sum(v[:n]) / n
    out[n - 1] = e
    for i in range(n, len(v)):
        e = v[i] * k + e * (1 - k)
        out[i] = e
    return out


def sma(v: list[float], n: int) -> list[float | None]:
    out: list[float | None] = [None] * len(v)
    s = 0.0
    for i, x in enumerate(v):
        s += x
        if i >= n:
            s -= v[i - n]
        if i >= n - 1:
            out[i] = s / n
    return out


def wilder(v: list[float], n: int) -> list[float | None]:
    out: list[float | None] = [None] * len(v)
    if len(v) < n:
        return out
    m = sum(v[:n]) / n
    out[n - 1] = m
    for i in range(n, len(v)):
        m = (m * (n - 1) + v[i]) / n
        out[i] = m
    return out


def tr(v: list[dict]) -> list[float]:
    return [v[0]["h"] - v[0]["l"]] + [max(v[i]["h"] - v[i]["l"], abs(v[i]["h"] - v[i - 1]["c"]), abs(v[i]["l"] - v[i - 1]["c"])) for i in range(1, len(v))]


def atr(v: list[dict], n: int = 14) -> list[float | None]:
    return wilder(tr(v), n)


def rsi(c: list[float], n: int = 14) -> list[float | None]:
    out: list[float | None] = [None] * len(c)
    if len(c) <= n:
        return out
    g = [max(c[i] - c[i - 1], 0.0) for i in range(1, len(c))]
    p = [max(c[i - 1] - c[i], 0.0) for i in range(1, len(c))]
    ag, ap = wilder(g, n), wilder(p, n)
    for i in range(n - 1, len(g)):
        if ag[i] is None:
            continue
        out[i + 1] = 100.0 if ap[i] == 0 else 100 - 100 / (1 + ag[i] / ap[i])
    return out


def _sinal(v: list[dict], alta: bool, a: float | None, motivo: str) -> dict | None:
    if not a or a <= 0:
        return None
    x = v[-1]
    entrada = x["c"]
    stop = (x["l"] - STOP_ATR * a) if alta else (x["h"] + STOP_ATR * a)
    risco = abs(entrada - stop)
    if risco <= 0:
        return None
    return {"direcao": "alta" if alta else "baixa", "stop": round(stop, 4),
            "alvo": round(entrada + (ALVO_R * risco if alta else -ALVO_R * risco), 4), "motivo": motivo}


def _c(v):
    return [x["c"] for x in v]


# ------------------------------------------------------------------ os 10 sinais
def mm_cruzamento(v: list[dict]) -> dict | None:
    if len(v) < 23:
        return None
    c = _c(v)
    r, l = ema(c, 9), ema(c, 21)
    if None in (r[-1], r[-2], l[-1], l[-2]):
        return None
    if r[-2] <= l[-2] and r[-1] > l[-1]:
        return _sinal(v, True, atr(v)[-1], "A média de 9 cruzou a de 21 para cima: tendência de alta começando.")
    if r[-2] >= l[-2] and r[-1] < l[-1]:
        return _sinal(v, False, atr(v)[-1], "A média de 9 cruzou a de 21 para baixo: tendência de baixa começando.")
    return None


def ifr(v: list[dict]) -> dict | None:
    if len(v) < 17:
        return None
    r = rsi(_c(v))
    if None in (r[-1], r[-2]):
        return None
    if r[-2] < 30 <= r[-1]:
        return _sinal(v, True, atr(v)[-1], f"O IFR saiu da sobrevenda (agora {r[-1]:.0f}): a queda exagerada pode voltar.")
    if r[-2] > 70 >= r[-1]:
        return _sinal(v, False, atr(v)[-1], f"O IFR saiu da sobrecompra (agora {r[-1]:.0f}): a alta exagerada pode voltar.")
    return None


def _bandas(c: list[float], i: int, n: int = 20, k: float = 2.0) -> tuple[float, float] | None:
    if i < n - 1:
        return None
    j = c[i - n + 1:i + 1]
    m = sum(j) / n
    dp = (sum((x - m) ** 2 for x in j) / n) ** 0.5
    return m - k * dp, m + k * dp


def _vwap(v: list[dict], fim: int, n: int = 50) -> float | None:
    j = v[max(0, fim - n + 1):fim + 1]
    vol = sum(float(x.get("v") or 0) for x in j)
    if vol <= 0 or len(j) < n:
        return None
    return sum((x["h"] + x["l"] + x["c"]) / 3 * float(x.get("v") or 0) for x in j) / vol


def vwap(v: list[dict]) -> dict | None:
    """Repique na VWAP: 10 velas fechando do mesmo lado da VWAP (tendência), o preço volta até ela e fecha a favor."""
    if len(v) < 62:
        return None
    b = _vwap(v, len(v) - 1)
    if b is None:
        return None
    x = v[-1]
    lados = [_vwap(v, k) for k in range(len(v) - 11, len(v) - 1)]
    if None in lados:
        return None
    fech = [v[k]["c"] for k in range(len(v) - 11, len(v) - 1)]
    if all(c > w for c, w in zip(fech, lados)) and x["l"] <= b < x["c"] and x["c"] > x["o"]:
        return _sinal(v, True, atr(v)[-1], "Em alta, o preço voltou até a VWAP (o preço médio) e repicou: os compradores defenderam.")
    if all(c < w for c, w in zip(fech, lados)) and x["h"] >= b > x["c"] and x["c"] < x["o"]:
        return _sinal(v, False, atr(v)[-1], "Em baixa, o preço subiu até a VWAP (o preço médio) e foi rejeitado: os vendedores defenderam.")
    return None


def volume_climax(v: list[dict]) -> dict | None:
    """Volume Clímax: depois de 5 velas no mesmo sentido, um volume 3× acima da média de 20: exaustão, o movimento pode virar."""
    if len(v) < 25:
        return None
    vol = [float(x.get("v") or 0) for x in v]
    m = sum(vol[-21:-1]) / 20
    if m <= 0 or vol[-1] < 3 * m:
        return None
    c = _c(v)
    if sum(c[k] < c[k - 1] for k in range(len(c) - 6, len(c) - 1)) >= 4 and c[-2] < c[-7]:
        return _sinal(v, True, atr(v)[-1], f"Depois da queda, volume {vol[-1] / m:.0f}× acima do normal: pânico de venda, a queda pode estar no fim.")
    if sum(c[k] > c[k - 1] for k in range(len(c) - 6, len(c) - 1)) >= 4 and c[-2] > c[-7]:
        return _sinal(v, False, atr(v)[-1], f"Depois da alta, volume {vol[-1] / m:.0f}× acima do normal: euforia de compra, a alta pode estar no fim.")
    return None


def _macd(c: list[float]) -> list[float | None]:
    a, b = ema(c, 12), ema(c, 26)
    return [None if x is None or y is None else x - y for x, y in zip(a, b)]


def macd_div(v: list[dict]) -> dict | None:
    if len(v) < 60:
        return None
    c = _c(v)
    m = _macd(c)
    j = range(len(c) - 30, len(c) - 1)
    ult = len(c) - 1
    if m[ult] is None:
        return None
    if c[ult] > max(c[k] for k in j):                                       # novo topo de 30 velas
        p = max((k for k in j if k < ult - 4), key=lambda k: c[k])         # o topo anterior (pelo menos 5 velas antes)
        if m[p] is not None and m[p] > 0 and m[ult] < m[p] and c[ult] > c[p]:
            return _sinal(v, False, atr(v)[-1], "Topo novo no preço, mas o MACD ficou mais baixo: a força da alta está acabando (divergência).")
    if c[ult] < min(c[k] for k in j):
        p = min((k for k in j if k < ult - 4), key=lambda k: c[k])
        if m[p] is not None and m[p] < 0 and m[ult] > m[p] and c[ult] < c[p]:
            return _sinal(v, True, atr(v)[-1], "Fundo novo no preço, mas o MACD ficou mais alto: a força da queda está acabando (divergência).")
    return None


def _adx(v: list[dict], n: int = 14) -> tuple[list, list, list]:
    up = [0.0] + [max(v[i]["h"] - v[i - 1]["h"], 0) if v[i]["h"] - v[i - 1]["h"] > v[i - 1]["l"] - v[i]["l"] else 0.0 for i in range(1, len(v))]
    dn = [0.0] + [max(v[i - 1]["l"] - v[i]["l"], 0) if v[i - 1]["l"] - v[i]["l"] > v[i]["h"] - v[i - 1]["h"] else 0.0 for i in range(1, len(v))]
    t, su, sd = wilder(tr(v), n), wilder(up, n), wilder(dn, n)
    dip = [None if a is None or not t[i] else 100 * a / t[i] for i, a in enumerate(su)]
    dim = [None if a is None or not t[i] else 100 * a / t[i] for i, a in enumerate(sd)]
    dx = [None if a is None or b is None or a + b == 0 else 100 * abs(a - b) / (a + b) for a, b in zip(dip, dim)]
    ini = next((i for i, x in enumerate(dx) if x is not None), None)
    adx: list[float | None] = [None] * len(v)
    if ini is not None:
        w = wilder([x or 0.0 for x in dx[ini:]], n)
        adx[ini:] = w
    return adx, dip, dim


def adx(v: list[dict]) -> dict | None:
    if len(v) < 40:
        return None
    a, p, m = _adx(v)
    if None in (a[-1], a[-2], p[-1], m[-1]):
        return None
    if a[-2] < 25 <= a[-1]:
        alta = p[-1] > m[-1]
        return _sinal(v, alta, atr(v)[-1], f"O ADX passou de 25: a tendência de {'alta' if alta else 'baixa'} ganhou força.")
    return None


def obv(v: list[dict]) -> dict | None:
    if len(v) < 22:
        return None
    o, s = [0.0], 0.0
    for i in range(1, len(v)):
        d = v[i]["c"] - v[i - 1]["c"]
        s += float(v[i].get("v") or 0) * (1 if d > 0 else -1 if d < 0 else 0)
        o.append(s)
    c = _c(v)
    j = slice(-21, -1)
    if o[-1] > max(o[j]) and o[-2] <= max(o[-22:-2]) and c[-1] <= max(c[j]):
        return _sinal(v, True, atr(v)[-1], "O volume comprador (OBV) bateu recorde antes do preço: a alta pode vir em seguida.")
    if o[-1] < min(o[j]) and o[-2] >= min(o[-22:-2]) and c[-1] >= min(c[j]):
        return _sinal(v, False, atr(v)[-1], "O volume vendedor (OBV) bateu recorde antes do preço: a queda pode vir em seguida.")
    return None


def _nuvem(v: list[dict], i: int) -> tuple[float, float] | None:
    """Nuvem que vale no candle i: Senkou A e B calculados 26 velas antes."""
    k = i - 26
    if k < 51:
        return None
    def meio(n):
        j = v[k - n + 1:k + 1]
        return (max(x["h"] for x in j) + min(x["l"] for x in j)) / 2
    a, b = (meio(9) + meio(26)) / 2, meio(52)
    return min(a, b), max(a, b)


def ichimoku(v: list[dict]) -> dict | None:
    if len(v) < 80:
        return None
    n1, n2 = _nuvem(v, len(v) - 2), _nuvem(v, len(v) - 1)
    if not n1 or not n2:
        return None
    if v[-2]["c"] <= n1[1] and v[-1]["c"] > n2[1] and v[-2]["c"] >= n1[0]:
        return _sinal(v, True, atr(v)[-1], "O preço atravessou a nuvem de Ichimoku para cima: a tendência virou para alta.")
    if v[-2]["c"] >= n1[0] and v[-1]["c"] < n2[0] and v[-2]["c"] <= n1[1]:
        return _sinal(v, False, atr(v)[-1], "O preço atravessou a nuvem de Ichimoku para baixo: a tendência virou para baixa.")
    return None


def fibonacci(v: list[dict]) -> dict | None:
    if len(v) < 45:
        return None
    a = atr(v)[-1]
    if not a:
        return None
    j = v[-40:-1]
    ih = max(range(len(j)), key=lambda k: j[k]["h"])
    il = min(range(len(j)), key=lambda k: j[k]["l"])
    hi, lo = j[ih]["h"], j[il]["l"]
    if hi - lo < 3 * a:
        return None
    x = v[-1]
    tol = 0.25 * a
    if il < ih:                                                     # perna de alta: espera a retração até 61,8%
        nivel = hi - 0.618 * (hi - lo)
        depois = j[ih + 1:]
        if any(y["l"] <= nivel + tol for y in depois) or x["l"] > nivel + tol or x["c"] <= nivel or x["c"] <= x["o"] or x["l"] < lo:
            return None
        return _sinal(v, True, a, "O preço voltou até os 61,8% de Fibonacci da alta e reagiu: o suporte da retração segurou.")
    nivel = lo + 0.618 * (hi - lo)
    depois = j[il + 1:]
    if any(y["h"] >= nivel - tol for y in depois) or x["h"] < nivel - tol or x["c"] >= nivel or x["c"] >= x["o"] or x["h"] > hi:
        return None
    return _sinal(v, False, a, "O preço subiu até os 61,8% de Fibonacci da queda e foi rejeitado: a resistência da retração segurou.")


def _pivos(v: list[dict], ini: int, fim: int, topo: bool, k: int = 3) -> list[int]:
    campo = "h" if topo else "l"
    return [i for i in range(ini + k, fim - k)
            if all((v[i][campo] >= v[i + d][campo]) if topo else (v[i][campo] <= v[i + d][campo]) for d in range(-k, k + 1))]


def linha_tendencia(v: list[dict]) -> dict | None:
    """Linha de Tendência: a LTA liga os 2 últimos fundos subindo (a LTB, os 2 últimos topos descendo); o sinal é o primeiro fechamento do outro lado."""
    if len(v) < 60:
        return None
    n, x = len(v), v[-1]
    f = _pivos(v, n - 50, n - 1, topo=False)
    if len(f) >= 2 and v[f[-1]]["l"] > v[f[-2]]["l"] and f[-1] - f[-2] >= 5:
        i, j = f[-2], f[-1]
        inc = (v[j]["l"] - v[i]["l"]) / (j - i)
        if all(v[t]["c"] >= v[j]["l"] + inc * (t - j) for t in range(j, n - 1)) and x["c"] < v[j]["l"] + inc * (n - 1 - j):
            return _sinal(v, False, atr(v)[-1], "O preço fechou abaixo da linha de tendência de alta (LTA): a sequência de fundos subindo quebrou.")
    t = _pivos(v, n - 50, n - 1, topo=True)
    if len(t) >= 2 and v[t[-1]]["h"] < v[t[-2]]["h"] and t[-1] - t[-2] >= 5:
        i, j = t[-2], t[-1]
        inc = (v[j]["h"] - v[i]["h"]) / (j - i)
        if all(v[q]["c"] <= v[j]["h"] + inc * (q - j) for q in range(j, n - 1)) and x["c"] > v[j]["h"] + inc * (n - 1 - j):
            return _sinal(v, True, atr(v)[-1], "O preço fechou acima da linha de tendência de baixa (LTB): a sequência de topos descendo quebrou.")
    return None


def poc(v: list[dict], n: int = 100, faixas: int = 30) -> dict | None:
    """Volume Profile: o POC é o preço onde mais se negociou nas 100 velas (até 11 velas atrás). Depois de 10 velas longe dele, o preço volta e repica."""
    if len(v) < n + 15:
        return None
    j = v[-n - 11:-11]
    lo, hi = min(x["l"] for x in j), max(x["h"] for x in j)
    if hi <= lo:
        return None
    vol = [0.0] * faixas
    for x in j:
        k = min(faixas - 1, int(((x["h"] + x["l"] + x["c"]) / 3 - lo) / (hi - lo) * faixas))
        vol[k] += float(x.get("v") or 0)
    p = lo + (max(range(faixas), key=lambda k: vol[k]) + 0.5) * (hi - lo) / faixas
    x, rec = v[-1], v[-11:-1]
    if all(y["l"] > p for y in rec) and x["l"] <= p < x["c"] and x["c"] > x["o"]:
        return _sinal(v, True, atr(v)[-1], "O preço voltou ao POC, o preço onde mais se negociou, e repicou: ali tem muita gente comprada.")
    if all(y["h"] < p for y in rec) and x["h"] >= p > x["c"] and x["c"] < x["o"]:
        return _sinal(v, False, atr(v)[-1], "O preço voltou ao POC, o preço onde mais se negociou, e foi rejeitado: ali tem muita gente vendida.")
    return None


def gap(v: list[dict], minimo: float = 0.3) -> dict | None:
    """Gap que falhou: abre pelo menos 0,3 ATR além da máxima (mínima) do candle anterior, sem encostar nela, e fecha de volta dentro do candle anterior."""
    if len(v) < 20:
        return None
    a = atr(v)[-1]
    if not a:
        return None
    p, x = v[-2], v[-1]
    if x["o"] > p["h"] + minimo * a and x["c"] < x["o"] and x["c"] <= p["h"]:
        return _sinal(v, False, a, "O preço abriu com um gap de alta, mas fechou de volta abaixo da máxima anterior: o gap falhou, os compradores desistiram.")
    if x["o"] < p["l"] - minimo * a and x["c"] > x["o"] and x["c"] >= p["l"]:
        return _sinal(v, True, a, "O preço abriu com um gap de baixa, mas fechou de volta acima da mínima anterior: o gap falhou, os vendedores desistiram.")
    return None


DETECTORES = {
    "ind_mm_cruzamento": mm_cruzamento,
    "ind_ifr": ifr,
    "ind_vwap": vwap,
    "ind_volume": volume_climax,
    "ind_macd": macd_div,
    "ind_adx": adx,
    "ind_obv": obv,
    "ind_ichimoku": ichimoku,
    "ind_fibonacci": fibonacci,
    "ind_tendencia": linha_tendencia,
    "ind_poc": poc,
    "ind_gap": gap,
}


# ------------------------------------------------------------------ desenho no gráfico da partida
# O que a mesa desenha quando a carta ativa: as linhas do indicador nas últimas JANELA velas até o candle do sinal.
# Pontos em [deslocamento, valor], com deslocamento 0 = candle do sinal (-1 = o anterior...). Só usa candles já fechados.
JANELA = 60
AZUL, LARANJA, ROXO, OURO, VERDE, VERMELHO, BRANCO = "#4DD0E1", "#FF9F43", "#B388FF", "#FFD76A", "#3DDC97", "#FF5C7A", "#E8E4FF"


def _pts(s: list, ini: int) -> list:
    fim = len(s) - 1
    return [[i - fim, float(f"{s[i]:.8g}")] for i in range(ini, len(s)) if s[i] is not None]


def _ln(nome: str, cor: str, s: list, ini: int) -> dict:
    return {"nome": nome, "cor": cor, "pts": _pts(s, ini)}


def _nv(nome: str, preco: float, cor: str) -> dict:
    return {"nome": nome, "preco": float(f"{preco:.8g}"), "cor": cor}


def desenho(sid: str, v: list[dict], direcao: str | None = None) -> dict | None:
    """As linhas do indicador da carta `sid` no candle do sinal (o último de `v`). None se a carta não é de indicador."""
    if sid not in DETECTORES or len(v) < 2:
        return None
    n = len(v)
    ini = max(0, n - JANELA)
    c = _c(v)
    if sid == "ind_mm_cruzamento":
        return {"titulo": "Médias 9 e 21", "linhas": [_ln("MME 9", AZUL, ema(c, 9), ini), _ln("MME 21", LARANJA, ema(c, 21), ini)]}
    if sid == "ind_ifr":
        return {"titulo": "IFR 14", "painel": {"linhas": [_ln("IFR", ROXO, rsi(c), ini)], "niveis": [30, 70], "min": 0, "max": 100}}
    if sid == "ind_vwap":
        return {"titulo": "VWAP 50", "linhas": [_ln("VWAP", OURO, [_vwap(v, k) for k in range(n)], ini)]}
    if sid == "ind_volume":
        vol = [float(x.get("v") or 0) for x in v]
        return {"titulo": "Volume", "painel": {"barras": [[k - (n - 1), float(f"{vol[k]:.8g}"), v[k]["c"] >= v[k]["o"]] for k in range(ini, n)],
                                               "linhas": [_ln("Média 20", OURO, sma(vol, 20), ini)], "min": 0}}
    if sid == "ind_macd":
        m = _macd(c)
        return {"titulo": "MACD 12/26", "painel": {"linhas": [_ln("MACD", AZUL, m, ini), _ln("Sinal 9", LARANJA, _sinal9(m), ini)], "niveis": [0]}}
    if sid == "ind_adx":
        a, p, m = _adx(v)
        return {"titulo": "ADX 14", "painel": {"linhas": [_ln("ADX", BRANCO, a, ini), _ln("+DI", VERDE, p, ini), _ln("-DI", VERMELHO, m, ini)],
                                              "niveis": [25], "min": 0}}
    if sid == "ind_obv":
        o, s = [0.0], 0.0
        for i in range(1, n):
            d = v[i]["c"] - v[i - 1]["c"]
            s += float(v[i].get("v") or 0) * (1 if d > 0 else -1 if d < 0 else 0)
            o.append(s)
        return {"titulo": "OBV", "painel": {"linhas": [_ln("OBV", AZUL, o, ini)]}}
    if sid == "ind_ichimoku":
        nv = [_nuvem(v, k) for k in range(n)]
        return {"titulo": "Nuvem de Ichimoku", "faixa": [0, 1],
                "linhas": [_ln("Nuvem", AZUL, [x and x[0] for x in nv], ini), _ln("Nuvem", AZUL, [x and x[1] for x in nv], ini)]}
    if sid == "ind_fibonacci":
        j = v[-40:-1]
        if not j:
            return None
        ih = max(range(len(j)), key=lambda k: j[k]["h"])
        il = min(range(len(j)), key=lambda k: j[k]["l"])
        hi, lo = j[ih]["h"], j[il]["l"]
        alta = il < ih
        nivel = (lambda f: hi - f * (hi - lo)) if alta else (lambda f: lo + f * (hi - lo))
        return {"titulo": "Fibonacci", "niveis": [_nv(r, nivel(f), OURO if f == 0.618 else BRANCO)
                                                  for r, f in (("0%", 0), ("38,2%", 0.382), ("50%", 0.5), ("61,8%", 0.618), ("100%", 1))]}
    if sid == "ind_tendencia":
        x = v[-1]
        for topo in ((direcao == "alta",) if direcao else (False, True)):   # sinal de alta = rompeu a LTB (topos); de baixa = perdeu a LTA (fundos)
            campo = "h" if topo else "l"
            pv = _pivos(v, n - 50, n - 1, topo=topo)
            if len(pv) >= 2:
                i, j2 = pv[-2], pv[-1]
                inc = (v[j2][campo] - v[i][campo]) / (j2 - i)
                rompeu = x["c"] > v[j2][campo] + inc * (n - 1 - j2) if topo else x["c"] < v[j2][campo] + inc * (n - 1 - j2)
                if rompeu and ((inc < 0) if topo else (inc > 0)):
                    lin = [None] * n
                    for k in range(i, n):
                        lin[k] = v[i][campo] + inc * (k - i)
                    return {"titulo": "LTB" if topo else "LTA", "linhas": [_ln("LTB" if topo else "LTA", VERMELHO if topo else VERDE, lin, max(ini, i))]}
        return None
    if sid == "ind_poc":
        j = v[-100 - 11:-11]
        if not j:
            return None
        lo, hi = min(x["l"] for x in j), max(x["h"] for x in j)
        if hi <= lo:
            return None
        vol = [0.0] * 30
        for x in j:
            vol[min(29, int(((x["h"] + x["l"] + x["c"]) / 3 - lo) / (hi - lo) * 30))] += float(x.get("v") or 0)
        return {"titulo": "Volume Profile", "niveis": [_nv("POC", lo + (max(range(30), key=lambda k: vol[k]) + 0.5) * (hi - lo) / 30, OURO)]}
    if sid == "ind_gap":
        p, x = v[-2], v[-1]
        alta = x["o"] < p["l"]
        return {"titulo": "Gap", "niveis": [_nv("Fim do gap", p["l"] if alta else p["h"], OURO), _nv("Abertura", x["o"], BRANCO)]}
    return None


def _sinal9(m: list) -> list:
    ini = next((i for i, x in enumerate(m) if x is not None), None)
    out: list = [None] * len(m)
    if ini is not None:
        out[ini:] = ema([x for x in m[ini:]], 9)
    return out
