"""Clãs · serviço: criação com taxa e depósito, entrada só com depósito conciliado, cargos, liderança, saída, expulsão por votação, lotação concorrente e recuperação."""
import sqlite3
import threading
from datetime import datetime, timedelta, timezone

import pytest

import banco
import clan_reserva as R
import clan_servico as S
import wallet_game as WG

AGORA_T = "2026-03-01T12:00:00.000Z"
T0 = datetime(2026, 3, 1, 15, tzinfo=timezone.utc)
DIA = timedelta(days=1)
U = [f"u{i:02d}@x" for i in range(30)]
DADOS = {"nome": "Lobos do Mercado", "sigla": "LBM", "lema": "Caçamos juntos", "descricao": "Clã de teste", "publico": True, "deposito_minimo": 20_000}


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    with sqlite3.connect(tmp_path / "t.db") as c:
        for e in U:
            c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) values (?,?,?,?,?,?,?,?)", (e, e, e.split("@")[0], "usuario", "ativa", 1, "google", AGORA_T))
    R.registrar_taxa("2026-01-01T03:00:00.000Z", "0.10", "teste")
    yield
    banco.usar_sqlite(None)


def caixa(e):
    return round(R.caixa_virtual(e) * 100)


def fundar(email="u00@x", chave="criar-1", dep=50_000, dados=None, quando=T0):
    return S.criar(email, {**DADOS, **(dados or {})}, dep, chave, quando)["clan_id"]


def entrar(cid, email, dep=30_000, quando=T0, chave=None):
    return S.entrar(cid, email, dep, chave or f"e-{email}", quando)


def cargos(cid):
    return {m["email"]: m["cargo"] for m in banco._selecionar("clan_members", {"clan_id": cid, "ativo": 1}, ["email", "cargo"])}


def paralelo(n, fn):
    ok, erros = [], []
    def alvo(i):
        try:
            ok.append(fn(i))
        except R.ErroReserva as e:
            erros.append(e)
        except Exception as e:
            erros.append(("BUG", repr(e)))
    ts = [threading.Thread(target=alvo, args=(i,)) for i in range(n)]
    [t.start() for t in ts]
    [t.join() for t in ts]
    return ok, erros


# ------------------------------------------------------------------ criação
def test_criar_cobra_taxa_deposita_e_faz_o_fundador_lider(db):
    antes = caixa("u00@x")
    cid = fundar()
    assert cargos(cid) == {"u00@x": "lider"}
    assert antes - caixa("u00@x") == 50_000 + 50_000                              # taxa T$ 500 (queimada) + depósito T$ 500 (vai para a Reserva)
    assert R.resumo(cid, "u00@x")["capital"] == 50_000
    assert S.cla(cid)["membros"] == 1 and S.cla(cid)["nivel"] == 1
    assert R.auditar()["problemas"] == []


def test_criar_e_idempotente_e_so_um_cla_por_pessoa(db):
    cid = fundar(chave="x1")
    antes = caixa("u00@x")
    assert S.criar("u00@x", DADOS, 50_000, "x1", T0)["clan_id"] == cid          # mesma chave: nada de novo
    assert caixa("u00@x") == antes and len(banco._selecionar("clan_clans", None, ["id"])) == 1
    with pytest.raises(S.ErroCla, match="já está em um clã"):
        S.criar("u00@x", {**DADOS, "nome": "Outro", "sigla": "OUT"}, 50_000, "x2", T0)


def test_nome_e_sigla_unicos_sem_diferenca_de_maiuscula_ou_acento(db):
    fundar()
    with pytest.raises(S.ErroCla, match="nome"):
        S.criar("u01@x", {**DADOS, "nome": "LOBOS DO MÉRCADO", "sigla": "ZZZ"}, 50_000, "a", T0)
    with pytest.raises(S.ErroCla, match="sigla"):
        S.criar("u01@x", {**DADOS, "nome": "Outro Nome", "sigla": "lbm"}, 50_000, "b", T0)
    assert caixa("u01@x") == caixa("u02@x")                                       # nada foi cobrado de quem falhou


@pytest.mark.parametrize("campo,valor", [("nome", "ab"), ("nome", "x" * 40), ("sigla", "A"), ("sigla", "ABCDE"), ("sigla", "A-B"), ("lema", "x" * 61), ("descricao", "x" * 301), ("deposito_minimo", 1)])
def test_validacoes_de_criacao(db, campo, valor):
    with pytest.raises(S.ErroCla):
        S.criar("u03@x", {**DADOS, campo: valor}, 50_000, "v", T0)
    assert not banco._selecionar("clan_clans", None, ["id"])


