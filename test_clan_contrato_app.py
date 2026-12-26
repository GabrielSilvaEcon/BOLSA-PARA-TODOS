"""Integração app ⇄ servidor: toda rota que o app dos Clãs chama existe no servidor (método e caminho) e as respostas trazem as chaves que as telas leem."""
import pathlib
import re

import pytest
from fastapi.testclient import TestClient

import api.main as API
import banco
from test_clan_servico import DADOS, T0, U, db, entrar, fundar  # noqa: F401

APP = pathlib.Path(__file__).parent / "app" / "lib" / "cla" / "cla_api.dart"


def rotas_do_app():
    src = APP.read_text()
    out = set()
    for metodo, caminho in re.findall(r"api\.(get|post)\(\s*'([^']+)'", src):
        c = caminho.split("?")[0]
        c = re.sub(r"\$\{[^}]+\}|\$[a-zA-Z_]+", "{x}", c)
        out.add((metodo.upper(), c))
    return out


def rotas_do_servidor():
    out = []
    for r in API.app.routes:
        if not getattr(r, "path", "").startswith("/clas"):
            continue
        rx = re.compile("^" + re.sub(r"\{[^}]+\}", r"[^/]+", r.path) + "$")
        for m in r.methods or []:
            out.append((m, rx, r.path))
    return out


def test_toda_rota_chamada_pelo_app_existe_no_servidor():
    app_rotas = rotas_do_app()
    assert len(app_rotas) >= 25                                         # a extração achou as chamadas (senão o teste não prova nada)
    srv = rotas_do_servidor()
    faltando = [(m, c) for m, c in app_rotas if not any(mm == m and rx.match(c.replace("{x}", "abc")) for mm, rx, _ in srv)]
    assert faltando == [], f"o app chama rotas que o servidor não tem: {faltando}"


def como(email):
    class C:
        def __init__(self):
            self.c = TestClient(API.app)

        def _(self, m, *a, **k):
            API.app.dependency_overrides[API.quem] = lambda: API.Quem(conta={"email": email, "id": email}, email=email, token="t")
            return getattr(self.c, m)(*a, **k)

        def get(self, *a, **k):
            return self._("get", *a, **k)

        def post(self, *a, **k):
            return self._("post", *a, **k)
    return C()


@pytest.fixture(autouse=True)
def limpar():
    yield
    API.app.dependency_overrides.clear()


def test_respostas_trazem_as_chaves_que_as_telas_leem(db):
    a = como("u00@x")
    cid = a.post("/clas", json={"chave": "criar-contrato-1", "nome": DADOS["nome"], "sigla": DADOS["sigla"]}).json()["clan_id"]
    como("u01@x").post(f"/clas/{cid}/entrar", json={"chave": "entrada-contrato-1"})
    meu = a.get("/clas/meu").json()
    assert {"cla", "convites"} <= set(meu) and {"id", "nome", "sigla", "nivel", "membros", "meu_cargo", "membros_lista", "brasao"} <= set(meu["cla"])
    assert {"email", "nome", "cargo", "online", "desde", "avatar_img"} <= set(meu["cla"]["membros_lista"][0])
    assert meu["eu"] == "u00@x"                                                     # o app põe as mensagens da própria pessoa à direita
    assert meu["cla"]["nivel"] == 1 and meu["cla"]["nivel_fim"] == 100              # a barra de nível: pontos até o próximo
    assert all(m["avatar_img"].startswith("pg:") for c in (meu["cla"], a.get(f"/clas/{cid}").json()) for m in c["membros_lista"])
    assert "membros_lista" not in como("u02@x").get(f"/clas/{cid}").json()          # quem é de fora não recebe a lista
    lista = a.get("/clas").json()
    assert {"itens", "tem_mais"} <= set(lista) and {"id", "nome", "sigla", "nivel", "membros", "posicao", "publico", "lema", "brasao"} <= set(lista["itens"][0])
    chat = a.get(f"/clas/{cid}/chat").json()
    assert {"itens", "cursor", "tem_mais_antigas", "proximo_ms"} <= set(chat)
    a.post(f"/clas/{cid}/chat", json={"texto": "oi", "chave": "k1chavechave"})
    m = a.get(f"/clas/{cid}/chat").json()["itens"][0]
    assert {"id", "de", "texto", "removida", "em"} <= set(m)
    assert {"fixadas", "itens", "tem_mais"} <= set(a.get(f"/clas/{cid}/mural").json())
    assert {"chat", "privadas"} <= set(a.get(f"/clas/{cid}/nao-lidas").json())
    assert "itens" in a.get(f"/clas/{cid}/moderacao").json()
    assert {"itens"} <= set(a.get(f"/clas/{cid}/historico").json())
    rk = a.get("/ranking/clas/tela").json()
    assert {"linhas", "total", "eu"} <= set(rk) and {"id", "nome", "sigla", "brasao", "pos", "valor", "guerras", "vitorias", "nivel", "membros"} <= set(rk["eu"])
    assert {"guerra", "regras", "eu", "ranking", "meu_cla"} <= set(a.get(f"/clas/{cid}/guerra-viva").json())
