import pytest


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