def test_criar_sem_saldo_livre_nao_cria_nada_e_nao_cobra(db):
    antes = caixa("u03@x")
    banco.cfg_gravar("clan_reserva", {"deposito_max": 5_000_000, "limite_capital_conta": 5_000_000})
    with pytest.raises(R.SaldoInsuficiente):
        S.criar("u03@x", {**DADOS, "deposito_minimo": 20_000}, 2_000_000, "p", T0)
    assert caixa("u03@x") == antes and not banco._selecionar("clan_clans", None, ["id"])


def test_deposito_do_fundador_abaixo_do_minimo_do_cla_e_recusado_sem_cobrar_taxa(db):
    antes = caixa("u03@x")
    with pytest.raises(S.ErroCla):
        S.criar("u03@x", {**DADOS, "deposito_minimo": 40_000}, 30_000, "m", T0)
    assert caixa("u03@x") == antes


def test_queda_apos_a_taxa_e_o_cla_e_concluida_pelo_retry(db, monkeypatch):
    real = R.depositar
    monkeypatch.setattr(R, "depositar", lambda *a, **k: (_ for _ in ()).throw(RuntimeError("queda")))
    antes = caixa("u00@x")
    with pytest.raises(RuntimeError):
        fundar(chave="q1")
    assert [c["estado"] for c in banco._selecionar("clan_clans", None, ["estado"])] == ["dissolvido"] and caixa("u00@x") == antes   # tudo desfeito, taxa devolvida
    monkeypatch.setattr(R, "depositar", real)
    fundar(chave="q2")
    assert S.meu_cla("u00@x")


# ------------------------------------------------------------------ entrada
def test_entrada_exige_deposito_e_so_confirma_com_conta_na_reserva(db):
    cid = fundar()
    antes = caixa("u01@x")
    with pytest.raises(S.ErroCla, match="mínimo"):
        entrar(cid, "u01@x", dep=10_000)
    assert caixa("u01@x") == antes and not S.membro(cid, "u01@x") and S.cla(cid)["membros"] == 1
    entrar(cid, "u01@x", dep=30_000)
    m = S.membro(cid, "u01@x")
    assert m["cargo"] == "membro" and R.resumo(cid, "u01@x")["capital"] == 30_000 and caixa("u01@x") == antes - 30_000
    assert S.cla(cid)["membros"] == 2 and R.auditar()["problemas"] == []
    assert entrar(cid, "u01@x")["ja_membro"]                                     # repetir não cobra de novo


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
    entrar(cid, "u01@x")                                                         # convite não dispensa o depósito
    assert R.resumo(cid, "u01@x")["capital"] == 30_000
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
    ok, erros = paralelo(14, lambda i: entrar(cid, U[i + 1], 20_000, chave=f"e{i}"))
    assert not [e for e in erros if isinstance(e, tuple)], erros
    assert len(ok) == 4 and S.cla(cid)["membros"] == 5 and len(cargos(cid)) == 5
    contas_abertas = [c for c in banco._selecionar("clan_reserve_accounts", {"clan_id": cid}, ["encerrada_em"]) if not c["encerrada_em"]]
    assert len(contas_abertas) == 5                                              # quem não coube não ficou com depósito
    assert R.auditar()["problemas"] == [] and R.auditar()["em_transito"] == 0


def test_entrada_interrompida_depois_do_deposito_e_corrigida_pelo_reparo(db, monkeypatch):
    cid = fundar()
    antes = caixa("u01@x")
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
    assert caixa("u01@x") == antes - 30_000 and S.cla(cid)["membros"] == 2       # depósito feito, sem membro (a queda foi dura)
    r = S.reparar_orfaos(T0 + timedelta(minutes=30))
    assert r["depositos_devolvidos"] == 1 and caixa("u01@x") == antes and S.cla(cid)["membros"] == 1 and R.auditar()["problemas"] == []


# ------------------------------------------------------------------ liderança, saída
def test_transferir_lideranca_mantem_um_unico_lider_e_registra(db):
    cid = fundar(); entrar(cid, "u01@x")
    with pytest.raises(S.ErroCla, match="permissão"):
        S.transferir_lideranca(cid, "u01@x", "u00@x", T0)
    S.transferir_lideranca(cid, "u00@x", "u01@x", T0)
    assert cargos(cid) == {"u00@x": "oficial", "u01@x": "lider"} and S.cla(cid)["lider"] == "u01@x"
    assert banco._selecionar("clan_leader_log", {"clan_id": cid}, ["para_email"])[0]["para_email"] == "u01@x"


def test_lider_nao_sai_sem_transferir_e_membro_sai_recebendo_tudo(db):
    cid = fundar(); entrar(cid, "u01@x")
    with pytest.raises(S.ErroCla, match="transfira"):
        S.sair(cid, "u00@x", T0)
    antes = caixa("u01@x")
    r = S.sair(cid, "u01@x", T0 + DIA)
    assert r["devolvido"] == 30_000 and caixa("u01@x") == antes + 30_000
    assert not S.membro(cid, "u01@x") and S.cla(cid)["membros"] == 1 and R.resumo(cid, "u01@x")["aberta"] is False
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
    assert R.resumo(cid, "u01@x")["capital"] == 30_000
    with pytest.raises(R.ErroReserva):
        R.resgatar_total(cid, "u02@x", "outro", T0)                              # a API de saldo só age sobre a conta de quem pede: o líder não tem como mirar o membro


