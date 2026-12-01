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
    return {"chave": "criar-0001", "deposito": 50_000, "nome": DADOS["nome"], "sigla": DADOS["sigla"], "deposito_minimo": 20_000, **k}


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
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001", "deposito": 10_000}).status_code == 400          # abaixo do mínimo
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001", "deposito": 30_000}).status_code == 200
    assert b.post(f"/clas/{cid}/entrar", json={"chave": "entrada-001", "deposito": 30_000}).json().get("ja_membro")
    assert b.post(f"/clas/{cid}/convidar", json={"email": "u02@x"}).status_code == 400                                   # membro comum não convida
    assert b.post(f"/clas/{cid}/cargo", json={"email": "u01@x", "cargo": "oficial"}).status_code == 400
    assert a.post(f"/clas/{cid}/cargo", json={"email": "u01@x", "cargo": "oficial"}).status_code == 200
    d = a.get(f"/clas/{cid}").json()
    assert {m["email"] for m in d["membros_lista"]} == {"u00@x", "u01@x"} and "capital" not in str(d)
    assert a.get(f"/clas/{cid}/historico").status_code == 200 and b.post(f"/clas/{cid}/sair").status_code == 200
    assert como("u05@x").get(f"/clas/{cid}/historico").status_code == 400                                              # estranho não vê


def test_expulsao_pela_api_so_abre_votacao(db):
    a = como("u00@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    for i in (1, 2, 3):
        como(U[i]).post(f"/clas/{cid}/entrar", json={"chave": f"entrada-00{i}", "deposito": 30_000})
    r = a.post(f"/clas/{cid}/expulsao", json={"alvo": "u03@x", "motivo": "Comportamento abusivo no chat"})
    assert r.status_code == 400 and "elegíveis" in r.text                          # ninguém tem 7 dias ainda: sem eleitores, sem votação
    assert S.membro(cid, "u03@x")                                                   # e o alvo continua no clã
    assert not [x for x in API.app.routes if getattr(x, "path", "").endswith("/expulsar")]      # não existe rota de expulsão direta


def test_todas_as_rotas_de_clas_exigem_login():
    rotas = [r for r in API.app.routes if getattr(r, "path", "").startswith("/clas")]
    assert len(rotas) >= 20
    assert all(API.quem in [d.call for d in r.dependant.dependencies] for r in rotas)


def test_social_pela_api_privacidade_e_permissoes(db):
    a = como("u00@x")
    cid = a.post("/clas", json=corpo()).json()["clan_id"]
    for i in (1, 2):
        como(U[i]).post(f"/clas/{cid}/entrar", json={"chave": f"entrada-00{i}", "deposito": 30_000})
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
