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
