"""Hub da guerra (consultas), investigação administrativa pelo papel efetivo, decisões auditadas e Reserva desligada no contrato da API."""
from datetime import timedelta

import pytest

import banco
import clan_guerra as W
import clan_servico as S
import contas
from test_clan_guerra import A_EMAILS, APOS, CENARIOS, J, SAB, estado, guerra_aceita, guerra_inteira  # noqa: F401
from test_clan_guerra_correcoes import como
from test_clan_servico import DIA, T0, U, db, entrar, fundar, paralelo  # noqa: F401


@pytest.fixture(autouse=True)
def cenarios(monkeypatch):
    monkeypatch.setattr(W, "fonte_cenarios", lambda corrida: CENARIOS)


def contar(fn):
    n = {"q": 0}
    nomes = ("_selecionar", "_selecionar_todos", "_inserir", "_atualizar", "_atualizar_n", "_apagar_n")
    orig = {k: getattr(banco, k) for k in nomes}

    def env(k):
        def f(*a, **kw):
            n["q"] += 1
            return orig[k](*a, **kw)
        return f
    for k in nomes:
        setattr(banco, k, env(k))
    try:
        fn()
    finally:
        for k, v in orig.items():
            setattr(banco, k, v)
    return n["q"]


def test_hub_usa_poucas_consultas_em_cada_fase(db):
    a, b, bid = guerra_aceita()
    fase = {}
    fase["escalação"] = contar(lambda: W.guerra_atual(a, "u00@x", J["fecha_escalacao"] - timedelta(hours=3)))
    W.avancar(bid, SAB)
    fase["sábado"] = contar(lambda: W.guerra_atual(a, "u00@x", SAB + timedelta(hours=1)))
    from test_clan_guerra import jogar
    jogar(bid, "u00@x", 50.0, SAB + timedelta(hours=2))
    fase["sábado com partidas"] = contar(lambda: W.guerra_atual(a, "u00@x", SAB + timedelta(hours=3)))
    print("CONSULTAS DO HUB:", fase)
    assert all(v <= 8 for v in fase.values()), fase                          # ANTES da correção: 16 a 18 por atualização


def test_hub_sem_guerra_custa_pouco_e_resposta_e_a_mesma(db):
    a, b, bid = guerra_aceita()
    d1 = W.guerra_atual(a, "u00@x", SAB + timedelta(hours=1))                # na 1ª chamada o calendário avança (cria os gráficos do sábado)
    d2 = W.guerra_atual(a, "u00@x", SAB + timedelta(hours=1))
    assert d1 == d2 and d1["estado"] == "sabado" and d1["clas"][a]["nome"] and d1["placar"][a]["jogadas"] == 0
    fundar("u20@x", "x20", dados={"nome": "Livre Clã", "sigla": "LIV"})
    assert W.guerra_atual(S.meu_cla("u20@x")["clan_id"], "u20@x", SAB) is None


def test_hub_em_virada_de_fase_com_leituras_simultaneas_avanca_uma_vez(db):
    a, b, bid = guerra_aceita()
    ok, erros = paralelo(8, lambda i: W.guerra_atual(a if i % 2 else b, "u00@x" if i % 2 else "u10@x", SAB + timedelta(seconds=1)))
    assert not [e for e in erros if isinstance(e, tuple)], erros
    assert estado(bid)["estado"] == "sabado" and len(banco._selecionar("clan_battle_scenarios", {"battle_id": bid}, ["id"])) == 25


def test_investigacao_pelo_admin_dos_secrets_retem_e_a_decisao_fica_auditada(db, monkeypatch):
    monkeypatch.setattr(contas, "admins_dos_secrets", lambda: ["chefe@x"])
    banco.cfg_gravar("clan_guerra", {"orcamento_semanal": 10_000_000})
    a, b, bid = guerra_inteira(120.0, 40.0)
    W.avancar(bid, APOS)
    pontos = S.cla(a)["pontos_guerra"]
    assert pontos == 30
    corpo = {"motivo": "Denúncia de combinação entre líderes"}
    assert como("comum@x").post(f"/clas/guerras/{bid}/investigar", json=corpo).status_code == 403
    r = como("chefe@x").post(f"/clas/guerras/{bid}/investigar", json=corpo)
    assert r.status_code == 200 and W.detalhe(bid, "u00@x", APOS)["liberacao_financeira"] == "retida_investigacao"
    assert estado(bid)["vencedor"] == a                                      # resultado esportivo intacto
    tipos = [h["tipo"] for h in S.historico(a, "u00@x")]
    assert "investigacao_aberta" in tipos
    with pytest.raises(Exception, match="imutavel"):                         # a trilha do clã não pode ser reescrita
        banco._atualizar("clan_history", {"clan_id": a}, {"tipo": "x"})
    assert como("chefe@x").post(f"/clas/guerras/{bid}/revisao", json={"aprovar": False}).status_code == 200
    assert "revisao_negada" in [h["tipo"] for h in S.historico(a, "u00@x")] and W.detalhe(bid, "u00@x", APOS)["liberacao_financeira"] == "negada"
    W.processar(APOS + timedelta(hours=3))
    assert S.cla(a)["pontos_guerra"] == pontos                               # negada: nada novo é liberado
    assert como("chefe@x").post(f"/clas/guerras/{bid}/revisao", json={"aprovar": True}).status_code == 400   # não dá para "liberar" o que já foi decidido por revisão


def test_api_da_reserva_informa_que_a_emissao_esta_desligada_por_padrao(db):
    cid = fundar()
    r = como("u00@x").get(f"/clas/{cid}/reserva").json()
    assert r["minha"]["config"]["emissao_ativa"] is False and r["minha"]["config"]["ligada"] is True
