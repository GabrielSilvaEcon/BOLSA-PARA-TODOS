"""CyberGuard e as portas do servidor: sem login, com login falso, com conta comum na administração, com o que é de outra pessoa e com pedidos forjados."""
import base64
import inspect
import json
import logging
import sys
import time
import typing

import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import cyberguard as CG
import sentinela as SEN
from test_regras_resultado import A, B, ate_o_fim, contra_bot, duelo, jogo, operar  # noqa: F401
from test_social_api import dois  # noqa: F401

URL = "https://projeto.supabase.co"


@pytest.fixture(autouse=True)
def limpo(monkeypatch):
    monkeypatch.setattr(CG, "_em_fundo", lambda fn, *a: fn(*a) if banco.backend() == "sqlite" else None)      # nada sai para a rede
    for d in (CG._mem, CG._ruins, CG._bloq, API._JANELAS, API._RECONHECIDOS, API._CACHE_AUTH, SEN._MEMO, SEN._contas):
        d.clear()
    CG._estado.update(lido=0.0, chave=None)
    yield
    for d in (CG._mem, CG._ruins, CG._bloq, API._JANELAS, API._RECONHECIDOS, API._CACHE_AUTH):
        d.clear()


@pytest.fixture
def chefe(jogo):  # noqa: F811
    banco.sis_atualizar_conta("id-" + B, {"papel": "admin"})
    API._CACHE_AUTH.clear()
    return API.contas.ator_de(banco.sis_conta_por_email(B))


def token(**k):
    p = lambda d: base64.urlsafe_b64encode(json.dumps(d).encode()).decode().rstrip("=")  # noqa: E731
    alg = k.pop("alg", "HS256")
    return ".".join((p({"alg": alg}), p({"iss": URL + "/auth/v1", "aud": "authenticated", "role": "authenticated", "exp": time.time() + 600, "session_id": "s", **k}), "assinatura"))


def _valor(t):
    o = typing.get_origin(t)
    if o in (list, tuple, set):
        return []
    if o is dict or t is dict:
        return {}
    if o is not None and type(None) in typing.get_args(t):
        return None
    return {int: 1, float: 1.0, bool: True}.get(t, "x")


def rotas():
    """(método, caminho, corpo mínimo) de cada rota que pede login."""
    for r in API.app.routes:
        f = inspect.unwrap(getattr(r, "endpoint", None)) if hasattr(r, "dependant") else None
        if not f or "q" not in inspect.signature(f).parameters:
            continue
        corpo = {}
        for n, t in typing.get_type_hints(f).items():
            for k, v in (getattr(t, "model_fields", None) or {}).items() if n not in ("q", "return") else ():
                if v.is_required():
                    corpo[k] = _valor(v.annotation)
        for m in r.methods - {"HEAD"}:
            yield m, r.path, corpo


def pede(c, m, caminho, corpo, **ids):
    for k in [x[1:-1] for x in __import__("re").findall(r"\{\w+\}", caminho)]:
        caminho = caminho.replace("{" + k + "}", str(ids.get(k, "x")))
    return c.request(m, caminho, **({} if m == "GET" else {"json": corpo}))


# ------------------------------------------------------------------ login
def test_nenhuma_rota_privada_responde_sem_login_ou_com_login_falso(dois):  # noqa: F811
    c, n = TestClient(API.app, raise_server_exceptions=False), 0
    for i, (m, cam, corpo) in enumerate(rotas()):
        c.headers["cf-connecting-ip"] = f"10.0.{i // 200}.{i % 200}"
        for cab in ({}, {"Authorization": "Bearer inventado"}, {"Authorization": "Bearer a.b.c"}):
            c.headers.pop("Authorization", None)
            c.headers.update(cab)
            r = pede(c, m, cam, corpo)
            assert r.status_code == 401 or (r.status_code == 403 and API.rota_da_carteira(cam)), (m, cam, cab, r.status_code)
        n += 1
    assert n > 200


