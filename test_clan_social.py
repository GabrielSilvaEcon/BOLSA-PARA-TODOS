"""Social dos clãs: chat com polling, privadas, mural, moderação/antispam e sucessão automática da liderança."""
from datetime import timedelta

import pytest

import banco
import clan_servico as S
import clan_social as K
from test_clan_servico import DIA, T0, U, db, entrar, fundar, paralelo  # noqa: F401

SEG = timedelta(seconds=1)


@pytest.fixture(autouse=True)
def sem_limite_de_polling():
    K._ULTIMA_CONSULTA.clear()
    yield


def cla3():
    cid = fundar()
    entrar(cid, "u01@x"); entrar(cid, "u02@x")
    return cid


# ------------------------------------------------------------------ chat
def test_chat_envia_le_em_ordem_e_so_para_membros(db):
    cid = cla3()
    for i, e in enumerate(("u00@x", "u01@x", "u02@x")):
        K.enviar_chat(cid, e, f"oi {i}", agora=T0 + i * SEG * 3)
    r = K.ler_chat(cid, "u01@x", agora=T0)
    assert [m["texto"] for m in r["itens"]] == ["oi 0", "oi 1", "oi 2"] and r["proximo_ms"] == 5000
    with pytest.raises(S.ErroCla, match="membros"):
        K.ler_chat(cid, "u05@x")
    with pytest.raises(S.ErroCla, match="membros"):
        K.enviar_chat(cid, "u05@x", "invasor")


def test_polling_traz_so_o_novo_e_paginacao_para_tras(db):
    cid = cla3()
    for i in range(12):
        K.enviar_chat(cid, "u00@x", f"m{i}", agora=T0 + i * SEG * 3)
    p1 = K.ler_chat(cid, "u01@x", limite=5)
    assert [m["texto"] for m in p1["itens"]] == ["m7", "m8", "m9", "m10", "m11"] and p1["tem_mais_antigas"]
    p0 = K.ler_chat(cid, "u01@x", antes=p1["itens"][0]["em"], limite=5)
    assert [m["texto"] for m in p0["itens"]] == ["m2", "m3", "m4", "m5", "m6"]
    K._ULTIMA_CONSULTA.clear()
    K.enviar_chat(cid, "u02@x", "nova", agora=T0 + 60 * SEG)
    novo = K.ler_chat(cid, "u01@x", depois=p1["cursor"])
    ids_antigos = {m["id"] for m in p1["itens"]}
    assert [m["texto"] for m in novo["itens"] if m["id"] not in ids_antigos] == ["nova"]       # o cursor é inclusivo; o app descarta repetidas pelo id
    assert len(novo["itens"]) <= 3                                                             # e não traz o histórico inteiro


def test_polling_rapido_demais_nao_vai_ao_banco(db):
    cid = cla3()
    K.enviar_chat(cid, "u00@x", "a", agora=T0)
    r1 = K.ler_chat(cid, "u01@x", depois="0")
    r2 = K.ler_chat(cid, "u01@x", depois="0")
    assert r1["itens"] and r2.get("limitado") and r2["itens"] == []


def test_envio_idempotente_pela_chave(db):
    cid = cla3()
    a = K.enviar_chat(cid, "u00@x", "oi", "toque-1", T0)
    b = K.enviar_chat(cid, "u00@x", "oi", "toque-1", T0 + SEG)
    assert b["replay"] and len(banco._selecionar("clan_messages", {"clan_id": cid}, ["id"])) == 1 and b["id"] == a["id"]


