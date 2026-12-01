"""Correções da auditoria na Reserva: chaves por conta, emissão inicial ZERO (sem retroativo) e leituras completas acima de 1.000 linhas."""
import sqlite3
from datetime import timedelta

import pytest

import banco
import clan_reserva as R
import clan_reserva_job as J
from test_clan_reserva import ANTES, EMISSAO_ON, FIM, INI, db, entrar, ledger, wallet_total  # noqa: F401


def ligar_emissao(**extra):
    banco.cfg_gravar("clan_reserva", {**EMISSAO_ON, **extra})


def desligar_tudo():
    banco.cfg_gravar("clan_reserva", {})                                     # configuração nunca gravada = padrão do produto


# ------------------------------------------------------------------ chaves por conta
def test_chave_de_outro_usuario_nao_casa_nem_vaza_o_lancamento(db):
    entrar("k1", "a@x", 100_000); entrar("k1", "b@x", 100_000)
    R.resgatar_parcial("k1", "a@x", 10_000, "chave-compartilhada-01", ANTES)
    r = R.resgatar_parcial("k1", "b@x", 20_000, "chave-compartilhada-01", ANTES)      # b usa a MESMA chave de a
    assert not r["replay"] and r["lancamento"]["email"] == "b@x" and r["lancamento"]["delta_capital"] == -20_000     # ANTES: devolvia o lançamento de a
    assert R.resumo("k1", "a@x")["capital"] == 90_000 and R.resumo("k1", "b@x")["capital"] == 80_000
    again = R.resgatar_parcial("k1", "b@x", 20_000, "chave-compartilhada-01", ANTES)  # a própria pessoa repetindo: idempotente
    assert again["replay"] and R.resumo("k1", "b@x")["capital"] == 80_000


def test_chave_escopada_vale_para_sacar_e_reinvestir_e_cabe_no_livro_da_carteira(db):
    entrar("k1", "a@x", 100_000)
    R._lancar(R.conta_aberta("k1", "a@x"), "rendimento_individual", 0, 5_000, "rend-x", ANTES)
    longa = "x" * 200
    R.sacar_rendimento("k1", "a@x", 1_000, longa, ANTES)
    R.sacar_rendimento("k1", "a@x", 1_000, longa, ANTES)                              # repetição: 1 só saque
    assert R.resumo("k1", "a@x")["disponivel"] == 4_000
    R.reinvestir("k1", "a@x", 500, longa, ANTES)
    R.reinvestir("k1", "a@x", 500, longa, ANTES)
    assert R.resumo("k1", "a@x")["capital"] == 100_500
    assert all(len(r["chave"]) <= 140 for r in banco._selecionar("wg_creditos", None, ["chave"]))   # a chave do crédito nunca é truncada
    assert R.auditar()["problemas"] == [] and R.auditar()["em_transito"] == 0


# ------------------------------------------------------------------ emissão inicial ZERO
def test_padrao_do_produto_nao_emite_nada_mesmo_com_fechamento_repetido(db):
    desligar_tudo()
    assert R.config()["emissao_ativa"] is False and R.config()["ligada"] is True
    entrar("k1", "a@x", 100_000); entrar("k1", "b@x", 200_000)
    antes_l, antes_w = len(ledger()), len(banco._selecionar("wg_creditos", None, ["id"]))
    for _ in range(3):
        r = R.fechar_semana(FIM + timedelta(minutes=20))
        assert r["emissao"] == "emissao_desligada" and r["fechados"] == [] and r["falhas"] == []
        assert R.fechar_cla("k1", INI, FIM, FIM + timedelta(minutes=20))["estado"] == "desligada"
        out = J.rodar(True, FIM + timedelta(minutes=20), buscar=lambda: [{"data": "01/01/2026", "valor": "10"}])
        assert out["fechamento"]["emissao"] == "emissao_desligada"
    assert len(ledger()) == antes_l and len(banco._selecionar("wg_creditos", None, ["id"])) == antes_w          # nenhum lançamento, nenhum crédito
    assert not banco._selecionar("clan_reserve_runs", None, ["id"])                                            # nem fechamento vazio
    assert not ledger("rendimento_individual") and not ledger("dividendo") and not ledger("reinvestimento")
    assert R.resumo("k1", "a@x")["disponivel"] == 0 and R.auditar()["problemas"] == []


