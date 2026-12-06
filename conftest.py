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
