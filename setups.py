"""Setups de trading colecionáveis do Trade Game: catálogo, detecção, coleção e sorteio nos baús (módulo PURO: sem rede, sem banco).

Cada setup mora numa pasta própria, `app/assets/setups/<id>/`, com um `setup.json` e as artes dele:

    setup.json   id, nome, resumo, caracteristicas[], indicadores[], regra{compra, venda}, cores{principal, brilho},
                 assets{carta, ativacao, moldura, icone, efeitos[]}      (nomes de arquivo DENTRO da pasta; null = ainda provisório)
    carta.webp, ativacao.webp, moldura.webp, icone.webp, efeitos/...     as artes, quando forem enviadas

Trocar uma arte provisória pela definitiva = copiar o arquivo para a pasta do setup e preencher o nome no setup.json. Nenhum código muda.
O arquivo só vale se existir de fato na pasta: um nome digitado errado não vira link quebrado no app, o setup continua provisório.
Setup novo = pasta nova + uma função em DETECTORES + uma linha no pubspec.yaml (o Flutter só empacota as pastas que estão listadas lá).

DETECÇÃO. Cada detector recebe os candles FECHADOS, do mais antigo ao mais novo, e avalia somente o último deles. Não existe parâmetro por onde o
futuro possa entrar, e o histórico entra só como insumo das médias e dos canais (nunca como lugar onde procurar sinal). Quem decide QUAL candle avaliar,
e quando, é setups_vivo.py.
"""
from __future__ import annotations

import functools
import json
import os

import cartas as C
import indicadores_cartas as IC

PASTA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "app", "assets", "setups")
# Textos da carta (setup.json > "carta"): tamanho máximo de cada um, para caberem nos painéis da arte.
LIMITES_CARTA = {"gatilho": 90, "stop": 60, "alvo": 60, "alvo_curto": 14, "melhor": 130, "autor": 48, "regiao": 18, "saida": 20}
SLOTS = ("carta", "ativacao", "moldura", "icone")        # artes únicas por setup; `efeitos` é uma lista
CAMPOS_TEXTO = ("resumo",)


class ErroSetup(ValueError):
    pass


# ------------------------------------------------------------------ indicadores (só o que os detectores usam)
def _sma(v: list[float], n: int, fim: int | None = None) -> float | None:
    """Média simples dos `n` valores que terminam em `fim` (exclusivo; padrão: o último)."""
    fim = len(v) if fim is None else fim
    if n <= 0 or fim < n or fim > len(v):
        return None
    return sum(v[fim - n:fim]) / n


def _ema(v: list[float], n: int) -> list[float | None]:
    """Média exponencial, semeada pela média simples dos `n` primeiros valores. Alinhada a `v`: None antes de existir."""
    out: list[float | None] = [None] * len(v)
    if len(v) < n:
        return out
    e = sum(v[:n]) / n
    out[n - 1] = e
    k = 2 / (n + 1)
    for i in range(n, len(v)):
        e = v[i] * k + e * (1 - k)
        out[i] = e
    return out


# ------------------------------------------------------------------ detectores
# Parâmetros nomeados: cada setup segue o método do CRIADOR (o texto da carta é só ilustrativo por enquanto; o Clássico não tem criador e segue a carta).
# Cada ativação pausa os DOIS jogadores por alguns segundos, então a frequência é parte do jogo: o motor limita a 2 ativações por jogador e 8 candles de carência.
# Sinais a cada 100 candles em 120 mercados simulados (lateral · tendência): Turtle ≈ 13 · 14, Larry Williams (gatilhos armados) ≈ 24 · 20, Minervini ≈ 0 · 0,2,
# Clássico ≈ 0,9 · 1,5. O Minervini quase não dispara porque o VCP real é raro: é seletivo de propósito. São mercados sorteados, não dado real.
# --- Setup Clássico (sem criador: a regra é a da carta): rompimento de pivô de alta com volume
CL_K, CL_JANELA, CL_VOLUME, CL_TENDENCIA, CL_ALVO_R = 3, 30, 1.2, 21, 2.0   # pivô = topo com 3 candles menores de cada lado, dos últimos 30; volume > 1,2x a média de 20; acima da média de 21; alvo 2:1
# --- Turtle Trading (Richard Dennis e William Eckhardt, o "Sistema 1" e o "Sistema 2" das regras dos Turtles)
TURTLE_S1, TURTLE_S1_SAIDA, TURTLE_S2, TURTLE_N, TURTLE_STOP_N = 20, 10, 55, 20, 2.0     # entrada em 20 dias (saída em 10) e 55 dias; N = ATR de 20; stop de 2N
TURTLE_OLHAR = 400                                                                       # até onde se procura o rompimento anterior (filtro do Sistema 1)
# --- Larry Williams (setup "9.1": a média exponencial de 9 vira e a máxima/mínima do candle vira o gatilho; stop no outro extremo)
LW_MEDIA, LW_VALIDADE, LW_MIN_CANDLES = 9, 1, 40                      # o gatilho vale só para o candle seguinte e é reposicionado enquanto a média seguir na mesma direção
# --- Mark Minervini (Trend Template + VCP): tendência de alta, contrações sucessivas menores com o volume secando e rompimento do pivô com volume
MM_TOPO, MM_ACIMA_FUNDO, MM_JANELA = 0.75, 1.30, 250                  # a no máximo 25% do topo e pelo menos 30% acima do fundo de 52 semanas
MM_K, MM_BASE_MAX, MM_CONTRACOES, MM_PROF_ULT = 3, 65, 2, 0.12        # swings de 3 candles; base de até 65 candles; ao menos 2 contrações; a última com no máximo 12% de profundidade
MM_VOLUME, MM_STOP_MAX, MM_ALVO_R = 1.4, 0.08, 3.0                    # rompimento com volume 40% acima da média de 50; stop no fundo da última contração, no máximo 8%; alvo 3:1


def _classico(v: list[dict]) -> dict | None:
    """Setup Clássico (só compra, como na carta): o candle fecha PELA PRIMEIRA VEZ acima do último pivô de alta (topo local confirmado por `CL_K` candles
    menores à direita e não maiores à esquerda), com volume acima da média e acima da média de `CL_TENDENCIA` (confirmação de tendência). Stop no fundo do pivô (a mínima desde o
    topo até agora); alvo `CL_ALVO_R` vezes o risco. Só usa candles já fechados."""
    n = len(v)
    if n < max(CL_JANELA, 21) + CL_K + 2:
        return None
    h, c, lo, vol = ([x[k] for x in v] for k in ("h", "c", "l", "v"))
    ult = n - 1
    pivo = next((p for p in range(ult - CL_K - 1, max(CL_K, ult - CL_JANELA) - 1, -1)
                 if all(h[p] >= h[p - k] and h[p] > h[p + k] for k in range(1, CL_K + 1))), None)
    if pivo is None or max(c[pivo + 1:ult], default=0.0) > h[pivo] or c[ult] <= h[pivo]:
        return None                                                  # sem pivô, ou o pivô já tinha sido rompido antes, ou ainda não rompeu
    media_vol = _sma(vol[:-1], 20)
    media = _sma(c, CL_TENDENCIA)
    if not media_vol or vol[ult] <= CL_VOLUME * media_vol or media is None or c[ult] <= media:
        return None
    stop = min(lo[pivo:ult + 1])
    if stop >= c[ult]:
        return None
    return {"direcao": "alta", "stop": round(stop, 4), "alvo": round(c[ult] + CL_ALVO_R * (c[ult] - stop), 4),
            "motivo": "Rompimento do pivô de alta com volume acima da média."}


def _atr(v: list[dict], n: int) -> float | None:
    """Média do intervalo verdadeiro dos últimos `n` candles (o candle atual entra). None se não há candles suficientes."""
    if len(v) < n + 1:
        return None
    tr = [max(v[i]["h"] - v[i]["l"], abs(v[i]["h"] - v[i - 1]["c"]), abs(v[i]["l"] - v[i - 1]["c"])) for i in range(len(v) - n, len(v))]
    return sum(tr) / n


def _n_turtle(v: list[dict]) -> list[float | None]:
    """N dos Turtles: média do intervalo verdadeiro de `TURTLE_N` candles, atualizada de forma exponencial (N = ((n-1)·N anterior + TR) / n)."""
    tr = [v[0]["h"] - v[0]["l"]] + [max(x["h"] - x["l"], abs(x["h"] - v[k]["c"]), abs(x["l"] - v[k]["c"])) for k, x in enumerate(v[1:])]
    out: list[float | None] = [None] * len(v)
    if len(v) < TURTLE_N:
        return out
    n = sum(tr[:TURTLE_N]) / TURTLE_N
    out[TURTLE_N - 1] = n
    for i in range(TURTLE_N, len(v)):
        n = ((TURTLE_N - 1) * n + tr[i]) / TURTLE_N
        out[i] = n
    return out


def _rompe(v: list[dict], i: int, d: int, alta: bool) -> bool:
    """O candle `i` é o PRIMEIRO a superar (alta) ou perder (baixa) o canal dos `d` candles anteriores?"""
    if i - d - 1 < 0:
        return False
    h, lo = v[i]["h"], v[i]["l"]
    ant_h, ant_l = v[i - 1]["h"], v[i - 1]["l"]
    if alta:
        return h > max(x["h"] for x in v[i - d:i]) and not ant_h > max(x["h"] for x in v[i - d - 1:i - 1])
    return lo < min(x["l"] for x in v[i - d:i]) and not ant_l < min(x["l"] for x in v[i - d - 1:i - 1])


