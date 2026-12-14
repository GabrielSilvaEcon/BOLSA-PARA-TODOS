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
    with pytest.raises(PG.ErroPersonagem):
        PG.validar({**PG.PADRAO, "boca": "variant07"})                    # careta fora do editor


def test_item_pago_so_com_compra(monkeypatch):
    monkeypatch.setitem(PG.CATALOGO, "oculos", {"nome": "Óculos", "pecas": PG.CATALOGO["oculos"]["pecas"] + [PG._p("visor_neon", "Visor neon", preco=150)]})
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar({**PG.PADRAO, "oculos": "visor_neon"})
    assert PG.validar({**PG.PADRAO, "oculos": "visor_neon"}, {"oculos:visor_neon"})["oculos"] == "visor_neon"


def test_catalogo_adventurer():
    assert len(PG.CATALOGO["cabelo"]["pecas"]) == 46 and len(PG.CORES["cor_cabelo"]) == 14
    assert len(PG.CATALOGO["olhos"]["pecas"]) == 24 and len(PG.CATALOGO["boca"]["pecas"]) == 19


def test_normalizar_tolera_peca_removida_e_vazio():
    assert PG.normalizar(None) is None and PG.normalizar({}) is None
    n = PG.normalizar({"cabelo": "sumiu", "pele": "pele7"})
    assert n["cabelo"] == PG.PADRAO["cabelo"] and n["pele"] == "pele7"


def test_obrigatorio_para_toda_conta_sem_personagem():
    assert PG.obrigatorio("2026-12-20T10:00:00Z", None)
    assert PG.obrigatorio("2026-01-05T10:00:00Z", None)                # conta antiga também: avatares de bichos saíram
    assert not PG.obrigatorio("2026-12-20T10:00:00Z", PG.PADRAO)


def test_perfil_guarda_personagem_e_publico_mostra():
    doc = PF.sanear({"usuario": "Wall", "nome": "Wall", "personagem": {**PG.PADRAO, "pele": "pele8"}})
    assert doc["personagem"]["pele"] == "pele8"
    pub = PF.publico(doc, "2026-01-01", {"nivel": 1, "titulo": "", "xp": 0, "conquistas": 0, "conquistas_total": 0}, None)
    assert pub["personagem"]["pele"] == "pele8"
    assert PF.sanear({"usuario": "Wall"})["personagem"] is None                     # perfil antigo continua igual


def test_itens_da_loja_bloqueados_ate_comprar():
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar({**PG.PADRAO, "chapeu": "coroa"})
    assert PG.validar({**PG.PADRAO, "chapeu": "bandana", "piercing": "piercing"}, {"chapeu:bandana", "piercing:piercing"})["chapeu"] == "bandana"
    cab = next(a for a in PG.catalogo_tela()["abas"] if a["id"] == "chapeu")
    assert [i["liberado"] for i in cab["itens"]] == [True, False, False, False, False, False]


def test_itens_avatar_viram_produtos_da_loja():
    import tickercoins as TC
    p = TC.produto("av_chapeu_coroa")
    assert p["preco"] == 500 and p["raridade"] == "lendario" and p["efeito"] == {"kind": "avatar", "campo": "chapeu", "peca": "coroa"}
    ids = {x["id"] for x in TC.produtos() if x["efeito"]["kind"] == "avatar"}
    assert {"av_chapeu_bandana", "av_chapeu_bone", "av_chapeu_touca", "av_chapeu_headset", "av_chapeu_coroa", "av_piercing_piercing",
            "av_cabelo_long17", "av_cabelo_short03", "av_cor_cabelo_verde", "av_oculos_variant03", "av_brinco_variant06"} <= ids
    assert TC.produto("av_cabelo_long17")["raridade"] == "epico" and TC.produto("av_cabelo_short03")["raridade"] == "raro"
    assert "av_cabelo_short04" not in ids and "av_cor_cabelo_preto" not in ids          # o simples continua grátis


def test_quem_ja_usava_peca_que_virou_paga_continua_com_ela():
    antes = {**PG.PADRAO, "cabelo": "long17", "cor_cabelo": "verde"}
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar(antes)
    assert PG.validar({**antes, "olhos": "variant01"}, PG.liberadas(set(), antes))["cabelo"] == "long17"
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar({**antes, "cabelo": "long16"}, PG.liberadas(set(), antes))


def test_bot_tem_personagem_fixo_e_so_com_pecas_gratis():
    a, b = PG.de_bot("Lucas"), PG.de_bot("Lucas")
    assert a == b and PG.normalizar(a) == a
    assert PG.validar(a) == a                                   # sem nada comprado: só peças grátis
    assert len({str(PG.de_bot(f"Bot{i}")) for i in range(20)}) > 15
