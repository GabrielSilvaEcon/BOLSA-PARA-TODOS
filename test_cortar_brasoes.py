"""Corte das folhas de brasões (fundo magenta, 2 x 4): acha os 8, em ordem de leitura, sem sobra de magenta."""
import numpy as np
import pytest
from PIL import Image, ImageDraw

from tools import cortar_brasoes as B


def _folha(tmp_path, n=8):
    im = Image.new("RGB", (800, 540), (255, 0, 255))
    d = ImageDraw.Draw(im)
    for i in range(n):
        x, y = 30 + (i % 4) * 195, 30 + (i // 4) * 260
        d.rectangle((x, y, x + 140, y + 200), fill=(20 + i * 25, 90, 40))
    p = tmp_path / "f.png"
    im.save(p)
    return p


def test_corta_os_oito_em_ordem_e_sem_magenta(tmp_path):
    pecas = B.cortar(_folha(tmp_path))
    assert len(pecas) == 8
    assert [round((p.getpixel((p.width // 2, p.height // 2))[0] - 20) / 25) for p in pecas] == list(range(8))
    for p in pecas:
        a = np.asarray(p).astype(int)
        visivel = a[a[..., 3] > 40]
        assert p.height == B.ALTURA
        assert (np.minimum(visivel[:, 0], visivel[:, 2]) - visivel[:, 1]).max() < 40


def test_folha_com_numero_errado_de_brasoes_e_recusada(tmp_path):
    with pytest.raises(ValueError):
        B.cortar(_folha(tmp_path, n=7))
