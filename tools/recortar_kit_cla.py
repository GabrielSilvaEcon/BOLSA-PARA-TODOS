"""Recorta o kit de arte da tela do clã (docs/arte/kit_cla_*.png) para app/assets/cla/. Folhas 1 e 2 têm transparência de verdade (RGBA).

Uso: python tools/recortar_kit_cla.py [pasta_de_saida]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
ARTE = RAIZ / "docs" / "arte"
SAIDA = RAIZ / "app" / "assets" / "cla"

# nome → (folha, caixa (x, y, largura, altura) medida na folha de 1536×1024, modo)
PECAS = {
    "kit_castelo": (1, (502, 24, 522, 328), "RGBA"),          # castelo grande com estandartes e tochas (arte do cartão do clã)
    "kit_icone_escudo": (1, (1094, 265, 68, 88), "RGBA"),     # botão Clã
    "kit_icone_espadas": (1, (1202, 264, 98, 90), "RGBA"),    # botão Guerra
    "kit_icone_bau": (1, (1332, 268, 113, 89), "RGBA"),       # botão Reserva
    "kit_urso": (1, (1197, 685, 318, 308), "RGBA"),           # urso apontando
    "kit_tocha": (1, (690, 690, 65, 172), "RGBA"),
    "kit_salao": (2, (548, 472, 516, 270), "RGB"),            # salão com tochas e estandartes (fundo do bate-papo)
}


def recortar(pasta_arte: Path = ARTE) -> dict[str, Image.Image]:
    folhas: dict[int, Image.Image] = {}
    out = {}
    for nome, (n, (x, y, w, h), modo) in PECAS.items():
        folhas.setdefault(n, Image.open(pasta_arte / f"kit_cla_{n}.png").convert("RGBA"))
        peca = folhas[n].crop((x, y, x + w, y + h))
        out[nome] = peca if modo == "RGBA" else peca.convert("RGB")
    return out


def gravar(pecas: dict[str, Image.Image], destino: Path) -> list[Path]:
    destino.mkdir(parents=True, exist_ok=True)
    arquivos = []
    for nome, im in pecas.items():
        p = destino / f"{nome}.webp"
        im.save(p, "WEBP", quality=92, method=6)
        arquivos.append(p)
    return arquivos


if __name__ == "__main__":
    esc = gravar(recortar(), Path(sys.argv[1]) if len(sys.argv) > 1 else SAIDA)
    print(f"{len(esc)} peças ({sum(p.stat().st_size for p in esc) / 1024:.0f} KB)")