def _s1_anterior_deu_lucro(v: list[dict], t: int, alta: bool, n: list[float | None]) -> bool | None:
    """Filtro do Sistema 1: o rompimento de 20 dias ANTERIOR (no mesmo sentido) teria dado lucro? Simula a operação dos Turtles (entrada no canal, stop de 2N,
    saída na mínima/máxima de 10 dias). None se não houve rompimento anterior ou se aquela operação ainda estaria aberta."""
    p = next((i for i in range(t - 1, max(TURTLE_S1 + 1, t - TURTLE_OLHAR), -1) if _rompe(v, i, TURTLE_S1, alta)), None)
    if p is None or n[p] is None:
        return None
    nivel = max(x["h"] for x in v[p - TURTLE_S1:p]) if alta else min(x["l"] for x in v[p - TURTLE_S1:p])
    stop = nivel - TURTLE_STOP_N * n[p] if alta else nivel + TURTLE_STOP_N * n[p]
    for k in range(p + 1, t):
        saida = min(x["l"] for x in v[k - TURTLE_S1_SAIDA:k]) if alta else max(x["h"] for x in v[k - TURTLE_S1_SAIDA:k])
        if alta and v[k]["l"] <= stop:
            return False
        if not alta and v[k]["h"] >= stop:
            return False
        if (alta and v[k]["l"] < saida) or (not alta and v[k]["h"] > saida):
            return (saida > nivel) if alta else (saida < nivel)
    return None


def _turtle(v: list[dict]) -> dict | None:
    """Turtle Trading, como os Turtles operavam (compra e venda). Sistema 1: rompimento do canal de 20 dias, só se o rompimento anterior (no mesmo sentido)
    teria dado prejuízo (se teria dado lucro, pula). Sistema 2: rompimento de 55 dias, sempre (a rede de segurança). Só vale o primeiro candle do rompimento.
    Stop de 2N (N = ATR de 20). A saída dos Turtles é na mínima (máxima) de 10 dias: é regra de saída, não de entrada, então fica a cargo do jogador."""
    t = len(v) - 1
    if t < TURTLE_S2 + 1:
        return None
    n = _n_turtle(v)
    if n[t] is None:
        return None
    for alta in (True, False):
        s2 = _rompe(v, t, TURTLE_S2, alta)
        s1 = _rompe(v, t, TURTLE_S1, alta) and _s1_anterior_deu_lucro(v, t, alta, n) is not True
        if not (s1 or s2):
            continue
        c = v[t]["c"]
        stop = c - TURTLE_STOP_N * n[t] if alta else c + TURTLE_STOP_N * n[t]
        lado = ("acima da máxima" if alta else "abaixo da mínima")
        ult = v[t - TURTLE_S1_SAIDA + 1:t + 1]                                  # nível de referência da saída dos Turtles (mínima/máxima de 10 candles): só uma linha informativa, não é ordem
        ref = min(x["l"] for x in ult) if alta else max(x["h"] for x in ult)
        return {"direcao": "alta" if alta else "baixa", "stop": round(stop, 4), "saida_ref": round(ref, 4),
                "motivo": f"Rompimento de {TURTLE_S2 if s2 else TURTLE_S1} dias: fechamento {lado} dos últimos {TURTLE_S2 if s2 else TURTLE_S1} candles."}
    return None


def _larry(v: list[dict]) -> dict | None:
    """Larry Williams, setup 9.1: quando a média exponencial de 9 VIRA (para cima, ou para baixo), a máxima (mínima) desse candle vira o gatilho de compra
    (venda) e a mínima (máxima) dele, o stop. Se o candle seguinte não acionar, o gatilho é reposicionado para o novo candle enquanto a média continuar na mesma
    direção; depois de acionado, não se entra de novo na mesma virada. Sem alvo fixo: a saída é a média virar contra. Setup ARMADO: aqui só se prepara o gatilho."""
    n = len(v)
    if n < LW_MIN_CANDLES:
        return None
    e = _ema([x["c"] for x in v], LW_MEDIA)
    if None in (e[-1], e[-2]) or e[-1] == e[-2]:
        return None
    alta = e[-1] > e[-2]
    r = n - 1                                                           # a virada: o primeiro candle desta corrida da média
    while r - 2 >= 0 and e[r - 2] is not None and ((e[r - 1] > e[r - 2]) if alta else (e[r - 1] < e[r - 2])):
        r -= 1
    if any((v[k]["h"] > v[k - 1]["h"]) if alta else (v[k]["l"] < v[k - 1]["l"]) for k in range(r + 1, n)):
        return None                                                     # o gatilho já foi acionado nesta virada: não se entra de novo
    a = v[-1]
    if a["h"] - a["l"] <= 0:
        return None
    if alta:
        return {"direcao": "alta", "gatilho": a["h"], "stop": a["l"], "validade": LW_VALIDADE,
                "motivo": f"A média de {LW_MEDIA} está para cima: compra na superação da máxima do candle."}
    return {"direcao": "baixa", "gatilho": a["l"], "stop": a["h"], "validade": LW_VALIDADE,
            "motivo": f"A média de {LW_MEDIA} está para baixo: venda na perda da mínima do candle."}


def _swings(v: list[dict], ini: int, fim: int) -> list[tuple[int, str, float]]:
    """Topos e fundos locais (`MM_K` candles de cada lado) em [ini, fim), alternados: dois do mesmo tipo seguidos ficam só com o mais extremo."""
    h, lo, brutos = [x["h"] for x in v], [x["l"] for x in v], []
    for i in range(max(ini, MM_K), fim - MM_K):
        if all(h[i] >= h[i - k] and h[i] >= h[i + k] for k in range(1, MM_K + 1)):
            brutos.append((i, "H", h[i]))
        if all(lo[i] <= lo[i - k] and lo[i] <= lo[i + k] for k in range(1, MM_K + 1)):
            brutos.append((i, "L", lo[i]))
    out: list[tuple[int, str, float]] = []
    for i, tp, pr in sorted(brutos, key=lambda x: (x[0], x[1])):
        if out and out[-1][1] == tp:
            if (tp == "H" and pr >= out[-1][2]) or (tp == "L" and pr <= out[-1][2]):
                out[-1] = (i, tp, pr)
        else:
            out.append((i, tp, pr))
    return out


def _minervini(v: list[dict]) -> dict | None:
    """Mark Minervini (só compra). Trend Template: fechamento > médias de 50, 150 e 200, com 50 > 150 > 200 e a de 200 subindo; a no máximo 25% do topo e pelo menos
    30% acima do fundo de 52 semanas. (A força relativa contra o mercado não entra: o jogo não tem o índice.) VCP: contrações sucessivas, cada uma mais rasa que a
    anterior, a última curta, com o volume secando; compra no rompimento do pivô (o topo onde começou a última contração) com volume 40% acima da média de 50.
    Stop no fundo da última contração (no máximo 8% abaixo); alvo de 3 vezes o risco."""
    n = len(v)
    if n < 221:
        return None
    c, h, lo, vol = ([x[k] for x in v] for k in ("c", "h", "l", "v"))
    m50, m150, m200, m200_antes = _sma(c, 50), _sma(c, 150), _sma(c, 200), _sma(c, 200, n - 20)
    if None in (m50, m150, m200, m200_antes) or not (c[-1] > m50 > m150 > m200 and m200 > m200_antes):
        return None
    janela = v[-MM_JANELA:]
    if c[-1] < MM_TOPO * max(x["h"] for x in janela) or c[-1] < MM_ACIMA_FUNDO * min(x["l"] for x in janela):
        return None
    sw = _swings(v, n - 1 - MM_BASE_MAX, n - 1)
    pares = [(sw[i], sw[i + 1]) for i in range(len(sw) - 1) if sw[i][1] == "H" and sw[i + 1][1] == "L"]
    pares = pares[-4:]
    if len(pares) < MM_CONTRACOES:
        return None
    prof = [(a[2] - b[2]) / a[2] for a, b in pares]
    if any(prof[i] >= prof[i - 1] for i in range(1, len(prof))) or prof[-1] > MM_PROF_ULT:
        return None                                                     # as contrações precisam ir diminuindo, e a última ser curta
    topo_i, fundo = pares[-1][0][0], pares[-1][1][2]
    pivo = max(h[topo_i:n - 1])
    media_vol = _sma(vol[:-1], 50)
    seca = _sma(vol[topo_i:n - 1], len(vol[topo_i:n - 1]))
    if not media_vol or seca is None or seca >= media_vol or vol[-1] < MM_VOLUME * media_vol:
        return None                                                     # o volume tem que ter secado na contração e explodir no rompimento
    if c[-1] <= pivo or max(c[topo_i:n - 1]) > pivo:
        return None
    stop = max(fundo, c[-1] * (1 - MM_STOP_MAX))
    if stop >= c[-1]:
        return None
    return {"direcao": "alta", "stop": round(stop, 4), "alvo": round(c[-1] + MM_ALVO_R * (c[-1] - stop), 4),
            "motivo": "Contrações sucessivas com volume secando e rompimento do pivô com volume."}


