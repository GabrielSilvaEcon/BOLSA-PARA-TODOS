"""Sentinela: percebe a fraude, não acusa quem joga honesto, age aos poucos e tudo pode ser desfeito."""
import base64
import json
import random

import pytest

import api.main as API
import banco
import sentinela as SEN
from test_regras_resultado import A, B, ate_o_fim, contra_bot, duelo, jogo, operar, trofeus  # noqa: F401
from test_social_api import dois  # noqa: F401

T0 = 1_790_000_000.0


@pytest.fixture(autouse=True)
def limpo():
    SEN._MEMO.clear()
    SEN._contas.clear()
    banco._CFG_CACHE.clear()
    yield


@pytest.fixture
def chefe(jogo):  # noqa: F811
    banco.sis_atualizar_conta("id-" + B, {"papel": "admin"})
    API._CACHE_AUTH.clear()
    return API.contas.ator_de(banco.sis_conta_por_email(B))


def h(email):
    return banco._h_conta(email)


def acoes(rnd, email, n, robo):
    t, out = T0, []
    for _ in range(n):
        t += 2.5 * (1 + rnd.uniform(-.02, .02)) if robo else max(.4, rnd.lognormvariate(1.6, .7))
        out.append({"jogador": email, "t": t})
    return out


def joga(email, i, ac, adv=None, venceu=True, adv_operou=True, hoje=30):
    SEN.partida(email, f"p{i}", ac, adv, venceu, adv_operou, hoje, T0 + i * 200)


def suspeito(email):
    """Dois sinais diferentes, com fatos: risco alto."""
    SEN.registrar(email, "ritmo", {"jogadas": 40})
    SEN.registrar(email, "combinado", {"duelos_7_dias": 9})


def test_robo_e_percebido_e_gente_nao(jogo):  # noqa: F811
    rnd = random.Random(7)
    for i in range(6):
        joga(A, i, acoes(rnd, A, 9, True))
    o = SEN.ocorrencias(h(A), T0)
    assert [x["sinal"] for x in o] == ["ritmo"] and o[0]["fatos"]["variacao_pct"] < 6 and o[0]["fatos"]["jogadas"] >= 30
    errados = 0
    for k in range(200):                                          # 200 pessoas honestas, cada uma com o seu ritmo
        d = [x for i in range(8) for x in SEN.intervalos(acoes(random.Random(1000 * k + i), "x", 6, False), "x")]
        m = sum(d) / len(d)
        errados += (sum((x - m) ** 2 for x in d) / len(d)) ** .5 / m < SEN.LIMITES["ritmo_cv"]
    assert errados == 0


def test_dois_amigos_combinados_sao_percebidos_e_dois_rivais_nao(jogo):  # noqa: F811
    for i in range(8):
        joga(A, i, [], B, True, False)
    assert {x["sinal"] for x in SEN.ocorrencias(h(A), T0)} == {"combinado"} == {x["sinal"] for x in SEN.ocorrencias(h(B), T0)}
    for r in banco._cfg_prefixo("sen|"):
        banco.cfg_apagar(r["id"])
    banco.sis_estado_gravar(A, SEN.CHAVE, {})
    for i in range(20):
        joga(A, i, [], B, i % 2 == 0, True)
    for i in range(20, 32):
        joga(A, i, [], "outro@x.com", True, True)                 # ganha sempre, mas o outro joga de verdade: é só melhor
    assert SEN.ocorrencias(h(A), T0) == []


def test_um_sinal_so_nunca_vira_risco_alto(jogo):  # noqa: F811
    for _ in range(50):
        c = SEN.registrar(A, "ritmo", {"jogadas": 40})
    assert c["nivel"] == "medio" and c["estado"] == "aberto"
    c = SEN.registrar(A, "combinado", {"duelos_7_dias": 9})
    assert c["nivel"] == "alto" and c["estado"] == "revisao" and c["risco"] == 85


def test_alerta_chega_para_a_administracao_sem_email(chefe):
    suspeito(A)
    t = [n for n in banco._selecionar("notificacoes", {"email": B}) if n["titulo"] == "Alerta de segurança"]
    assert len(t) == 2 and "@" not in t[0]["texto"]               # um ao passar para médio, outro para alto
    a = banco._selecionar("auditoria", {"acao": "sentinela.ocorrencia"})
    assert len(a) == 2 and all("@" not in x["detalhes"] for x in a)


def test_modo_observar_nao_mexe_no_jogador(jogo):  # noqa: F811
    ana, _, t = jogo
    suspeito(A)
    assert not SEN.deve_reter(A) and SEN.precisa_validar(A) is None
    assert ana.post("/trade/fila", json={"corrida": "rapida"}).json()["estado"] == "fila"


