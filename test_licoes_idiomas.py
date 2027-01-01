"""As lições nos outros idiomas (app/assets/idiomas/licoes): nada fica sem tradução nem com a resposta trocada."""
import importlib.util
import json
import re
from pathlib import Path

import aprender_areas as AA
import jornada_conteudo as J

RAIZ = Path(__file__).parent
_spec = importlib.util.spec_from_file_location("licoes_idiomas", RAIZ / "tools/idiomas/licoes.py")
L = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(L)
AREAS = re.findall(r"'(\w+)'", re.search(r"const areasTraduzidas = \{(.*?)\}", (RAIZ / "app/lib/idioma/idioma.dart").read_text())[1])
DIC = {c: json.loads((RAIZ / f"app/assets/idiomas/licoes/{c}.json").read_text()) for c in ("en", "es", "pt-PT")}


def test_areas_existem():
    assert AREAS and set(AREAS) <= set(AA.AREA_POR_ID)


def test_tudo_traduzido():
    for area in AREAS:
        for t in L.textos(area):
            for c in ("en", "es"):
                assert DIC[c].get(t, "").strip(), (area, c, t)


def test_lacunas_e_negrito_iguais():
    for d in DIC.values():
        for pt, t in d.items():
            assert pt.count("___") == t.count("___") and t.count("**") % 2 == 0, pt


def test_alternativas_nao_se_repetem():
    """Duas alternativas diferentes em português não podem virar a mesma frase na tradução."""
    for area in AREAS:
        certs = [c["id"] for c in AA.CERTIFICACOES] if area == "certificacoes" else [None]
        us = {u["id"] for c in certs for u in AA.unidades_da_area(area, c)}
        assert us, area
        for l in J.LICOES:
            if l["unidade"] not in us:
                continue
            for e in l["exercicios"]:
                grupos = [e.get("opcoes", []), e.get("itens", []), [a for a, _ in e.get("pares", [])], [b for _, b in e.get("pares", [])]]
                for d in DIC.values():
                    for g in grupos:
                        assert len({d.get(str(x), str(x)) for x in g}) == len({str(x) for x in g}), e["id"]


def test_nada_do_brasil_sobrou():
    br = re.compile(r"R\$|\bB3\b|\bCVM\b|Selic|Copom|Receita Federal|Banco Central(?! Europeu)|\bBrasil\b")
    caso_brasil = set(L.textos("economia", "ux_reforma"))           # esta trilha conta o caso do Brasil, e só nela a tradução pode dizer o nome do país
    for d in DIC.values():
        for pt, t in d.items():
            assert not br.search(t.replace("Brasil", "") if pt in caso_brasil else t), pt
    for area in AREAS:
        for t in L.textos(area):
            assert not br.search(t) or t in DIC["pt-PT"], t


def test_nome_de_cada_area_traduzido():
    """O título da área aparece no topo da trilha e na leitura de tela."""
    for area in AREAS:
        a = AA.AREA_POR_ID[area]
        for c in ("en", "es"):
            assert DIC[c].get(a["descricao"]), (c, area)
            assert area == "trading" or DIC[c].get(a["titulo"]), (c, area)


def test_catalogo_de_setups_traduzido():
    """O nome, o resumo e as explicações de cada setup saem do servidor em português; o app traduz pelo dicionário."""
    import setups
    textos = {t for s in setups.catalogo() for t in (s["nome"], s["resumo"], *(s["carta"][k] for k in ("gatilho", "stop", "alvo")))}
    assert len(textos) > 60
    iguais = {"ADX", "Gap", "MACD", "OBV", "VWAP", "Fibonacci", "Turtle Trading", "Volume Profile"}  # nomes próprios
    for idioma in ("en", "es"):
        with open(f"app/assets/idiomas/{idioma}.json", encoding="utf-8") as f:
            jogo = json.load(f)
        with open(f"app/assets/idiomas/licoes/{idioma}.json", encoding="utf-8") as f:
            aulas = json.load(f)
        assert sorted(textos - iguais - set(jogo) - set(aulas)) == [], idioma
