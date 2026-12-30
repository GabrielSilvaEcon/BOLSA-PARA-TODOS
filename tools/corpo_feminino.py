"""Corpo feminino: recorta as poses (fundo verde), tira a gola de trás para a cabeça do avatar entrar e encurta um pouco as pernas.
Grava app/assets/mulher/<pose>.webp, a máscara das cores em app/assets/uniforme/mulher_<pose>.webp e as medidas em app/lib/corpo_mulher.dart.
Uso: python tools/corpo_feminino.py <pasta com as poses .jpg> [pasta de assets]"""
import os
import sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ENT, A = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else 'app/assets').rstrip('/')
W, H = 1500, 2000
CIN, TOR, Q = 1060, 1700, .72          # da cintura ao tornozelo a perna encolhe para Q
RC, KD = 200, .60                      # raio da cabeça na arte de origem; tamanho dela para a cabeça masculina de raio 138,2
# pose: (arte masculina do mesmo lugar, tamanho, quanto a perna encolhe, x e y dos pés na arte masculina)
g_ = KD * 156.4 / 138.2
POSES = {'danca1': ('resultado/danca1', KD, Q, 387, 652), 'danca2': ('resultado/danca2', KD, Q, 235.5, 910), 'danca3': ('resultado/danca3', KD, Q, 257, 651),
         'danca4': ('resultado/danca4', KD, Q, 184.5, 673), 'trono_corpo1': ('resultado/trono_corpo1', .442, 1, 511.5, 980), 'trono_corpo2': ('resultado/trono_corpo2', .442, 1, 505, 984),
         'corpo_ergue': ('liga/corpo_ergue', .525, .85, 280, 822), 'pose1': ('golpe/pose1', g_, Q, 299, 766), 'pose2': ('golpe/pose2', g_, Q, 395, 761),
         'pose3': ('golpe/pose3', g_, Q, 491.5, 790), 'pose4': ('golpe/pose4', g_, Q, 263, 853),
         'pronta': ('resultado/corpo_festa', KD * 134.4 / 138.2, Q, 255.5, 895.9), 'vitoria': ('resultado/corpo_festa', KD * 134.4 / 138.2, Q, 255.5, 895.9),
         'triste': ('resultado/corpo_triste', KD * 128 / 138.2, Q, 342, 688), 'corpo_pe': (None, .326, Q, 0, 0)}
# onde a energia do golpe fica: ponto na arte masculina e o mesmo ponto na de origem dela
MAOS = {'pose1': ((107, 247), (470, 862)), 'pose2': ((168, 235), (470, 862)), 'pose3': ((200, 183), (300, 760)), 'pose4': ((92, 225), (330, 690))}
FONTE = {'danca4': 'cruzados', 'trono_corpo1': 'trono1', 'trono_corpo2': 'trono2', 'corpo_ergue': 'ergue', 'pose1': 'golpe1', 'pose2': 'golpe1', 'pose3': 'golpe3', 'pose4': 'golpe4', 'corpo_pe': 'triste'}


def abre(n):
    """RGBA 0..1 sem o verde, com os limites das peças em y (cintura e calcanhar) de cada coluna deixados para a máscara."""
    g = np.asarray(Image.open(f'{ENT}/{n}.jpg').convert('RGB').resize((W, H), Image.LANCZOS)).astype(float)
    m = np.maximum(g[..., 0], g[..., 2]); al = np.clip(1 - (g[..., 1] - m - 20) / 110, 0, 1); g[..., 1] = np.minimum(g[..., 1], m + 4)
    r, k = nd.label(al > .4); t = nd.sum(al > .4, r, range(1, k + 1)); al *= nd.binary_dilation(r == 1 + int(np.argmax(t)), iterations=3)
    return g, al


