"""Endpoints de Clãs: login obrigatório, idempotência, permissões e erros de regra como 400."""
import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
import clan_servico as S
from test_clan_servico import DADOS, U, db  # noqa: F401


class como:
    """Cliente que age como `email` em cada chamada (o override de login é global; aqui ele é trocado a cada requisição)."""
    def __init__(self, email):
        self.email, self.c = email, TestClient(API.app)

    def _com(self, metodo, *a, **k):
        API.app.dependency_overrides[API.quem] = lambda: API.Quem(conta={"email": self.email, "id": self.email}, email=self.email, token="t")
        return getattr(self.c, metodo)(*a, **k)

    def get(self, *a, **k):
        return self._com("get", *a, **k)

    def post(self, *a, **k):
        return self._com("post", *a, **k)


@pytest.fixture(autouse=True)
def limpar():
    yield
    API.app.dependency_overrides.clear()


def corpo(**k):
    return {"chave": "criar-0001", "nome": DADOS["nome"], "sigla": DADOS["sigla"], **k}


def test_sem_login_nao_entra():
    assert TestClient(API.app).get("/clas").status_code == 401
    assert TestClient(API.app).post("/clas", json=corpo()).status_code == 401


def test_fluxo_completo_pela_api(db):
    a = como("u00@x")
    r = a.post("/clas", json=corpo()); assert r.status_code == 200, r.text
    cid = r.json()["clan_id"]
    assert a.post("/clas", json=corpo()).json()["clan_id"] == cid                  # mesma chave: idempotente
    assert a.post("/clas", json=corpo(chave="outra-chave-1", nome="Outro", sigla="OUT")).status_code == 400   # já está em um clã
    assert a.get("/clas/meu").json()["cla"]["meu_cargo"] == "lider"
    b = como("u01@x")
    assert [c["sigla"] for c in b.get("/clas").json()["itens"]] == ["LBM"]
    assert b.get(f"/clas/{cid}").json()["meu_cargo"] is None and "membros_lista" not in b.get(f"/clas/{cid}").json()
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001"}).status_code == 200
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001"}).json().get("ja_membro")
    assert b.post(f"/clas/{cid}/convidar", json={"h": banco._h_conta("u02@x")}).status_code == 400                    # membro comum não convida
    assert b.post(f"/clas/{cid}/cargo", json={"email": "u01@x", "cargo": "oficial"}).status_code == 400
    assert a.post(f"/clas/{cid}/cargo", json={"email": "u01@x", "cargo": "oficial"}).status_code == 200
    d = a.get(f"/clas/{cid}").json()
    assert {m["email"] for m in d["membros_lista"]} == {"u00@x", "u01@x"} and "capital" not in str(d)
    assert a.get(f"/clas/{cid}/historico").status_code == 200 and b.post(f"/clas/{cid}/sair").status_code == 200
    assert como("u05@x").get(f"/clas/{cid}/historico").status_code == 400                                              # estranho não vê