# ------------------------------------------------------------------ padrões de candle (Martelo, Engolfo de Alta, Estrela Cadente)
# Regra de ouro: o padrão NUNCA ativa só pela aparência do candle. Precisa, ao mesmo tempo, de (1) o padrão medido por regras matemáticas fixas,
# (2) uma região de interesse que o jogador marcou ANTES da partida (suporte/zona de alta para comprar; resistência/zona de baixa para vender),
# (3) o candle FECHADO (o motor só entrega candles fechados) e (4) todas as proporções da carta. Sem região marcada, nada ativa.
PAD_CORPO_MAX = 0.35            # corpo relativamente pequeno: no máximo 35% da amplitude do candle
PAD_SOMBRA_X = 2.0              # sombra principal pelo menos 2 vezes o corpo
PAD_SOMBRA_OPOSTA_MAX = 0.15    # a sombra do outro lado é pequena: no máximo 15% da amplitude
PAD_STOP_FOLGA = 0.05           # o stop fica além do extremo do padrão por 5% da amplitude do padrão
PAD_ALVO_R = 2.0                # alvo inicial: risco/retorno de 2:1
REGIAO_TOL_ATR = 0.5            # tolerância da região: meio ATR (da análise) para cada lado, para o candle não precisar tocar a linha exata
REGIAO_TOL_PCT = 0.002          # ...e nunca menos que 0,2% do preço
ROTULO_REGIAO = {"suporte": "suporte", "resistencia": "resistência", "zona_alta": "zona de alta", "zona_baixa": "zona de baixa"}


def _partes(x: dict) -> tuple[float, float, float, float]:
    """(corpo, amplitude, sombra inferior, sombra superior) de um candle."""
    corpo, amp = abs(x["c"] - x["o"]), x["h"] - x["l"]
    return corpo, amp, min(x["o"], x["c"]) - x["l"], x["h"] - max(x["o"], x["c"])


def _martelo(v: list[dict]) -> dict | None:
    x = v[-1]
    corpo, amp, inf, sup = _partes(x)
    if amp <= 0 or corpo > PAD_CORPO_MAX * amp or inf < PAD_SOMBRA_X * corpo or sup > PAD_SOMBRA_OPOSTA_MAX * amp:
        return None
    if x["c"] < x["l"] + 0.5 * amp:                                  # fechamento na metade superior do candle
        return None
    return {"extremo": x["l"], "stop": x["l"] - PAD_STOP_FOLGA * amp}


def _engolfo_alta(v: list[dict]) -> dict | None:
    if len(v) < 2:
        return None
    a, b = v[-2], v[-1]
    if not (a["c"] < a["o"] and b["c"] > b["o"]):                    # anterior de baixa, atual de alta
        return None
    if not (b["o"] <= a["c"] and b["c"] >= a["o"]):                  # o corpo atual envolve por completo o corpo anterior
        return None
    extremo, topo = min(a["l"], b["l"]), max(a["h"], b["h"])
    return {"extremo": extremo, "stop": extremo - PAD_STOP_FOLGA * (topo - extremo)}


def _estrela_cadente(v: list[dict]) -> dict | None:
    x = v[-1]
    corpo, amp, inf, sup = _partes(x)
    if amp <= 0 or corpo > PAD_CORPO_MAX * amp or sup < PAD_SOMBRA_X * corpo or inf > PAD_SOMBRA_OPOSTA_MAX * amp:
        return None
    if x["c"] > x["l"] + 0.5 * amp:                                  # fechamento na metade inferior do candle
        return None
    return {"extremo": x["h"], "stop": x["h"] + PAD_STOP_FOLGA * amp}


def _tendencia(v: list[dict], alta: bool, n: int = 5) -> bool:
    """Tendência ANTES do padrão (as `n` velas anteriores): fechamento final além do inicial e a maioria dos passos no mesmo sentido."""
    if len(v) < n + 2:
        return False
    c = [x["c"] for x in v[-n - 2:-1]]
    passos = [b > a if alta else b < a for a, b in zip(c, c[1:])]
    return ((c[-1] > c[0]) if alta else (c[-1] < c[0])) and sum(passos) >= 0.6 * len(passos)


def _alta(x: dict) -> bool:
    return x["c"] > x["o"]


def _baixa(x: dict) -> bool:
    return x["c"] < x["o"]


def _forte(x: dict, f: float = 0.5) -> bool:
    corpo, amp, _, _ = _partes(x)
    return amp > 0 and corpo >= f * amp


def _stop_abaixo(vs: list[dict]) -> dict:
    lo, hi = min(x["l"] for x in vs), max(x["h"] for x in vs)
    return {"extremo": lo, "stop": lo - PAD_STOP_FOLGA * (hi - lo)}


def _stop_acima(vs: list[dict]) -> dict:
    lo, hi = min(x["l"] for x in vs), max(x["h"] for x in vs)
    return {"extremo": hi, "stop": hi + PAD_STOP_FOLGA * (hi - lo)}


def _martelo_invertido(v: list[dict]) -> dict | None:
    """Forma da estrela cadente (sombra de cima longa), mas DEPOIS de uma queda: os compradores testaram subir."""
    x = v[-1]
    corpo, amp, inf, sup = _partes(x)
    if amp <= 0 or corpo > PAD_CORPO_MAX * amp or sup < PAD_SOMBRA_X * corpo or inf > PAD_SOMBRA_OPOSTA_MAX * amp or not _tendencia(v, alta=False):
        return None
    return _stop_abaixo([x])


def _enforcado(v: list[dict]) -> dict | None:
    """Forma do martelo (sombra de baixo longa), mas DEPOIS de uma alta: os vendedores já conseguiram derrubar o preço."""
    x = v[-1]
    corpo, amp, inf, sup = _partes(x)
    if amp <= 0 or corpo > PAD_CORPO_MAX * amp or inf < PAD_SOMBRA_X * corpo or sup > PAD_SOMBRA_OPOSTA_MAX * amp or not _tendencia(v, alta=True):
        return None
    return _stop_acima([x])


def _engolfo_baixa(v: list[dict]) -> dict | None:
    if len(v) < 2:
        return None
    a, b = v[-2], v[-1]
    if not (_alta(a) and _baixa(b) and b["o"] >= a["c"] and b["c"] <= a["o"]):
        return None
    return _stop_acima([a, b])


def _penetracao(v: list[dict]) -> dict | None:
    """Linha de penetração: depois de uma vela forte de baixa, a de alta abre abaixo do fechamento dela e fecha acima da METADE do corpo (sem engolir)."""
    if len(v) < 2:
        return None
    a, b = v[-2], v[-1]
    meio = (a["o"] + a["c"]) / 2
    if not (_baixa(a) and _forte(a) and _alta(b) and b["o"] <= a["c"] and meio < b["c"] < a["o"]):
        return None
    return _stop_abaixo([a, b])


def _nuvem_negra(v: list[dict]) -> dict | None:
    """Nuvem negra: depois de uma vela forte de alta, a de baixa abre acima do fechamento dela e fecha abaixo da METADE do corpo (sem engolir)."""
    if len(v) < 2:
        return None
    a, b = v[-2], v[-1]
    meio = (a["o"] + a["c"]) / 2
    if not (_alta(a) and _forte(a) and _baixa(b) and b["o"] >= a["c"] and a["o"] < b["c"] < meio):
        return None
    return _stop_acima([a, b])


def _harami_alta(v: list[dict]) -> dict | None:
    """Harami de alta: depois de uma queda, uma vela forte de baixa e, DENTRO do corpo dela, uma pequena de alta (a queda perdeu força)."""
    if len(v) < 2:
        return None
    a, b = v[-2], v[-1]
    ca, cb = abs(a["c"] - a["o"]), abs(b["c"] - b["o"])
    if not (_baixa(a) and _forte(a, 0.6) and _alta(b) and b["o"] >= a["c"] and b["c"] <= a["o"] and cb <= 0.5 * ca and _tendencia(v[:-1], alta=False)):
        return None
    return _stop_abaixo([a, b])


def _estrela_manha(v: list[dict]) -> dict | None:
    """Estrela da manhã: vela forte de baixa, uma vela pequena embaixo (a dúvida) e uma de alta que fecha acima da metade da primeira."""
    if len(v) < 3:
        return None
    a, b, c = v[-3], v[-2], v[-1]
    ca = abs(a["c"] - a["o"])
    if not (_baixa(a) and _forte(a) and abs(b["c"] - b["o"]) <= 0.3 * ca and max(b["o"], b["c"]) <= a["c"] + 0.1 * ca
            and _alta(c) and c["c"] > (a["o"] + a["c"]) / 2):
        return None
    return _stop_abaixo([a, b, c])


def _estrela_noite(v: list[dict]) -> dict | None:
    """Estrela da noite: vela forte de alta, uma vela pequena em cima (a dúvida) e uma de baixa que fecha abaixo da metade da primeira."""
    if len(v) < 3:
        return None
    a, b, c = v[-3], v[-2], v[-1]
    ca = abs(a["c"] - a["o"])
    if not (_alta(a) and _forte(a) and abs(b["c"] - b["o"]) <= 0.3 * ca and min(b["o"], b["c"]) >= a["c"] - 0.1 * ca
            and _baixa(c) and c["c"] < (a["o"] + a["c"]) / 2):
        return None
    return _stop_acima([a, b, c])