@pytest.mark.parametrize("ruim", [{"iss": "https://outro.supabase.co/auth/v1"}, {"aud": "outro"}, {"exp": 1}, {"role": "service_role"}, {"role": "anon"}, {"alg": "none"}, {"exp": "x"}])
def test_token_de_outro_emissor_publico_papel_ou_vencido_nem_chega_ao_supabase(monkeypatch, ruim):
    import requests
    monkeypatch.setattr(banco, "_supabase", lambda: (URL, "k"))
    idas = []
    resposta = lambda *a, **k: idas.append(1) or type("R", (), {"status_code": 200, "json": lambda s: {"email": "a@x.com"}})()  # noqa: E731
    monkeypatch.setattr(requests, "get", resposta)
    assert API._usuario_supabase(token(**ruim)) is None and not idas
    assert API._usuario_supabase("lixo") is None and not idas
    assert API._usuario_supabase(token()) == {"email": "a@x.com"} and len(idas) == 1


def test_assinatura_falsa_e_recusada_pelo_supabase_e_queda_do_login_nao_desloga(monkeypatch):
    import requests
    monkeypatch.setattr(banco, "_supabase", lambda: (URL, "k"))
    monkeypatch.setattr(requests, "get", lambda *a, **k: type("R", (), {"status_code": 401})())
    assert API._usuario_supabase(token()) is None
    monkeypatch.setattr(requests, "get", lambda *a, **k: type("R", (), {"status_code": 502})())
    with pytest.raises(banco.ErroBanco):
        API._usuario_supabase(token())

    def cai(*a, **k):
        raise requests.ConnectionError("x")
    monkeypatch.setattr(requests, "get", cai)
    monkeypatch.setattr(banco, "registrar_erro", lambda *a: None)
    r = TestClient(API.app).get("/trofeus", headers={"Authorization": "Bearer " + token()})
    assert r.status_code == 503 and not CG._ruins and not API._CACHE_AUTH


# ------------------------------------------------------------------ administração e o que é dos outros
def test_conta_comum_e_recusada_em_todas_as_rotas_da_administracao(dois):  # noqa: F811
    n = 0
    for m, cam, corpo in rotas():
        if cam.startswith("/admin") and cam != "/admin/eu":                         # /admin/eu só responde "não é administrador"
            API._JANELAS.clear()
            r = pede(dois[0], m, cam, corpo)
            assert r.status_code == 403, (m, cam, r.status_code, r.text[:200])
            n += 1
    assert n >= 18
    assert {i["evento"] for i in CG.painel()["incidentes"]} >= {"sem_permissao"}


def test_ninguem_ve_nem_mexe_na_partida_dos_outros(jogo):  # noqa: F811
    ana, bia, t = jogo
    pid = contra_bot(ana, t)
    vistas = 0
    for m, cam, corpo in rotas():
        if "{pid}" in cam and cam.startswith(("/trade", "/mentor")):
            API._JANELAS.clear()
            r = pede(bia, m, cam, corpo, pid=pid)
            assert 400 <= r.status_code < 500 and r.status_code not in (422, 429), (m, cam, r.status_code, r.text[:200])
            vistas += 1
    assert vistas >= 15 and ana.get(f"/trade/salas/{pid}").status_code == 200


def test_quem_nao_e_do_cla_nao_le_conversas_nem_muda_nada(jogo):  # noqa: F811
    ana, bia, _t = jogo
    r = ana.post("/clas", json={"nome": "Alfa da Ana", "sigla": "ALF", "chave": "chave-teste-1", "publico": False})
    cid = ana.get("/clas/meu").json()["cla"]["id"]
    assert r.status_code == 200 and cid
    livres = {"/clas/{clan_id}", "/clas/{clan_id}/solicitar", "/clas/{clan_id}/convite/recusar"}          # a ficha pública e o pedido para entrar
    for m, cam, corpo in rotas():
        if cam.startswith("/clas/{clan_id}") and cam not in livres:
            API._JANELAS.clear()
            r = pede(bia, m, cam + ("?ate=2026-01-01T00:00:00Z" if cam.endswith("/lido") else ""), corpo, clan_id=cid)
            assert 400 <= r.status_code < 500 and r.status_code not in (422, 429), (m, cam, r.status_code, r.text[:300])


def test_valores_forjados_no_corpo_nao_mudam_saldo_nem_trofeus(jogo):  # noqa: F811
    ana = jogo[0]
    def retrato():
        d = API._trof_doc(A)["trade"]
        return d["t"], API.TC.saldo(banco.sis_conta_por_email(A)["id"])
    antes, extra = retrato(), {"tc": 99999, "ts": 99999, "trofeus": 9999, "saldo": 99999, "premio": 99999, "xp": 99999, "valor": 99999, "preco": 0, "email": B, "conta_id": "id-" + B}
    for m, cam, corpo in rotas():
        if m != "GET" and cam.startswith(("/loja", "/setups", "/batalha", "/compras", "/perfil", "/colecao")):
            API._JANELAS.clear()
            assert pede(ana, m, cam, {**corpo, **extra}).status_code < 500, (m, cam)
    assert retrato() == antes


