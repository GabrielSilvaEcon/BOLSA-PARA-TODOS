"""Aprender · FONTES das perguntas antigas de FINANÇAS e CARTÕES — SÓ DADOS.

Cada pergunta mapeada ganha `fonte` e `validado` quando uma fonte (Banco Central, IBGE, gov.br/investidor, B3) sustenta o que a pergunta afirma.
Texto, id e posição não mudam (o progresso dos jogadores fica intacto).

Regra: sem fonte que sustente a resposta, a pergunta NÃO entra aqui e segue "sem fonte" no painel.
Ficam de fora: hábitos de orçamento (gastar menos, compras por impulso, quanto investir), definição de risco, pares de termos e regras de
cartão sem página oficial achada (rotativo, benefícios, escolha do cartão). Validação por pesquisa na web em 2026-12-06 (sem especialista)."""
from __future__ import annotations

V = "2026-12-06"

_B = "https://borainvestir.b3.com.br/objetivos-financeiros/organizar-as-contas"
FONTES = {
    "gov_risco_retorno": ("gov.br/investidor — Risco (relação entre risco e retorno)",
                          "https://www.gov.br/investidor/pt-br/investir/tipos-de-investimentos/fundos-de-investimentos/risco"),
    "gov_evitando_problemas": ("gov.br/investidor — Evitando problemas (promessas de retorno irreais)",
                               "https://www.gov.br/investidor/pt-br/investir/cuidados-ao-investir/evitando-problemas"),
    "ibge_inflacao": ("IBGE — Inflação", "https://www.ibge.gov.br/explica/inflacao.php"),
    "bcb_glossario": ("Banco Central — Glossário simplificado de termos financeiros (cidadania financeira)",
                      "https://www.bcb.gov.br/content/cidadaniafinanceira/documentos_cidadania/Informacoes_gerais/glossario_cidadania_financeira.pdf"),
    "caixa_inflacao": ("Caixa — Educação financeira: juros e inflação", "https://www.caixa.gov.br/educacao-financeira/voce/juros-inflacao/Paginas/default.aspx"),
    "bcb_cartilha_cartao": ("Banco Central — Cartilha do cartão de crédito", "https://www.bcb.gov.br/content/publicacoes/outras_pub_alfa/cartilha_cartao.pdf"),
    "b3_cartao_quando": ("B3 (Bora Investir) — Cartão de crédito: quando vale a pena usar e quais os cuidados",
                         _B + "/cartao-de-credito-quando-vale-a-pena-usar-e-quais-os-cuidados-necessarios/"),
    "b3_cashback_milhas": ("B3 (Bora Investir) — Cashback ou milhas: qual compensa mais",
                           "https://borainvestir.b3.com.br/objetivos-financeiros/cashback-ou-milhas-qual-compensa-mais-na-hora-de-usar-o-cartao-de-credito/"),
}


def _m(prefixo: str, numeros: str, *chaves: str) -> dict[str, list[str]]:
    return {f"{prefixo}_{n}": list(chaves) for n in numeros.split()}


MAPA: dict[str, list[str]] = {}
for _d in (
    _m("l_risco", "1", "gov_evitando_problemas", "gov_risco_retorno"),
    _m("l_risco", "2", "gov_risco_retorno"),
    _m("l_risco", "5", "gov_evitando_problemas"),
    _m("l_inflacao", "1", "ibge_inflacao"),
    _m("l_inflacao", "3", "bcb_glossario"),
    _m("l_inflacao", "5", "caixa_inflacao", "ibge_inflacao"),
    _m("lc_funciona", "2 4", "b3_cartao_quando"),
    _m("lc_anuidade", "1", "bcb_cartilha_cartao"),
    _m("lc_anuidade", "4", "b3_cartao_quando", "b3_cashback_milhas"),
    _m("lc_escolher", "5", "b3_cashback_milhas"),
    _m("lc_cashback", "4 5", "b3_cashback_milhas"),
    _m("lc_beneficios", "2", "b3_cashback_milhas"),
):
    MAPA.update(_d)
