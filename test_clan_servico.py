"""Clãs · serviço: criação com taxa e depósito, entrada só com depósito conciliado, cargos, liderança, saída, expulsão por votação, lotação concorrente e recuperação."""
import sqlite3
import threading
from datetime import datetime, timedelta, timezone

import pytest

import banco
import clan_base as R
import clan_servico as S
import wallet_game as WG

AGORA_T = "2026-03-01T12:00:00.000Z"
T0 = datetime(2026, 3, 1, 15, tzinfo=timezone.utc)
DIA = timedelta(days=1)
U = [f"u{i:02d}@x" for i in range(30)]
DADOS = {"nome": "Lobos do Mercado", "sigla": "LBM", "lema": "Caçamos juntos", "descricao": "Clã de teste", "publico": True}


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    with sqlite3.connect(tmp_path / "t.db") as c:
        for e in U:
            c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) values (?,?,?,?,?,?,?,?)", (e, e, e.split("@")[0], "usuario", "ativa", 1, "google", AGORA_T))
    yield
    banco.usar_sqlite(None)


def caixa(e):
    return round(R.caixa_virtual(e) * 100)


def fundar(email="u00@x", chave="criar-1", dados=None, quando=T0):
    return S.criar(email, {**DADOS, **(dados or {})}, chave, quando)["clan_id"]


def entrar(cid, email, quando=T0, chave=None):
    return S.entrar(cid, email, chave or f"e-{email}", quando)


def cargos(cid):
    return {m["email"]: m["cargo"] for m in banco._selecionar("clan_members", {"clan_id": cid, "ativo": 1}, ["email", "cargo"])}


def paralelo(n, fn):
    ok, erros = [], []
    def alvo(i):
        try:
            ok.append(fn(i))
        except R.ErroCla as e:
            erros.append(e)
        except Exception as e:
            erros.append(("BUG", repr(e)))
    ts = [threading.Thread(target=alvo, args=(i,)) for i in range(n)]
    [t.start() for t in ts]
    [t.join() for t in ts]
    return ok, erros


# ------------------------------------------------------------------ criação
def test_criar_cobra_so_a_taxa_e_faz_o_fundador_lider(db):
    antes = caixa("u00@x")
    cid = fundar()
    assert cargos(cid) == {"u00@x": "lider"}
    assert antes - caixa("u00@x") == 50_000                                       # só a taxa de criação T$ 500 (queimada); nenhum depósito
    assert S.cla(cid)["membros"] == 1 and S.cla(cid)["nivel"] == 1


def test_criar_e_idempotente_e_so_um_cla_por_pessoa(db):
    cid = fundar(chave="x1")
    antes = caixa("u00@x")
    assert S.criar("u00@x", DADOS, "x1", T0)["clan_id"] == cid          # mesma chave: nada de novo
    assert caixa("u00@x") == antes and len(banco._selecionar("clan_clans", None, ["id"])) == 1
    with pytest.raises(S.ErroCla, match="já está em um clã"):
        S.criar("u00@x", {**DADOS, "nome": "Outro", "sigla": "OUT"}, "x2", T0)


def test_nome_e_sigla_unicos_sem_diferenca_de_maiuscula_ou_acento(db):
    fundar()
    with pytest.raises(S.ErroCla, match="nome"):
        S.criar("u01@x", {**DADOS, "nome": "LOBOS DO MÉRCADO", "sigla": "ZZZ"}, "a", T0)
    with pytest.raises(S.ErroCla, match="sigla"):
        S.criar("u01@x", {**DADOS, "nome": "Outro Nome", "sigla": "lbm"}, "b", T0)
    assert caixa("u01@x") == caixa("u02@x")                                       # nada foi cobrado de quem falhou


@pytest.mark.parametrize("campo,valor", [("nome", "ab"), ("nome", "x" * 40), ("sigla", "A"), ("sigla", "ABCDE"), ("sigla", "A-B"), ("lema", "x" * 61), ("descricao", "x" * 301)])
def test_validacoes_de_criacao(db, campo, valor):
    with pytest.raises(S.ErroCla):
        S.criar("u03@x", {**DADOS, campo: valor}, "v", T0)
    assert not banco._selecionar("clan_clans", None, ["id"])


