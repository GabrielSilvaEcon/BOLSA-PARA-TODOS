"""Trilha Análise fundamentalista (aprender_fundamentalista.py) na área Investimentos."""
import aprender_areas as AA
import aprender_fundamentalista as FU
import edu_conteudo as E
import educacao as ED
import jornada as JO
import jornada_conteudo as J


def test_trilha_na_ordem_e_analise_tecnica_foi_para_trading():
    u = J.UNIDADE_POR_ID["u_analise"]
    assert u["titulo"] == "Análise fundamentalista" and AA.area_da_unidade("u_analise") == "investimentos"
    assert u["licoes"] == ["lfu_intro", "lfu_negocio", "lfu_lucro", "lfu_divida", "lfu_multiplos", "lfu_roe", "l_ind", "l_div", "l_val", "l_fa", "l_desafio_u_analise"]
    assert AA.area_da_licao("l_tec") == "tecnica" and "l_tec" in J.UNIDADE_POR_ID["ut_grafico"]["licoes"]
    for uid in J.UNIDADE_POR_ID.values():                              # a lista da trilha e o campo da lição dizem a mesma coisa
        assert all(J.LICAO_POR_ID[l]["unidade"] == uid["id"] for l in uid["licoes"])


def test_progresso_antigo_continua():
    feitas = {"l_fa": {"melhor": 1.0}, "l_tec": {"melhor": 1.0}}
    inv = next(u for u in AA.mapa_area(feitas, "investimentos") if u["id"] == "u_analise")
    assert {l["id"] for l in inv["licoes"] if l["estado"] == "concluida"} == {"l_fa"}
    tra = next(u for u in AA.mapa_area(feitas, "tecnica") if u["id"] == "ut_grafico")
    assert {l["id"] for l in tra["licoes"] if l["estado"] == "concluida"} == {"l_tec"}


def test_aulas_inteiras_fontes_e_respostas_espalhadas():
    posicoes = []
    for l in FU.LICOES:
        for modo in ("iniciante", "intermediario", "avancado"):
            assert len(ED.texto_aula(E.POR_ID[l["aula"]], modo)) > 300, (l["id"], modo)
        assert all(f in E.FONTES for f in E.POR_ID[l["aula"]]["fontes"])
        assert len(J.LICAO_POR_ID[l["id"]]["exercicios"]) == 8
        for e in l["exercicios"]:
            assert e["fonte"] and e["validado"] == FU.V and all(f in E.FONTES for f in e["fonte"]), e["pergunta"]
            assert e["tipo"] in J.TIPOS and e["explicacao"]
            if e["tipo"] in ("escolha", "completar") and not e.get("tocar"):
                assert len(set(e["opcoes"])) == 4
                posicoes.append(e["correta"])
    assert set(posicoes) == {0, 1, 2, 3}                               # a certa não fica sempre no mesmo lugar


def test_so_ensina_nao_recomenda():
    textos = " ".join([str(a.get(m, "")) for a in FU.AULAS for m in ("iniciante", "intermediario")] + [str(e) for l in FU.LICOES for e in l["exercicios"]])
    import re
    assert not re.search(r"\b[A-Z]{4}(3|4|11)\b", textos)              # nenhum código de ação real
    assert "compre agora" not in textos.lower()


def test_da_para_fazer_a_licao_inteira():
    s = JO.iniciar_sessao("lfu_multiplos")
    assert not JO.terminada(s) and JO.exercicio_atual(s)["licao"] == "lfu_multiplos"
