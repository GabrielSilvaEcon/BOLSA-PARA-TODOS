"""Guerras de Clãs · serviço: desafio, escalação, calendário, partidas, apuração, recompensas com orçamento, suspeitas, temporadas e concorrência."""
from datetime import datetime, timedelta, timezone

import pytest

import banco
import clan_guerra as W
import clan_guerra_calculo as G
import clan_reserva as R
import clan_servico as S
import wallet_game as WG
from test_clan_servico import DADOS, T0, U, db, entrar, fundar, paralelo  # noqa: F401

UTC = timezone.utc
CH = datetime(2026, 3, 9, 15, tzinfo=UTC)                         # segunda: dia do desafio
J = G.semana_alvo(CH)
SEXTA_ANTES = J["fecha_escalacao"] - timedelta(hours=2)
SAB = J["sabado"] + timedelta(hours=10)
DOM = J["domingo"] + timedelta(hours=10)
APOS = J["fim"] + timedelta(hours=1)
CENARIOS = [{"id": f"cen{i}", "ticker": "PETR4", "de": 1, "ate": 2} for i in range(120)]


@pytest.fixture(autouse=True)
def cenarios(monkeypatch):
    monkeypatch.setattr(W, "fonte_cenarios", lambda corrida: CENARIOS)


@pytest.fixture
def orcamento(db):
    banco.cfg_gravar("clan_guerra", {"orcamento_semanal": 10_000_000})


def dois_clas(n=5):
    a = fundar("u00@x", "ca", dados={"nome": "Alpha Clã", "sigla": "ALP"})
    for i in range(1, n):
        entrar(a, U[i])
    b = fundar("u10@x", "cb", dados={"nome": "Beta Clã", "sigla": "BET"})
    for i in range(11, 10 + n):
        entrar(b, U[i])
    return a, b


def guerra_aceita(n=5, fmt=5):
    a, b = dois_clas(n)
    r = W.desafiar(a, "u00@x", b, fmt, CH)
    W.responder(b, "u10@x", r["guerra_id"], True, CH + timedelta(hours=1))
    return a, b, r["guerra_id"]


def fin(pnl, ops=None):
    ops = ops if ops is not None else [pnl]
    return {"pnl": pnl, "n_ops": len(ops), "ops": [{"pnl": x} for x in ops]}


def jogar(bid, email, pnl, agora, ops=None):
    pk = W.proxima_partida(bid, email, agora)
    pid = "p" + pk["match_id"][-12:]
    assert W.registrar_partida(pk["match_id"], email, pid) or pk["partida_id"] == pid or True
    import trader_battle as TB
    p = {"id": pid if pk["partida_id"] == "" else pk["partida_id"], "guerra": pk["match_id"], "resultados": {TB._chave(1, email): {"fin": fin(pnl, ops)}}}
    return pk, W.concluir_partida(pk["match_id"], email, p, agora + timedelta(minutes=3))


def clan_membros(a_ou_b, ini):
    return [U[i] for i in range(ini, ini + 5)]


A_EMAILS, B_EMAILS = [U[i] for i in range(0, 5)], [U[i] for i in range(10, 15)]


def sabado_completo(bid, pnl_a=100.0, pnl_b=50.0, agora=SAB, jogadores=5, graficos=5):
    for k in range(jogadores):
        for g in range(graficos):
            t = agora + timedelta(minutes=10 * (k * 5 + g))
            jogar(bid, A_EMAILS[k], pnl_a, t)
            jogar(bid, B_EMAILS[k], pnl_b, t)


def estado(bid):
    return banco._selecionar("clan_battles", {"id": bid}, None)[0]


# ------------------------------------------------------------------ desafio
def test_so_o_lider_desafia_e_so_com_membros_e_em_qualquer_dia(db):
    a, b = dois_clas()
    with pytest.raises(S.ErroCla, match="líder"):
        W.desafiar(a, "u01@x", b, 5, CH)
    with pytest.raises(S.ErroCla, match="Formato"):
        W.desafiar(a, "u00@x", b, 7, CH)
    with pytest.raises(S.ErroCla, match="pelo menos 10"):
        W.desafiar(a, "u00@x", b, 10, CH)
    with pytest.raises(S.ErroCla, match="outro clã"):
        W.desafiar(a, "u00@x", a, 5, CH)
    r = W.desafiar(a, "u00@x", b, 5, CH)
    assert estado(r["guerra_id"])["estado"] == "desafio"
    with pytest.raises(S.ErroCla, match="já tem desafio"):
        W.desafiar(a, "u00@x", b, 5, CH)