# ------------------------------------------------------------------ pedidos
def test_pedido_gigante_cabecalhos_e_sites_estranhos(dois):  # noqa: F811
    c = TestClient(API.app)
    r = c.post("/auth/entrar", content=b'{"email":"a@x.com","senha":"' + b"x" * API.CORPO_MAX + b'"}', headers={"Content-Type": "application/json"})
    assert r.status_code == 413 and r.headers["x-content-type-options"] == "nosniff"
    r = c.post("/auth/entrar", content=iter([b"x" * 100_000] * 5), headers={"Content-Type": "application/json"})          # sem dizer o tamanho antes
    assert r.status_code == 413
    assert "access-control-allow-origin" not in c.get("/saude", headers={"Origin": "https://site-ruim.com"}).headers
    for o in ("https://gabrielsilvaecon.github.io", "http://localhost:5000"):
        assert c.get("/saude", headers={"Origin": o}).headers["access-control-allow-origin"] == o
    assert "access-control-allow-origin" not in c.get("/saude", headers={"Origin": "http://localhost.site-ruim.com"}).headers
    r = dois[0].get("/trofeus")
    assert r.headers["cache-control"] == "no-store" and "frame-ancestors 'none'" in r.headers["content-security-policy"]
    assert any(i["evento"] == "pedido_gigante" for i in CG.painel()["incidentes"])


def test_falha_tecnica_nao_mostra_detalhe_interno(monkeypatch):
    monkeypatch.setattr(banco, "registrar_erro", lambda *a: None)
    for e in (KeyError("coluna_secreta"), TypeError("x"), ConnectionError("10.0.0.1")):
        with pytest.raises(API.HTTPException) as x:
            API._erro(e)
        assert x.value.detail == "Algo não funcionou. Tente de novo."
    with pytest.raises(API.HTTPException) as x:
        API._erro(ValueError("Saldo insuficiente."))
    assert x.value.detail == "Saldo insuficiente."


# ------------------------------------------------------------------ bloqueio de endereço
def test_trocar_de_token_bloqueia_o_endereco_mas_nao_quem_ja_joga(jogo, chefe):  # noqa: F811
    ana, bia, _t = jogo
    ip = {"cf-connecting-ip": "200.1.2.3"}
    assert ana.get("/trofeus", headers=ip).status_code == 200                      # mesma rede do atacante
    mal = TestClient(API.app)
    r = [mal.get("/trofeus", headers={**ip, "Authorization": f"Bearer falso{i}"}).status_code for i in range(60)]
    assert r[:CG.TOKENS_RUINS] == [401] * CG.TOKENS_RUINS and set(r[CG.TOKENS_RUINS:]) == {429}
    assert mal.post("/auth/entrar", json={"email": "a@x.com", "senha": "x"}, headers=ip).status_code == 429
    assert mal.get("/privacidade", headers=ip).status_code == 200                  # página pública continua aberta
    assert ana.get("/trofeus", headers=ip).status_code == 200                      # quem já joga nessa rede não sente
    assert mal.get("/trofeus", headers={"cf-connecting-ip": "200.9.9.9", "Authorization": "Bearer y"}).status_code == 401

    CG._bloq.clear()                                                               # o servidor reiniciou
    CG._estado["lido"] = 0.0
    assert CG.bloqueado("200.1.2.3") > 0
    guardado = json.dumps(banco._cfg_prefixo("cg", 100))
    assert "200.1.2.3" not in guardado and "falso" not in guardado

    p = bia.get("/admin/sentinela").json()
    assert len(p["bloqueios"]) == 1 and next(i for i in p["incidentes"] if i["evento"] == "endereco_bloqueado")["nivel"] == "HIGH"
    cod = p["bloqueios"][0]["cod"]
    assert ana.post("/admin/cyberguard/desbloquear", json={"cod": cod}).status_code == 403
    assert bia.post("/admin/cyberguard/desbloquear", json={"cod": cod}).json()["bloqueios"] == []
    assert CG.bloqueado("200.1.2.3") == 0 and bia.post("/admin/cyberguard/desbloquear", json={"cod": cod}).status_code == 400
    acoes = [a["acao"] for a in banco._selecionar("auditoria", {"acao": ("comeca", "cyberguard.")}, ["acao"], limite=9)]
    assert sorted(acoes) == ["cyberguard.bloqueio", "cyberguard.desbloqueio"]