def gola(g, al):
    """(centro do rosto, transparência sem o fundo da gola, que ficaria na frente dele)."""
    cheio = al[:, 640:870] > .5; y0 = int(np.flatnonzero(cheio[500:].sum(1) > 60)[0]) + 500      # a borda de trás
    xs = np.flatnonzero(cheio[y0 + 4]) + 640; sx = int(xs.mean()); cor = np.median(g[y0 + 38:y0 + 48, sx - 12:sx + 12], (0, 1))
    r, _ = nd.label(nd.binary_opening((abs(g - cor).max(2) < 9) & (al > .9), iterations=1)); m = nd.binary_closing(r == r[y0 + 42, sx], iterations=4)
    ys, xs = np.nonzero(m); cx = (xs.min() + xs.max()) / 2; centro = (cx, y0 + 66 - RC)
    yy, xx = np.mgrid[:H, :W]; corta = np.zeros((H, W), bool)
    for x in range(xs.min(), xs.max() + 1):
        c = np.flatnonzero(m[:, x])
        if len(c): corta[y0 - 8 if abs(x - cx) < 70 else max(0, c[0] - 16):c[-1] + 2, x] = True
    corta &= np.hypot(xx - cx, yy - centro[1]) < RC * .97
    return centro, al * (1 - nd.gaussian_filter(corta.astype(float), 1.2))


def encurta(a, Q):
    """a = HxWxn; encolhe a faixa das pernas."""
    novo = round((TOR - CIN) * Q)
    f = np.concatenate([np.arange(CIN), CIN + (np.arange(novo) + .5) / Q - .5, np.arange(TOR, H)])
    i = np.clip(np.floor(f).astype(int), 0, H - 2); t = (f - i)[:, None, None]
    # média das linhas vizinhas, para não serrilhar
    return a[i] * (1 - t) + a[i + 1] * t


def mascara(g, al):
    """R = jaqueta e luvas, G = calça, B = tênis (0..1)."""
    d = [nd.gaussian_filter(g[..., k], 1.5) for k in range(3)]; r, v, b = d; lum = .3 * r + .59 * v + .11 * b; ok = al > .5
    sat = (np.max(d, 0) - np.min(d, 0)) / (np.max(d, 0) + 1)
    j = ok & (b - r > 28) & (sat > .4) & (lum < 130) & (lum > 18); c = ok & (sat < .33) & (lum > 22) & (lum < 75)
    t = ok & (lum > 165) & (sat < .16) & (np.arange(H)[:, None] > 1400)
    def limpa(m, area):
        m = nd.binary_opening(m, iterations=2); q, n = nd.label(m); s = nd.sum(m, q, range(1, n + 1)); return np.isin(q, 1 + np.flatnonzero(s > area))
    ms = [limpa(j, 900), limpa(c, 2500), limpa(t, 900)]
    ds = np.stack([nd.distance_transform_edt(~m) for m in ms]); qual, perto = ds.argmin(0), ds.min(0)
    return np.stack([nd.gaussian_filter(((qual == k) & (perto < 60) & (al > .02)).astype(float), 1) for k in range(3)], -1)


def energia(n):
    """(luz do golpe tirada da arte masculina, ponto dela que encosta nas mãos)."""
    m = Image.open(f'{A}/golpe/{n}.webp').convert('RGBA'); a = np.asarray(m).astype(float); h, w = a.shape[:2]; yy, xx = np.mgrid[:h, :w]; (mx, my), _ = MAOS[n]; d = np.hypot(xx - mx, yy - my)
    if n == 'pose1':
        o = np.zeros((h, w, 4)); t = np.clip(1 - d / 100, 0, 1); k = np.clip((40 - d) / 14, 0, 1)[..., None]
        o[..., :3] = (1 - k) * (90, 190, 255) + k * (225, 252, 255); o[..., 3] = 255 * np.maximum(k[..., 0], t ** 2 * .75); return o
    if n == 'pose4':
        a[..., 3] *= (xx > 40) & (xx < 150) & (yy < np.where(xx < 88, 178, 212)); return a
    fogo = np.clip((a[..., 0] - 150) / 60, 0, 1) * a[..., 3]
    if n == 'pose3':
        a[..., 3] = fogo * ((xx < 196) & ((yy < 262) | (xx < 185)) | (np.hypot((xx - 175) / 64, (yy - 183) / 64) < 1)); return a
    velas = (xx > 105) & (xx < 218) & (yy > 180) & (yy < 290)                      # os candles da bola, inteiros
    raio = (a[..., 2] > a[..., 0]) & (xx > 215) & (xx < 262) & (yy > 125) & (yy < 215)
    o = a.copy(); o[..., 3] = np.where(velas, a[..., 3], np.where(d < 80, fogo, np.where((xx < 112) | raio, np.maximum(fogo * np.clip((112 - xx) / 40, 0, 1), raio * np.clip((a[..., 2] - 150) / 60, 0, 1) * a[..., 3]), 0)))
    b = np.zeros((h, w, 4)); t = np.clip(d / 80, 0, 1)[..., None]                 # a bola por baixo tapa os buracos dos dedos dele
    b[..., :3] = (1 - t) * (255, 250, 215) + t * (250, 196, 88); b[..., 3] = np.where(d < 80, 255, 200 * np.clip(1 - (d - 80) / 45, 0, 1) ** 2)
    return np.asarray(Image.alpha_composite(Image.fromarray(b.astype('uint8')), Image.fromarray(o.astype('uint8')))).astype(float)


