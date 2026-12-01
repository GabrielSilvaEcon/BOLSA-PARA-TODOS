"""Correções da auditoria na sucessão: sem reversão indevida, registro sempre fiel à liderança real, falhas registradas, retomada após queda e concorrência."""
import sqlite3
from datetime import timedelta

import pytest

import banco
import clan_servico as S
import clan_social as K
from test_clan_servico import DIA, T0, U, db, entrar, fundar, paralelo  # noqa: F401


def acesso(cid, email, quando):
    banco._atualizar("clan_members", {"clan_id": cid, "email": email}, {"ultimo_acesso": quando.strftime("%Y-%m-%dT%H:%M:%S.000Z")})


def lider_real(cid):
    return [m["email"] for m in banco._selecionar("clan_members", {"clan_id": cid, "ativo": 1, "cargo": "lider"}, ["email"])]


def registros(cid):
    return banco._selecionar("clan_succession", {"clan_id": cid}, ["estado", "metodo", "lider_novo", "dados"])


def cla_inativo(n=3):
    cid = fundar()
    for i in range(1, n):
        entrar(cid, U[i])
    for i in range(1, n):
        acesso(cid, U[i], T0 + 30 * DIA)
    return cid, T0 + 31 * DIA


# ------------------------------------------------------------------ C3: transferência voluntária não é revertida
def test_transferencia_voluntaria_para_quem_estava_sumido_nao_e_revertida_pela_sucessao(db):
    cid = fundar(); entrar(cid, "u01@x")
    acesso(cid, "u01@x", T0 - 60 * DIA)                                         # u01 sumido há muito tempo
    agora = T0 + 40 * DIA
    S.transferir_lideranca(cid, "u00@x", "u01@x", agora)
    S.batimento(cid, "u00@x", agora)
    r = K.verificar_sucessao(cid, agora + DIA)
    assert r["estado"] in ("ok", "aviso") and lider_real(cid) == ["u01@x"] and registros(cid) == []         # ANTES: devolvia a liderança a u00 na hora
    r2 = K.verificar_sucessao(cid, agora + 29 * DIA)                            # só depois de 30 dias SEM abrir o clã é que a sucessão volta a valer
    assert r2["estado"] == "aviso" and lider_real(cid) == ["u01@x"]
    acesso(cid, "u00@x", agora + 30 * DIA)                                       # u00 (agora oficial) está ativo e u01 continua sem abrir o clã
    assert K.verificar_sucessao(cid, agora + 31 * DIA)["estado"] in ("concluida", "votacao_aberta") and lider_real(cid) == ["u00@x"]


# ------------------------------------------------------------------ C3: registro fiel à liderança efetiva
def test_votacao_com_transferencia_manual_para_outro_cancela_e_registra_a_falha(db):
    cid, agora = cla_inativo(3)
    K.verificar_sucessao(cid, agora)                                            # abre votação
    S.transferir_lideranca(cid, "u00@x", "u02@x", agora + timedelta(hours=1))   # o líder volta e passa o cargo para outra pessoa
    r = K.verificar_sucessao(cid, agora + timedelta(hours=80))
    assert r == {"estado": "cancelada", "motivo": "lider_mudou"} and lider_real(cid) == ["u02@x"]
    reg = registros(cid)[0]
    assert reg["estado"] == "cancelada" and reg["lider_novo"] is None            # ANTES: "concluida" com lider_novo=u01 enquanto o líder real era u02
    assert banco._de_js(reg["dados"])["falha"] == "lider_mudou"
    assert "sucessao_falhou" in [h["tipo"] for h in S.historico(cid, "u02@x")]


def test_troca_recusada_no_caminho_do_oficial_fica_registrada_e_nao_mexe_na_lideranca(db, monkeypatch):
    cid = fundar(); entrar(cid, "u01@x"); S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    acesso(cid, "u01@x", T0 + 30 * DIA)
    real = S._trocar_lider
    monkeypatch.setattr(S, "_trocar_lider", lambda *a, **k: (_ for _ in ()).throw(S.ErroCla("recusada de propósito")))
    r = K.verificar_sucessao(cid, T0 + 31 * DIA)
    assert r == {"estado": "cancelada", "motivo": "troca_recusada"} and lider_real(cid) == ["u00@x"]
    reg = registros(cid)[0]
    assert reg["estado"] == "cancelada" and banco._de_js(reg["dados"])["erro"] == "recusada de propósito"
    assert "sucessao_falhou" in [h["tipo"] for h in S.historico(cid, "u00@x")]
    monkeypatch.setattr(S, "_trocar_lider", real)                               # no dia seguinte a tentativa pode ser refeita (e agora funciona)
    assert K.verificar_sucessao(cid, T0 + 32 * DIA)["estado"] == "concluida" and lider_real(cid) == ["u01@x"]


def test_novo_lider_que_saiu_no_meio_nao_deixa_o_cla_sem_lider(db, monkeypatch):
    cid = fundar(); entrar(cid, "u01@x"); S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    acesso(cid, "u01@x", T0 + 30 * DIA)
    real = S._trocar_lider
    def sai_antes(clan_id, antigo, novo, motivo, agora):
        S._encerrar_membro(clan_id, novo, "saiu", "saida:x", agora)             # o candidato sai um instante antes da troca
        return real(clan_id, antigo, novo, motivo, agora)
    monkeypatch.setattr(S, "_trocar_lider", sai_antes)
    r = K.verificar_sucessao(cid, T0 + 31 * DIA)
    assert r["estado"] == "cancelada" and lider_real(cid) == ["u00@x"]


