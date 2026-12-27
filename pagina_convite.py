"""A página do link que vai em tudo o que se compartilha (rota /jogar), nos 4 idiomas do jogo.

As tags og: fazem o WhatsApp e as redes mostrarem a imagem e o título junto do link. Quando o jogo entrar na Google Play, basta criar
LOJA_ABERTA=sim no Render: os links já espalhados passam a levar para lá."""
from __future__ import annotations

import functools
import html
import os
import pathlib

LOJA_ABERTA = (os.environ.get("LOJA_ABERTA") or "").strip().lower() == "sim"
LOJA = "https://play.google.com/store/apps/details?id=com.tickerhunters.tickerhunters"
ENDERECO = "https://tickerhunters-api.onrender.com/jogar"
IMAGENS = pathlib.Path(__file__).with_name("api") / "convite"

_TEXTOS = {
    "pt-BR": ("TickerHunters: duelos de trading", "Compre ou venda, leia o gráfico e vença o seu rival em 90 segundos. Grátis e com dinheiro do jogo.",
              "Leia o gráfico. Vença o rival.",
              ["Duelos de 90 segundos em gráficos simulados", "Seis ligas, da Sardinha à Baleia", "Clãs, guerras e lições de trading"],
              "Baixar na Google Play", "Em breve na Google Play",
              "O TickerHunters é um jogo. O dinheiro é virtual, não vale dinheiro de verdade, e nada aqui é recomendação de investimento.", "Termos e Privacidade"),
    "pt-PT": ("TickerHunters: duelos de trading", "Compra ou vende, lê o gráfico e vence o teu rival em 90 segundos. Grátis e com dinheiro do jogo.",
              "Lê o gráfico. Vence o rival.",
              ["Duelos de 90 segundos em gráficos simulados", "Seis ligas, da Sardinha à Baleia", "Clãs, guerras e lições de trading"],
              "Descarregar na Google Play", "Em breve na Google Play",
              "O TickerHunters é um jogo. O dinheiro é virtual, não vale dinheiro a sério, e nada aqui é recomendação de investimento.", "Termos e Privacidade"),
    "en": ("TickerHunters: trading duels", "Buy or sell, read the chart and beat your rival in 90 seconds. Free, with in-game money.",
           "Read the chart. Beat your rival.",
           ["90-second duels on simulated charts", "Six leagues, from Sardine to Whale", "Clans, wars and trading lessons"],
           "Get it on Google Play", "Coming soon to Google Play",
           "TickerHunters is a game. The money is virtual, has no real-world value, and nothing here is investment advice.", "Terms and Privacy"),
    "es": ("TickerHunters: duelos de trading", "Compra o vende, lee el gráfico y vence a tu rival en 90 segundos. Gratis y con dinero del juego.",
           "Lee el gráfico. Vence a tu rival.",
           ["Duelos de 90 segundos en gráficos simulados", "Seis ligas, de la Sardina a la Ballena", "Clanes, guerras y lecciones de trading"],
           "Descargar en Google Play", "Muy pronto en Google Play",
           "TickerHunters es un juego. El dinero es virtual, no vale dinero real, y nada aquí es una recomendación de inversión.", "Términos y Privacidad"),
}
_CSS = ("*{box-sizing:border-box}body{margin:0;font-family:system-ui,sans-serif;background:radial-gradient(circle at 50% 0,#1e4a6e,#0b1a33 70%) no-repeat #0b1a33;color:#e8eefc;"
        "min-height:100vh;display:flex;justify-content:center;padding:20px 16px 32px}main{width:100%;max-width:560px;text-align:center}"
        "img{width:100%;height:auto;border-radius:18px;border:2px solid #d9a441;display:block}h1{font-size:clamp(1.6rem,7vw,2.3rem);line-height:1.15;margin:26px 0 10px;color:#f7e09a}"
        "p{line-height:1.5;margin:0 0 18px}ul{list-style:none;padding:0;margin:0 0 26px}li{padding:12px 14px;margin:8px 0;background:#132f4d;border:1px solid #28496b;border-radius:14px}"
        ".b{display:block;padding:18px;border-radius:16px;font-weight:800;font-size:1.2rem;text-decoration:none;background:linear-gradient(#f7e09a,#d9a441);color:#3a2506}"
        ".breve{background:none;border:2px solid #d9a441;color:#f7e09a}small{display:block;margin-top:24px;line-height:1.5;color:#a9bbd6}small a{color:#8fd0ff}")


@functools.lru_cache(maxsize=8)
def pagina(idioma: str) -> str:
    titulo, resumo, chamada, itens, baixar, breve, aviso, termos = _TEXTOS[idioma]
    e = html.escape
    img = f"{ENDERECO}/{idioma}.jpg"
    botao = f'<a class="b" href="{LOJA}">{e(baixar)}</a>' if LOJA_ABERTA else f'<div class="b breve">{e(breve)}</div>'
    return (f'<!doctype html><html lang="{idioma}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
            f'<title>{e(titulo)}</title><meta name="description" content="{e(resumo)}"><meta property="og:type" content="website"><meta property="og:site_name" content="TickerHunters">'
            f'<meta property="og:title" content="{e(titulo)}"><meta property="og:description" content="{e(resumo)}"><meta property="og:url" content="{ENDERECO}?idioma={idioma}">'
            f'<meta property="og:image" content="{img}"><meta property="og:image:type" content="image/jpeg"><meta property="og:image:width" content="1024"><meta property="og:image:height" content="500">'
            f'<meta name="twitter:card" content="summary_large_image"><style>{_CSS}</style></head><body><main><img src="/jogar/{idioma}.jpg" width="1024" height="500" alt="TickerHunters">'
            f'<h1>{e(chamada)}</h1><p>{e(resumo)}</p><ul>{"".join(f"<li>{e(i)}</li>" for i in itens)}</ul>{botao}'
            f'<small>{e(aviso)}<br><a href="/privacidade?idioma={idioma}">{e(termos)}</a></small></main></body></html>')
