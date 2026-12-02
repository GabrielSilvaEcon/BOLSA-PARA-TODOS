"""Reserva do Clã · serviço: idempotência, concorrência, sagas com queda, fechamento semanal, recuperação, arredondamento e conservação de T$."""
import sqlite3
import threading
from datetime import datetime, timedelta, timezone

import pytest

import banco
import clan_reserva as R
import clan_selic as S
import competicao as C
import wallet_game as WG

AGORA = "2026-03-01T12:00:00.000Z"
BRT = timezone(timedelta(hours=-3))
INI = datetime(2026, 3, 2, tzinfo=BRT).astimezone(timezone.utc)        # segunda 00:00 BRT
FIM = INI + timedelta(days=7)
DIA = timedelta(days=1)
ANTES = INI - DIA                                                       # depósitos feitos antes da semana
EMAILS = ["a@x", "b@x", "c@x", "d@x"]


@pytest.fixture
def db(tmp_path):
    banco.usar_sqlite(tmp_path / "t.db")
    banco.migrar_sqlite()
    with sqlite3.connect(tmp_path / "t.db") as c:
        for e in EMAILS:
            c.execute("insert into contas (id,email,nome,papel,status,email_verificado,provedor,criado_em) values (?,?,?,?,?,?,?,?)", (e, e, e, "usuario", "ativa", 1, "google", AGORA))
        for k in ("k1", "k2"):
            c.execute("insert into clan_clans (id,nome,nome_norm,sigla,sigla_norm,lider,criado_em,atualizado) values (?,?,?,?,?,?,?,?)", (k, k, k, k.upper(), k, "a@x", AGORA, AGORA))
    R.registrar_taxa("2026-01-01T03:00:00.000Z", "0.10", "teste")
    banco.cfg_gravar("clan_reserva", EMISSAO_ON)
    yield
    banco.usar_sqlite(None)


EMISSAO_ON = {"emissao_ativa": True, "emissao_desde": "2000-01-01T00:00:00.000Z"}


def cfg_r(d):
    """Configura a Reserva nos testes mantendo a emissão LIGADA (o padrão do produto é desligada; os testes de fechamento precisam dela)."""
    banco.cfg_gravar("clan_reserva", {**EMISSAO_ON, **d})


def entrar(clan, email, valor, quando=ANTES, chave=None):
    banco._inserir("clan_members", {"id": f"{clan}|{email}", "clan_id": clan, "email": email, "cargo": "membro", "entrada_em": AGORA, "ativo": 1})
    return R.depositar(clan, email, valor, chave, quando)


def wallet_total(email):
    return round(R.caixa_virtual(email) * 100)


def conservacao(emails=EMAILS):
    """T$ em carteiras + capital + disponível das contas abertas e fechadas ainda com saldo (tudo em centavos)."""
    ct = sum(wallet_total(e) for e in emails)
    res = sum(int(c["capital"]) + int(c["disponivel"]) for c in banco._selecionar("clan_reserve_accounts", None, None, limite=1000))
    return ct + res


def emitido():
    return sum(int(r["rendimento_total"]) for r in banco._selecionar("clan_reserve_runs", None, ["rendimento_total"], limite=1000))


# ------------------------------------------------------------------ depósito
def test_deposito_debita_carteira_cria_conta_e_lanca_no_livro(db):
    antes = wallet_total("a@x")
    r = entrar("k1", "a@x", 100_000)
    assert r["lancamento"]["seq"] == 1 and r["lancamento"]["capital_apos"] == 100_000
    assert wallet_total("a@x") == antes - 100_000
    assert R.resumo("k1", "a@x")["capital"] == 100_000
    assert R.auditar()["problemas"] == []


def test_deposito_e_idempotente_e_unico(db):
    entrar("k1", "a@x", 100_000, chave="op1")
    antes = wallet_total("a@x")
    r2 = R.depositar("k1", "a@x", 100_000, "op1", ANTES)
    assert r2["replay"] and wallet_total("a@x") == antes                       # mesma chave: nada novo, nada cobrado de novo
    with pytest.raises(R.ErroReserva, match="único depósito"):
        R.depositar("k1", "a@x", 50_000, "op2", ANTES)                         # chave nova: segundo depósito recusado
    assert len(banco._selecionar("clan_reserve_ledger", None, None)) == 1


