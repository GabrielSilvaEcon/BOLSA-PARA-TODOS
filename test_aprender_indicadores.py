"""Trilha Indicadores na prática (Análise técnica): os números das lições são os do jogo, e nenhuma promete acerto."""
import inspect
import re

import aprender_areas as AA
import aprender_indicadores as IN
import edu_conteudo as E
import indicadores_cartas as IC
import jornada_conteudo as J
import setups

LICOES = [J.LICAO_POR_ID[l["id"]] for l in IN.LICOES]
TEXTO = {l["id"]: E.POR_ID[l["aula"]]["iniciante"] for l in LICOES if l["aula"]}
CARTA = {s["nome"]: str(s) for s in setups.catalogo()}


def test_trilha_vem_logo_depois_da_leitura_do_grafico():
    ids = [u["id"] for u in AA.unidades_da_area("tecnica")]
    assert ids[ids.index("ut_grafico") + 1] == "ut_indica"
    assert [bool(l.get("desafio")) for l in LICOES] == [False] * 8 + [True]


def test_licoes_completas_e_com_grafico_para_tocar():
    for l in LICOES:
        ex = l["exercicios"]
        assert len(ex) == (10 if l.get("desafio") else 8) and len({e["tipo"] for e in ex}) >= 5, l["id"]
        assert any(e["tipo"] == "ordenar" and not e.get("banco") for e in ex) and any(e.get("banco") for e in ex), l["id"]
    assert sum(bool(e.get("tocar")) for l in LICOES for e in l["exercicios"]) >= 6


def test_numeros_da_licao_sao_os_do_jogo():
    """Mudou o setup, a lição precisa mudar junto."""
    for nome, lid, na_carta, na_licao in [("Cruzamento de Médias", "lti_medias", "9 e 21", "9 e 21"), ("IFR", "lti_ifr", "abaixo de 30 ou de acima de 70", "sai de baixo de 30 ou de cima de 70"),
                                          ("MACD", "lti_macd", "12, 26", "de 12 menos a de 26"), ("VWAP", "lti_vwap", "50 velas", "últimas 50 velas"),
                                          ("ADX", "lti_adx", "passa de 25", "passa de 25"), ("ADX", "lti_adx", "1,5 ATR", "1,5 ATR"), ("Fibonacci", "lti_obv", "61,8%", "61,8%")]:
        assert na_carta in CARTA[nome] and na_licao in TEXTO[lid], nome
    assert inspect.signature(IC.rsi).parameters["n"].default == 14 and "últimas 14 velas" in TEXTO["lti_ifr"]


def test_toda_licao_diz_o_limite_e_nao_promete_acerto():
    for lid, t in TEXTO.items():
        assert re.search(r"Onde falha|O erro comum", t), lid
    assert not re.search(r"lucro garantido|sempre acerta|R\$", str(TEXTO) + str([l["cartao"] for l in LICOES]))
