"""Corta a folha de arte dos Clãs (docs/arte/cla_folha1.png) em peças separadas, com transparência, para app/assets/cla/.

Uso: python tools/cortar_arte_cla.py [folha.png] [pasta_de_saida]
"""
from __future__ import annotations

import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
FOLHA_PADRAO = RAIZ / "docs" / "arte" / "cla_folha1.png"
SAIDA_PADRAO = RAIZ / "app" / "assets" / "cla"

IDS = ["coroa", "lobo", "touro", "aguia", "leao", "dragao", "aguia_azul", "caveira"]

# Caixas (x0, y0, x1, y1) medidas na folha de 1024×1536.
PAINEL_BRASOES = (20, 485, 585, 845)
PAINEL_MEDALHAS = (592, 485, 1004, 845)
PAINEL_BANDEIRAS = (20, 860, 1004, 1112)
PAINEL_URSO = (22, 45, 1003, 461)
PAINEL_MURALHA = (22, 1165, 1003, 1506)

LIMIAR_DIFERENCA = 70      # soma |R|+|G|+|B| de diferença para a cor do painel que já conta como "peça"
AREA_MINIMA = 2500         # componentes menores são ruído
LARGURA_DUAS_BANDEIRAS = 160


def _cor_do_painel(painel: np.ndarray) -> np.ndarray:
    return np.median(painel.reshape(-1, 3), axis=0)


def _mascara(painel: np.ndarray) -> np.ndarray:
    d = np.abs(painel.astype(int) - _cor_do_painel(painel)).sum(axis=2)
    m = (d > LIMIAR_DIFERENCA).astype(np.uint8)
    return cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))


def _caixas(folha: np.ndarray, painel: tuple[int, int, int, int]) -> list[tuple[int, int, int, int]]:
    """Caixas (x0, y0, x1, y1), em coordenadas da folha, de cada peça do painel."""
    x0, y0, x1, y1 = painel
    _, _, st, _ = cv2.connectedComponentsWithStats(_mascara(folha[y0:y1, x0:x1]))
    return [(int(s[0]) + x0, int(s[1]) + y0, int(s[0] + s[2]) + x0, int(s[1] + s[3]) + y0) for s in st[1:] if s[4] > AREA_MINIMA]


def _em_linhas(caixas: list[tuple[int, int, int, int]], meio_y: float) -> list[tuple[int, int, int, int]]:
    """Ordem de leitura de um painel de duas fileiras: de cima para baixo, da esquerda para a direita."""
    return sorted(caixas, key=lambda b: (0 if (b[1] + b[3]) / 2 < meio_y else 1, b[0]))


def _recortar_com_alfa(folha: np.ndarray, caixa: tuple[int, int, int, int], painel: tuple[int, int, int, int]) -> Image.Image:
    """Recorta a caixa e tira o fundo do painel: fundo = o que se alcança das bordas sem passar pela peça; o resto é peça (buracos incluídos)."""
    x0, y0, x1, y1 = caixa
    cor = _cor_do_painel(folha[painel[1]:painel[3], painel[0]:painel[2]])
    pedaco = folha[y0:y1, x0:x1]
    m = (np.abs(pedaco.astype(int) - cor).sum(axis=2) > LIMIAR_DIFERENCA).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
    h, w = m.shape
    fundo = np.pad(1 - m, 1, constant_values=1).astype(np.uint8)       # borda de 1 px de "fundo" garante o início da inundação
    cv2.floodFill(fundo, np.zeros((h + 4, w + 4), np.uint8), (0, 0), 2)
    peca = (fundo[1:-1, 1:-1] != 2).astype(np.uint8) * 255
    alfa = cv2.GaussianBlur(peca, (3, 3), 0)
    rgb = cv2.cvtColor(pedaco, cv2.COLOR_BGR2RGB)
    return Image.fromarray(np.dstack([rgb, alfa]), "RGBA")


def _dividir_largas(caixas: list[tuple[int, int, int, int]]) -> list[tuple[int, int, int, int]]:
    """Duas bandeiras coladas viram uma só componente; divide ao meio."""
    saida = []
    for x0, y0, x1, y1 in sorted(caixas):
        if x1 - x0 > LARGURA_DUAS_BANDEIRAS:
            m = (x0 + x1) // 2
            saida += [(x0, y0, m, y1), (m, y0, x1, y1)]
        else:
            saida.append((x0, y0, x1, y1))
    return saida


def _opaco(folha: np.ndarray, caixa: tuple[int, int, int, int]) -> Image.Image:
    x0, y0, x1, y1 = caixa
    return Image.fromarray(cv2.cvtColor(folha[y0:y1, x0:x1], cv2.COLOR_BGR2RGB), "RGB")


def extrair_pecas(folha_png: Path) -> dict[str, Image.Image]:
    folha = cv2.imread(str(folha_png))
    if folha is None:
        raise FileNotFoundError(folha_png)
    pecas: dict[str, Image.Image] = {}

    brasoes = _em_linhas(_caixas(folha, PAINEL_BRASOES), (PAINEL_BRASOES[1] + PAINEL_BRASOES[3]) / 2)
    medalhas = _em_linhas(_caixas(folha, PAINEL_MEDALHAS), (PAINEL_MEDALHAS[1] + PAINEL_MEDALHAS[3]) / 2)
    bandeiras = _dividir_largas(_caixas(folha, PAINEL_BANDEIRAS))
    if (len(brasoes), len(medalhas), len(bandeiras)) != (8, 6, 8):
        raise ValueError(f"folha inesperada: {len(brasoes)} brasões, {len(medalhas)} medalhas, {len(bandeiras)} bandeiras")

    for i, c in zip(IDS, brasoes):
        pecas[f"brasao_{i}"] = _recortar_com_alfa(folha, c, PAINEL_BRASOES)
    for i, c in zip(IDS, bandeiras):
        pecas[f"bandeira_{i}"] = _recortar_com_alfa(folha, c, PAINEL_BANDEIRAS)
    for n, c in enumerate(medalhas, 1):
        pecas[f"medalha_{n}"] = _recortar_com_alfa(folha, c, PAINEL_MEDALHAS)
    pecas["urso_muralha"] = _opaco(folha, PAINEL_URSO)
    pecas["muralha"] = _opaco(folha, PAINEL_MURALHA)
    return pecas


def gravar(pecas: dict[str, Image.Image], destino: Path) -> list[Path]:
    destino.mkdir(parents=True, exist_ok=True)
    arquivos = []
    for nome, im in pecas.items():
        caminho = destino / f"{nome}.webp"
        im.save(caminho, "WEBP", quality=90, method=6)
        arquivos.append(caminho)
    return arquivos


if __name__ == "__main__":
    folha = Path(sys.argv[1]) if len(sys.argv) > 1 else FOLHA_PADRAO
    saida = Path(sys.argv[2]) if len(sys.argv) > 2 else SAIDA_PADRAO
    escritos = gravar(extrair_pecas(folha), saida)
    print(f"{len(escritos)} peças em {saida} ({sum(p.stat().st_size for p in escritos) / 1024:.0f} KB)")
