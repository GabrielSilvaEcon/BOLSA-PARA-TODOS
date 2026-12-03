"""Corta a cartela de ícones de notificação (docs/arte/notif_icones.png) em 24 peças quadradas com transparência, em app/assets/notif/.

Uso: python tools/cortar_icones_notif.py [cartela.png] [pasta_de_saida]
"""
from __future__ import annotations

import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
CARTELA = RAIZ / "docs" / "arte" / "notif_icones.png"
SAIDA = RAIZ / "app" / "assets" / "notif"
LADO = 176

# ordem de leitura da cartela (4 fileiras de 6)
NOMES = ["variacao_preco", "lucro", "queda", "alvo", "stop", "relatorio",
         "amizade", "mensagem", "amigo_online", "convite_cla", "cla", "batalha_cla",
         "ranking", "conquista", "partida_encontrada", "partida_iniciada", "partida_finalizada", "temporada",
         "aprender", "dica", "sistema", "alerta", "recompensa", "missao"]


def _caixas(alfa: np.ndarray) -> list[tuple[int, int, int, int]]:
    m = (alfa > 120).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    _, _, st, _ = cv2.connectedComponentsWithStats(m)
    caixas = [(int(s[0]), int(s[1]), int(s[2]), int(s[3])) for s in st[1:] if s[4] > 9000]      # ícones; o texto da legenda é bem menor
    return sorted(caixas, key=lambda b: (round((b[1] + b[3] / 2) / 300), b[0]))


def extrair_icones(cartela: Path) -> dict[str, Image.Image]:
    im = Image.open(cartela).convert("RGBA")
    caixas = _caixas(np.asarray(im)[:, :, 3])
    if len(caixas) != len(NOMES):
        raise ValueError(f"cartela inesperada: {len(caixas)} ícones (esperado {len(NOMES)})")
    out = {}
    for nome, (x, y, w, h) in zip(NOMES, caixas):
        lado = max(w, h) + 12                                     # recorte quadrado, centrado no ícone
        cx, cy = x + w // 2, y + h // 2
        peca = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
        peca.paste(im.crop((cx - lado // 2, cy - lado // 2, cx - lado // 2 + lado, cy - lado // 2 + lado)), (0, 0))
        out[nome] = peca.resize((LADO, LADO), Image.LANCZOS)
    return out


def gravar(icones: dict[str, Image.Image], destino: Path) -> list[Path]:
    destino.mkdir(parents=True, exist_ok=True)
    arquivos = []
    for nome, im in icones.items():
        p = destino / f"{nome}.webp"
        im.save(p, "WEBP", quality=90, method=6)
        arquivos.append(p)
    return arquivos


if __name__ == "__main__":
    escritos = gravar(extrair_icones(Path(sys.argv[1]) if len(sys.argv) > 1 else CARTELA), Path(sys.argv[2]) if len(sys.argv) > 2 else SAIDA)
    print(f"{len(escritos)} ícones em {SAIDA} ({sum(p.stat().st_size for p in escritos) / 1024:.0f} KB)")