def test_criar_sem_saldo_livre_nao_cria_nada_e_nao_cobra(db):
    antes = caixa("u03@x")
    banco.cfg_gravar("clan_regras", {"custo_criacao": 500_000_000})
    with pytest.raises(R.SaldoInsuficiente):
        S.criar("u03@x", {**DADOS}, "p", T0)
    assert caixa("u03@x") == antes and not banco._selecionar("clan_clans", None, ["id"])


def test_queda_apos_a_taxa_e_o_cla_e_concluida_pelo_retry(db, monkeypatch):
    real = banco._inserir
    def quebra(t, linha):
        if t == "clan_members":
            raise RuntimeError("queda")
        return real(t, linha)
    monkeypatch.setattr(banco, "_inserir", quebra)
    with pytest.raises(RuntimeError):
        fundar(chave="q1")
    monkeypatch.setattr(banco, "_inserir", real)
    fundar(chave="q1")                                                           # mesma chave: o retry conclui o clã sem cobrar outra taxa
    assert S.meu_cla("u00@x")


# ------------------------------------------------------------------ entrada
def test_entrada_nao_move_t_e_e_idempotente(db):
    cid = fundar()
    antes = caixa("u01@x")
    entrar(cid, "u01@x")
    m = S.membro(cid, "u01@x")
    assert m["cargo"] == "membro" and caixa("u01@x") == antes                    # entrar não custa nada
    assert S.cla(cid)["membros"] == 2
    assert entrar(cid, "u01@x")["ja_membro"]


def test_so_um_cla_por_pessoa_na_entrada(db):
    a = fundar()
    b = fundar("u01@x", "c2", dados={"nome": "Outro Clã", "sigla": "OUT"})
    with pytest.raises(S.ErroCla, match="já está em um clã"):
        entrar(a, "u01@x")


def test_cla_privado_so_por_convite_ou_solicitacao_aprovada(db):
    cid = fundar(dados={"publico": False})
    with pytest.raises(S.ErroCla, match="convidado"):
        entrar(cid, "u01@x")
    S.convidar(cid, "u00@x", "u01@x", T0)
    entrar(cid, "u01@x")
    S.solicitar(cid, "u02@x", "quero entrar", T0)
    with pytest.raises(S.ErroCla, match="convidado"):
        entrar(cid, "u02@x")
    sol = S.solicitacoes(cid, "u00@x")[0]
    S.decidir_solicitacao(cid, "u00@x", sol["id"], True, T0)
    entrar(cid, "u02@x")
    assert set(cargos(cid)) == {"u00@x", "u01@x", "u02@x"}


def test_convite_expirado_nao_vale_e_recusado_some(db):
    cid = fundar(dados={"publico": False})
    S.convidar(cid, "u00@x", "u01@x", T0)
    with pytest.raises(S.ErroCla):
        entrar(cid, "u01@x", quando=T0 + 8 * DIA)
    assert S.convites_meus("u01@x", T0 + DIA)[0]["clan_id"] == cid
    S.recusar_convite(cid, "u01@x")
    assert S.convites_meus("u01@x", T0) == []
    with pytest.raises(S.ErroCla, match="Jogador"):
        S.convidar(cid, "u00@x", "naoexiste@x", T0)


def test_so_quem_tem_permissao_convida_e_decide(db):
    cid = fundar()
    entrar(cid, "u01@x")
    with pytest.raises(S.ErroCla, match="permissão"):
        S.decidir_solicitacao(cid, "u01@x", "x", True, T0)                       # membro comum não decide
    S.definir_cargo(cid, "u00@x", "u01@x", "veterano", T0)
    S.convidar(cid, "u01@x", "u02@x", T0)                                        # veterano convida
    with pytest.raises(S.ErroCla, match="permissão"):
        S.definir_cargo(cid, "u01@x", "u02@x", "oficial", T0)                    # mas não promove


def test_lotacao_concorrente_nunca_passa_do_maximo(db):
    banco.cfg_gravar("clan_regras", {"max_membros": 5})
    cid = fundar()
    ok, erros = paralelo(14, lambda i: entrar(cid, U[i + 1], chave=f"e{i}"))
    assert not [e for e in erros if isinstance(e, tuple)], erros
    assert len(ok) == 4 and S.cla(cid)["membros"] == 5 and len(cargos(cid)) == 5