def test_com_a_reserva_desligada_o_que_e_permitido_e_bloqueado(db):
    desligar_tudo()
    entrar("k1", "a@x", 100_000)                                               # PERMITIDO: depósito inicial na entrada (transferência da Carteira, não emissão)
    R._lancar(R.conta_aberta("k1", "a@x"), "rendimento_individual", 0, 3_000, "legado", ANTES)   # saldo disponível que já existia
    R.resgatar_parcial("k1", "a@x", 10_000, "p1-chave-ok", ANTES)             # PERMITIDO: resgate parcial
    R.reinvestir("k1", "a@x", 1_000, "r1-chave-ok", ANTES)                    # PERMITIDO: reinvestir saldo já existente
    R.sacar_rendimento("k1", "a@x", 1_000, "s1-chave-ok", ANTES)              # PERMITIDO: sacar saldo já existente
    assert R.extrato("k1", "a@x") and R.resumo("k1", "a@x")["aberta"]          # PERMITIDO: ler extrato/resumo
    R.resgatar_total("k1", "a@x", "saida-total-1", ANTES)                      # PERMITIDO: resgate integral (saída/expulsão)
    banco.cfg_gravar("clan_reserva", {"ligada": False})                         # a chave geral (kill switch) é outra coisa
    with pytest.raises(R.ErroReserva, match="desligada"):
        R.depositar("k1", "b@x", 100_000, None, ANTES, exigir_membro=False)    # BLOQUEADO só com a chave geral desligada: novo depósito
    assert R.auditar()["problemas"] == []


def test_emissao_ligada_sem_data_de_inicio_continua_bloqueada(db):
    banco.cfg_gravar("clan_reserva", {"emissao_ativa": True})
    entrar("k1", "a@x", 100_000)
    assert R.fechar_semana(FIM + timedelta(minutes=20))["emissao"] == "emissao_sem_data_de_inicio"
    assert not banco._selecionar("clan_reserve_runs", None, ["id"])


def test_ativar_nao_paga_semanas_passadas_e_paga_a_partir_da_data(db):
    desligar_tudo()
    entrar("k1", "a@x", 100_000)
    desde = R.ativar_emissao(FIM + timedelta(days=2))                           # ligada na quarta depois da semana INI..FIM
    assert desde == "2026-03-16T03:00:00.000Z" and R.config()["emissao_ativa"] is True      # início = segunda seguinte 00:00 BRT
    r = R.fechar_semana(FIM + timedelta(days=2, hours=1))                       # fecharia a semana INI..FIM: é anterior ao início
    assert r["emissao"] == "semana_anterior_ao_inicio_da_emissao" and not banco._selecionar("clan_reserve_runs", None, ["id"])
    assert R.fechar_cla("k1", INI, FIM, FIM + timedelta(days=3))["estado"] == "desligada"   # nem chamando direto: sem retroativo
    ini2, fim2 = FIM, FIM + timedelta(days=7)
    assert R.fechar_cla("k1", ini2, fim2, fim2 + timedelta(minutes=20))["estado"] == "desligada"     # semana FIM..FIM+7 começa ANTES de `desde` (16/03 03:00)? não: 09/03
    ini3, fim3 = fim2, fim2 + timedelta(days=7)                                 # semana que começa em 16/03 00:00 BRT = `desde`
    ok = R.fechar_cla("k1", ini3, fim3, fim3 + timedelta(minutes=20))
    assert ok["estado"] == "concluido" and ok["emitido"] > 0
    n = len(ledger())
    assert R.fechar_cla("k1", ini3, fim3, fim3 + timedelta(minutes=30))["ja_feito"] and len(ledger()) == n      # repetido: nada novo
    R.desativar_emissao()
    assert R.fechar_semana(fim3 + timedelta(days=7, minutes=20))["emissao"] == "emissao_desligada"


