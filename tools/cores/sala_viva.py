"""Cores da tela inicial: troca o azul apagado da arte pelo azul-marinho da imagem aprovada (medido nela), guardando a luz do desenho e as luzes quentes da cidade.
Uso: python3 tools/cores/sala_viva.py <arte original> <saída.webp>   (sempre a partir da arte original: git show 7e368cb:app/assets/inicio/sala.webp)"""
import sys

import numpy as np
from PIL import Image

LUZ = [0, .05, .095, .13, .175, .24, .34, .50, .70, .90, 1]
RAMPA = np.array([(5, 22, 66), (6, 28, 78), (8, 38, 96), (10, 46, 108), (15, 58, 126), (24, 72, 142), (40, 92, 160), (70, 124, 186), (118, 208, 232), (180, 246, 250), (236, 254, 255)], float)

im = Image.open(sys.argv[1]).convert('RGBA')
a = np.asarray(im).astype(float)
c, r, g, b = a[..., :3], a[..., 0], a[..., 1], a[..., 2]
luz = (c @ [.30, .52, .18]) / 255
azul = np.stack([np.interp(luz, LUZ, RAMPA[:, i]) for i in range(3)], -1)
# o que é quente ou verde no desenho (janelas, lâmpadas, velas do gráfico) fica com a cor dele, mais forte
quente = np.clip((np.maximum(r - b * .95, (g - np.maximum(r, b)) * .9) - 2) / 22, 0, 1)[..., None]
m = c.mean(-1, keepdims=True)
forte = np.clip((m + (c - m) * 1.6) * 1.25, 0, 255)
f = azul * (1 - quente) + forte * quente
Image.fromarray(np.dstack([f, a[..., 3]]).round().clip(0, 255).astype('uint8'), 'RGBA' if a[..., 3].min() < 255 else 'RGBA').save(sys.argv[2], quality=86, method=6)
