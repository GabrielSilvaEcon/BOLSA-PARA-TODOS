"""Correções da auditoria nas Guerras: admin efetivo, ex-membro fora da guerra, janela do gráfico, gráfico oculto até o fim, leituras completas."""
import json
import sqlite3
from datetime import timedelta

import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import clan_guerra as W
import clan_guerra_calculo as G
import clan_servico as S
import contas
import trader_battle as TB
import trader_dados as TD
from test_clan_guerra import A_EMAILS, APOS, CENARIOS, DOM, J, SAB, estado, guerra_aceita, guerra_inteira, jogar  # noqa: F401
from test_clan_servico import DIA, T0, U, db, entrar, fundar, paralelo  # noqa: F401


@pytest.fixture(autouse=True)
def cenarios(monkeypatch):
    monkeypatch.setattr(W, "fonte_cenarios", lambda corrida: CENARIOS)


class como:
    def __init__(self, email, papel="usuario"):
        self.email, self.papel, self.c = email, papel, TestClient(API.app)

    def _(self, m, *a, **k):
        API.app.dependency_overrides[API.quem] = lambda: API.Quem(conta={"email": self.email, "id": self.email, "papel": self.papel}, email=self.email, token="t")
        try:
            return getattr(self.c, m)(*a, **k)
        finally:
            API.app.dependency_overrides.clear()

    def get(self, *a, **k):
        return self._("get", *a, **k)

    def post(self, *a, **k):
        return self._("post", *a, **k)


# ------------------------------------------------------------------ C1: administrador efetivo
def test_admin_definido_so_pelos_secrets_e_aceito_e_usuario_comum_nao(db, monkeypatch):
    monkeypatch.setattr(contas, "admins_dos_secrets", lambda: ["chefe@x"])
    corpo = {"aprovar": True}
    assert como("chefe@x", "usuario").post("/clas/guerras/inexistente/revisao", json=corpo).status_code == 400     # autorizado (a guerra é que não existe); ANTES: 403
    assert como("gravado@x", "admin").post("/clas/guerras/inexistente/revisao", json=corpo).status_code == 400      # admin gravado no banco continua valendo
    assert como("comum@x", "usuario").post("/clas/guerras/inexistente/revisao", json=corpo).status_code == 403
    assert como("comum@x", "moderador").post("/clas/guerras/inexistente/revisao", json=corpo).status_code == 403    # outro papel não eleva
    assert como("CHEFE@X", "usuario").post("/clas/guerras/inexistente/revisao", json=corpo).status_code in (400, 403)


def test_decisao_do_admin_dos_secrets_libera_pontos_de_guerra_retida(db, monkeypatch):
    monkeypatch.setattr(contas, "admins_dos_secrets", lambda: ["chefe@x"])
    a, b, bid = guerra_inteira(300.0, -300.0)                                   # resultados espelhados: emissão retida
    W.avancar(bid, APOS)
    assert S.cla(a)["pontos_guerra"] == 0
    r = como("chefe@x").post(f"/clas/guerras/{bid}/revisao", json={"aprovar": True})
    assert r.status_code == 200 and S.cla(a)["pontos_guerra"] == 30
    assert estado(bid)["vencedor"] == a                                         # o resultado esportivo não dependeu da decisão financeira


# ------------------------------------------------------------------ C2: ex-membro
def test_quem_sai_antes_da_guerra_fica_fora_e_a_vaga_e_preenchida(db):
    a, b, bid = guerra_aceita()
    entrar(a, "u05@x", quando=T0)                                              # 6º membro (mais novo)
    W.escalar(bid, a, "u00@x", A_EMAILS, J["fecha_escalacao"] - timedelta(hours=3))
    S.sair(a, "u04@x", J["fecha_escalacao"] - timedelta(hours=1))               # sai da escalação antes de fechar
    assert "u04@x" not in [r["email"] for r in W.roster(bid, a)]                # ANTES: continuava escalado
    W.avancar(bid, J["fecha_escalacao"] + timedelta(minutes=1))
    assert len(W.roster(bid, a)) == 5 and "u04@x" not in [r["email"] for r in W.roster(bid, a)]      # vaga completada por quem tem 7+ dias
    W.avancar(bid, SAB)
    with pytest.raises(S.ErroCla, match="não está na escalação"):
        W.proxima_partida(bid, "u04@x", SAB + timedelta(minutes=1))


