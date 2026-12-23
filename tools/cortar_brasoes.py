"""Corta as folhas de brasões de clã (fundo magenta, 2 linhas x 4) em peças com transparência, para app/assets/cla/.

Uso: python tools/cortar_brasoes.py folha.jpg pasta_de_saida id1 id2 ... id8   (na ordem de leitura)
"""
from __future__ import annotations

import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ALTURA = 320


def cortar(folha: Path) -> list[Image.Image]:
    im = np.asarray(Image.open(folha).convert("RGB")).astype(float)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    fundo = ((r > 170) & (b > 170) & (g < 110)).astype(np.uint8)
    _, rot, st, _ = cv2.connectedComponentsWithStats(1 - fundo)
    minimo = im.shape[0] * im.shape[1] * .02
    pecas = [(i, s) for i, s in enumerate(st) if i and s[4] > minimo]
    if len(pecas) != 8:
        raise ValueError(f"esperava 8 brasões, achei {len(pecas)}")
    pecas.sort(key=lambda p: (p[1][1] > im.shape[0] / 2, p[1][0]))
    saida = []
    for i, (x, y, w, h, _) in pecas:
        m = np.zeros((h + 2, w + 2), np.uint8)
        m[1:-1, 1:-1] = rot[y:y + h, x:x + w] == i
        contornos, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        cv2.drawContours(m, contornos, -1, 1, cv2.FILLED)                         # tapa furos: o interior do escudo é sempre peça
        dentro = cv2.erode(m, np.ones((5, 5), np.uint8))                          # tira a franja misturada com o magenta
        alfa = cv2.GaussianBlur(dentro * 255, (3, 3), 0)[1:-1, 1:-1]
        cor = im[y:y + h, x:x + w].copy()
        borda = cv2.erode(m, np.ones((13, 13), np.uint8))[1:-1, 1:-1] == 0
        sobra = np.clip(np.minimum(cor[..., 0], cor[..., 2]) - cor[..., 1], 0, None) * borda   # resto de magenta só no contorno
        cor[..., 0] -= sobra
        cor[..., 2] -= sobra
        peca = Image.fromarray(np.dstack([cor, alfa]).clip(0, 255).astype(np.uint8), "RGBA")
        peca = peca.crop(peca.getchannel("A").getbbox())
        saida.append(peca.resize((round(peca.width * ALTURA / peca.height), ALTURA), Image.LANCZOS))
    return saida


if __name__ == "__main__":
    ids = sys.argv[3:]
    if len(ids) != 8:
        raise SystemExit(__doc__)
    for nome, p in zip(ids, cortar(Path(sys.argv[1]))):
        p.save(Path(sys.argv[2]) / f"brasao_{nome}.webp", quality=88, method=6)
        print(nome, p.size)
