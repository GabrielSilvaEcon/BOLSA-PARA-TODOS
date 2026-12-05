"""Aprender · limpeza das perguntas de conta nas lições existentes (iniciante e intermediário; Certificações ficam como estão).

Duas ferramentas, sempre na MESMA posição da pergunta (o id `<lição>_<n>` e o progresso do jogador não mudam):
  SUBSTITUICOES — a pergunta de conta sai e entra uma de ideia, com fonte e data de validação;
  AJUSTES       — só o texto muda (sem número de enfeite); nenhum fato novo entra, então não leva fonte nova.
Fica de fora o que não tem fonte confiável: sem fonte, a pergunta não entra (ver PENDENTES)."""
from __future__ import annotations

V = "2026-12-05"

FONTES = {
    "sebrae_mei": ("Sebrae — Guia de gestão financeira para MEI",
                   "https://sebrae.com.br/Sebrae/Portal%20Sebrae/Arquivos/ebook_sebrae_guia-de-gestao-financeira-para-mei.pdf"),
    "sebrae_preco": ("Sebrae — Saiba como fazer seu preço de venda",
                     "https://sebrae.com.br/Sebrae/Portal%20Sebrae/Arquivos/ebook_sebrae_saiba_como_fazer_seu_preco_de_venda.pdf"),
    "b3_diversificar": ("B3 (Bora Investir) — Diversificação de investimentos",
                        "https://borainvestir.b3.com.br/objetivos-financeiros/investir-melhor/diversificacao-de-investimentos-por-que-e-tao-importante-e-como-fazer/"),
    "b3_candle": ("B3 (Bora Investir) — Glossário: candle", "https://borainvestir.b3.com.br/glossario/candle/"),
    "b3_stop": ("B3 (Bora Investir) — Glossário: stop loss", "https://borainvestir.b3.com.br/glossario/stop-loss/"),
    "b3_risco": ("B3 (Bora Investir) — Gerenciamento de risco",
                 "https://borainvestir.b3.com.br/tipos-de-investimentos/renda-variavel/day-trade/gerenciamento-de-risco-no-day-trade-tecnicas-para-proteger-seu-capital/"),
    "b3_lci": ("B3 (Bora Investir) — CDB, LCI ou LCA: qual rende mais",
               "https://borainvestir.b3.com.br/objetivos-financeiros/investir-melhor/cdb-lci-ou-lca-como-calcular-qual-rende-mais/"),
    "b3_aportes": ("B3 (Bora Investir) — Aportes mensais, trimestrais ou anuais",
                   "https://borainvestir.b3.com.br/objetivos-financeiros/investir-melhor/fazer-aportes-mensais-trimestrais-ou-anuais-qual-a-diferenca/"),
    "b3_aluguel": ("B3 (Bora Investir) — Financiamento x aluguel",
                   "https://borainvestir.b3.com.br/objetivos-financeiros/financiamento-x-aluguel-o-que-vale-mais-a-pena-na-hora-de-procurar-um-imovel/"),
    "b3_liberdade": ("B3 (Bora Investir) — Glossário: liberdade financeira", "https://borainvestir.b3.com.br/glossario/liberdade-financeira/"),
    "cvm_cripto": ("CVM — Alerta sobre criptoativos (2018)",
                   "https://www.gov.br/investidor/pt-br/educacional/publicacoes-educacionais/alertas/alerta_cvm_criptoativos_10052018.pdf"),
    "cvm_apostila3": ("CVM — Programa Bem-Estar Financeiro, apostila 3 (controle financeiro)",
                      "https://www.gov.br/investidor/pt-br/educacional/programa-bem-estar-financeiro/programa-bem-estar-financeiro-arquivos/apostila-03.pdf"),
    "capes_cartilha": ("CAPES — Cartilha de Educação Financeira",
                       "https://educapes.capes.gov.br/bitstream/capes/1181114/2/Cartilha%20Educa%c3%a7%c3%a3o%20Financeira%20Completa.pdf"),
    "idec_pontos": ("Idec — Pagar contas com cartão de crédito nem sempre compensa",
                    "https://idec.org.br/consultas/dicas-e-direitos/pagar-contas-com-carto-de-credito-nem-sempre-compensa"),
    "idec_tipos": ("Idec — Tipos de cartão de crédito",
                   "https://idec.org.br/dicas-e-direitos/cartao-de-credito-consignado-4-tipos-de-cartoes-para-conhecer"),
}


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