def test_expulsar_pela_api_so_o_lider_e_sem_votacao(db):
    a = como("u00@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    for i in (1, 2):
        como(U[i]).post(f"/clas/{cid}/entrar", json={"chave": f"entrada-00{i}"})
    assert como("u01@x").post(f"/clas/{cid}/expulsar", json={"email": "u02@x"}).status_code == 400 and S.membro(cid, "u02@x")
    assert como("u00@x").post(f"/clas/{cid}/expulsar", json={"email": "u02@x"}).status_code == 200 and not S.membro(cid, "u02@x")
    assert not [x for x in API.app.routes if any(p in getattr(x, "path", "") for p in ("votacoes", "/votar", "/expulsao", "/sucessao")) and x.path.startswith("/clas")]


def test_todas_as_rotas_de_clas_exigem_login():
    rotas = [r for r in API.app.routes if getattr(r, "path", "").startswith("/clas")]
    assert len(rotas) >= 20
    assert all(API.quem in [d.call for d in r.dependant.dependencies] for r in rotas)


def test_social_pela_api_privacidade_e_permissoes(db):
    a = como("u00@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    for i in (1, 2):
        como(U[i]).post(f"/clas/{cid}/entrar", json={"chave": f"entrada-00{i}"})
    b, c = como("u01@x"), como("u02@x")
    assert b.post(f"/clas/{cid}/chat", json={"texto": "olá clã", "chave": "t1"}).status_code == 200
    assert a.get(f"/clas/{cid}/chat").json()["itens"][0]["texto"] == "olá clã" and a.get(f"/clas/{cid}/chat").json()["proximo_ms"] == 5000
    assert b.post(f"/clas/{cid}/privadas", json={"para": "u02@x", "texto": "segredo"}).status_code == 200
    assert c.get(f"/clas/{cid}/privadas/u01@x").json()["itens"][0]["texto"] == "segredo"
    assert a.get(f"/clas/{cid}/privadas/u01@x").json()["itens"] == []                       # líder não lê conversa alheia
    assert b.post(f"/clas/{cid}/mural", json={"texto": "x"}).status_code == 400              # membro não publica
    assert a.post(f"/clas/{cid}/mural", json={"texto": "Reunião sábado", "fixar": True}).status_code == 200
    assert c.get(f"/clas/{cid}/mural").json()["fixadas"][0]["texto"] == "Reunião sábado"
    assert b.get(f"/clas/{cid}/moderacao").status_code == 400 and a.get(f"/clas/{cid}/moderacao").status_code == 200
    assert como("u09@x").get(f"/clas/{cid}/chat").status_code == 400                          # estranho fora


def test_todas_as_rotas_sociais_exigem_login():
    rotas = [r for r in API.app.routes if getattr(r, "path", "").startswith("/clas")]
    assert len(rotas) >= 40
    assert all(API.quem in [d.call for d in r.dependant.dependencies] for r in rotas)


def perfil(email, usuario, nome=None, **priv):
    banco.sis_estado_gravar(email, "perfil_jogador", {"usuario": usuario, "usuario_k": usuario, "nome": nome or usuario, **({"privacidade": priv} if priv else {})})


def amigos(x, y):
    r = como(x).post("/social/pedir", json={"usuario": banco.sis_estado_ler(y, "perfil_jogador")["usuario"]})
    assert r.status_code == 200, r.text
    assert como(y).post("/social/responder", json={"h": banco._h_conta(x), "aceitar": True}).status_code == 200


def test_recrutar_mostra_amigos_sem_cla_busca_por_nome_e_nunca_o_email(db):
    a = como("u00@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    assert a.get("/clas/meu").json()["custo_criacao"] == S.config()["custo_criacao"]
    for e, u in (("u00@x", "lider"), ("u01@x", "marina"), ("u02@x", "pedro"), ("u03@x", "julia"), ("u04@x", "mariano"), ("u05@x", "mariofeio"), ("u06@x", "marfim")):
        perfil(e, u, u.title(), **({"visivel": "ninguem"} if u == "marfim" else {"mostrar_nivel": False} if u == "pedro" else {}))
    for e in ("u01@x", "u02@x", "u03@x"):
        amigos("u00@x", e)
    como("u03@x").post(f"/clas/{cid}/entrar", json={"chave": "entrada-001"})
    r = a.get(f"/clas/{cid}/recrutar")
    assert r.status_code == 200 and "@x" not in r.text                                                     # o e-mail nunca sai
    assert [(x["usuario"], x["estado"]) for x in r.json()["itens"]] == [("marina", "livre"), ("pedro", "livre")]   # a Júlia já tem clã
    assert r.json()["itens"][0]["nivel"] >= 1 and r.json()["itens"][1]["nivel"] is None and all(x["avatar_img"] for x in r.json()["itens"])
    h = r.json()["itens"][0]["h"]
    assert a.post(f"/clas/{cid}/convidar", json={"h": h}).status_code == 200
    assert a.post(f"/clas/{cid}/convidar", json={"h": h}).status_code == 400                               # convite repetido
    como("u05@x").post("/social/bloquear", json={"h": banco._h_conta("u00@x")})
    b = a.get(f"/clas/{cid}/recrutar", params={"texto": "@mar"}).json()["itens"]
    assert [(x["usuario"], x["estado"]) for x in b] == [("mariano", "livre"), ("marina", "convidado")]      # sem quem me bloqueou nem perfil invisível
    assert a.get(f"/clas/{cid}/recrutar", params={"texto": "julia"}).json()["itens"][0]["estado"] == "com_cla"
    for ruim in ("inexistente", banco._h_conta("u05@x")):
        assert a.post(f"/clas/{cid}/convidar", json={"h": ruim}).status_code == 400
    c = como("u03@x")                                                                                       # membro comum: nem vê a lista
    assert c.get(f"/clas/{cid}/recrutar").status_code == 400 and c.post(f"/clas/{cid}/convidar", json={"h": h}).status_code == 400
    assert como("u01@x").get("/clas/meu").json()["convites"][0]["clan_id"] == cid


def test_pedidos_trazem_nome_e_rosto_sem_o_email(db):
    a = como("u00@x")
    cid = a.post("/clas", json=corpo(publico=False, aprovacao_manual=True)).json()["clan_id"]
    perfil("u01@x", "marina", "Marina")
    como("u01@x").post(f"/clas/{cid}/solicitar", json={"mensagem": "Opero todo dia"})
    como("u02@x").post(f"/clas/{cid}/solicitar", json={"mensagem": ""})                                     # conta sem perfil
    r = a.get(f"/clas/{cid}/solicitacoes")
    i = {x["nome"]: x for x in r.json()["itens"]}
    assert "@x" not in r.text and i["Marina"]["usuario"] == "marina" and i["Marina"]["mensagem"] == "Opero todo dia" and i["u02"]["usuario"] is None
    assert all(x["id"] and x["avatar_img"] for x in i.values())
    assert a.post(f"/clas/{cid}/solicitacoes/{i['Marina']['id']}", json={"aceitar": True}).status_code == 200
    assert [x["nome"] for x in a.get(f"/clas/{cid}/solicitacoes").json()["itens"]] == ["u02"]
    assert como("u01@x").post(f"/clas/{cid}/entrar", json={"chave": "entrada-009"}).status_code == 200
