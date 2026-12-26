"""Páginas públicas de Privacidade/Termos e de Excluir conta, nos 4 idiomas do jogo.

Os textos ficam em api/legal/<pagina>.<idioma>.md (Markdown simples). O idioma vem do link (?idioma=en) ou do navegador."""
from __future__ import annotations

import functools
import html
import pathlib
import re

PASTA = pathlib.Path(__file__).with_name("api") / "legal"
IDIOMAS = {"pt-BR": "Português (BR)", "pt-PT": "Português (PT)", "en": "English", "es": "Español"}
_CSS = ("body{font-family:system-ui,sans-serif;background:#0b1a44;color:#e8eefc;max-width:720px;margin:0 auto;padding:24px 16px;line-height:1.55;overflow-wrap:break-word}"
        "h1{color:#f2b84b;font-size:1.5em;line-height:1.25}h2{color:#f2b84b;border-top:1px solid #23407f;padding-top:18px}h3{color:#9fd0ff}a{color:#4fc3ff}li{margin:6px 0}"
        "table{border-collapse:collapse;width:100%;margin:8px 0}td,th{border:1px solid #23407f;padding:6px 8px;text-align:left;vertical-align:top}th{background:#132a63}"
        "nav{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:8px}nav a{padding:10px 14px;border:1px solid #23407f;border-radius:10px;text-decoration:none}"
        "nav a[aria-current]{background:#f2b84b;border-color:#f2b84b;color:#0b1a44;font-weight:600}")


def escolher_idioma(pedido: str | None, navegador: str | None) -> str:
    """O idioma do link; sem ele, o primeiro do navegador que o jogo tem; sem nenhum, português do Brasil."""
    for x in [pedido or "", *(p.split(";")[0] for p in (navegador or "").split(","))]:
        c = x.strip().lower()
        if c.startswith("pt"):
            return "pt-PT" if c == "pt-pt" else "pt-BR"
        if c[:2] in ("en", "es"):
            return c[:2]
    return "pt-BR"


def _linha(t: str, idioma: str) -> str:
    t = html.escape(t, quote=False)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    t = re.sub(r"\[([^\]]+)\]\((/[^)]+)\)", rf'<a href="\2?idioma={idioma}">\1</a>', t)
    t = re.sub(r"\[([^\]]+)\]\((https://[^)]+)\)", r'<a href="\2">\1</a>', t)
    return re.sub(r"[\w.]+@[\w.]+\.\w+", lambda m: f'<a href="mailto:{m[0]}">{m[0]}</a>', t)


def _bloco(b: str, idioma: str) -> str:
    ls = [_linha(x, idioma) for x in b.splitlines()]
    if m := re.match(r"(#{1,3}) ", b):
        n = len(m[1])
        return f"<h{n}>{ls[0][n + 1:]}</h{n}>"
    if b.startswith("|"):
        cel = [[c.strip() for c in x.strip("|").split("|")] for x in ls]
        return "<table>" + "".join("<tr>" + "".join(f"<{t}>{c}</{t}>" for c in r) + "</tr>" for r, t in zip(cel, ["th"] + ["td"] * len(cel))) + "</table>"
    if b.startswith("- "):
        return "<ul>" + "".join(f"<li>{x[2:]}</li>" for x in ls) + "</ul>"
    if re.match(r"\d+\. ", b):
        return "<ol>" + "".join(f"<li>{x.split('. ', 1)[1]}</li>" for x in ls) + "</ol>"
    return "<p>" + "<br>".join(ls) + "</p>"


@functools.lru_cache(maxsize=16)
def pagina(nome: str, idioma: str) -> str:
    texto = (PASTA / f"{nome}.{idioma}.md").read_text(encoding="utf-8").strip()
    nav = "".join(f'<a href="?idioma={c}" lang="{c}"{" aria-current=page" if c == idioma else ""}>{n}</a>' for c, n in IDIOMAS.items())
    corpo = "\n".join(_bloco(b, idioma) for b in re.split(r"\n\s*\n", texto))
    titulo = html.escape(texto.splitlines()[0].lstrip("# "))
    return (f'<!doctype html><html lang="{idioma}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
            f"<title>{titulo}</title><style>{_CSS}</style></head><body><nav>{nav}</nav>\n{corpo}</body></html>")