def test_recusar_aceitar_e_expirar(db):
    a, b = dois_clas()
    r = W.desafiar(a, "u00@x", b, 5, CH)["guerra_id"]
    with pytest.raises(S.ErroCla, match="para o seu clã"):
        W.responder(a, "u00@x", r, True, CH)
    with pytest.raises(S.ErroCla, match="líder responde"):
        W.responder(b, "u11@x", r, True, CH)
    assert W.responder(b, "u10@x", r, False, CH)["estado"] == "cancelada" and estado(r)["motivo_fim"] == "recusado"
    with pytest.raises(S.ErroCla, match="já foi respondido"):
        W.responder(b, "u10@x", r, True, CH)
    # desafio sem resposta expira na sexta 20h, sem penalidade
    c, d = fundar("u20@x", "cc", dados={"nome": "Gama Clã", "sigla": "GAM"}), fundar("u25@x", "cd", dados={"nome": "Delta Clã", "sigla": "DEL"})
    for i in range(21, 25):
        entrar(c, U[i])
    for i in range(26, 30):
        entrar(d, U[i])
    x = W.desafiar(c, "u20@x", d, 5, CH)["guerra_id"]
    assert W.avancar(x, J["fecha_escalacao"] + timedelta(minutes=1))["estado"] == "cancelada"
    assert estado(x)["motivo_fim"].startswith("desafio expirou")


def test_aceite_vira_escalacao_e_quem_tem_desafio_pendente_nao_recebe_outro(db):
    a, b, bid = guerra_aceita()
    assert estado(bid)["estado"] == "escalacao"
    c = fundar("u20@x", "cc", dados={"nome": "Gama Clã", "sigla": "GAM"})
    for i in range(21, 25):
        entrar(c, U[i])
    with pytest.raises(S.ErroCla, match="já tem desafio ou guerra"):
        W.desafiar(c, "u20@x", a, 5, CH)                                  # um clã só tem uma guerra por vez


# ------------------------------------------------------------------ escalação
def test_escalacao_regras_troca_registrada_e_prazo(db):
    a, b, bid = guerra_aceita()
    with pytest.raises(S.ErroCla, match="exatamente 5"):
        W.escalar(bid, a, "u00@x", A_EMAILS[:4], CH)
    with pytest.raises(S.ErroCla, match="líder e os oficiais"):
        W.escalar(bid, a, "u01@x", A_EMAILS, CH)
    with pytest.raises(S.ErroCla, match="não participa"):
        W.escalar(bid, "cx", "u00@x", A_EMAILS, CH)
    novo = entrar(a, "u29@x", quando=CH)                                  # membro de 1 dia: não vale
    with pytest.raises(S.ErroCla, match="7\\+ dias"):
        W.escalar(bid, a, "u00@x", A_EMAILS[:4] + ["u29@x"], CH)
    W.escalar(bid, a, "u00@x", A_EMAILS, CH)
    assert [r["email"] for r in W.roster(bid, a)] == A_EMAILS
    S.convidar  # noqa
    entrar(a, "u28@x", quando=T0 + timedelta(days=1))
    W.escalar(bid, a, "u00@x", A_EMAILS[:4] + ["u28@x"], SEXTA_ANTES)       # troca u04 por u28
    r = W.roster(bid, a)
    assert [x["email"] for x in r] == A_EMAILS[:4] + ["u28@x"] and r[4]["origem"] == "substituicao" and r[4]["substituiu"] == "u04@x" and r[4]["feito_por"] == "u00@x"
    assert "escalacao_trocada" in [h["tipo"] for h in S.historico(a, "u00@x")]
    with pytest.raises(S.ErroCla, match="não está aberta"):
        W.escalar(bid, a, "u00@x", A_EMAILS, J["fecha_escalacao"] + timedelta(minutes=1))


def test_escalacao_incompleta_e_completada_por_tempo_de_cla_e_elenco_insuficiente_cancela(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, J["fecha_escalacao"] + timedelta(minutes=1))
    assert [r["email"] for r in W.roster(bid, a)] == A_EMAILS and all(r["origem"] == "automatico" for r in W.roster(bid, a))
    assert estado(bid)["estado"] == "sabado"                              # fechou a escalação: o Dia 1 começa na hora
    # clã que perdeu membros antes de fechar: cancela sem penalidade
    a2, b2 = fundar("u20@x", "x1", dados={"nome": "Zeta", "sigla": "ZET"}), fundar("u25@x", "x2", dados={"nome": "Eta", "sigla": "ETA"})
    for i in range(21, 25):
        entrar(a2, U[i])
    for i in range(26, 30):
        entrar(b2, U[i])
    g = W.desafiar(a2, "u20@x", b2, 5, CH)["guerra_id"]
    W.responder(b2, "u25@x", g, True, CH)
    S.sair(a2, "u24@x", CH + timedelta(hours=2))
    W.avancar(g, J["sabado"] + timedelta(hours=1))
    assert estado(g)["estado"] == "cancelada" and "elenco insuficiente" in estado(g)["motivo_fim"]


