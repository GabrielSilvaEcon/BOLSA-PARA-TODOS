"""Cópia de segurança: cifrada, provada a cada dia, privada, e que devolve só o que sumiu."""
from datetime import date

import pytest

import backup_seg as BS
import banco
import copia_banco as CB
from test_regras_resultado import A, B
from test_social_api import dois  # noqa: F401


class Falso:
    """O balde privado, na memória."""

    def __init__(self):
        self.d, self.ok = {}, False

    def preparar(self):
        self.ok = True

    def guardar(self, n, b):
        assert self.ok
        self.d[n] = b

    def baixar(self, n):
        return self.d[n]

    def nomes(self):
        return list(self.d)

    def apagar(self, ns):
        for n in ns:
            self.d.pop(n)


@pytest.fixture
def balde(dois, monkeypatch):  # noqa: F811
    monkeypatch.setenv("BPT_BACKUP_CHAVE", BS.nova_chave())
    banco.sis_estado_gravar(A, "trofeus", {"trade": {"t": 777}, "ção": "ç"})
    return Falso()


def test_copia_diaria_guarda_prova_e_registra(balde):
    r = CB.rodar(balde, date(2026, 12, 28))
    assert r["linhas"] > 2 and banco.cfg_ler("copia_seguranca")["linhas"] == r["linhas"]
    p = balde.d["2026-12-28.thc"]
    assert A.encode() not in p and b"777" not in p[:200]
    with pytest.raises(Exception):
        CB.abrir(p, BS.nova_chave())                              # outra chave não abre
    with pytest.raises(Exception):
        CB.abrir(p[:-9] + b"x" * 9, CB.chave())                   # mexeram no arquivo: não abre
    d = CB.abrir(p, CB.chave())["tabelas"]
    assert "senha_hash" not in d["contas"][0] and not set(CB.FORA) & set(d)


def test_diferenca_na_volta_e_erro_e_nao_conta_como_feita(balde):
    dados = CB.ler_tudo()
    falta = {**dados, "contas": dados["contas"][:-1]}
    with pytest.raises(BS.ErroBackup):
        CB.provar(CB.empacotar(falta, CB.chave()), CB.chave(), dados)
    trocado = {**dados, "monitor_estado": [{**x, "dados": {"trade": {"t": 1}}} for x in dados["monitor_estado"]]}
    with pytest.raises(BS.ErroBackup):
        CB.provar(CB.empacotar(trocado, CB.chave()), CB.chave(), dados)
    balde.baixar = lambda n: b"THC1estragado"
    with pytest.raises(BS.ErroBackup):
        CB.rodar(balde, date(2026, 12, 28))
    assert not banco.cfg_ler("copia_seguranca")


def test_velhas_saem_depois_de_30_dias_e_o_resto_fica():
    n = ["2026-12-28.thc", "2026-11-29.thc", "2026-11-28.thc", "2026-01-01.thc", "outro.txt", "2020-01-01.txt"]
    assert CB.velhas(n, date(2026, 12, 28)) == ["2026-11-28.thc", "2026-01-01.thc"]


def test_recuperar_o_que_sumiu_sem_mexer_no_que_existe(balde):
    CB.rodar(balde, date(2026, 12, 28))
    d = CB.abrir(balde.d["2026-12-28.thc"], CB.chave())
    banco.sis_estado_gravar(B, "trofeus", {"trade": {"t": 5}})     # mudou depois da cópia
    banco._apagar("monitor_estado", {"email": A})                  # o acidente
    assert banco.sis_estado_ler(A, "trofeus") in (None, {})
    assert CB.recolocar(d, ["monitor_estado", "contas"])["contas"] == 0
    assert banco.sis_estado_ler(A, "trofeus")["trade"]["t"] == 777 and banco.sis_estado_ler(B, "trofeus")["trade"]["t"] == 5
    with pytest.raises(BS.ErroBackup):
        CB.recolocar(d, ["nao_existe"])


def test_quem_excluiu_a_conta_nao_volta(balde, dois):  # noqa: F811
    CB.rodar(balde, date(2026, 12, 28))
    d = CB.abrir(balde.d["2026-12-28.thc"], CB.chave())
    assert dois[0].post("/conta/excluir", json={"confirmacao": "EXCLUIR"}).status_code == 200
    assert CB.recolocar(d, ["contas", "monitor_estado"])["contas"] == 0
    assert banco.sis_conta_por_email(A) is None and banco.sis_estado_ler(A, "trofeus") in (None, {})