def test_limites_do_deposito_e_membro_e_saldo(db):
    banco._inserir("clan_members", {"id": "k1|a@x", "clan_id": "k1", "email": "a@x", "cargo": "membro", "entrada_em": AGORA, "ativo": 1})
    for v in (9_999, 500_001):
        with pytest.raises(R.ErroReserva, match="entre"):
            R.depositar("k1", "a@x", v, None, ANTES)
    with pytest.raises(R.ErroReserva, match="membros"):
        R.depositar("k1", "b@x", 100_000, None, ANTES)
    cfg_r({"deposito_max": 5_000_000})
    with pytest.raises(R.SaldoInsuficiente):
        R.depositar("k1", "a@x", 2_000_000, None, ANTES)                       # carteira tem T$ 10.000
    cfg_r({"ligada": False})
    with pytest.raises(R.ErroReserva, match="desligada"):
        R.depositar("k1", "a@x", 100_000, None, ANTES)


def test_deposito_nao_altera_o_retorno_da_carteira(db):
    est = C.novo_estado("2026-01-01")
    e2, n = C.aplicar_creditos(est, [{"chave": "x", "tipo": "reserva", "valor": -1000.0, "criado_em": AGORA, "dia": "2026-03-01"}])
    assert n == 1 and e2["caixa"] == est["caixa"] - 1000 and C.aportes(e2) == C.aportes(est)
    e3, _ = C.aplicar_creditos(e2, [{"chave": "x", "tipo": "reserva", "valor": -1000.0, "criado_em": AGORA}])
    assert e3["caixa"] == e2["caixa"]                                          # idempotente


# ------------------------------------------------------------------ resgates, saque, reinvestimento
def test_resgate_parcial_respeita_saldo_minimo_e_conserva_t(db):
    total0 = wallet_total("a@x")
    entrar("k1", "a@x", 100_000)
    R.resgatar_parcial("k1", "a@x", 40_000, "r1", ANTES)
    assert R.resumo("k1", "a@x")["capital"] == 60_000 and wallet_total("a@x") == total0 - 60_000
    with pytest.raises(R.ErroReserva, match="abaixo"):
        R.resgatar_parcial("k1", "a@x", 55_000, "r2", ANTES)                   # sobraria 5.000 < mínimo 10.000
    with pytest.raises(R.SaldoInsuficiente):
        R.resgatar_parcial("k1", "a@x", 70_000, "r3", ANTES)
    assert conservacao() == sum(wallet_total(e) for e in EMAILS) + 60_000 and R.auditar()["problemas"] == []


def test_resgate_repetido_com_mesma_chave_paga_uma_vez(db):
    entrar("k1", "a@x", 100_000)
    for _ in range(5):
        R.resgatar_parcial("k1", "a@x", 20_000, "mesma", ANTES)
    assert R.resumo("k1", "a@x")["capital"] == 80_000
    creditos = banco._selecionar("wg_creditos", {"tipo": "reserva"}, ["chave", "valor"])
    assert sorted(c["valor"] for c in creditos) == [-1000.0, 200.0]            # 1 débito de T$ 1.000 e 1 crédito de T$ 200


def test_resgate_total_devolve_tudo_encerra_e_permite_novo_deposito(db):
    total0 = wallet_total("a@x")
    entrar("k1", "a@x", 100_000)
    r = R.resgatar_total("k1", "a@x", "saida1", ANTES)
    assert r["pago"] == 100_000 and wallet_total("a@x") == total0
    assert R.resumo("k1", "a@x")["aberta"] is False
    with pytest.raises(R.ErroReserva):
        R.resgatar_total("k1", "a@x", "saida2", ANTES)                         # sem conta aberta
    R.depositar("k1", "a@x", 50_000, None, ANTES)                              # pode entrar de novo (nova conta, novo ciclo)
    assert R.resumo("k1", "a@x")["capital"] == 50_000 and R.auditar()["problemas"] == []


def test_expulsao_resgata_tudo_sem_confisco(db):
    total0 = wallet_total("b@x")
    entrar("k1", "b@x", 80_000)
    R.resgatar_total("k1", "b@x", "exp1", ANTES, expulsao=True)
    assert wallet_total("b@x") == total0
    assert banco._selecionar("clan_reserve_ledger", {"tipo": "resgate_expulsao"}, ["tipo"])


