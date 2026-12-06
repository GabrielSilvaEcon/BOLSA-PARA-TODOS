"""Aprender · FONTES — última rodada (Investimentos: renda fixa, ETFs, risco, cripto; Certificações: previdência) — SÓ DADOS.

Mesma regra das rodadas anteriores: só entra pergunta que uma fonte institucional sustenta; texto, id e posição não mudam.
Validação por pesquisa na web em 2026-12-06 (sem revisão de especialista)."""
from __future__ import annotations

V = "2026-12-06"

FONTES = {
    "gov_etfs_duvidas": ("gov.br/investidor — Principais dúvidas dos investidores sobre ETFs",
                         "https://www.gov.br/investidor/pt-br/investir/tipos-de-investimentos/etfs/principais-duvidas-dos-investidores-sobre-etfs"),
    "b3_etf_analisar": ("B3 (Bora Investir) — Dicas de como analisar um ETF (tracking error e tracking difference)",
                        "https://borainvestir.b3.com.br/tipos-de-investimentos/renda-variavel/etfs/duvidas-sobre-qual-etf-escolher/"),
    "b3_fundos_avaliar": ("B3 (Bora Investir) — O que avaliar antes de investir em fundos (inclui drawdown)",
                          "https://borainvestir.b3.com.br/tipos-de-investimentos/renda-variavel/fundos-investimento/o-que-avaliar-antes-de-investir-em-fundos-de-investimento/"),
}

MAPA: dict[str, list[str]] = {
    "l_rf_como_4": ["td_comecar"],
    "l_rf_como_6": ["bcb_glossario", "fgc_apoio"],
    "li_indexadores_5": ["b3_juro_real", "bcb_glossario"],
    "l_etfs_5": ["gov_etfs_duvidas", "b3_etf_analisar"],
    "l_risc1_3": ["b3_fundos_avaliar"],
    "l_risc2_4": ["b3_fundos_avaliar"],
    "l_cripto_2": ["fgc_apoio"],
    # CPA-20: previdência (mesmas fontes de Especializações: Susep e Receita)
    "lcr_previdencia_1": ["susep_pgbl_faq", "receita_dirpf_faq"],
    "lcr_previdencia_2": ["susep_pgbl_faq"],
    "lcr_previdencia_3": ["susep_pgbl_faq"],
    "lcr_previdencia_4": ["susep_pgbl_faq", "receita_dirpf_faq"],
}
