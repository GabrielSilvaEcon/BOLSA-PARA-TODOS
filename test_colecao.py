from datetime import datetime, timedelta, timezone

import colecao as CO
import loja_catalogo as LC
import personagem as PG
import tickercoins as TC

AGORA = datetime(2026, 7, 10, 12, tzinfo=timezone.utc)


def _monta(vigentes=(), eq=None, cfg=None):
    return CO.montar(LC.TODOS, list(vigentes), eq or {}, cfg, AGORA.date(), AGORA, TC._de_iso)


def _itens(d):
    return {x["id"]: x for a in d["abas"] for g in a["grupos"] for x in g["itens"]}


def test_todo_cenario_tem_colecao_e_aparece_uma_vez():
    ids = [p["id"] for p in PG.CATALOGO["cenario"]["pecas"]]
    assert len(ids) == len(set(ids))
    grupos = next(a for a in _monta()["abas"] if a["id"] == "cenario")["grupos"]
    assert [g["nome"] for g in grupos] == list(PG.COLECOES)
    assert sorted(x["id"] for g in grupos for x in g["itens"]) == sorted(f"av_cenario_{i}" for i in ids)


def test_novo_dura_tres_dias_e_some_quando_usa():
    def compra(dias):
        return {"produto_id": "av_cenario_brasil", "criado_em": (AGORA - timedelta(days=dias)).strftime("%Y-%m-%dT%H:%M:%S")}
    assert _itens(_monta([compra(1)]))["av_cenario_brasil"]["novo"]
    assert not _itens(_monta([compra(4)]))["av_cenario_brasil"]["novo"]
    x = _itens(_monta([compra(1)], cfg={**PG.PADRAO, "cenario": "brasil"}))["av_cenario_brasil"]
    assert x["em_uso"] and not x["novo"] and not x["tira"]


def test_item_de_temporada_so_aparece_na_epoca_ou_para_quem_tem():
    fora = next(p for p in LC.ITENS_SAZONAIS if p["efeito"]["kind"] in CO.KINDS and not LC.na_janela(p, AGORA.date())) if any(
        p["efeito"]["kind"] in CO.KINDS for p in LC.ITENS_SAZONAIS) else None
    if fora:
        assert fora["id"] not in _itens(_monta())
        assert _itens(_monta([{"produto_id": fora["id"], "criado_em": "2026-01-01T00:00:00"}]))[fora["id"]]["tem"]


def test_so_se_tira_o_que_tem_um_sem_nada():
    assert CO.da_para_tirar("av_chapeu_touca", "avatar") and CO.da_para_tirar("velas_x", "velas")
    assert not CO.da_para_tirar("av_cenario_brasil", "avatar") and not CO.da_para_tirar("av_cor_cabelo_platinado", "avatar")
    assert CO.partes("av_cor_cabelo_platinado") == ("cor_cabelo", "platinado") and CO.partes("av_cenario_nada") is None
