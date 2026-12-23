"""Peças do avatar desenhadas para o TickerHunters, no traço do Adventurer (contorno preto grosso, cor chapada).

Uso: python3 tools/pecas_avatar.py   → grava no grupo "loja" de app/assets/personagem/adventurer.json (as peças que já existiam ficam).
Quadro de 762 x 762. Cabeça: centro (366, 386), raio 222. Olhos: (225, 418) e (400, 408). Boca: perto de (340, 520). Ponta da orelha:
(586, 487). {{cabelo}} e {{pele}} viram as cores escolhidas. Os nomes e preços ficam em personagem.py.
"""
import json
import math
import os

ARQ = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "app", "assets", "personagem", "adventurer.json")


def p(d, cor, traco=8, extra=""):
    return f'<path d="{d}" fill="{cor}" stroke="#000" stroke-width="{traco}" stroke-linejoin="round" stroke-linecap="round" {extra}/>'


def linha(d, cor="#000", traco=7, extra=""):
    return f'<path d="{d}" fill="none" stroke="{cor}" stroke-width="{traco}" stroke-linejoin="round" stroke-linecap="round" {extra}/>'


def bola(x, y, r, cor, traco=7):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{cor}" stroke="#000" stroke-width="{traco}"/>'


def oval(x, y, rx, ry, cor, traco=8, extra=""):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{cor}" stroke="#000" stroke-width="{traco}" {extra}/>'


def estrela(x, y, r, cor, traco=7):
    pts = [(x + math.sin(i * math.pi / 5) * (r if i % 2 == 0 else r * .5), y - math.cos(i * math.pi / 5) * (r if i % 2 == 0 else r * .5)) for i in range(10)]
    return p("M" + " L".join(f"{a:.0f} {b:.0f}" for a, b in pts) + "Z", cor, traco)


def coracao(x, y, r, cor, traco=7):
    k = lambda a, b: f"{x + a * r:.0f} {y + b * r:.0f}"
    return p(f"M{k(0, 1)} C{k(-1.5, .1)} {k(-1.1, -1)} {k(-.5, -.95)} C{k(-.2, -.92)} {k(0, -.7)} {k(0, -.5)} C{k(0, -.7)} {k(.2, -.92)} {k(.5, -.95)} C{k(1.1, -1)} {k(1.5, .1)} {k(0, 1)}Z", cor, traco)


def chifre(espelho=False, cor="#f4ead4"):
    e = (lambda x: 732 - x) if espelho else (lambda x: x)
    return (p(f"M{e(222)} 258 C{e(140)} 250 {e(78)} 180 {e(98)} 72 C{e(138)} 122 {e(190)} 142 {e(262)} 178Z", cor)
            + p(f"M{e(98)} 72 C{e(88)} 124 {e(100)} 150 {e(108)} 162 C{e(124)} 146 {e(134)} 134 {e(140)} 118 C{e(122)} 106 {e(110)} 92 {e(98)} 72Z", "#3b2b20", 6))


HASTE = linha("M482 384 L562 388", traco=15)
PECAS = {}

# ---- barba (vem por baixo dos olhos e da boca, na cor do cabelo)
_boca = '<ellipse cx="343" cy="525" rx="112" ry="50" fill="{{pele}}" stroke="#000" stroke-width="6"/>'
_topo = "M548 372 C556 432 536 476 486 474 C436 448 360 446 306 462 C262 454 214 466 186 474 C168 470 154 456 146 434"
PECAS["barba_rala"] = ('<defs><clipPath id="cbr"><circle cx="366" cy="386" r="217"/></clipPath></defs><g clip-path="url(#cbr)">'
                       '<path d="M140 450 C190 480 260 452 306 464 C360 448 440 452 490 474 C530 470 550 440 556 390 L620 640 L120 640Z" fill="#000" opacity=".2"/></g>')
PECAS["barba_cavanhaque"] = p("M286 552 Q340 598 402 550 Q414 612 366 640 Q338 654 314 636 Q278 606 286 552Z", "{{cabelo}}")
PECAS["barba_cheia"] = p(_topo + " A230 230 0 0 0 572 492 L566 470 Q556 420 548 372Z", "{{cabelo}}") + _boca
PECAS["barba_viking"] = (p(_topo + " C146 560 230 600 268 640 Q300 668 338 706 Q352 676 372 704 Q404 668 440 640 C520 600 560 560 572 492 L566 470 Q556 420 548 372Z", "{{cabelo}}")
                         + _boca + linha("M300 610 Q318 640 336 660 M372 612 Q372 640 366 662 M432 598 Q420 626 404 644", traco=6))
