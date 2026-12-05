"""Lições para iniciantes: um assunto por lição, sem conta, com fonte e data em cada pergunta."""
import re

import aprender_areas as AA
import aprender_iniciante as AB
import edu_conteudo as E
import educacao as ED
import jornada_conteudo as J

LICOES = [J.LICAO_POR_ID[i] for u in AB.UNIDADES for i in u["licoes"]]


def test_quatro_licoes_piloto_no_comeco_das_areas():
    assert len(LICOES) == 4
    assert AA.unidades_da_area("financas")[0]["id"] == "ub_fin"
    assert [u["id"] for u in AA.unidades_da_area("cartoes")][:2] == ["ub_cred", "ub_milhas"]
    assert AA.unidades_da_area("especializacoes")[0]["id"] == "ub_seg"
    assert all(AA.nivel(l["id"]) == "iniciante" for l in LICOES)


def test_cada_licao_tem_cinco_perguntas_validas():
    for l in LICOES:
        assert len(l["exercicios"]) == 5, l["id"]
        for e in l["exercicios"]:
            assert e["tipo"] in J.TIPOS and len(e["explicacao"]) > 40
            if e["tipo"] in ("escolha", "completar"):
                assert len(e["opcoes"]) == 4 and len(set(e["opcoes"])) == 4 and 0 <= e["correta"] < 4


def test_toda_pergunta_tem_fonte_e_data():
    for l in LICOES:
        for e in l["exercicios"]:
            assert e["fonte"] and all(k in E.FONTES for k in e["fonte"]), e["id"]
            assert re.fullmatch(r"\d{4}-\d{2}-\d{2}", e["validado"]), e["id"]
            assert all(E.FONTES[k][1].startswith("https://") for k in e["fonte"])


def test_nenhuma_pergunta_pede_conta():
    for l in LICOES:
        for e in l["exercicios"]:
            texto = " ".join([e["pergunta"]] + list(e.get("opcoes", [])) + [a + b for a, b in e.get("pares", [])] + list(e.get("itens", [])))
            assert not re.search(r"\d", texto), (e["id"], texto)           # sem número no enunciado nem nas alternativas


def test_aulas_completas_e_perguntas_sem_repeticao():
    for l in LICOES:
        a = E.POR_ID[l["aula"]]
        assert len(ED.texto_aula(a, "iniciante")) > 600 and "Em uma frase" in ED.texto_aula(a, "iniciante")
    todas = [e["pergunta"] for x in J.LICOES for e in x["exercicios"]]
    assert len(todas) == len(set(todas))
