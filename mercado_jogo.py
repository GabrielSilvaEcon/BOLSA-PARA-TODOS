"""Mercado do jogo: TODOS os gráficos que o jogador opera (Batalha, X1, Guerra de Clãs, Ao vivo, tutorial e Treino) nascem aqui.

Nada vem de bolsa, corretora ou site de cotação: os preços são SIMULADOS por regras próprias e as empresas e moedas são inventadas. O app sempre diz isso.

São duas fontes:
· `partida(semente)`: um trecho fechado (histórico + replay) para uma partida. A semente é sorteada pelo servidor, tem 62 bits e só existe na linha da
  partida: o código é público, então uma semente curta deixaria alguém reconstruir o futuro por tentativa.
· o mercado contínuo das moedas (`segundos`, `candles`, `preco`): anda o tempo todo, igual para todo mundo, e é usado na Guerra e no Ao vivo. O preço de
  cada segundo sai de um segredo guardado no banco (`config_sistema`); quem não tem o segredo não sabe o que vem depois. Nada além de "agora" é entregue.

O preço não tem lado preferido: a chance de subir e de cair é a mesma em todo instante do mercado contínuo.
"""
from __future__ import annotations

import functools
import hashlib
import math
import random
import secrets
import threading
import time
from collections import OrderedDict
from datetime import datetime, timedelta, timezone

FONTE = "Gráfico simulado pelo jogo (empresas e moedas fictícias)"

# código -> (nome, setor, quanto costuma mexer num dia). Nomes inventados: não são empresas de verdade.
EMPRESAS = {
    "ZUVAR": ("Zuvara Energia", "Energia", 0.016), "QORVI": ("Banco Quorvia", "Bancos", 0.015), "LMBRX": ("Lumbrix Tecnologia", "Tecnologia", 0.026),
    "PMPLN": ("Pampolim Alimentos", "Alimentos", 0.016), "TREVA": ("Trevaltus Mineração", "Mineração", 0.021), "BRZNT": ("Brizanto Aviação", "Aviação", 0.028),
    "MOXIR": ("Moxirela Varejo", "Varejo", 0.027), "FRVNZ": ("Farvenza Saúde", "Saúde", 0.018), "KALDR": ("Kaldrosa Cafés", "Agro", 0.019),
    "VNTRK": ("Vintrako Aço", "Siderurgia", 0.023), "OBLVR": ("Oblivarim Seguros", "Seguros", 0.014), "NAURL": ("Naurelim Logística", "Logística", 0.020),
    "GOTUM": ("Gotumba Combustíveis", "Petróleo", 0.020), "ZMBRL": ("Zumbrelo Telecom", "Telecom", 0.013), "TJLIM": ("Tijolindo Construções", "Construção", 0.024),
    "FLHRM": ("Folharim Papel", "Papel", 0.018),
}
# código -> (nome, preço de partida, quanto costuma mexer num dia)
MOEDAS = {"NVRM": ("Nuvorim", 41800.0, 0.028), "TRVU": ("Trovunio", 2350.0, 0.034), "LMBV": ("Lumbrava", 148.0, 0.042),
          "KZUL": ("Kazuleta", 610.0, 0.030), "PXLU": ("Pixelucho", 2.35, 0.040), "ZMBC": ("Zumbacoco", 0.182, 0.050)}
NOMES = {k: v[0] for k, v in MOEDAS.items()}


class SemDados(Exception):
    """O segredo do mercado não pôde ser lido agora (banco fora do ar)."""


def nova_semente() -> int:
    return secrets.randbits(62)


def _rng(*partes) -> random.Random:
    return random.Random(int.from_bytes(hashlib.blake2b("|".join(map(str, partes)).encode(), digest_size=16).digest(), "big"))


# ------------------------------------------------------------------ trecho de uma empresa (pregões com abertura e fechamento)
RUIDO = .35          # quanto os negócios isolados se espalham em volta do preço


def _gordo(r: random.Random) -> float:
    """Passo de caudas longas, com desvio 1: quase sempre pequeno, às vezes grande."""
    return r.gauss(0, 1) * (1.98 if r.random() < 0.12 else 0.78)


