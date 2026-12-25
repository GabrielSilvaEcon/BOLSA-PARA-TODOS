"""Escreve a frase de cada figurinha em outro idioma, no lugar da frase em português.

Uso: python3 tools/idiomas/emotes.py <Bangers-Regular.ttf>   (fonte livre, OFL: github.com/google/fonts/tree/main/ofl/bangers)
Saída: app/assets/idiomas/<código>/emotes/*.webp, do mesmo tamanho das originais. A frase falada pelo leitor de tela vem do dicionário.
"""
import pathlib
import sys
from multiprocessing import Pool

from PIL import Image, ImageDraw, ImageFilter, ImageFont

RAIZ = pathlib.Path(__file__).resolve().parents[2] / "app/assets"
# emote: (topo da frase antiga, en, es, pt-PT ou None quando a brasileira serve). Cores: w branca, o dourada, k preta, r vermelha, g verde, n laranja
FRASES = {
    "agora_vai": (258, "w:HERE WE GO", "w:AHORA SÍ", None),
    "arrasta": (262, "o:REST IN PIPS", "o:QEPD MI CUENTA", None),
    "avisei": (260, "w:I TOLD YOU", "w:TE LO DIJE", "w:EU AVISEI"),
    "baleia": (262, "k:WHALE ALERT", "k:LLEGÓ LA BALLENA", None),
    "cai_sobe": (264, "w:IT WILL |o:BOUNCE", "w:LO QUE BAJA |o:SUBE", None),
    "calabreso": (260, "w:EASY THERE, BRO", "w:TRANQUILO, COMPA", "w:CALMA LÁ, PÁ"),
    "cheiro_stop": (262, "o:SMELLS LIKE STOP", "o:HUELE A STOP", None),
    "confia": (250, "o:TRUST ME, BRO", "o:CONFÍA", None),
    "correcao": (246, "w:JUST A |r:CORRECTION", "w:SOLO ES |r:CORRECCIÓN", None),
    "cozinhar": (262, "o:LET ME COOK", "o:DÉJAME COCINAR", None),
    "de_lado": (238, "w:GOING SIDEWAYS", "w:ANDA LATERAL", "w:ESTÁ DE LADO"),
    "dia_pago": (250, "g:BILLS PAID", "g:DÍA PAGADO", None),
    "esperando": (264, "k:WAITING FOR PROFIT", "k:ESPERANDO GANANCIA", None),
    "estourar": (252, "o:ABOUT TO POP", "o:VA A TRONAR", "o:VAI REBENTAR"),
    "faca": (254, "w:FALLING |r:KNIFE", "w:CUCHILLO |r:CAYENDO", None),
    "gato": (260, "n:DEAD CAT BOUNCE", "n:REBOTE DEL GATO", None),
    "kkkkk": (258, "w:LMAO", "w:JAJAJA", "w:AHAHAH"),
    "longo_prazo": (256, "w:NOW IT'S |o:LONG TERM", "w:YA ES |o:LARGO PLAZO", None),
    "mais_um": (258, "w:JUST ONE MORE TRADE", "w:SOLO UN TRADE MÁS", None),
    "mao_alface": (252, "k:LETTUCE HANDS", "k:MANOS DE LECHUGA", None),
    "mao_diamante": (252, "k:DIAMOND HANDS", "k:MANOS DE DIAMANTE", None),
    "morri": (252, "k:I'M DEAD", "k:ME MORÍ", None),
    "no_bolso": (262, "o:BAG SECURED", "o:AL BOLSILLO", None),
    "olhando": (252, "w:JUST WATCHING", "w:SOLO MIRANDO", "w:SÓ A VER"),
    "pra_lua": (252, "k:TO THE MOON", "k:A LA LUNA", "k:PARA A LUA"),
    "preco_medio": (246, "o:AVERAGING DOWN", "o:PROMEDIANDO", None),
    "sardinha": (254, "k:SARDINE", "k:SARDINA", None),
    "sobe_cai": (260, "w:IT WILL |o:DROP", "w:LO QUE SUBE |o:BAJA", None),
    "stopou": (254, "k:STOPPED OUT", "k:STOPEADO", None),
    "topo": (262, "w:BOUGHT THE TOP", "w:COMPRÉ EN EL TECHO", None),
    "tudo_bem": (256, "w:THIS IS FINE", "w:TODO BIEN", "w:ESTÁ TUDO BEM"),
    "valeu_sardinha": (258, "w:THANKS, SARDINE", "w:GRACIAS, SARDINA", "w:OBRIGADO, SARDINHA"),
    "violinado": (258, "w:STOP HUNTED", "w:ME BARRIERON", "w:LEVEI STOP"),
}
CORES = {"w": ((255, 255, 255), (255, 255, 255)), "o": ((255, 214, 120), (226, 150, 45)), "k": ((16, 16, 20), (16, 16, 20)), "r": ((240, 84, 84), (200, 34, 40)), "g": ((108, 214, 116), (48, 160, 74)), "n": ((255, 178, 92), (232, 124, 34))}
S = 3  # desenha grande e reduz


