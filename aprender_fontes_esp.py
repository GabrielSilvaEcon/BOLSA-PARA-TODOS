"""Aprender · FONTES das perguntas antigas de ESPECIALIZAÇÕES — SÓ DADOS.

Cada pergunta mapeada ganha `fonte` e `validado` quando uma fonte (Sebrae, gov.br, Receita, Susep, IBGE, Banco Central) sustenta o que a pergunta
afirma. Texto, id e posição não mudam (o progresso dos jogadores fica intacto).

Regra: sem fonte que sustente a resposta, a pergunta NÃO entra aqui e segue "sem fonte" no painel.
Ficam de fora: fluxo de caixa, dinheiro a dois, mesada, câmbio, independência financeira, aluguel x financiamento, reserva de quem tem renda
variável, proteção do autônomo e outras sem página oficial achada. Regras que mudam (limites do MEI, faixas de IR, percentuais de previdência)
valem pela fonte em 2026-12-06 e precisam ser reconferidas. Validação por pesquisa na web (sem revisão de especialista)."""
from __future__ import annotations

V = "2026-12-06"

FONTES = {
    "susep_pgbl_faq": ("Susep — Previdência complementar aberta: perguntas e respostas",
                       "https://www.gov.br/susep/pt-br/copy_of_planos-e-produtos/previdencia-complementar-aberta/perguntas-e-respostas/previdencia-complementar-aberta-perguntas-e-respostas"),
    "receita_dirpf_faq": ("Receita Federal — Perguntas frequentes do imposto de renda (DIRPF)",
                          "https://www.gov.br/receitafederal/pt-br/acesso-a-informacao/perguntas-frequentes/imposto-de-renda/dirpf"),
    "receita_carne_leao": ("Receita Federal — Carnê-leão", "https://www.gov.br/receitafederal/pt-br/assuntos/meu-imposto-de-renda/pagamento/carne-leao"),
    "ibge_pib": ("IBGE — Produto Interno Bruto (PIB)", "https://www.ibge.gov.br/explica/pib.php"),
    "bcb_consorcio": ("Banco Central — Panorama do sistema de consórcios (crédito, contemplação e taxa de administração)",
                      "https://www.bcb.gov.br/content/estabilidadefinanceira/panoramaconsorcio/panorama_de_consorcios_2024.pdf"),
    "caixa_sac_price": ("Caixa — SAC ou Price: diferenças entre os sistemas de amortização",
                        "https://caixanoticias.caixa.gov.br/Paginas/Not%C3%ADcias/2026/02-FEVEREIRO/SAC-ou-Price-entenda-as-diferen%C3%A7as-entre-os-sistemas-de-amortiza%C3%A7%C3%A3o-e-fa%C3%A7a-a-melhor-escolha.aspx"),
}


def _m(prefixo: str, numeros: str, *chaves: str) -> dict[str, list[str]]:
    return {f"{prefixo}_{n}": list(chaves) for n in numeros.split()}


MAPA: dict[str, list[str]] = {}
for _d in (
    _m("le_separar", "1 2 4", "sebrae_separar"),
    _m("le_preco", "1", "sebrae_preco"),
    _m("le_preco", "3", "sebrae_margem"),
    _m("le_mei", "1 2 3 5", "gov_mei_faq", "sebrae_deveres_mei"),
    _m("le_inss", "2", "gov_meu_inss", "gov_cnis"),
    _m("le_renda_variavel", "5", "receita_carne_leao"),
    _m("le_pgbl_vgbl", "1 2 3 4", "susep_pgbl_faq", "receita_dirpf_faq"),
    _m("le_selic_inflacao", "1", "bcb_copom", "bcb_metas_inflacao"),
    _m("le_selic_inflacao", "3", "ibge_inflacao"),
    _m("le_pib", "1", "ibge_pib"),
    _m("le_sac_price", "1 2 3", "caixa_sac_price"),
    _m("le_consorcio", "1 2", "bcb_consorcio"),
):
    MAPA.update(_d)