def trecho(semente, n: int, vol_dia: float, por_dia: int = 84, minutos: int = 5, preco: float | None = None, micro: int = 16) -> list[list]:
    """`n` blocos seguidos [horário, abertura, máxima, mínima, fechamento, volume]. O preço anda em passos pequenos e os blocos saem deles. Entram:
    nervosismo que vai e volta, pregão mais agitado na abertura e no fim, notícias, salto entre pregões, fases (alta, baixa, de lado) e topos e fundos
    recentes que às vezes seguram e às vezes rompem."""
    r = _rng("trecho", semente)
    x = math.log(preco or math.exp(r.uniform(math.log(9), math.log(75))))
    lento, rapido, mes = r.gauss(0, .16), 0.0, r.gauss(0, .3)
    resta, rumo, centro, fase = 0, 0.0, x, None
    chute, chute_resta, ultimo_toque = 0.0, 0, -99
    dia = datetime(2024, 3, 4, 10)
    t, k, out = dia, 0, []
    base_v, sig = math.exp(r.uniform(11, 13)), vol_dia * .88 / math.sqrt(por_dia)
    e1, e2 = .5 / por_dia, .05 / por_dia
    while len(out) < n:
        if resta <= 0:
            fase = r.choices(("alta", "baixa", "lateral", "solto"), (22, 22, 30, 26))[0]
            resta, centro = int(por_dia * r.uniform(.5, 5)) + 1, x
            rumo = {"alta": 1, "baixa": -1}.get(fase, 0) * r.uniform(.2, .7) * vol_dia / por_dia
        resta -= 1
        if k == 0 and out:                                         # salto entre um pregão e outro
            x += _gordo(r) * vol_dia * .55 * math.exp(lento + mes)
        lento += -e1 * lento + r.gauss(0, .2 * math.sqrt(2 * e1))
        rapido += -.09 * rapido + r.gauss(0, .095)
        mes += -e2 * mes + r.gauss(0, .3 * math.sqrt(2 * e2))
        z = k / por_dia
        curva = .72 + 1.15 * math.exp(-z * 9) + .45 * math.exp(-(1 - z) * 10)
        s = sig * curva * math.exp(lento + rapido + mes - .1)
        if r.random() < .4 / por_dia:                               # notícia
            x += _gordo(r) * vol_dia * .35
            rapido += .7
        d = rumo + (chute if chute_resta > 0 else 0)
        chute_resta -= 1
        if fase == "lateral":
            d += (centro - x) * 1.6 / por_dia
        if out:                                                     # quem compra e quem vende não estão no mesmo centavo
            x += r.gauss(0, s * .16) + r.choice((-1, 0, 1)) * .01 / math.exp(x)
        ini = h = l = x
        passo = s / math.sqrt(micro)
        for _ in range(micro):
            x += d / micro + passo * _gordo(r)
            y = x + r.gauss(0, s * RUIDO)                          # negócios isolados um pouco fora do preço: é o que faz as sombras
            h, l = max(h, y), min(l, y)
        x += r.gauss(0, s * RUIDO)                                  # o último negócio também
        h, l = max(h, x), min(l, x)
        jan = out[-por_dia * 2:-6]
        if len(jan) > 40 and len(out) - ultimo_toque > 18:
            for nivel, lado in ((max(b[2] for b in jan), 1), (min(b[3] for b in jan), -1)):
                if abs(x - math.log(nivel)) < s * .8:
                    ultimo_toque, segura = len(out), r.random() < .53
                    chute, chute_resta = (-lado if segura else lado) * s * r.uniform(.1, .4), r.randint(4, 18)
                    if not segura:
                        rapido += .25
        o, c, alto, baixo = (max(.01, round(math.exp(y), 2)) for y in (ini, x, h, l))
        v = base_v * curva ** 1.3 * math.exp(1.1 * rapido + .7 * (lento + mes) + r.gauss(0, .35)) * (1 + 1.2 * abs(x - ini) / s)
        out.append([t, o, max(alto, o, c), min(baixo, o, c), c, float(int(v))])
        k, t = k + 1, t + timedelta(minutes=minutos)
        if k == por_dia:
            k, dia = 0, dia + timedelta(days=1)
            while dia.weekday() > 4:
                dia += timedelta(days=1)
            t = dia
    return out


def juntar(b: list[list], n: int) -> list[list]:
    """Blocos maiores: cada um é a soma exata de `n` menores."""
    return [[g[0][0], g[0][1], max(x[2] for x in g), min(x[3] for x in g), g[-1][4], sum(x[5] for x in g)]
            for g in (b[i:i + n] for i in range(0, len(b) - n + 1, n))]