SUBSTITUICOES = {
    "l_inflacao_2": _q(["bcb_caderno"], tipo="vf", pergunta="Quando o investimento rende menos do que a inflação do período, o poder de compra diminui.", correta=True,
                       explicacao="Se os preços sobem mais do que o seu dinheiro rendeu, você compra menos do que comprava antes, mesmo com o saldo maior."),
    "l_rf_taxa_3": _q(["b3_lci"], tipo="escolha", pergunta="Por que comparar um CDB e uma LCI só pela porcentagem do CDI pode enganar?",
                      opcoes=["A LCI é isenta de IR para pessoa física, então a comparação deve ser pelo rendimento depois do imposto", "A LCI não rende nada",
                              "O CDI muda de nome entre os dois", "O CDB é garantido pelo governo"], correta=0,
                      explicacao="O que importa é o que sobra no seu bolso: o CDB paga Imposto de Renda e a LCI, para pessoa física, não."),
    "l_div2_2": _q(["b3_diversificar"], tipo="vf", pergunta="Ter várias ações do mesmo setor já é uma diversificação completa.", correta=False,
                   explicacao="Se o setor inteiro tem um problema, todas as ações sofrem juntas. Diversificar é espalhar o risco entre ativos diferentes."),
    "lf_gastar_menos_2": _q(["cvm_apostila3"], tipo="escolha", pergunta="Por que anotar até os gastos pequenos ajuda a controlar o orçamento?",
                            opcoes=["Porque o registro mostra para onde o dinheiro vai e permite comparar os gastos", "Porque gasto pequeno não conta",
                                    "Porque o banco exige esse registro", "Porque dispensa fazer orçamento"], correta=0,
                            explicacao="Quem registra as despesas enxerga onde pode cortar. Sem o registro, os gastos pequenos passam despercebidos."),
    "lf_quanto_investir_2": _q(["b3_aportes"], tipo="escolha", pergunta="Para quem tem renda previsível, como um salário, qual frequência de aportes costuma ser indicada?",
                               opcoes=["Todo mês, de forma regular", "Só uma vez por ano", "Só quando sobrar alguma coisa", "Nunca"], correta=0,
                               explicacao="Aportes mensais combinam com quem recebe todo mês e viram um hábito, em vez de depender da sobra."),
    "lc_beneficios_1": _q(["idec_pontos"], tipo="escolha", pergunta="Segundo o Idec, pagar contas no cartão só para acumular pontos:",
                          opcoes=["Nem sempre compensa", "Sempre compensa", "É a melhor forma de economizar", "Elimina a anuidade"], correta=0,
                          explicacao="Pontos não são dinheiro grátis: vale comparar o que se ganha com o que a escolha custa antes de mudar o jeito de pagar."),
    "lc_cashback_2": _q(["idec_tipos"], tipo="escolha", pergunta="O que diferencia o cashback dos pontos do cartão?",
                        opcoes=["O cashback devolve parte do valor gasto; os pontos são acumulados e trocados por prêmios ou milhas",
                                "O cashback só existe para quem viaja", "Os dois são exatamente a mesma coisa", "O cashback só existe no cartão de débito"], correta=0,
                        explicacao="Cashback é um retorno direto, em dinheiro ou crédito. Pontos dependem de trocar por algo, e o valor muda conforme o uso."),
    "li_cdb_lci_3": _q(["b3_lci"], tipo="escolha", pergunta="Quanto mais tempo o dinheiro fica aplicado em um CDB, o que costuma acontecer com a alíquota do Imposto de Renda?",
                       opcoes=["Ela diminui", "Ela aumenta", "Fica sempre igual", "Desaparece no primeiro dia"], correta=0,
                       explicacao="A tabela do IR é regressiva: quem deixa o dinheiro por mais tempo paga uma alíquota menor."),
    "li_indexadores_3": _q(["bcb_caderno"], tipo="escolha", pergunta="Por que olhar só o rendimento nominal de um investimento pode enganar?",
                           opcoes=["Porque a inflação do período corrói parte do que você ganhou", "Porque o nominal é sempre menor que o real",
                                   "Porque o nominal não paga imposto", "Porque o nominal só existe na poupança"], correta=0,
                           explicacao="O que conta é o ganho acima da inflação, o retorno real. O número nominal não mostra quanto o seu poder de compra cresceu."),
    "li_aportes_2": _q(["b3_aportes"], tipo="escolha", pergunta="Investir um valor todo mês, em vez de tudo de uma vez, ajuda a:",
                       opcoes=["Diluir o custo médio das compras ao longo do tempo", "Garantir lucro todo mês", "Eliminar o risco do investimento", "Evitar qualquer imposto"], correta=0,
                       explicacao="Comprar aos poucos, em preços diferentes, evita apostar tudo em um único momento."),
    "lt_candles_3": _q(["b3_candle"], tipo="escolha", pergunta="O corpo do candle representa a diferença entre quais preços?",
                       opcoes=["Abertura e fechamento", "Máxima e mínima", "Compra e venda", "Ontem e hoje"], correta=0,
                       explicacao="O corpo vai do preço de abertura ao de fechamento. As sombras, ou pavios, mostram até onde o preço foi, para cima e para baixo."),
    "lt_stop_2": _q(["b3_stop"], tipo="escolha", pergunta="Se você programa um stop loss, a ordem de venda é disparada quando:",
                    opcoes=["O preço atinge o nível que você definiu", "A empresa paga dividendos", "O mercado fecha", "A corretora decide sozinha"], correta=0,
                    explicacao="O stop loss limita a perda: é uma ordem programada que vende quando o preço chega ao nível escolhido."),
    "lt_risco_retorno_1": _q(["b3_risco"], tipo="escolha", pergunta="A relação risco-retorno compara:",
                             opcoes=["O quanto você aceita perder com o quanto espera ganhar", "O preço de abertura com o de fechamento",
                                     "O lucro da empresa com a dívida dela", "A taxa Selic com a inflação"], correta=0,
                             explicacao="Antes de entrar numa operação, vale saber quanto se arrisca e quanto se espera ganhar em troca."),
    "lt_risco_retorno_2": _q(["b3_risco"], tipo="escolha", pergunta="Por que definir quanto aceita perder antes de entrar numa operação?",
                             opcoes=["Para limitar o prejuízo e proteger o capital", "Para garantir o lucro", "Porque a corretora exige", "Para operar mais vezes"], correta=0,
                             explicacao="Quem decide o limite antes não precisa decidir no susto, quando o preço já está contra."),
    "lt_risco_retorno_3": _q(["b3_risco"], tipo="ordenar", pergunta="Coloque na ordem o cuidado com o risco de uma operação.",
                             itens=["Decidir quanto aceita perder", "Definir o nível do stop", "Só então fazer a entrada"],
                             explicacao="O limite de perda vem antes da entrada, e não depois de o preço já ter virado."),
    "lk_riscos_1": _q(["cvm_cripto"], tipo="escolha", pergunta="Qual é um risco apontado pela CVM para quem investe em criptoativos?",
                      opcoes=["Alta volatilidade, com possível perda parcial ou total do valor investido", "Garantia de retorno", "Proteção do FGC", "Rendimento fixo todo mês"], correta=0,
                      explicacao="Os preços variam muito e não há garantia: é possível perder parte ou todo o dinheiro investido."),
    "le_separar_3": _q(["sebrae_mei"], tipo="escolha", pergunta="Qual orientação do Sebrae ajuda a separar o dinheiro da empresa do seu?",
                       opcoes=["Ter contas bancárias distintas e definir um pró-labore", "Usar a conta pessoal para tudo", "Retirar todo o caixa no fim do mês", "Misturar tudo para simplificar"], correta=0,
                       explicacao="O pró-labore é a retirada do dono, fixa e combinada, e não se confunde com o lucro. Contas separadas evitam a mistura."),
    "le_preco_2": _q(["sebrae_preco"], tipo="escolha", pergunta="O preço de venda precisa cobrir:",
                     opcoes=["Todos os custos, fixos e variáveis, e ainda o lucro desejado", "Só o custo da matéria-prima", "Só os custos fixos", "Só o preço do concorrente"], correta=0,
                     explicacao="Um preço que não cobre todos os custos e a margem de lucro faz o negócio perder dinheiro, mesmo vendendo bem."),
    "le_alugar_1": _q(["b3_aluguel"], tipo="escolha", pergunta="Quem prefere alugar em vez de financiar um imóvel pode:",
                      opcoes=["Investir a diferença das parcelas para comprar à vista no futuro", "Perder o direito de morar", "Pagar sempre menos do que o financiamento", "Nunca mais comprar um imóvel"], correta=0,
                      explicacao="Alugar e investir a diferença é um caminho possível. A escolha depende do momento de vida, do orçamento e do objetivo."),
    "le_independencia_1": _q(["b3_liberdade"], tipo="escolha", pergunta="Ter independência financeira significa ter recursos suficientes para:",
                             opcoes=["Sustentar as necessidades básicas sem depender de terceiros", "Nunca mais precisar gastar", "Viver apenas do salário", "Pagar todas as dívidas do país"], correta=0,
                             explicacao="É poder cobrir o essencial com o que o seu patrimônio rende, sem depender de outras pessoas."),
    "le_casal_1": _q(["capes_cartilha"], tipo="escolha", pergunta="Em família ou em casal, acompanhar os gastos juntos ajuda a:",
                     opcoes=["Fazer escolhas mais equilibradas e evitar dificuldades financeiras", "Gastar mais sem perceber", "Esconder as dívidas", "Dispensar qualquer planejamento"], correta=0,
                     explicacao="Anotar e acompanhar os gastos de todos deixa claro para onde o dinheiro vai e facilita decidir em conjunto."),
}

