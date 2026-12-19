import x1_rapido as X


def _replay(closes):
    ks = [X.Candle(f"t{i}", c, c + 1, c - 1, c) for i, c in enumerate(closes)]
    return X.Replay("PETR4", "14/08/2024", tuple(ks))


def _partida(closes=None):
    closes = closes or [100 + i for i in range(X.candles_necessarios())]
    return X.MatchState("m1", ("a", "b"), _replay(closes), started_at=0.0)


def test_relogio_e_reta_final():
    st = _partida()
    assert X.candles_revelados(st, 0) == 1
    assert X.candles_revelados(st, 3.5) == 2
    assert not X.is_sudden_death(st, 89.9)
    assert X.is_sudden_death(st, 90)
    n90 = X.candles_revelados(st, 90)
    assert X.candles_revelados(st, 90 + 2.625) == n90 + 1          # 0,75 × 3,5 s
    assert X.candles_revelados(st, 999) == X.candles_necessarios()


def test_visao_esconde_ativo_e_data():
    st = _partida()
    v = X.visao(st, "a", 10)
    assert v["ticker"] == X.CODIGO_SECRETO
    assert "PETR4" not in str(v) and "2024" not in str(v) and "t0" not in str(v)


def test_pnl_real_sem_multiplicador_na_reta_final():
    st = _partida()
    assert X.registrar_ordem(st, "a", {"side": "buy"}, 95) is None   # compra dentro da Reta Final
    i = st.orders[0].candle_index
    res = X.finalizar(st, 200, {"a": 100, "b": 100})
    ult = st.replay.candles[-1].c
    esperado = (ult - st.replay.candles[i].c) * (X.CAPITAL_INICIAL / st.replay.candles[i].c)
    assert abs(res.rankingPnL.realPnL["a"] - round(esperado, 2)) < 0.01
    assert res.rankingPnL.realPnL["b"] == 0
    assert res.arenaResult.winnerId == "a"
    assert res.arenaResult.arenaTrophiesDelta["a"] > 0 > res.arenaResult.arenaTrophiesDelta["b"]
    assert res.revealedTicker == "PETR4" and res.revealedDate == "14/08/2024"


def test_stop_ganha_do_alvo_no_mesmo_candle():
    st = _partida([100.0] * X.candles_necessarios())                 # cada candle vai de 99 a 101
    assert X.registrar_ordem(st, "a", {"side": "buy", "stop_loss": 99.5, "take_profit": 100.5}, 0) is None
    res = X.finalizar(st, 200, {})
    assert res.rankingPnL.realPnL["a"] < 0


def test_ordem_invalida_e_fim():
    st = _partida()
    assert X.registrar_ordem(st, "a", {"side": "buy", "stop_loss": 500}, 0)
    assert X.registrar_ordem(st, "x", {"side": "buy"}, 0)
    assert X.registrar_ordem(st, "a", {"side": "buy"}, 121)


def test_empate_e_payload():
    st = _partida()
    res = X.finalizar(st, 200, {})
    assert res.arenaResult.winnerId is None
    p = X.payload_jogador(res, "a")
    assert p["arena"]["resultado"] == "empate" and p["pnl"]["meu"] == 0 and "PETR4" in p["revelado"]["resumo"]
