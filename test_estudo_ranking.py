from datetime import date

import estudo_ranking as ER


def test_so_primeira_vez_pontua():
    assert ER.pontos(True, False) == ER.PTS_LICAO
    assert ER.pontos(True, True) == ER.PTS_LICAO + ER.PTS_PERFEITA
    assert ER.pontos(False, True) == 0                      # refazer lição não pontua


def test_semana_zera_na_segunda():
    seg, dom = date(2026, 12, 14), date(2026, 12, 20)
    assert ER.semana_id(seg) == ER.semana_id(dom) != ER.semana_id(date(2026, 12, 21))
    doc = ER.somar({}, ER.semana_id(seg), 10)
    doc = ER.somar(doc, ER.semana_id(dom), 15)
    assert ER.pts_da_semana(doc, ER.semana_id(dom)) == 25
    assert ER.pts_da_semana(doc, ER.semana_id(date(2026, 12, 21))) == 0
    assert ER.somar(doc, ER.semana_id(date(2026, 12, 21)), 10)["pts"] == 10


def test_documento_adulterado_nao_quebra():
    assert ER.pts_da_semana({"semana": "x", "pts": "abc"}, "x") == 0
    assert ER.pts_da_semana({"semana": "x", "pts": 10**9}, "x") == ER.PTS_MAX


from test_api import cli, EU  # noqa: E402,F401  (fixture)


def test_rota_do_ranking_de_estudo(cli):
    import banco
    from api.main import _agora_brt
    banco.sis_estado_gravar(EU, ER.CHAVE, ER.somar({}, ER.semana_id(_agora_brt().date()), 15))
    j = cli.get("/ranking/estudo/tela").json()
    assert j["jogo"] == "estudo" and j["eu"]["valor"] == 15 and j["linhas"][0]["eu"]
