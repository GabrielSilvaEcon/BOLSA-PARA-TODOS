import types

import admin_jogo as AJ
import banco


def _fake(monkeypatch):
    perfis = {"a" * 24: ("ana@x.com", {"usuario": "AnaTrader"}), "b" * 24: ("bia@x.com", {"usuario": "Bia"})}
    notifs, cfg, apagados, aud = [], {}, [], []
    monkeypatch.setattr(banco, "_exigir", lambda ator, p: ator)
    monkeypatch.setattr(banco, "sis_perfis_por_hash", lambda: perfis)
    monkeypatch.setattr(banco, "sis_denuncias", lambda limite=100: [{"id": "den|x|" + "a" * 24 + "|d", "alvo": "a" * 24, "motivo": "golpe", "em": "2026"}])
    monkeypatch.setattr(banco, "_selecionar_todos", lambda *a, **k: [{"email": "ana@x.com"}, {"email": "bia@x.com"}])
    monkeypatch.setattr(banco, "sis_notif_inserir", lambda e, n: notifs.append((e, n)) or "id")
    monkeypatch.setattr(banco, "cfg_gravar", lambda k, d: cfg.__setitem__(k, d))
    monkeypatch.setattr(banco, "cfg_apagar", lambda k: apagados.append(k))
    monkeypatch.setattr(banco, "auditar", lambda *a, **k: aud.append(a))
    return types.SimpleNamespace(notifs=notifs, cfg=cfg, apagados=apagados, aud=aud)


ATOR = types.SimpleNamespace(id="adm", email="adm@x.com")


def test_buscar(monkeypatch):
    _fake(monkeypatch)
    assert [x["usuario"] for x in AJ.buscar(ATOR, "ana")] == ["AnaTrader"]
    assert AJ.buscar(ATOR, "a") == []


def test_denuncias_e_resolver(monkeypatch):
    f = _fake(monkeypatch)
    d = AJ.denuncias(ATOR)
    assert d[0]["email"] == "ana@x.com"
    AJ.resolver_denuncia(ATOR, d[0]["id"], "ok")
    assert f.apagados == [d[0]["id"]] and f.aud


def test_aviso_geral(monkeypatch):
    f = _fake(monkeypatch)
    r = AJ.enviar_aviso(ATOR, "Manutenção", "Hoje às 22h")
    assert r["enviados"] == 2 and len(f.notifs) == 2
    assert f.notifs[0][1]["titulo"] == "📢 Manutenção"
    assert len(f.cfg) == 1