def test_reinvestir_e_sacar_rendimento_movem_saldos_sem_criar_t(db):
    entrar("k1", "a@x", 100_000)
    conta = R.conta_aberta("k1", "a@x")
    R._lancar(conta, "rendimento_individual", 0, 5_000, "fake1", ANTES)         # simula rendimento já creditado
    R.reinvestir("k1", "a@x", 2_000, "re1", ANTES)
    r = R.resumo("k1", "a@x")
    assert (r["capital"], r["disponivel"]) == (102_000, 3_000)
    R.sacar_rendimento("k1", "a@x", None, "sq1", ANTES)
    assert R.resumo("k1", "a@x")["disponivel"] == 0 and R.auditar()["problemas"] == []
    with pytest.raises(R.SaldoInsuficiente):
        R.reinvestir("k1", "a@x", 1, "re2", ANTES)


# ------------------------------------------------------------------ concorrência
def paralelo(n, fn):
    erros, ok = [], []
    def alvo(i):
        try:
            ok.append(fn(i))
        except R.ErroReserva as e:
            erros.append(e)
        except Exception as e:                                                  # qualquer outra falha é bug
            erros.append(("BUG", repr(e)))
    ts = [threading.Thread(target=alvo, args=(i,)) for i in range(n)]
    [t.start() for t in ts]
    [t.join() for t in ts]
    return ok, erros


def test_resgates_simultaneos_nunca_passam_do_saldo(db):
    entrar("k1", "a@x", 100_000)
    ok, erros = paralelo(14, lambda i: R.resgatar_parcial("k1", "a@x", 10_000, f"p{i}", ANTES))
    assert not [e for e in erros if isinstance(e, tuple)], erros               # nenhum erro inesperado
    assert len(ok) == 9 and R.resumo("k1", "a@x")["capital"] == 10_000          # 100.000 − 9×10.000 = mínimo de 10.000
    seqs = sorted(r["seq"] for r in banco._selecionar("clan_reserve_ledger", None, ["seq"]))
    assert seqs == list(range(1, 11))                                          # sem buracos nem repetição
    assert R.auditar()["problemas"] == [] and R.auditar()["em_transito"] == 0


def test_mesma_chave_em_paralelo_lanca_uma_vez(db):
    entrar("k1", "a@x", 100_000)
    ok, erros = paralelo(12, lambda i: R.resgatar_parcial("k1", "a@x", 20_000, "unica", ANTES))
    assert not erros and R.resumo("k1", "a@x")["capital"] == 80_000
    assert len(banco._selecionar("clan_reserve_ledger", {"tipo": "resgate_parcial"}, ["id"])) == 1
    assert len(banco._selecionar("wg_creditos", {"chave": ("comeca", "reserva:cr:")}, ["id"])) == 1


def test_resgate_total_e_parcial_ao_mesmo_tempo_nao_pagam_a_mais(db):
    entrar("k1", "a@x", 100_000)
    ok, erros = paralelo(8, lambda i: R.resgatar_total("k1", "a@x", f"t{i}", ANTES) if i % 2 else R.resgatar_parcial("k1", "a@x", 10_000, f"p{i}", ANTES))
    assert not [e for e in erros if isinstance(e, tuple)]
    pago = sum(-(l["delta_capital"] + l["delta_disponivel"]) for l in banco._selecionar("clan_reserve_ledger", {}, None) if l["tipo"] != "deposito")
    assert pago == 100_000                                                      # saiu exatamente o que entrou, nem um centavo a mais
    assert R.auditar()["problemas"] == []


def test_depositos_simultaneos_nao_gastam_mais_que_o_saldo(db):
    cfg_r({"deposito_max": 5_000_000, "limite_capital_conta": 5_000_000})
    ok, erros = paralelo(2, lambda i: R.depositar(f"k{i + 1}", "a@x", 600_000, None, ANTES, exigir_membro=False))      # 2 × T$ 6.000 com T$ 10.000 na carteira
    assert not [e for e in erros if isinstance(e, tuple)]
    assert len(ok) <= 1 and R.caixa_virtual("a@x") >= -0.001                   # nunca fica negativo
    assert R.auditar()["problemas"] == []


