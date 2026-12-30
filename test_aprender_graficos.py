"""Trilha "Lendo gráficos": figuras didáticas (candles de exemplo) que o servidor entrega junto com a pergunta e a aula."""
import aprender_ini_trading as T
import edu_conteudo as E
import jornada_conteudo as J
from test_api import cli  # noqa: F401  (mesma conta de teste)

LADOS = {"esq", "dir", "acima", "abaixo"}
CORES = {"suporte", "resistencia", "neutra"}


def _confere(g):
    assert g["tipo"] in ("velas", "linha") and g["dados"] and g["legenda"]
    if g["tipo"] == "velas":
        for o, h, l, c in g["dados"]:
            assert l <= min(o, c) and h >= max(o, c)                   # pavio dentro da máxima e da mínima
    for ln in g["linhas"]:
        assert ln["cor"] in CORES and isinstance(ln["y"], (int, float))
    for p in g["pontos"]:
        assert p["lado"] in LADOS and p["rotulo"] and 0 <= p["i"] < len(g["dados"])


def test_figuras_bem_formadas_e_marcadas_como_exemplo():
    for l in J.LICOES:
        for e in l["exercicios"]:
            if e.get("grafico"):
                _confere(e["grafico"])
    for aid in ("ab_t_grafico", "ab_t_candle", "ab_t_corpo", "ab_t_tendencia", "ab_t_lateral", "ab_t_suporte", "ab_t_resistencia", "ab_t_rompimento"):
        for g in E.POR_ID[aid]["graficos"]:
            _confere(g)


def test_cada_licao_de_grafico_mostra_figura():
    for lid in T.NOVAS:
        com = [e for e in J.LICAO_POR_ID[lid]["exercicios"] if e.get("grafico")]
        assert len(com) >= 1, lid
    assert sum(1 for lid in T.NOVAS for e in J.LICAO_POR_ID[lid]["exercicios"] if e.get("grafico")) >= 15


def test_pergunta_de_nome_nao_entrega_o_gabarito_na_figura():
    # nas perguntas "como ela se chama?" a linha é neutra e sem rótulo
    for lid, ordem in (("lb_suporte", 0), ("lb_resistencia", 0)):
        g = J.LICAO_POR_ID[lid]["exercicios"][ordem]["grafico"]
        assert all(ln["cor"] == "neutra" and "rotulo" not in ln for ln in g["linhas"])


def test_trilha_nova_e_a_primeira_da_analise_tecnica():
    import aprender_areas as AA
    assert AA.unidades_da_area("tecnica")[0]["id"] == "ub_trade"
    assert J.UNIDADE_POR_ID["ub_trade"]["licoes"] == T.NOVAS + ["l_desafio_ub_trade"]


def test_api_entrega_a_figura_na_pergunta_e_na_aula(cli):
    s = cli.post("/aprender/licao/lb_grafico_precos").json()
    assert s["exercicio"]["grafico"]["tipo"] == "linha"
    a = cli.get("/aprender/aula/ab_t_candle").json()
    assert len(a["graficos"]) == 2 and a["graficos"][0]["tipo"] == "velas"
    r = cli.get("/aprender/aula/l_inflacao_aula_que_nao_existe")
    assert r.status_code == 404