# Só o texto muda: o número era enfeite do exemplo e nenhum fato novo entra. Campos trocados: os listados.
AJUSTES = {
    "l_div_2": dict(opcoes=["quanto foi pago nos últimos doze meses em relação ao preço atual", "quanto será pago no próximo ano", "o lucro total da empresa", "a dívida da empresa"]),
    "lf_gastar_menos_3": dict(opcoes=["Comprar logo antes que acabe a promoção", "Esperar um dia antes de uma compra não planejada", "Parcelar para caber no mês", "Usar o cartão de outra pessoa"]),
    "lc_escolher_2": dict(pergunta="Caso: você gasta pouco no cartão e não viaja. Qual tende a ser melhor?"),
    "lc_anuidade_3": dict(pergunta="Caso: um cartão cobra anuidade para dar acesso à sala VIP, e você viaja pouco. O que fazer?",
                          opcoes=["Assinar sem pensar", "Comparar o valor que você usaria com o valor da anuidade", "Viajar mais só para usar", "Ignorar a anuidade"]),
    "li_rebalancear_1": dict(pergunta="Caso: o plano tinha mais renda fixa do que ações, mas as ações subiram e passaram do peso planejado. Rebalancear é:",
                             opcoes=["Comprar mais ações", "Voltar as ações para perto do peso planejado", "Vender toda a renda fixa", "Não fazer nada nunca"]),
    "li_rebalancear_3": dict(pares=[("Por data", "A cada seis meses"), ("Por desvio", "Quando o peso se afastar do alvo além de uma margem combinada")]),
    "li_objetivos_1": dict(pares=[("Reserva de emergência", "Segurança e saque rápido"), ("Aposentadoria distante", "Pode ter mais risco em busca de retorno"),
                                  ("Viagem em poucos meses", "Algo seguro com vencimento curto")]),
    "lt_tendencia_2": dict(pergunta="Caso: os fundos e os topos estão cada vez mais altos. Qual é a tendência?"),
    "lt_tendencia_3": dict(pergunta="Um ativo pode estar em alta no gráfico diário e em baixa no de poucos minutos."),
    "lt_suporte_3": dict(pergunta="Caso: o preço bateu várias vezes no mesmo nível e voltou a subir. O que esse nível virou?"),
    "lt_risco_retorno_4": dict(pergunta="Quando o ganho esperado é o dobro da perda aceita, é possível ter resultado positivo acertando menos da metade das vezes.",
                               explicacao="Ganhar o dobro quando acerta e perder o valor simples quando erra permite errar mais do que acertar, antes de custos."),
    "lk_analise_3": dict(pergunta="Caso: quase todas as moedas estão com os criadores do token. Qual é o risco?"),
    "le_caixa_3": dict(pergunta="Caso: você vendeu parcelado no cartão e o fornecedor vence esta semana. Qual é o risco?"),
}

# Perguntas de conta que continuam como estão por falta de fonte confiável (sem fonte, a pergunta nova não entra).
PENDENTES = {
    "le_renda_variavel_1": "média de rendas variáveis — não achei fonte institucional para a pergunta de ideia",
    "le_filhos_1": "juntar um valor por mês para os filhos — a ideia de Tesouro Educa+ já está na pergunta 3 da lição",
}