# ------------------------------------------------------------------ quedas no meio da saga e recuperação
def test_queda_apos_debito_do_deposito_e_concluida_pelo_retry(db, monkeypatch):
    banco._inserir("clan_members", {"id": "k1|a@x", "clan_id": "k1", "email": "a@x", "cargo": "membro", "entrada_em": AGORA, "ativo": 1})
    total0 = wallet_total("a@x")
    real = R._concluir_deposito
    monkeypatch.setattr(R, "_concluir_deposito", lambda *a, **k: (_ for _ in ()).throw(RuntimeError("queda")))
    with pytest.raises(RuntimeError):
        R.depositar("k1", "a@x", 100_000, "dep1", ANTES)
    assert wallet_total("a@x") == total0 - 100_000 and not banco._selecionar("clan_reserve_ledger", None, ["id"])      # debitou, ainda sem conta
    monkeypatch.setattr(R, "_concluir_deposito", real)
    R.depositar("k1", "a@x", 100_000, "dep1", ANTES)                                                                  # retry conclui sem cobrar de novo
    assert wallet_total("a@x") == total0 - 100_000 and R.resumo("k1", "a@x")["capital"] == 100_000
    assert R.auditar()["problemas"] == []


def test_queda_apos_debito_do_deposito_e_concluida_pela_reconciliacao(db, monkeypatch):
    banco._inserir("clan_members", {"id": "k1|a@x", "clan_id": "k1", "email": "a@x", "cargo": "membro", "entrada_em": AGORA, "ativo": 1})
    real = R._concluir_deposito
    monkeypatch.setattr(R, "_concluir_deposito", lambda *a, **k: (_ for _ in ()).throw(RuntimeError("queda")))
    with pytest.raises(RuntimeError):
        R.depositar("k1", "a@x", 100_000, "dep1", ANTES)
    monkeypatch.setattr(R, "_concluir_deposito", real)
    assert R.reconciliar(ANTES + timedelta(minutes=5))["depositos"] == 1
    assert R.resumo("k1", "a@x")["capital"] == 100_000 and R.reconciliar(ANTES + timedelta(minutes=6))["depositos"] == 0   # idempotente
    assert R.auditar()["problemas"] == []


def test_queda_apos_lancamento_do_resgate_e_creditada_pela_reconciliacao(db, monkeypatch):
    entrar("k1", "a@x", 100_000)
    antes = wallet_total("a@x")
    real = R._creditar_saida
    monkeypatch.setattr(R, "_creditar_saida", lambda *a, **k: (_ for _ in ()).throw(RuntimeError("queda")))
    with pytest.raises(RuntimeError):
        R.resgatar_parcial("k1", "a@x", 30_000, "r1", ANTES)
    monkeypatch.setattr(R, "_creditar_saida", real)
    assert wallet_total("a@x") == antes and R.auditar()["em_transito"] == 30_000      # T$ em trânsito, registrado e visível
    assert R.reconciliar(ANTES + timedelta(minutes=5))["creditos"] == 1
    assert wallet_total("a@x") == antes + 30_000 and R.auditar()["em_transito"] == 0
    assert R.reconciliar(ANTES + timedelta(minutes=6))["creditos"] == 0


def test_cache_atrasado_e_reparado_e_nao_trava_novas_operacoes(db, monkeypatch):
    entrar("k1", "a@x", 100_000)
    monkeypatch.setattr(R, "_cache", lambda *a, **k: None)                       # lançamento gravado, cache não
    R.resgatar_parcial("k1", "a@x", 10_000, "r1", ANTES)
    monkeypatch.undo()
    assert R.resumo("k1", "a@x")["capital"] == 90_000                            # leitura se alinha ao livro
    R.resgatar_parcial("k1", "a@x", 10_000, "r2", ANTES)
    assert R.resumo("k1", "a@x")["capital"] == 80_000 and R.auditar()["problemas"] == []


# ------------------------------------------------------------------ fechamento semanal
def fechar(clan="k1", agora=None, **k):
    return R.fechar_cla(clan, INI, FIM, agora or FIM + timedelta(minutes=20), **k)


def ledger(tipo=None):
    return banco._selecionar("clan_reserve_ledger", {"tipo": tipo} if tipo else None, None, ordem="seq")


