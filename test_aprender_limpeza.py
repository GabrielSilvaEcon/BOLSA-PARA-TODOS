"""Limpeza das perguntas de conta nas lições existentes: mesma posição, sem número, com fonte e data."""
import re
from collections import Counter

import aprender_limpeza as AL
import edu_conteudo as E
import jornada_conteudo as J

DIG = re.compile(r"\d")


def _texto(e):
    t = [e.get("pergunta", "")] + [str(o) for o in e.get("opcoes") or []] + [str(i) for i in e.get("itens") or []]
    for p in e.get("pares") or []:
        t += [str(x) for x in p]
    return " ".join(t)


def test_substituicoes_ficam_na_mesma_posicao_com_fonte_e_data():
    for k, ex in AL.SUBSTITUICOES.items():
        lid, n = k.rsplit("_", 1)
        e = J.LICAO_POR_ID[lid]["exercicios"][int(n) - 1]
        assert e["id"] == k and e["licao"] == lid, k              # mesmo id: o progresso não se perde
        assert e["pergunta"] == ex["pergunta"]
        assert e["tipo"] in J.TIPOS and len(e["explicacao"]) > 40, k
        assert e["validado"] == AL.V and e["fonte"], k
        for f in e["fonte"]:
            assert f in E.FONTES and E.FONTES[f][1].startswith("https://"), (k, f)
        if e["tipo"] in ("escolha", "completar"):
            assert len(e["opcoes"]) == 4 and len(set(e["opcoes"])) == 4 and 0 <= e["correta"] < 4, k


def test_sem_numero_nas_perguntas_limpas():
    for k in list(AL.SUBSTITUICOES) + list(AL.AJUSTES):
        assert not DIG.search(_texto(J.EX_POR_ID[k])), k


def test_ajustes_nao_mudam_o_tipo_nem_a_resposta():
    for k, campos in AL.AJUSTES.items():
        e = J.EX_POR_ID[k]
        assert "correta" not in campos and "tipo" not in campos, k
        assert e["tipo"] in J.TIPOS, k


def test_certificacoes_ficam_de_fora():
    for k in list(AL.SUBSTITUICOES) + list(AL.AJUSTES):
        lid = k.rsplit("_", 1)[0]
        assert not lid.startswith(("lcpa", "lcr", "lci_")), k


def test_perguntas_limpas_nao_repetem_outras():
    todas = Counter(e["pergunta"] for l in J.LICOES for e in l["exercicios"])
    for k in AL.SUBSTITUICOES:
        assert todas[J.EX_POR_ID[k]["pergunta"]] == 1, k


def test_pendentes_continuam_existindo():
    for k in AL.PENDENTES:
        assert k in J.EX_POR_ID
