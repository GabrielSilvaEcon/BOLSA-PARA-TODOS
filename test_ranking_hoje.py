"""Ranking: "+N hoje" (troféus e estudo), pontos que faltam no estudo e o bônus de linhas da melhor e da pior partida do Trade."""
import estudo_ranking as ER
import jogos as J
import trofeus as TF


def test_saldo_de_hoje_dos_trofeus_soma_no_dia_e_zera_no_dia_seguinte():
    doc = TF.vazio("2026-12")
    TF.anotar_dia(doc, "2026-12-22", 30)
    TF.anotar_dia(doc, "2026-12-22", -20)
    assert TF.pontos_dia(doc, "2026-12-22") == 10
    assert TF.pontos_dia(doc, "2026-12-23") == 0                      # outro dia: zero
    TF.anotar_dia(doc, "2026-12-23", 30)
    assert TF.pontos_dia(doc, "2026-12-23") == 30


def test_saldo_de_hoje_sobrevive_a_leitura_do_documento():
    doc = TF.vazio("2026-12")
    TF.anotar_dia(doc, "2026-12-22", 25)
    lido, _ = TF.sanear(doc, "2026-12")
    assert TF.pontos_dia(lido, "2026-12-22") == 25


def test_pontos_de_estudo_de_hoje_e_da_semana():
    d = ER.somar(None, "2026-W52", 10, "2026-12-22")
    d = ER.somar(d, "2026-W52", 5, "2026-12-22")
    assert ER.pts_da_semana(d, "2026-W52") == 15 and ER.pts_do_dia(d, "2026-12-22") == 15
    d = ER.somar(d, "2026-W52", 10, "2026-12-23")                      # dia novo: a semana segue somando, o "hoje" recomeça
    assert ER.pts_da_semana(d, "2026-W52") == 25 and ER.pts_do_dia(d, "2026-12-23") == 10
    assert ER.pts_do_dia(d, "2026-12-22") == 0
    assert ER.pts_da_semana(ER.somar(None, "2026-W52", 10), "2026-W52") == 10          # sem dia: continua valendo (compatível)


def _partida(doc, pid, ret, ativo, bonus):
    return J.registrar_trade(doc, pid, 10, 1, "corrida", 1, 2, "2026-12-22 10:00", lucro=ret * 100, retorno=ret, ativo=ativo, bonus=bonus)[0]


def test_bonus_de_linhas_acompanha_a_melhor_e_a_pior_partida():
    doc = J.vazio()
    doc = _partida(doc, "a", 5.0, "BTC", 12.0)
    doc = _partida(doc, "b", -3.0, "ETH", -4.5)
    doc = _partida(doc, "c", 2.0, "SOL", 30.0)                        # nem melhor nem pior: não mexe
    t = J.sanear(doc)[J.TRADE]
    assert (t["ret_max"], t["at_max"], t["bn_max"]) == (5.0, "BTC", 12.0)
    assert (t["ret_min"], t["at_min"], t["bn_min"]) == (-3.0, "ETH", -4.5)
    melhor = J.linha_metrica(J.TRADE, "x@y", doc, "melhor")
    pior = J.linha_metrica(J.TRADE, "x@y", doc, "pior")
    assert melhor["bonus"] == 12.0 and pior["bonus"] == -4.5


def test_partida_sem_bonus_conhecido_nao_inventa_numero():
    doc = _partida(J.vazio(), "a", 5.0, "BTC", None)
    assert J.linha_metrica(J.TRADE, "x@y", doc, "melhor")["bonus"] is None


def test_resumo_do_periodo_do_trade_soma_o_retorno_e_tira_a_media_do_bonus():
    doc = J.vazio()
    doc = J.registrar_trade(doc, "a", 10, 1, "corrida", 1, 2, "2026-12-21 10:00", lucro=100, retorno=4.0, ativo="BTC", bonus=10.0)[0]
    doc = J.registrar_trade(doc, "b", 10, 1, "corrida", 1, 2, "2026-12-22 09:00", lucro=-50, retorno=-1.0, ativo="ETH", bonus=20.0)[0]
    doc = J.registrar_trade(doc, "c", 10, 1, "corrida", 1, 2, "2026-12-10 09:00", lucro=900, retorno=9.0, ativo="SOL", bonus=99.0)[0]   # semana passada
    r = J.resumo_periodo(doc, "2026-12-21")
    assert r == {"n": 2, "ret": 3.0, "bonus": 15.0}
    assert J.retorno_hoje(doc, "2026-12-22") == -1.0
    assert J.resumo_periodo(doc, "2027-01-01") == {"n": 0, "ret": None, "bonus": None}


def test_retorno_do_dia_da_carteira_usa_os_dois_ultimos_fechamentos():
    import competicao as C
    est = {"v": 1, "hist": [{"d": "2026-12-21", "p": 1000.0, "a": 0.0}, {"d": "2026-12-22", "p": 1012.0, "a": 0.0}], "cap": 1000.0}
    assert round(C.retorno_dia(est) * 100, 2) == 1.2
    assert C.retorno_dia({"v": 1, "hist": [{"d": "2026-12-22", "p": 1000.0, "a": 0.0}]}) is None


def test_carteira_traz_semana_total_e_queda_maxima(monkeypatch):
    from api import main as M
    import competicao as C
    est = {"v": 1, "cap": 1000.0, "hist": [{"d": "2026-12-14", "p": 1000.0, "a": 0.0}, {"d": "2026-12-15", "p": 900.0, "a": 0.0},
                                           {"d": "2026-12-16", "p": 1100.0, "a": 0.0}]}
    monkeypatch.setattr(M.TCA, "saldo_trade", lambda email: 777.0)
    monkeypatch.setattr(M.banco, "comp_ordens_ler", lambda a: {"apelido": "eu_mesmo", "aceite": True})
    monkeypatch.setattr(M.banco, "comp_publico_ler", lambda k: {"listas": {"geral": [{"pos": 9, "apelido": "eu_mesmo", "ret": 0.5}],
                                                                           "mes": [{"pos": 2, "apelido": "eu_mesmo", "ret": 0.034}]}})
    class Q: email = "a@b.c"; ator = None
    r = M._carteira_periodos(est, Q())
    assert r["saldo_trade"] == 777.0 and r["retorno_total"] == round(C.retorno_total(est) * 100, 2)
    assert r["temporada"] == {"pos": 2, "ret": 3.4}                                   # a do mês, não a geral
    assert r["queda_maxima"] < 0 and "var_semana" in r
    assert M._carteira_periodos({}, Q())["saldo_trade"] == 777.0                      # sem histórico: só o saldo