def test_entrada_interrompida_e_corrigida_pelo_reparo(db, monkeypatch):
    cid = fundar()
    real = banco._inserir
    class QuedaDura(BaseException):                                              # processo morto: nenhum `except Exception` consegue compensar
        pass
    def quebra(t, linha):
        if t == "clan_members":
            raise QuedaDura()
        return real(t, linha)
    monkeypatch.setattr(banco, "_inserir", quebra)
    with pytest.raises(QuedaDura):
        entrar(cid, "u01@x")
    monkeypatch.setattr(banco, "_inserir", real)
    assert S.cla(cid)["membros"] == 2                                            # vaga ocupada, sem membro (a queda foi dura)
    r = S.reparar_orfaos(T0 + timedelta(minutes=30))
    assert r["contadores"] == 1 and S.cla(cid)["membros"] == 1


# ------------------------------------------------------------------ liderança, saída
def test_transferir_lideranca_mantem_um_unico_lider_e_registra(db):
    cid = fundar(); entrar(cid, "u01@x")
    with pytest.raises(S.ErroCla, match="permissão"):
        S.transferir_lideranca(cid, "u01@x", "u00@x", T0)
    S.transferir_lideranca(cid, "u00@x", "u01@x", T0)
    assert cargos(cid) == {"u00@x": "oficial", "u01@x": "lider"} and S.cla(cid)["lider"] == "u01@x"
    assert banco._selecionar("clan_leader_log", {"clan_id": cid}, ["para_email"])[0]["para_email"] == "u01@x"


def test_lider_nao_sai_sem_transferir_e_membro_sai(db):
    cid = fundar(); entrar(cid, "u01@x")
    with pytest.raises(S.ErroCla, match="transfira"):
        S.sair(cid, "u00@x", T0)
    S.sair(cid, "u01@x", T0 + DIA)
    assert not S.membro(cid, "u01@x") and S.cla(cid)["membros"] == 1
    entrar(cid, "u01@x", chave="de-novo", quando=T0 + 2 * DIA)                    # pode voltar
    assert S.membro(cid, "u01@x")


def test_ultimo_membro_que_sai_encerra_o_cla_e_libera_nome(db):
    cid = fundar()
    S.sair(cid, "u00@x", T0)
    assert S.cla(cid)["estado"] == "dissolvido"
    fundar("u02@x", "novo")                                                      # nome e sigla ficam livres


def test_lider_nao_apaga_o_cla_com_gente_dentro_nem_toca_em_saldos(db):
    cid = fundar(); entrar(cid, "u01@x")
    assert not hasattr(S, "dissolver") and not hasattr(S, "confiscar") and not hasattr(S, "expulsar")
    d = S.detalhe(cid, "u00@x", T0)
    texto = str(d).lower()
    assert "capital" not in texto and "disponivel" not in texto and "saldo" not in texto           # nem o líder vê saldos


# ------------------------------------------------------------------ expulsão por votação
def montar_cla(n=6):
    cid = fundar()
    for i in range(1, n):
        entrar(cid, U[i], T0)
    return cid


def test_expulsao_exige_motivo_permissao_e_nao_mira_o_lider(db):
    cid = montar_cla(4)
    with pytest.raises(S.ErroCla, match="permissão"):
        S.abrir_expulsao(cid, "u01@x", "u02@x", "motivo longo o bastante", T0)
    with pytest.raises(S.ErroCla, match="motivo"):
        S.abrir_expulsao(cid, "u00@x", "u02@x", "curto", T0)
    with pytest.raises(S.ErroCla, match="Não é possível"):
        S.abrir_expulsao(cid, "u00@x", "u00@x", "motivo longo o bastante", T0)


def test_expulsao_aprovada_tira_o_membro_e_registra(db):
    cid = montar_cla(6)
    depois = T0 + 8 * DIA                                                        # todos com mais de 7 dias
    v = S.abrir_expulsao(cid, "u00@x", "u05@x", "Violou as regras do clã repetidamente", depois)["votacao_id"]
    with pytest.raises(S.ErroCla, match="defesa"):
        S.votar(cid, "u01@x", v, "sim", depois + timedelta(hours=1))             # ainda na janela de defesa
    S.defender(cid, "u05@x", v, "Foi um mal-entendido", depois + timedelta(hours=2))
    abre = depois + timedelta(hours=25)
    for e, voto in (("u00@x", "sim"), ("u01@x", "sim"), ("u02@x", "sim"), ("u03@x", "nao")):
        S.votar(cid, e, v, voto, abre)
    with pytest.raises(S.ErroCla, match="já votou"):
        S.votar(cid, "u00@x", v, "nao", abre)
    with pytest.raises(S.ErroCla, match="não pode votar"):
        S.votar(cid, "u05@x", v, "nao", abre)                                    # o acusado não vota
    assert S.apurar(cid, v, abre)["estado"] == "votando"                         # prazo ainda aberto e faltam votos
    r = S.apurar(cid, v, depois + timedelta(hours=80))
    assert r["estado"] == "aprovada" and (r["sim"], r["nao"]) == (3, 1)          # 3 de 4 válidos = 75% ≥ 2/3 ; 4 de 5 elegíveis votaram
    assert not S.membro(cid, "u05@x")
    assert S.apurar(cid, v, depois + timedelta(hours=90))["ja_encerrada"] is True
    assert "expulso" in [h["tipo"] for h in S.historico(cid, "u00@x")]


