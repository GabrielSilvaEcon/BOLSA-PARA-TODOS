"""Corte da folha de arte dos Clãs: todas as peças, com transparência e medidas esperadas."""
from pathlib import Path

import pytest

from tools import cortar_arte_cla as C

FOLHA = Path(__file__).parent / "docs" / "arte" / "cla_folha1.png"
IDS = ["coroa", "lobo", "touro", "aguia", "leao", "dragao", "aguia_azul", "caveira"]


@pytest.fixture(scope="module")
def pecas():
    return C.extrair_pecas(FOLHA)


def test_extrai_todas_as_pecas(pecas):
    esperado = ({f"brasao_{i}" for i in IDS} | {f"bandeira_{i}" for i in IDS}
                | {f"medalha_{n}" for n in range(1, 7)} | {"urso_muralha", "muralha"})
    assert set(pecas) == esperado


def test_pecas_tem_transparencia_nos_cantos_e_corpo_opaco(pecas):
    for nome, im in pecas.items():
        if nome in ("urso_muralha", "muralha"):
            continue
        assert im.mode == "RGBA", nome
        a = im.getchannel("A")
        w, h = im.size
        cantos = [a.getpixel(p) for p in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]]
        assert max(cantos) < 20, (nome, cantos)
        assert a.getpixel((w // 2, h // 2)) > 200, nome


def test_brasoes_tem_tamanho_proximo_de_105_por_135(pecas):
    for i in IDS:
        w, h = pecas[f"brasao_{i}"].size
        assert 95 <= w <= 125 and 125 <= h <= 145, (i, w, h)


def test_bandeiras_divididas_tem_largura_parecida(pecas):
    a, b = pecas["bandeira_dragao"].width, pecas["bandeira_aguia_azul"].width
    assert abs(a - b) / max(a, b) < 0.15
    assert all(90 <= pecas[f"bandeira_{i}"].width <= 125 for i in IDS)


def test_urso_e_muralha_sao_opacos_e_largos(pecas):
    for nome in ("urso_muralha", "muralha"):
        assert pecas[nome].mode == "RGB" and pecas[nome].width > 900


def test_gravar_cria_webp_com_alfa(pecas, tmp_path):
    from PIL import Image
    arquivos = C.gravar(pecas, tmp_path)
    assert len(arquivos) == len(pecas) and all(p.suffix == ".webp" for p in arquivos)
    assert Image.open(tmp_path / "brasao_coroa.webp").mode == "RGBA"
    assert Image.open(tmp_path / "muralha.webp").mode in ("RGB", "RGBA")
