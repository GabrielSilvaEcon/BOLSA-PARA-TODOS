"""Desenha a coroa de louros do Trono de Ouro (app/assets/resultado/louros.webp): folhas de ouro com contorno escuro e um medalhão de alta no meio."""
import math

import cairosvg

W, H = 720, 330
CX, RX, RY, Y0 = W / 2, 300, 118, 178            # a testa: um arco que desce no meio


def folha(x, y, ang, c, larg, tom):
    a, b = tom
    return (f'<g transform="translate({x:.1f} {y:.1f}) rotate({ang:.1f})">'
            f'<path d="M0 0 C {-larg} {-c*.28:.1f} {-larg*.9:.1f} {-c*.75:.1f} 0 {-c} C {larg*.9:.1f} {-c*.75:.1f} {larg} {-c*.28:.1f} 0 0Z" fill="url(#{a})" stroke="#2A1406" stroke-width="8" stroke-linejoin="round"/>'
            f'<path d="M0 -4 C {-larg*.72:.1f} {-c*.3:.1f} {-larg*.6:.1f} {-c*.72:.1f} 0 {-c*.9:.1f} Z" fill="{b}" opacity=".55"/>'
            f'<path d="M0 -6 L0 {-c*.8:.1f}" stroke="#8A5210" stroke-width="4" stroke-linecap="round"/></g>')


def ponto(t):                                    # t: -1 (ponta esquerda) .. 1 (ponta direita)
    g = t * math.radians(84)
    return CX + RX * math.sin(g), Y0 + RY * math.cos(g)


p = []
xs = [ponto(i / 40 - 1) for i in range(81)]
p.append('<path d="M' + ' L'.join(f'{x:.1f} {y:.1f}' for x, y in xs) + '" fill="none" stroke="#2A1406" stroke-width="24" stroke-linecap="round"/>')
p.append('<path d="M' + ' L'.join(f'{x:.1f} {y:.1f}' for x, y in xs) + '" fill="none" stroke="#D9952B" stroke-width="10" stroke-linecap="round"/>')
N = 7
for i in range(N, 0, -1):                        # das pontas para o meio: a folha de dentro cobre a de fora
    t = i / N * .97
    for s in (-1, 1):
        x, y = ponto(s * t)
        c = 112 - 34 * abs(t - .45)
        p.append(folha(x, y, s * (64 - 46 * t), c, 27, ('o2', '#FFE58A')))
        p.append(folha(x, y + 2, s * (112 - 40 * t), c * .74, 23, ('o1', '#FFD766')))
x, y = ponto(0)
p.append(f'<circle cx="{x}" cy="{y-10}" r="56" fill="#2A1406"/><circle cx="{x}" cy="{y-10}" r="48" fill="url(#m)"/><circle cx="{x}" cy="{y-10}" r="36" fill="#17408F" stroke="#A8691A" stroke-width="5"/>'
         f'<path d="M{x-21} {y+5} l13 -14 l9 8 l18 -21" fill="none" stroke="#5CE08A" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
         f'<path d="M{x+8} {y-24} h13 v13" fill="none" stroke="#5CE08A" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>')
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}"><defs>'
       '<linearGradient id="o1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F3B93C"/><stop offset="1" stop-color="#B26F18"/></linearGradient>'
       '<linearGradient id="o2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE07A"/><stop offset=".6" stop-color="#EFAE33"/><stop offset="1" stop-color="#C27D1D"/></linearGradient>'
       '<linearGradient id="m" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE88F"/><stop offset="1" stop-color="#C98523"/></linearGradient></defs>' + ''.join(p) + '</svg>')
if __name__ == '__main__':
    import io
    from PIL import Image
    i = Image.open(io.BytesIO(cairosvg.svg2png(svg.encode(), output_width=W * 2))).convert('RGBA')
    i = i.crop(i.getchannel('A').getbbox())
    i.thumbnail((460, 460), Image.LANCZOS)
    i.save('app/assets/resultado/louros.webp', 'WEBP', quality=94, method=6)
    print(i.size)
