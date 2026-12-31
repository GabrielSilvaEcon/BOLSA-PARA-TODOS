import aprender_areas as AA
import aprender_economizar as AE
import jornada as JO
import jornada_conteudo as J
from test_jornada import _certo


def test_area_e_cinco_licoes_com_as_cinco_perguntas_pedidas_no_comeco():
    assert AA.AREAS[0]["id"] == "economizar"
    us = AA.unidades_da_area("economizar")
    assert [u["id"] for u in us] == ["ue_economizar", "uv_contas", "uv_direitos"] and len(us[0]["licoes"]) == 5
    for lid in us[0]["licoes"]:
        exs = J.LICAO_POR_ID[lid]["exercicios"][:5]                 # as do formato novo vêm depois
        assert [e["tipo"] for e in exs] == ["escolha"] * 4 + ["multipla"]
        for e in exs:
            assert len(e["opcoes"]) == 5 and [o[:3] for o in e["opcoes"]] == ["A) ", "B) ", "C) ", "D) ", "E) "]
            assert e["instrucao"] == (AE.MULTI if e["tipo"] == "multipla" else AE.UNICA)
            assert all("[Resposta" not in o for o in e["opcoes"])


def test_multipla_exige_todas_as_certas_e_nenhuma_errada():
    ex = J.LICAO_POR_ID["le_impulso"]["exercicios"][4]
    assert JO.corrigir(ex, [0, 2, 3]) and JO.corrigir(ex, [3, 0, 2])
    assert not JO.corrigir(ex, [0, 2])                # faltou uma
    assert not JO.corrigir(ex, [0, 1, 2, 3])          # marcou uma errada
    assert not JO.corrigir(ex, 0) and not JO.corrigir(ex, [True, 2, 3])
    assert JO.resposta_certa_texto(ex).split("\n") == ["A) Levar água de casa.", "C) Comparar preços.", "D) Evitar desperdícios."]


def test_resposta_unica_aceita_so_um_indice():
    ex = J.LICAO_POR_ID["le_impulso"]["exercicios"][0]
    assert JO.corrigir(ex, 2) and not JO.corrigir(ex, [2]) and not JO.corrigir(ex, 1)


def test_licao_inteira_conclui_com_xp():
    import educacao as ED
    s = JO.iniciar_sessao("le_mercado")
    while not JO.terminada(s):
        ex = JO.exercicio_atual(s)
        _, s = JO.responder(s, _certo(ex))
    p, res = JO.concluir_sessao(ED.novo_progresso(), s)
    assert res["xp_depois"] > res["xp_antes"] and "le_mercado" in JO._jor(p)["licoes"]