def test_proteger_pede_confirmacao_e_errar_tres_vezes_para_de_perguntar(chefe, jogo):  # noqa: F811
    ana, _, t = jogo
    SEN.definir_modo(chefe, "proteger")
    suspeito(A)
    r = ana.post("/trade/fila", json={"corrida": "rapida"}).json()
    assert r["estado"] == "validar" and len(r["opcoes"]) == 4 and "msg" in r
    assert ana.post("/sentinela/validar", json={"resposta": 0}).json() == {"ok": False}
    r = ana.post("/trade/fila", json={"corrida": "rapida"}).json()
    assert ana.post("/sentinela/validar", json={"resposta": max(r["opcoes"])}).json() == {"ok": True}
    assert ana.post("/trade/fila", json={"corrida": "rapida"}).json()["estado"] == "fila"
    assert SEN.precisa_validar(B) is None


def test_premio_retido_e_pago_quando_a_administracao_libera(chefe, jogo):  # noqa: F811
    ana, bia, t = jogo
    SEN.definir_modo(chefe, "proteger")
    pid = duelo(ana, bia, t)
    t["a"] += 5
    operar(ana, pid)
    suspeito(A)
    fim = ate_o_fim(ana, pid, t)["trofeus"]
    assert fim["em_analise"] and fim["resultado"] == "vitoria" and fim["delta"] == 0 and trofeus(A) == 200 and trofeus(B) == 180
    assert not (banco.sis_estado_ler(A, API.CHAVE_COFRES) or {}).get("slots")
    ate_o_fim(ana, pid, t)                                        # consultar de novo não guarda duas vezes nem fica pendente
    assert API.OL.pendentes(A) == []
    c = next(x for x in bia.get("/admin/sentinela").json()["casos"] if x["h"] == h(A))
    assert c["retidos"] == 1 and c["estado"] == "revisao" and "@" not in json.dumps(c) and c["sinais"][0]["fatos"]
    r = bia.post("/admin/sentinela/caso", json={"h": h(A), "acao": "liberar", "motivo": "engano"})
    assert r.status_code == 200 and trofeus(A) >= 229 and len(banco.sis_estado_ler(A, API.CHAVE_COFRES)["slots"]) == 1
    antes = trofeus(A)
    bia.post("/admin/sentinela/caso", json={"h": h(A), "acao": "liberar"})
    ana.get("/trofeus")
    assert trofeus(A) == antes and not SEN.deve_reter(A)
    c = next(x for x in bia.get("/admin/sentinela").json()["casos"] if x["h"] == h(A))
    assert c["estado"] == "liberado" and c["retidos"] == 0


def test_fraude_confirmada_segue_retendo_e_pode_ser_desfeita(chefe, jogo):  # noqa: F811
    ana, bia, t = jogo
    suspeito(A)
    assert bia.post("/admin/sentinela/caso", json={"h": h(A), "acao": "confirmar"}).status_code == 200
    pid = contra_bot(ana, t)
    t["a"] += 5
    operar(ana, pid)
    fim = ate_o_fim(ana, pid, t)["trofeus"]
    if fim["resultado"] == "vitoria":
        assert fim["em_analise"] and trofeus(A) == 200
    assert banco.sis_conta_por_email(A)["status"] == "ativa"       # o Sentinela nunca suspende
    assert bia.post("/admin/sentinela/caso", json={"h": h(A), "acao": "liberar"}).status_code == 200 and not SEN.deve_reter(A)


def test_central_e_acoes_so_para_administradores_e_tudo_registrado(chefe, jogo):  # noqa: F811
    ana, bia, _ = jogo
    suspeito(A)
    for _ in range(SEN.LIMITES["porta"]):
        assert ana.get("/admin/sentinela").status_code == 403
    assert ana.post("/admin/sentinela/caso", json={"h": h(B), "acao": "confirmar"}).status_code == 403
    assert ana.post("/admin/sentinela/modo", json={"modo": "observar"}).status_code == 403
    assert "porta" in {x["sinal"] for x in SEN.ocorrencias(h(A))}  # insistir na porta da administração vira ocorrência
    d = bia.post("/admin/sentinela/modo", json={"modo": "proteger"}).json()
    assert d["modo"] == "proteger" and d["status"] == "critico" and d["servidor"]["banco_ms"] >= 0
    assert d["historico"][0] | {"em": ""} == {"em": "", "acao": "Mudou o modo", "quem": "Administração", "jogador": ""}
    assert bia.post("/admin/sentinela/caso", json={"h": h(A), "acao": "apagar"}).status_code == 400


