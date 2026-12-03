"""Recorta, das referências de tela dos Clãs (docs/arte/ref_*.png), só as partes de arte sem texto nem moldura, para app/assets/cla/.

Uso: python tools/recortar_referencias_cla.py [pasta_de_saida]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
ARTE = RAIZ / "docs" / "arte"
SAIDA = RAIZ / "app" / "assets" / "cla"

# nome → (referência, caixa (x0, y0, x1, y1) em pixels da referência de 1024×1536)
RECORTES = {
    "ref_castelo_reserva": ("ref_reserva_cla.png", (735, 202, 1010, 286)),      # castelo com estandarte, dentro do aviso da Reserva
    "ref_moedas_reserva": ("ref_reserva_cla.png", (800, 336, 992, 534)),        # baú e moedas do capital aplicado
    "ref_estandarte_cla": ("ref_reserva_cla.png", (848, 1128, 984, 1266)),      # estandarte no cartão "O clã"
    "ref_lateral_esq": ("ref_perfil_cla.png", (28, 214, 190, 624)),             # estandarte e tocha (lado esquerdo do cartão do clã)
    "ref_lateral_dir": ("ref_perfil_cla.png", (836, 214, 996, 624)),            # castelo e tocha (lado direito)
    "ref_urso_cla": ("ref_perfil_cla.png", (386, 872, 646, 1072)),              # urso apontando (histórico do clã)
}


def recortar(pasta_arte: Path = ARTE) -> dict[str, Image.Image]:
    out = {}
    for nome, (arq, caixa) in RECORTES.items():
        out[nome] = Image.open(pasta_arte / arq).convert("RGB").crop(caixa)
    return out


def gravar(pecas: dict[str, Image.Image], destino: Path) -> list[Path]:
    destino.mkdir(parents=True, exist_ok=True)
    arquivos = []
    for nome, im in pecas.items():
        p = destino / f"{nome}.webp"
        im.save(p, "WEBP", quality=90, method=6)
        arquivos.append(p)
    return arquivos


if __name__ == "__main__":
    esc = gravar(recortar(), Path(sys.argv[1]) if len(sys.argv) > 1 else SAIDA)
    print(f"{len(esc)} recortes ({sum(p.stat().st_size for p in esc) / 1024:.0f} KB)")
