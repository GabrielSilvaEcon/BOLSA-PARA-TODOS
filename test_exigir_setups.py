import pytest
from fastapi import HTTPException

import api.main as API
import setups_dados as SD


class Q:
    email = "a@b.c"


def test_sem_dois_equipados_nao_joga(monkeypatch):
    for eq in ([], ["martelo"], ["larry_williams"]):
        monkeypatch.setattr(SD, "equipados", lambda e, eq=eq: eq)
        with pytest.raises(HTTPException) as ex:
            API._exigir_setups(Q())
        assert ex.value.status_code == 409 and "2 setups" in ex.value.detail


def test_com_dois_equipados_joga(monkeypatch):
    monkeypatch.setattr(SD, "equipados", lambda e: ["martelo", "larry_williams"])
    API._exigir_setups(Q())
