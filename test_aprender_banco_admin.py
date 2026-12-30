"""Painel do banco de perguntas do Aprender (aprender_banco_admin.py e rotas /admin/aprender/banco)."""
import datetime as dt

import aprender_banco_admin as AB
import jornada_conteudo as J
from test_api import EU, cli  # noqa: F401  (mesma conta de teste)


def test_resumo_conta_todas_as_perguntas_uma_vez():
    r = AB.resumo(dt.date(2026, 12, 6))
    assert r["geral"]["total"] == sum(len(l["exercicios"]) for l in J.LICOES)
    assert sum(r["geral"][e] for e in AB.ESTADOS) == r["geral"]["total"]
    assert {a["id"] for a in r["areas"]} >= {"financas", "investimentos", "cripto", "trading", "especializacoes"}


def test_estados_da_pergunta():
    hoje = dt.date(2026, 12, 6)
    boa = {"fonte": ["b3_vela"], "validado": "2026-12-01"}
    assert AB._estado(boa, hoje) == ("ok", 5)
    assert AB._estado({"fonte": ["b3_vela"], "validado": "2025-01-01"}, hoje)[0] == "vencida"
    assert AB._estado({"fonte": ["b3_vela"]}, hoje)[0] == "sem_data"
    assert AB._estado({}, hoje)[0] == "sem_fonte"
    assert AB._estado({"fonte": ["nao_existe"], "validado": "2026-12-01"}, hoje)[0] == "fonte_quebrada"
    assert AB._estado({"fonte": "b3_vela", "validado": "lixo"}, hoje)[0] == "sem_data"      # fonte única em texto e data ilegível


def test_trilhas_novas_estao_ok_e_sem_fonte_quebrada():
    for aid in ("investimentos", "cripto", "tecnica", "especializacoes"):
        d = AB.area(aid, dt.date(2026, 12, 7))
        novas = [t for t in d["trilhas"] if t["id"].startswith("ub_")]
        assert novas, aid
        assert all(t["contagem"]["ok"] >= t["contagem"]["total"] * 0.6 and not t["contagem"]["fonte_quebrada"] and not t["contagem"]["sem_data"] for t in novas), (aid, [t["contagem"] for t in novas])
    assert all(a["contagem"]["fonte_quebrada"] == 0 for a in AB.resumo()["areas"])           # nenhuma fonte citada que não exista


def test_area_inexistente_e_detalhe():
    assert AB.area("nao_existe") is None
    d = AB.area("cripto")
    p = d["trilhas"][0]["licoes"][0]["perguntas"][0]
    assert p["fontes"] and p["fontes"][0]["url"].startswith("https://") and p["pergunta"]


def test_rotas_so_para_administrador(cli):
    import api.main as A
    import banco
    assert cli.get("/admin/eu").json() == {"admin": False}
    assert cli.get("/admin/aprender/banco").status_code == 403
    assert cli.get("/admin/aprender/banco/cripto").status_code == 403
    banco.sis_atualizar_conta("id-" + EU, {"papel": "admin"})
    A._CACHE_AUTH.clear()
    try:
        assert cli.get("/admin/eu").json() == {"admin": True}
        r = cli.get("/admin/aprender/banco").json()
        assert r["geral"]["total"] > 0 and r["validade_dias"] == AB.VALIDADE_DIAS
        assert cli.get("/admin/aprender/banco/cripto").json()["trilhas"]
        assert cli.get("/admin/aprender/banco/xyz").status_code == 404
    finally:
        banco.sis_atualizar_conta("id-" + EU, {"papel": "usuario"})
        A._CACHE_AUTH.clear()
