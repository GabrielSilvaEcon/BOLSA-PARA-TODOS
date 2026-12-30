"""Refaz em outro idioma os letreiros que são imagem (títulos de tela, avisos da partida, Vitória/Derrota/Empate).

Uso: python3 tools/idiomas/letreiros.py
Saída: app/assets/idiomas/<código>/<mesmo caminho da original>, com o mesmo tamanho. O app troca a imagem sozinho (lib/idioma/arte_idioma.dart).
"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

RAIZ = pathlib.Path(__file__).resolve().parents[2] / "app/assets"
FONTE = str(RAIZ / "fonts/Barlow-Bold.ttf")
OURO = [(255, 243, 190), (247, 208, 112), (205, 142, 48)]
PRATA = [(255, 255, 255), (226, 235, 246), (150, 168, 192)]
GELO = [(255, 255, 255), (214, 238, 255), (150, 205, 250)]
BRANCO = [(255, 255, 255)] * 3
S = 2

# imagem: {idioma: linhas}
TITULOS = {
    "amigos/titulo": {"en": "FRIENDS"},
    "amigos/titulo_procurar": {"en": "FIND A PLAYER", "es": "BUSCAR JUGADOR"},
    "config/titulo": {"en": "SETTINGS", "es": "AJUSTES", "pt-PT": "DEFINIÇÕES"},
    "conquistas/titulo": {"en": "ACHIEVEMENTS", "es": "LOGROS"},
    "estrategia/titulo": {"en": "STRATEGY", "es": "ESTRATEGIA"},
    "liga/t_ultimas": {"en": "RECENT MATCHES"},
    "mesa_incompleta/titulo": {"en": "INCOMPLETE DESK"},
    "relatorio/titulo": {"en": "TRADER REPORT", "es": "REPORTE DEL TRADER"},
    "resultado/t_compartilhar": {"en": "SHARE", "es": "COMPARTIR", "pt-PT": "PARTILHAR"},
    "sem_conexao/titulo": {"en": "NO CONNECTION", "es": "SIN CONEXIÓN", "pt-PT": "SEM LIGAÇÃO"},
    "treino/titulo": {"en": "TRAINING COMPLETE", "es": "ENTRENAMIENTO COMPLETO"},
    "treino/titulo_treino": {"en": "TRAINING", "es": "ENTRENAMIENTO"},
    "comeco/titulo_cofre": {"en": "WELCOME\nVAULT", "es": "COFRE DE\nBIENVENIDA"},
    "perfil/pj_titulo": {"en": "PROFILE"},
    "ordem/comprar": {"en": "BUY"},
    "ordem/vender": {"en": "SELL"},
    "ordem/historico": {"en": "HISTORY", "es": "HISTORIAL"},
}


def letreiro(t, larg, alt, cores=OURO, contorno=(52, 26, 10), grosso=.075, arco=0, solta=1.0):
    """Uma linha com degradê, contorno e um pouco de altura, cabendo em larg x alt (pontos da imagem)."""
    z = 3
    f = ImageFont.truetype(FONTE, 200)
    b = f.getbbox(t, anchor="ls")
    m = Image.new("L", (b[2] - b[0] + 20, b[3] - b[1] + 20))
    ImageDraw.Draw(m).text((10 - b[0], 10 - b[1]), t, font=f, fill=255, anchor="ls", stroke_width=2, stroke_fill=255)
    m = m.crop(m.getbbox())
    # a altura de referência é a das maiúsculas: acento e cedilha passam dela
    cap = f.getbbox("H", anchor="ls")
    topo, pe = max(0, cap[1] - b[1]), max(0, b[3] - cap[3])
    g = max(2, round(alt * grosso))
    livre = alt - 2 * g
    k = livre / (m.height if topo + pe > 0 else cap[3] - cap[1])
    if topo and not pe:
        k = livre / (m.height * .97)
    w = m.width * k
    aperta = min(solta, (larg - 2 * g) / w)
    if aperta < .82:
        k *= aperta / .82
        aperta = .82
    w, h = max(1, round(m.width * k * aperta * z)), max(1, round(m.height * k * z))
    m = m.resize((w, h), Image.LANCZOS)
    r = g * z
    tela = Image.new("L", (w + 2 * r + 2 * z, h + 2 * r + 2 * z + round(arco * z)))
    if arco:
        a = np.zeros((tela.height, tela.width), np.uint8)
        o = np.asarray(m)
        for x in range(w):
            d = round(arco * z * ((x - w / 2) / (w / 2)) ** 2)
            a[r + d:r + d + h, r + x] = o[:, x]
        tela = Image.fromarray(a)
    else:
        tela.paste(m, (r, r))
    largo = tela.filter(ImageFilter.GaussianBlur(r / 2)).point(lambda v: 255 if v > 12 else 0).filter(ImageFilter.GaussianBlur(z / 2))
    sai = Image.new("RGBA", tela.size, (0, 0, 0, 0))
    esc = Image.new("RGBA", tela.size, (*(c // 2 for c in contorno), 255))
    sai.paste(esc, (0, 2 * z), largo)
    sai.paste(Image.new("RGBA", tela.size, (*contorno, 255)), (0, 0), largo)
    y = np.linspace(0, 1, h)
    faixa = np.stack([np.interp(y, [.12, .5, .92], [c[i] for c in cores]) for i in range(3)], -1)
    cor = np.zeros((tela.height, tela.width, 3), np.uint8)
    for x in range(tela.width):
        d = round(arco * z * ((x - r - w / 2) / (w / 2)) ** 2) if arco else 0
        ys = np.clip(np.arange(tela.height) - r - d, 0, h - 1)
        cor[:, x] = faixa[ys]
    # brilho na borda de cima de cada letra
    luz = Image.fromarray(np.clip(np.asarray(tela, int) - np.roll(np.asarray(tela, int), 2 * z, 0), 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(z * .6))
    c = Image.fromarray(cor)
    c.paste((255, 253, 236), mask=luz.point(lambda v: int(v * .75)))
    sai.paste(c, (0, 0), tela)
    return sai.resize((round(sai.width / z), round(sai.height / z)), Image.LANCZOS)


def poe(im, t, cx, cy, larg, alt, **k):
    a = letreiro(t, larg, alt, **k)
    im.alpha_composite(a, (max(0, round(cx - a.width / 2)), max(0, round(cy - a.height / 2))))


def apaga(im, x0, y0, x1, y1):
    """Tira a letra de dentro de uma placa: cada coluna vai da cor logo acima até a cor logo abaixo."""
    a = np.asarray(im).astype(float)
    cima, baixo = a[y0 - 3:y0, x0:x1].mean(0), a[y1:y1 + 3, x0:x1].mean(0)
    k = np.linspace(0, 1, y1 - y0)[:, None, None]
    a[y0:y1, x0:x1] = cima[None] * (1 - k) + baixo[None] * k
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def abre(n):
    return Image.open(RAIZ / f"{n}.webp").convert("RGBA")


def grava(im, cod, n):
    p = RAIZ / "idiomas" / cod / f"{n}.webp"
    p.parent.mkdir(parents=True, exist_ok=True)
    im.save(p, quality=90, method=5)


def titulos():
    for n, por in TITULOS.items():
        o = abre(n)
        x0, y0, x1, y1 = o.split()[3].point(lambda v: 255 if v > 120 else 0).getbbox()
        for cod, t in por.items():
            im = Image.new("RGBA", o.size, (0, 0, 0, 0))
            ls = t.split("\n")
            h = (y1 - y0) / len(ls)
            for i, l in enumerate(ls):
                poe(im, l, (x0 + x1) / 2, y0 + h * (i + .5), x1 - x0, h * .98)
            grava(im, cod, n)


def avisos():
    for cod, t in (("en", "MARKET CLOSED!"), ("es", "¡MERCADO CERRADO!")):
        im = apaga(abre("avisos/fechado"), 80, 172, 1130, 282)
        poe(im, t, 603, 226, 1030, 98)
        grava(im, cod, "avisos/fechado")
    for cod, t, s in (("en", "FINAL STRETCH", "2X PROFIT ON THE SCORE"), ("es", "RECTA FINAL", "GANANCIA 2X EN EL MARCADOR")):
        im = apaga(abre("avisos/reta_final"), 375, 76, 1040, 248)
        poe(im, t, 708, 131, 660, 104)
        poe(im, s, 708, 215, 650, 52, cores=BRANCO, contorno=(60, 14, 16), grosso=.09)
        grava(im, cod, "avisos/reta_final")
    for cod, t in (("en", "SETUP ACTIVATED"), ("es", "SETUP ACTIVADO")):
        im = apaga(abre("avisos/setup"), 298, 92, 1080, 196)
        poe(im, t, 688, 144, 770, 92, cores=GELO, contorno=(16, 44, 84))
        grava(im, cod, "avisos/setup")
    for cod, t in (("en", "STOP"), ("es", "ALTO")):
        im = apaga(abre("avisos/pare"), 43, 68, 113, 104)
        poe(im, t, 78, 86, 72, 32, cores=[(66, 30, 16)] * 3, contorno=(240, 122, 62), grosso=.05)
        grava(im, cod, "avisos/pare")
    for cod, t in (("en", "ACTIVATE"), ("es", "ACTIVAR")):
        im = apaga(abre("passe/faixa_ativar"), 92, 152, 252, 196)
        poe(im, t, 172, 174, 190, 42, cores=BRANCO, contorno=(24, 74, 30), grosso=.09)
        grava(im, cod, "passe/faixa_ativar")


def botoes():
    im = apaga(abre("comprar/janela"), 130, 78, 1123, 206)
    poe(im, "CONFIRM PURCHASE", 626, 142, 940, 92)
    grava(im, "en", "comprar/janela")
    for cod, t in (("en", "PLAY AND CLIMB"), ("es", "JUGAR Y SUBIR")):
        im = apaga(abre("liga/jogar_subir"), 84, 40, 532, 104)
        poe(im, t, 308, 72, 440, 50, cores=[(104, 52, 12)] * 3, contorno=(250, 200, 70), grosso=.03)
        grava(im, cod, "liga/jogar_subir")


def placas():
    """Vitória, Derrota e Empate: refaz o miolo da faixa curva e escreve por cima."""
    for n, cx, cod, t, claro, escuro, letra, cont in (
        ("vitoria", 316, "en", "VICTORY", (150, 74, 18), (92, 40, 8), OURO, (74, 32, 6)),
        ("vitoria", 316, "es", "VICTORIA", (150, 74, 18), (92, 40, 8), OURO, (74, 32, 6)),
        ("derrota", 298, "en", "DEFEAT", (92, 110, 134), (56, 68, 88), PRATA, (30, 38, 54)),
        ("empate", 291, "en", "DRAW", (44, 116, 214), (22, 64, 150), PRATA, (16, 34, 84)),
    ):
        im = abre(f"resultado/t_{n}")
        a = np.asarray(im).copy()
        if n == "vitoria":  # o acento do Ó passa por cima da borda
            a[70:104, 292:352] = a[70:104, 286:287]
        h, w = a.shape[:2]
        for x in range(w):
            q = (x - cx) / 280
            topo, pe = round(99 + 23 * q * q), round(250 + 21 * q * q)
            if abs(q) <= (.965 if n == "empate" else 1.005):
                k = np.clip(1 - abs(q) ** 2, 0, 1)
                y = np.linspace(-1, 1, pe - topo)[:, None]
                b = (np.array(escuro) + (np.array(claro) - np.array(escuro)) * k) * (1 - .22 * y ** 2)
                a[topo:pe, x, :3] = b if n == "empate" or abs(q) < .985 else np.array(cont) * .8  # a beirada da faixa
                a[topo:pe, x, 3] = 255
            elif n != "empate":
                a[132:262, x, 3] = 0  # a ponta das letras antigas, fora da faixa
        im = Image.fromarray(a, "RGBA")
        poe(im, t, cx, 186, 548, 118, cores=letra, contorno=cont, arco=17, solta=1.12)
        grava(im, cod, f"resultado/t_{n}")


def festas():
    asa = abre("evoluir/titulo")
    for cod, a, b in (("en", "SETUP", "UPGRADED!"), ("es", "¡SETUP", "MEJORADO!")):
        im = Image.new("RGBA", asa.size, (0, 0, 0, 0))
        for x0, x1 in ((0, 162), (698, 860)):
            im.paste(asa.crop((x0, 0, x1, 142)), (x0, 0))
        poe(im, a, 430, 72, 520, 140)
        poe(im, b, 430, 232, 850, 152)
        grava(im, cod, "evoluir/titulo")
    o = abre("liga/subiu")
    for cod, a, b in (("en", "YOU MOVED UP", "A LEAGUE!"), ("es", "¡SUBISTE", "DE LIGA!")):
        im = Image.new("RGBA", o.size, (0, 0, 0, 0))
        im.paste(o.crop((230, 0, 630, 82)), (230, 6))
        poe(im, a, 430, 158, 850, 128)
        poe(im, b, 430, 290, 850, 128)
        grava(im, cod, "liga/subiu")


if __name__ == "__main__":
    titulos()
    avisos()
    botoes()
    placas()
    festas()
