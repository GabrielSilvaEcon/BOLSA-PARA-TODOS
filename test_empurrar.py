"""Avisos do servidor no celular: quem recebe, quando, em que idioma, e o que nunca vai no aviso."""
import datetime as dt

import pytest

import banco
import empurrar as P
import google_conta as G
import mensagens as M
from test_mensagens import A, B, amigos as amizade, db, h  # noqa: F401

DIA = dt.datetime(2026, 12, 28, 15, 0, tzinfo=dt.timezone.utc).timestamp()      # meio-dia no Brasil
CEL = "celular-de-teste-000000001"


class R:
    def __init__(self, s, t=""):
        self.status_code, self.text = s, t


@pytest.fixture
def fcm(monkeypatch):
    env, st = [], {"r": R(200)}
    monkeypatch.setattr(G, "conta", lambda: {"client_email": "x", "private_key": "y", "project_id": "proj"})
    monkeypatch.setattr(G, "pedir", lambda m, url, e, corpo=None, params=None: (env.append(corpo["message"]), st["r"])[1])
    st["env"] = env
    return st


def test_so_com_aparelho_de_dia_e_sem_repetir(fcm, db):
    e = A
    manda = lambda q=DIA, a="msg|1": P._enviar(e, "beto mandou uma mensagem", "Toque para ler", "conversas", a, q)  # noqa: E731
    assert manda() == 0                                                         # nenhum aparelho
    P.registrar(e, CEL, "en")
    assert manda(DIA + 11 * 3600) == 0                                          # 23h
    assert manda() == 1 and manda(DIA + 60) == 0 and manda(DIA + 60, "msg|2") == 1 and manda(DIA + 700) == 1
    m = fcm["env"][0]
    assert m["notification"] == {"title": "beto sent you a message", "body": "Tap to read"} and m["data"] == {"abrir": "mensagens"} and m["token"] == CEL
    for i in range(30):
        manda(DIA + 800 + i, f"x{i}")
    assert len(fcm["env"]) == P.POR_DIA


def test_app_apagado_sai_da_lista_e_celular_troca_de_dono(fcm, db):
    P.registrar(A, CEL, "pt-BR")
    P.registrar(B, CEL, "xx")
    ler = lambda e: [(a["t"], a["idioma"]) for a in (banco.sis_estado_ler(e, P.CH) or {}).get("ap", [])]  # noqa: E731
    assert P._enviar(A, "t", "x", "", "a", DIA) == 0 and not fcm["env"]
    assert ler(A) == [] and ler(B) == [(CEL, "pt-BR")]
    fcm["r"] = R(404)
    P._enviar(B, "t", "x", "", "a", DIA)
    assert ler(B) == []
    with pytest.raises(ValueError):
        P.registrar(B, "curto", "en")


def test_mensagem_e_pedido_avisam_sem_o_texto(monkeypatch, db):
    foi = []
    amizade(A, B)
    banco.sis_estado_gravar(B, "perfil_jogador", {"usuario": "bia"})
    monkeypatch.setattr(P, "avisar", lambda *a: foi.append(a))
    M.enviar(A, h(B), "segredo nosso", "k1")
    M.enviar(A, h(B), "segredo nosso", "k1")                # repetida: não avisa de novo
    assert len(foi) == 1 and foi[0][0] == B and "segredo" not in str(foi)
    banco.sis_notif_inserir(B, {"dedup": "d1", "titulo": "T", "texto": "x", "origem": "amigos", "pagina": "jogos-amigos"})
    banco.sis_notif_inserir(B, {"dedup": "d1", "titulo": "T", "texto": "x", "origem": "amigos", "pagina": "jogos-amigos"})
    banco.sis_notif_inserir(B, {"dedup": "d2", "titulo": "T", "texto": "x", "origem": "monitor"})
    assert len(foi) == 2


def test_sem_conta_do_google_nada_acontece(monkeypatch, db):
    monkeypatch.delenv(G.VARIAVEL, raising=False)
    monkeypatch.setattr(P._FILA, "submit", lambda *_: 1 / 0)
    P.avisar(A, "t", "x")


def test_todo_aviso_tem_traducao():
    for s in ("ana quer ser seu amigo", "ana aceitou sua solicitação de amizade", "ana mandou uma mensagem", "Toque para ler", "Toque para responder", "Você recebeu uma advertência",
              "Sua denúncia foi analisada", "ana desafiou você no Trade Battle", "Você saiu do clã", "Advertência no clã", "Novo líder no clã"):
        for i in ("en", "es"):
            assert P.traduzir(s, i) != s, (s, i)
    assert P.traduzir("Toque para ler", "pt-BR") == "Toque para ler"
