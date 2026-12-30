"""Formato novo em todas as trilhas (aprender_reforco.py): cartão, 8 perguntas, montar a frase e o Desafio que fecha cada trilha."""
import importlib
from collections import Counter

import aprender_areas as AA
import aprender_reforco as R
import edu_conteudo as E
import jornada as JO
import jornada_conteudo as J


def test_toda_licao_esta_no_formato_novo():
    for l in J.LICOES:
        assert 40 <= len(l["cartao"]) <= 200, l["id"]
        assert len(l["exercicios"]) == (10 if l.get("desafio") else 8), l["id"]
        assert any(e["tipo"] == "ordenar" for e in l["exercicios"]), l["id"]
        if l.get("aula") and not l.get("desafio"):
            assert "Em uma frase:" in E.POR_ID[l["aula"]]["iniciante"], l["id"]


def test_toda_trilha_fecha_com_um_desafio():
    for u in J.UNIDADES:
        assert J.LICAO_POR_ID[u["licoes"][-1]].get("desafio") and not J.LICAO_POR_ID[u["licoes"][0]].get("desafio"), u["id"]


def test_trilhas_juntadas_sumiram_e_nenhuma_licao_antiga_se_perdeu():
    ids = {u["id"] for u in J.UNIDADES}
    assert not ids & set(R.JUNTADAS) and set(R.TRILHAS) <= ids
    assert AA.area_da_licao("li_tesouro") == "investimentos" and J.LICAO_POR_ID["li_tesouro"]["unidade"] == "u_rf"
    assert AA.area_da_licao("lt_stop") == "risco" and AA.area_da_licao("lt_psicologia") == "psicologia"


def test_perguntas_antigas_mantem_o_id_e_as_novas_vem_depois():
    for nome in R.MODULOS:
        m = importlib.import_module(f"aprender_reforco_{nome}")
        for lid, r in m.LICOES.items():
            exs = J.LICAO_POR_ID[lid]["exercicios"]
            assert [e["pergunta"] for e in exs[-len(r["perguntas"]):]] == [e["pergunta"] for e in r["perguntas"]], lid
            assert [e["id"] for e in exs] == [f"{lid}_{i}" for i in range(1, len(exs) + 1)]


def test_fonte_so_com_data_de_conferencia():
    assert R._origem(["a"], "2026-12-05") == {"fonte": ["a"], "validado": "2026-12-05"}
    assert R._origem(["a"], None) == R._origem([], "2026-12-05") == {}


def test_espalhar_nao_muda_a_resposta_certa():
    e = dict(tipo="escolha", opcoes=["certa", "b", "c", "d"], correta=0)
    R.espalhar(e, 6)
    assert e["correta"] == 2 and e["opcoes"][2] == "certa" and sorted(e["opcoes"]) == ["b", "c", "certa", "d"]
    fixa = dict(tipo="escolha", opcoes=["A) x", "B) y"], correta=0)
    R.espalhar(fixa, 1)
    assert fixa["correta"] == 0
    pos = Counter(e["correta"] for l in J.LICOES for e in l["exercicios"] if e["tipo"] == "escolha" and not e.get("tocar") and len(e["opcoes"]) == 4)
    assert all(pos[i] > sum(pos.values()) * 0.18 for i in range(4)), pos


def test_grafico_de_tocar_aponta_para_um_ponto_da_linha():
    for l in J.LICOES:
        for e in l["exercicios"]:
            if e.get("tocar") and e["grafico"]["tipo"] == "linha":
                g = e["grafico"]
                assert 0 <= e["correta"] < len(g["pontos"]) and all(p["y"] in (g["dados"][p["i"]], (g.get("dados2") or g["dados"])[p["i"]]) for p in g["pontos"]), e["id"]


def test_montar_a_frase_nunca_chega_na_ordem_certa():
    assert all(JO.embaralhar_itens(e) != e["itens"] for l in J.LICOES for e in l["exercicios"] if e["tipo"] == "ordenar")