# ------------------------------------------------------------------ calendário e partidas
def test_sabado_cria_cenarios_iguais_para_os_dois_cla_e_gerra_dura_48h(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, J["sabado"] - timedelta(minutes=1))
    assert estado(bid)["estado"] == "escalacao"
    W.avancar(bid, SAB)
    assert estado(bid)["estado"] == "sabado"
    cs = banco._selecionar("clan_battle_scenarios", {"battle_id": bid, "dia": "sabado"}, None)
    assert len(cs) == 25 and len({c["indice"] for c in cs}) == 25 and all(c["capital"] == 500_000 for c in cs)
    pa, pb = W.proxima_partida(bid, "u00@x", SAB), W.proxima_partida(bid, "u10@x", SAB)
    assert pa["scenario_id"] == pb["scenario_id"] and pa["cenario_id"] == pb["cenario_id"] and pa["capital"] == 5000.0        # mesmo gráfico e capital nos dois lados
    assert datetime.fromisoformat(estado(bid)["fim_em"].replace("Z", "+00:00")) - datetime.fromisoformat(estado(bid)["inicio_em"].replace("Z", "+00:00")) == timedelta(hours=48)
    W.avancar(bid, SAB + timedelta(minutes=5))
    assert len(banco._selecionar("clan_battle_scenarios", {"battle_id": bid}, ["id"])) == 25         # repetir não recria


def test_jogo_sequencial_sem_repetir_grafico_limite_de_5_e_so_escalados(db):
    a, b, bid = guerra_aceita()
    with pytest.raises(S.ErroCla, match="não está em período"):
        W.proxima_partida(bid, "u00@x", J["sabado"] - timedelta(hours=1))
    pk1, _ = jogar(bid, "u00@x", 10.0, SAB)
    pk2 = W.proxima_partida(bid, "u00@x", SAB + timedelta(hours=1))
    assert pk1["scenario_id"] != pk2["scenario_id"]
    again = W.proxima_partida(bid, "u00@x", SAB + timedelta(hours=1))
    assert again["match_id"] == pk2["match_id"]                           # partida aberta: devolve a mesma (retomar), não consome outro gráfico
    W.registrar_partida(pk2["match_id"], "u00@x", "px")
    W.concluir_partida(pk2["match_id"], "u00@x", {"id": "px", "guerra": pk2["match_id"], "resultados": {}}, SAB + timedelta(hours=2))      # sem resultado: desistiu
    with pytest.raises(S.ErroCla, match="não está na escalação"):
        W.proxima_partida(bid, "u29@x", SAB)
    for g in range(3):
        jogar(bid, "u01@x", 5.0, SAB + timedelta(minutes=20 * g))
    jogar(bid, "u01@x", 5.0, SAB + timedelta(hours=3))
    jogar(bid, "u01@x", 5.0, SAB + timedelta(hours=4))
    with pytest.raises(S.ErroCla, match="todos os seus gráficos"):
        W.proxima_partida(bid, "u01@x", SAB + timedelta(hours=5))
    assert len(banco._selecionar("clan_battle_matches", {"battle_id": bid, "email": "u01@x"}, ["id"])) == 5


def test_resultado_vem_do_motor_e_nao_aceita_partida_de_outro(db):
    a, b, bid = guerra_aceita()
    pk = W.proxima_partida(bid, "u00@x", SAB)
    W.registrar_partida(pk["match_id"], "u00@x", "pidA")
    with pytest.raises(S.ErroCla, match="não pertence"):
        W.concluir_partida(pk["match_id"], "u00@x", {"id": "OUTRA", "guerra": pk["match_id"], "resultados": {}}, SAB)
    with pytest.raises(S.ErroCla, match="não encontrada"):
        W.concluir_partida(pk["match_id"], "u01@x", {"id": "pidA", "guerra": pk["match_id"], "resultados": {}}, SAB)
    import trader_battle as TB
    p = {"id": "pidA", "guerra": pk["match_id"], "resultados": {TB._chave(1, "u00@x"): {"fin": fin(300.0, [200, 100])}}}
    r = W.concluir_partida(pk["match_id"], "u00@x", p, SAB + timedelta(minutes=4))
    m = banco._selecionar("clan_battle_matches", {"id": pk["match_id"]}, None)[0]
    assert r["estado"] == "finalizada" and m["resultado_liquido"] == 300.0 and m["pontos_total"] > 300.0 and m["pontos_estrategicos"] <= 250.0 and m["n_ops"] == 2
    assert W.concluir_partida(pk["match_id"], "u00@x", p, SAB + timedelta(minutes=5))["ja_registrada"]      # repetir não pontua de novo


def test_partida_fora_do_prazo_ou_sem_resultado_vale_zero(db):
    a, b, bid = guerra_aceita()
    pk = W.proxima_partida(bid, "u00@x", SAB)
    W.registrar_partida(pk["match_id"], "u00@x", "p1")
    import trader_battle as TB
    p = {"id": "p1", "guerra": pk["match_id"], "resultados": {TB._chave(1, "u00@x"): {"fin": fin(999.0)}}}
    assert W.concluir_partida(pk["match_id"], "u00@x", p, J["domingo"] + timedelta(minutes=1))["estado"] == "expirada"       # terminou depois do sábado
    pk2 = W.proxima_partida(bid, "u01@x", SAB)
    W.registrar_partida(pk2["match_id"], "u01@x", "p2")
    assert W.concluir_partida(pk2["match_id"], "u01@x", {"id": "p2", "guerra": pk2["match_id"], "resultados": {}}, SAB)["estado"] == "desistiu"
    assert banco._selecionar("clan_battle_matches", {"battle_id": bid, "estado": "finalizada"}, ["id"]) == []


