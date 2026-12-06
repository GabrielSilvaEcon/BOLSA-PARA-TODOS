"""Ranking do Trade Battle por lucro, retorno, melhor/pior partida e Top 5, e o card "Seu desempenho" (tela de Ranking nova)."""
import jogos as J
from test_api import cli, EU  # noqa: F401  (fixture)


def _jogar(doc, pid, ret, lucro, pos=1, ativo="", n=2):
    return J.registrar_trade(doc, pid, 10, 1, "corrida", pos, n, "2026-12-06 10:00", lucro=lucro, retorno=ret, ativo=ativo)[0]


def test_melhor_pior_e_ativo_ficam_guardados():
    d = J.vazio()
    d = _jogar(d, "a", 5.0, 500, ativo="PETR4")
    d = _jogar(d, "b", -3.0, -300, pos=2, ativo="VALE3")
    d = _jogar(d, "c", 18.32, 1800, ativo="ITUB4")
    t = J.sanear(d)[J.TRADE]
    assert (t["ret_max"], t["at_max"], t["ret_min"], t["at_min"]) == (18.32, "ITUB4", -3.0, "VALE3")
    assert t["hist"][0]["ativo"] == "ITUB4"


def test_solo_nao_conta():
    d = _jogar(J.vazio(), "s", 50.0, 5000, n=1)
    assert J.sanear(d)[J.TRADE]["ret_max"] is None


def test_placar_antigo_recupera_melhor_e_pior_pelo_historico():
    d = J.vazio()
    d = _jogar(d, "a", 4.0, 400)
    d = _jogar(d, "b", -2.0, -200, pos=2)
    for k in ("ret_max", "ret_min", "at_max", "at_min"):
        d[J.TRADE].pop(k)
    t = J.sanear(d)[J.TRADE]
    assert (t["ret_max"], t["ret_min"]) == (4.0, -2.0)


def test_top5_conta_vitorias_nas_ultimas_cinco_online():
    d = J.vazio()
    for i, pos in enumerate([2, 2, 1, 2, 1, 1, 2]):          # só as 5 mais novas contam: 1, 2, 1, 1, 2 -> 3 vitórias
        d = _jogar(d, f"p{i}", 1.0, 10, pos=pos)
    assert J.top5(J.sanear(d)[J.TRADE]) == (3, 5)


def test_desempenho_do_card():
    d = J.vazio()
    d = _jogar(d, "a", 10.0, 1000, ativo="PETR4")
    d = _jogar(d, "b", -4.0, -400, pos=2, ativo="VALE3")
    x = J.desempenho(d)
    assert x["lucro"] == 600 and x["ret_total"] == 6.0 and x["ret_medio"] == 3.0
    assert x["melhor"] == {"ret": 10.0, "ativo": "PETR4"} and x["pior"] == {"ret": -4.0, "ativo": "VALE3"}
    assert x["top5"] == {"vitorias": 1, "partidas": 2}
    assert J.desempenho(J.vazio())["lucro"] is None


def test_ordem_das_metricas():
    docs = {"a": _jogar(_jogar(J.vazio(), "1", 10.0, 1000), "2", -8.0, -800, pos=2),
            "b": _jogar(J.vazio(), "3", 3.0, 300)}
    val = lambda m: {k: J.linha_metrica(J.TRADE, k, v, m)["valor"] for k, v in docs.items()}
    assert val("lucro") == {"a": 200, "b": 300}
    assert val("melhor") == {"a": 10.0, "b": 3.0}
    assert val("pior") == {"a": -8.0, "b": 3.0}
    assert val("top5") == {"a": 1, "b": 1}


def test_tela_do_ranking_por_metrica(cli):  # noqa: F811
    for m in ("trofeus", "lucro", "retorno", "melhor", "pior", "top5"):
        r = cli.get(f"/ranking/trade/tela?metrica={m}")
        assert r.status_code == 200, r.text
        d = r.json()
        assert "desempenho" in d and isinstance(d["linhas"], list)
        assert all("email" not in x for x in d["linhas"])
    assert cli.get("/ranking/ticker/tela?metrica=lucro").json().get("desempenho") is None
    d = cli.get("/ranking/ticker/tela?metrica=vitorias").json()
    assert d["metrica"] == "vitorias" and d["unidade"] == "vitórias" and isinstance(d["linhas"], list)