def test_antispam_rajada_repeticao_e_janela(db):
    cid = cla3()
    for i in range(5):
        K.enviar_chat(cid, "u00@x", f"x{i}", agora=T0 + i * SEG)
    with pytest.raises(S.ErroCla, match="Calma"):
        K.enviar_chat(cid, "u00@x", "x5", agora=T0 + 6 * SEG)
    K.enviar_chat(cid, "u00@x", "depois", agora=T0 + 20 * SEG)
    with pytest.raises(S.ErroCla, match="repetida"):
        K.enviar_chat(cid, "u00@x", "depois", agora=T0 + 25 * SEG)
    with pytest.raises(S.ErroCla, match="Máximo"):
        K.enviar_chat(cid, "u00@x", "x" * 501, agora=T0 + 200 * SEG)
    with pytest.raises(S.ErroCla, match="alguma coisa"):
        K.enviar_chat(cid, "u00@x", "   ", agora=T0 + 200 * SEG)
    banco.cfg_gravar("clan_social", {"spam_janela_n": 8, "spam_rajada_n": 50})
    with pytest.raises(S.ErroCla, match="demais"):
        for i in range(30):
            K.enviar_chat(cid, "u01@x", f"y{i}", agora=T0 + 300 * SEG + i * SEG)


# ------------------------------------------------------------------ privadas
def test_privada_so_os_dois_leem_e_moderadores_nao_veem(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u02@x", "oficial", T0)
    K.enviar_privada(cid, "u01@x", "u02@x", "segredo", None, T0)
    assert [m["texto"] for m in K.ler_privada(cid, "u02@x", "u01@x")["itens"]] == ["segredo"]
    assert K.ler_privada(cid, "u01@x", "u02@x")["itens"][0]["texto"] == "segredo"
    assert K.ler_privada(cid, "u00@x", "u01@x")["itens"] == []                   # o líder pedindo "conversa com u01" só enxerga a conversa dele mesmo (vazia)
    assert K.ler_privada(cid, "u00@x", "u02@x")["itens"] == []
    assert "segredo" not in str(K.ler_chat(cid, "u00@x")) and "segredo" not in str(K.mural(cid, "u00@x"))
    with pytest.raises(S.ErroCla, match="destinatário"):
        K.enviar_privada(cid, "u01@x", "u01@x", "eu", None, T0)
    with pytest.raises(S.ErroCla, match="destinatário"):
        K.enviar_privada(cid, "u01@x", "u09@x", "fora", None, T0)


def test_denuncia_de_privada_mostra_so_o_trecho_e_estranho_nao_denuncia(db):
    cid = cla3()
    m = K.enviar_privada(cid, "u01@x", "u02@x", "ofensa aqui", None, T0)
    K.enviar_privada(cid, "u01@x", "u02@x", "outra coisa privada", None, T0 + 30 * SEG)
    with pytest.raises(S.ErroCla, match="não encontrada"):
        K.denunciar(cid, "u00@x", m["id"], "quero ver")                         # terceiro não denuncia (nem descobre) conversa alheia
    K.denunciar(cid, "u02@x", m["id"], "ofensivo", T0 + 40 * SEG)
    fila = K.denuncias(cid, "u00@x")
    assert len(fila) == 1 and fila[0]["trecho"] == "ofensa aqui" and "outra coisa privada" not in str(fila)


def test_nao_lidas_por_escopo(db):
    cid = cla3()
    K.enviar_chat(cid, "u00@x", "oi", agora=T0)
    K.enviar_privada(cid, "u00@x", "u01@x", "psiu", None, T0 + SEG)
    n = K.nao_lidas(cid, "u01@x")
    assert n["chat"] == 1 and n["privadas"] == {"u00@x": 1}
    K.ler_privada(cid, "u01@x", "u00@x")
    K.marcar_lido(cid, "u01@x", "chat", "2999-01-01")
    assert K.nao_lidas(cid, "u01@x") == {"chat": 0, "privadas": {}}


# ------------------------------------------------------------------ mural
def test_mural_so_lider_e_oficial_publicam_fixam_e_paginam(db):
    cid = cla3()
    with pytest.raises(S.ErroCla, match="líder e os gestores"):
        K.publicar(cid, "u01@x", "olá")
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    ids = [K.publicar(cid, "u01@x" if i % 2 else "u00@x", f"aviso {i}", f"T{i}", "aviso", fixar=i < 3, agora=T0 + i * SEG * 5)["id"] for i in range(8)]
    with pytest.raises(S.ErroCla, match="No máximo 3"):
        K.publicar(cid, "u00@x", "mais um", fixar=True, agora=T0 + 100 * SEG)
    m = K.mural(cid, "u02@x", limite=3)
    assert [x["titulo"] for x in m["fixadas"]] == ["T2", "T1", "T0"] and [x["titulo"] for x in m["itens"]] == ["T7", "T6", "T5"] and m["tem_mais"]
    m2 = K.mural(cid, "u02@x", antes=m["itens"][-1]["criado_em"], limite=3)
    assert [x["titulo"] for x in m2["itens"]] == ["T4", "T3"] and not m2["tem_mais"] and m2["fixadas"] == []
    K.fixar(cid, "u00@x", ids[0], False)
    K.fixar(cid, "u00@x", ids[7], True)
    K.remover_publicacao(cid, "u01@x", ids[1])
    assert [x["titulo"] for x in K.mural(cid, "u02@x")["fixadas"]] == ["T7", "T2"]
    with pytest.raises(S.ErroCla):
        K.mural(cid, "u09@x")


def test_publicacao_idempotente(db):
    cid = cla3()
    a = K.publicar(cid, "u00@x", "x", chave="p1", agora=T0)
    b = K.publicar(cid, "u00@x", "x", chave="p1", agora=T0 + SEG)
    assert b["replay"] and len(banco._selecionar("clan_announcements", {"clan_id": cid}, ["id"])) == 1


# ------------------------------------------------------------------ moderação
def test_silenciar_bloqueia_chat_privada_e_notifica_com_hierarquia(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    entrar(cid, "u03@x")
    with pytest.raises(S.ErroCla, match="não pode moderar"):
        K.silenciar(cid, "u01@x", "u00@x", 1, "tentativa contra o líder", T0)
    with pytest.raises(S.ErroCla, match="permissão"):
        K.silenciar(cid, "u02@x", "u03@x", 1, "membro comum não pode", T0)
    S.definir_cargo(cid, "u00@x", "u02@x", "oficial", T0)
    with pytest.raises(S.ErroCla, match="não pode moderar"):
        K.silenciar(cid, "u01@x", "u02@x", 1, "oficial contra oficial", T0)
    ate = K.silenciar(cid, "u01@x", "u03@x", 2, "spam de links", T0)["ate"]
    with pytest.raises(S.ErroCla, match="silenciado"):
        K.enviar_chat(cid, "u03@x", "oi", agora=T0 + 3600 * SEG)
    with pytest.raises(S.ErroCla, match="silenciado"):
        K.enviar_privada(cid, "u03@x", "u00@x", "oi", None, T0 + 3600 * SEG)
    K.enviar_chat(cid, "u03@x", "voltei", agora=T0 + 3 * 3600 * SEG)               # silêncio expira
    assert any("silenciado" in n["titulo"].lower() for n in banco._selecionar("notificacoes", {"email": "u03@x"}, ["titulo"]))
    assert "silenciado" in [h["tipo"] for h in S.historico(cid, "u00@x")]


def test_denuncias_ocultam_automaticamente_e_o_moderador_resolve(db):
    cid = cla3()
    entrar(cid, "u03@x"); entrar(cid, "u04@x")
    m = K.enviar_chat(cid, "u03@x", "mensagem ofensiva", agora=T0)
    with pytest.raises(S.ErroCla, match="própria"):
        K.denunciar(cid, "u03@x", m["id"], "auto")
    for e in ("u01@x", "u02@x"):
        K.denunciar(cid, e, m["id"], "ofensiva", T0 + SEG)
    assert K.denunciar(cid, "u01@x", m["id"], "de novo")["replay"]                    # a mesma pessoa não conta duas vezes
    assert K.ler_chat(cid, "u00@x")["itens"][0]["texto"] == "mensagem ofensiva"
    K.denunciar(cid, "u04@x", m["id"], "ofensiva", T0 + 2 * SEG)                      # 3ª denúncia: oculta até a revisão
    K._ULTIMA_CONSULTA.clear()
    item = K.ler_chat(cid, "u00@x")["itens"][0]
    assert item["removida"] and item["texto"] == ""
    fila = K.denuncias(cid, "u00@x")
    assert len(fila) == 1 and fila[0]["quantas"] == 3 and fila[0]["motivos"] == ["ofensiva"]        # uma linha por mensagem
    assert "autor" not in fila[0] and not any(x in str(fila) for x in ("u01@x", "u02@x", "u04@x"))      # quem denunciou fica em segredo
    with pytest.raises(S.ErroCla, match="permissão"):
        K.denuncias(cid, "u01@x")                                                     # membro comum não vê a fila
    K.resolver_denuncia(cid, "u00@x", fila[0]["id"], "advertir")                      # decide as três de uma vez
    with pytest.raises(S.ErroCla, match="já resolvida|não encontrada"):
        K.resolver_denuncia(cid, "u00@x", fila[0]["id"], "arquivar")
    assert not K.denuncias(cid, "u00@x") and len(banco._selecionar("clan_moderation", {"clan_id": cid}, ["id"])) >= 4        # nada é apagado


def test_ninguem_decide_denuncia_contra_si_e_a_fila_diz_quem_da_para_punir(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    do_gestor = K.enviar_chat(cid, "u01@x", "do gestor", agora=T0)
    do_lider = K.enviar_chat(cid, "u00@x", "do líder", agora=T0 + 20 * SEG)
    do_membro = K.enviar_chat(cid, "u02@x", "do membro", agora=T0 + 40 * SEG)
    for m in (do_gestor, do_lider):
        K.denunciar(cid, "u02@x", m["id"], "ofensa", T0 + 60 * SEG)
    K.denunciar(cid, "u00@x", do_membro["id"], "spam", T0 + 60 * SEG)                  # motivo curto também serve para silenciar
    gestor, lider = ({d["trecho"]: d for d in K.denuncias(cid, e)} for e in ("u01@x", "u00@x"))
    assert set(gestor) == {"do líder", "do membro"} and set(lider) == {"do gestor", "do membro"}
    assert not gestor["do líder"]["pode_punir"] and gestor["do membro"]["pode_punir"] and lider["do gestor"]["pode_punir"]
    assert lider["do gestor"]["cargo"] == "oficial"
    with pytest.raises(S.ErroCla, match="contra você"):
        K.resolver_denuncia(cid, "u01@x", lider["do gestor"]["id"], "arquivar")
    K.resolver_denuncia(cid, "u01@x", gestor["do membro"]["id"], "silenciar", 24)
    assert K.silenciado_ate(cid, "u02@x", T0 + 80 * SEG)
    S.sair(cid, "u02@x", T0 + 90 * SEG)


def test_moderador_remove_mensagem_e_autor_remove_a_propria(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    a = K.enviar_chat(cid, "u02@x", "ruim", agora=T0)
    K.remover_mensagem(cid, "u01@x", a["id"])
    b = K.enviar_chat(cid, "u02@x", "minha", agora=T0 + 20 * SEG)
    K.remover_mensagem(cid, "u02@x", b["id"])
    c = K.enviar_chat(cid, "u00@x", "do líder", agora=T0 + 40 * SEG)
    with pytest.raises(S.ErroCla, match="não pode moderar"):
        K.remover_mensagem(cid, "u01@x", c["id"])
    assert [m["removida"] for m in K.ler_chat(cid, "u02@x")["itens"]] == [True, True, False]


def test_oficial_e_lider_nao_veem_saldos_nem_pela_social(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    K.publicar(cid, "u00@x", "aviso", agora=T0)
    K.enviar_chat(cid, "u01@x", "oi", agora=T0)
    tudo = str([K.ler_chat(cid, "u01@x"), K.mural(cid, "u01@x"), K.denuncias(cid, "u01@x"), K.nao_lidas(cid, "u01@x"), S.detalhe(cid, "u01@x", T0)]).lower()
    for palavra in ("capital", "disponivel", "saldo", "reserva"):
        assert palavra not in tudo


# ------------------------------------------------------------------ sucessão
def inativo(cid, email, dias, base=T0):
    banco._atualizar("clan_members", {"clan_id": cid, "email": email}, {"ultimo_acesso": (base - timedelta(days=dias)).strftime("%Y-%m-%dT%H:%M:%S.000Z")})


def notifs(email):
    return banco._selecionar("notificacoes", {"email": email}, ["titulo", "chave"])


def test_aviso_aos_23_dias_e_nada_antes(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    assert K.verificar_sucessao(cid, T0 + 10 * DIA)["estado"] == "ok"
    r = K.verificar_sucessao(cid, T0 + 24 * DIA)
    assert r["estado"] == "aviso" and any("risco" in n["titulo"] for n in notifs("u00@x")) and any("risco" in n["titulo"] for n in notifs("u01@x"))
    K.verificar_sucessao(cid, T0 + 24 * DIA)
    assert len([n for n in notifs("u00@x") if "risco" in n["titulo"]]) == 1             # não repete o aviso
    assert S.cla(cid)["lider"] == "u00@x"


def test_oficial_ativo_mais_antigo_assume_aos_30_dias(db):
    cid = cla3()
    entrar(cid, "u03@x", quando=T0 + DIA)
    S.definir_cargo(cid, "u00@x", "u03@x", "oficial", T0)
    S.definir_cargo(cid, "u00@x", "u02@x", "oficial", T0)
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    agora = T0 + 31 * DIA
    banco._atualizar("clan_members", {"clan_id": cid, "email": "u01@x"}, {"ultimo_acesso": (T0 + 29 * DIA).strftime("%Y-%m-%dT%H:%M:%S.000Z")})
    banco._atualizar("clan_members", {"clan_id": cid, "email": "u02@x"}, {"ultimo_acesso": (T0 + 30 * DIA).strftime("%Y-%m-%dT%H:%M:%S.000Z")})
    banco._atualizar("clan_members", {"clan_id": cid, "email": "u03@x"}, {"ultimo_acesso": (T0 + 30 * DIA).strftime("%Y-%m-%dT%H:%M:%S.000Z")})
    r = K.verificar_sucessao(cid, agora)
    assert r["estado"] == "concluida" and r["metodo"] == "criterio" and r["lider"] == "u01@x"          # u01 entrou antes que u02 e u03 e está ativo
    cs = {m["email"]: m["cargo"] for m in banco._selecionar("clan_members", {"clan_id": cid, "ativo": 1}, ["email", "cargo"])}
    assert cs["u01@x"] == "lider" and cs["u00@x"] == "oficial" and list(cs.values()).count("lider") == 1
    assert S.cla(cid)["lider"] == "u01@x"
    log = banco._selecionar("clan_leader_log", {"clan_id": cid}, ["de_email", "para_email", "motivo"])
    assert log[-1]["para_email"] == "u01@x" and "inativo há 31 dias" in log[-1]["motivo"]
    assert all(any("Novo líder" in n["titulo"] for n in notifs(e)) for e in ("u00@x", "u01@x", "u02@x"))
    s = banco._selecionar("clan_succession", {"clan_id": cid}, None)[0]
    assert s["estado"] == "concluida" and s["metodo"] == "criterio" and s["inativo_dias"] == 31 and "maior tempo" in s["criterio"]
    assert K.verificar_sucessao(cid, agora + SEG)["estado"] in ("ok", "aviso")        # o novo líder está ativo: nada mais acontece
    assert len(banco._selecionar("clan_succession", {"clan_id": cid}, ["id"])) == 1


def test_oficial_inativo_e_ignorado(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    S.definir_cargo(cid, "u00@x", "u02@x", "oficial", T0)
    agora = T0 + 40 * DIA
    banco._atualizar("clan_members", {"clan_id": cid, "email": "u02@x"}, {"ultimo_acesso": (T0 + 39 * DIA).strftime("%Y-%m-%dT%H:%M:%S.000Z")})
    r = K.verificar_sucessao(cid, agora)                                                      # u01 também está parado há 40 dias
    assert r["lider"] == "u02@x"


def test_sem_gestor_assume_o_olheiro_e_depois_o_membro_mais_antigo_sem_votacao(db):
    cid = cla3()
    entrar(cid, "u03@x")
    S.definir_cargo(cid, "u00@x", "u03@x", "veterano", T0)
    agora = T0 + 31 * DIA
    for e in ("u01@x", "u02@x", "u03@x"):
        banco._atualizar("clan_members", {"clan_id": cid, "email": e}, {"ultimo_acesso": (T0 + 30 * DIA).strftime("%Y-%m-%dT%H:%M:%S.000Z")})
    r = K.verificar_sucessao(cid, agora)
    assert r["estado"] == "concluida" and r["lider"] == "u03@x" == S.cla(cid)["lider"]                        # o cargo vale mais que o tempo de clã
    cid2 = fundar("u10@x", "c-2", dados={"nome": "Outro", "sigla": "OUT"}); entrar(cid2, "u11@x"); entrar(cid2, "u12@x", T0 + DIA)
    for e in ("u11@x", "u12@x"):
        banco._atualizar("clan_members", {"clan_id": cid2, "email": e}, {"ultimo_acesso": (T0 + 30 * DIA).strftime("%Y-%m-%dT%H:%M:%S.000Z")})
    assert K.verificar_sucessao(cid2, agora)["lider"] == "u11@x"


def test_clas_sem_ninguem_ativo_nao_mudam(db):
    cid = cla3()
    assert K.verificar_sucessao(cid, T0 + 90 * DIA)["estado"] == "sem_candidatos" and S.cla(cid)["lider"] == "u00@x"


def test_execucoes_simultaneas_da_sucessao_trocam_o_lider_uma_vez(db):
    cid = cla3()
    S.definir_cargo(cid, "u00@x", "u01@x", "oficial", T0)
    agora = T0 + 31 * DIA
    for e in ("u01@x", "u02@x"):
        banco._atualizar("clan_members", {"clan_id": cid, "email": e}, {"ultimo_acesso": (T0 + 30 * DIA).strftime("%Y-%m-%dT%H:%M:%S.000Z")})
    ok, erros = paralelo(6, lambda i: K.verificar_sucessao(cid, agora))
    assert not [e for e in erros if isinstance(e, tuple)], erros
    assert S.cla(cid)["lider"] == "u01@x" and len(banco._selecionar("clan_succession", {"clan_id": cid}, ["id"])) == 1
    assert sum(1 for m in banco._selecionar("clan_members", {"clan_id": cid, "ativo": 1}, ["cargo"]) if m["cargo"] == "lider") == 1
    assert len(banco._selecionar("clan_leader_log", {"clan_id": cid}, ["id"])) == 1


def test_job_percorre_todos_os_clas_e_tolera_erro(db, monkeypatch):
    a = fundar()
    b = fundar("u05@x", "c2", dados={"nome": "Outro", "sigla": "OTR"})
    real = K.verificar_sucessao
    monkeypatch.setattr(K, "verificar_sucessao", lambda cid, ag=None: (_ for _ in ()).throw(RuntimeError("x")) if cid == a else real(cid, ag))
    r = K.verificar_todas(T0 + DIA)
    assert r == {"erro": 1, "ok": 1}