# ------------------------------------------------------------------ leituras completas acima de 1.000 linhas
def popular_reserva(caminho, contas, clans=1, lanc_por_conta=1):
    with sqlite3.connect(caminho) as c:
        agora = "2026-03-01T10:00:00.000Z"
        c.executemany("insert into clan_reserve_accounts (id,clan_id,email,capital,disponivel,deposito_inicial,reinvestir,seq,aberta_em,atualizado) values (?,?,?,?,?,?,?,?,?,?)",
                      ((f"a{i}", f"cl{i % clans}", f"e{i}@x", 10_000, 0, 10_000, 0, lanc_por_conta, agora, agora) for i in range(contas)))
        linhas = []
        for i in range(contas):
            for s in range(1, lanc_por_conta + 1):
                linhas.append((f"l{i}-{s}", f"a{i}", f"cl{i % clans}", f"e{i}@x", s, "deposito" if s == 1 else "rendimento_individual", 10_000 if s == 1 else 0, 0 if s == 1 else 1, 10_000, s - 1, f"ch{i}-{s}", agora))
        c.executemany("insert into clan_reserve_ledger (id,conta_id,clan_id,email,seq,tipo,delta_capital,delta_disponivel,capital_apos,disponivel_apos,chave,criado_em) values (?,?,?,?,?,?,?,?,?,?,?,?)", linhas)


@pytest.mark.parametrize("contas", [1_001, 10_000, 100_000])
def test_auditoria_le_todas_as_contas_e_lancamentos_com_corte_de_1000(db, contas, tmp_path):
    popular_reserva(banco._caminho_sqlite, contas)
    banco.TETO_LINHAS_SIMULADO = 1000
    try:
        a = R.auditar()
    finally:
        banco.TETO_LINHAS_SIMULADO = None
    assert a["contas"] == contas and a["lancamentos"] == contas and a["problemas"] == []      # ANTES: 1000 de cada, e problemas fantasmas ou nada


def test_descoberta_de_cla_para_fechar_semana_enxerga_mais_de_1000(db):
    popular_reserva(banco._caminho_sqlite, 3_000, clans=1_500)
    banco.TETO_LINHAS_SIMULADO = 1000
    try:
        clans = R.clas_com_reserva(INI, FIM + timedelta(days=1))
    finally:
        banco.TETO_LINHAS_SIMULADO = None
    assert len(clans) == 1_500                                                   # ANTES: só os que cabiam nas primeiras 1000 contas


def test_reconciliacao_credita_mais_de_1000_saidas_pendentes(db):
    agora = FIM
    with sqlite3.connect(banco._caminho_sqlite) as c:
        ts = (FIM - timedelta(hours=1)).strftime("%Y-%m-%dT%H:%M:%S.000Z")
        c.execute("insert into clan_reserve_accounts (id,clan_id,email,capital,disponivel,deposito_inicial,reinvestir,seq,aberta_em,atualizado) values ('cta','cl','a@x',0,0,10000,0,1100,?,?)", (ts, ts))
        c.executemany("insert into clan_reserve_ledger (id,conta_id,clan_id,email,seq,tipo,delta_capital,delta_disponivel,capital_apos,disponivel_apos,chave,criado_em) values (?,?,?,?,?,?,?,?,?,?,?,?)",
                      ((f"s{i}", "cta", "cl", "a@x", i + 1, "saque_rendimento", 0, -100, 0, 0, f"saq{i}", ts) for i in range(1_100)))
    antes = round(R.caixa_virtual("a@x") * 100)
    banco.TETO_LINHAS_SIMULADO = 1000
    try:
        r = R.reconciliar(agora)
    finally:
        banco.TETO_LINHAS_SIMULADO = None
    assert r["creditos"] == 1_100                                                # ANTES: 1000 (os outros 100 ficavam "em trânsito" para sempre)
    assert round(R.caixa_virtual("a@x") * 100) == antes + 1_100 * 100


@pytest.mark.parametrize("n", [1_001, 10_000])
def test_carteira_le_todos_os_creditos_do_usuario_com_corte_de_1000(db, n):
    import wallet_game as WG
    with sqlite3.connect(banco._caminho_sqlite) as c:
        c.executemany("insert into wg_creditos (id,email,conta_id,chave,tipo,valor,dia,descricao,criado_em) values (?,?,?,?,?,?,?,?,?)",
                      ((f"w{i}", "a@x", "a@x", f"b{i}", "bonus", 1.0, "2026-03-01", "", f"2026-03-01T10:{i % 60:02d}:00.000Z") for i in range(n)))
    banco.TETO_LINHAS_SIMULADO = 1000
    try:
        assert len(WG.creditos_do_email("a@x")) == n                           # ANTES: 1000 (o caixa da Carteira saía errado)
        assert sum(len(v) for v in WG.creditos_todos().values()) == n
    finally:
        banco.TETO_LINHAS_SIMULADO = None
