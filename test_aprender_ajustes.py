"""Ajustes do banco de perguntas feitos pela administração (aprender_ajustes.py, migração 008 e rotas /admin/aprender/pergunta)."""
import datetime as dt
import sqlite3

import pytest

import aprender_ajustes as AJ
import aprender_ajustes_schema as S
import aprender_banco_admin as AB
import banco
import edu_conteudo as E
import jornada_conteudo as J
from test_api import EU, cli  # noqa: F401

PID = "l_div_1"          # escolha, com fonte
HOJE = dt.date.today().isoformat()


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "aj.db")
    banco.migrar_sqlite()
    AJ._estado["quando"] = 0.0
    yield
    AJ.recarregar()                                   # banco de teste vazio de novo: desfaz o que ficou na memória
    for k in list(E.FONTES):
        if k in AJ._FONTES_NOVAS:
            E.FONTES.pop(k, None)
    AJ._FONTES_NOVAS.clear()
    banco.usar_sqlite(None)


def test_tabelas_no_sqlite(db, tmp_path):
    with sqlite3.connect(tmp_path / "aj.db") as c:
        nomes = {r[0] for r in c.execute("select name from sqlite_master where type='table'")}
    assert {"apr_ajustes", "apr_fontes"} <= nomes


def test_sql_da_migracao_008():
    s = S.sql_subida()
    for t in ("apr_ajustes", "apr_fontes"):
        assert f"alter table {t} enable row level security;" in s
    assert "revoke all" in s and "(8," in s and s.rstrip().endswith("commit;")
    assert s.lower().count("create table") == s.lower().count("create table if not exists") == 2
    assert all(l.startswith("drop table if exists apr_") for l in S.sql_reversao().splitlines() if l.lower().startswith("drop"))
    assert "versao = 8" in S.sql_validacao()


def test_arquivos_da_migracao_estao_em_dia():
    from pathlib import Path
    pasta = Path(__file__).with_name("docs") / "migracoes"
    assert (pasta / "aj_008_subir.sql").read_text(encoding="utf-8") == S.sql_subida()
    assert (pasta / "aj_008_validar.sql").read_text(encoding="utf-8") == S.sql_validacao()
    assert (pasta / "aj_008_reverter.sql").read_text(encoding="utf-8") == S.sql_reversao()


def test_salvar_aplica_na_hora_e_voltar_ao_original_desfaz(db):
    orig = dict(J.EX_POR_ID[PID])
    d = AJ.salvar(PID, {"explicacao": "Texto novo da explicação.", "validado": HOJE}, "h1")
    assert d["editada"] and J.EX_POR_ID[PID]["explicacao"] == "Texto novo da explicação."
    assert d["historico"] and d["historico"][0]["antes"]["explicacao"] == orig["explicacao"]
    assert PID in AJ.ids_editados()
    d2 = AJ.voltar_ao_original(PID)
    assert not d2["editada"] and J.EX_POR_ID[PID]["explicacao"] == orig["explicacao"] and J.EX_POR_ID[PID]["validado"] == orig["validado"]
    assert PID not in AJ.ids_editados()


def test_nunca_mexe_em_alternativas_nem_resposta(db):
    orig = {k: J.EX_POR_ID[PID][k] for k in ("opcoes", "correta", "tipo")}
    AJ.salvar(PID, {"pergunta": "Dividendos, no mercado de ações, são…"}, "h1")
    assert {k: J.EX_POR_ID[PID][k] for k in orig} == orig


def test_recusas(db):
    with pytest.raises(AJ.ErroAjuste, match="Nada mudou"):
        AJ.salvar(PID, {"explicacao": J.EX_POR_ID[PID]["explicacao"]}, "h")
    with pytest.raises(AJ.ErroAjuste, match="não existe no catálogo"):
        AJ.salvar(PID, {"fonte": ["inventada"]}, "h")
    with pytest.raises(AJ.ErroAjuste, match="AAAA-MM-DD"):
        AJ.salvar(PID, {"validado": "ontem"}, "h")
    with pytest.raises(AJ.ErroAjuste, match="futuro"):
        AJ.salvar(PID, {"validado": "2999-01-01"}, "h")
    with pytest.raises(AJ.ErroAjuste, match="data de conferência"):
        AJ.salvar(PID, {"fonte": ["b3_dividendos"], "validado": ""}, "h")
    outra = J.EX_POR_ID["l_div_2"]["pergunta"]
    with pytest.raises(AJ.ErroAjuste, match="outra pergunta"):
        AJ.salvar(PID, {"pergunta": outra}, "h")
    with pytest.raises(AJ.ErroAjuste, match="pelo menos|entre 1"):
        AJ.salvar(PID, {"pergunta": "   "}, "h")
    with pytest.raises(KeyError):
        AJ.detalhe("nao_existe_1")