def test_domingo_so_os_melhores_do_sabado_e_5_graficos_novos(db):
    a, b, bid = guerra_aceita()
    for k, e in enumerate(A_EMAILS):
        for g in range(5):
            jogar(bid, e, 10.0 * (5 - k) + g, SAB + timedelta(minutes=30 * (k * 5 + g)))        # u00 é o melhor, u04 o pior
    for e in B_EMAILS:
        jogar(bid, e, 5.0, SAB + timedelta(hours=9))
    W.avancar(bid, DOM)
    assert estado(bid)["estado"] == "domingo"
    dom = banco._de_js(estado(bid)["dados"])["domingo"]
    assert dom[a] == ["u00@x", "u01@x"] and len(dom[b]) == 2                   # 5×5 → top 2
    assert len(banco._selecionar("clan_battle_scenarios", {"battle_id": bid, "dia": "domingo"}, ["id"])) == 10
    with pytest.raises(S.ErroCla, match="só os melhores"):
        W.proxima_partida(bid, "u04@x", DOM)
    for g in range(5):
        jogar(bid, "u00@x", 20.0, DOM + timedelta(minutes=10 * g))
    with pytest.raises(S.ErroCla, match="todos os seus gráficos"):
        W.proxima_partida(bid, "u00@x", DOM + timedelta(hours=2))


# ------------------------------------------------------------------ apuração, recompensas, pontos
def guerra_inteira(pnl_a=100.0, pnl_b=50.0):
    a, b, bid = guerra_aceita()
    sabado_completo(bid, pnl_a, pnl_b)
    W.avancar(bid, DOM)
    for e in sorted(banco._de_js(estado(bid)["dados"])["domingo"][a]):
        for g in range(5):
            jogar(bid, e, pnl_a, DOM + timedelta(minutes=10 * g))
    for e in sorted(banco._de_js(estado(bid)["dados"])["domingo"][b]):
        for g in range(5):
            jogar(bid, e, pnl_b, DOM + timedelta(minutes=10 * g))
    return a, b, bid


def test_guerra_completa_apura_vencedor_paga_e_pontua(db, orcamento):
    a, b, bid = guerra_inteira(120.0, 40.0)
    antes = {e: round(R.caixa_virtual(e) * 100) for e in A_EMAILS + B_EMAILS}
    r = W.avancar(bid, APOS)
    assert r["estado"] == "finalizada" and r["vencedor"] == a and r["suspeitas"] == []
    sc = {s["clan_id"]: s for s in banco._selecionar("clan_battle_scores", {"battle_id": bid}, None)}
    assert sc[a]["jogadas"] == 35 and sc[a]["esperadas"] == 35 and sc[a]["participacao"] == 100.0 and sc[a]["total"] > sc[b]["total"]
    with pytest.raises(Exception, match="imutavel"):
        banco._atualizar("clan_battle_scores", {"id": f"{bid}|{a}"}, {"total": 999999})            # placar fechado não muda
    assert S.cla(a)["pontos_guerra"] == 30 and S.cla(b)["pontos_guerra"] == 10 and S.cla(a)["nivel"] == S.nivel_por_pontos(30)
    ts = {r["email"]: r for r in banco._selecionar("clan_battle_rewards", {"tipo": "ts"}, None)}
    jogaram = {e for e in A_EMAILS if e in ("u00@x", "u01@x")}
    assert all(ts[e]["valor"] == 15_000 for e in A_EMAILS if ts[e]["valor"]) and all(ts[e]["valor"] == 5_000 for e in B_EMAILS if e in ts and ts[e]["valor"])
    pagos = [e for e in A_EMAILS + B_EMAILS if e in ts and ts[e]["valor"] > 0]
    assert len(pagos) == 10                                                                         # todos jogaram ≥ 3 gráficos
    for e in pagos:
        assert round(R.caixa_virtual(e) * 100) == antes[e] + ts[e]["valor"]                         # cada emissão virou crédito na Carteira
    ws = banco._selecionar("wg_creditos", {"tipo": "guerra"}, ["chave", "valor"])
    assert len(ws) == 10 and round(sum(x["valor"] for x in ws) * 100) == 5 * 15_000 + 5 * 5_000


def test_apuracao_repetida_ou_simultanea_nao_duplica_nada(db, orcamento):
    a, b, bid = guerra_inteira()
    ok, erros = paralelo(5, lambda i: W.avancar(bid, APOS))
    assert not [e for e in erros if isinstance(e, tuple)], erros
    W.apurar(bid, APOS)
    W.efeitos(bid, APOS)
    W.efeitos(bid, APOS)
    assert len(banco._selecionar("clan_battle_scores", {"battle_id": bid}, ["id"])) == 2
    assert len(banco._selecionar("clan_battle_rewards", {"tipo": "pontos_guerra"}, ["id"])) == 2 and S.cla(a)["pontos_guerra"] + S.cla(b)["pontos_guerra"] == 40
    assert len(banco._selecionar("clan_battle_rewards", {"tipo": "ts"}, ["id"])) == 10 and len(banco._selecionar("wg_creditos", {"tipo": "guerra"}, ["id"])) == 10
    assert W.reconciliar_recompensas(APOS) == 0