def test_expulsao_sem_quorum_ou_sem_dois_tercos_nao_expulsa(db):
    cid = montar_cla(6)
    depois = T0 + 8 * DIA
    v = S.abrir_expulsao(cid, "u00@x", "u05@x", "Motivo suficientemente longo aqui", depois)["votacao_id"]
    S.votar(cid, "u00@x", v, "sim", depois + timedelta(hours=25))               # 1 de 5 elegíveis: abaixo de 50%
    assert S.apurar(cid, v, depois + timedelta(hours=80))["estado"] == "sem_quorum" and S.membro(cid, "u05@x")
    with pytest.raises(S.ErroCla, match="mesmo motivo|motivo nos últimos|Já houve"):
        S.abrir_expulsao(cid, "u00@x", "u05@x", "Motivo   suficientemente LONGO aqui", depois + 5 * DIA)       # 30 dias sem repetir o motivo
    v2 = S.abrir_expulsao(cid, "u00@x", "u05@x", "Outro motivo diferente e longo", depois + 5 * DIA)["votacao_id"]
    t = depois + 5 * DIA + timedelta(hours=25)
    for e, voto in (("u00@x", "sim"), ("u01@x", "sim"), ("u02@x", "nao"), ("u03@x", "nao")):
        S.votar(cid, e, v2, voto, t)
    assert S.apurar(cid, v2, depois + 9 * DIA)["estado"] == "rejeitada" and S.membro(cid, "u05@x")             # 50% < 2/3


def test_so_vota_quem_tem_7_dias_de_clan(db):
    cid = montar_cla(4)
    agora = T0 + 8 * DIA
    entrar(cid, "u10@x", agora - DIA, "novo")                            # entrou há 1 dia
    v = S.abrir_expulsao(cid, "u00@x", "u03@x", "Motivo suficientemente longo aqui", agora)["votacao_id"]
    with pytest.raises(S.ErroCla, match="7 dias"):
        S.votar(cid, "u10@x", v, "sim", agora + timedelta(hours=25))


def test_apuracao_simultanea_expulsa_uma_vez(db):
    cid = montar_cla(5)
    depois = T0 + 8 * DIA
    v = S.abrir_expulsao(cid, "u00@x", "u04@x", "Motivo suficientemente longo aqui", depois)["votacao_id"]
    for e in ("u00@x", "u01@x", "u02@x", "u03@x"):
        S.votar(cid, e, v, "sim", depois + timedelta(hours=25))
    ok, erros = paralelo(6, lambda i: S.apurar(cid, v, depois + timedelta(hours=80)))
    assert not erros and S.cla(cid)["membros"] == 4
    assert not S.membro(cid, "u04@x")


# ------------------------------------------------------------------ lista, ranking, presença, progressão
def test_busca_ranking_e_paginacao(db):
    a = fundar(dados={"nome": "Alpha", "sigla": "ALF"})
    b = fundar("u01@x", "c2", dados={"nome": "Beta Clã", "sigla": "BET"})
    c = fundar("u02@x", "c3", dados={"nome": "Gama", "sigla": "GAM"})
    S.creditar_pontos_guerra(b, 350)
    S.creditar_pontos_guerra(c, 120)
    r = S.listar()
    assert [x["sigla"] for x in r["itens"]] == ["BET", "GAM", "ALF"] and [x["posicao"] for x in r["itens"]] == [1, 2, 3]
    assert S.cla(b)["nivel"] == 3 and S.cla(c)["nivel"] == 2 and S.cla(a)["nivel"] == 1                # nível permanente por pontos
    assert [x["sigla"] for x in S.listar("beta")["itens"]] == ["BET"]
    p = S.listar(por_pagina=2)
    assert len(p["itens"]) == 2 and p["tem_mais"] and len(S.listar(por_pagina=2, pagina=1)["itens"]) == 1


