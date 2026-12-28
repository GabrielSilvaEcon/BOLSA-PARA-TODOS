"""Menu suspenso de seções: substitui `st.tabs` quando há muitas abas (celular).

Uso igual ao do st.tabs:  abas = secoes.abas(["A", "B", "C", "D"]);  with abas[0]: ...
Mostra um seletor compacto com a seção atual e só exibe o conteúdo dela. Com menos de `minimo` seções, usa as abas normais
(2 ou 3 abas curtas cabem na tela). A escolha fica guardada no session_state, então a pessoa volta à mesma seção.
"""
from __future__ import annotations

import hashlib
import re
import sys

import streamlit as st

_ICONE = re.compile(r":material/[a-z0-9_]+:\s*")

_CSS = """<style>
[class*="st-key-abaoff_"] {display:none !important;}
[class*="st-key-abasel_"] {margin:0 0 .6rem 0;}
[class*="st-key-abasel_"] [data-baseweb="select"] > div {min-height:44px; border-radius:14px; font-weight:800;}
[class*="st-key-abasel_"] [data-baseweb="select"] div[value], [class*="st-key-abasel_"] [data-baseweb="select"] span {font-weight:800;}
</style>"""


CORES = ("#8B6CFF", "#2BA7C9", "#3DDC97", "#F2B84B", "#FF9B3D", "#FF6B8A", "#B02FC8", "#6E8BFF")
# palavra do rótulo (sem acento, minúscula) -> ícone Material; vale a primeira que aparecer
ICONES = (("resumo", "dashboard"), ("painel", "dashboard"), ("visao geral", "dashboard"), ("aloca", "pie_chart"), ("diversific", "hub"),
          ("risco", "shield"), ("rentab", "trending_up"), ("desempenho", "trending_up"), ("renda", "payments"), ("otimiz", "tune"),
          ("rebal", "balance"), ("cenario", "insights"), ("relatorio", "description"), ("preco justo", "price_check"), ("multiplo", "calculate"),
          ("dividend", "savings"), ("saude", "health_and_safety"), ("dcf", "account_tree"), ("fluxo", "account_tree"), ("tecnic", "candlestick_chart"),
          ("grafico", "candlestick_chart"), ("principais", "star"), ("ultimas", "schedule"), ("economi", "public"), ("corporativ", "business"),
          ("cripto", "currency_bitcoin"), ("carteira", "account_balance_wallet"), ("token", "toll"), ("on-chain", "link"), ("seguranca", "lock"),
          ("historico", "history"), ("compar", "compare_arrows"), ("ajuda", "help"), ("composicao", "donut_small"), ("custo", "request_quote"),
          ("noticia", "newspaper"), ("liga", "groups"), ("ranking", "leaderboard"), ("simul", "science"), ("estresse", "bolt"), ("meta", "flag"))
_FALLBACK = ("bolt", "category", "insights", "tune", "flag", "widgets")


def _sem_acento(t: str) -> str:
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn")


def icone_da_secao(nome: str, i: int = 0) -> str:
    """Ícone Material da seção pelo nome; sem palavra conhecida, um ícone neutro que varia com a posição."""
    n = _sem_acento(nome)
    for chave, ic in ICONES:
        if chave in n:
            return f":material/{ic}:"
    return f":material/{_FALLBACK[i % len(_FALLBACK)]}:"


def _limpo(rotulo: str) -> str:
    return _ICONE.sub("", str(rotulo)).strip()


def _alternar(chave: str, rotulo: str) -> None:
    """Toque no botão da seção: ela passa a ser a única visível (sempre há uma seção ativa)."""
    st.session_state[chave] = rotulo


def aberta(key: str) -> str | None:
    """Rótulo da seção ativa de `key`. Serve para só calcular a seção visível."""
    return st.session_state.get(f"acd_{key}")


def abas(rotulos: list[str], key: str | None = None, minimo: int = 4, resumos: dict | None = None) -> list:
    """Devolve uma lista de containers (um por seção). Com `minimo` seções ou mais, mostra botões de navegação no topo (2 ou 3 por linha)
    e SÓ o conteúdo da seção tocada aparece; sempre há uma seção ativa (a primeira, no começo). `resumos` ({rótulo: texto curto}) mostra o
    resultado da análise da seção ativa logo abaixo dos botões. Com menos seções, usa as abas normais."""
    rotulos = [str(r) for r in rotulos]
    if len(rotulos) < minimo:
        return st.tabs(rotulos)
    if key is None:
        quadro = sys._getframe(1)
        ident = f"{quadro.f_code.co_filename}:{quadro.f_lineno}|" + "|".join(r.replace("🔒 ", "") for r in rotulos)
        key = hashlib.md5(ident.encode("utf-8"), usedforsecurity=False).hexdigest()[:10]
    chave = f"acd_{key}"
    if st.session_state.get(chave) not in rotulos:
        st.session_state[chave] = rotulos[0]
    ativo = st.session_state[chave]
    resumos = resumos or {}
    st.markdown("<style>" + "".join(f'.st-key-{chave}_b{i}{{--ac:{CORES[i % len(CORES)]}}}' for i in range(len(rotulos))) + "</style>", unsafe_allow_html=True)
    por_linha = 2 if len(rotulos) <= 4 else 3
    _q = f"html body .stApp.stApp.stApp .st-key-acdnav_{key}"
    st.markdown(f"<style>{_q}[data-testid=\"stVerticalBlock\"],{_q}>[data-testid=\"stVerticalBlock\"]{{display:grid !important;"
                f"grid-template-columns:repeat({por_linha},minmax(0,1fr)) !important;gap:8px !important}}</style>", unsafe_allow_html=True)
    with st.container(key=f"acdnav_{key}"):                    # grade CSS: a regra global de 3+ colunas do app não a quebra em duas linhas
        for i, r in enumerate(rotulos):
            nome = _limpo(r)
            st.button(nome, key=f"{chave}_b{i}", type="primary" if r == ativo else "secondary",
                      icon=icone_da_secao(nome, i), on_click=_alternar, args=(chave, r), width="stretch")
    res = resumos.get(ativo) or resumos.get(ativo.replace("🔒 ", ""))
    if res:
        st.markdown(f"<div style='margin:2px 0 10px;padding:8px 12px;border-radius:12px;background:var(--dz-cartao);border:1px solid var(--dz-borda);"
                    f"font-size:.84rem;font-weight:700;color:var(--dz-texto)'>{res}</div>", unsafe_allow_html=True)
    return [st.container(key=(f"acdon_{key}_{i}" if rotulos[i] == ativo else f"abaoff_{key}_{i}")) for i in range(len(rotulos))]
