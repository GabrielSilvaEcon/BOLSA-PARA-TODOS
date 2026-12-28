"""Filtro das conversas: cobre palavrão, recusa ofensa grave e dado pessoal, e deixa passar a conversa normal de mercado."""
import pytest

import filtro_texto as F

NORMAIS = [
    "Comprei PETR4 a 38,50 e o stop ficou em 37,90", "lucro de T$ 1.234.567,89 hoje!", "+1.000.000 de patrimônio", "+12.500.000.000", "T$ 11987654321", "+150000000",
    "subiu 9% em 2026, 10:30 da manhã", "o computador travou, disputa boa", "o indicador retardado engana menos", "estou na bicha do banco", "o mercado não se verga",
    "a rua está cheia, subi 20% hoje", "olha a análise do vizinho", "vendi no topo.comprei no fundo", "eu vi a dor do stop", "que rola hoje na guerra?",
    "Facebook subiu 3%", "a ação do Facebook caiu", "topo em 128.450 e fundo em 127.900", "faltam 10.000.000 para a meta", "assisti o replay", "vale 12345-67", "ganhei de 10 a 3 @ana",
    "o macaco velho não cai em rompimento falso", "vamos denunciar esse golpe", "preço médio 98765.4321", "1111 2222 3333", "se matar o alvo eu saio", "quanto tempo falta?",
]


@pytest.mark.parametrize("t", NORMAIS)
def test_conversa_normal_passa_igual(t):
    assert F.recusa(t) is None and F.cobrir(t) == t


@pytest.mark.parametrize("t,certo", [
    ("que merda de stop", "que m**** de stop"), ("MERRRDA!", "M******!"), ("m.e.r.d.a", "m********"), ("p0rra", "p****"), ("vai tomar no cu", "vai t**********"),
    ("Cuzão", "C****"), ("what the fuck", "what the f***"), ("coño!", "c***!"), ("foda-se", "f******"), ("merda, porra", "m****, p****")])
def test_palavrao_sai_coberto(t, certo):
    assert F.recusa(t) is None and F.cobrir(t) == certo


@pytest.mark.parametrize("t", ["seu macaco", "vai se matar", "manda nudes", "manda uma foto pelada", "send nudes", "foto sua sem roupa", "kill yourself", "n1gger", "vou te estuprar"])
def test_ofensa_grave_e_pedido_sexual_sao_recusados(t):
    assert F.recusa(t) == F.MSG_GRAVE


@pytest.mark.parametrize("t", [
    "me liga 11987654321", "(11) 98765-4321", "11 9 8765 4321", "+55 11 98765-4321", "98765-4321", "(11) 3456-7890", "+351 912 345 678", "ana@gmail.com", "ana arroba gmail ponto com",
    "entra em www.site.com.br", "https://x.y", "ganhe em lucrofacil.com", "t.me/grupo", "me chama no zap", "meu insta é ana", "passa seu whats", "insta: ana", "discord @ana",
    "moro na Rua das Flores, 123", "Av. Paulista 1000", "cep 01310-100", "meu cpf 529.982.247-25", "52998224725", "4111 1111 1111 1111"])
def test_dado_pessoal_e_link_sao_recusados(t):
    assert F.recusa(t) == F.MSG_DADOS


def test_nomes():
    for n in ("xXmerdaXx", "M3rda", "caralho99", "H1tler", "fuckYou", "p.o.r.r.a", "Cuzão"):
        assert F.improprio(n), n
    for n in ("Ana Trader", "Lobos do Mercado", "Bruno99", "Computador", "Renata", "Caçadores", "Nazaré", "Ignazio", "Vamos compor rato e gato"):
        assert not F.improprio(n), n
