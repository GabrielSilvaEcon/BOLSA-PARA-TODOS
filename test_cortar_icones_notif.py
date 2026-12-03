"""Corte da cartela de ícones de notificação: 24 peças com nome, transparência e tamanho parecido."""
from pathlib import Path

import pytest

from tools import cortar_icones_notif as C

FOLHA = Path(__file__).parent / "docs" / "arte" / "notif_icones.png"


@pytest.fixture(scope="module")
def icones():
    return C.extrair_icones(FOLHA)


def test_24_icones_com_os_nomes_esperados(icones):
    assert len(icones) == 24 and set(icones) == set(C.NOMES) and len(set(C.NOMES)) == 24


def test_ordem_de_leitura_bate_com_a_cartela(icones):
    assert C.NOMES[0] == "variacao_preco" and C.NOMES[5] == "relatorio" and C.NOMES[11] == "batalha_cla"
    assert C.NOMES[12] == "ranking" and C.NOMES[20] == "sistema" and C.NOMES[23] == "missao"


def test_icones_quadrados_com_transparencia_nos_cantos_e_corpo_opaco(icones):
    for nome, im in icones.items():
        assert im.size == (C.LADO, C.LADO), nome
        a = im.getchannel("A")
        assert max(a.getpixel(p) for p in [(0, 0), (C.LADO - 1, 0), (0, C.LADO - 1), (C.LADO - 1, C.LADO - 1)]) < 20, nome
        assert a.getpixel((C.LADO // 2, C.LADO // 2)) > 200, nome


def test_gravar_cria_webp_com_alfa(icones, tmp_path):
    from PIL import Image
    arquivos = C.gravar(icones, tmp_path)
    assert len(arquivos) == 24 and all(p.suffix == ".webp" for p in arquivos)
    assert Image.open(tmp_path / "ranking.webp").mode == "RGBA"