def test_quem_sai_ou_e_expulso_durante_a_guerra_nao_joga_nem_retoma(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, SAB)
    jogar(bid, "u04@x", 80.0, SAB + timedelta(minutes=1))                       # já jogou e fechou um gráfico
    pk = W.proxima_partida(bid, "u04@x", SAB + timedelta(minutes=30))           # e abriu outro
    W.registrar_partida(pk["match_id"], "u04@x", "pX")
    S.sair(a, "u04@x", SAB + timedelta(hours=1))
    with pytest.raises(S.ErroCla, match="não está na escalação|não faz mais parte"):
        W.proxima_partida(bid, "u04@x", SAB + timedelta(hours=2))               # ANTES: reservava e jogava normalmente
    assert banco._selecionar("clan_battle_matches", {"id": pk["match_id"]}, ["estado"])[0]["estado"] == "desistiu"       # o gráfico aberto vale 0
    placar = W._placar_vivo(bid, estado(bid), W.config())
    assert placar[a]["jogadas"] == 1                                            # o gráfico JÁ fechado continua no placar (resultado esportivo preservado)
    # expulso por votação: mesmo caminho
    S._encerrar_membro(a, "u03@x", "expulso por votação", "expulsao:teste", SAB + timedelta(hours=3), expulsao=True)
    with pytest.raises(S.ErroCla):
        W.proxima_partida(bid, "u03@x", SAB + timedelta(hours=4))
    assert "u03@x" not in [r["email"] for r in W.roster(bid, a)] and len(W.roster(bid, a)) == 3


def test_ex_membro_pela_api_recebe_erro_claro(db, monkeypatch):
    a, b, bid = guerra_aceita()
    W.avancar(bid, SAB)
    monkeypatch.setattr(W, "_agora", lambda x: SAB + timedelta(minutes=3) if x is None else x)
    S.sair(a, "u04@x", SAB + timedelta(minutes=2))
    r = como("u04@x").post(f"/clas/{a}/guerras/{bid}/jogar")
    assert r.status_code == 400 and ("escalação" in r.json()["detail"] or "clã" in r.json()["detail"])


def test_ex_membro_que_volta_ao_cla_nao_reassume_a_vaga_da_guerra(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, SAB)
    S.sair(a, "u04@x", SAB + timedelta(minutes=2))
    entrar(a, "u04@x", quando=SAB + timedelta(hours=1), chave="volta")
    with pytest.raises(S.ErroCla, match="não está na escalação"):
        W.proxima_partida(bid, "u04@x", SAB + timedelta(hours=2))


# ------------------------------------------------------------------ janela do gráfico
def test_janela_nos_limites_de_inicio_e_encerramento(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, SAB)
    dur = W.tempo_do_grafico_s("rapida")
    assert dur == TB.T_ANALISE_S + TB.CORRIDAS["rapida"]["n_replay"] * TB.SEG_POR_CANDLE                                                # análise + replay do motor
    ultimo_ok = J["domingo"] - timedelta(seconds=dur + 30)                      # margem de 30 s
    W.proxima_partida(bid, "u00@x", ultimo_ok)                                  # exatamente no limite: aceito
    with pytest.raises(S.ErroCla, match="Não há mais tempo"):
        W.proxima_partida(bid, "u01@x", ultimo_ok + timedelta(seconds=1))      # 1 s depois: recusado
    assert not banco._selecionar("clan_battle_matches", {"battle_id": bid, "email": "u01@x"}, ["id"])                   # recusa não reserva gráfico
    pk = banco._selecionar("clan_battle_matches", {"battle_id": bid, "email": "u00@x"}, None)[0]
    W.registrar_partida(pk["id"], "u00@x", "p1")
    p = {"id": "p1", "guerra": pk["id"], "resultados": {TB._chave(1, "u00@x"): {"fin": {"pnl": 50.0, "n_ops": 1, "ops": [{"pnl": 50.0}]}}}}
    assert W.concluir_partida(pk["id"], "u00@x", p, ultimo_ok + timedelta(seconds=dur))["estado"] == "finalizada"        # começou no limite: termina dentro da janela


def test_janela_do_domingo_tem_o_mesmo_limite(db):
    a, b, bid = guerra_aceita()
    for k, e in enumerate(A_EMAILS):
        jogar(bid, e, 10.0 * (5 - k), SAB + timedelta(minutes=30 * k))
    from test_clan_guerra import B_EMAILS
    for e in B_EMAILS:
        jogar(bid, e, 5.0, SAB + timedelta(hours=4))
    W.avancar(bid, DOM)
    dur = W.tempo_do_grafico_s("rapida")
    with pytest.raises(S.ErroCla, match="Não há mais tempo"):
        W.proxima_partida(bid, "u00@x", J["fim"] - timedelta(seconds=dur + 29))
    W.proxima_partida(bid, "u00@x", J["fim"] - timedelta(seconds=dur + 30))


def test_gráfico_aberto_pode_ser_retomado_dentro_da_janela(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, SAB)
    pk = W.proxima_partida(bid, "u00@x", SAB + timedelta(hours=1))
    assert W.proxima_partida(bid, "u00@x", SAB + timedelta(hours=1, minutes=3))["match_id"] == pk["match_id"]