def _tres_soldados(v: list[dict]) -> dict | None:
    """Três soldados brancos: três velas fortes de alta seguidas, cada uma abrindo dentro do corpo da anterior e fechando mais alto, quase sem sombra em cima."""
    if len(v) < 3:
        return None
    t = v[-3:]
    for k, x in enumerate(t):
        _, amp, _, sup = _partes(x)
        if not (_alta(x) and _forte(x) and sup <= 0.3 * amp):
            return None
        if k and not (t[k - 1]["o"] <= x["o"] <= t[k - 1]["c"] and x["c"] > t[k - 1]["c"]):
            return None
    return _stop_abaixo(t)


def _tres_corvos(v: list[dict]) -> dict | None:
    """Três corvos negros: três velas fortes de baixa seguidas, cada uma abrindo dentro do corpo da anterior e fechando mais baixo, quase sem sombra embaixo."""
    if len(v) < 3:
        return None
    t = v[-3:]
    for k, x in enumerate(t):
        _, amp, inf, _ = _partes(x)
        if not (_baixa(x) and _forte(x) and inf <= 0.3 * amp):
            return None
        if k and not (t[k - 1]["c"] <= x["o"] <= t[k - 1]["o"] and x["c"] < t[k - 1]["c"]):
            return None
    return _stop_acima(t)


def _lic(ideia, porque, partes, rotulos):
    return {"ideia": ideia, "porque": porque, "partes": partes, "rotulos": [{"k": k, "onde": o, "txt": t} for k, o, t in rotulos]}


# Um motor só: cada carta é só uma linha aqui (direção, onde pode ativar e o critério do candle).
PADROES = {
    "martelo": {"nome": "Martelo", "direcao": "alta", "regioes": ("suporte", "zona_alta"), "criterio": _martelo, "n": 1,
                "licao": {"ideia": "Os vendedores empurraram o preço para baixo, mas os compradores o devolveram até perto da abertura.",
                          "porque": "Num suporte, mostra que a queda perdeu força e os compradores assumiram o controle.",
                          "partes": ["Corpo pequeno no topo", "Sombra inferior de pelo menos 2× o corpo", "Quase sem sombra superior"],
                          "rotulos": [{"k": 0, "onde": "corpo", "txt": "Corpo pequeno"}, {"k": 0, "onde": "sombra_inf", "txt": "Sombra longa (≥ 2× o corpo)"}]}},
    "engolfo_alta": {"nome": "Engolfo de Alta", "direcao": "alta", "regioes": ("suporte", "zona_alta"), "criterio": _engolfo_alta, "n": 2,
                     "licao": {"ideia": "Um candle de alta cobre por inteiro o corpo do candle de baixa anterior: a força compradora engoliu a vendedora.",
                               "porque": "Num suporte, a virada em um único candle sinaliza possível reversão para cima.",
                               "partes": ["1º candle: baixa, corpo pequeno", "2º candle: alta, corpo envolve o anterior"],
                               "rotulos": [{"k": 0, "onde": "corpo", "txt": "1º: baixa"}, {"k": 1, "onde": "corpo", "txt": "2º: alta engole"}]}},
    "estrela_cadente": {"nome": "Estrela Cadente", "direcao": "baixa", "regioes": ("resistencia", "zona_baixa"), "criterio": _estrela_cadente, "n": 1,
                        "licao": {"ideia": "Os compradores empurraram o preço para cima, mas os vendedores o devolveram até perto da abertura.",
                                  "porque": "Numa resistência, mostra que a alta perdeu força e os vendedores assumiram o controle.",
                                  "partes": ["Corpo pequeno embaixo", "Sombra superior de pelo menos 2× o corpo", "Quase sem sombra inferior"],
                                  "rotulos": [{"k": 0, "onde": "corpo", "txt": "Corpo pequeno"}, {"k": 0, "onde": "sombra_sup", "txt": "Sombra longa (≥ 2× o corpo)"}]}},
    "martelo_invertido": {"nome": "Martelo Invertido", "direcao": "alta", "regioes": ("suporte", "zona_alta"), "criterio": _martelo_invertido, "n": 1,
                          "licao": _lic("Depois de uma queda, os compradores empurraram o preço para cima pela primeira vez, mesmo sem segurar a alta.",
                                        "É o primeiro sinal de que a queda pode estar acabando: vale ainda mais num suporte.",
                                        ["Vem depois de uma queda", "Corpo pequeno embaixo", "Sombra superior de pelo menos 2× o corpo"],
                                        [(0, "corpo", "Corpo pequeno"), (0, "sombra_sup", "Teste dos compradores")])},
    "enforcado": {"nome": "Enforcado", "direcao": "baixa", "regioes": ("resistencia", "zona_baixa"), "criterio": _enforcado, "n": 1,
                  "licao": _lic("Depois de uma alta, os vendedores conseguiram derrubar bem o preço durante o candle, mesmo que ele tenha voltado.",
                                "Mostra que a alta já não está tão firme: numa resistência, pode ser o fim da subida.",
                                ["Vem depois de uma alta", "Corpo pequeno no topo", "Sombra inferior de pelo menos 2× o corpo"],
                                [(0, "corpo", "Corpo pequeno"), (0, "sombra_inf", "Os vendedores apareceram")])},
    "engolfo_baixa": {"nome": "Engolfo de Baixa", "direcao": "baixa", "regioes": ("resistencia", "zona_baixa"), "criterio": _engolfo_baixa, "n": 2,
                      "licao": _lic("Um candle de baixa cobre por inteiro o corpo do candle de alta anterior: a força vendedora engoliu a compradora.",
                                    "Numa resistência, a virada em um único candle sinaliza possível reversão para baixo.",
                                    ["1º candle: alta", "2º candle: baixa, corpo envolve o anterior"],
                                    [(0, "corpo", "1º: alta"), (1, "corpo", "2º: baixa engole")])},
    "penetracao": {"nome": "Linha de Penetração", "direcao": "alta", "regioes": ("suporte", "zona_alta"), "criterio": _penetracao, "n": 2,
                   "licao": _lic("Depois de um candle forte de baixa, o seguinte abre mais baixo e mesmo assim fecha acima da metade dele.",
                                 "Os compradores recuperaram mais da metade da queda em um candle: sinal de reversão para cima.",
                                 ["1º candle: baixa forte", "2º: abre abaixo e fecha acima da metade do 1º"],
                                 [(0, "corpo", "Baixa forte"), (1, "corpo", "Passa da metade")])},
    "nuvem_negra": {"nome": "Nuvem Negra", "direcao": "baixa", "regioes": ("resistencia", "zona_baixa"), "criterio": _nuvem_negra, "n": 2,
                    "licao": _lic("Depois de um candle forte de alta, o seguinte abre mais alto e mesmo assim fecha abaixo da metade dele.",
                                  "Os vendedores devolveram mais da metade da alta em um candle: sinal de reversão para baixo.",
                                  ["1º candle: alta forte", "2º: abre acima e fecha abaixo da metade do 1º"],
                                  [(0, "corpo", "Alta forte"), (1, "corpo", "Cobre a metade")])},
    "harami_alta": {"nome": "Harami de Alta", "direcao": "alta", "regioes": ("suporte", "zona_alta"), "criterio": _harami_alta, "n": 2,
                    "licao": _lic("Depois de uma queda, um candle pequeno de alta nasce DENTRO do corpo do candle grande de baixa anterior.",
                                  "A queda perdeu força de repente: o mercado parou para pensar e pode virar para cima.",
                                  ["Vem depois de uma queda", "1º: baixa grande", "2º: alta pequena dentro do corpo do 1º"],
                                  [(0, "corpo", "Baixa grande"), (1, "corpo", "Pequeno, por dentro")])},
    "estrela_manha": {"nome": "Estrela da Manhã", "direcao": "alta", "regioes": ("suporte", "zona_alta"), "criterio": _estrela_manha, "n": 3,
                      "licao": _lic("Três candles: uma baixa forte, um candle pequeno de dúvida lá embaixo e uma alta que fecha acima da metade do primeiro.",
                                    "É a virada completa: a queda, a parada e a reação dos compradores.",
                                    ["1º: baixa forte", "2º: corpo pequeno (dúvida)", "3º: alta acima da metade do 1º"],
                                    [(0, "corpo", "Queda"), (1, "corpo", "Dúvida"), (2, "corpo", "Virada")])},
    "estrela_noite": {"nome": "Estrela da Noite", "direcao": "baixa", "regioes": ("resistencia", "zona_baixa"), "criterio": _estrela_noite, "n": 3,
                      "licao": _lic("Três candles: uma alta forte, um candle pequeno de dúvida lá em cima e uma baixa que fecha abaixo da metade do primeiro.",
                                    "É a virada completa: a alta, a parada e a reação dos vendedores.",
                                    ["1º: alta forte", "2º: corpo pequeno (dúvida)", "3º: baixa abaixo da metade do 1º"],
                                    [(0, "corpo", "Alta"), (1, "corpo", "Dúvida"), (2, "corpo", "Virada")])},
    "tres_soldados": {"nome": "Três Soldados Brancos", "direcao": "alta", "regioes": ("suporte", "zona_alta"), "criterio": _tres_soldados, "n": 3,
                      "licao": _lic("Três candles fortes de alta seguidos, cada um abrindo dentro do anterior e fechando mais alto.",
                                    "Os compradores dominaram três vezes seguidas: a alta tem força para continuar.",
                                    ["Três altas fortes seguidas", "Cada uma abre dentro do corpo da anterior", "Quase sem sombra em cima"],
                                    [(0, "corpo", "1º"), (1, "corpo", "2º"), (2, "corpo", "3º")])},
    "tres_corvos": {"nome": "Três Corvos Negros", "direcao": "baixa", "regioes": ("resistencia", "zona_baixa"), "criterio": _tres_corvos, "n": 3,
                    "licao": _lic("Três candles fortes de baixa seguidos, cada um abrindo dentro do anterior e fechando mais baixo.",
                                  "Os vendedores dominaram três vezes seguidas: a queda tem força para continuar.",
                                  ["Três baixas fortes seguidas", "Cada uma abre dentro do corpo da anterior", "Quase sem sombra embaixo"],
                                  [(0, "corpo", "1º"), (1, "corpo", "2º"), (2, "corpo", "3º")])},
}


