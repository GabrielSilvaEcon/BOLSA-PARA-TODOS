"""Aprender · FONTES das perguntas de CERTIFICAÇÕES (CPA-10, CPA-20, CEA, CFP) — SÓ DADOS.

Cada pergunta mapeada ganha `fonte` e `validado` quando uma fonte institucional (Banco Central, CVM, COAF, FGC, ANBIMA, B3) sustenta o que
a pergunta afirma. O texto, o id e a posição da pergunta não mudam (o progresso dos jogadores fica intacto).

Regra: sem fonte que sustente a resposta, a pergunta NÃO entra aqui e segue "sem fonte" no painel do banco de perguntas.
Ficam de fora: ética/conduta, estatística, Gordon/DCF, Treynor/Information Ratio, curva de juros, política de investimento, PGBL/VGBL e
outras que dependem de livro-texto ou de tabela que não achei em fonte oficial.
Validação feita por pesquisa na web em 2026-12-06 (sem revisão de especialista). Valores que mudam (limite do FGC, faixas de IR) são os da
fonte nessa data e devem ser reconferidos."""
from __future__ import annotations

V = "2026-12-06"

_B = "https://borainvestir.b3.com.br"
FONTES = {
    "bcb_copom": ("Banco Central — Comitê de Política Monetária (Copom)", "https://www.bcb.gov.br/htms/copom_normas/a-hist.asp?frame=1"),
    "bcb_metas_inflacao": ("Banco Central — Inflation targeting (a meta é fixada pelo CMN; página em inglês)",
                           "https://www.bcb.gov.br/en/monetarypolicy/Inflationtargeting"),
    "cvm_res30": ("CVM — Resolução 30 (suitability e categorias de investidor), texto consolidado",
                  "https://conteudo.cvm.gov.br/export/sites/cvm/legislacao/resolucoes/anexos/001/resol030consolid.pdf"),
    "gov_suitability": ("gov.br/investidor — Entenda o suitability",
                        "https://www.gov.br/investidor/pt-br/investir/antes-de-investir/respeite-o-seu-perfil-de-investidor/entenda-o-suitability"),
    "fgc_apoio": ("FGC — Material de apoio ao atendimento", "https://www.fgc.org.br/documents/d/guest/fgc_material-de-apoio-ao-atendimento"),
    "coaf_faq": ("Coaf — Perguntas frequentes", "https://www.gov.br/coaf/pt-br/acesso-a-informacao/perguntas-frequentes-3"),
    "coaf_o_que_faz": ("Coaf — O que faz o Coaf?",
                       "https://www.gov.br/coaf/pt-br/centrais-de-conteudo/publicacoes/publicacoes-do-coaf-1/OquefazoCoaf.pdf/@@display-file/file"),
    "bcb_circ3978": ("Banco Central — Circular 3.978/2020 (política de PLD/FT)",
                     "https://normativos.bcb.gov.br/Lists/Normativos/Attachments/50905/Circ_3978_v4_L.pdf"),
    "anbima_supervisao": ("ANBIMA — Procedimentos da supervisão (autorregulação)",
                          "https://www.anbima.com.br/pt_br/autorregular/supervisao/procedimentos-da-supervisao.htm"),
    "cvm_res175": ("CVM — Resolução 175 (fundos de investimento), texto consolidado",
                   "https://conteudo.cvm.gov.br/export/sites/cvm/legislacao/resolucoes/anexos/100/resol175consolid.pdf"),
    "b3_ir_acoes": ("B3 (Bora Investir) — Como declarar swing trade, day trade e proventos no IR",
                    _B + "/noticias/imposto-de-renda/renda-variavel-imposto-de-renda/comprou-ou-vendeu-acoes-veja-como-declarar-swing-trade-day-trade-e-proventos-no-imposto-de-renda/"),
    "b3_capm": ("B3 (Bora Investir) — Glossário: CAPM", _B + "/glossario/capm/"),
    "b3_beta": ("B3 (Bora Investir) — Glossário: beta", _B + "/glossario/beta/"),
    "b3_var": ("B3 (Bora Investir) — Glossário: VaR", _B + "/glossario/var/"),
    "b3_pl": ("B3 (Bora Investir) — Indicador de preço sobre lucro (P/L)", _B + "/tipos-de-investimentos/renda-variavel/preco-sobre-lucro/"),
    "b3_indicadores_setor": ("B3 (Bora Investir) — 6 indicadores para comparar ações do mesmo setor",
                             _B + "/tipos-de-investimentos/renda-variavel/acoes/6-indicadores-para-comparar-acoes-de-empresas-do-mesmo-setor/"),
    "b3_juros": ("B3 (Bora Investir) — O que são juros (simples e compostos)", _B + "/tipos-de-investimentos/o-que-sao-juros-conceitos-modalidades-e-tipos/"),
    "b3_juro_real": ("B3 (Bora Investir) — Glossário: juro real", _B + "/glossario/juro-real/"),
    "b3_opcoes_futuros": ("B3 (Bora Investir) — Diferença entre opções, contratos futuros e ETFs",
                          _B + "/tipos-de-investimentos/renda-variavel/etfs/quer-investir-no-ibovespa-saiba-a-diferenca-entre-opcoes-contratos-futuros-e-etfs/"),
    "b3_marcacao": ("B3 (Bora Investir) — Professor Mira: o sobe e desce das taxas do Tesouro Direto (coluna)",
                    _B + "/colunistas/professor-mira/o-sobe-e-desce-das-taxas-do-tesouro-direto-como-funciona-a-oscilacao-dos-titulos-do-td/"),
    "b3_gestao_ativa": ("B3 (Bora Investir) — Glossário: gestão ativa (cita a fronteira eficiente de Markowitz)", _B + "/glossario/gestao-ativa/"),
    "b3_portfolio": ("B3 (Bora Investir) — Estela Borgheri: em busca do portfólio perfeito (coluna)",
                     _B + "/colunistas/estela-borgheri/em-busca-do-portfolio-perfeito-ele-existe/"),
}


