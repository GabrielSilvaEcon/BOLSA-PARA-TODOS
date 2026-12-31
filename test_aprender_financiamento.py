"""Lições novas da trilha "Financiamentos e consórcio": ordem da trilha, formato da lição e nada de garantir data no consórcio."""
import aprender_areas as AA
import aprender_financiamento as FN
import edu_conteudo as E
import jornada_conteudo as J

IDS = ["le_qual_escolher", "le_carro", "le_casa_propria", "le_consorcio_pratica"]


def test_trilha_comeca_pela_escolha_e_guarda_as_licoes_antigas():
    assert [l["id"] for l in FN.LICOES] == IDS
    assert J.UNIDADE_POR_ID["ue_financiamento"]["licoes"] == [
        "le_qual_escolher", "le_carro", "le_casa_propria", "le_sac_price", "le_alugar", "le_consorcio", "le_consorcio_pratica", "l_desafio_ue_financiamento"]
    u = next(u for u in AA.mapa_area({}, "financas") if u["id"] == "ue_financiamento")
    assert len(u["licoes"]) == 8


def test_formato_das_licoes():
    for lid in IDS:
        l = J.LICAO_POR_ID[lid]
        a = E.POR_ID[l["aula"]]
        assert 40 <= len(l["cartao"]) <= 200 and len(l["exercicios"]) == 8 and "**Em uma frase:**" in a["iniciante"]
        assert AA.nivel(lid) == "iniciante"
        assert sum(e["tipo"] == "ordenar" for e in l["exercicios"]) >= 1 and len({e["tipo"] for e in l["exercicios"]}) >= 5
        for e in l["exercicios"]:
            assert e["validado"] and all(E.FONTES[f][1].startswith("https://") for f in e["fonte"])


def test_consorcio_nao_promete_data():
    l = J.LICAO_POR_ID["le_consorcio_pratica"]
    e = l["exercicios"][0]
    assert e["opcoes"][e["correta"]] == "Que ninguém pode garantir a data"
