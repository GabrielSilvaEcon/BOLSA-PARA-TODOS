import pytest


@pytest.fixture(autouse=True)
def _admins_relidos():
    """A lista de administradores fica guardada por 1 minuto: cada teste tem o próprio banco e começa sem ela."""
    import contas
    contas._ADMINS.update(em=0.0, lista=None, por_id={})


@pytest.fixture(autouse=True)
def _setups_liberados(request, monkeypatch):
    """Os testes antigos não equipam setups: a exigência dos 2 equipados é desligada, exceto em test_exigir_setups.py."""
    if "test_exigir_setups" in request.node.nodeid:
        return
    try:
        import api.main as API
        monkeypatch.setattr(API, "_exigir_setups", lambda q: None)
    except Exception:
        pass


@pytest.fixture(autouse=True)
def _torneio_hora_liberado(request, monkeypatch):
    """Os testes antigos do Ao vivo não pagam a entrada do Torneio da hora, exceto em test_torneio_hora.py."""
    if "test_torneio_hora" in request.node.nodeid:
        return
    try:
        import api.main as API
        monkeypatch.setattr(API, "_trh_inscrito", lambda q, hora: True)
    except Exception:
        pass


@pytest.fixture(autouse=True)
def _carteira_ligada(request, monkeypatch):
    """O código da Carteira continua guardado e testado; no jogo ela está desligada (test_mercado_jogo.py confere)."""
    if "test_mercado_jogo" in request.node.nodeid:
        return
    try:
        import api.main as API
        monkeypatch.setattr(API, "CARTEIRA_LIGADA", True)
    except Exception:
        pass


@pytest.fixture(autouse=True)
def _idade_sem_resposta(request, monkeypatch):
    """As contas dos testes antigos nunca responderam a idade: valem como adultas, exceto em test_idade.py e test_protecao.py."""
    if "test_idade" in request.node.nodeid or "test_protecao" in request.node.nodeid:
        return
    import protecao
    monkeypatch.setattr(protecao, "SEM_RESPOSTA_PROTEGE", False)


@pytest.fixture(scope="session")
def _banco_de_teste(tmp_path_factory):
    return tmp_path_factory.mktemp("banco") / "padrao.db"


@pytest.fixture(autouse=True)
def _isolado(_banco_de_teste):
    """O `usuarios.db` da pasta do projeto nunca é usado: quem não monta um banco próprio recebe um temporário. Os limites de pedidos por minuto zeram."""
    import sys
    import banco
    if banco._caminho_sqlite.name == "usuarios.db":
        banco._caminho_sqlite = _banco_de_teste
        if not _banco_de_teste.exists():
            banco.migrar_sqlite()
    api = sys.modules.get("api.main")
    if api:
        api._JANELAS.clear()
        api._TENTATIVAS.clear()
    yield