def faz(n):
    masc, k, Qp, px, py = POSES[n]; g, al = abre(FONTE.get(n, n)); mk = mascara(g, al); (cx, cy), al2 = gola(g, al)
    if n == 'corpo_pe': al2 = al
    # meia branca no tornozelo (como o corpo masculino, que não mostra pele)
    h = np.asarray(Image.fromarray(g.astype('uint8')).convert('HSV')).astype(int)
    pele = (np.arange(H)[:, None] > 1430) & (h[..., 0] < 22) & (h[..., 1] > 45) & (h[..., 1] < 125) & (h[..., 2] > 165); l = (g.mean(2) / 205).clip(.6, 1.1)
    for i, c in enumerate((226, 226, 236)): g[..., i] = np.where(pele, np.clip(c * l, 0, 255), g[..., i])
    mk[..., 2] *= ~pele
    a = encurta(np.dstack([g * al2[..., None], al2 * 255, mk * 255]), Qp)
    if n in ('pronta', 'vitoria'): x0, x1, y0, y1 = 375, 1143, 120, a.shape[0] - round(H - 1925)       # a mesma caixa: viram dois quadros
    else:
        ys, xs = np.nonzero(a[..., 3] > 8); x0, x1, y0, y1 = xs.min() - 4, xs.max() + 5, ys.min() - 4, ys.max() + 5
    pe = np.flatnonzero((a[:, :, 3] > 128).any(1)); chao = pe.max() - 10; pe = np.flatnonzero((a[chao - 50:chao, :, 3] > 128).any(0)); pes = ((pe.min() + pe.max()) / 2, chao)
    a = a[y0:y1, x0:x1]; tam = (round((x1 - x0) * k), round((y1 - y0) * k))
    can = [np.asarray(Image.fromarray(a[..., i].astype('float32')).resize(tam, Image.LANCZOS if i < 4 else Image.BOX)) for i in range(7)]
    A4 = np.clip(can[3], 0, 255); rgb = [np.where(A4 > 1, np.clip(can[i] * 255 / np.maximum(A4, 1), 0, 255), 0) for i in range(3)]
    im = Image.fromarray(np.dstack(rgb + [A4]).astype('uint8')); mm = Image.fromarray(np.dstack([np.clip(can[i], 0, 255) for i in (4, 5, 6)]).astype('uint8'))
    q = lambda x, y: np.array([(x - x0) * k, (y - y0) * k])
    # o lugar na caixa da arte masculina: os pés no mesmo chão; nos golpes de ataque, as mãos na mesma coluna
    canto = np.array([px, py]) - q(*pes); rosto = q(cx, cy) + canto
    if n in MAOS:
        (mx, my), (fx, fy) = MAOS[n]; mao = q(fx, fy)
        if n != 'pose4': canto[0] = mx - mao[0]
        rosto = q(cx, cy) + canto; e = Image.fromarray(np.clip(energia(n), 0, 255).astype('uint8')); e = e.crop((0, 0, 320, 480)); ex, ey = np.round(mao - (mx, my)).astype(int)
        bx, by = min(0, ex), min(0, ey); cw, ch = max(im.width, ex + e.width) - bx, max(im.height, ey + e.height) - by
        t = Image.new('RGBA', (cw, ch)); t.alpha_composite(e, (ex - bx, ey - by)); cor = Image.new('RGBA', (cw, ch)); cor.alpha_composite(im, (-bx, -by)); t = Image.alpha_composite(t, cor)
        if n in ('pose1', 'pose2'):                                       # a luz da bola nas mãos e na jaqueta
            v = np.asarray(t).astype(float); yy, xx = np.mgrid[:ch, :cw]; f = (np.clip(1 - np.hypot(xx - mao[0] + bx, yy - mao[1] + by) / 190, 0, 1) ** 2 * .45)[..., None] * np.asarray(cor)[..., 3:] / 255
            v[..., :3] += (np.array((110, 200, 255) if n == 'pose1' else (255, 200, 90)) - v[..., :3]) * f; t = Image.fromarray(v.astype('uint8'))
        m2 = Image.new('RGB', (cw, ch)); m2.paste(mm, (-bx, -by)); c = t.getchannel('A').point(lambda v: 255 if v > 3 else 0).getbbox(); im, mm = t.crop(c), m2.crop(c); canto = canto + (bx + c[0], by + c[1])
    return n, im, mm, canto, rosto, RC * k, ((CIN - y0) * k, (CIN + (TOR - CIN) * Qp - y0) * k)