def test_completar_mantem_o_espaco(db):
    pid = next(i for i, e in J.EX_POR_ID.items() if "___" in e["pergunta"] and not str(e["licao"]).startswith("lb_"))
    with pytest.raises(AJ.ErroAjuste, match="___"):
        AJ.salvar(pid, {"pergunta": "Sem espaço nenhum aqui."}, "h")


def test_iniciante_sem_numeros(db):
    pid = next(i for i, e in J.EX_POR_ID.items() if str(e["licao"]).startswith("lb_") and "___" not in e["pergunta"])
    with pytest.raises(AJ.ErroAjuste, match="números"):
        AJ.salvar(pid, {"pergunta": "Quanto são 2 mais 2?"}, "h")


def test_fonte_nova_entra_no_catalogo_e_pode_ser_usada(db):
    with pytest.raises(AJ.ErroAjuste, match="https"):
        AJ.cadastrar_fonte("minha_fonte", "Minha fonte", "http://exemplo.com/x", "h")
    with pytest.raises(AJ.ErroAjuste, match="chave"):
        AJ.cadastrar_fonte("A b", "Minha fonte", "https://exemplo.com/x", "h")
    with pytest.raises(AJ.ErroAjuste, match="Já existe"):
        AJ.cadastrar_fonte("b3_dividendos", "Outra", "https://exemplo.com/x", "h")
    AJ.cadastrar_fonte("minha_fonte", "Minha fonte", "https://exemplo.com/x", "h")
    assert E.FONTES["minha_fonte"][1] == "https://exemplo.com/x"
    AJ.salvar(PID, {"fonte": ["b3_dividendos", "minha_fonte"], "validado": HOJE}, "h")
    assert AB.area("investimentos")["contagem"]["fonte_quebrada"] == 0


def test_sem_as_tabelas_nada_quebra(db, monkeypatch):
    def falha(*a, **k):
        raise banco.ErroBanco("sem tabela")
    monkeypatch.setattr(banco, "_selecionar_todos", falha)
    assert AJ.recarregar() is False
    assert J.EX_POR_ID[PID]["pergunta"]
    with pytest.raises(AJ.ErroAjuste, match="migração 008"):
        monkeypatch.setattr(banco, "_selecionar", lambda *a, **k: [])
        monkeypatch.setattr(banco, "_inserir", falha)
        AJ.salvar(PID, {"explicacao": "Outro texto qualquer."}, "h")


def test_rotas_so_para_administrador_e_fluxo_completo(cli):
    import api.main as A
    fluxo = ("/admin/aprender/fontes", f"/admin/aprender/pergunta/{PID}")
    for u in fluxo:
        assert cli.get(u).status_code == 403
    assert cli.put(f"/admin/aprender/pergunta/{PID}", json={"explicacao": "x"}).status_code == 403
    assert cli.delete(f"/admin/aprender/pergunta/{PID}").status_code == 403
    assert cli.post("/admin/aprender/fonte", json={"chave": "abc", "titulo": "t", "url": "https://a.b/c"}).status_code == 403
    banco.sis_atualizar_conta("id-" + EU, {"papel": "admin"})
    A._CACHE_AUTH.clear()
    try:
        assert any(f["chave"] == "b3_dividendos" for f in cli.get("/admin/aprender/fontes").json()["fontes"])
        d = cli.get(f"/admin/aprender/pergunta/{PID}").json()
        assert d["alternativas"] and d["certa"] and not d["editada"]
        r = cli.put(f"/admin/aprender/pergunta/{PID}", json={"explicacao": "Explicação ajustada pelo painel.", "validado": HOJE})
        assert r.status_code == 200 and r.json()["atual"]["explicacao"] == "Explicação ajustada pelo painel."
        linha = next(p for t in cli.get("/admin/aprender/banco/investimentos").json()["trilhas"] for l in t["licoes"] for p in l["perguntas"] if p["id"] == PID)
        assert linha["editada"] is True
        assert cli.put(f"/admin/aprender/pergunta/{PID}", json={"fonte": ["inventada"]}).status_code == 400
        assert cli.get("/admin/aprender/pergunta/nao_existe_9").status_code == 404
        assert cli.delete(f"/admin/aprender/pergunta/{PID}").json()["editada"] is False
    finally:
        try:
            AJ.voltar_ao_original(PID)
        except Exception:
            pass
        banco.sis_atualizar_conta("id-" + EU, {"papel": "usuario"})
        A._CACHE_AUTH.clear()
