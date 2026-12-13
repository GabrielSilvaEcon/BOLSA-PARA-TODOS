"""Notícias para o app (sem Streamlit): os mesmos temas do Google Notícias da Central de notícias, normalizados e agrupados por acontecimento.
Cache em memória de 15 min por tema; falha de um tema não derruba os outros."""
from __future__ import annotations

import threading
import time
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote_plus

import noticias_eventos as N

URL_GOOGLE = "https://news.google.com/rss/search?q={q}&hl=pt-BR&gl=BR&ceid=BR:pt-419"
UA = {"User-Agent": "TickerHunters/1.0 (educacional)"}
TTL = 900
TEMAS = {  # id: (consulta, rótulo)
    "juros": ("Copom Selic juros Brasil", "Juros"),
    "inflacao": ("inflação IPCA Brasil", "Inflação"),
    "cambio": ("dólar câmbio real Brasil", "Câmbio"),
    "acoes": ("Ibovespa bolsa de valores ações empresas resultado", "Ações"),
    "fiis": ("fundos imobiliários FIIs mercado imobiliário", "FIIs"),
    "cripto": ("bitcoin ethereum criptomoedas blockchain", "Cripto"),
    "eua": ("Federal Reserve juros economia americana", "EUA"),
    "global": ("economia global China Europa mercados", "Global"),
    "renda_fixa": ("Tesouro Direto renda fixa CDB crédito privado", "Renda fixa"),
    "commodities": ("petróleo commodities minério Vale Petrobras", "Commodities"),
}
_CACHE: dict[str, tuple[float, list[dict]]] = {}
_LOCK = threading.Lock()


def _baixar(consulta: str) -> str | None:
    import requests
    try:
        r = requests.get(URL_GOOGLE.format(q=quote_plus(consulta + " when:7d")), headers=UA, timeout=8)
        return r.text if r.status_code == 200 and len(r.content) < 3_000_000 else None
    except Exception:
        return None


def _do_tema(tid: str, baixar=_baixar) -> list[dict]:
    with _LOCK:
        c = _CACHE.get(tid)
    if c and time.time() - c[0] < TTL:
        return c[1]
    consulta, rot = TEMAS[tid]
    txt = baixar(consulta)
    itens = N.processar(N.parse_feed(txt) if txt else [], origem=rot)
    for x in itens:
        x["tema"] = tid
    with _LOCK:
        _CACHE[tid] = (time.time(), itens) if txt else (time.time() - TTL + 60, itens)   # falha: tenta de novo em 1 min
    return itens


def _enxuto(g: dict) -> dict:
    return {"id": g.get("id"), "titulo": g.get("titulo"), "resumo": (g.get("resumo") or "")[:280], "fonte": g.get("fonte"), "url": g.get("url"),
            "imagem": g.get("imagem"), "publicada_em": g.get("publicada_em"), "sentimento": g.get("sentimento_grupo") or g.get("sentimento"),
            "relevancia": g.get("relevancia"), "nivel": g.get("nivel"), "urgente": bool(g.get("urgente")), "status": g.get("status"),
            "n_fontes": g.get("n_fontes", 1), "tema": g.get("tema"), "ativos": g.get("ativos") or [], "links": g.get("links") or []}


def noticias(tema: str | None = None, limite: int = 40, baixar=_baixar) -> dict:
    ids = [tema] if tema in TEMAS else list(TEMAS)
    with ThreadPoolExecutor(max_workers=5) as ex:
        listas = list(ex.map(lambda t: _do_tema(t, baixar), ids))
    todas = [x for l in listas for x in l]
    grupos = N.agrupar_acontecimentos(todas) if todas else []
    grupos.sort(key=lambda g: (g.get("publicada_em") or ""), reverse=True)
    grupos.sort(key=lambda g: -(g.get("relevancia") or 0) // 20)
    return {"temas": [{"id": k, "rotulo": v[1]} for k, v in TEMAS.items()], "itens": [_enxuto(g) for g in grupos[:limite]]}