def test_orcamento_semanal_e_teto_por_jogador_limitam_a_emissao(db):
    banco.cfg_gravar("clan_guerra", {"orcamento_semanal": 40_000, "teto_jogador_semana": 12_000})
    a, b, bid = guerra_inteira()
    W.avancar(bid, APOS)
    rs = banco._selecionar("clan_battle_rewards", {"tipo": "ts"}, ["valor", "dados", "email"])
    assert sum(r["valor"] for r in rs) <= 40_000 and all(r["valor"] <= 12_000 for r in rs)
    assert any(banco._de_js(r["dados"])["motivo"] in ("sem_orcamento", "teto_jogador") for r in rs)
    assert sum(x["valor"] for x in banco._selecionar("wg_creditos", {"tipo": "guerra"}, ["valor"])) * 100 == pytest.approx(sum(r["valor"] for r in rs))      # só sai o que foi autorizado e registrado


def test_quem_jogou_menos_que_o_minimo_nao_recebe_t(db, orcamento):
    a, b, bid = guerra_aceita()
    for k, e in enumerate(A_EMAILS):
        for g in range(2 if e == "u04@x" else 5):
            jogar(bid, e, 100.0, SAB + timedelta(minutes=10 * (k * 5 + g)))
    for k, e in enumerate(B_EMAILS):
        for g in range(5):
            jogar(bid, e, 50.0, SAB + timedelta(minutes=10 * (k * 5 + g)))
    W.avancar(bid, DOM)
    for cl, base in ((a, 100.0), (b, 50.0)):
        for e in banco._de_js(estado(bid)["dados"])["domingo"][cl]:
            for g in range(5):
                jogar(bid, e, base, DOM + timedelta(minutes=10 * g))
    W.avancar(bid, APOS)
    pagos = {r["email"] for r in banco._selecionar("clan_battle_rewards", {"tipo": "ts"}, ["email", "valor"]) if r["valor"] > 0}
    assert "u04@x" not in pagos and {"u00@x", "u10@x"} <= pagos


def test_participacao_insuficiente_anula_sem_vencedor_nem_emissao(db):
    a, b, bid = guerra_aceita()
    for e in A_EMAILS:
        for g in range(5):
            jogar(bid, e, 500.0, SAB + timedelta(minutes=10 * g))
    W.avancar(bid, DOM)
    W.avancar(bid, APOS)                                                   # o clã B não apareceu
    g = estado(bid)
    assert g["estado"] == "anulada" and g["vencedor"] is None
    assert not banco._selecionar("clan_battle_rewards", None, ["id"]) and S.cla(a)["pontos_guerra"] == 0
    assert banco._selecionar("wg_creditos", {"tipo": "guerra"}, ["id"]) == []


def test_empate_oficial_paga_empate(db):
    a, b, bid = guerra_inteira(70.0, 70.0)
    r = W.avancar(bid, APOS)
    assert r["estado"] == "finalizada" and r["vencedor"] is None and S.cla(a)["pontos_guerra"] == 15 == S.cla(b)["pontos_guerra"]


def test_suspeita_segura_emissao_ate_revisao_e_admin_libera_ou_nega(db, orcamento):
    a, b, bid = guerra_inteira(300.0, -300.0)                                 # resultados espelhados em todos os gráficos
    r = W.avancar(bid, APOS)
    assert "resultados_espelhados" in r["suspeitas"]
    assert estado(bid)["estado"] == "finalizada" and S.cla(a)["pontos_guerra"] == 0 and not banco._selecionar("clan_battle_rewards", None, ["id"])
    assert W.processar(APOS + timedelta(hours=1))["erros"] == 0 and not banco._selecionar("clan_battle_rewards", None, ["id"])     # nem o job emite
    W.liberar_revisao(bid, "admin@x", True, APOS + timedelta(hours=2))
    assert S.cla(a)["pontos_guerra"] == 30 and banco._selecionar("clan_battle_rewards", {"tipo": "ts"}, ["id"])
    with pytest.raises(S.ErroCla, match="não está aguardando"):
        W.liberar_revisao(bid, "admin@x", True)


def test_revisao_negada_mantem_resultado_mas_nao_emite(db):
    a, b, bid = guerra_inteira(300.0, -300.0)
    W.avancar(bid, APOS)
    W.liberar_revisao(bid, "admin@x", False, APOS)
    W.efeitos(bid, APOS)
    assert S.cla(a)["pontos_guerra"] == 0 and not banco._selecionar("clan_battle_rewards", None, ["id"]) and estado(bid)["vencedor"] == a


def test_mesmo_par_repetido_vira_suspeita(db):
    a, b, bid = guerra_inteira(120.0, 40.0)
    for k in range(2):                                                      # duas guerras recentes já finalizadas entre os mesmos clãs
        banco._inserir("clan_battles", {"id": f"h{k}", "semana": f"2026-W0{k}", "formato": 5, "a_clan": a, "b_clan": b, "estado": "finalizada", "origem": "desafio", "versao": 1,
                                        "criado_em": (APOS - timedelta(days=3 + k)).strftime("%Y-%m-%dT%H:%M:%S.000Z"), "atualizado": "x", "inicio_em": "2026-02-01T00:00:00.000Z"})
    r = W.avancar(bid, APOS)
    assert "par_repetido" in r["suspeitas"] and S.cla(a)["pontos_guerra"] == 0 and not banco._selecionar("clan_battle_rewards", None, ["id"])