def regioes_das_marcas(marcas: dict | None, atr: float | None, ref: float, partida: str, jog_n: int, rodada: int, criada_em: float) -> list[dict]:
    """As regiões de interesse que o jogador marcou na estratégia, já com a tolerância, prontas para serem CONGELADAS no começo do replay.
    Suporte e resistência (linhas de preço) viram uma faixa em volta da linha; zonas ficam com os limites que o jogador desenhou, também com a tolerância."""
    tol = max(REGIAO_TOL_ATR * atr if atr else 0.0, REGIAO_TOL_PCT * ref)
    out = []
    for k, n in enumerate((marcas or {}).get("niveis") or []):
        papel, pr = n.get("papel"), n.get("preco")
        if papel in ("suporte", "resistencia") and isinstance(pr, (int, float)):
            out.append({"id": f"{partida}:{jog_n}:{rodada}:n{k}", "tipo": papel, "min": round(pr - tol, 4), "max": round(pr + tol, 4),
                        "partida": partida, "criada_em": float(criada_em)})
    for k, z in enumerate((marcas or {}).get("zonas") or []):
        try:
            lo, hi = sorted((float(z["p1"]), float(z["p2"])))
        except (KeyError, TypeError, ValueError):
            continue
        out.append({"id": f"{partida}:{jog_n}:{rodada}:z{k}", "tipo": "zona_alta" if z.get("reacao") == "alta" else "zona_baixa",
                    "min": round(lo - tol, 4), "max": round(hi + tol, 4), "partida": partida, "criada_em": float(criada_em)})
    return out


def _detectar_padrao(setup_id: str, v: list[dict], regioes: list[dict] | None) -> dict | None:
    """Padrão de candle: ativa assim que ele se FORMA, em qualquer lugar do gráfico (não precisa de suporte desenhado pelo jogador).
    Se por acaso o padrão fechou numa região que o jogador marcou, ela vai junto no sinal (só informação, não é condição)."""
    spec = PADROES[setup_id]
    pad = spec["criterio"](v)
    if not pad:
        return None
    reg = next((r for r in regioes or [] if r["tipo"] in spec["regioes"] and r["min"] <= pad["extremo"] <= r["max"]), None)
    entrada, stop = v[-1]["c"], pad["stop"]
    sinal = 1 if spec["direcao"] == "alta" else -1
    risco = (entrada - stop) * sinal
    if risco <= 0:
        return None
    return {"direcao": spec["direcao"], "stop": round(stop, 4), "alvo": round(entrada + sinal * PAD_ALVO_R * risco, 4),
            "regiao": {k: reg[k] for k in ("id", "tipo", "min", "max")} if reg else None,
            "motivo": f"{spec['nome']} formado" + (f" na {ROTULO_REGIAO[reg['tipo']]} que você marcou." if reg else " no gráfico.")}


DETECTORES = {"setup_classico": _classico, "turtle_trading": _turtle, "larry_williams": _larry, "mark_minervini": _minervini, **IC.DETECTORES}


def detectar(setup_id: str, fechados: list[dict], regioes: list[dict] | None = None) -> dict | None:
    """Sinal do ÚLTIMO candle fechado da lista ({'direcao', 'motivo'}) ou None. Só olha para trás: não há como enxergar o futuro daqui.
    `regioes`: as regiões de interesse congeladas do jogador (só os padrões de candle usam; sem elas, esses nunca ativam)."""
    if not fechados:
        return None
    if setup_id in PADROES:
        return _detectar_padrao(setup_id, fechados, regioes)
    fn = DETECTORES.get(setup_id)
    return fn(fechados) if fn else None


# ------------------------------------------------------------------ catálogo (uma pasta por setup)
def _ler_um(pasta: str) -> dict:
    id_ = os.path.basename(pasta)
    with open(os.path.join(pasta, "setup.json"), encoding="utf-8") as f:
        d = json.load(f)
    if d.get("id") != id_:
        raise ErroSetup(f"{id_}/setup.json: o id precisa ser igual ao nome da pasta.")
    if id_ not in DETECTORES and id_ not in PADROES:
        raise ErroSetup(f"{id_}: não há detector para este setup.")
    if not str(d.get("nome") or "").strip():
        raise ErroSetup(f"{id_}: falta o nome.")
    a = d.get("assets") or {}

    def existe(nome):
        return bool(nome) and os.path.isfile(os.path.join(pasta, str(nome)))
    assets = {s: (f"assets/setups/{id_}/{a[s]}" if existe(a.get(s)) else None) for s in SLOTS}
    assets["efeitos"] = [f"assets/setups/{id_}/{n}" for n in (a.get("efeitos") or []) if existe(n)]
    cores = {"principal": "#8FB4F0", "brilho": "#FFFFFF", **(d.get("cores") or {})}
    c = d.get("carta") or {}
    carta = {k: str(c.get(k) or "")[:n] for k, n in LIMITES_CARTA.items()}      # textos curtos que cabem nos painéis da carta (frente e verso)
    return {"id": id_, "nome": str(d["nome"]).strip(), "resumo": str(d.get("resumo") or ""),
            "caracteristicas": [str(x) for x in d.get("caracteristicas") or []], "indicadores": [str(x) for x in d.get("indicadores") or []],
            "regra": {"compra": str((d.get("regra") or {}).get("compra") or ""), "venda": str((d.get("regra") or {}).get("venda") or "")},
            "fonte_regra": str(d.get("fonte_regra") or ""), "saida": str(d.get("saida") or ""),
            "tipo": str(d.get("tipo") or "estrategia"), "direcao": str(d.get("direcao") or "compra"), "regiao": str(d.get("regiao") or "Qualquer região"),
            "subtitulo": str(d.get("subtitulo") or ""), "stop_texto": str(d.get("stop_texto") or ""), "alvo_texto": str(d.get("alvo_texto") or ""), "cores": cores, "carta": carta, "assets": assets, "provisorio": not (assets["carta"] and assets["ativacao"])}


@functools.lru_cache(maxsize=1)
def catalogo() -> tuple[dict, ...]:
    """Todos os setups do jogo, na ordem da liga que os abre e do nome. Lê as pastas uma vez; `recarregar()` lê de novo."""
    if not os.path.isdir(PASTA):
        return ()
    itens = [_ler_um(os.path.join(PASTA, n)) for n in sorted(os.listdir(PASTA)) if os.path.isfile(os.path.join(PASTA, n, "setup.json"))]
    return tuple(sorted(itens, key=lambda s: (int(s.get("liga", LIGA_SETUP.get(s["id"], 0))), s["nome"])))


def recarregar() -> None:
    catalogo.cache_clear()


def info(setup_id: str) -> dict | None:
    return next((s for s in catalogo() if s["id"] == setup_id), None)


# ------------------------------------------------------------------ coleção de uma pessoa
def colecao_vazia() -> dict:
    return {"v": 1, "itens": {}, "equipados": [], "ids": [], "log": [], "est": {}, "est_pids": [], "frag": {}, "nv": {}, "mig2": 1,
            "decks": [[] for _ in range(DECKS_MAX)], "deck_ativo": 0, "pedido": None, "pedido_ult": None, "doa": {"dia": "", "n": 0}, "doados": 0, "recebidos": 0,
            "troca": None}


IDS_MAX, LOG_MAX = 500, 100
DECKS_MAX = 3          # decks salvos (como no Clash): o ativo é sempre o de `equipados`; trocar de deck só muda quais cartas vão para a partida

