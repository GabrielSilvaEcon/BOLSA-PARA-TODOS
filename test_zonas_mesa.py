"""As zonas aproveitadas entre consultas são sempre as mesmas que a conta daria de novo."""
import random

import trader_battle as TB
import trader_grafico as TG


def _velas(n, semente):
    r, p, out = random.Random(semente), 100.0, []
    for i in range(n):
        o, p = p, p * (1 + r.uniform(-.01, .01))
        out.append({"t": f"2026-01-{1 + i // 24:02d} {i % 24:02d}:00", "o": o, "h": max(o, p) * 1.002, "l": min(o, p) * .998, "c": p, "v": 1000 + i})
    return out


def test_zonas_iguais_a_conta_nova_e_mudam_com_o_candle():
    for s in range(5):
        c = _velas(120, s)
        for n in (60, 61, 120):
            certo = TB.indicadores(c[:n], {"sr": True})["sr"]
            assert TG._zonas(c[:n]) == certo == TG._zonas([dict(k) for k in c[:n]])
        c[119]["c"] *= 1.2
        c[119]["h"] = c[119]["c"]
        assert TG._zonas(c) == TB.indicadores(c, {"sr": True})["sr"]


def test_a_memoria_tem_limite():
    for i in range(420):
        TG._zonas(_velas(30, i))
    assert len(TG._ZONAS) <= 400