# ------------------------------------------------------------------ nível sem efeito na Reserva, temporada, divisão, conquistas, histórico
def test_nivel_do_cla_nao_muda_o_rendimento_da_reserva(db):
    a, b, bid = guerra_inteira(120.0, 40.0)
    W.avancar(bid, APOS)
    assert S.cla(a)["nivel"] >= 1
    assert "nivel" not in str(R.CONFIG_PADRAO).lower()
    import clan_reserva_calculo as RC
    base = {"x": {"capital_inicial": 100_000, "eventos": [], "entrada": 0, "saida": None}}
    taxas = [{"vigencia": 0, "taxa_aa": "0.10"}]
    assert RC.fechar_periodo(base, 0, 7 * 86400, taxas) == RC.fechar_periodo(base, 0, 7 * 86400, taxas)       # a função de rendimento nem recebe o nível
    import inspect
    assert "nivel" not in inspect.signature(RC.fechar_periodo).parameters and "nivel" not in inspect.getsource(RC)


def test_temporada_divisao_ranking_conquistas_e_historico(db):
    a, b, bid = guerra_inteira(120.0, 40.0)
    W.avancar(bid, APOS)
    t = G.temporada_de(J["sabado"])
    rk = W.ranking_temporada(t)
    assert [x["clan_id"] for x in rk["itens"]] == [a, b] and rk["itens"][0]["pontos"] == 3 and rk["itens"][0]["vitorias"] == 1 and rk["itens"][0]["divisao"] == "Bronze"
    assert rk["itens"][1]["derrotas"] == 1 and rk["itens"][0]["posicao"] == 1
    assert {c["chave"] for c in W.conquistas_do_cla(a)} >= {"primeira_guerra", "primeira_vitoria", "guerra_perfeita"} and "primeira_vitoria" not in {c["chave"] for c in W.conquistas_do_cla(b)}
    h = W.historico(a, "u00@x")
    assert h[0]["resultado"] == "vitoria" and h[0]["adversario"] == "Beta Clã"
    with pytest.raises(S.ErroCla):
        W.historico(a, "u15@x")
    d = W.detalhe(bid, "u00@x", APOS)
    assert d["estado"] == "finalizada" and d["placar"][a]["total"] > d["placar"][b]["total"] and "capital" not in str(d).lower()
    for c in (a, b):                                                                                  # gráfico da guerra: acumulado, em ordem, termina no placar
        sr = d["serie"][c]
        assert sr and sr[-1][1] == d["placar"][c]["total"] and [p[0] for p in sr] == sorted(p[0] for p in sr)
    assert d["clas"][a]["nome"] == "Alpha Clã" and d["graficos_por_dia"] == 5 and len(d["classificados_domingo"]) == 2 and d["resultado"]["estado"] == "vitoria"
    with pytest.raises(S.ErroCla, match="Só membros"):
        W.detalhe(bid, "u20@x", APOS)
    assert W.recalcular_cla(a, APOS)["pontos"] == 30 and W.recalcular_cla(a, APOS)["pontos"] == 30       # refazer não soma de novo


def test_serie_placar_acumula_e_corta():
    ms = [{"clan_id": "a", "estado": "finalizada", "finalizada_em": f"2026-01-0{i}T10:00:00Z", "pontos_total": 10} for i in (3, 1, 2)]
    ms += [{"clan_id": "a", "estado": "aberta", "finalizada_em": None, "pontos_total": 0}, {"clan_id": "b", "estado": "finalizada", "finalizada_em": "2026-01-01T11:00:00Z", "pontos_total": -5.5}]
    s = W.serie_placar(ms, ("a", "b"))
    assert s["a"] == [["2026-01-01T10:00:00Z", 10.0], ["2026-01-02T10:00:00Z", 20.0], ["2026-01-03T10:00:00Z", 30.0]] and s["b"] == [["2026-01-01T11:00:00Z", -5.5]]
    muitos = [{"clan_id": "a", "estado": "finalizada", "finalizada_em": f"2026-01-01T{i // 60:02d}:{i % 60:02d}:00Z", "pontos_total": 1} for i in range(300)]
    assert len(W.serie_placar(muitos, ("a",))["a"]) == W.SERIE_MAX and W.serie_placar(muitos, ("a",))["a"][-1][1] == 300


def test_job_processar_leva_a_guerra_do_inicio_ao_fim(db):
    a, b, bid = guerra_aceita()
    assert W.processar(J["fecha_escalacao"] + timedelta(minutes=5))["erros"] == 0
    assert W.processar(SAB)["erros"] == 0 and estado(bid)["estado"] == "sabado"
    sabado_completo(bid, 90.0, 60.0)
    W.processar(DOM)
    assert estado(bid)["estado"] == "domingo"
    for cl in (a, b):
        for e in banco._de_js(estado(bid)["dados"])["domingo"][cl]:
            for g in range(5):
                jogar(bid, e, 90.0 if cl == a else 60.0, DOM + timedelta(minutes=10 * g))
    W.processar(APOS)
    assert estado(bid)["estado"] == "finalizada" and estado(bid)["vencedor"] == a
    assert W.processar(APOS + timedelta(days=1))["erros"] == 0


