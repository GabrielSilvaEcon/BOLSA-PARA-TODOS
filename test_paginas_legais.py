"""Privacidade/Termos e Excluir conta: os 4 idiomas existem, têm a mesma estrutura e o idioma certo abre."""
import re

import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import paginas_legais as PL

cli = TestClient(API.app)


@pytest.mark.parametrize("nome", ["termos", "excluir", "responsaveis"])
def test_os_quatro_idiomas_tem_a_mesma_estrutura(nome):
    def forma(lg):
        t = (PL.PASTA / f"{nome}.{lg}.md").read_text(encoding="utf-8")
        return [re.match(r"#+|\||- |\d+\.|", x)[0] for x in t.splitlines()], re.findall(r"\]\(([^)]*)\)", t), t.count("**")
    assert all(forma(lg) == forma("pt-BR") for lg in PL.IDIOMAS)
    assert {p.name for p in PL.PASTA.glob(f"{nome}.*")} == {f"{nome}.{lg}.md" for lg in PL.IDIOMAS}


@pytest.mark.parametrize("pedido,navegador,certo", [
    (None, None, "pt-BR"), ("en", "pt-BR", "en"), ("xx", "es-MX,es;q=0.9", "es"), (None, "pt-PT,pt;q=0.9", "pt-PT"), (None, "pt", "pt-BR"),
    (None, "fr-FR,en;q=0.8", "en"), (None, "ja", "pt-BR"), ("<script>", None, "pt-BR")])
def test_escolha_do_idioma(pedido, navegador, certo):
    assert PL.escolher_idioma(pedido, navegador) == certo


def test_paginas_no_idioma_pedido_ou_no_do_navegador():
    r = cli.get("/privacidade?idioma=en")
    assert r.status_code == 200 and '<html lang="en">' in r.text and "Privacy Policy" in r.text and "/excluir-conta?idioma=en" in r.text
    r = cli.get("/excluir-conta", headers={"Accept-Language": "es-ES,es;q=0.9"})
    assert "Eliminar mi cuenta" in r.text and r.headers["content-language"] == "es"
    for rota in ("/privacidade", "/excluir-conta", "/responsaveis"):
        for lg in PL.IDIOMAS:
            t = cli.get(f"{rota}?idioma={lg}").text
            assert "**" not in t and "](" not in t and "mailto:TickerHunters@gmail.com" in t


def test_os_prazos_do_texto_sao_os_do_banco():
    """O texto promete 'cerca de 6' e 'cerca de 13 meses': se o prazo mudar no código, o texto tem de mudar junto."""
    assert (round(banco.RETENCAO_NOTIF_DIAS / 30.4), round(banco.RETENCAO_AUDITORIA_DIAS / 30.4)) == (6, 13)
