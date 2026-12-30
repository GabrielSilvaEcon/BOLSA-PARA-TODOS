"""Área Economia e trilhas novas de Trading: trilhas, formatos de pergunta (frase, gráfico) e o Desafio que fecha cada trilha."""
import re

import aprender_areas as AA
import aprender_economia as EC
import aprender_formatos as F
import aprender_trading_mais as TM
import edu_conteudo as E
import jornada as JO
import jornada_conteudo as J
from test_api import cli  # noqa: F401  (mesma conta de teste)

LICOES = [J.LICAO_POR_ID[i] for u in EC.UNIDADES + TM.UNIDADES for i in u["licoes"]]
EX = [e for l in LICOES for e in l["exercicios"]]


def test_dez_trilhas_e_cada_uma_fecha_com_o_desafio():
    us = AA.unidades_da_area("economia")
    assert len(us) == 10 and us[0]["id"] == "ux_pensar"
    for u in us:
        assert [bool(J.LICAO_POR_ID[i].get("desafio")) for i in u["licoes"]] == [False] * (len(u["licoes"]) - 1) + [True]
    assert AA.tem_nivelamento("economia")
    for u in TM.UNIDADES:
        assert u["so_br"] and [bool(J.LICAO_POR_ID[i].get("desafio")) for i in u["licoes"]] == [False] * (len(u["licoes"]) - 1) + [True]


def test_tamanho_das_licoes_e_mistura_de_formatos():
    for l in LICOES:
        assert len(l["exercicios"]) == (10 if l.get("desafio") else 8), l["id"]
        assert len({e["tipo"] for e in l["exercicios"]}) >= 3, l["id"]              # nunca uma lição de um formato só
        assert any(e.get("banco") for e in l["exercicios"]) and 40 < len(l["cartao"]) < 200
        if not l.get("desafio"):
            assert "Em uma frase:" in E.POR_ID[l["aula"]]["iniciante"]


def test_perguntas_bem_formadas_com_fonte():
    for e in EX:
        assert e["tipo"] in J.TIPOS and len(e["explicacao"]) > 20
        assert e["fonte"] and all(k in E.FONTES and E.FONTES[k][1].startswith("https://") for k in e["fonte"]), e["id"]
        assert re.fullmatch(r"\d{4}-\d{2}-\d{2}", e["validado"])
        if e["tipo"] in ("escolha", "completar") and not e.get("tocar"):
            assert len(set(e["opcoes"])) == 4 and 0 <= e["correta"] < 4
        if e["tipo"] == "completar":
            assert e["pergunta"].count("___") == 1
        if e["tipo"] == "ordenar":
            assert len(set(e["itens"])) == len(e["itens"]) and JO.embaralhar_itens(e) != e["itens"]
    certas = [e["correta"] for e in EX if e["tipo"] in ("escolha", "completar") and not e.get("tocar")]
    assert all(certas.count(i) > len(certas) * 0.18 for i in range(4))               # a certa não mora sempre no mesmo lugar
    todas = [e["pergunta"] for l in J.LICOES if l["unidade"] != "ue_economizar" for e in l["exercicios"]]
    assert len(todas) == len(set(todas))


def test_pontos_do_grafico_ficam_em_cima_das_linhas():
    com = [e for e in EX if e.get("tocar")]
    assert len(com) >= 8
    for e in com:
        g = e["grafico"]
        assert e["opcoes"] == [p["rotulo"] for p in g["pontos"]]
        for p in g["pontos"]:
            assert p["y"] in (g["dados"][p["i"]], (g.get("dados2") or g["dados"])[p["i"]]), e["id"]


def test_formatos_novos_corrigidos_como_os_antigos():
    f = dict(F.W("Monte.", "Quanto menor|a oferta,|maior o preço.", "x"), id="t")
    assert JO.corrigir(f, f["itens"]) and not JO.corrigir(f, f["itens"][::-1])
    g = F.T("Toque.", F.G([1, 2, 3], "", [(0, 1, "dir"), (2, 3, "esq")]), 1, "x")
    assert JO.corrigir(g, 1) and not JO.corrigir(g, 0)


def test_api_manda_cartao_banco_e_toque_sem_o_gabarito(cli):
    r = cli.post("/aprender/licao/lec_equilibrio").json()
    assert "limonada" in r["cartao"]["texto"] and r["cartao"]["titulo"]
    vistos = {}
    while r.get("exercicio"):
        x = r["exercicio"]
        ex = J.EX_POR_ID[x["id"]]
        assert "correta" not in x and "explicacao" not in x
        for k in ("banco", "tocar"):
            if x.get(k):
                vistos[k] = x
        certa = {"ordenar": ex.get("itens"), "pares": dict(ex.get("pares") or [])}.get(ex["tipo"], ex.get("correta"))
        r = cli.post("/aprender/responder", json={"id": x["id"], "resposta": certa}).json()
        assert r["ok"]
    assert r["fim"]["perfeita"]
    assert vistos["banco"]["itens"] != J.EX_POR_ID[vistos["banco"]["id"]]["itens"] and vistos["tocar"]["grafico"]["dados2"]