PECAS["barba_fino"] = p("M240 482 Q276 456 305 468 Q338 454 384 480 Q340 484 305 480 Q272 488 240 482Z", "{{cabelo}}", 5)
PECAS["barba_imperial"] = p("M305 468 C282 454 254 462 236 478 C220 494 196 490 190 462 C170 502 204 526 244 512 C270 504 288 494 305 486 C326 494 350 506 380 512 C420 520 450 496 436 456 C430 484 408 494 388 480 C362 460 332 454 305 468Z", "{{cabelo}}", 6)
PECAS["barba_costeleta"] = p("M526 340 Q536 420 486 486 Q506 516 548 508 Q566 470 562 372Z", "{{cabelo}}")

# ---- cabeça
PECAS["cartola"] = (p("M238 226 L216 66 Q366 34 516 66 L494 226Z", "#3a4060") + p("M231 176 Q366 198 501 176 L494 232 Q366 254 238 232Z", "#d62334", 7)
                    + p("M116 214 Q150 268 366 268 Q582 268 616 214 Q600 312 366 312 Q132 312 116 214Z", "#3a4060"))
PECAS["touro"] = chifre() + chifre(True) + p("M206 262 Q366 170 526 262 L518 296 Q366 212 214 296Z", "#8a4b25", 7) + p("M300 226 Q366 196 432 226 Q410 268 392 246 Q372 292 354 248 Q326 268 300 226Z", "#5e3017", 6)
PECAS["urso"] = (bola(206, 168, 58, "#8a5a35", 8) + bola(206, 168, 30, "#d3a077", 5) + bola(530, 168, 58, "#8a5a35", 8) + bola(530, 168, 30, "#d3a077", 5)
                 + p("M134 342 Q120 128 368 124 Q614 128 602 342 Q580 372 548 330 Q470 262 368 262 Q264 262 188 330 Q156 372 134 342Z", "#8a5a35")
                 + bola(322, 186, 11, "#1c1410", 0) + bola(414, 186, 11, "#1c1410", 0) + oval(368, 222, 34, 24, "#d3a077", 6) + oval(368, 212, 14, 10, "#1c1410", 0))
PECAS["cowboy"] = (p("M232 246 Q216 92 292 84 Q366 132 440 84 Q518 92 502 246Z", "#a9652f") + p("M230 204 Q366 232 504 204 L503 248 Q366 272 231 248Z", "#5b3216", 6)
                   + p("M58 206 Q120 262 366 262 Q612 262 676 206 Q666 322 366 316 Q66 322 58 206Z", "#a9652f") + estrela(366, 236, 20, "#ffc93c", 5))
PECAS["viseira"] = (p("M144 312 Q366 212 588 312 L588 346 Q366 250 146 346Z", "#3a4060")
                    + '<path d="M150 326 Q232 278 420 276 Q360 366 74 398 Q66 352 150 326Z" fill="#1fc56b" fill-opacity=".82" stroke="#000" stroke-width="8" stroke-linejoin="round"/>'
                    + linha("M118 366 Q230 344 330 304", "#b8ffd6", 7))


def _louro():
    s = ""
    for lado in (-1, 1):
        for i in range(6):
            a = math.radians(14 + i * 13)
            x, y = 366 + lado * math.sin(a + .1) * 212, 386 - math.cos(a + .1) * 212
            for d in (-34, 34):
                s += f'<path d="M0 0 Q17 -24 0 -54 Q-17 -24 0 0Z" transform="translate({x:.0f} {y:.0f}) rotate({lado * (math.degrees(a) - 62) + d:.0f})" fill="{"#ffd55a" if d > 0 else "#e0a21c"}" stroke="#000" stroke-width="6" stroke-linejoin="round"/>'
    return s


PECAS["louros"] = _louro()
PECAS["noel"] = (p("M146 312 Q160 112 372 104 Q566 98 634 262 Q606 268 580 246 Q590 300 588 316Z", "#d62334") + linha("M580 246 Q548 206 506 190", traco=6)
                 + p("M128 296 Q366 202 604 296 Q622 326 596 354 Q366 264 138 354 Q110 328 128 296Z", "#f6f8ff") + bola(636, 292, 36, "#f6f8ff"))
PECAS["viking"] = (chifre() + chifre(True) + p("M146 312 Q146 116 366 116 Q586 116 588 312Z", "#b7c1cf") + p("M342 118 Q366 112 390 118 L394 290 L338 290Z", "#8c98aa", 6)
                   + p("M136 288 Q366 208 598 288 L598 336 Q366 256 138 336Z", "#d9a441") + "".join(bola(x, y, 7, "#8c5f16", 0) for x, y in ((176, 302), (268, 278), (366, 270), (464, 278), (556, 302))))