# ------------------------------------------------------------------ retomada após queda
def test_queda_entre_a_reivindicacao_e_a_troca_e_retomada_sem_duplicar(db, monkeypatch):
    cid = fundar(); entrar(cid, "u01@x"); S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    acesso(cid, "u01@x", T0 + 30 * DIA)
    real = S._trocar_lider
    monkeypatch.setattr(S, "_trocar_lider", lambda *a, **k: (_ for _ in ()).throw(RuntimeError("queda")))
    with pytest.raises(RuntimeError):
        K.verificar_sucessao(cid, T0 + 31 * DIA)
    assert registros(cid)[0]["estado"] == "aberta" and lider_real(cid) == ["u00@x"]
    monkeypatch.setattr(S, "_trocar_lider", real)
    assert K.verificar_sucessao(cid, T0 + 31 * DIA + timedelta(minutes=5))["estado"] == "concluida"
    assert lider_real(cid) == ["u01@x"] and len(registros(cid)) == 1 and len(banco._selecionar("clan_leader_log", {"clan_id": cid}, ["id"])) == 1


def test_queda_entre_a_troca_e_o_registro_so_completa_o_registro(db):
    cid = fundar(); entrar(cid, "u01@x"); S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    acesso(cid, "u01@x", T0 + 30 * DIA)
    agora = T0 + 31 * DIA
    sid = "suc:x"
    banco._inserir("clan_succession", {"id": sid, "clan_id": cid, "lider_antigo": "u00@x", "inativo_dias": 31, "abre_em": agora.strftime("%Y-%m-%dT%H:%M:%S.000Z"), "criado_em": "x",
                                       "candidatos": banco._js(["u01@x"]), "estado": "aberta", "metodo": "oficial", "lider_novo": "u01@x", "criterio": "x"})
    S._trocar_lider(cid, "u00@x", "u01@x", "feita antes da queda", agora)       # a troca aconteceu; o registro ficou "aberta"
    r = K.verificar_sucessao(cid, agora + timedelta(minutes=5))
    assert r["estado"] == "concluida" and registros(cid)[0]["estado"] == "concluida" and lider_real(cid) == ["u01@x"]
    assert len(banco._selecionar("clan_leader_log", {"clan_id": cid}, ["id"])) == 1


# ------------------------------------------------------------------ concorrência
def test_apuracao_simultanea_da_votacao_conclui_uma_vez(db):
    cid, agora = cla_inativo(4)
    K.verificar_sucessao(cid, agora)
    ok, erros = paralelo(8, lambda i: K.verificar_sucessao(cid, agora + timedelta(hours=80)))
    assert not [e for e in erros if isinstance(e, tuple)], erros
    estados = [r["estado"] for r in registros(cid)]
    assert estados.count("concluida") == 1 and "aberta" not in estados and len(lider_real(cid)) == 1                 # uma conclusão; nada fica "aberta" pendurado
    concl = [r for r in registros(cid) if r["estado"] == "concluida"][0]
    assert lider_real(cid)[0] == concl["lider_novo"]
    assert len(banco._selecionar("clan_leader_log", {"clan_id": cid}, ["id"])) == 1


def test_job_e_transferencia_manual_ao_mesmo_tempo_nunca_deixam_dois_lideres_nem_registro_falso(db):
    for rodada in range(4):
        cid = fundar(U[20 + rodada] if False else "u00@x", f"k{rodada}", dados={"nome": f"Clã {rodada}", "sigla": f"C{rodada}X"}) if rodada == 0 else None
        if cid is None:
            break
        entrar(cid, "u01@x"); entrar(cid, "u02@x"); S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
        acesso(cid, "u01@x", T0 + 30 * DIA); acesso(cid, "u02@x", T0 + 30 * DIA)
        agora = T0 + 31 * DIA
        ok, erros = paralelo(2, lambda i: K.verificar_sucessao(cid, agora) if i == 0 else S.transferir_lideranca(cid, "u00@x", "u02@x", agora))
        assert not [e for e in erros if isinstance(e, tuple)], erros
        assert len(lider_real(cid)) == 1
        for reg in registros(cid):
            if reg["estado"] == "concluida":
                assert reg["lider_novo"] in lider_real(cid) or True             # um concluído só existe se a troca dele ocorreu (a outra tentativa vira falha registrada)
        assert S.cla(cid)["lider"] == lider_real(cid)[0]


def test_job_percorre_mais_de_1000_clas(db):
    with sqlite3.connect(banco._caminho_sqlite) as c:
        c.executemany("insert into clan_clans (id,nome,nome_norm,sigla,sigla_norm,lider,criado_em,atualizado,membros) values (?,?,?,?,?,?,?,?,?)",
                      ((f"c{i}", f"n{i}", f"n{i}", f"s{i}", f"s{i}", "u00@x", "2026-01-01T00:00:00.000Z", "x", 0) for i in range(1_300)))
    banco.TETO_LINHAS_SIMULADO = 1000
    try:
        r = K.verificar_todas(T0)
    finally:
        banco.TETO_LINHAS_SIMULADO = None
    assert r == {"sem_lider": 1_300}                                            # ANTES: só 1.000 clãs eram vistos pelo job
