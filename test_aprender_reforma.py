"""Trilha Reforma tributária (Economia): lições curtas, datas com a conferência escrita, sem alíquota que envelhece e sem confundir o split payment."""
import re

import aprender_areas as AA
import aprender_reforma as RF
import edu_conteudo as E
import jornada as JO
import jornada_conteudo as J

LICOES = [J.LICAO_POR_ID[l["id"]] for l in RF.LICOES]
TEXTO = {l["id"]: E.POR_ID[l["aula"]]["iniciante"] for l in LICOES if l["aula"]}


def test_trilha_fica_em_economia_depois_da_politica_fiscal():
    ids = [u["id"] for u in AA.unidades_da_area("economia")]
    assert ids[ids.index("ux_fiscal") + 1] == "ux_reforma"
    assert [bool(l.get("desafio")) for l in LICOES] == [False] * 6 + [True]


def test_licoes_completas():
    for l in LICOES:
        ex = l["exercicios"]
        assert len(ex) == (10 if l.get("desafio") else 8) and len({e["tipo"] for e in ex}) >= 5, l["id"]
        assert any(e["tipo"] == "ordenar" and not e.get("banco") for e in ex) and any(e.get("banco") for e in ex), l["id"]
        assert 40 <= len(l["cartao"]) <= 200, (l["id"], len(l["cartao"]))
        for e in ex:
            assert e["fonte"] and all(E.FONTES[f][1].startswith("https://www") for f in e["fonte"]) and len(e["explicacao"]) > 20
            assert e["validado"] == "2027-01-01"
            if e["tipo"] in ("escolha", "completar", "multipla"):
                assert len(set(e["opcoes"])) == 4, e["id"]
            if e["tipo"] == "ordenar":
                assert len(set(e["itens"])) == len(e["itens"]) and JO.embaralhar_itens(e) != e["itens"], e["id"]
    for t in TEXTO.values():
        assert len(t) >= 500 and t.split("\n\n")[-1].startswith("**Em uma frase:**") and "R$" not in t


def test_certas_espalhadas():
    c = [e["correta"] for l in LICOES for e in l["exercicios"] if e["tipo"] in ("escolha", "completar")]
    assert all(c.count(i) >= len(c) * 0.15 for i in range(4)), c


def test_datas_e_aliquotas():
    """O começo é 1º de março de 2027. A alíquota muda todo ano: fica de fora."""
    tudo = str(LICOES) + str(TEXTO)
    assert "1º de março de 2027" in TEXTO["lec_rt_muda"] and "janeiro de 2027" in TEXTO["lec_rt_muda"]
    assert "1º de janeiro de 2027" not in tudo
    assert not re.search(r"10,4|10,5|26,5|7,1%|55 mil|110 mil", tudo)


def test_split_payment_nao_e_imposto_novo():
    t = TEXTO["lec_rt_split"]
    assert "não é imposto novo" in t and "entre empresas" in t and "opcional" in t