def letras(frase, fonte):
    """As letras da frase: (máscara inteira, imagem colorida)."""
    partes = [(p[0], p[2:]) for p in frase.split("|")]
    f = ImageFont.truetype(fonte, 60 * S)
    larg = int(sum(f.getlength(t) for _, t in partes)) + 24 * S
    m = Image.new("L", (larg, 90 * S))
    cor = Image.new("RGB", m.size)
    x = 12 * S
    for c, t in partes:
        um = Image.new("L", m.size)
        ImageDraw.Draw(um).text((x, 8 * S), t, font=f, fill=255)
        a, b = CORES[c]
        topo, _, _, fim = um.getbbox()[1], 0, 0, um.getbbox()[3]
        deg = Image.new("RGB", (1, m.height))
        for y in range(m.height):
            k = min(1, max(0, (y - topo) / (fim - topo)))
            deg.putpixel((0, y), tuple(round(p + (q - p) * k) for p, q in zip(a, b)))
        cor.paste(deg.resize(m.size), mask=um)
        m.paste(255, mask=um)
        x += int(f.getlength(t))
    cx = m.getbbox()
    return m.crop(cx), cor.crop(cx), partes


def engorda(m, r):
    """Engrossa a máscara r pontos para todo lado."""
    q = Image.new("L", (m.width + 2 * r, m.height + 2 * r))
    q.paste(m, (r, r))
    return q.filter(ImageFilter.GaussianBlur(r / 2)).point(lambda v: 255 if v > 14 else 0)


def carimbo(im, t, fonte):
    """O carimbo PAGO da conta, em outro idioma."""
    g = Image.new("RGBA", (72 * S, 28 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    d.rectangle((0, 0, *g.size), fill=(243, 240, 230, 255))
    d.text((36 * S, 14 * S), t, font=ImageFont.truetype(fonte, 25 * S), fill=(58, 160, 92, 255), anchor="mm")
    g = g.rotate(14, expand=True, resample=Image.BICUBIC).resize((78, 47), Image.LANCZOS)
    im.alpha_composite(g, (203 - 39, 203 - 23))


def faz(arte, topo, frase, fonte):
    im = Image.open(arte).convert("RGBA")
    if frase == "g:BILLS PAID":
        carimbo(im, "PAID", fonte)
    base = im.resize((im.width * S, im.height * S), Image.LANCZOS)
    # a etiqueta branca cobre a frase antiga inteira
    velha = im.crop((0, topo + 8, im.width, im.height)).split()[3].point(lambda v: 255 if v > 90 else 0).getbbox()
    fim = topo + 8 + velha[3]
    if arte.stem == "kkkkk":  # a mesa passa por trás da frase
        velha = (82, 0, 240, velha[3])
    m, cor, partes = letras(frase, fonte)
    alt = (fim - topo - 17) * S
    larg = min(296 * S, max((velha[2] - velha[0] - 44) * S, int(m.width * alt / m.height * .92)))
    larg = min(larg, int(m.width * alt / m.height * 1.18))
    m, cor = m.resize((larg, alt), Image.LANCZOS), cor.resize((larg, alt), Image.LANCZOS)
    x, y = (im.width * S - larg) // 2, (topo + 9) * S
    cam = Image.new("L", base.size)
    d = ImageDraw.Draw(cam)
    e, dr = min(velha[0], x // S - 12), max(velha[2], (x + larg) // S + 12)
    e, dr = max(2, e), min(im.width - 2, dr)
    inc = 7 * S  # as etiquetas são um pouco inclinadas, como as letras
    d.polygon([(e * S + inc, topo * S), (dr * S, topo * S), (dr * S - inc, fim * S), (e * S, fim * S)], fill=255)
    cam = cam.filter(ImageFilter.GaussianBlur(5 * S)).point(lambda v: 255 if v > 118 else 0)
    base.paste((255, 255, 255, 255), mask=cam.filter(ImageFilter.GaussianBlur(S / 2)))
    if partes[0][0] != "k":  # contorno escuro nas letras claras
        r = 4 * S
        g = engorda(m, r).filter(ImageFilter.GaussianBlur(S / 2))
        base.paste((16, 20, 40, 255), (x - r, y - r), g)
    base.paste(cor, (x, y), m)
    return base.resize(im.size, Image.LANCZOS)


def uma(x):
    nome, topo, cod, frase, fonte = x
    d = RAIZ / "idiomas" / cod / "emotes"
    d.mkdir(parents=True, exist_ok=True)
    faz(RAIZ / f"emotes/{nome}.webp", topo, frase, fonte).save(d / f"{nome}.webp", quality=88, method=4)


if __name__ == "__main__":
    so = sys.argv[2:]  # sem nomes, faz todas
    lista = [(nome, topo, cod, frase, sys.argv[1]) for nome, (topo, *por) in FRASES.items() for cod, frase in zip(("en", "es", "pt-PT"), por) if frase and (not so or nome in so)]
    with Pool(3) as p:
        p.map(uma, lista)
    print(len(lista), "figurinhas")
