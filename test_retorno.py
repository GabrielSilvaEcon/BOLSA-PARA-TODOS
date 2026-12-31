"""Painel de retorno: conta certo quem volta, não atrapalha o jogo, só a administração vê e nada identifica alguém."""
import json
from datetime import date, timedelta

import pytest

import api.main as API
import banco
import retorno as RE
from test_social_api import dois  # noqa: F401

A, B = "ana@x.com", "bia@x.com"
H = date(2027, 3, 31)


def d(n):
    return H - timedelta(days=n)


def s(*ns):
    return {d(n).isoformat() for n in ns}


@pytest.fixture(autouse=True)
def limpo():
    RE._VISTOS.clear()
    RE._PAINEL.clear()
    banco._CFG_CACHE.clear()
    yield


def test_volta_no_dia_certo():
    contas = [(d(5), s(5, 4)), (d(5), s(5, 3)), (d(8), s(8, 7, 1)), (d(1), s(1, 0))]
    v = {x["dias"]: x for x in RE.voltas(contas, d(100), H)}
    assert (v[1]["de"], v[1]["voltaram"], v[1]["pct"]) == (3, 2, 67)     # quem criou ontem ainda não entra: hoje não acabou
    assert (v[7]["de"], v[7]["voltaram"]) == (1, 1)
    assert v[30] == {"dias": 30, "de": 0, "voltaram": 0, "pct": None}   # sem ninguém para avaliar não vira 0%


def test_dia_sem_medicao_nao_conta_como_desistencia():
    contas = [(d(5), set()), (d(3), s(3))]
    assert RE.voltas(contas, d(4), H)[0]["de"] == 1                      # D+1 do primeiro caiu no dia em que a medição começou (pela metade)


def test_conta_de_61_dias_ainda_tem_o_dia_30_guardado():
    doc = {}
    for n in (60, 45, 30, 0):
        doc = RE.juntar(doc, d(n))
    assert d(30).isoformat() in doc["dias"] and d(60).isoformat() in doc["dias"]
    assert len(RE.juntar({"dias": [d(n).isoformat() for n in range(200)]}, H)["dias"]) == RE.GUARDA


def test_caminho_e_paradas():
    ls = [{"comeco": "fim", "partidas": 4, "licao": True, "voltou": True}, {"comeco": "fim", "partidas": 1, "licao": False, "voltou": False},
          {"comeco": "avatar", "partidas": 0, "licao": False, "voltou": False}, {"comeco": "partida1", "partidas": 0, "licao": False, "voltou": False}]
    assert [(x["id"], x["n"], x["pct"]) for x in RE.caminho(ls)] == [("conta", 4, 100), ("comeco", 2, 50), ("partida1", 2, 50), ("partida3", 1, 25), ("licao", 1, 25), ("voltou", 1, 25)]
    assert {x["id"]: x["n"] for x in RE.paradas(ls)} == {"partida1": 1, "cofre": 0, "avatar": 1, "mesa": 0, "partida2": 0}
    assert RE.caminho([])[0]["pct"] is None


def test_as_etapas_sao_as_do_comeco():
    import comeco
    assert tuple(RE.PARADAS) == comeco.ETAPAS[:-1]


def test_entrar_anota_o_dia_uma_vez_so(dois, monkeypatch):  # noqa: F811
    ana, _ = dois
    assert banco.sis_estado_ler(A, RE.CH) == {"dias": [RE.hoje().isoformat()]}
    RE._VISTOS.clear()
    gravou, real = [], banco.sis_estado_gravar
    monkeypatch.setattr(banco, "sis_estado_gravar", lambda e, c, x: (gravou.append(c), real(e, c, x)))
    monkeypatch.setattr(RE, "hoje", lambda: date(2030, 1, 5))
    for _ in range(3):
        assert ana.get("/admin/eu").status_code == 200
    assert gravou.count(RE.CH) == 1


def test_banco_fora_do_ar_nao_para_o_jogo_nem_insiste(dois, monkeypatch):  # noqa: F811
    ana, _ = dois
    RE._VISTOS.clear()
    n, real = [], banco.sis_estado_ler

    def cai(e, c):
        if c == RE.CH:
            n.append(1)
            raise banco.ErroBanco("caiu")
        return real(e, c)
    monkeypatch.setattr(banco, "sis_estado_ler", cai)
    for _ in range(3):
        assert ana.get("/admin/eu").status_code == 200
    assert len(n) == 1


def test_so_a_administracao_ve_e_ninguem_e_identificado(dois):  # noqa: F811
    ana, bia = dois
    assert ana.get("/admin/retorno").status_code == 403
    banco.sis_atualizar_conta("id-" + B, {"papel": "admin"})
    API._CACHE_AUTH.clear()
    r = bia.get("/admin/retorno")
    assert r.status_code == 200, r.text
    r = r.json()
    assert r["contas"] == 1 and r["ativos"] == {"hoje": 1, "semana": 1, "mes": 1}      # quem administra não infla os números
    assert r["por_dia"][-1]["jogadores"] == 1
    txt = json.dumps(r)
    assert "@" not in txt and banco._h_conta(A) not in txt and "ana" not in txt.lower().replace("semana", "")


def test_os_dias_vao_na_copia_e_somem_com_a_conta(dois):  # noqa: F811
    import exportacao
    assert exportacao._estados(A)[RE.CH]["dados"]["dias"]
    banco._apagar("contas", {"email": A})
    assert banco.sis_estado_ler(A, RE.CH) == {}
