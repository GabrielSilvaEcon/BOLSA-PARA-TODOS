import pytest
from fastapi import HTTPException

import api.main as API
import banco
import tickercoins as TC
from test_trader_mesa import banco_isolado


class Q:
    email = "a@b.c"
    conta = {"id": "c1"}


@pytest.fixture
def mem(monkeypatch):
    d = {}
    monkeypatch.setattr(banco, "cfg_ler", lambda k: d.get(k) or {})
    monkeypatch.setattr(banco, "cfg_gravar", lambda k, v: d.__setitem__(k, v))
    monkeypatch.setattr(banco, "_cfg_prefixo", lambda pre, lim: [{"dados": v} for k, v in d.items() if k.startswith(pre)])
    monkeypatch.setattr(banco, "_h_conta", lambda e: "h_" + e)
    monkeypatch.setattr(API, "_rk_perfis", lambda: {})
    from datetime import datetime
    monkeypatch.setattr(API, "_agora_brt", lambda: datetime(2026, 12, 7, 10, 10, 0))   # dentro do horário de entrada
    with banco_isolado():
        yield d


def test_sem_entrada_nao_joga_ao_vivo(mem):
    with pytest.raises(HTTPException) as ex:
        API.trade_vivo_nova(API.NovaVivo(moeda="BTC"), Q())
    assert ex.value.status_code == 409 and "10 TC" in ex.value.detail


def test_entrada_fecha_aos_50_minutos(mem, monkeypatch):
    from datetime import datetime
    monkeypatch.setattr(API, "_agora_brt", lambda: datetime(2026, 12, 7, 10, 50, 0))
    monkeypatch.setattr(TC, "debitar", lambda *a, **k: {})
    with pytest.raises(HTTPException) as ex:
        API.torneio_hora_entrar(Q())
    assert ex.value.status_code == 409
    r = API.torneio_hora(Q())
    assert r["aberto"] is False and r["restante_s"] == 600
    monkeypatch.setattr(API, "_agora_brt", lambda: datetime(2026, 12, 7, 10, 49, 59))
    assert API.torneio_hora_entrar(Q())["inscrito"]


def test_entrar_cobra_uma_vez_e_lucro_soma(mem, monkeypatch):
    cobrancas = []
    monkeypatch.setattr(TC, "debitar", lambda *a, **k: cobrancas.append(a) or {})
    r = API.torneio_hora_entrar(Q())
    assert r["inscrito"] and r["entrada"] == 10 and len(cobrancas) == 1 and cobrancas[0][1] == 10
    API.torneio_hora_entrar(Q())
    assert len(cobrancas) == 1                              # a mesma hora não cobra de novo
    hora = API._trh_hora()
    API._trh_somar(Q(), hora, "p1", 120.5)
    API._trh_somar(Q(), hora, "p1", 120.5)                  # a mesma partida não soma duas vezes
    API._trh_somar(Q(), hora, "p2", -20)
    r = API.torneio_hora(Q())
    assert r["eu"]["valor"] == 100.5 and r["eu"]["partidas"] == 2 and 0 <= r["restante_s"] <= 3600


def test_sem_saldo(mem, monkeypatch):
    def falha(*a, **k):
        raise TC.SaldoInsuficiente("sem")
    monkeypatch.setattr(TC, "debitar", falha)
    with pytest.raises(HTTPException) as ex:
        API.torneio_hora_entrar(Q())
    assert ex.value.status_code == 409


@pytest.fixture(autouse=True)
def _torneios_ligados(monkeypatch):
    """Os torneios só voltam depois do lançamento: aqui eles ficam ligados para o código não apodrecer."""
    import api.main as API
    monkeypatch.setattr(API, "TORNEIOS", True)
