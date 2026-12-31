"""Treino Gráfico: gráficos criados pelo jogo (empresas fictícias) para o jogador marcar suporte e resistência e escolher o que veio depois. Não tem fim.

Aqui ficam as contas: achar trechos em que o preço andou entre um teto e um piso, medir os níveis e os toques e dizer o que aconteceu nas velas seguintes.
A correção das linhas do jogador é feita no app com estes números. Não vale prêmio: é treino."""
from __future__ import annotations

import collections
import random
import threading

import mercado_jogo as MJ

VISIVEIS, FUTURAS = 34, 14
TOL_ATR = 0.45            # distância (em vela média) para um topo ou fundo contar como toque
JANELA = 2                # topo/fundo: o extremo entre as 2 velas de cada lado
ESPACO = 4                # velas entre um toque e outro


def vela_media(v: list[dict]) -> float:
    return sum(x["h"] - x["l"] for x in v) / len(v) if v else 0.0


def pivos(v: list[dict], topo: bool) -> list[int]:
    """Índices dos topos (ou fundos) locais."""
    k = "h" if topo else "l"
    out = []
    for i in range(len(v)):
        viz = [v[j][k] for j in range(max(0, i - JANELA), min(len(v), i + JANELA + 1))]
        if v[i][k] == (max(viz) if topo else min(viz)):
            out.append(i)
    return out


def toques(v: list[dict], nivel: float, topo: bool, tol: float) -> list[int]:
    """Topos (ou fundos) que encostam no nível, contando uma vez só os que ficam grudados."""
    k = "h" if topo else "l"
    out: list[int] = []
    for i in pivos(v, topo):
        if abs(v[i][k] - nivel) > tol:
            continue
        if out and i - out[-1] < ESPACO:
            if abs(v[i][k] - nivel) < abs(v[out[-1]][k] - nivel):
                out[-1] = i
        else:
            out.append(i)
    return out


def nivel(v: list[dict], topo: bool, tol: float) -> tuple[float, list[int]] | None:
    """O teto (ou piso) com mais toques, sem nenhum fechamento do outro lado. None = não há um nível claro."""
    k = "h" if topo else "l"
    melhor = None
    for i in pivos(v, topo):
        ts = toques(v, v[i][k], topo, tol)
        if len(ts) < 2:
            continue
        n = sum(v[j][k] for j in ts) / len(ts)
        ts = toques(v, n, topo, tol)
        if len(ts) < 2 or any((x["c"] > n + tol) if topo else (x["c"] < n - tol) for x in v):
            continue
        if melhor is None or len(ts) > len(melhor[1]):
            melhor = (n, ts)
    return melhor


def desfecho(fut: list[dict], res: float, sup: float, tol: float) -> tuple[str, int | None, bool] | None:
    """('cima' | 'lado' | 'baixo', vela do rompimento, voltou para dentro?). None = rompeu dos dois lados (não serve para treino)."""
    lados = [("cima", i) if x["c"] > res + tol else ("baixo", i) if x["c"] < sup - tol else None for i, x in enumerate(fut)]
    lados = [x for x in lados if x]
    if not lados:
        return "lado", None, False
    if len({d for d, _ in lados}) > 1:
        return None
    d, i = lados[0]
    fim = fut[-1]["c"]
    return d, i, fim < res if d == "cima" else fim > sup


def _porque(d: str, nr: int, ns: int, vol: bool, voltou: bool) -> str:
    if d == "lado":
        return f"O preço seguiu entre o piso ({ns} toques) e o teto ({nr} toques). Muitas vezes ele continua de lado antes de escolher um caminho."
    onde, n = ("teto", nr) if d == "cima" else ("piso", ns)
    t = f"O preço tocou o {onde} {n} vezes e passou por ele {'com volume alto' if vol else 'sem aumento claro de volume'}."
    return t + (" Depois voltou para dentro: é o falso rompimento." if voltou else " Nem todo rompimento dá certo: às vezes o preço volta.")


def montar(v: list[dict]) -> dict | None:
    """Um exercício a partir de VISIVEIS + FUTURAS velas; None quando o trecho não tem teto e piso claros."""
    if len(v) != VISIVEIS + FUTURAS or v[0]["c"] <= 0:
        return None
    vis, fut = v[:VISIVEIS], v[VISIVEIS:]
    m = vela_media(vis)
    tol = m * TOL_ATR
    r, s = nivel(vis, True, tol), nivel(vis, False, tol)
    if not r or not s or r[0] - s[0] < 2.5 * m:
        return None
    d = desfecho(fut, r[0], s[0], tol)
    if not d:
        return None
    lado, em, voltou = d
    vmed = sum(x["v"] for x in vis) / len(vis)
    vol = em is not None and vmed > 0 and fut[em]["v"] >= 1.3 * vmed
    k, vmax = 100 / v[0]["c"], max(x["v"] for x in v) or 1            # escala neutra: não dá para reconhecer o ativo pelo preço
    return {"velas": [{**{c: round(x[c] * k, 4) for c in ("o", "h", "l", "c")}, "v": round(x["v"] / vmax * 1000, 1)} for x in v],
            "corte": VISIVEIS, "tol": round(tol * k, 4),
            "resistencia": {"nivel": round(r[0] * k, 4), "toques": r[1]}, "suporte": {"nivel": round(s[0] * k, 4), "toques": s[1]},
            "desfecho": lado, "rompeu_em": VISIVEIS + em if em is not None else None, "voltou": voltou, "volume_alto": vol,
            "porque": _porque(lado, len(r[1]), len(s[1]), vol, voltou)}


def exercicios(v: list[dict]) -> list[dict]:
    """Todos os trechos bons de um histórico, sem sobrepor um ao outro."""
    out, i, n = [], 0, VISIVEIS + FUTURAS
    while i + n <= len(v):
        e = montar(v[i:i + n])
        out += [e] if e else []
        i += n if e else 1
    return out


def sortear(todos: list[dict], n: int = 5, rng=random) -> list[dict]:
    """n exercícios variando o desfecho, para 'rompe para cima' não ser sempre a resposta."""
    grupos: dict[str, list[dict]] = {}
    for e in rng.sample(todos, len(todos)):
        grupos.setdefault(e["desfecho"], []).append(e)
    out: list[dict] = []
    while len(out) < n and any(grupos.values()):
        for g in rng.sample(sorted(grupos), len(grupos)):
            if grupos[g] and len(out) < n:
                out.append(grupos[g].pop())
    rng.shuffle(out)
    return out


_PRONTOS: collections.deque = collections.deque(maxlen=4)      # rodadas já desenhadas, à espera de quem abrir o treino
_REPONDO = threading.Lock()


def prontos() -> list[dict]:
    """Uma rodada nova na hora: desenhar os gráficos leva um tempo, então ficam algumas prontas. Cada rodada sai uma vez só."""
    try:
        return _PRONTOS.popleft()
    except IndexError:
        return novos()


def repor() -> None:
    if _REPONDO.acquire(blocking=False):
        try:
            while len(_PRONTOS) < _PRONTOS.maxlen:
                _PRONTOS.append(novos())
        finally:
            _REPONDO.release()


def novos(n: int = 5) -> list[dict]:
    """`n` exercícios inéditos, cada um com o nome da empresa inventada (o app mostra só na correção)."""
    todos: list[dict] = []
    while len(todos) < n * 3:
        s = MJ.nova_semente()
        cod = MJ.empresa_da(s)
        todos += [{**e, "empresa": MJ.EMPRESAS[cod][0]} for e in exercicios(MJ.diario(s, cod, 260))]
    return sortear(todos, n)
