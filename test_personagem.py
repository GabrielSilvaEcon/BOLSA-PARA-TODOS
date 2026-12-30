"""Criador de personagem: catálogo, validação, normalização, obrigatoriedade e gravação no perfil sem mexer no resto."""
import pytest

import perfis as PF
import personagem as PG
from test_api import cli  # noqa: F401  (mesma conta de teste)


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
    assert len(PG.CATALOGO["cabelo"]["pecas"]) == 46 and len(PG.CORES["cor_cabelo"]) == 19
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
    assert [i["liberado"] for i in cab["itens"]] == [True] + [False] * (16 + len(PG.CABECAS_LIGA))


def test_itens_avatar_viram_produtos_da_loja():
    import tickercoins as TC
    p = TC.produto("av_chapeu_coroa")
    assert p["preco"] == 500 and p["raridade"] == "lendario" and p["efeito"] == {"kind": "avatar", "campo": "chapeu", "peca": "coroa"}
    ids = {x["id"] for x in TC.produtos() if x["efeito"]["kind"] == "avatar"}
    assert {"av_chapeu_bandana", "av_chapeu_bone", "av_chapeu_touca", "av_chapeu_headset", "av_chapeu_coroa", "av_piercing_piercing",
            "av_cabelo_long17", "av_cabelo_short03", "av_cor_cabelo_verde", "av_oculos_variant03", "av_brinco_variant06"} <= ids
    assert TC.produto("av_cabelo_long17")["raridade"] == "epico" and TC.produto("av_cabelo_short03")["raridade"] == "raro"
    assert "av_cabelo_short04" not in ids and "av_cor_cabelo_preto" not in ids          # o simples continua grátis


def test_conta_nova_so_tem_o_avatar_e_o_banner_basicos():
    """Decisão do dono: o resto dos visuais é da Loja, dos cofres, das ligas e do Passe. Todo tom de pele é sempre grátis."""
    import comeco
    import loja_catalogo as LC
    livres = {k: [i for i, p in PG._ids(k).items() if not p["preco_tc"]] for k in PG.CAMPOS}
    assert len(livres["pele"]) == len(PG.PELES) and livres["cenario"] == ["alta"]
    assert {k: len(v) for k, v in livres.items() if k != "pele"} == {"cabelo": 8, "cor_cabelo": 5, "olhos": 4, "sobrancelhas": 3, "boca": 4, "detalhe": 1, "oculos": 2,
                                                                     "brinco": 1, "chapeu": 1, "piercing": 1, "barba": 2, "fundo": 1, "cenario": 1,
                                                                     "corpo": 2, "jaqueta": 1, "calca": 1, "tenis": 1}
    assert PG.validar(PG.PADRAO) and all(set(v) <= set(livres[k]) for k, v in comeco.KIT.items())
    a_venda = {i["id"] for i in LC.TODOS}
    assert all(f"av_{k}_{i}" in a_venda for k in PG.CAMPOS for i, p in PG._ids(k).items() if p["preco_tc"])      # toda peça bloqueada existe na Loja (ou na liga)


def test_quem_ja_usava_peca_que_virou_paga_continua_com_ela():
    antes = {**PG.PADRAO, "cabelo": "long17", "cor_cabelo": "verde"}
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar(antes)
    assert PG.validar({**antes, "olhos": "variant01"}, PG.liberadas(set(), antes))["cabelo"] == "long17"
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar({**antes, "cabelo": "long16"}, PG.liberadas(set(), antes))


def test_bot_tem_personagem_fixo_e_so_com_pecas_simples():
    a, b = PG.de_bot("Lucas"), PG.de_bot("Lucas")
    assert a == b and PG.normalizar(a) == a
    assert all(PG._ids(k)[a[k]]["preco_tc"] <= PG.PRECO_BOT for k in PG.CAMPOS)
    assert len({str(PG.de_bot(f"Bot{i}")) for i in range(20)}) > 15


def test_toda_peca_tem_desenho_e_as_novas_batem_com_o_gerador():
    import os
    import sys
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "tools"))
    import pecas_avatar as A
    grupos = {"cabelo": "hair", "olhos": "eyes", "sobrancelhas": "eyebrows", "boca": "mouth", "detalhe": "features", "oculos": "glasses", "brinco": "earrings"}
    d = PG._pecas()
    for campo, cat in PG.CATALOGO.items():
        for x in cat["pecas"]:
            if campo == "cenario":
                assert x["id"] in ("alta", "calmo") or os.path.exists(f"app/assets/perfil/cenario_{x['id']}.webp"), x["id"]
                continue
            if campo == "corpo":
                assert all(os.path.exists(f"app/assets/{p}corpo_pe.webp") for p in (("mulher/", "uniforme/mulher_") if x["id"] == "feminino" else ("resultado/", "uniforme/")))
                continue
            if campo in PG.UNIFORME:                                              # a roupa é pintada pelo app: cada cor precisa existir lá
                linha = next(l for l in open("app/lib/uniforme.dart", encoding="utf-8") if l.startswith(f"  '{campo}': {{"))
                assert x["id"] == "original" or f"'{x['id']}': 0x" in linha, (campo, x["id"])
                continue
            if x["id"] in d["liga_lugar"]:                                        # peça de liga: é arte (test_peca_de_liga_no_svg)
                continue
            if x["id"] not in ("nenhum", "careca"):
                assert x["id"] in d.get(grupos.get(campo, ""), {}) or x["id"] in d["loja"], (campo, x["id"])
    assert all(d["loja"][k] == v for k, v in A.PECAS.items())                      # mudou o desenho: rode tools/pecas_avatar.py


