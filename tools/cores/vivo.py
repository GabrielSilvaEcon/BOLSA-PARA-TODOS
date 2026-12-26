"""Paleta viva: leva o azul-petróleo quase preto para o azul-real e o dourado fosco para o dourado forte, no código e nas artes do app.

A mesma conta vale para uma cor do código e para um pixel da arte, então o que é desenhado continua casando com o que é imagem.
Não mexe em pessoas, marcas, brasões, moedas nem no que o jogador compra (cenários, gráficos, molduras).
Já foi aplicada no app inteiro: rodar de novo clareia outra vez. Use só em arquivos novos:  python3 tools/cores/vivo.py app/assets/x/nova.webp app/lib/nova.dart
"""
import re
import sys

import cv2
import numpy as np
from PIL import Image

FORA = re.compile(r"assets/(?:idiomas/[^/]+/)?(avatares|logos|personagem|emotes|moedas|molduras|golpe|fonts|som|arena|notif)/|assets/(abertura|logo_th|mascote)|/brasao_|/moeda_|/medalha|/cenario_|/fbat_|/escudo_"
                  r"|/corpo_|/danca|/trono_|/video_|/logo_|/urso|_urso|/av_|/item_|/cabeca|"
                  r"lib/(escudo|visual_batalha|emotes|corpo_inteiro|corpo_quadros|previa_item|config|versao)\.dart|lib/personagem/(personagem|cenario|aro_vip)\.dart|lib/cla/cla_arte\.dart|lib/mesa/golpe_|lib/idioma/")
MEIA = re.compile(r"lib/(mesa/|grafico)|assets/(mesa_incompleta)/")     # onde se lê o gráfico: o fundo fica mais escuro


def _rampa(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def vivo(rgb, forca=1.0):
    """rgb: float32 0..1 (n, m, 3)."""
    hsv = cv2.cvtColor(rgb.astype(np.float32), cv2.COLOR_RGB2HSV)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    azul = _rampa(h, 168, 192) * (1 - _rampa(h, 250, 272)) * _rampa(s, .12, .45) * (1 - _rampa(v, .5, .8)) * forca
    ouro = _rampa(h, 29, 36) * (1 - _rampa(h, 54, 62)) * _rampa(s, .3, .5) * _rampa(v, .3, .6)
    h2 = h + azul * (224 - h) * .62
    v2 = v + azul * np.clip(1 - v / .66, 0, 1) * .40 * (.52 + 1.4 * v)
    s2 = s * (1 + .10 * azul * (1 - _rampa(s, .7, .95))) + ouro * (1 - s) * .32
    v2 = v2 + ouro * (1 - v2) * .35
    return np.clip(cv2.cvtColor(np.stack([h2, np.clip(s2, 0, 1), np.clip(v2, 0, 1)], -1).astype(np.float32), cv2.COLOR_HSV2RGB), 0, 1)


def cor(hexa, forca=1.0):
    a, r, g, b = (int(hexa[i:i + 2], 16) for i in (0, 2, 4, 6))
    if a < 0xE0 and max(r, g, b) < 0x40:                                # véus e sombras continuam escuros
        return hexa
    alto, baixo = max(r, g, b), min(r, g, b)
    if 0x70 <= alto <= 0xD0 and b == alto and .05 < 1 - baixo / alto < .5:   # letra cinza-azulada: clareia para continuar legível no azul novo
        k = 1 + .30 * (0xD8 - alto) / 0x68
        r, g, b = (min(255, round(x * k + (alto - x) * .15)) for x in (r, g, b))
    n = np.rint(vivo(np.array([[[r, g, b]]], np.float32) / 255, forca)[0, 0] * 255).astype(int)
    return f"{a:02X}{n[0]:02X}{n[1]:02X}{n[2]:02X}"


def codigo(p):
    s, f = open(p, encoding="utf-8").read(), .5 if MEIA.search(p) else 1.0
    n = re.sub(r"0x([0-9A-Fa-f]{8})\b", lambda m: "0x" + cor(m[1], f), s)
    if n != s:
        open(p, "w", encoding="utf-8").write(n)
    return n != s


def arte(p):
    im = Image.open(p)
    if getattr(im, "n_frames", 1) > 1:
        return False
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255
    rgb, al = a[..., :3], a[..., 3:]
    liso = cv2.bilateralFilter(np.ascontiguousarray(rgb), 7, .035, 5)       # tira o quadriculado da compressão antes de clarear
    escuro = 1 - _rampa(rgb.max(-1, keepdims=True), .25, .45)
    rgb = rgb * (1 - escuro) + liso * escuro
    novo = vivo(rgb, .5 if MEIA.search(p) else 1.0)
    peso = 1 - (1 - _rampa(al, .55, .95)) * (1 - _rampa(rgb.max(-1, keepdims=True), .15, .3))   # sombra transparente fica como é
    novo = rgb * (1 - peso) + novo * peso
    visto = al[..., 0] > .5
    if not visto.any() or np.abs(novo - rgb)[visto].mean() < .004:
        return False
    ruido = np.random.default_rng(7).random(novo.shape[:2])[..., None] - .5  # desfaz as faixas nos degradês
    o = np.concatenate([np.clip(np.rint(novo * 255 + ruido * .9), 0, 255), np.rint(al * 255)], -1).astype(np.uint8)
    out = Image.fromarray(o, "RGBA")
    if im.mode == "RGB" or (al >= 1).all():
        out = out.convert("RGB")
    out.save(p, "WEBP", quality=88, method=5)
    return True


if __name__ == "__main__":
    for p in sys.argv[1:]:
        if FORA.search(p):
            continue
        if (codigo if p.endswith(".dart") else arte)(p):
            print(p)