def _vela(b: list) -> dict:
    return {"t": b[0].isoformat(timespec="minutes"), "o": b[1], "h": b[2], "l": b[3], "c": b[4], "v": b[5]}


def empresa_da(semente) -> str:
    return _rng("empresa", semente).choice(sorted(EMPRESAS))


def partida(semente: int) -> dict:
    """Cenário completo da partida de 15 minutos: 300 candles de histórico e 36 de replay, cada um formado por 3 passos de 5 minutos.
    O replay começa na abertura de um pregão. A mesma semente dá sempre o mesmo cenário."""
    cod = empresa_da(semente)
    nome, _, vol = EMPRESAS[cod]
    ini = 11 * 84                                                   # 11 pregões de histórico (924 passos = 308 candles; valem os últimos 300)
    b = trecho(semente, ini + 108, vol * math.exp(_rng("vol", semente).gauss(0, .2)))
    hist, rep = juntar(b[:ini], 3)[-300:], b[ini:]
    return {"id": f"SIM-{hashlib.sha256(f'partida|{semente}'.encode()).hexdigest()[:16]}", "ticker": cod, "nome": nome, "tf": "15m", "corrida": "rapida", "sub": "5m",
            "demo": True, "fonte": FONTE, "n_analise": 300, "candles": [_vela(x) for x in hist + rep], "grupo": [k // 3 for k in range(108)],
            "velas_t": [rep[k][0].isoformat(timespec="minutes") for k in range(0, 108, 3)]}


def diario(semente, cod: str, n: int) -> list[dict]:
    """`n` candles diários de uma empresa (Treino)."""
    return [_vela(x) for x in juntar(trecho(semente, n * 7, EMPRESAS[cod][2], por_dia=7, minutos=60, micro=10), 7)]


# ------------------------------------------------------------------ mercado contínuo das moedas (24 horas, igual para todos)
CHAVE_SEGREDO = "mercado_jogo"
EPOCA = int(datetime(2026, 1, 1, tzinfo=timezone.utc).timestamp())   # o mercado das moedas nasce aqui
HORA = 3600
INTERVALOS = {"1m": 60, "5m": 300, "15m": 900, "1h": 3600}
N_MIN, N_MAX = 30, 500
VOLTA = 1 / (24 * 90)                 # puxão de volta ao preço de partida, por hora: em meses, para nenhuma moeda ir a zero nem ao infinito
_trava = threading.RLock()
_segredos: dict = {}
_cadeia: dict = {}                    # (segredo, moeda) -> [log-preço no início de cada hora], [nervosismo de cada hora], [desvio de cada hora]
_horas: OrderedDict = OrderedDict()   # (segredo, moeda, hora) -> preços de cada segundo (3601 pontos)
_minutos: OrderedDict = OrderedDict() # (segredo, moeda, hora) -> 60 candles de 1 minuto


def _segredo() -> str:
    """O segredo do mercado, criado uma vez e guardado no banco. Nunca sai do servidor."""
    import banco
    k = banco.ident_bd()
    s = _segredos.get(k)
    if s:
        return s
    try:
        s = (banco.cfg_ler(CHAVE_SEGREDO) or {}).get("s")
        if not s:
            import wallet_game as WG
            with WG.trava("__mercado_jogo__", espera=10.0):
                s = (banco.cfg_ler(CHAVE_SEGREDO) or {}).get("s")
                if not s:
                    s = secrets.token_hex(32)
                    banco.cfg_gravar(CHAVE_SEGREDO, {"s": s})
    except Exception as e:
        raise SemDados("o mercado do jogo não respondeu") from e
    _segredos[k] = s
    return s


def _rs(*partes):
    """Gerador do numpy com sequência congelada (RandomState), semeado pelo segredo."""
    import numpy as np
    d = hashlib.blake2b("|".join(map(str, partes)).encode(), digest_size=32).digest()
    return np.random.RandomState(np.frombuffer(d, dtype=np.uint32))


def _ate_hora(s: str, moeda: str, h: int) -> tuple[list, list, list]:
    """Preço no começo de cada hora, da época até a hora `h` + 1. Cresce um dia por vez."""
    c = _cadeia.setdefault((s, moeda), ([math.log(MOEDAS[moeda][1])], [], []))
    px, nerv, desvio = c
    base = MOEDAS[moeda][2] / math.sqrt(24)
    while len(px) < h + 3:
        dia = len(desvio) // 24
        r = _rs(s, moeda, "dia", dia)
        z, w = r.standard_normal(24), r.standard_normal(24)
        for i in range(24):
            a = nerv[-1] if nerv else 0.0
            nerv.append(a * .94 + .13 * w[i])                      # agitação e calmaria em ondas de horas e dias
            desvio.append(base * math.exp(nerv[-1] - .06))
            px.append(px[-1] + (math.log(MOEDAS[moeda][1]) - px[-1]) * VOLTA + desvio[-1] * z[i])
    return c


def _pontos(s: str, moeda: str, h: int):
    """Preço em cada segundo da hora `h` (3601 pontos, o último é o começo da hora seguinte)."""
    import numpy as np
    k = (s, moeda, h)
    with _trava:
        if k in _horas:
            _horas.move_to_end(k)
            return _horas[k]
        px, nerv, desvio = _ate_hora(s, moeda, h)
        a, b, d, na, nb = px[h], px[h + 1], desvio[h], nerv[h], nerv[h + 1]
    r = _rs(s, moeda, "hora", h)
    tempo = np.arange(HORA)
    onda = np.interp(tempo, [0, HORA], [na, nb])
    for passo, forca in ((600, .35), (60, .30), (10, .30)):        # a agitação também muda dentro da hora
        n = HORA // passo + 1
        onda = onda + np.interp(tempo, np.arange(n) * passo, r.standard_normal(n)) * forca
    v = np.exp(2 * onda)
    v *= d * d / v.sum()
    soma = np.concatenate([[0.0], np.cumsum(np.sqrt(v) * r.standard_normal(HORA))])
    parte = np.concatenate([[0.0], np.cumsum(v)]) / (d * d)
    y = np.exp(a + soma - parte * (soma[-1] - (b - a)))           # sai do preço de uma hora e chega no da outra
    casas = max(2, 5 - int(math.floor(math.log10(MOEDAS[moeda][1]))) - 1)
    y = np.round(y, casas)
    with _trava:
        _horas[k] = y
        while len(_horas) > 60:
            _horas.popitem(last=False)
    return y


def _volume(s: str, moeda: str, h: int, y):
    import numpy as np
    r = _rs(s, moeda, "vol", h)
    lr = np.abs(np.diff(np.log(y)))
    return np.round((lr / (lr.mean() or 1) + .4) * np.exp(r.standard_normal(HORA) * .5) * 4000 / MOEDAS[moeda][1], 4)


def _hora(epoch: float) -> int:
    return int((epoch - EPOCA) // HORA)


def _moeda(m: str) -> str:
    m = str(m or "").upper()
    if m not in MOEDAS:
        raise ValueError("moeda inválida")
    return m


def preco(moeda: str, epoch: float) -> float:
    """Preço da moeda no segundo `epoch`."""
    m, e = _moeda(moeda), int(epoch)
    return float(_pontos(_segredo(), m, _hora(e))[(e - EPOCA) % HORA])


@functools.lru_cache(maxsize=4096)
def _extremos(s: str, moeda: str, h: int) -> tuple[float, float]:
    """Máxima e mínima da hora `h` (só para horas que já passaram)."""
    v = _de_minutos(s, moeda, h)
    return max(q[1] for q in v), min(q[2] for q in v)


def toque(moeda: str, de: int, ate: int, acima: float | None, abaixo: float | None) -> tuple[int, bool] | None:
    """O primeiro segundo em (de, ate] em que o preço chegou a `acima` ou desceu a `abaixo`: (segundo, foi para cima). None se não chegou.
    As horas inteiras são conferidas pela máxima e pela mínima; só a hora do toque é aberta segundo a segundo."""
    import numpy as np
    m, s = _moeda(moeda), _segredo()
    cima, baixo = float("inf") if acima is None else float(acima), float("-inf") if abaixo is None else float(abaixo)
    t = int(de) + 1
    while t <= int(ate):
        h, i = _hora(t), (t - EPOCA) % HORA
        j = min(HORA - 1, i + int(ate) - t)
        if i > 0 or j < HORA - 1 or _extremos(s, m, h)[0] >= cima or _extremos(s, m, h)[1] <= baixo:
            y = _pontos(s, m, h)[i:j + 1]
            k = np.flatnonzero((y >= cima) | (y <= baixo))
            if len(k):
                return t + int(k[0]), bool(y[k[0]] >= cima)
        t += j - i + 1
    return None


def segundos(moeda: str, ini: int, fim: int, agora=time.time) -> list[dict]:
    """Candles de 1 segundo já FECHADOS com início em [ini, fim), em ordem e sem buracos. Para no segundo que ainda está em formação."""
    m, s = _moeda(moeda), _segredo()
    fim, out = min(int(fim), int(agora())), []
    t = int(ini)
    while t < fim:
        h, i = _hora(t), (t - EPOCA) % HORA
        j = min(HORA, i + fim - t)
        y = _pontos(s, m, h)
        p, v = y[i:j + 1].tolist(), _volume(s, m, h, y)[i:j].tolist()
        out += [{"s": t + n, "o": p[n], "h": max(p[n], p[n + 1]), "l": min(p[n], p[n + 1]), "c": p[n + 1], "v": v[n]} for n in range(j - i)]
        t += j - i
    return out


def _de_minutos(s: str, moeda: str, h: int) -> list[tuple]:
    """Os 60 candles de 1 minuto da hora `h` (só para horas que já passaram)."""
    k = (s, moeda, h)
    with _trava:
        if k in _minutos:
            _minutos.move_to_end(k)
            return _minutos[k]
    y = _pontos(s, moeda, h)
    q, v = y[:-1].reshape(60, 60), _volume(s, moeda, h, y).reshape(60, 60).sum(axis=1)
    import numpy as np
    c = y[60::60]
    r = list(zip(q[:, 0].tolist(), np.maximum(q.max(axis=1), c).tolist(), np.minimum(q.min(axis=1), c).tolist(), c.tolist(), v.tolist()))
    with _trava:
        _minutos[k] = r
        while len(_minutos) > 4000:
            _minutos.popitem(last=False)
    return r


def velas(moeda: str, passo_s: int, n: int, agora: float) -> list[dict]:
    """Os últimos `n` candles de `passo_s` segundos, com o que está se formando agora no fim: {s, o, h, l, c, v, fechado}."""
    m, s = _moeda(moeda), _segredo()
    ate, ult = int(agora), int(agora) // passo_s * passo_s
    h_agora, atual, out = _hora(ate), None, []
    if ate - (h_agora * HORA + EPOCA) >= 1:                          # a hora corrente, só até o último segundo fechado
        x = segundos(m, EPOCA + h_agora * HORA, ate, lambda: agora)
        atual = [(g[0]["o"], max(q["h"] for q in g), min(q["l"] for q in g), g[-1]["c"], sum(q["v"] for q in g)) for g in (x[i:i + 60] for i in range(0, len(x), 60))]
    for t in range(ult - (n - 1) * passo_s, ult + 1, passo_s):
        g = []
        for q in range(t, min(t + passo_s, ate), 60):
            h, i = _hora(q), (q - EPOCA) % HORA // 60
            g.append((atual or [])[i] if h == h_agora else _de_minutos(s, m, h)[i])
        if g:
            out.append({"s": t, "o": g[0][0], "h": max(x[1] for x in g), "l": min(x[2] for x in g), "c": g[-1][3], "v": round(sum(x[4] for x in g), 4),
                        "fechado": t + passo_s <= ate})
    return out


def candles(moeda: str, tf: str, n: int = 300, agora=time.time) -> dict:
    """Gráfico atual da moeda, no formato das telas: {moeda, nome, tf, candles, atualizado_em, atrasado}."""
    m = _moeda(moeda)
    if tf not in INTERVALOS:
        raise ValueError("duração inválida")
    a = agora()
    v = velas(m, INTERVALOS[tf], max(N_MIN, min(N_MAX, int(n))), a)
    return {"moeda": m, "nome": NOMES[m], "tf": tf, "atualizado_em": int(a), "atrasado": False,
            "candles": [{"t": datetime.fromtimestamp(x["s"], timezone.utc).strftime("%Y-%m-%dT%H:%M"), **{k: x[k] for k in ("o", "h", "l", "c", "v", "fechado")}} for x in v]}