# Setups se liberam juntando FRAGMENTOS (baús e partidas online). Cada liga abre os fragmentos de setups novos. True = tudo liberado (desliga o sistema).
LIBERAR_TODOS = False
INICIAIS = ("martelo", "setup_classico", "ind_mm_cruzamento")                               # todo mundo começa com 1 padrão de candle, 1 estratégia e 1 indicador
# Os cofres dão as próprias CARTAS de setup (não fragmentos): a 1ª carta libera o setup; as repetidas sobem o nível.
# (O campo continua se chamando "frag" no banco: agora conta cartas.)
# Cartas repetidas e Ticker Coins para subir do nível 1→2, 2→3, 3→4 e 4→5, iguais para todas (as cartas não têm raridade). Valores provisórios: o balanceamento da economia fica para o fim do app.
CARTAS_NIVEL = (10, 20, 40, 80)
TC_NIVEL = (10, 25, 50, 100)
FRAG_BAU = 5                                                           # cartas por cofre
FRAG_VITORIA, FRAG_EMPATE = 0, 0                                       # a partida não dá cartas: a vitória dá o cofre
CHANCE_MAIS_PERTO = 0.5                                                # proteção contra azar: metade das vezes vai para o que está mais perto de liberar
# liga (0 Bronze .. 5 Lenda) a partir da qual os fragmentos de cada setup começam a cair. Setup novo pode trazer "liga" no setup.json.
LIGA_SETUP = {"martelo": 0, "setup_classico": 0, "estrela_cadente": 0, "martelo_invertido": 0, "enforcado": 0,
              "engolfo_alta": 1, "engolfo_baixa": 1, "penetracao": 1, "nuvem_negra": 1, "larry_williams": 1,
              "harami_alta": 2, "estrela_manha": 2, "estrela_noite": 2, "mark_minervini": 2,
              "turtle_trading": 3, "tres_soldados": 4, "tres_corvos": 4,
              # indicadores
              "ind_mm_cruzamento": 0, "ind_ifr": 0, "ind_tendencia": 1, "ind_vwap": 1, "ind_volume": 2, "ind_adx": 2,
              "ind_macd": 3, "ind_obv": 3, "ind_ichimoku": 4, "ind_fibonacci": 4, "ind_poc": 5, "ind_gap": 5}


def tem(doc: dict, setup_id: str) -> bool:
    """O jogador pode usar este setup? (liberado para todos, inicial, ou já liberado na coleção.)"""
    return bool(info(setup_id)) and (LIBERAR_TODOS or setup_id in INICIAIS or setup_id in doc["itens"])


def liga_de(setup_id: str) -> int:
    i = info(setup_id) or {}
    return int(i.get("liga", LIGA_SETUP.get(setup_id, 0)))


def custo(setup_id: str) -> int:
    """Cartas para liberar: a primeira carta que chega já libera o setup (como no Clash)."""
    return 1


NIVEL_MAX = 5          # nível da carta (1..5): moldura, estrelas e o bônus de nível (setups_vivo.bonus_cartas: +1% por nível)


def nivel(doc: dict, setup_id: str) -> int:
    return max(1, min(NIVEL_MAX, int(doc.get("nv", {}).get(setup_id, 1))))


def custo_nivel(setup_id: str, nv: int) -> int | None:
    """Cartas para subir do nível `nv` para o próximo (None no máximo)."""
    return None if nv >= NIVEL_MAX else CARTAS_NIVEL[nv - 1]


def tc_nivel(setup_id: str, nv: int) -> int | None:
    """Ticker Coins para subir do nível `nv` para o próximo (None no máximo)."""
    return None if nv >= NIVEL_MAX else TC_NIVEL[nv - 1]


def pronta(doc: dict, sid: str) -> bool:
    """A carta já tem cartas repetidas para subir de nível? (Quem evolui é o jogador, no botão EVOLUIR.)"""
    c = custo_nivel(sid, nivel(doc, sid))
    return tem(doc, sid) and c is not None and int(doc["frag"].get(sid, 0)) >= c


def pode_evoluir(doc: dict, sid: str) -> int:
    """Confere se a carta pode subir de nível e devolve quantas cartas ela gasta. Não muda nada."""
    if not tem(doc, sid):
        raise ErroSetup("Você ainda não tem esta carta.")
    nv = nivel(doc, sid)
    c = custo_nivel(sid, nv)
    if c is None:
        raise ErroSetup("Esta carta já está no nível máximo.")
    if int(doc["frag"].get(sid, 0)) < c:
        raise ErroSetup("Ainda faltam cartas para evoluir.")
    return c


def evoluir(doc: dict, sid: str, agora_iso: str) -> dict:
    """Sobe a carta UM nível, gastando as cartas repetidas. As Ticker Coins (tc_nivel) são cobradas por quem chama (setups_dados.evoluir)."""
    c, nv = pode_evoluir(doc, sid), nivel(doc, sid)
    doc["frag"][sid] = int(doc["frag"][sid]) - c
    doc.setdefault("nv", {})[sid] = nv + 1
    _registrar(doc, "evoluiu", agora_iso, setup=sid, nivel=nv + 1)
    return {"id": sid, "nivel": nv + 1}


def _completa(doc: dict, sid: str) -> bool:
    """As cópias guardadas já bastam para chegar ao nível máximo: a carta não precisa receber mais."""
    return int(doc["frag"].get(sid, 0)) >= sum(custo_nivel(sid, n) or 0 for n in range(nivel(doc, sid), NIVEL_MAX))


def dar_fragmentos(doc: dict, seed: str, n: int, liga: int, origem: str, agora_iso: str) -> dict | None:
    """Entrega `n` fragmentos a UM setup que a liga da pessoa já abre. Prioriza os ainda bloqueados (metade das vezes o mais perto de liberar);
    sem bloqueados, vão para os já liberados (cópias para evoluir). Completa o custo → libera. Determinístico pela semente."""
    if n <= 0:
        return None
    abertos = [s["id"] for s in catalogo() if liga_de(s["id"]) <= liga and s["id"] not in INICIAIS]
    bloq = sorted(x for x in abertos if x not in doc["itens"])
    pool = bloq or sorted(set(abertos) | {x for x in INICIAIS if info(x)})
    pool = [x for x in pool if not _completa(doc, x)] if not bloq else pool
    if not pool:
        return None
    rng = C._rng("frag|" + seed)
    if bloq and rng.random() < CHANCE_MAIS_PERTO:
        sid = rng.choice(bloq)                                          # carta nova (ainda não liberada)
    else:
        sid = rng.choice(pool)
    doc["frag"][sid] = int(doc["frag"].get(sid, 0)) + int(n)
    liberou = False
    if not tem(doc, sid) and doc["frag"][sid] >= custo(sid):
        doc["frag"][sid] -= custo(sid)                                  # o que sobra já conta para o nível
        conquistar(doc, sid, origem, agora_iso)
        liberou = True
    _registrar(doc, "fragmentos", agora_iso, setup=sid, n=int(n), origem=origem)
    nv = nivel(doc, sid)
    alvo = custo(sid) if sid not in doc["itens"] and sid not in INICIAIS else custo_nivel(sid, nv)
    return {"id": sid, "n": int(n), "frag": doc["frag"][sid], "custo": alvo or 0, "liberou": liberou,
            "nivel": nv, "subiu_nivel": False, "pronta": pronta(doc, sid), "dono": tem(doc, sid)}
MAX_EQUIPADOS = 3      # cada jogador usa 3 cartas ao mesmo tempo, de qualquer tipo (padrão de candle, estratégia ou indicador)


def _tipo(setup_id: str) -> str:
    i = info(setup_id)
    t = (i or {}).get("tipo")
    return t if t in ("candle", "indicador") else "estrategia"


def normalizar(doc) -> dict:
    d = colecao_vazia()
    if isinstance(doc, dict) and doc.get("v") == 1:
        d["itens"] = {str(k): dict(v) for k, v in (doc.get("itens") or {}).items() if isinstance(v, dict)}      # o que foi conquistado nunca sai
        d["frag"] = {str(k): max(0, int(v)) for k, v in (doc.get("frag") or {}).items() if isinstance(v, (int, float)) and info(str(k))}
        d["nv"] = {str(k): max(1, min(NIVEL_MAX, int(v))) for k, v in (doc.get("nv") or {}).items() if isinstance(v, (int, float)) and info(str(k))}
        bruto = doc.get("equipados")
        if bruto is None:
            bruto = [doc.get("equipado")]                                                                          # formato antigo (um só)
        if not doc.get("mig2"):        # quando tudo era liberado: quem já usava um setup (equipado ou com ativações) fica com ele para sempre
            usados = [x for x in (bruto if isinstance(bruto, list) else []) if isinstance(x, str)]
            usados += [k for k, e in (doc.get("est") or {}).items() if isinstance(e, dict) and int(e.get("ativacoes") or 0) > 0]
            for x in usados:
                if info(x) and x not in d["itens"] and x not in INICIAIS:
                    d["itens"][x] = {"desde": None, "origem": "ja_usava"}
        d["equipados"] = _deck_valido(d, bruto)
        try:
            d["deck_ativo"] = max(0, min(DECKS_MAX - 1, int(doc.get("deck_ativo") or 0)))
        except (TypeError, ValueError):
            d["deck_ativo"] = 0
        brutos = doc.get("decks") if isinstance(doc.get("decks"), list) else []
        d["decks"] = [_deck_valido(d, brutos[i] if i < len(brutos) else []) for i in range(DECKS_MAX)]
        d["decks"][d["deck_ativo"]] = list(d["equipados"])                                                          # o deck ativo é o que está equipado
        p = doc.get("pedido")
        if isinstance(p, dict) and info(str(p.get("sid"))) and isinstance(p.get("id"), str):
            d["pedido"] = {"id": p["id"], "sid": str(p["sid"]), "cla": str(p.get("cla") or ""), "desde": str(p.get("desde") or ""),
                           "max": max(0, int(p.get("max") or 0)), "rec": max(0, int(p.get("rec") or 0))}
        d["pedido_ult"] = doc.get("pedido_ult") if isinstance(doc.get("pedido_ult"), str) else None
        a = doc.get("doa") if isinstance(doc.get("doa"), dict) else {}
        d["doa"] = {"dia": str(a.get("dia") or ""), "n": max(0, int(a.get("n") or 0))}
        d["doados"], d["recebidos"] = max(0, int(doc.get("doados") or 0)), max(0, int(doc.get("recebidos") or 0))
        t = doc.get("troca")
        if isinstance(t, dict) and isinstance(t.get("id"), str) and info(str(t.get("da"))) and info(str(t.get("quer"))):
            d["troca"] = {k: str(t.get(k) or "") for k in ("id", "da", "quer", "cla", "desde")}
        d["ids"] = list(doc.get("ids") or [])[-IDS_MAX:]
        d["log"] = list(doc.get("log") or [])[:LOG_MAX]
        d["est"] = _est_limpa(doc.get("est"))
        d["est_pids"] = [str(x) for x in (doc.get("est_pids") or [])][-EST_PIDS_MAX:]
    return d


