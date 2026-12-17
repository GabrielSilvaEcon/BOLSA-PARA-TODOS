"""Emotes no Trade Battle online: só visuais, entregues ao adversário pela consulta da partida, com limite anti-spam."""
import pytest

import trader_online_dados as OL
from test_busca_adversario import mundo  # noqa: F401
from test_social_api import dois  # noqa: F401


def _partida(mundo):
    a, b = mundo[0], mundo[1]
    OL.buscar(a, "rapida", OL.time.time())
    r = OL.buscar(b, "rapida", OL.time.time())
    return a, b, r["id"]


def test_emote_chega_ao_adversario_marcado_como_dele(mundo):
    a, b, pid = _partida(mundo)
    OL.enviar_emote(pid, a, "gg")
    vb = OL.ler(pid, b)["emotes"]
    va = OL.ler(pid, a)["emotes"]
    assert [(x["e"], x["voce"]) for x in vb] == [("gg", False)]
    assert [(x["e"], x["voce"]) for x in va] == [("gg", True)]


def test_emote_invalido_e_spam_sao_recusados(mundo):
    a, b, pid = _partida(mundo)
    with pytest.raises(OL.ErroSala):
        OL.enviar_emote(pid, a, "palavrao")
    t = OL.time.time()
    OL.enviar_emote(pid, a, "touro", t)
    with pytest.raises(OL.ErroSala):
        OL.enviar_emote(pid, a, "urso", t + 1)                      # menos de 3 s depois
    OL.enviar_emote(pid, b, "urso", t + 1)                          # o outro jogador pode
    OL.enviar_emote(pid, a, "urso", t + OL.EMOTE_INTERVALO_S + 0.1)


def test_quem_nao_joga_nao_manda_emote(mundo):
    a, b, pid = _partida(mundo)
    with pytest.raises(OL.ErroSala):
        OL.enviar_emote(pid, "intruso@x.com", "gg")


def test_emote_antigo_some_e_nao_mexe_no_jogo(mundo):
    a, b, pid = _partida(mundo)
    t = OL.time.time()
    antes = OL._row(pid)["dados"]["p"]
    OL.enviar_emote(pid, a, "fogo", t)
    assert OL._row(pid)["dados"]["p"] == antes                       # o estado do jogo não muda
    assert OL.emotes_para(OL._row(pid)["dados"], b, t + OL.EMOTE_VIDA_S + 1) == []


def test_frase_rapida_chega_como_emote(mundo):
    a, b, pid = _partida(mundo)
    OL.enviar_emote(pid, a, "f_sorte")
    assert [(x["e"], x["voce"]) for x in OL.ler(pid, b)["emotes"]] == [("f_sorte", False)]