def _m(prefixo: str, numeros: str, *chaves: str) -> dict[str, list[str]]:
    return {f"{prefixo}_{n}": list(chaves) for n in numeros.split()}


MAPA: dict[str, list[str]] = {}
for _d in (
    # CPA-10: sistema financeiro e autorregulação
    _m("lcpa_sfn", "2", "bcb_copom"),
    _m("lcpa_auto", "4 5", "anbima_supervisao"),
    # suitability
    _m("lcpa_suitability", "1 2 3 4", "cvm_res30", "gov_suitability"),
    _m("lcpa_suitability", "5", "cvm_res30"),
    # PLD
    _m("lcpa_pld", "2 3", "coaf_faq", "coaf_o_que_faz"),
    # indicadores, juros
    _m("lcpa_indicadores", "2", "bcb_copom", "bcb_metas_inflacao"),
    _m("lcpa_indicadores", "3", "bcb_metas_inflacao"),
    _m("lcpa_matematica", "1 2 4 5", "b3_juros"),
    _m("lcpa_matematica", "3", "b3_juro_real"),
    # risco e produtos
    _m("lcpa_risco", "1", "b3_fatores_risco", "b3_risco_mercado"),
    _m("lcpa_risco", "2", "b3_fatores_risco"),
    _m("lcpa_risco", "3", "b3_diversificacao"),
    _m("lcpa_risco", "4", "b3_volatilidade"),
    _m("lcpa_produtos", "1 2", "fgc_apoio", "fgc"),
    _m("lcpa_produtos", "3", "gov_acoes_especies"),
    _m("lcpa_produtos", "4", "td_comecar"),
    _m("lcpa_produtos", "5", "b3_rf_rv"),
    # fundos e tributação
    _m("lcpa_fundos", "1", "cvm_res175"),
    _m("lcpa_fundos", "3", "fgc_apoio"),
    _m("lcpa_fundos", "5", "cvm_res175", "gov_fundos_consulta"),
    _m("lcpa_tributacao", "1", "b3_tab_regressiva"),
    _m("lcpa_tributacao", "2", "bb_come_cotas"),
    _m("lcpa_tributacao", "3", "b3_isentos_ir"),
    _m("lcpa_tributacao", "5", "b3_ir_acoes"),
    # CPA-20: investidores, PLD, Sharpe, derivativos, fundos, tributos
    _m("lcr_investidores", "1 2 3 5", "cvm_res30"),
    _m("lcr_pld", "1 2", "bcb_circ3978"),
    _m("lcr_sharpe", "1 2 4", "b3_sharpe"),
    _m("lcr_sharpe", "5", "b3_diversificacao"),
    _m("lcr_rf_preco", "1 4", "b3_marcacao"),
    _m("lcr_derivativos", "2 3", "b3_opcoes_futuros"),
    _m("lcr_fundos", "1 2 5", "cvm_res175"),
    _m("lcr_tributos", "1 2 4", "b3_ir_acoes"),
    # CEA / CFP
    _m("lci_markowitz", "1 2", "b3_portfolio", "b3_gestao_ativa"),
    _m("lci_capm", "1 2 3 5", "b3_capm", "b3_beta"),
    _m("lci_var", "1 2 3", "b3_var"),
    _m("lci_var", "4", "b3_risco_mercado"),
    _m("lci_multiplos", "1", "b3_pl"),
    _m("lci_multiplos", "3", "b3_acao_barata"),
    _m("lci_multiplos", "4 5", "b3_indicadores_setor"),
    _m("lci_alocacao", "3 4", "b3_rebalanceamento"),
):
    MAPA.update(_d)
