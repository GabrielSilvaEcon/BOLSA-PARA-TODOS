"""Aprender · FONTES das perguntas antigas de INVESTIMENTOS — SÓ DADOS.

Cada pergunta antiga da área de Investimentos ganha `fonte` e `validado` quando uma fonte institucional (B3, CVM, gov.br, Banco Central,
Tesouro Direto, FGC, Susep) sustenta o que a pergunta afirma. A pergunta em si não muda (mesmo id, mesma posição, mesmo progresso).

Regra: sem fonte que sustente a resposta, a pergunta NÃO entra aqui e continua aparecendo como "sem fonte" no painel do banco de perguntas.
Ficam de fora (pendentes) as que dependem de método de cálculo, de opinião de mercado ou de regra que não achei em fonte oficial.
Validação feita por pesquisa na web em 2026-12-06 (não houve revisão de especialista)."""
from __future__ import annotations

V = "2026-12-06"

FONTES = {
    "b3_etf_internacional": ("B3 — ETF Internacional", "https://b3.com.br/pt_br/produtos-e-servicos/negociacao/renda-variavel/etf-internacional.htm"),
    "b3_bdr_etf": ("B3 — BDRs de ETF", "https://b3.com.br/pt_br/produtos-e-servicos/negociacao/renda-variavel/brazilian-depositary-receipts-bdrs-de-etf.htm"),
    "gov_fundos_consulta": ("gov.br/investidor — Consulta a Fundos (regulamento, lâmina e carteira)", "https://www.gov.br/investidor/pt-br/ferramentas/consulta-a-fundos"),
    "cvm_caderno_fundos": ("gov.br/investidor (CVM) — Caderno CVM sobre fundos de investimento",
                           "https://www.gov.br/investidor/pt-br/educacional/publicacoes-educacionais/cadernos/cvm-caderno-03-3ed.pdf"),
    "bb_come_cotas": ("Investalk (Banco do Brasil) — Come-cotas sobre fundos",
                      "https://investalk.bb.com.br/noticias/quero-aprender/e-chegada-a-hora-do-desconto-de-come-cotas-sobre-fundos"),
    "gov_acoes_especies": ("gov.br/investidor — Espécies de ações",
                           "https://www.gov.br/investidor/pt-br/investir/tipos-de-investimentos/acoes/especies-de-acoes"),
    "b3_dividendos": ("B3 (Bora Investir) — Glossário: dividendos", "https://borainvestir.b3.com.br/glossario/dividendos/"),
    "b3_dividend_yield": ("B3 (Bora Investir) — Glossário: dividend yield", "https://borainvestir.b3.com.br/glossario/dividend-yield/"),
    "b3_acao_barata": ("B3 (Bora Investir) — Ação barata ou cilada?",
                       "https://borainvestir.b3.com.br/tipos-de-investimentos/renda-variavel/acoes/acao-barata-ou-cilada-como-identificar-oportunidades-na-bolsa-para-dividendos-e-valorizacao/"),
    "b3_valuation": ("B3 (Bora Investir) — O que é valuation",
                     "https://borainvestir.b3.com.br/tipos-de-investimentos/renda-variavel/acoes/esta-acao-esta-barata-ou-vale-pouco-mesmo-entenda-o-que-e-valuation/"),
    "b3_vacancia": ("B3 (Bora Investir) — Vacância em FIIs",
                    "https://borainvestir.b3.com.br/tipos-de-investimentos/renda-variavel/fundos-investimento/vacancia-em-fiis-saiba-como-analisar-o-indicador-chave/"),
    "b3_risco_mercado": ("B3 (Bora Investir) — Glossário: risco de mercado", "https://borainvestir.b3.com.br/glossario/risco-de-mercado/"),
    "b3_fatores_risco": ("B3 (Bora Investir) — Glossário: fatores de risco", "https://borainvestir.b3.com.br/glossario/fatores-de-risco/"),
    "b3_volatilidade": ("B3 (Bora Investir) — O que é volatilidade",
                        "https://borainvestir.b3.com.br/objetivos-financeiros/investir-melhor/o-que-e-volatilidade-entenda-com-o-bora/"),
    "b3_sharpe": ("B3 (Bora Investir) — Glossário: índice de Sharpe", "https://borainvestir.b3.com.br/glossario/indice-de-sharpe/"),
    "b3_tab_regressiva": ("B3 (Bora Investir) — Glossário: tabela regressiva do imposto de renda",
                          "https://borainvestir.b3.com.br/glossario/tabela-regressiva-do-imposto-de-renda/"),
    "b3_isentos_ir": ("B3 (Bora Investir) — Quais investimentos são isentos de IR",
                      "https://borainvestir.b3.com.br/noticias/imposto-de-renda/quais-investimentos-sao-isentos-de-ir-confira-a-tabela-atualizada-de-tributacao/"),
    "bcb_meta_selic": ("Banco Central — Meta Selic definida pelo Copom (dados abertos)",
                       "https://dadosabertos.bcb.gov.br/dataset/groups/432-taxa-de-juros---meta-selic-definida-pelo-copom"),
    "td_renda_mais": ("Tesouro Direto — Planeje sua aposentadoria com o RendA+", "https://www.tesourodireto.com.br/b/planeje-sua-aposentadoria-com-o-renda-"),
    "b3_rebalanceamento": ("B3 (Bora Investir) — Glossário: rebalanceamento de carteira",
                           "https://borainvestir.b3.com.br/glossario/rebalanceamento-de-carteira/"),
    "b3_acompanhar": ("B3 (Bora Investir) — De quanto em quanto tempo analisar os investimentos",
                      "https://borainvestir.b3.com.br/objetivos-financeiros/investir-melhor/de-quanto-em-quanto-tempo-devo-analisar-meus-investimentos/"),
    "b3_perfil": ("B3 (Bora Investir) — Perfil do investidor",
                  "https://borainvestir.b3.com.br/objetivos-financeiros/perfil-do-investidor-por-que-e-importante-descobrir-o-seu/"),
    "cvm_empresas": ("CVM — Empresas.NET: informações das companhias abertas",
                     "https://www.gov.br/cvm/pt-br/assuntos/noticias/2019-1/nova-versao-do-empresasnet-moderniza-busca-por-informacoes-de-companhias-abertas-59dc2c429727468ba15e85b54661ab5e"),
}