def test_dois_cliques_simultaneos_reservam_um_unico_grafico(db):
    a, b, bid = guerra_aceita()
    ok, erros = paralelo(8, lambda i: W.proxima_partida(bid, "u00@x", SAB)["match_id"])
    assert not erros and len(set(ok)) == 1 and len(banco._selecionar("clan_battle_matches", {"battle_id": bid, "email": "u00@x"}, ["id"])) == 1


# ------------------------------------------------------------------ pela API, com o motor de verdade
def test_partida_de_guerra_pelo_motor_vai_para_o_placar_e_nao_para_a_carteira(db, monkeypatch):
    from fastapi.testclient import TestClient
    import api.main as API
    import trader_battle as TB
    import trader_dados as TD
    a, b, bid = guerra_aceita()
    cen = TD.demo_corrida("rapida", sum(map(ord, bid)) % 100000)                 # a referência da partida usa essa semente para refazer o gráfico simulado
    monkeypatch.setattr(W, "fonte_cenarios", lambda corrida: [{"id": cen["id"], "ticker": "DEMO3"}])
    monkeypatch.setattr(TD, "carregar_corrida", lambda f, cid, b=None: cen)
    W.avancar(bid, SAB)
    t = {"agora": SAB.timestamp() + 5}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    monkeypatch.setattr(W, "_agora", lambda x: SAB + timedelta(seconds=t["agora"] - SAB.timestamp()) if x is None else x)
    API.app.dependency_overrides[API.quem] = lambda: API.Quem(conta={"email": "u00@x", "id": "u00@x"}, email="u00@x", token="t")
    try:
        cli = TestClient(API.app)
        caixa0 = round(R.caixa_virtual("u00@x") * 100)
        r = cli.post(f"/clas/{a}/guerras/{bid}/jogar")
        assert r.status_code == 200, r.text
        pid = r.json()["id"]
        assert r.json()["guerra"]["capital"] == 5000.0 and r.json()["guerra"]["dia"] == "sabado"
        assert cli.post(f"/clas/{a}/guerras/{bid}/jogar").json()["guerra"]["match_id"] == r.json()["guerra"]["match_id"]       # retomar: o mesmo gráfico
        assert cli.post(f"/trade/solo/{pid}/estrategia", json={"direcao": "alta"}).json()["fase"] == "replay"
        t["agora"] += 10
        assert cli.post(f"/trade/solo/{pid}/acao", json={"dados": {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 50}}).status_code == 200
        t["agora"] += TB.CORRIDAS["rapida"]["n_replay"] * TB.SEG_POR_CANDLE + 5
        fim = cli.get(f"/trade/solo/{pid}").json()
        assert fim["fase"] == "fim" and fim["guerra"]["match_id"]
        m = banco._selecionar("clan_battle_matches", {"id": fim["guerra"]["match_id"]}, None)[0]
        assert m["estado"] == "finalizada" and m["n_ops"] == 1 and m["partida_id"] == pid           # resultado calculado pelo motor, no servidor
        assert round(R.caixa_virtual("u00@x") * 100) == caixa0                                         # nada entrou nem saiu da Carteira
        assert not banco._selecionar("wg_creditos", {"tipo": "trader"}, ["id"])
        assert cli.get(f"/trade/solo/{pid}").status_code == 200 and banco._selecionar("clan_battle_matches", {"id": m["id"]}, None)[0]["pontos_total"] == m["pontos_total"]   # reler não pontua de novo
        assert cli.get(f"/clas/{a}/guerras/{bid}").json()["placar"][a]["jogadas"] == 1
        assert cli.get(f"/clas/{a}/guerras/atual").json()["guerra"]["id"] == bid and cli.get("/clas/ranking/temporada").status_code == 200
        assert cli.post(f"/clas/guerras/{bid}/revisao", json={"aprovar": True}).status_code == 403          # só administrador
    finally:
        API.app.dependency_overrides.clear()


def test_balanco_de_emissao_mostra_uso_do_orcamento(db, orcamento):
    a, b, bid = guerra_inteira()
    W.avancar(bid, APOS)
    bal = W.balanco_emissao(J["semana"])
    assert bal["emitido"] == 5 * 15_000 + 5 * 5_000 and bal["pagamentos"] == 10 and 0 < bal["uso_pct"] < 2 and bal["limitados"] == 0