def test_sem_registro_na_auditoria_nada_e_feito(chefe, monkeypatch):
    suspeito(A)
    ins = banco._inserir
    monkeypatch.setattr(banco, "_inserir", lambda t, l: (_ for _ in ()).throw(banco.ErroBanco("x")) if t == "auditoria" else ins(t, l))
    with pytest.raises(banco.ErroBanco):
        SEN.agir(chefe, h(A), "confirmar")
    assert SEN._caso(h(A))["estado"] == "revisao"


def test_aparelho_desconectado_precisa_entrar_de_novo(chefe):
    tok = "x." + base64.urlsafe_b64encode(json.dumps({"session_id": "s-1"}).encode()).decode().rstrip("=") + ".y"
    assert SEN.sid_do_token(tok) == "s-1" and SEN.sid_do_token("abc") is None
    assert SEN.sessao(A, "s-1")
    SEN.agir(chefe, h(A), "desconectar")
    assert not SEN.sessao(A, "s-1") and SEN.sessao(A, "s-2")       # o aparelho antigo cai; quem entra de novo joga
    SEN.agir(chefe, h(A), "reconectar")
    assert SEN.sessao(A, "s-1") and "s-1" not in str(banco.sis_estado_ler(A, SEN.CHAVE))


def test_aprende_com_enganos_e_so_afrouxa(chefe, monkeypatch):
    for i in range(5):
        SEN._aprender(["maratona"], engano=True)
    assert SEN.peso("maratona", SEN.config()) == 10 and SEN.peso("ritmo", SEN.config()) == 45
    ativos = [{"email": f"u{i}", "dados": {"dias": {"d": {"n": 40, "h": list(range(17)), "g": 1200}}}} for i in range(60)]
    monkeypatch.setattr(banco, "sis_comp_todos", lambda *a, **k: ativos)
    lim = SEN.calibrar()["lim"]
    assert lim["ganho_dia"] == 1800 and lim["maratona_h"] == 20
    monkeypatch.setattr(banco, "sis_comp_todos", lambda *a, **k: ativos[:10])
    assert SEN.calibrar()["lim"]["ganho_dia"] == 1800              # pouca gente: não mexe


def test_falha_do_servidor_nao_pesa_contra_o_jogador_e_nada_derruba_a_partida(chefe, jogo, monkeypatch):  # noqa: F811
    ana, bia, t = jogo
    for _ in range(25):
        banco.registrar_erro("api.x", banco.ErroBanco("fora"))
    d = SEN.painel(chefe)
    assert d["status"] == "atencao" and d["servidor"]["tecnicos_24h"] == 25 and d["casos"] == []
    monkeypatch.setattr(SEN, "_estado", lambda e: 1 / 0)
    pid = duelo(ana, bia, t)
    t["a"] += 5
    operar(ana, pid)
    assert ate_o_fim(ana, pid, t)["trofeus"]["resultado"] == "vitoria" and trofeus(A) == 230


def test_ocorrencias_antigas_somem_e_excluir_a_conta_apaga_o_caso(jogo):  # noqa: F811
    SEN.registrar(A, "ritmo", {"jogadas": 40}, T0)
    assert SEN.limpar(T0) == 0 and SEN.limpar(T0 + 100 * 86400) == 1
    suspeito(A)
    import exclusao_conta as EX
    import inspect
    assert '("contem", h)' in inspect.getsource(EX)
    assert all(h(A) in r["id"] for r in banco._cfg_prefixo("sen"))


def test_painel_mostra_quais_contas_tem_trofeus_sem_explicacao(chefe):  # noqa: F811
    # conta impossível: 500 troféus sem nenhuma partida (500 > 0*40). A coerente não entra.
    banco.sis_estado_gravar("ana@x.com", "trofeus", {"trade": {"t": 500, "max": 100, "n": 0}})
    banco.sis_estado_gravar("bia@x.com", "trofeus", {"trade": {"t": 80, "max": 100, "n": 5}})
    banco.sis_estado_gravar("ana@x.com", "perfil_jogador", {"usuario": "ana_teste", "nome": "Ana"})
    banco._CFG_CACHE.clear()
    rk = SEN.painel(chefe)["ranking"]
    assert rk["incoerentes"] >= 1
    achados = {c["usuario"]: c for c in rk["quais_incoerentes"]}
    assert "@ana_teste" in achados and achados["@ana_teste"]["trofeus"] == 500 and achados["@ana_teste"]["partidas"] == 0
    assert all(c["usuario"] != "@bia" for c in rk["quais_incoerentes"])