# ------------------------------------------------------------------ expulsão por votação
def montar_cla(n=6):
    cid = fundar()
    for i in range(1, n):
        entrar(cid, U[i], 30_000, T0)
    return cid


def test_expulsao_exige_motivo_permissao_e_nao_mira_o_lider(db):
    cid = montar_cla(4)
    with pytest.raises(S.ErroCla, match="permissão"):
        S.abrir_expulsao(cid, "u01@x", "u02@x", "motivo longo o bastante", T0)
    with pytest.raises(S.ErroCla, match="motivo"):
        S.abrir_expulsao(cid, "u00@x", "u02@x", "curto", T0)
    with pytest.raises(S.ErroCla, match="Não é possível"):
        S.abrir_expulsao(cid, "u00@x", "u00@x", "motivo longo o bastante", T0)


def test_expulsao_aprovada_devolve_tudo_ao_expulso_sem_confisco(db):
    cid = montar_cla(6)
    depois = T0 + 8 * DIA                                                        # todos com mais de 7 dias
    v = S.abrir_expulsao(cid, "u00@x", "u05@x", "Violou as regras do clã repetidamente", depois)["votacao_id"]
    with pytest.raises(S.ErroCla, match="defesa"):
        S.votar(cid, "u01@x", v, "sim", depois + timedelta(hours=1))             # ainda na janela de defesa
    S.defender(cid, "u05@x", v, "Foi um mal-entendido", depois + timedelta(hours=2))
    abre = depois + timedelta(hours=25)
    antes = caixa("u05@x")
    for e, voto in (("u00@x", "sim"), ("u01@x", "sim"), ("u02@x", "sim"), ("u03@x", "nao")):
        S.votar(cid, e, v, voto, abre)
    with pytest.raises(S.ErroCla, match="já votou"):
        S.votar(cid, "u00@x", v, "nao", abre)
    with pytest.raises(S.ErroCla, match="não pode votar"):
        S.votar(cid, "u05@x", v, "nao", abre)                                    # o acusado não vota
    assert S.apurar(cid, v, abre)["estado"] == "votando"                         # prazo ainda aberto e faltam votos
    r = S.apurar(cid, v, depois + timedelta(hours=80))
    assert r["estado"] == "aprovada" and (r["sim"], r["nao"]) == (3, 1)          # 3 de 4 válidos = 75% ≥ 2/3 ; 4 de 5 elegíveis votaram
    assert caixa("u05@x") == antes + 30_000 and not S.membro(cid, "u05@x")      # resgate integral na Carteira do expulso
    assert S.apurar(cid, v, depois + timedelta(hours=90))["ja_encerrada"] is True and caixa("u05@x") == antes + 30_000
    assert "expulso" in [h["tipo"] for h in S.historico(cid, "u00@x")]
    assert R.auditar()["problemas"] == [] and R.auditar()["em_transito"] == 0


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
    entrar(cid, "u10@x", 30_000, agora - DIA, "novo")                            # entrou há 1 dia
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
    assert len(banco._selecionar("clan_reserve_ledger", {"tipo": "resgate_expulsao"}, ["id"])) == 1 and R.auditar()["problemas"] == []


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


def test_pontos_de_guerra_nunca_diminuem_e_nao_dao_bonus_de_rendimento(db):
    cid = fundar()
    S.creditar_pontos_guerra(cid, 500)
    assert S.creditar_pontos_guerra(cid, -50) == 0 and S.cla(cid)["pontos_guerra"] == 500
    assert "nivel" not in str(R.config()) and "nivel" not in str(R.CONFIG_PADRAO)             # a Reserva não tem bônus por nível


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
    tipos = [h["tipo"] for h in S.historico(cid, "u00@x")]
    assert {"criou", "entrou", "promovido", "saiu"} <= set(tipos)


def test_conservacao_de_t_em_todos_os_fluxos(db):
    inicio = sum(caixa(e) for e in U[:6])
    cid = fundar(); [entrar(cid, U[i]) for i in range(1, 5)]
    S.sair(cid, "u03@x", T0 + DIA)
    taxas = 50_000
    total = sum(caixa(e) for e in U[:6]) + sum(int(c["capital"]) + int(c["disponivel"]) for c in banco._selecionar("clan_reserve_accounts", None, None) if not c["encerrada_em"])
    assert total == inicio - taxas                                               # só a taxa de criação (queimada) sai do sistema
    assert R.auditar()["problemas"] == []