PECAS["mago"] = (p("M200 262 Q262 170 300 62 Q352 44 420 74 Q398 84 392 100 Q470 160 534 262Z", "#5b32b4") + estrela(330, 150, 24, "#ffd55a", 5) + estrela(426, 206, 18, "#ffd55a", 5) + estrela(268, 218, 14, "#ffd55a", 4)
                 + p("M84 246 Q180 226 366 226 Q552 226 648 246 Q630 316 366 312 Q104 316 84 246Z", "#472393"))
PECAS["aureola"] = ('<ellipse cx="366" cy="98" rx="140" ry="34" fill="none" stroke="#000" stroke-width="34"/><ellipse cx="366" cy="98" rx="140" ry="34" fill="none" stroke="#ffd55a" stroke-width="19"/>'
                    + linha("M262 82 Q300 68 350 65", "#fff7d0", 6))
PECAS["capelo"] = (p("M196 214 L196 296 Q366 226 538 296 L538 214Z", "#3a4060") + p("M366 92 L664 190 L366 282 L68 190Z", "#4a5178") + linha("M366 188 L616 214 L616 292", "#ffc93c", 8)
                   + p("M602 288 L630 288 L638 356 L594 356Z", "#ffc93c", 6) + oval(366, 187, 15, 9, "#ffc93c", 5))
PECAS["astronauta"] = ('<circle cx="384" cy="382" r="292" fill="#a9dcff" fill-opacity=".1" stroke="#000" stroke-width="44"/><circle cx="384" cy="382" r="292" fill="none" stroke="#f2f5fb" stroke-width="28"/>'
                       + linha("M150 300 Q186 196 278 146", "#ffffff", 20, 'opacity=".85"') + linha("M134 366 L135 356", "#ffffff", 20, 'opacity=".85"')
                       + '<rect x="646" y="330" width="56" height="112" rx="22" fill="#d62334" stroke="#000" stroke-width="8"/>')

# ---- óculos
_le = "M156 384 Q226 362 288 386 Q292 474 226 484 Q160 474 156 384Z"
_ld = "M322 378 Q400 350 482 374 Q488 476 402 488 Q326 474 322 378Z"
PECAS["oc_aviador"] = (HASTE + "".join(f'<path d="{d}" fill="#3a2a1c" fill-opacity=".84" stroke="#000" stroke-width="17" stroke-linejoin="round"/><path d="{d}" fill="none" stroke="#ffc93c" stroke-width="8"/>' for d in (_le, _ld))
                       + linha("M284 398 Q305 386 326 396 M282 380 L328 374", traco=14) + linha("M284 398 Q305 386 326 396 M282 380 L328 374", "#ffc93c", 6)
                       + linha("M182 408 L204 450 M352 400 L380 454", "#ffffff", 9, 'opacity=".55"'))
PECAS["oc_3d"] = (HASTE + p("M144 362 L496 350 L498 480 Q410 496 336 480 L306 440 L282 478 Q214 492 150 478Z", "#f6f8ff")
                  + p("M168 386 L274 382 L272 462 L170 464Z", "#ff3b4a", 6, 'fill-opacity=".9"') + p("M338 378 L474 374 L474 464 L340 464Z", "#21c4ff", 6, 'fill-opacity=".9"'))
PECAS["oc_coracao"] = HASTE + linha("M282 402 Q305 388 328 398", traco=12) + coracao(222, 420, 74, "#ff4f93", 9) + coracao(402, 414, 88, "#ff4f93", 9) + linha("M184 384 Q188 372 200 368 M352 370 Q360 356 372 352", "#ffd0e2", 9)
PECAS["oc_estrela"] = HASTE + linha("M282 402 Q305 388 328 398", traco=12) + estrela(222, 422, 88, "#ffc93c", 9) + estrela(402, 414, 104, "#ffc93c", 9) + estrela(222, 422, 44, "#1b1e27", 5) + estrela(402, 414, 54, "#1b1e27", 5)
PECAS["oc_pixel"] = ('<path d="M136 364 H564 V390 H512 V416 H494 V442 H476 V468 H358 V442 H340 V416 H322 V390 H290 V416 H274 V442 H258 V468 H188 V442 H170 V416 H154 V390 H136Z" fill="#0b0d14"/>'
                     '<path d="M178 390 H196 V408 H214 V426 H196 V408 H178Z M214 390 H232 V408 H250 V426 H232 V408 H214Z M364 390 H382 V408 H400 V426 H382 V408 H364Z M400 390 H418 V408 H436 V426 H418 V408 H400Z" fill="#f6f8ff"/>')
PECAS["oc_monoculo"] = ('<circle cx="400" cy="408" r="82" fill="#d8f0ff" fill-opacity=".25" stroke="#000" stroke-width="22"/><circle cx="400" cy="408" r="82" fill="none" stroke="#ffc93c" stroke-width="11"/>'
                        + linha("M466 458 Q520 560 566 500", traco=11) + linha("M466 458 Q520 560 566 500", "#ffc93c", 5, 'stroke-dasharray="2 10"') + linha("M348 372 Q360 354 382 348", "#ffffff", 9))
