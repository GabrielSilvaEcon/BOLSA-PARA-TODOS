"""Prepara os cenários do perfil: python3 tools/cenarios.py <pasta das artes> (arquivos <id>.jpg, 4:3).
Tira emblemas de marcas que a arte trouxe e grava app/assets/perfil/cenario_<id>.webp em 1280x960."""
import os
import sys

import cv2
import numpy as np

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "app", "assets", "perfil")
# (x0, y0, x1, y1) numa arte de 2000 de largura. "pinta": refaz o fundo por cima; "borra": deixa a figura sem detalhe.
RETOQUES = {
    "garagem": [("pinta", (594, 904, 626, 930)), ("pinta", (1666, 759, 1694, 783))],
    "italia": [("pinta", (324, 1098, 358, 1142)), ("pinta", (340, 988, 364, 1012))],
    "churrasco": [("pinta", (1308, 1032, 1338, 1062))],
    "setup": [("borra", (1858, 642, 1938, 818)), ("borra", (1956, 672, 2000, 866))],
}


def main(pasta):
    for arq in sorted(os.listdir(pasta)):
        nome = arq.rsplit(".", 1)[0]
        im = cv2.imread(os.path.join(pasta, arq))
        k = im.shape[1] / 2000
        for modo, caixa in RETOQUES.get(nome, []):
            x0, y0, x1, y1 = (int(v * k) for v in caixa)
            if modo == "pinta":
                m = np.zeros(im.shape[:2], np.uint8)
                cv2.ellipse(m, ((x0 + x1) // 2, (y0 + y1) // 2), ((x1 - x0) // 2, (y1 - y0) // 2), 0, 0, 360, 255, -1)
                im = cv2.inpaint(im, m, 5, cv2.INPAINT_TELEA)
            else:
                im[y0:y1, x0:x1] = cv2.GaussianBlur(im[y0:y1, x0:x1], (0, 0), 16 * k)
        im = cv2.resize(im, (1280, 960), interpolation=cv2.INTER_AREA)
        cv2.imwrite(os.path.join(SAIDA, f"cenario_{nome}.webp"), im, [cv2.IMWRITE_WEBP_QUALITY, 80])


if __name__ == "__main__":
    main(sys.argv[1])
