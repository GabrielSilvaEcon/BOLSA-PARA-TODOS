"""Troca de cartas no clã: 1 por 1, só repetidas, a oferecida fica guardada e volta em 24 h, uma proposta por pessoa, só entre membros."""
import pytest

import setups as SU
import setups_dados as SD
from test_clan_api import como, corpo, limpar  # noqa: F401
from test_clan_servico import db  # noqa: F401

AG = "2026-12-17T10:00:00"


def _doc(**frag):
    d = SU.colecao_vazia()
    d["frag"] = dict(frag)
    return d


def test_propor_guarda_a_carta_e_cancelar_devolve():
    a = _doc(martelo=1)
    with pytest.raises(SU.ErroSetup, match="repetido"):
        SU.propor_troca(a, "enforcado", "martelo", "c1", "t0", 0, AG)
    with pytest.raises(SU.ErroSetup, match="diferentes"):
        SU.propor_troca(a, "martelo", "martelo", "c1", "t0", 0, AG)
    with pytest.raises(SU.ErroSetup, match="mais troféus"):
        SU.propor_troca(a, "martelo", "tres_corvos", "c1", "t0", 0, AG)
    assert a["frag"]["martelo"] == 1                                            # proposta recusada não mexe em nada
    SU.propor_troca(a, "martelo", "enforcado", "c1", "t1", 500, AG)
    assert a["frag"]["martelo"] == 0 and SU.normalizar(a)["troca"]["id"] == "t1"
    with pytest.raises(SU.ErroSetup, match="proposta aberta"):
        SU.propor_troca(a, "martelo", "enforcado", "c1", "t2", 500, AG)
    assert SU.cancelar_troca(a) and not SU.cancelar_troca(a) and a["frag"]["martelo"] == 1


def test_proposta_vence_em_24_horas_e_a_carta_volta_uma_vez():
    a = _doc(martelo=2)
    SU.propor_troca(a, "martelo", "enforcado", "c1", "t1", 500, AG)
    assert not SU.vencer_troca(a, "2026-12-18T09:59:00") and a["troca"]
    assert SU.vencer_troca(a, "2026-12-18T10:00:00") and a["frag"]["martelo"] == 2
    assert not SU.vencer_troca(a, "2026-12-19T10:00:00") and a["frag"]["martelo"] == 2


def test_aceitar_troca_uma_por_uma_e_nada_se_perde():
    a, b = _doc(martelo=1), _doc(enforcado=1)
    SU.propor_troca(a, "martelo", "enforcado", "c1", "t1", 500, AG)
    with pytest.raises(SU.ErroSetup, match="não existe"):
        SU.aceitar_troca(a, b, "t1", "c2", 0, AG)                               # proposta de outro clã
    with pytest.raises(SU.ErroSetup, match="repetido"):
        SU.aceitar_troca(a, _doc(), "t1", "c1", 0, AG)
    antes = SU.tem(b, "martelo"), SU.tem(a, "enforcado")
    r = SU.aceitar_troca(a, b, "t1", "c1", 0, AG)
    assert (r["liberou"], r["liberou_dono"]) == (not antes[0], not antes[1])
    assert SU.tem(b, "martelo") and SU.tem(a, "enforcado") and a["troca"] is None and b["frag"]["enforcado"] == 0
    with pytest.raises(SU.ErroSetup, match="não existe"):
        SU.aceitar_troca(a, b, "t1", "c1", 0, AG)                               # segundo toque


def test_quem_aceita_nao_leva_carta_de_liga_mais_alta():
    a, b = _doc(tres_corvos=1), _doc(martelo=1)
    SU.propor_troca(a, "tres_corvos", "martelo", "c1", "t1", 5000, AG)
    if not SU.tem(b, "tres_corvos"):
        with pytest.raises(SU.ErroSetup, match="mais troféus"):
            SU.aceitar_troca(a, b, "t1", "c1", 0, AG)
        assert a["troca"] and b["frag"]["martelo"] == 1


def test_fluxo_pela_api(db, monkeypatch):
    monkeypatch.setattr(SD, "trofeus", lambda e: 500)                               # já abre o Enforcado
    a, b, fora = como("u00@x"), como("u01@x"), como("u05@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001", "deposito": 30_000}).status_code == 200
    url = f"/clas/{cid}/trocas"
    assert a.post(url, json={"da": "martelo", "quer": "enforcado"}).status_code == 400          # não tem repetida
    for e, sid in (("u00@x", "martelo"), ("u01@x", "enforcado")):
        doc = SD.ler_para_gravar(e); doc["frag"][sid] = 2; SD.gravar(e, doc)
    op = a.get(url + "/opcoes").json()
    assert [c["id"] for c in op["dar"]] == ["martelo"] and op["dar"][0]["tenho"] == 2 and "enforcado" in [c["id"] for c in op["querer"]] and op["aberta"] is None
    r = a.post(url, json={"da": "martelo", "quer": "enforcado"})
    assert r.status_code == 200, r.text
    minha = r.json()["trocas"][0]
    assert minha["meu"] and not minha["posso"] and minha["da"]["nome"] == "Martelo" and minha["quer"]["nome"] == "Enforcado"
    assert a.post(url, json={"da": "martelo", "quer": "enforcado"}).status_code == 400          # uma por vez
    vista = b.get(url).json()["trocas"][0]
    assert vista["posso"] and vista["quer"]["tenho"] == 2
    pedido = {"de": "u00@x", "troca": minha["id"]}
    assert a.post(url + "/aceitar", json=pedido).status_code == 400                             # a própria
    assert fora.get(url).status_code == 400 and fora.post(url + "/aceitar", json=pedido).status_code == 400
    r = b.post(url + "/aceitar", json=pedido)
    assert r.status_code == 200 and r.json()["trocas"] == [] and r.json()["troca"]["recebi"]["id"] == "martelo"
    assert b.post(url + "/aceitar", json=pedido).status_code == 400                             # não entrega duas vezes
    assert SD.ler("u00@x")["frag"]["martelo"] == 1 and SD.ler("u01@x")["frag"]["enforcado"] == 1
    assert SU.tem(SD.ler("u00@x"), "enforcado") and SU.tem(SD.ler("u01@x"), "martelo")
    assert a.post(url, json={"da": "martelo", "quer": "enforcado"}).status_code == 200
    assert a.post(url + "/cancelar").json()["trocas"] == [] and SD.ler("u00@x")["frag"]["martelo"] == 1


def test_hora_da_proposta_vai_no_relogio_do_bate_papo():
    """A coleção guarda a hora de Brasília e o bate-papo usa UTC: sem converter, a proposta apareceria 3 horas acima na conversa."""
    import setups_dados as SD
    assert SD._utc("2026-03-01T22:30:05") == "2026-03-02T01:30:05.000Z"
    assert SD._utc("") == ""