# id da pergunta -> chaves das fontes (as fontes antigas e as das trilhas "Comece por aqui" já estão no catálogo)
MAPA: dict[str, list[str]] = {
    # renda fixa
    "l_rf_como_1": ["b3_renda_fixa", "td_comecar", "b3_cdb"],
    "l_rf_como_2": ["b3_renda_fixa", "td_comecar"],
    "l_rf_como_3": ["b3_renda_fixa", "b3_rf_rv", "td_comecar"],
    "l_rf_como_5": ["b3_cdb", "fgc"],
    "l_rf_taxa_1": ["b3_cdb", "b3_tab_regressiva"],
    "l_rf_taxa_4": ["td_comecar", "b3_tesouro"],
    # ações
    "l_acoes_1": ["b3_acoes"],
    "l_acoes_2": ["b3_acoes", "gov_acoes_ganha", "b3_liquidez"],
    "l_acoes_3": ["gov_acoes_riscos"],
    "l_acoes_4": ["gov_acoes_especies", "b3_acoes"],
    "l_acoes_5": ["b3_rf_rv"],
    # fundos imobiliários
    "l_fiis_1": ["b3_fii", "b3_fii_guia"],
    "l_fiis_2": ["b3_fii_guia"],
    "l_fiis_3": ["b3_fii_guia"],
    "l_fiis_4": ["b3_vacancia"],
    "l_fiis_5": ["b3_fii_guia"],
    # ETFs
    "l_etfs_1": ["b3_etf_internacional"],
    "l_etfs_2": ["b3_etf_internacional"],
    "l_etfs_3": ["b3_etf_internacional"],
    "l_etfs_4": ["b3_etf_internacional", "b3_bdr_etf"],
    # fundos de investimento
    "l_fundos_1": ["cvm_caderno_fundos"],
    "l_fundos_2": ["gov_fundos_consulta"],
    "l_fundos_5": ["bb_come_cotas"],
    # criptomoedas
    "l_cripto_1": ["b3_criptoativos"],
    "l_cripto_3": ["cvm_cripto_forex", "cvm_golpe"],
    "l_cripto_5": ["ledger_carteira", "cvm_alerta_cripto"],
    # diversificação e carteira
    "l_div2_1": ["b3_diversificacao"],
    "l_div2_3": ["b3_diversificacao"],
    "l_div2_4": ["b3_diversificacao"],
    "l_div2_5": ["b3_diversificacao"],
    "l_carteira_3": ["b3_rebalanceamento"],
    "l_carteira_4": ["b3_acompanhar"],
    # análise de empresas
    "l_fa_4": ["cvm_empresas"],
    "l_ind_3": ["b3_vacancia"],
    # dividendos
    "l_div_1": ["b3_dividendos"],
    "l_div_2": ["b3_dividend_yield"],
    "l_div_3": ["b3_acao_barata", "b3_dividend_yield"],
    "l_div_4": ["b3_acao_barata"],
    "l_div_5": ["b3_dividendos"],
    # valuation e análise técnica
    "l_val_1": ["b3_valuation"],
    "l_tec_1": ["b3_analise_tecnica"],
    "l_tec_2": ["b3_analise_tecnica"],
    # riscos
    "l_risc1_1": ["b3_fatores_risco", "b3_risco_mercado", "b3_cdb"],
    "l_risc1_2": ["b3_volatilidade"],
    "l_risc2_1": ["b3_sharpe"],
    "l_risc2_2": ["b3_sharpe", "b3_volatilidade"],
    # impostos
    "l_trib_1": ["b3_tab_regressiva"],
    "l_trib_3": ["b3_tab_regressiva"],
    "l_trib_4": ["b3_tab_regressiva", "b3_isentos_ir", "b3_fii_guia"],
    # Tesouro, CDB, LCI e LCA, indexadores
    "li_tesouro_1": ["td_comecar", "gov_tesouro_selic", "td_renda_mais"],
    "li_tesouro_2": ["td_comecar"],
    "li_tesouro_3": ["td_comecar"],
    "li_tesouro_4": ["gov_tesouro_selic"],
    "li_tesouro_5": ["td_renda_mais"],
    "li_cdb_lci_2": ["b3_tab_regressiva", "b3_isentos_ir"],
    "li_cdb_lci_4": ["b3_cdb", "fgc"],
    "li_indexadores_2": ["b3_cdb"],
    # rebalanceamento e objetivos
    "li_rebalancear_1": ["b3_rebalanceamento"],
    "li_rebalancear_2": ["b3_rebalanceamento"],
    "li_rebalancear_3": ["b3_rebalanceamento"],
    "li_rebalancear_5": ["b3_rebalanceamento"],
    "li_objetivos_1": ["b3_rf_rv", "b3_liquidez"],
    "li_objetivos_2": ["b3_rf_rv", "b3_perfil"],
    "li_objetivos_4": ["b3_perfil"],
}