def _deck_valido(d: dict, bruto) -> list:
    eqs = []
    for x in bruto if isinstance(bruto, list) else []:
        if isinstance(x, str) and tem(d, x) and x not in eqs:      # só o que existe e o jogador pode usar (qualquer tipo)
            eqs.append(x)
    return eqs[:MAX_EQUIPADOS]


def trocar_deck(doc: dict, n: int, agora_iso: str) -> dict:
    """Troca o deck ativo (0..DECKS_MAX-1): o atual fica salvo como está e as cartas do deck escolhido passam a ser as equipadas."""
    if not isinstance(n, int) or isinstance(n, bool) or not 0 <= n < DECKS_MAX:
        raise ErroSetup("Deck inválido.")
    doc.setdefault("decks", [[] for _ in range(DECKS_MAX)])
    doc["decks"][doc.get("deck_ativo", 0)] = list(doc["equipados"])
    if n != doc.get("deck_ativo", 0):
        doc["deck_ativo"] = n
        doc["equipados"] = _deck_valido(doc, doc["decks"][n])
        doc["decks"][n] = list(doc["equipados"])
        _registrar(doc, "deck", agora_iso, n=n)
    return {"equipados": list(doc["equipados"]), "deck_ativo": n}


# ------------------------------------------------------------------ doação de fragmentos no clã (como os pedidos de cartas do Clash)
# Os limites ficam aqui para o balanceamento final da economia.
DOACAO_PEDIDO = 10                                                       # quantas cartas cabem em um pedido
DOACAO_INTERVALO_H = 8                                                  # um pedido novo a cada 8 h
DOACAO_DIA_MAX = 20                                                     # cada pessoa doa até 20 fragmentos por dia


def _horas_desde(iso_a: str | None, iso_b: str) -> float:
    from datetime import datetime
    try:
        return (datetime.fromisoformat(iso_b[:19]) - datetime.fromisoformat(str(iso_a)[:19])).total_seconds() / 3600
    except (TypeError, ValueError):
        return 1e9


def pode_pedir_em(doc: dict, agora_iso: str) -> float:
    """Horas que faltam para poder pedir de novo (0 = já pode)."""
    return max(0.0, DOACAO_INTERVALO_H - _horas_desde(doc.get("pedido_ult"), agora_iso))


def pedir(doc: dict, sid: str, clan_id: str, pid: str, agora_iso: str) -> dict:
    """Abre um pedido de fragmentos de uma carta que a pessoa tem (e que ainda não está no nível máximo)."""
    if not info(sid):
        raise ErroSetup("Setup desconhecido.")
    if not tem(doc, sid):
        raise ErroSetup("Só dá para pedir uma carta que você já tem.")
    if nivel(doc, sid) >= NIVEL_MAX:
        raise ErroSetup("Esta carta já está no nível máximo.")
    falta = pode_pedir_em(doc, agora_iso)
    if falta > 0:
        raise ErroSetup(f"Você pode fazer outro pedido em {max(1, round(falta))} h.")
    doc["pedido"] = {"id": pid, "sid": sid, "cla": clan_id, "desde": agora_iso, "max": DOACAO_PEDIDO, "rec": 0}
    doc["pedido_ult"] = agora_iso
    _registrar(doc, "pedido", agora_iso, setup=sid)
    return dict(doc["pedido"])


def doar(doador: dict, recebe: dict, pedido_id: str, clan_id: str, agora_iso: str) -> dict:
    """Passa 1 fragmento de quem doa para quem pediu. Quem doa precisa ter pelo menos 1 fragmento desta carta guardado. Altera os dois documentos."""
    p = recebe.get("pedido")
    if not p or p["id"] != pedido_id or p["cla"] != clan_id:
        raise ErroSetup("Este pedido não existe mais.")
    if p["rec"] >= p["max"]:
        raise ErroSetup("Este pedido já foi completado.")
    sid, dia = p["sid"], agora_iso[:10]
    if doador["doa"]["dia"] != dia:
        doador["doa"] = {"dia": dia, "n": 0}
    if doador["doa"]["n"] >= DOACAO_DIA_MAX:
        raise ErroSetup(f"Você já doou {DOACAO_DIA_MAX} cartas hoje. Volte amanhã!")
    if int(doador["frag"].get(sid, 0)) < 1:
        raise ErroSetup("Você não tem cartas repetidas desta para doar.")
    doador["frag"][sid] = int(doador["frag"][sid]) - 1
    doador["doa"]["n"] += 1
    doador["doados"] = int(doador.get("doados") or 0) + 1
    _registrar(doador, "doou", agora_iso, setup=sid)
    recebe["frag"][sid] = int(recebe["frag"].get(sid, 0)) + 1
    p["rec"] += 1
    recebe["recebidos"] = int(recebe.get("recebidos") or 0) + 1
    return {"sid": sid, "rec": p["rec"], "max": p["max"], "pronta": pronta(recebe, sid), "doados_hoje": doador["doa"]["n"]}


# ------------------------------------------------------------------ troca de cartas no clã: 1 por 1, só cartas repetidas
TROCA_HORAS = 24                                                         # sem ninguém aceitar, a proposta sai e a carta volta


def pode_receber(doc: dict, sid: str, liga: int) -> bool:
    """Carta que a pessoa já tem, ou nova de uma liga que ela já alcançou (a troca não pula a liga, como nos cofres)."""
    return bool(info(sid)) and (tem(doc, sid) or liga_de(sid) <= liga)


def _receber(doc: dict, sid: str, agora_iso: str) -> bool:
    """Entrega 1 carta. A primeira de uma carta nova libera o setup. Devolve se liberou."""
    if tem(doc, sid):
        doc["frag"][sid] = int(doc["frag"].get(sid, 0)) + 1
        return False
    conquistar(doc, sid, "troca", agora_iso)
    return True


def opcoes_troca(doc: dict, liga: int) -> dict:
    """O que dá para oferecer (repetidas) e o que dá para querer (o que ainda sobe de nível ou é novo)."""
    ids = [s["id"] for s in catalogo()]
    return {"dar": [x for x in ids if int(doc["frag"].get(x, 0)) > 0], "querer": [x for x in ids if pode_receber(doc, x, liga) and nivel(doc, x) < NIVEL_MAX]}


def propor_troca(doc: dict, da: str, quer: str, clan_id: str, tid: str, liga: int, agora_iso: str) -> dict:
    """Abre a proposta. A carta oferecida sai das repetidas e fica guardada nela até alguém aceitar, a pessoa cancelar ou o prazo acabar."""
    if doc.get("troca"):
        raise ErroSetup("Você já tem uma proposta aberta. Cancele a atual para fazer outra.")
    if not info(da) or not info(quer):
        raise ErroSetup("Carta desconhecida.")
    if da == quer:
        raise ErroSetup("Escolha duas cartas diferentes.")
    if int(doc["frag"].get(da, 0)) < 1:
        raise ErroSetup("Você não tem carta repetida desta para trocar.")
    if not pode_receber(doc, quer, liga):
        raise ErroSetup("Esta carta abre em uma liga mais alta.")
    if nivel(doc, quer) >= NIVEL_MAX:
        raise ErroSetup("Sua carta já está no nível máximo.")
    doc["frag"][da] = int(doc["frag"][da]) - 1
    doc["troca"] = {"id": tid, "da": da, "quer": quer, "cla": clan_id, "desde": agora_iso}
    _registrar(doc, "troca_proposta", agora_iso, setup=da, quer=quer)
    return dict(doc["troca"])


def cancelar_troca(doc: dict) -> bool:
    """Fecha a proposta e devolve a carta guardada."""
    t = doc.get("troca")
    if not t:
        return False
    doc["frag"][t["da"]] = int(doc["frag"].get(t["da"], 0)) + 1
    doc["troca"] = None
    return True


def vencer_troca(doc: dict, agora_iso: str) -> bool:
    """Passou do prazo: a carta volta."""
    t = doc.get("troca")
    return bool(t) and _horas_desde(t["desde"], agora_iso) >= TROCA_HORAS and cancelar_troca(doc)


