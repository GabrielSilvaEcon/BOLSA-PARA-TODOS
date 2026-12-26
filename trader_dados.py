"""Trader Battle · fonte dos cenários (sem Streamlit).

Todo gráfico de partida é criado pelo próprio jogo (`mercado_jogo.py`): nada vem de bolsa nem de site de cotação. A partida guarda só a semente do cenário
(nenhum candle), e a semente nunca vai para o app. Partidas antigas, da época dos gráficos de mercado, não são mais reconstruídas.
"""
from __future__ import annotations

import math
import random
from datetime import datetime, timedelta

import mercado_jogo as MJ
import trader_battle as TB

SUFIXO_B24 = "-b24"                    # cenários de 24 candles por bloco no 1h: id próprio, para nunca colidir com os antigos (16 por bloco)


def _spec(formato: str) -> dict:
    sp = TB.spec_corrida(formato)
    if not sp:
        raise TB.ErroTrader("formato de partida inválido")
    return sp


# ------------------------------------------------------------------ partida corrida
def escolher_corrida(formato: str, semente: int) -> dict:
    """O cenário da partida: o mesmo para a mesma semente."""
    return MJ.partida(int(semente)) if formato == "rapida" else demo_corrida(formato, semente)


def referencia_corrida(c: dict, semente: int) -> dict:
    return {**referencia(c, semente), "corrida": c.get("corrida")}


def demo_corrida(formato: str, semente: int) -> dict:
    """Cenário simples, só com sorteio, para as durações guardadas para eventos (1 hora e 1 dia) e para os testes. A partida dos jogadores
    (Rápida) usa `mercado_jogo.partida`."""
    sp = _spec(formato)
    tf, k = sp["tf"], sp["k"]
    rng = random.Random(semente)
    p = 20.0 + rng.random() * 30
    base_vol = {"15m": 0.003, "1h": 0.004, "1d": 0.014}[tf]

    def vela(o, vol):
        c = max(1.0, o * (1 + rng.gauss(0, vol)))
        h = max(o, c) * (1 + abs(rng.gauss(0, vol / 2)))
        l = min(o, c) * (1 - abs(rng.gauss(0, vol / 2)))
        return round(o, 2), round(h, 2), round(l, 2), round(c, 2)
    t = datetime(2024, 3, 4, 10, 0)
    passo = timedelta(minutes=TB.TIMEFRAMES[tf]["passo_min"]) if tf != "1d" else timedelta(days=1)

    def prox(t):
        if tf == "1d":
            t += timedelta(days=1)
        else:
            t += passo
            if t.hour >= 17:
                t = (t + timedelta(days=1)).replace(hour=10, minute=0)
        while t.weekday() >= 5:
            t += timedelta(days=1)
        return t
    cand = []
    for _ in range(sp["n_analise"]):
        o, h, l, c = vela(p, base_vol)
        cand.append({"t": t.isoformat(timespec="minutes"), "o": o, "h": h, "l": l, "c": c, "v": float(int(80000 + rng.random() * 220000))})
        p, t = c, prox(t)
    grupo, velas_t = [], []
    sub_min = TB.TIMEFRAMES.get(sp["sub"], {}).get("passo_min", 5 if sp["sub"] == "5m" else 60)
    for g in range(sp["n_replay"]):
        velas_t.append(t.isoformat(timespec="minutes"))
        ts = t.replace(hour=10) if tf == "1d" else t
        for _ in range(k):
            o, h, l, c = vela(p, base_vol / math.sqrt(k))
            cand.append({"t": ts.isoformat(timespec="minutes"), "o": o, "h": h, "l": l, "c": c, "v": float(int(8000 + rng.random() * 22000))})
            grupo.append(g)
            p, ts = c, ts + timedelta(minutes=sub_min)
        t = prox(t)
    return {"id": f"DEMO-{tf}-{semente}-d{formato}", "ticker": "DEMO3", "nome": "Empresa fictícia", "tf": tf, "corrida": formato, "sub": sp["sub"], "demo": True,
            "fonte": MJ.FONTE, "n_analise": sp["n_analise"], "candles": cand, "grupo": grupo, "velas_t": velas_t}


