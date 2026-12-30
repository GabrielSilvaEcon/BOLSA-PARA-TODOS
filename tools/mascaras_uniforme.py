"""Máscaras do uniforme: para cada arte do corpo, uma imagem com metade do tamanho em que R = jaqueta e luvas, G = calça, B = tênis.
O app usa a máscara para trocar a cor de cada peça sem outra arte. Uso: python mascaras.py <pasta de assets>"""
import sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from scipy import ndimage as nd
A = sys.argv[1] if len(sys.argv) > 1 else 'app/assets/'
# arte: (quadro ou None, começo da calça em partes da altura, começo do tênis)
ARTES = {'resultado/danca1': (None, .48, .8), 'resultado/danca2': (None, .55, .84), 'resultado/danca3': (None, .48, .8), 'resultado/danca4': (None, .45, .8),
         'resultado/trono_corpo1': (None, .42, .78), 'resultado/trono_corpo2': (None, .36, .42), 'liga/corpo_ergue': (None, .54, .84),
         'resultado/corpo_pe': (None, .42, .8), 'golpe/pose1': (None, .485, .78), 'golpe/pose2': (None, .45, .8), 'golpe/pose3': (None, .48, .78), 'golpe/pose4': (None, .42, .8),
         'resultado/corpo_festa': ((289, 504), .5, .8), 'resultado/corpo_triste': ((374, 388), .42, .8)}

def quadro(a, yc, yt, reflexo=False):
    """a = RGBA 0..1; devolve HxWx3. reflexo = a luz do golpe deixa a calça azulada: abaixo de yc nada é jaqueta."""
    al = a[..., 3]; H, W = al.shape
    if al.max() < .1: return np.zeros((H, W, 3))
    bl = lambda x, s: nd.gaussian_filter(x, s)
    d = bl(al, 1.5) + 1e-4; rgb = np.stack([bl(a[..., k] * al, 1.5) / d for k in range(3)], -1)
    mx, mn = rgb.max(-1), rgb.min(-1); sat = (mx - mn) / (mx + 1e-4); lum = rgb @ (.3, .59, .11); dif = rgb[..., 0] - rgb[..., 2]
    y = np.arange(H)[:, None] / H; ok = al > .5
    semj = ok & (dif < -.085) & (sat > .385) & (lum > .09) & (lum < .5) & (y < (yc if reflexo else yt))
    semc = ok & (sat < (.75 if reflexo else .36)) & (lum > .11) & (lum < .27) & (dif > (-.35 if reflexo else -.12)) & (dif < .12) & (y > yc) & (y < .97)
    semt = ok & (lum > .62) & (sat < .25) & (y > yt)
    def limpa(m, area):
        m = nd.binary_opening(m, iterations=2); r, n = nd.label(m)
        if not n: return m
        t = nd.sum(m, r, range(1, n + 1)); return np.isin(r, 1 + np.flatnonzero(t > area))
    e = H * W; semj, semc, semt = limpa(semj, e * .0004), limpa(semc, e * .0008), limpa(semt, e * .0004)
    ds = np.stack([nd.distance_transform_edt(~m) if m.any() else np.full((H, W), 1e6) for m in (semj, semc, semt)])
    qual, perto = ds.argmin(0), ds.min(0)
    solido = al > .02
    return np.stack([bl(((qual == k) & (perto < .16 * H) & solido).astype(float), .8) for k in range(3)], -1)

def faz(n):
    q, yc, yt = ARTES[n]; m = Image.open(f'{A}/{n}.webp').convert('RGBA'); a = np.asarray(m) / 255.; o = np.zeros(a.shape[:2] + (3,))
    w, h = q or m.size
    for y in range(0, m.height - h + 1, h):
        for x in range(0, m.width - w + 1, w): o[y:y+h, x:x+w] = quadro(a[y:y+h, x:x+w], yc, yt, n.endswith('pose1'))
    r = Image.fromarray((o * 255).astype('uint8')).resize((m.width // 2, m.height // 2), Image.BOX)
    p = f'{A}/uniforme/{n.split("/")[1]}.webp'; r.save(p, quality=60, method=6); return p

if __name__ == '__main__':
    import os
    os.makedirs(f'{A}/uniforme', exist_ok=True)
    with Pool(4) as p:
        for x in p.imap(faz, ARTES): print(x, os.path.getsize(x) // 1024, 'KB')