def test_espaco_publico_recusa_enviar(monkeypatch):
    monkeypatch.setattr(banco, "_supabase", lambda: ("https://x", "k"))
    b, r = CB.Balde(), type("R", (), {"status_code": 200, "json": lambda s: {"public": True}})()
    monkeypatch.setattr(b, "_pedir", lambda *a, **k: r)
    with pytest.raises(BS.ErroBackup):
        b.preparar()


def test_chave_derivada_e_estavel_e_nao_revela_a_do_servidor(monkeypatch):
    monkeypatch.delenv("BPT_BACKUP_CHAVE", raising=False)
    monkeypatch.setattr(banco, "_supabase", lambda: ("https://x", "segredo-do-servidor"))
    k = CB.chave()
    assert k == CB.chave() and "segredo" not in k and BS.decifrar(BS.cifrar(b"a", k), k) == b"a"


def test_erro_do_app_chega_sem_dados_do_jogador(dois):  # noqa: F811
    c = dois[0]
    for i in range(12):
        assert c.post("/erros/app", json={"tipo": f"RangeError ana@x.com {i}", "onde": "portal.dart:10 < main.dart:3"}).json() == {"ok": True}
    e = [x for x in banco._selecionar("erros", None) if x["modulo"].startswith("app.")]
    assert len(e) == 10 and all("@" not in str(x) and "portal.dart:10" in x["mensagem"] for x in e)


def test_tabela_aberta_em_producao_deixa_a_central_critica(dois, monkeypatch):  # noqa: F811
    import requests
    monkeypatch.setattr(banco, "_supabase", lambda: ("https://x", "k"))
    r = lambda url, **k: type("R", (), {"status_code": 200, "json": lambda s: [{"id": 1}] if url.endswith("/contas") else []})()  # noqa: E731
    monkeypatch.setattr(requests, "get", r)
    assert CB.tabelas_abertas("publica") == ["contas"]


def test_central_mostra_tabelas_abertas(dois):  # noqa: F811
    import contas
    import sentinela as SEN
    banco.sis_atualizar_conta("id-" + B, {"papel": "admin"})
    ator = contas.ator_de(banco.sis_conta_por_email(B))
    assert SEN.painel(ator)["servidor"]["tabelas"] is None and SEN.painel(ator)["status"] == "normal"
    banco.cfg_gravar("tabelas_abertas", {"n": 1, "quais": ["contas"]})
    d = SEN.painel(ator)
    assert d["status"] == "critico" and d["servidor"]["tabelas_quais"] == ["contas"]


def test_leitura_em_partes_traz_tudo_mesmo_com_o_banco_lento(dois, monkeypatch):  # noqa: F811
    for i in range(57):
        banco.cfg_gravar(f"x|{i}", {"i": i})
    banco.cfg_gravar("cache|y", {"grande": 1})
    esperado = {r["id"] for r in banco._selecionar_todos("config_sistema", None, ["id"])} - {"cache|y"}
    real, pedidos = banco._selecionar, []

    def lento(t, f=None, c=None, **k):
        pedidos.append(k["limite"])
        if k["limite"] > 20:
            raise banco.ErroBanco("falha de conexão com o banco")
        return real(t, f, c, **k)
    monkeypatch.setattr(banco, "_selecionar", lento)
    r = CB.ler_tabela("config_sistema", banco.COLUNAS["config_sistema"])
    assert {x["id"] for x in r} == esperado and len(r) == len(esperado) and pedidos[:3] == [500, 100, 20]

    def morto(*a, **k):
        raise banco.ErroBanco("falha de conexão com o banco")
    monkeypatch.setattr(banco, "_selecionar", morto)
    with pytest.raises(banco.ErroBanco):
        CB.ler_tabela("config_sistema", banco.COLUNAS["config_sistema"])


def test_numero_inteiro_do_supabase_confere_e_valor_diferente_nao(tmp_path):
    def linha(v):
        return {"id": "1", "email": "a", "conta_id": "c", "chave": "k", "tipo": "t", "valor": v, "dia": "", "descricao": "", "criado_em": "x", "dados": {"n": 1.0}}
    k = BS.nova_chave() if hasattr(BS, "nova_chave") else __import__("base64").urlsafe_b64encode(b"k" * 32).decode()
    p = CB.empacotar({"wg_creditos": [linha(100)]}, k)                               # sem ".0", como chega do Supabase
    assert CB.provar(p, k, {"wg_creditos": [linha(100)]}) == {"wg_creditos": 1}
    for outro in (101, 100.5):
        with pytest.raises(BS.ErroBackup):
            CB.provar(p, k, {"wg_creditos": [linha(outro)]})
