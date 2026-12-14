import analise_bloqueio as AB

OUT = {"indicadores": [{"n": i} for i in range(8)], "preco_justo": {"graham": {}}, "nota": {"x": 1},
       "resumo": [{"id": "preco"}, {"id": "saude"}]}


def test_desligado_nao_bloqueia_nada():
    cfg = AB.config({})
    assert not cfg["ligado"]
    assert AB.pode_abrir(cfg, "gratuito", {}, "2026-12-14", "PETR4")[0]
    assert AB.aplicar(OUT, cfg, "gratuito") == {**OUT, "bloqueios": {}}


def test_gratuito_tem_tres_ativos_por_dia():
    cfg = AB.config({"ligado": True})
    uso = {}
    for tk in ("A", "B", "C"):
        ok, uso = AB.pode_abrir(cfg, "gratuito", uso, "d1", tk)
        assert ok
    assert AB.pode_abrir(cfg, "gratuito", uso, "d1", "A")[0]          # rever o mesmo não gasta
    assert not AB.pode_abrir(cfg, "gratuito", uso, "d1", "D")[0]
    assert AB.pode_abrir(cfg, "gratuito", uso, "d2", "D")[0]          # outro dia, zera
    assert AB.pode_abrir(cfg, "plus", uso, "d1", "D")[0]


def test_o_que_cada_plano_ve():
    cfg = AB.config({"ligado": True})
    g = AB.aplicar(OUT, cfg, "gratuito")
    assert len(g["indicadores"]) == AB.INDICADORES_GRATIS and g["preco_justo"] == {} and g["nota"] is None
    assert [r["id"] for r in g["resumo"]] == ["saude"] and set(g["bloqueios"]) == {"indicadores", "preco_justo", "nota", "conclusao"}
    p = AB.aplicar(OUT, cfg, "plus")
    assert len(p["indicadores"]) == 8 and p["preco_justo"] and p["nota"] is None and set(p["bloqueios"]) == {"nota", "conclusao"}
    assert AB.aplicar(OUT, cfg, "premium")["bloqueios"] == {}