def test_fechamento_paga_90_10_exatos_e_so_uma_vez(db):
    cfg_r({"deposito_max": 600_000, "teto_semanal_pct_conta": None})
    entrar("k1", "a@x", 100_000); entrar("k1", "b@x", 300_000); entrar("k1", "c@x", 600_000)
    r = fechar()
    run = banco._selecionar("clan_reserve_runs", None, None)[0]
    W = run["rendimento_total"]
    assert W > 0 and run["individual_total"] == int(W * 90 // 100) and run["dividendos_total"] == W - run["individual_total"]
    ind = {l["email"]: l["delta_disponivel"] for l in ledger("rendimento_individual")}
    div = {l["email"]: l["delta_disponivel"] for l in ledger("dividendo")}
    assert sum(ind.values()) == run["individual_total"] and sum(div.values()) == run["dividendos_total"]
    assert ind["c@x"] > ind["b@x"] > ind["a@x"] and ind["c@x"] == pytest.approx(ind["a@x"] * 6, abs=3)      # individual proporcional ao capital
    assert max(div.values()) - min(div.values()) <= 1                                                         # dividendo igual para todos
    n = len(ledger())
    r2 = fechar()                                                                                             # repetir: nada novo
    assert r2["ja_feito"] and len(ledger()) == n and emitido() == W
    assert R.auditar()["problemas"] == []


def test_arredondamento_nao_perde_nem_cria_centavo(db):
    for e, v in (("a@x", 12_345), ("b@x", 33_333), ("c@x", 77_777), ("d@x", 10_001)):
        entrar("k1", e, v)
    fechar()
    run = banco._selecionar("clan_reserve_runs", None, None)[0]
    pagos = sum(l["delta_disponivel"] for l in ledger() if l["tipo"] in ("rendimento_individual", "dividendo"))
    assert pagos == run["rendimento_total"] and isinstance(pagos, int)


def test_troca_de_selic_no_meio_da_semana_usa_cada_taxa_no_seu_trecho(db):
    entrar("k1", "a@x", 100_000)
    R.registrar_taxa((INI + timedelta(days=3)).strftime("%Y-%m-%dT%H:%M:%S.000Z"), "0.12", "teste")
    cfg_r({"teto_semanal_pct_conta": None})
    fechar()
    W = banco._selecionar("clan_reserve_runs", None, None)[0]["rendimento_total"]
    esperado = 100_000 * ((1.10 ** (3 / 365) - 1) + (1.12 ** (4 / 365) - 1))
    assert W == pytest.approx(esperado, abs=1.0)


def test_semana_fechada_nao_e_recalculada_por_taxa_nova_posterior(db):
    entrar("k1", "a@x", 100_000)
    fechar()
    W = banco._selecionar("clan_reserve_runs", None, None)[0]["rendimento_total"]
    R.registrar_taxa((INI + timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%S.000Z"), "0.50", "tardia")           # vigência retroativa chegando depois
    fechar()
    assert banco._selecionar("clan_reserve_runs", None, None)[0]["rendimento_total"] == W


def test_sem_taxa_nao_inventa_e_nao_cria_fechamento(db):
    banco._apagar("clan_reserve_rates", {"taxa_aa": "0.10"})
    entrar("k1", "a@x", 100_000)
    with pytest.raises(Exception, match="taxa"):
        fechar()
    assert not banco._selecionar("clan_reserve_runs", None, ["id"]) and not ledger("rendimento_individual")
    res = R.fechar_semana(FIM + timedelta(minutes=20))                           # o job geral registra a falha e segue
    assert res["falhas"] and res["falhas"][0]["clan_id"] == "k1"


def test_queda_no_meio_do_pagamento_e_retomada_sem_duplicar(db, monkeypatch):
    for e, v in (("a@x", 100_000), ("b@x", 200_000), ("c@x", 300_000)):
        entrar("k1", e, v)
    real, n = R._lancar, {"c": 0}
    def quebra(*a, **k):
        n["c"] += 1
        if n["c"] == 4:
            raise RuntimeError("queda do job")
        return real(*a, **k)
    monkeypatch.setattr(R, "_lancar", quebra)
    with pytest.raises(RuntimeError):
        fechar()
    run = banco._selecionar("clan_reserve_runs", None, None)[0]
    assert run["estado"] == "calculando"
    parcial = len(ledger())
    monkeypatch.setattr(R, "_lancar", real)
    fechar()                                                                      # recomeça: só faltava o resto
    run = banco._selecionar("clan_reserve_runs", None, None)[0]
    assert run["estado"] == "concluido"
    pagos = sum(l["delta_disponivel"] for l in ledger() if l["tipo"] in ("rendimento_individual", "dividendo"))
    assert pagos == run["rendimento_total"] and len(ledger()) > parcial and R.auditar()["problemas"] == []
    chaves = [l["chave"] for l in ledger()]
    assert len(chaves) == len(set(chaves))


def test_execucoes_simultaneas_do_fechamento_pagam_uma_vez(db):
    for e, v in (("a@x", 100_000), ("b@x", 200_000)):
        entrar("k1", e, v)
    ok, erros = paralelo(5, lambda i: fechar())
    assert not [e for e in erros if isinstance(e, tuple)], erros
    run = banco._selecionar("clan_reserve_runs", None, None)
    assert len(run) == 1
    pagos = sum(l["delta_disponivel"] for l in ledger() if l["tipo"] in ("rendimento_individual", "dividendo"))
    assert pagos == run[0]["rendimento_total"] and R.auditar()["problemas"] == []


def test_entrada_e_saida_no_meio_da_semana_proporcionais_ao_tempo(db):
    entrar("k1", "a@x", 100_000)                                                  # semana inteira
    entrar("k1", "b@x", 100_000, quando=INI + timedelta(days=3, hours=12))        # entra no meio
    entrar("k1", "c@x", 100_000)
    R.resgatar_total("k1", "c@x", "sai", INI + timedelta(days=3, hours=12))        # sai no meio
    antes_c = wallet_total("c@x")
    fechar()
    ind = {l["email"]: l["delta_disponivel"] for l in ledger("rendimento_individual")}
    assert ind["a@x"] == pytest.approx(2 * ind["b@x"], abs=3) and ind["c@x"] == pytest.approx(ind["b@x"], abs=3)
    assert wallet_total("c@x") > antes_c                                          # quem saiu recebe a parte dele direto na Carteira
    assert R.resumo("k1", "c@x")["aberta"] is False and R.auditar()["problemas"] == [] and R.auditar()["em_transito"] == 0


def test_reinvestimento_automatico_compoe_semana_a_semana(db):
    entrar("k1", "a@x", 400_000)
    cfg_r({"pct_individual": 100, "teto_semanal_pct_conta": None})
    R.definir_reinvestir_auto("k1", "a@x", True, ANTES)
    cap = [400_000]
    for s in range(3):
        ini, fim = INI + timedelta(days=7 * s), FIM + timedelta(days=7 * s)
        R.fechar_cla("k1", ini, fim, fim + timedelta(minutes=20))
        cap.append(R.resumo("k1", "a@x")["capital"])
    assert cap[1] > cap[0] and cap[2] - cap[1] > cap[1] - cap[0] and cap[3] - cap[2] > cap[2] - cap[1]       # juros compostos: cada semana rende mais
    esperado = 400_000 * (1.10 ** (21 / 365))
    assert cap[3] == pytest.approx(esperado, abs=3)
    assert R.resumo("k1", "a@x")["disponivel"] == 0 and R.auditar()["problemas"] == []


def test_tetos_de_emissao_por_conta_cla_e_global(db):
    entrar("k1", "a@x", 500_000)
    cfg_r({"teto_semanal_pct_conta": "0.0001"})
    fechar()
    assert banco._selecionar("clan_reserve_runs", None, None)[0]["rendimento_total"] == pytest.approx(500_000 * 0.0001, abs=1)


def test_teto_global_limita_a_soma_dos_clas(db):
    entrar("k1", "a@x", 500_000); entrar("k2", "b@x", 500_000)
    cfg_r({"teto_semanal_pct_conta": None, "emissao_max_semana_global": 600})
    res = R.fechar_semana(FIM + timedelta(minutes=20))
    assert not res["falhas"] and emitido() <= 600 and emitido() > 0


def test_fechar_semana_so_fecha_a_ultima_semana_cheia(db):
    entrar("k1", "a@x", 100_000)
    res = R.fechar_semana(FIM + timedelta(hours=1))
    assert res["semana"] == R.semana_id(INI) and len(res["fechados"]) == 1
    assert R.periodo_semana_fechada(FIM + timedelta(hours=1)) == (INI, FIM)


# ------------------------------------------------------------------ Selic
def test_coleta_da_selic_grava_so_mudancas_e_e_idempotente(db):
    linhas = [{"data": "01/02/2026", "valor": "14.75"}, {"data": "02/02/2026", "valor": "14.75"}, {"data": "20/03/2026", "valor": "14.50"}, {"data": "lixo", "valor": "x"}]
    r = S.coletar(lambda: linhas)
    assert r["gravadas"] == 2 and r["ultima"]["taxa_aa"] == "0.145"
    assert S.coletar(lambda: linhas)["gravadas"] == 0                              # repetir não duplica nem sobrescreve
    taxas = {t["taxa_aa"] for t in R.taxas()}
    assert {"0.1475", "0.145", "0.10"} <= taxas


def test_selic_fora_do_ar_mantem_a_ultima_taxa(db):
    def cai():
        raise OSError("sem rede")
    r = S.coletar(cai)
    assert r["gravadas"] == 0 and "última taxa válida" in r["erro"] and len(R.taxas()) == 1
    assert S.coletar(lambda: [{"data": "01/02/2026", "valor": "999"}])["gravadas"] == 0       # valor absurdo é rejeitado


class _Resp:
    def __init__(self, codigo, corpo=None):
        self.status_code, self._corpo = codigo, corpo or []

    def json(self):
        return self._corpo


def test_selic_repete_falha_passageira_e_depois_funciona():
    respostas = iter([_Resp(503), OSError("timeout"), _Resp(200, [{"data": "01/02/2026", "valor": "14.75"}])])
    esperas = []

    def get(*a, **k):
        r = next(respostas)
        if isinstance(r, Exception):
            raise r
        return r
    assert S._buscar(http_get=get, dormir=esperas.append) == [{"data": "01/02/2026", "valor": "14.75"}]
    assert esperas == [2.0, 6.0]


def test_selic_erro_definitivo_nao_repete_e_informa_o_codigo(db):
    chamadas = []

    def get(*a, **k):
        chamadas.append(1)
        return _Resp(403)
    try:
        S._buscar(http_get=get, dormir=lambda s: None)
        assert False
    except S.FonteIndisponivel as e:
        assert e.detalhe == "HTTP 403 / HTTP 403" and len(chamadas) == 2      # um pedido por endereço, sem repetir
    r = S.coletar(lambda: (_ for _ in ()).throw(S.FonteIndisponivel("HTTP 403")))
    assert r["gravadas"] == 0 and "HTTP 403" in r["erro"] and "última taxa válida" in r["erro"]


def test_selic_usa_o_formato_antigo_quando_o_intervalo_de_datas_e_recusado():
    urls = []

    def get(url, **k):
        urls.append(url)
        return _Resp(400) if "dataInicial" in url else _Resp(200, [{"data": "01/02/2026", "valor": "14.75"}])
    assert S._buscar(http_get=get, dormir=lambda s: None) == [{"data": "01/02/2026", "valor": "14.75"}]
    assert "dataInicial=" in urls[0] and "dataFinal=" in urls[0] and urls[1].endswith("/ultimos/400?formato=json")


def test_selic_urls_do_intervalo_usam_dd_mm_aaaa_e_menos_de_10_anos():
    ini = datetime(2026, 12, 2, 12, 0, tzinfo=timezone.utc)
    u = S._urls(400, ini)[0]
    assert "dataFinal=02/12/2026" in u and "dataInicial=28/10/2025" in u


def test_selic_esgota_tentativas_em_5xx():
    chamadas = []

    def get(*a, **k):
        chamadas.append(1)
        return _Resp(500)
    try:
        S._buscar(http_get=get, dormir=lambda s: None)
        assert False
    except S.FonteIndisponivel as e:
        assert e.detalhe == "HTTP 500 / HTTP 500" and len(chamadas) == 2 * S.TENTATIVAS


def test_job_completo(db):
    import clan_reserva_job as J
    entrar("k1", "a@x", 100_000)
    r = J.rodar(True, FIM + timedelta(minutes=20), buscar=lambda: [{"data": "01/01/2026", "valor": "10"}])
    assert r["fechamento"]["fechados"] and not r["fechamento"]["falhas"] and r["reconciliacao"]["depositos"] == 0


# ------------------------------------------------------------------ patrimônio: Carteira + Reserva
def test_reserva_conta_no_patrimonio_e_transferencia_e_neutra(db):
    e0 = WG.sincronizar("a@x")
    pat0 = C.patrimonio(e0)
    entrar("k1", "a@x", 100_000)
    est = WG.sincronizar("a@x")
    assert est["caixa"] == pytest.approx(e0["caixa"] - 1000) and est["res"] == 1000.0
    assert C.patrimonio(est) == pytest.approx(pat0)                              # transferir não muda o patrimônio total
    assert C.patrimonio({"caixa": 5.0, "res": 2.5, "pos": {}}) == 7.5
    R.resgatar_parcial("k1", "a@x", 30_000, "r1", ANTES)
    est = WG.sincronizar("a@x")
    assert est["res"] == 700.0 and C.patrimonio(est) == pytest.approx(pat0)


def test_rendimento_da_reserva_entra_como_ganho_no_patrimonio(db):
    entrar("k1", "a@x", 100_000)
    pat0 = C.patrimonio(WG.sincronizar("a@x"))
    R._lancar(R.conta_aberta("k1", "a@x"), "rendimento_individual", 0, 500, "rend-teste", ANTES)
    est = WG.sincronizar("a@x")
    assert est["res"] == 1005.0 and C.patrimonio(est) == pytest.approx(pat0 + 5.0)     # +T$ 5 de rendimento: ganho de verdade
    assert C.aportes(est) == 0                                                          # e não é aporte


def test_resgate_total_tira_a_reserva_do_patrimonio(db):
    entrar("k1", "a@x", 100_000)
    R.resgatar_total("k1", "a@x", "s1", ANTES)
    assert WG.sincronizar("a@x")["res"] == 0.0


def test_job_diario_usa_uma_consulta_para_todas_as_reservas(db):
    entrar("k1", "a@x", 100_000); entrar("k1", "b@x", 200_000)
    assert WG.reservas_todas() == {"a@x": 1000.0, "b@x": 2000.0}


# ------------------------------------------------------------------ trava e saldo livre
def test_trava_exclui_outro_e_expira_sozinha(db):
    with WG.trava("a@x"):
        with pytest.raises(WG.TravaOcupada):
            with WG.trava("a@x", espera=0.15):
                pass
        with WG.trava("b@x", espera=0.15):                                       # outra conta não é afetada
            pass
    with WG.trava("a@x", espera=0.15):                                           # liberada ao sair
        pass
    banco._inserir("wg_trava", {"email": "c@x", "dono": "morto", "expira_em": "2000-01-01T00:00:00.000Z"})
    with WG.trava("c@x", espera=0.3):                                            # dono caiu: a trava vencida é assumida
        pass


def test_depositos_simultaneos_sob_trava_so_um_passa_quando_so_cabe_um(db):
    cfg_r({"deposito_max": 5_000_000, "limite_capital_conta": 5_000_000})
    ok, erros = paralelo(2, lambda i: R.depositar(f"k{i + 1}", "a@x", 800_000, None, ANTES, exigir_membro=False))     # livre ≈ T$ 9.700; cabe 1 de T$ 8.000
    assert not [e for e in erros if isinstance(e, tuple)] and len(ok) == 1 and len(erros) == 1
    assert R.caixa_virtual("a@x") > 0


def test_saldo_livre_protege_ordens_agendadas_e_piso_de_risco(db):
    cfg_r({"deposito_max": 5_000_000, "limite_capital_conta": 5_000_000})
    cx = WG.caixa_livre("a@x")
    assert cx["piso_jogo"] == pytest.approx(cx["caixa"] * 0.03, rel=0.01) and cx["livre"] == pytest.approx(cx["caixa"] - cx["piso_jogo"], abs=0.01)
    banco.sis_estado_gravar("a@x", WG.CH_PERFIL, {"pend": [{"id": "o1", "l": "C", "t": "PETR4", "q": 100, "x": "2999-01-01", "f": "F"}]})
    est = WG.sincronizar("a@x")
    est["ult"] = {"PETR4": 30.0}
    banco.sis_estado_gravar("a@x", WG.CH_CART, est)
    cx2 = WG.caixa_livre("a@x")
    assert cx2["reservado_ordens"] > 0 and cx2["livre"] < cx["livre"]
    with pytest.raises(R.SaldoInsuficiente, match="livre"):
        R.depositar("k1", "a@x", int(cx["livre"] * 100) + 100, None, ANTES, exigir_membro=False)      # mais que o livre: recusa
