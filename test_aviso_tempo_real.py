import aviso_tempo_real as ATR
import banco


def test_sem_supabase_nao_avisa(monkeypatch):
    monkeypatch.setattr(banco, "secrets_secao", lambda n: {})
    assert ATR.avisar("p1") is False


def test_avisa_o_canal_da_sala_sem_dados_da_partida(monkeypatch):
    import requests
    feitos = []
    monkeypatch.setattr(banco, "secrets_secao", lambda n: {"url": "https://x.supabase.co/", "key": "k"})
    monkeypatch.setattr(requests, "post", lambda u, **k: feitos.append((u, k)))
    assert ATR.avisar("p1", 7, em_segundo_plano=False) is True
    (u, k), = feitos
    assert u == "https://x.supabase.co/realtime/v1/api/broadcast"
    assert k["json"] == {"messages": [{"topic": "sala:p1", "event": "mudou", "payload": {"v": 7}}]}


def test_falha_de_rede_nao_quebra(monkeypatch):
    import requests
    monkeypatch.setattr(banco, "secrets_secao", lambda n: {"url": "https://x", "key": "k"})
    def erro(*a, **k):
        raise requests.ConnectionError("fora")
    monkeypatch.setattr(requests, "post", erro)
    assert ATR.avisar("p1", em_segundo_plano=False) is True


def test_mudanca_na_sala_dispara_o_aviso(monkeypatch):
    import trader_online_dados as OL
    avisos = []
    monkeypatch.setattr(ATR, "avisar", lambda pid, versao=None, **k: avisos.append((pid, versao)) or True)
    monkeypatch.setattr(OL, "_row", lambda pid: {"dados": {"cancelada": False}, "versao": 3})
    monkeypatch.setattr(banco, "_atualizar_n", lambda *a, **k: 1)
    OL._mutar("p9", lambda d: {**d, "x": 1}, 1000.0)
    OL._mutar("p9", lambda d: d, 1000.0)                                   # nada mudou: sem aviso
    assert avisos == [("p9", 4)]
