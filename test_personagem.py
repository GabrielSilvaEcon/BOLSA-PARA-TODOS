"""Criador de personagem: catálogo, validação, normalização, obrigatoriedade e gravação no perfil sem mexer no resto."""
import pytest

import perfis as PF
import personagem as PG


def test_padrao_valido_e_catalogo_tem_todas_as_abas():
    assert PG.validar(PG.PADRAO) == PG.PADRAO
    cat = PG.catalogo_tela()
    assert [a["id"] for a in cat["abas"]] == [k for k, _ in PG.ABAS]
    assert all(a["itens"] for a in cat["abas"])
    assert len(next(a for a in cat["abas"] if a["id"] == "pele")["itens"]) >= 8


def test_validar_recusa_peca_inexistente_e_paga_nao_comprada():
    with pytest.raises(PG.ErroPersonagem):
        PG.validar({**PG.PADRAO, "cabelo": "inexistente"})
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar({**PG.PADRAO, "roupa": "armadura_neon"})
    assert PG.validar({**PG.PADRAO, "roupa": "armadura_neon"}, {"roupa:armadura_neon"})["roupa"] == "armadura_neon"


def test_normalizar_tolera_peca_removida_e_vazio():
    assert PG.normalizar(None) is None and PG.normalizar({}) is None
    n = PG.normalizar({"cabelo": "sumiu", "pele": "pele7"})
    assert n["cabelo"] == PG.PADRAO["cabelo"] and n["pele"] == "pele7"


def test_obrigatorio_so_para_conta_nova_sem_personagem():
    assert PG.obrigatorio("2026-12-20T10:00:00Z", None)
    assert not PG.obrigatorio("2026-01-05T10:00:00Z", None)            # conta antiga: opcional
    assert not PG.obrigatorio("2026-12-20T10:00:00Z", PG.PADRAO)


def test_perfil_guarda_personagem_e_publico_mostra():
    doc = PF.sanear({"usuario": "Wall", "nome": "Wall", "personagem": {**PG.PADRAO, "pele": "pele8"}})
    assert doc["personagem"]["pele"] == "pele8"
    pub = PF.publico(doc, "2026-01-01", {"nivel": 1, "titulo": "", "xp": 0, "conquistas": 0, "conquistas_total": 0}, None)
    assert pub["personagem"]["pele"] == "pele8"
    assert PF.sanear({"usuario": "Wall"})["personagem"] is None                     # perfil antigo continua igual