def test_busca_diz_o_que_da_para_fazer_em_cada_cla(db):
    livre = fundar(dados={"nome": "Livre", "sigla": "LIV"})
    priv = fundar("u01@x", "c2", dados={"nome": "Privado", "sigla": "PRI", "publico": False})
    aprova = fundar("u02@x", "c3", dados={"nome": "Aprova", "sigla": "APR", "regras": {"aprovacao_manual": True}})
    agora = datetime.now(timezone.utc)
    ent = lambda: {x["id"]: x["entrada"] for x in S.listar(email="u05@x")["itens"]}
    assert ent() == {livre: "livre", priv: "pedir", aprova: "pedir"}
    assert "entrada" not in S.listar()["itens"][0] and "regras" not in S.listar(email="u05@x")["itens"][0]
    S.solicitar(aprova, "u05@x", "", agora)
    S.convidar(priv, "u01@x", "u05@x", agora)
    assert ent() == {livre: "livre", priv: "convite", aprova: "pendente"}
    assert S.detalhe(priv, "u05@x", agora)["entrada"] == "convite" and "entrada" not in S.detalhe(priv, "u01@x", agora)
    with pytest.raises(S.ErroCla):
        S.entrar(aprova, "u05@x", "chave-pend", agora)
    S.decidir_solicitacao(aprova, "u02@x", S.solicitacoes(aprova, "u02@x")[0]["id"], True, agora)
    assert ent()[aprova] == "aprovado"
    assert S.detalhe(priv, "u05@x", agora + timedelta(days=60))["entrada"] == "pedir"      # convite vencido não vale
    banco._atualizar("clan_clans", {"id": priv}, {"membros": S.config()["max_membros"]})
    assert ent()[priv] == "lotado"
    assert S.entrar(aprova, "u05@x", "chave-aprov", agora)["cargo"] == "membro"            # a lista e a regra de entrada concordam


def test_pontos_de_guerra_nunca_diminuem(db):
    cid = fundar()
    S.creditar_pontos_guerra(cid, 500)
    assert S.creditar_pontos_guerra(cid, -50) == 0 and S.cla(cid)["pontos_guerra"] == 500


def test_presenca_e_detalhe_so_para_membros(db):
    cid = fundar(); entrar(cid, "u01@x")
    assert S.detalhe(cid, "u05@x", T0)["meu_cargo"] is None and "membros_lista" not in S.detalhe(cid, "u05@x", T0)
    S.batimento(cid, "u01@x", T0 + timedelta(minutes=3))
    d = S.detalhe(cid, "u00@x", T0 + timedelta(minutes=4))
    on = {m["email"]: m["online"] for m in d["membros_lista"]}
    assert on["u01@x"] is True
    d2 = S.detalhe(cid, "u00@x", T0 + timedelta(minutes=30))
    assert not any(m["online"] for m in d2["membros_lista"])                      # depois de 5 min sem sinal, offline
    assert S.batimento(cid, "u01@x", T0 + timedelta(minutes=3, seconds=10)) is False   # no máximo uma escrita por minuto
    with pytest.raises(S.ErroCla):
        S.historico(cid, "u05@x")


def test_historico_registra_entradas_saidas_e_cargos(db):
    cid = fundar(); entrar(cid, "u01@x")
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    S.sair(cid, "u01@x", T0)
    hist = S.historico(cid, "u00@x")
    assert {"criou", "entrou", "promovido", "saiu"} <= {h["tipo"] for h in hist}
    assert all(h["nome"] and "@" not in h["nome"] for h in hist)                                      # inclusive de quem já saiu
    assert next(h for h in hist if h["tipo"] == "promovido")["detalhe"]["para"] == "oficial"


def test_conservacao_de_t_em_todos_os_fluxos(db):
    inicio = sum(caixa(e) for e in U[:6])
    cid = fundar(); [entrar(cid, U[i]) for i in range(1, 5)]
    S.sair(cid, "u03@x", T0 + DIA)
    taxas = 50_000
    total = sum(caixa(e) for e in U[:6])
    assert total == inicio - taxas                                               # só a taxa de criação (queimada) sai do sistema