def aceitar_troca(dono: dict, eu: dict, tid: str, clan_id: str, liga_eu: int, agora_iso: str) -> dict:
    """Fecha a troca: `eu` dá a carta pedida e leva a oferecida. Altera os dois documentos."""
    t = dono.get("troca")
    if not t or t["id"] != tid or t["cla"] != clan_id:
        raise ErroSetup("Esta proposta não existe mais.")
    if int(eu["frag"].get(t["quer"], 0)) < 1:
        raise ErroSetup("Você não tem carta repetida desta para trocar.")
    if not pode_receber(eu, t["da"], liga_eu):
        raise ErroSetup("A carta oferecida abre em uma liga mais alta que a sua.")
    dono["troca"] = None
    eu["frag"][t["quer"]] = int(eu["frag"][t["quer"]]) - 1
    r = {"dei": t["quer"], "recebi": t["da"], "liberou": _receber(eu, t["da"], agora_iso), "liberou_dono": _receber(dono, t["quer"], agora_iso)}
    _registrar(dono, "trocou", agora_iso, setup=t["da"], por=t["quer"])
    _registrar(eu, "trocou", agora_iso, setup=t["quer"], por=t["da"])
    return r


def _salvar_deck_ativo(doc: dict) -> None:
    if isinstance(doc.get("decks"), list) and 0 <= doc.get("deck_ativo", 0) < len(doc["decks"]):
        doc["decks"][doc["deck_ativo"]] = list(doc["equipados"])


# ------------------------------------------------------------------ estatísticas pessoais de cada setup
# Contadores por setup (só da pessoa), atualizados UMA vez por partida terminada: nada é gravado durante a partida.
EST_CAMPOS = ("ativacoes", "entradas", "recusadas", "expiradas", "com_resultado", "vitorias")
EST_PIDS_MAX = 200


def _est_limpa(bruto) -> dict:
    out = {}
    for sid, e in (bruto.items() if isinstance(bruto, dict) else ()):
        if not isinstance(e, dict) or not isinstance(sid, str):
            continue
        linha = {k: max(0, int(e.get(k) or 0)) for k in EST_CAMPOS}
        try:
            linha["soma_pct"] = round(float(e.get("soma_pct") or 0.0), 3)
        except (TypeError, ValueError):
            linha["soma_pct"] = 0.0
        try:                                                   # lucro em T$ (com as taxas) das entradas que vieram deste setup, e a melhor delas
            linha["soma_pnl"] = round(float(e.get("soma_pnl") or 0.0), 2)
            linha["melhor_pnl"] = None if e.get("melhor_pnl") is None else round(float(e["melhor_pnl"]), 2)
        except (TypeError, ValueError):
            linha["soma_pnl"], linha["melhor_pnl"] = 0.0, None
        out[sid] = linha
    return out


def registrar_estatistica(doc: dict, pid: str, linhas: list[dict]) -> bool:
    """Soma as ativações de UMA partida (uma linha por sinal: {setup, estado, pct}). Repetir a mesma partida não soma de novo. True se mudou."""
    pid = str(pid)
    if not linhas or pid in doc["est_pids"]:
        return False
    for ln in linhas:
        sid = str(ln.get("setup") or "")
        if not sid or not info(sid):
            continue
        e = doc["est"].setdefault(sid, {**{k: 0 for k in EST_CAMPOS}, "soma_pct": 0.0, "soma_pnl": 0.0, "melhor_pnl": None})
        e["ativacoes"] += 1
        estado = ln.get("estado")
        if estado == "aceito":
            e["entradas"] += 1
            pct = ln.get("pct")
            if isinstance(pct, (int, float)) and not isinstance(pct, bool):
                e["com_resultado"] += 1
                e["soma_pct"] = round(e["soma_pct"] + float(pct), 3)
                e["vitorias"] += 1 if pct > 0 else 0
                pnl = ln.get("pnl")
                if isinstance(pnl, (int, float)) and not isinstance(pnl, bool):
                    e["soma_pnl"] = round(float(e.get("soma_pnl") or 0.0) + float(pnl), 2)
                    e["melhor_pnl"] = round(float(pnl), 2) if e.get("melhor_pnl") is None else round(max(float(e["melhor_pnl"]), float(pnl)), 2)
        elif estado == "recusado":
            e["recusadas"] += 1
        elif estado == "expirado":
            e["expiradas"] += 1
    doc["est_pids"] = (doc["est_pids"] + [pid])[-EST_PIDS_MAX:]
    return True


def estatisticas(doc: dict, setup_id: str) -> dict:
    """O que a carta mostra: contadores e, com pelo menos uma entrada com resultado, a taxa de acerto e o retorno médio (% do capital) por entrada."""
    e = (doc.get("est") or {}).get(setup_id) or {}
    n = int(e.get("com_resultado") or 0)
    return {**{k: int(e.get(k) or 0) for k in EST_CAMPOS},
            "taxa": round(100 * int(e.get("vitorias") or 0) / n) if n else None,
            "retorno_medio": round(float(e.get("soma_pct") or 0.0) / n, 2) if n else None,
            "lucro_total": round(float(e.get("soma_pnl") or 0.0), 2) if n and e.get("melhor_pnl") is not None else None,      # T$; só de partidas depois que o jogo passou a guardar isto
            "melhor_entrada": e.get("melhor_pnl") if n else None}


def _registrar(doc: dict, tipo: str, agora_iso: str, **kw) -> None:
    doc["log"] = ([{"t": agora_iso, "tipo": tipo, **kw}] + doc["log"])[:LOG_MAX]


def conquistar(doc: dict, setup_id: str, origem: str, agora_iso: str) -> bool:
    """Registra o setup como conquistado. Devolve False se já era dela (nada muda): conquista é permanente e não duplica."""
    if not info(setup_id):
        raise ErroSetup("Setup desconhecido.")
    if setup_id in doc["itens"]:
        return False
    doc["itens"][setup_id] = {"desde": agora_iso, "origem": origem}
    _registrar(doc, "conquista", agora_iso, setup=setup_id, origem=origem)
    return True


def equipar(doc: dict, setup_id: str, agora_iso: str, lugar: int | None = None) -> dict:
    """Equipa um setup que a pessoa pode usar. Até 3 cartas de qualquer tipo; com o deck cheio, a mais antiga sai para a nova entrar.
    Com `lugar` (0, 1 ou 2: o monitor da mesa), entra exatamente ali; se ela já está em outro monitor, os dois trocam de lugar."""
    if not info(setup_id):
        raise ErroSetup("Setup desconhecido.")
    if not tem(doc, setup_id):
        raise ErroSetup("Você ainda não tem a carta deste setup.")
    eqs = doc["equipados"]
    if lugar is not None:
        if not isinstance(lugar, int) or isinstance(lugar, bool) or not 0 <= lugar < MAX_EQUIPADOS:
            raise ErroSetup("Lugar inválido na mesa.")
        if setup_id in eqs:
            if lugar < len(eqs):
                i = eqs.index(setup_id)
                eqs[i], eqs[lugar] = eqs[lugar], eqs[i]
        elif lugar < len(eqs):
            _registrar(doc, "desequipar", agora_iso, setup=eqs[lugar])
            eqs[lugar] = setup_id
            _registrar(doc, "equipar", agora_iso, setup=setup_id)
        else:
            eqs.append(setup_id)
            _registrar(doc, "equipar", agora_iso, setup=setup_id)
        _salvar_deck_ativo(doc)
    elif setup_id not in eqs:
        while len(doc["equipados"]) >= MAX_EQUIPADOS:
            velho = doc["equipados"].pop(0)
            _registrar(doc, "desequipar", agora_iso, setup=velho)
        doc["equipados"].append(setup_id)
        _registrar(doc, "equipar", agora_iso, setup=setup_id)
        _salvar_deck_ativo(doc)
    return {"equipados": list(doc["equipados"])}


def avisa(setup_id: str) -> tuple[bool, bool]:
    """(avisa alta?, avisa queda?) de uma carta."""
    d = (info(setup_id) or {}).get("direcao")
    return d != "venda", d != "compra"


def montar(doc: dict, agora_iso: str) -> dict:
    """MONTAR PARA MIM: as 3 cartas de maior nível (no empate, a de mais acerto), desde que a mesa avise alta E queda sempre que der."""
    def nota(sid: str) -> tuple:
        return (-nivel(doc, sid), -(estatisticas(doc, sid)["taxa"] or 0), sid)
    minhas = sorted((s["id"] for s in catalogo() if tem(doc, s["id"])), key=nota)
    mesa = minhas[:MAX_EQUIPADOS]
    for lado in (0, 1):
        if mesa and not any(avisa(x)[lado] for x in mesa):
            nova = next((x for x in minhas if avisa(x)[lado]), None)
            if nova:                                                    # todas da mesa só avisam o outro lado: sai a pior delas
                mesa = mesa[:MAX_EQUIPADOS - 1] + [nova]
    if set(mesa) != set(doc["equipados"]):
        doc["equipados"] = mesa
        _registrar(doc, "montar", agora_iso)
        _salvar_deck_ativo(doc)
    return {"equipados": list(doc["equipados"])}


def desequipar(doc: dict, setup_id: str, agora_iso: str) -> dict:
    if setup_id in doc["equipados"]:
        doc["equipados"].remove(setup_id)
        _registrar(doc, "desequipar", agora_iso, setup=setup_id)
        _salvar_deck_ativo(doc)
    return {"equipados": list(doc["equipados"])}