# ------------------------------------------------------------------ mesa por rodadas (salas do app antigo)
def demo_cenario(tf: str, semente: int, b24: bool = False) -> dict:
    cfg = TB.TIMEFRAMES[tf]
    rng = random.Random(semente)
    n = cfg["n_analise"] + TB.RODADAS * (TB.N_REPLAY_MESA if b24 else cfg["n_replay"])
    suf = SUFIXO_B24 if b24 and TB.N_REPLAY_MESA != cfg["n_replay"] else ""
    p, vol = 30.0 + rng.random() * 20, 0.004
    t = datetime(2024, 3, 4, 10, 0)
    cand = []
    for k in range(n):
        vol = max(0.002, min(0.012, 0.9 * vol + 0.1 * 0.005 + 0.002 * rng.random()))
        drift = 0.0006 * math.sin(k / 9.0 + semente)
        o = p
        c = max(1.0, o * (1 + drift + rng.gauss(0, vol)))
        h = max(o, c) * (1 + abs(rng.gauss(0, vol / 2)))
        l = min(o, c) * (1 - abs(rng.gauss(0, vol / 2)))
        cand.append({"t": t.isoformat(timespec="minutes"), "o": round(o, 2), "h": round(h, 2), "l": round(l, 2), "c": round(c, 2),
                     "v": float(int(80000 + rng.random() * 220000))})
        p = c
        t += timedelta(minutes=cfg["passo_min"])
        if t.hour >= 18 or (cfg["passo_min"] == 60 and t.hour >= 18):
            t = (t + timedelta(days=1)).replace(hour=10, minute=0)
            if t.weekday() >= 5:
                t += timedelta(days=7 - t.weekday())
    return {"id": f"DEMO-{tf}-{semente}{suf}", "ticker": "DEMO3", "nome": "Cenário simulado", "tf": tf, "demo": True, "fonte": MJ.FONTE,
            "n_analise": cfg["n_analise"], "candles": cand}


def escolher(tf: str, semente: int, rodadas: int | None = None) -> dict:
    """UM cenário contínuo para a partida inteira (todas as rodadas são trechos consecutivos do mesmo ativo)."""
    return demo_cenario(tf, semente, b24=rodadas is not None)


def por_id(lista: list[dict]) -> dict:
    return {c["id"]: c for c in lista}


# ------------------------------------------------------------------ referência compartilhada (multiplayer): guarda só o ID/semente, nunca os candles
_CACHE_CEN: dict = {}


def referencia(c: dict, semente: int) -> dict:
    """O que vai para o banco da partida: identifica o cenário sem copiar candles (nenhum futuro fica gravado na sala)."""
    return {"id": c["id"], "demo": bool(c.get("demo")), "semente": int(semente), "tf": c["tf"]}


def resolver(ref: dict, agora: float | None = None) -> dict:
    """Reconstrói o MESMO cenário para qualquer sessão, pela semente. Partida ao vivo: refeito a cada chamada (cresce com o que já fechou)."""
    if ref.get("vivo"):
        import trader_vivo as TV
        return TV.resolver(ref, agora)
    if not ref.get("demo"):                                   # partida da época dos gráficos de mercado
        raise TB.ErroTrader("O cenário desta partida não está mais disponível.")
    chave = (ref.get("id"), ref.get("tf"))
    if chave in _CACHE_CEN:
        return _CACHE_CEN[chave]
    if str(ref.get("id", "")).startswith("SIM-"):
        c = MJ.partida(int(ref["semente"]))
    elif ref.get("corrida"):
        c = demo_corrida(ref["corrida"], int(ref["semente"]))
    else:
        c = demo_cenario(ref["tf"], int(ref["semente"]), b24=str(ref.get("id", "")).endswith(SUFIXO_B24))
    if len(_CACHE_CEN) > 64:
        _CACHE_CEN.clear()
    _CACHE_CEN[chave] = c
    return c
