"""Treino Gráfico: níveis, toques, desfecho e a rota (sem rede)."""
import random

import treino_grafico as TG
from test_api import cli  # noqa: F401


def onda(futuro, vol=10.0):
    """Zigue-zague entre 100 e 110 (3 topos) e depois os fechamentos de `futuro`."""
    c = ([101, 103, 105, 107, 109, 107, 105, 103] * 5)[:TG.VISIVEIS] + futuro
    assert len(c) == TG.VISIVEIS + TG.FUTURAS
    v = []
    for i, x in enumerate(c):
        o = c[i - 1] if i else x
        v.append({"o": o, "c": x, "h": max(o, x) + 1, "l": min(o, x) - 1, "v": vol if i < TG.VISIVEIS else vol * 3, "t": str(i)})
    return v


def test_sobe_desce_e_lado():
    e = TG.montar(onda([104, 107, 113] + [116] * 11))
    assert e["desfecho"] == "cima" and e["rompeu_em"] == TG.VISIVEIS + 2 and e["volume_alto"] and not e["voltou"]
    assert len(e["resistencia"]["toques"]) >= 3 and e["resistencia"]["nivel"] > e["suporte"]["nivel"]
    assert "t" not in e["velas"][0]                                       # sem data: não dá para reconhecer o trecho
    assert TG.montar(onda([102, 99, 95] + [92] * 11))["desfecho"] == "baixo"
    assert TG.montar(onda([105] * 14))["desfecho"] == "lado"


def test_falso_rompimento_e_trecho_ruim():
    e = TG.montar(onda([107, 113, 114] + [106] * 11))
    assert e["voltou"] and "falso rompimento" in e["porque"]
    assert TG.montar(onda([107, 113, 100, 92] + [92] * 10)) is None       # rompeu dos dois lados
    reta = [{"o": 100 + i, "c": 101 + i, "h": 101.5 + i, "l": 99.5 + i, "v": 1, "t": ""} for i in range(TG.VISIVEIS + TG.FUTURAS)]
    assert TG.montar(reta) is None                                        # só sobe: não há teto e piso


def test_sorteio_varia_o_desfecho():
    todos = [{"desfecho": "lado"}] * 30 + [{"desfecho": "cima"}] * 3 + [{"desfecho": "baixo"}] * 3
    for s in range(20):
        assert {e["desfecho"] for e in TG.sortear(todos, 5, random.Random(s))} == {"lado", "cima", "baixo"}


def test_rota(cli):  # noqa: F811
    import mercado_jogo as MJ
    a, b = (cli.get("/treino/grafico").json()["graficos"] for _ in range(2))
    nomes = {v[0] for v in MJ.EMPRESAS.values()}
    for g in (a, b):
        assert len(g) == 5 and all(len(x["velas"]) == 48 and x["corte"] == 34 and x["empresa"] in nomes for x in g)
        assert all("t" not in v for x in g for v in x["velas"]) and "semente" not in str(g)
    assert not {str(x["velas"]) for x in a} & {str(x["velas"]) for x in b}      # sempre gráficos novos
    assert len(cli.get("/treino/grafico?ativo=acao/PETR4").json()["graficos"]) == 5      # app antigo com ativo escolhido: treina com os do jogo