def test_celular_com_acesso_vencido_repetindo_nunca_e_bloqueado_e_reincidente_fica_mais(dois):  # noqa: F811
    for _ in range(500):
        CG.entrada_ruim("1.1.1.1", "sempre o mesmo")
    assert CG.bloqueado("1.1.1.1") == 0
    for i in range(CG.TOKENS_RUINS):
        CG.entrada_ruim("2.2.2.2", f"t{i}")
    um = CG.bloqueado("2.2.2.2")
    for v in range(6):
        for i in range(CG.TOKENS_RUINS):
            CG.entrada_ruim("2.2.2.2", f"{v}-{i}")
    assert 890 <= um <= 900 and 3590 <= CG.bloqueado("2.2.2.2") <= 3600
    for i in range(CG.TOKENS_RUINS):                                                # devagar, em horas: não é ataque
        CG.entrada_ruim("3.3.3.3", f"t{i}", agora=1000.0 + i * 60)
    assert CG.bloqueado("3.3.3.3") == 0


def test_quem_entra_com_email_e_senha_tambem_e_reconhecido(dois):  # noqa: F811
    r = {dois[0].get("/trofeus").status_code for _ in range(API.GERAL_DESCONHECIDO[0] + 50)}
    assert r == {200}


# ------------------------------------------------------------------ diário
def test_gravidade_segue_regra_fixa_e_avisa_a_administracao_uma_vez(chefe):
    assert [CG.nivel("login_falha", n) for n in (1, 100, 1000)] == ["LOW", "MEDIUM", "HIGH"]
    assert CG.nivel("admin_acesso", 10**6) == "INFO" and CG.nivel("tabela_aberta", 1) == "CRITICAL"
    for _ in range(3):
        CG.anotar("login_falha", 600)
        CG.descarregar()
    av = [x for x in banco.notif_listar(chefe, limite=50) if x["origem"] == "cyberguard"]
    assert len(av) == 1 and "@" not in av[0]["texto"]
    assert next(i for i in CG.painel()["incidentes"] if i["evento"] == "login_falha")["n"] == 1800
    assert CG.painel(2, 0)["incidentes"][0]["nivel"] == "CRITICAL"


def test_banco_fora_do_ar_nao_perde_o_diario_nem_derruba_ninguem(dois, monkeypatch):  # noqa: F811
    CG.anotar("excesso")
    with monkeypatch.context() as m:
        def cai(*a, **k):
            raise banco.ErroBanco("x")
        m.setattr(banco, "cfg_ler", cai)
        CG.descarregar()
    CG.anotar("nao_existe")                                                         # erro de programação também não derruba
    assert next(i for i in CG.painel()["incidentes"] if i["evento"] == "excesso")["n"] == 1


def test_diario_antigo_e_bloqueio_vencido_somem(dois):  # noqa: F811
    banco.cfg_gravar("cg|2020-01-01|excesso", {"n": 1, "nivel": "LOW"})
    banco.cfg_gravar("cgb|abc", {"ate": 1})
    CG.anotar("excesso")
    CG.descarregar()
    assert CG.limpar() == 2 and len(banco._cfg_prefixo("cg", 10)) == 1


def test_registros_do_servidor_sem_email_token_nem_endereco():
    f = CG._SemSegredos()
    r = logging.LogRecord("uvicorn.access", 20, "", 0, '%s - "%s %s HTTP/%s" %d', ("200.1.2.3:55", "GET", "/social/buscar?q=ana@x.com", "1.1", 200), None)
    assert f.filter(r) and "200.1.2.3" not in r.getMessage() and "ana@" not in r.getMessage() and "/social/buscar" in r.getMessage()
    try:
        raise ValueError("falhou para ana@x.com senha=segredo123")
    except ValueError:
        r = logging.LogRecord("uvicorn.error", 40, "", 0, "erro", (), sys.exc_info())
    s = logging.Formatter().format(r) if f.filter(r) else ""
    assert "ValueError" in s and "ana@" not in s and "segredo123" not in s