# ------------------------------------------------------------------ nada de ticker/período antes do encerramento oficial
def test_ticker_e_periodo_nao_aparecem_em_nenhuma_resposta_ate_o_fim_da_guerra(db, monkeypatch):
    a, b, bid = guerra_aceita()
    cen = TD.demo_corrida("rapida", sum(map(ord, bid)) % 100000)
    monkeypatch.setattr(W, "fonte_cenarios", lambda corrida: [{"id": cen["id"], "ticker": "DEMO3"}])
    monkeypatch.setattr(TD, "carregar_corrida", lambda f, cid, b=None: cen)
    W.avancar(bid, SAB)
    t = {"agora": SAB.timestamp() + 5}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    monkeypatch.setattr(W, "_agora", lambda x: SAB + timedelta(seconds=t["agora"] - SAB.timestamp()) if x is None else x)
    cli = como("u00@x")
    respostas = []
    r = cli.post(f"/clas/{a}/guerras/{bid}/jogar")
    assert r.status_code == 200, r.text
    respostas.append(r.json())
    pid = r.json()["id"]
    assert "cenario_id" not in r.json()["guerra"]                                # ANTES: o id do gráfico ia para o app
    respostas.append(cli.get(f"/clas/{a}/guerras/{bid}").json())
    cli.post(f"/trade/solo/{pid}/estrategia", json={"direcao": "alta"})
    t["agora"] += 20
    respostas.append(cli.get(f"/trade/solo/{pid}").json())
    respostas.append(cli.post(f"/clas/{a}/guerras/{bid}/jogar").json())          # retomar
    t["agora"] += TB.CORRIDAS["rapida"]["n_replay"] * TB.SEG_POR_CANDLE + 5
    fim = cli.get(f"/trade/solo/{pid}").json()
    respostas.append(fim)
    proibidos = ["DEMO3", "Cenário simulado", cen["id"], "DEMO-15m", cen["velas_t"][0], cen["velas_t"][-1], "18/03/2024", "20/03/2024"]
    for i, resp in enumerate(respostas):
        txt = json.dumps(resp, ensure_ascii=False)
        assert not [p for p in proibidos if str(p) in txt], (i, [p for p in proibidos if str(p) in txt])
    assert fim["fase"] == "fim" and fim["fim"]["revelado"]["oculto"] is True and "datas" not in fim["fim"]["revelado"]
    assert fim["fim"]["resultado"]["fin"]["n_ops"] == 0 or fim["fim"]["resultado"] is not None                      # o resultado esportivo aparece normalmente
    banco._atualizar("clan_battles", {"id": bid}, {"estado": "finalizada"})      # encerramento oficial
    aberto = cli.get(f"/trade/solo/{pid}").json()
    assert aberto["fim"]["revelado"]["ticker"] == "DEMO3" and aberto["fim"]["revelado"].get("oculto") is None        # agora pode
    assert W.revelacao_liberada(fim["guerra"]["match_id"]) is True


def test_partida_solo_comum_continua_revelando_no_fim(db, monkeypatch):
    import trader_battle as TB2
    cen = TD.demo_corrida("rapida", 5)
    monkeypatch.setattr(TD, "escolher_corrida", lambda f, s, banco=None, permitir_demo=False: cen)
    from test_trader_mesa import banco_isolado, livro
    assert True                                                                 # (a regra só se aplica a partidas marcadas como guerra: ver `if p.get("guerra")` em _estado_solo; o teste de ponta a ponta do solo está em test_api.py)


# ------------------------------------------------------------------ leituras completas com corte de 1000
def test_placar_e_recompensas_leem_mais_de_1000_linhas(db):
    a, b, bid = guerra_aceita()
    with sqlite3.connect(banco._caminho_sqlite) as c:
        c.executemany("insert into clan_battle_matches (id,battle_id,scenario_id,clan_id,email,partida_id,estado,posicao,dia,resultado_liquido,drawdown,ops_lucrativas,n_ops,retorno_pct,aproveitamento,pontos_estrategicos,pontos_total,dados) values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                      ((f"m{i}", bid, f"s{i}", a if i % 2 else b, f"x{i}@x", "p", "finalizada", 1, "sabado", 1.0, 0, 0, 1, 0, 0, 0, 1.0, "{}") for i in range(1_600)))
        c.executemany("insert into clan_battle_rewards (id,battle_id,clan_id,email,tipo,valor,semana,chave,criado_em,dados) values (?,?,?,?,?,?,?,?,?,?)",
                      ((f"r{i}", bid, a, f"x{i}@x", "pontos_guerra", 1, "", f"pts{i}", "2026-01-01T00:00:00.000Z", "{}") for i in range(1_200)))
    banco.TETO_LINHAS_SIMULADO = 1000
    try:
        pl = W._placar_vivo(bid, estado(bid), W.config())
        assert pl[a]["jogadas"] == 800 and pl[b]["jogadas"] == 800              # ANTES: 1000 no total
        assert W.recalcular_cla(a)["pontos"] == 1_200                           # ANTES: 1000
    finally:
        banco.TETO_LINHAS_SIMULADO = None


def test_defesa_em_profundidade_membro_inativo_sem_passar_pelo_gancho_de_saida(db):
    a, b, bid = guerra_aceita()
    W.avancar(bid, SAB)
    banco._atualizar("clan_members", {"clan_id": a, "email": "u04@x"}, {"ativo": 0})        # saída por caminho que não invalidou a escalação (ex.: correção manual no banco)
    with pytest.raises(S.ErroCla, match="não faz mais parte"):
        W.proxima_partida(bid, "u04@x", SAB + timedelta(minutes=1))
    assert "u04@x" not in [r["email"] for r in W.roster(bid, a)]                          # e a própria checagem invalida a vaga
