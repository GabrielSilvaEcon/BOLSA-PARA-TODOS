"""O mercado do próprio jogo: partidas, moedas 24 h, nada de mercado de verdade e a Carteira desligada (sem rede)."""
import math
import statistics
import time

import pytest

import api.main as API
import clan_guerra_viva as GV
import mercado_jogo as MJ
import trader_battle as TB
import trader_dados as TD
from test_api import cli  # noqa: F401

T = 1_790_000_000


@pytest.fixture(autouse=True)
def _segredo(monkeypatch):
    monkeypatch.setattr(MJ, "_segredo", lambda: "segredo-de-teste")


def test_partida_mesma_semente_mesmo_grafico_e_sempre_valida():
    for s in range(12):
        c = TD.escolher_corrida("rapida", s)
        ok, erro = TB.validar_cenario(c)
        assert ok, erro
        assert c == MJ.partida(s) and c["demo"] and c["nome"] in {v[0] for v in MJ.EMPRESAS.values()}
        assert TD.resolver(TD.referencia_corrida(c, s))["candles"] == c["candles"]
    assert MJ.partida(1)["candles"] != MJ.partida(2)["candles"]


def test_semente_e_id_nao_entregam_o_grafico():
    a, b = MJ.nova_semente(), MJ.nova_semente()
    assert a != b and max(a, b) > 2 ** 40                                  # longa demais para tentar uma por uma
    assert str(a) not in MJ.partida(a)["id"]


def test_partida_antiga_de_mercado_avisa_em_vez_de_quebrar():
    for ref in ({"id": "PETR4-15m-1", "demo": False, "semente": 3, "tf": "15m", "corrida": "rapida"},
                {"id": "x", "demo": False, "semente": 0, "tf": "30s", "vivo": {"moeda": "BTC", "M": T, "escala": 1}}):
        with pytest.raises(TB.ErroTrader, match="não está mais disponível"):
            TD.resolver(ref)


def test_revelacao_sem_datas():
    p = {"formato": "corrida"}
    c = MJ.partida(5)
    import trader_battle as T2
    orig = T2._nrp, T2.inicio_rodada, T2.velas_replay
    try:
        T2._nrp, T2.inicio_rodada, T2.velas_replay = (lambda p: 36), (lambda c, r, n: 300), (lambda c, i, n: c["candles"][300:])
        r = T2.revelacao(p, c)
    finally:
        T2._nrp, T2.inicio_rodada, T2.velas_replay = orig
    assert r["demo"] and r["de"] == r["ate"] == "" and r["datas"] == [] and r["nome"] == c["nome"]


@pytest.mark.parametrize("moeda", sorted(MJ.MOEDAS))
def test_moeda_preco_segundos_e_velas_batem(moeda):
    seg = MJ.segundos(moeda, T - 120, T + 60, agora=lambda: T)
    assert len(seg) == 120 and seg[-1]["s"] == T - 1                       # nada do futuro
    assert all(a["c"] == b["o"] for a, b in zip(seg, seg[1:])) and seg[-1]["c"] == MJ.preco(moeda, T)
    v = MJ.velas(moeda, 900, 96, T)
    assert len(v) == 96 and v[-1]["c"] == MJ.preco(moeda, T) and all(x["l"] <= min(x["o"], x["c"]) <= max(x["o"], x["c"]) <= x["h"] for x in v)
    h = [x["c"] for x in MJ.velas(moeda, 3600, 480, T)]
    dia = statistics.pstdev(math.log(b / a) for a, b in zip(h, h[1:])) * math.sqrt(24)
    assert .01 < dia < .12


def test_guerra_no_mercado_do_jogo(monkeypatch):
    m = next(iter(MJ.MOEDAS))
    monkeypatch.setattr(GV.time, "time", lambda: T)
    assert GV.precos_agora([m]) == {m: MJ.preco(m, T)}
    g = GV.grafico(m, "15m")
    assert len(g) == 96 and set(g[0]) == {"t", "a", "max", "min", "f", "v"} and g[-1]["f"] == MJ.preco(m, T)
    with pytest.raises(GV.B.ErroCla):
        GV.grafico("BTC")


def test_carteira_desligada(cli):  # noqa: F811
    for r in ("/carteira", "/carteira/historico", "/mercado/busca?texto=pe", "/mercado/acao/PETR4", "/noticias", "/cenario", "/home/cotacoes"):
        assert cli.get(r).status_code == 403, r
    assert cli.post("/carteira/ordem", json={"ativo": "PETR4", "qtd": 1, "lado": "C"}).status_code == 403
    assert cli.get("/missoes").json()["carteira"] == []
    for r in ("/eu", "/home", "/trade/saldo", "/treino/grafico"):                     # o resto do jogo segue, T$ incluído
        assert cli.get(r).status_code == 200, r
    assert cli.get("/trade/saldo").json()["saldo"] is not None


def test_jogo_nao_consulta_mercado_de_verdade(cli, monkeypatch):  # noqa: F811
    """Partida, treino e tutorial funcionam com a internet cortada."""
    import requests

    def cortado(*a, **k):
        raise AssertionError(f"consulta externa: {a} {k}")
    monkeypatch.setattr(requests, "get", cortado)
    monkeypatch.setattr(requests.Session, "request", cortado)
    pid = cli.post("/trade/solo", json={"corrida": "rapida"})
    assert pid.status_code == 200, pid.text
    txt = pid.text
    assert "SIM-" not in txt and "semente" not in txt                                   # nada que permita refazer o gráfico
    assert cli.post("/trade/vivo", json={}).status_code == 200
    assert API._cenario_tutorial and time