def grava(n, im, mm):
    im.save(f'{A}/mulher/{n}.webp', quality=88, method=6); mm.resize(((mm.width + 1) // 2, (mm.height + 1) // 2), Image.BOX).save(f'{A}/uniforme/mulher_{n}.webp', quality=60, method=6)


if __name__ == '__main__':
    os.makedirs(f'{A}/mulher', exist_ok=True)
    with Pool(4) as p: r = {x[0]: x[1:] for x in p.imap(faz, POSES, 1)}
    f, v = r.pop('pronta'), r.pop('vitoria'); w, h = f[0].size; dois = []
    for i in (0, 1):
        t = Image.new(f[i].mode, (w * 2, h)); t.paste(f[i], (0, 0)); t.paste(v[i], (w, 0)); dois.append(t)
    grava('corpo_festa', *dois); t = r.pop('triste'); grava('corpo_triste', t[0], t[1])
    pe = r.pop('corpo_pe'); a, b = Image.new('RGBA', (228, 388)), Image.new('RGB', (228, 388)); o = ((228 - pe[0].width) // 2, 388 - pe[0].height); a.paste(pe[0], o); b.paste(pe[1], o); grava('corpo_pe', a, b)
    n1 = lambda x: f'{x:.1f}'.removesuffix('.0')
    l = ["part of 'uniforme.dart';", '', '// Gerado por tools/corpo_feminino.py: onde cada arte do corpo feminino fica na caixa da arte masculina de mesmo nome.', 'const _ela = {']
    for n, (im, mm, c, ro, raio, _) in r.items():
        grava(n, im, mm); l.append(f"  '{POSES[n][0]}': CorpoEla(Rect.fromLTWH({n1(c[0])}, {n1(c[1])}, {im.width}, {im.height}), Offset({n1(ro[0])}, {n1(ro[1])}), {n1(raio)}),")
    l += ['};', '', '/// As folhas dela: festa = pronta e braço erguido, lado a lado; triste = um quadro só. O movimento é feito na hora (corpo_inteiro.dart).', 'const folhasEla = {']
    for nome, x, rs, qn in (('corpo_festa', f, (f[3], v[3]), 2), ('corpo_triste', t, (t[3],), 1)):
        l.append(f"  'resultado/{nome}': FolhaEla(Rect.fromLTWH({n1(x[2][0])}, {n1(x[2][1])}, {x[0].width}, {x[0].height}), [{', '.join(f'Offset({n1(a)}, {n1(b)})' for a, b in rs)}], {n1(x[4])}, {n1(x[5][0])}, {n1(x[5][1])}),")
    l += ['};', '']
    open(f'{A}/../lib/corpo_mulher.dart', 'w').write('\n'.join(l)); print('\n'.join(l))