PECAS["oc_tapa_olho"] = linha("M148 352 L190 372 M270 366 Q400 318 580 330", traco=13) + p("M158 372 Q226 346 292 372 Q296 452 226 484 Q158 452 158 372Z", "#1b1e27") + linha("M184 392 Q204 380 226 380", "#596076", 7)
PECAS["oc_visor"] = (p("M134 366 Q330 332 572 356 L570 418 Q500 470 380 474 Q330 474 306 446 Q282 476 226 480 Q160 476 138 442Z", "#0b1d3a", 9)
                     + linha("M150 380 Q330 348 556 370", "#3fe6ff", 8) + linha("M164 446 L206 418 L238 434 L288 396 L336 424 L386 392 L426 414 L486 380 L536 394", "#2df08a", 9))

# ---- detalhes do rosto
PECAS["det_curativo"] = ('<g transform="translate(478 508) rotate(-24)"><rect x="-46" y="-19" width="92" height="38" rx="19" fill="#f2c79a" stroke="#000" stroke-width="6"/><rect x="-17" y="-19" width="34" height="38" fill="#fff1dd" stroke="#000" stroke-width="4"/>'
                         + "".join(f'<circle cx="{x}" cy="{y}" r="3" fill="#b9814f"/>' for x in (-7, 7) for y in (-7, 7)) + "</g>")
PECAS["det_coracao"] = coracao(486, 508, 26, "#ff4f6d", 5)
PECAS["det_suor"] = p("M524 262 Q556 312 546 330 Q534 350 514 340 Q492 324 524 262Z", "#6ccbff", 6) + linha("M516 318 Q516 328 524 330", "#ffffff", 5)
PECAS["det_olheiras"] = linha("M186 470 Q226 500 264 470 M346 468 Q400 502 452 466", "#6a4a86", 11, 'opacity=".75"')
PECAS["det_cicatriz"] = linha("M466 468 L522 548", "#8f2f2f", 10) + linha("M470 500 L496 482 M484 522 L510 504 M500 544 L526 526", "#8f2f2f", 7)
PECAS["det_pintura"] = p("M468 474 L540 456 L540 476 L468 494Z", "#22c36b", 5) + p("M466 506 L536 488 L536 508 L466 526Z", "#e23b45", 5) + p("M160 486 L196 498 L198 516 L166 504Z", "#22c36b", 5) + p("M172 518 L204 528 L208 546 L182 536Z", "#e23b45", 5)

# ---- piercing
_bol = lambda x, y, c="#d8dde6": bola(x, y, 9, c, 4)
PECAS["pi_sobrancelha"] = linha("M453 292 L453 341", traco=5) + _bol(453, 292) + _bol(453, 341)
PECAS["pi_labio"] = '<circle cx="398" cy="548" r="16" fill="none" stroke="#000" stroke-width="13"/><circle cx="398" cy="548" r="16" fill="none" stroke="#d8dde6" stroke-width="6"/>'
PECAS["pi_nariz"] = linha("M290 448 Q284 482 306 484 Q328 482 322 448", traco=14) + linha("M290 448 Q284 482 306 484 Q328 482 322 448", "#ffc93c", 6)

# ---- brincos (ponta da orelha em 586, 487)
PECAS["br_argolao"] = '<circle cx="588" cy="524" r="36" fill="none" stroke="#000" stroke-width="20"/><circle cx="588" cy="524" r="36" fill="none" stroke="#ffc93c" stroke-width="10"/>'
PECAS["br_diamante"] = p("M562 484 L576 466 L602 466 L616 484 L589 518Z", "#8fe6ff", 6) + linha("M562 484 L616 484 M578 484 L589 514 L600 484", "#2a8fb5", 4) + linha("M578 474 L590 474", "#ffffff", 5)
PECAS["br_raio"] = p("M594 484 L566 530 L584 530 L574 574 L612 520 L592 520 L606 484Z", "#ffc93c", 6)
PECAS["br_barras"] = (linha("M574 486 L574 572 M602 498 L602 586", traco=5) + '<rect x="563" y="504" width="22" height="46" rx="3" fill="#22c36b" stroke="#000" stroke-width="5"/>'
                      '<rect x="591" y="520" width="22" height="44" rx="3" fill="#e23b45" stroke="#000" stroke-width="5"/>')


def gravar():
    with open(ARQ, encoding="utf-8") as f:
        j = json.load(f)
    j["loja"].update(PECAS)
    with open(ARQ, "w", encoding="utf-8") as f:
        json.dump(j, f, ensure_ascii=False, separators=(",", ":"))
    return len(PECAS)


if __name__ == "__main__":
    print(gravar(), "peças gravadas")