def test_app_tem_as_mesmas_cores_do_servidor():
    import re
    t = open("app/lib/personagem/personagem.dart", encoding="utf-8").read()
    for i, _, h in PG.CORES_CABELO + PG.PELES + [f for f in PG.FUNDOS if f[0] != "auto"]:
        assert re.search(rf"'{i}': '{h[1:].lower()}'", t), i


def test_fundo_do_circulo():
    assert [i for i, p in PG._ids("fundo").items() if not p["preco_tc"]] == ["auto"]
    assert PG.fundo_de(PG.PADRAO) is None and PG.fundo_de({**PG.PADRAO, "pele": "pele8"}) == "#7CC8F5"      # pele escura não some no fundo escuro
    assert PG.fundo_de({**PG.PADRAO, "pele": "pele8", "fundo": "noite"}) == "#1C3A66"                       # a escolha da pessoa vale
    assert PG.normalizar({"pele": "pele2"})["fundo"] == "auto" and PG.normalizar({"pele": "pele2"})["barba"] == "nenhum"   # avatar antigo
    assert 'fill="#1C3A66"' in PG.svg({**PG.PADRAO, "fundo": "noite"}) and "<rect x=\"50\"" not in PG.svg(PG.PADRAO)
    assert 'barba' in PG.CAMPOS and PG._pecas()["loja"]["barba_fino"].split("{{")[0] in PG.svg({**PG.PADRAO, "barba": "barba_fino"})


def test_peca_de_liga_no_svg():
    """As peças das ligas são arte: entram atrás e na frente da cabeça, e todas têm arquivo e medidas."""
    import pathlib
    p, pasta = PG._pecas(), pathlib.Path(__file__).parent / "app" / "assets" / "personagem"
    ids = [c[0] for c in PG.CABECAS_LIGA]
    assert set(p["liga_lugar"]) == set(p["liga_busto"]) == set(ids)
    for i in ids:
        assert (pasta / f"{i}.webp").exists() and (pasta / f"{i}_fundo.webp").exists() == (i in p["liga_fundo"])
        s = PG.svg({**PG.PADRAO, "chapeu": i})
        assert s.count("<image ") == 1 + (i in p["liga_fundo"]) and ("clip-path" in s) == (i in p["liga_corte"])
    assert "<image " not in PG.svg({**PG.PADRAO, "chapeu": "cartola"}) and 'viewBox="50 50 662 662"' in PG.svg(PG.PADRAO)


def test_uniforme_so_o_original_e_gratis():
    """Decisão do dono: jaqueta, calça e tênis só são grátis na cor original; as outras são itens pagos da Loja."""
    import colecao as CO
    import tickercoins as TC
    for campo in PG.UNIFORME:
        assert PG.PADRAO[campo] == "original" and [i for i, p in PG._ids(campo).items() if not p["preco_tc"]] == ["original"]
        assert all(TC.produto(f"av_{campo}_{i}")["preco"] == p["preco_tc"] for i, p in PG._ids(campo).items() if p["preco_tc"])
    with pytest.raises(PG.ErroPersonagem, match="Loja"):
        PG.validar({**PG.PADRAO, "tenis": "ouro"})
    assert PG.validar({**PG.PADRAO, "tenis": "ouro"}, {"tenis:ouro"})["tenis"] == "ouro"
    assert PG.normalizar({"cabelo": "short04"})["jaqueta"] == "original"      # avatar de antes do uniforme
    assert CO.partes("av_jaqueta_rosa") == ("jaqueta", "rosa") and CO.da_para_tirar("av_jaqueta_rosa", "avatar")


def test_corpo_masculino_e_feminino_sao_gratis():
    assert [(i, p["preco_tc"]) for i, p in PG._ids("corpo").items()] == [("masculino", 0), ("feminino", 0)]
    assert PG.validar({**PG.PADRAO, "corpo": "feminino"})["corpo"] == "feminino"
    assert PG.normalizar({"cabelo": "short04"})["corpo"] == "masculino"      # avatar de antes da escolha
    bots = [PG.de_bot(f"Bot{i}") for i in range(60)]
    assert {b["corpo"] for b in bots} == {"masculino", "feminino"}
    assert not any(b["corpo"] == "feminino" and (b["barba"] != "nenhum" or b["cabelo"].startswith("short")) for b in bots)


def test_app_antigo_nao_apaga_o_uniforme(cli, monkeypatch):  # noqa: F811
    import api.main as M
    monkeypatch.setattr(M, "_pg_compradas", lambda q: {"tenis:ouro"})
    salva = lambda c: cli.post("/perfil/personagem", json={"personagem": c})          # noqa: E731
    assert salva({**PG.PADRAO, "tenis": "ouro", "corpo": "feminino"}).status_code == 200
    assert salva({k: v for k, v in PG.PADRAO.items() if k not in (*PG.UNIFORME, "corpo")}).status_code == 200      # app de antes do uniforme
    p = cli.get("/perfil/personagem").json()["personagem"]
    assert p["tenis"] == "ouro" and p["corpo"] == "feminino"
    assert cli.post("/colecao/usar", json={"id": "av_tenis_ouro", "tirar": True}).status_code == 200
    assert cli.get("/perfil/personagem").json()["personagem"]["tenis"] == "original"
