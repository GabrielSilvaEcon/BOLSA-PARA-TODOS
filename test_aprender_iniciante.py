"""Lições para iniciantes: um assunto por lição, sem conta, com fonte e data em cada pergunta."""
import re

import aprender_areas as AA
import aprender_iniciante as AB
import edu_conteudo as E
import educacao as ED
import jornada_conteudo as J

LICOES = [J.LICAO_POR_ID[l["id"]] for l in AB.LICOES]
TODAS = LICOES + [J.LICAO_POR_ID[i] for i in AB.REESCRITAS]            # novas + existentes reescritas


def test_licoes_novas_no_comeco_das_areas():
    assert {"lb_para_onde", "lb_debito_credito", "lb_pontos_milhas", "lb_golpe_pix"} <= {l["id"] for l in LICOES}
    assert AA.unidades_da_area("financas")[0]["id"] == "ub_fin"
    assert [u["id"] for u in AA.unidades_da_area("cartoes")][:2] == ["ub_cred", "uf_cartao"]
    assert AA.unidades_da_area("especializacoes")[0]["id"] == "ub_seg"
    assert all(AA.nivel(l["id"]) == "iniciante" for l in LICOES)


def test_cada_licao_tem_oito_perguntas_validas():
    for l in TODAS:
        assert len(l["exercicios"]) == 8 and l["cartao"], l["id"]
        for e in l["exercicios"]:
            assert e["tipo"] in J.TIPOS and len(e["explicacao"]) > 40
            if e["tipo"] in ("escolha", "completar") and not e.get("tocar"):
                assert len(e["opcoes"]) == 4 and len(set(e["opcoes"])) == 4 and 0 <= e["correta"] < 4


def test_toda_pergunta_tem_fonte_e_data():
    for l in TODAS:
        for e in l["exercicios"]:
            assert e["fonte"] and all(k in E.FONTES for k in e["fonte"]), e["id"]
            assert re.fullmatch(r"\d{4}-\d{2}-\d{2}", e["validado"]), e["id"]
            assert all(E.FONTES[k][1].startswith("https://") for k in e["fonte"])


def test_nenhuma_pergunta_pede_conta():
    for l in TODAS:
        # nas reescritas de nível intermediário (quanto vale uma milha, bônus) as perguntas novas podem trazer uma conta simples
        for e in l["exercicios"] if AA.nivel(l["id"]) == "iniciante" else l["exercicios"][:5]:
            texto = " ".join([e["pergunta"]] + list(e.get("opcoes", [])) + [a + b for a, b in e.get("pares", [])] + list(e.get("itens", [])))
            assert not re.search(r"\d", texto), (e["id"], texto)           # sem número no enunciado nem nas alternativas


def test_aulas_completas_e_perguntas_sem_repeticao():
    for l in TODAS:
        a = E.POR_ID[l["aula"]]
        assert len(ED.texto_aula(a, "iniciante")) > 600 and "Em uma frase" in ED.texto_aula(a, "iniciante")
    todas = [e["pergunta"] for x in J.LICOES for e in x["exercicios"] if x["unidade"] != "ue_economizar"]
    assert len(todas) == len(set(todas))


def test_uma_aula_por_licao_e_trilha_sem_ids_soltos():
    ids = [i for u in AB.UNIDADES for i in u["licoes"]]
    assert len(ids) == len(set(ids)) and all(i in J.LICAO_POR_ID for i in ids)
    assert all(J.LICAO_POR_ID[i]["unidade"] == u["id"] for u in AB.UNIDADES for i in u["licoes"])
    assert all(l["aula"] in E.POR_ID for l in TODAS)
