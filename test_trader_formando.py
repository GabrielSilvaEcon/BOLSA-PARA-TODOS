"""Etapa D do Trade Battle: o candle se forma com os candles menores REAIS (nada inventado) e a partida opera passo a passo."""
import pandas as pd
import pytest

import trader_battle as TB
import trader_dados as TD
import trader_qtd as TQ

EU = "eu@x.com"


def _k(t, o, h, l, c, v=1000.0):
    return {"t": t, "o": o, "h": h, "l": l, "c": c, "v": v}


# ------------------------------------------------------------------ agrupamento
def test_agrupar_monta_o_candle_do_grafico_com_os_passos_revelados():
    subs = [_k("2024-03-04T10:00", 10, 10.5, 9.8, 10.2), _k("2024-03-04T10:05", 10.2, 10.9, 10.1, 10.8), _k("2024-03-04T10:10", 10.8, 10.8, 10.0, 10.1),
            _k("2024-03-04T10:15", 10.1, 10.3, 10.0, 10.2)]
    v = TB.agrupar(subs, [0, 0, 0, 1], ["2024-03-04T10:00", "2024-03-04T10:15"])
    assert v[0] == {"t": "2024-03-04T10:00", "o": 10, "h": 10.9, "l": 9.8, "c": 10.1, "v": 3000.0}
    assert v[1]["o"] == 10.1 and v[1]["c"] == 10.2
    parcial = TB.agrupar(subs[:2], [0, 0], ["2024-03-04T10:00"])                # candle ainda se formando: só o que já aconteceu
    assert parcial == [{"t": "2024-03-04T10:00", "o": 10, "h": 10.9, "l": 9.8, "c": 10.8, "v": 2000.0}]


def _partida(formato="intermediaria"):
    cen = TD.demo_corrida(formato, 5)
    p = TB.nova_partida(cen, cen["tf"], [EU], 1000.0, apostas={EU: {"stake": 10_000.0, "pat": 200_000.0}}, corrida=formato)
    TB.salvar_estrategia(p, EU, {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, EU, 1002.0)
    return p, cen


def _t_passos(p, n):
    cfg = TB.cfg_de(p)
    return 1002.0 + n * cfg["t_replay_s"] / cfg["n_replay"] + 0.01


def test_visao_mostra_o_candle_se_formando_e_nunca_o_futuro():
    p, cen = _partida()
    na, k = cen["n_analise"], TB.CORRIDAS["intermediaria"]["k"]
    v = TB.visao(p, cen, _t_passos(p, k + 5), EU)                              # 1 candle completo + 5 passos do 2º
    assert len(v["candles"]) == na + 2 and v["revelados"] == 2 and v["total_replay"] == TB.CORRIDAS["intermediaria"]["n_replay"]
    rep = cen["candles"][na:]
    ultimo = v["candles"][-1]
    passos = rep[k:k + 5]
    assert ultimo["o"] == passos[0]["o"] and ultimo["c"] == passos[-1]["c"]
    assert ultimo["h"] == max(x["h"] for x in passos) and ultimo["l"] == min(x["l"] for x in passos)
    completo = TB.visao(p, cen, _t_passos(p, 2 * k), EU)["candles"][-1]
    assert completo["c"] == rep[2 * k - 1]["c"]                                   # o candle fechado tem o fechamento do último passo dele


def test_segundos_por_candle_do_grafico():
    for f, sp in TB.CORRIDAS.items():
        p, _cen = _partida(f)
        assert TB.cfg_de(p)["t_replay_s"] == sp["n_replay"] * TB.SEG_POR_CANDLE


def test_ordem_a_mercado_executa_no_preco_real_do_proximo_passo():
    p, cen = _partida()
    na = cen["n_analise"]
    TB.registrar_acao(p, cen, EU, {"aid": "c", "tipo": "mercado", "direcao": "alta", "q": 10}, _t_passos(p, 5))
    v = TB.visao(p, cen, _t_passos(p, 7), EU)
    assert v["mesa"]["posicao"]["preco_entrada"] == cen["candles"][na + 5]["o"]   # abertura do 6º candle de 5 min (dentro do candle de 1 h)
    assert v["mesa"]["posicao"]["indice_entrada"] == na + 0                       # desenhado no 1º candle do gráfico


def test_stop_e_alvo_na_ordem_em_que_os_precos_aconteceram():
    # candle de 1 h que sobe até o alvo e depois cai até o stop: com os passos reais, vale o alvo (aconteceu primeiro)
    subs = [_k("2024-03-04T10:00", 10.0, 10.1, 9.95, 10.05), _k("2024-03-04T10:05", 10.05, 10.6, 10.0, 10.5),
            _k("2024-03-04T10:10", 10.5, 10.5, 9.4, 9.5)]
    acoes = [{"tipo": "mercado", "direcao": "alta", "q": 100, "stop": 9.6, "alvo": 10.4, "n_rev": 0, "ordem": 1}]
    st = TQ.simular(subs, acoes, 10.0, 10_000.0, final=True)
    assert [(t["motivo"], t["saida"]) for t in st["trades"]] == [("alvo", 10.4)]
    so_vela = TQ.simular(TB.agrupar(subs, [0, 0, 0]), acoes, 10.0, 10_000.0, final=True)   # sem os passos não dá para saber: o jogo antigo assumia o stop
    assert so_vela["trades"][0]["motivo"] == "stop"


def test_resultado_e_pontos_usam_os_candles_do_grafico():
    p, cen = _partida("rapida")
    TB.registrar_acao(p, cen, EU, {"aid": "c", "tipo": "mercado", "direcao": "alta", "q": 50}, _t_passos(p, 1))
    fim = 1002.0 + TB.cfg_de(p)["t_replay_s"] + 1
    TB.avancar(p, fim, TD.por_id([cen]))
    res = p["resultados"]["1:" + EU]
    n_velas = TB.CORRIDAS["rapida"]["n_replay"]
    assert all(0 <= t["i_saida"] < n_velas for t in res["operacoes"])
    assert res["real"]["fim"] == cen["candles"][-1]["c"]
    TB.proxima_rodada(p, fim + 1)
    rv = TB.visao(p, cen, fim + 2, EU)["revelado"]
    assert rv["demo"] and rv["de"] == ""                                     # gráfico criado pelo jogo: sem data


def test_cenario_sem_passos_e_recusado():
    cen = TD.demo_corrida("longa", 2)
    velho = {k: v for k, v in cen.items() if k not in ("grupo", "velas_t")}
    assert not TB.validar_cenario(velho)[0]
    buraco = {**cen, "grupo": cen["grupo"][:-1]}
    assert not TB.validar_cenario(buraco)[0]


# ------------------------------------------------------------------ preparação dos dados (Yahoo) e biblioteca
