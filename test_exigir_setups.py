import pytest
from fastapi import HTTPException

import api.main as API
import setups_dados as SD


class Q:
    email = "a@b.c"


def test_sem_as_3_cartas_nao_joga(monkeypatch):
    for eq in ([], ["martelo"], ["martelo", "larry_williams"], ["martelo", "ind_ifr"], ["larry_williams", "setup_classico", "ind_ifr"]):
        monkeypatch.setattr(SD, "equipados", lambda e, eq=eq: eq)
        with pytest.raises(HTTPException) as ex:
            API._exigir_setups(Q())
        assert ex.value.status_code == 409 and "3 cartas" in ex.value.detail


def test_com_candle_estrategia_e_indicador_joga(monkeypatch):
    monkeypatch.setattr(SD, "equipados", lambda e: ["martelo", "larry_williams", "ind_mm_cruzamento"])
    API._exigir_setups(Q())