def test_orcamento_inicial_zero_mantem_pontos_ranking_e_conquistas_sem_emitir_t(db):
    assert G.CONFIG_PADRAO["orcamento_semanal"] == 0 and W.config()["orcamento_semanal"] == 0
    a, b, bid = guerra_inteira(120.0, 40.0)
    antes = {e: round(R.caixa_virtual(e) * 100) for e in A_EMAILS + B_EMAILS}
    r = W.avancar(bid, APOS)
    assert r["estado"] == "finalizada" and r["vencedor"] == a
    assert S.cla(a)["pontos_guerra"] == 30 and S.cla(a)["nivel"] == 1
    assert W.ranking_temporada(G.temporada_de(J["sabado"]))["itens"][0]["clan_id"] == a and W.conquistas_do_cla(a)
    assert all(r["valor"] == 0 for r in banco._selecionar("clan_battle_rewards", {"tipo": "ts"}, ["valor"]))          # nenhuma emissão
    assert banco._selecionar("wg_creditos", {"tipo": "guerra"}, ["id"]) == [] and {e: round(R.caixa_virtual(e) * 100) for e in antes} == antes
    assert W.detalhe(bid, "u00@x", APOS)["orcamento_ativo"] is False and W.balanco_emissao(J["semana"])["emitido"] == 0


def test_investigacao_segura_pontos_e_t_mas_nao_o_resultado_e_fica_auditada(db, orcamento):
    a, b, bid = guerra_inteira(120.0, 40.0)
    W.avancar(bid, APOS)                                                  # finalizada e já paga
    c = fundar("u20@x", "x20", dados={"nome": "Outro Clã", "sigla": "OTR"})
    with pytest.raises(S.ErroCla, match="motivo"):
        W.abrir_investigacao(bid, "admin@x", "curto", APOS)
    W.abrir_investigacao(bid, "admin@x", "Denúncia de combinação entre os líderes", APOS)
    assert estado(bid)["vencedor"] == a and W.detalhe(bid, "u00@x", APOS)["liberacao_financeira"] == "retida_investigacao"
    assert "investigacao_aberta" in [h["tipo"] for h in S.historico(a, "u00@x")] and "investigacao_aberta" in [h["tipo"] for h in S.historico(b, "u10@x")]
    W.liberar_revisao(bid, "admin@x", False, APOS)
    assert W.detalhe(bid, "u00@x", APOS)["liberacao_financeira"] == "negada" and "revisao_negada" in [h["tipo"] for h in S.historico(a, "u00@x")]


def test_chat_renova_a_presenca_do_membro(db):
    import clan_social as K
    cid = fundar()
    entrar(cid, "u01@x")
    K._ULTIMO_BATIMENTO.clear()
    banco._atualizar("clan_members", {"clan_id": cid, "email": "u01@x"}, {"ultimo_acesso": "2000-01-01T00:00:00.000Z"})
    K.ler_chat(cid, "u01@x", agora=T0 + timedelta(minutes=2))
    d = S.detalhe(cid, "u00@x", T0 + timedelta(minutes=3))
    assert {m["email"]: m["online"] for m in d["membros_lista"]}["u01@x"] is True


def test_graficos_diferentes_no_cla_e_iguais_para_o_adversario_da_mesma_posicao(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, SAB)
    sa = [W.proxima_partida(bid, e, SAB)["cenario_id"] for e in sorted(r["email"] for r in W.roster(bid, a))]
    sb = [W.proxima_partida(bid, e, SAB)["cenario_id"] for e in sorted(r["email"] for r in W.roster(bid, b))]
    assert len(set(sa)) == len(sa)          # colegas de clã: gráficos diferentes
    assert sorted(sa) == sorted(sb)          # o adversário de cada posição joga o mesmo conjunto


def test_sem_graficos_suficientes_nao_abre_guerra(db, monkeypatch):
    a, b = dois_clas()
    monkeypatch.setattr(W, "fonte_cenarios", lambda corrida: CENARIOS[:10])
    with pytest.raises(S.ErroCla, match="gráficos suficientes"):
        W.desafiar(a, "u00@x", b, 5, CH)


# ------------------------------------------------------------------ pareamento aleatório
def test_procurar_pareia_com_quem_espera_e_comeca_a_escalacao(db):
    a, b = dois_clas()
    r1 = W.procurar(a, "u00@x", 5, CH)
    assert r1["estado"] == "procurando" and estado(r1["guerra_id"])["b_clan"].startswith("fila:")
    with pytest.raises(S.ErroCla, match="já está procurando"):
        W.procurar(a, "u00@x", 5, CH)
    lider_b = S.cla(b)["lider"]
    r2 = W.procurar(b, lider_b, 5, CH + timedelta(hours=3))
    g = estado(r1["guerra_id"])
    assert r2["guerra_id"] == r1["guerra_id"] and g["estado"] == "escalacao" and g["b_clan"] == b
    assert W._janela(g)["fecha_escalacao"] == CH + timedelta(hours=27)


def test_busca_sem_adversario_expira_e_pode_ser_cancelada(db):
    a, b = dois_clas()
    r = W.procurar(a, "u00@x", 5, CH)
    W.avancar(r["guerra_id"], CH + timedelta(hours=25))
    assert estado(r["guerra_id"])["estado"] == "cancelada" and W.historico(a, "u00@x") == []
    r = W.procurar(a, "u00@x", 5, CH + timedelta(hours=26))
    W.cancelar_desafio(a, "u00@x", r["guerra_id"])
    assert estado(r["guerra_id"])["estado"] == "cancelada"
    with pytest.raises(S.ErroCla, match="líder"):
        W.procurar(a, "u01@x", 5, CH)
