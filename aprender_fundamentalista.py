"""Aprender · trilha ANÁLISE FUNDAMENTALISTA (área Investimentos) — SÓ DADOS. Formato em jornada_conteudo.py; aulas como em edu_conteudo.py.

Lições novas da trilha `u_analise`. As antigas (indicadores, dividendos, valuation e "como analisar uma empresa") continuam nela, com o mesmo id e o
mesmo progresso. É ensino: exemplos hipotéticos, sem conta nas perguntas, sem empresa real e sem dizer o que comprar.
Fontes conferidas por pesquisa na web em 2026-12-23 (sem revisão de especialista)."""
from __future__ import annotations

V = "2026-12-23"
UNIDADE = "u_analise"
UNIDADES: list[dict] = []            # a trilha já existe em jornada_conteudo.py

_B = "https://borainvestir.b3.com.br"
FONTES_NOVAS = {
    "b3_fundamentalista": ("B3 (Bora Investir) — Glossário: análise fundamentalista", _B + "/glossario/analise-fundamentalista/"),
    "b3_stock_picking": ("B3 (Bora Investir) — 4 passos para escolher ações", _B + "/objetivos-financeiros/investir-melhor/stock-picking-4-passos-para-escolher-acoes/"),
    "b3_balanco": ("B3 (Bora Investir) — Balanço de empresa: como analisar", _B + "/noticias/empresas/balanco-de-empresa-como-analisar-para-investir-melhor/"),
    "bb_balanco": ("Investalk (Banco do Brasil) — Como interpretar o balanço de uma empresa",
                   "https://investalk.bb.com.br/noticias/quero-aprender/como-interpretar-o-balanco-de-uma-empresa-para-tomar-melhores-decisoes-de-investimento"),
    "bb_alavancagem": ("Investalk (Banco do Brasil) — O que significa a alavancagem",
                       "https://investalk.bb.com.br/noticias/quero-aprender/o-x-da-questao-da-alavancagem-o-que-significa-esse-indicador-e-por-que-mexe-com-as-acoes"),
    "b3_ebitda": ("B3 (Bora Investir) — Glossário: EBITDA", _B + "/glossario/ebitda/"),
    "b3_6_indicadores": ("B3 (Bora Investir) — 6 indicadores para comparar ações do mesmo setor",
                         _B + "/tipos-de-investimentos/renda-variavel/acoes/6-indicadores-para-comparar-acoes-de-empresas-do-mesmo-setor/"),
    "b3_roe": ("B3 (Bora Investir) — Glossário: ROE", _B + "/glossario/roe/"),
}

NIVEIS = {"lfu_intro": "iniciante", "lfu_negocio": "iniciante", "lfu_lucro": "iniciante",
          "lfu_divida": "intermediario", "lfu_multiplos": "intermediario", "lfu_roe": "intermediario"}

_A = dict(assunto="fundamentalista", relacionadas=["fa_1"])
AULAS = [
    dict(_A, id="afu_intro", dificuldade="iniciante", fontes=["b3_fundamentalista"], titulo="O que é análise fundamentalista", min=4,
         iniciante="Comprar uma ação é virar dono de um pedacinho de uma empresa. A **análise fundamentalista** estuda essa empresa para estimar **quanto ela vale** "
                   "e comparar com o preço da ação.\n\n"
                   "**Ela olha três camadas:** a **economia** (juros, inflação), o **setor** (energia, bancos, varejo) e a **própria empresa** (lucro, dívida, caixa).\n\n"
                   "**Diferença para a análise gráfica:** o gráfico mostra o que o preço está fazendo e combina com prazos curtos, como nas batalhas do jogo. Os fundamentos "
                   "mostram como vai o negócio e combinam com prazos longos, de quem investe por anos.\n\n"
                   "**Na prática:** nenhuma das duas adivinha o futuro. Elas ajudam a decidir com motivo, e não por palpite.",
         intermediario="O valor estimado depende de suposições sobre crescimento, juros e lucro futuro, então duas pessoas podem chegar a valores diferentes para a "
                       "mesma empresa. A matéria-prima são as demonstrações financeiras: o **balanço patrimonial**, a **DRE** (resultado) e a **demonstração do fluxo de caixa**. "
                       "As companhias abertas publicam esses documentos na CVM e na página de relações com investidores."),
    dict(_A, id="afu_negocio", dificuldade="iniciante", fontes=["b3_stock_picking"], titulo="Como a empresa ganha dinheiro", min=4,
         iniciante="Antes de qualquer número, responda: **de onde vem o dinheiro desta empresa?** O que ela vende, para quem, e por que o cliente escolhe ela e não a concorrente.\n\n"
                   "**Exemplo (hipotético):** uma padaria vende pão todo dia para muitos vizinhos. Uma fábrica de vagões vende pouco, para poucos clientes, em contratos grandes. "
                   "As duas podem ser boas, mas o risco é diferente.\n\n"
                   "**O que observar:** a **concorrência**, a **gestão** (quem comanda e o que já entregou) e do que o negócio **depende**: um cliente só, o dólar, o preço de uma matéria-prima, uma lei.\n\n"
                   "**Na prática:** se você não consegue explicar em uma frase como a empresa ganha dinheiro, ainda falta estudar.",
         intermediario="Procure a **vantagem competitiva**: marca forte, custo menor, rede de distribuição, contratos longos ou tecnologia. É ela que ajuda a manter o lucro "
                       "quando aparecem rivais. Empresas que dependem de um único cliente ou de uma única receita sofrem mais quando algo muda. Compare sempre com as concorrentes do mesmo setor."),
    dict(_A, id="afu_lucro", dificuldade="iniciante", fontes=["b3_balanco", "bb_balanco"], titulo="Receita, lucro e margem", min=5,
         iniciante="A demonstração de resultado (**DRE**) conta a história do dinheiro em etapas.\n\n"
                   "**Receita:** tudo o que a empresa vendeu no período.\n\n"
                   "**Custos e despesas:** o que ela gastou para produzir, vender e funcionar.\n\n"
                   "**Lucro líquido:** o que sobra depois de pagar tudo, inclusive juros e impostos. Se for negativo, é **prejuízo**.\n\n"
                   "**Margem líquida:** quanto sobra de lucro em cada real vendido.\n\n"
                   "**Exemplo (hipotético):** a empresa vendeu R$ 100 mil e sobraram R$ 10 mil. A margem líquida é de 10%.\n\n"
                   "**Na prática:** vender muito não é o mesmo que lucrar muito. Olhe vários anos, porque um ano só pode enganar.",
         intermediario="Compare a margem com a de empresas do **mesmo setor**: um supermercado vive de margem pequena e muito volume, enquanto uma empresa de software pode ter "
                       "margem bem maior. Veja também se o lucro é **recorrente**: a venda de um prédio aumenta o lucro uma vez só e não se repete no ano seguinte. Receita subindo com margem caindo pede atenção: a empresa pode estar dando desconto para vender."),
    dict(_A, id="afu_divida", dificuldade="intermediario", fontes=["bb_alavancagem", "b3_ebitda"], titulo="Dívida e caixa", min=5,
         iniciante="Dívida não é sempre ruim: muitas empresas pegam dinheiro emprestado para crescer. O problema é quando ela fica **grande demais para o que a empresa gera**.\n\n"
                   "**Dívida líquida:** a dívida menos o dinheiro que a empresa já tem guardado.\n\n"
                   "**Alavancagem:** compara a dívida líquida com o que a operação gera em um ano. Dá uma ideia de quantos anos ela levaria para pagar tudo.\n\n"
                   "**Lucro não é caixa:** a empresa pode vender a prazo e registrar lucro hoje, mas só receber meses depois. As contas são pagas com o dinheiro do **caixa**.\n\n"
                   "**Na prática:** com juros altos, empresas muito endividadas sofrem mais, porque a dívida fica mais cara.",
         intermediario="A medida mais usada é **dívida líquida ÷ EBITDA** de 12 meses. O EBITDA é o resultado antes de juros, impostos, depreciação e amortização. Ele não desconta "
                       "os juros nem os investimentos em máquinas, então uma empresa pode ter EBITDA positivo e mesmo assim dar prejuízo. O nível aceitável varia por setor: compare com as "
                       "concorrentes e com o histórico. Em bancos essa conta não serve, porque emprestar dinheiro é o próprio negócio."),
    dict(_A, id="afu_multiplos", dificuldade="intermediario", assunto="indicadores", fontes=["b3_pl", "b3_6_indicadores"], titulo="P/L e P/VP", min=5,
         iniciante="Dizer que uma ação custa R$ 10 não diz se ela está cara. É preciso comparar o preço com **o que a empresa entrega**.\n\n"
                   "**P/L (preço ÷ lucro por ação):** quanto se paga por cada real de lucro anual.\n\n"
                   "**P/VP (preço ÷ valor patrimonial por ação):** quanto se paga por cada real de patrimônio, que é tudo o que a empresa tem menos o que ela deve.\n\n"
                   "**Exemplo (hipotético):** uma ação de R$ 20 com lucro de R$ 2 por ação tem P/L de 10.\n\n"
                   "**Na prática:** número baixo não quer dizer barato. O mercado pode estar esperando que o lucro caia. Compare com o passado da empresa e com as concorrentes.",
         intermediario="O P/L engana em empresas **cíclicas**, como as de commodities: ele costuma parecer baixo no pico, quando o lucro está inflado. Com **prejuízo**, o P/L fica negativo "
                       "e perde o sentido de comparação. O P/VP é mais usado em bancos, seguradoras e empresas com muitos bens físicos, e diz pouco quando o valor está em marca ou tecnologia."),
    dict(_A, id="afu_roe", dificuldade="intermediario", assunto="indicadores", fontes=["b3_roe", "b3_balanco"], titulo="ROE: o retorno da empresa", min=4,
         iniciante="O **ROE** (retorno sobre o patrimônio líquido) mostra quanto lucro a empresa gera com o **dinheiro dos donos**. A conta é lucro líquido ÷ patrimônio líquido.\n\n"
                   "**Exemplo (hipotético):** duas lanchonetes lucram R$ 20 mil por ano. Uma precisou de R$ 100 mil dos sócios e a outra, de R$ 200 mil. A primeira tem ROE maior: "
                   "fez o mesmo lucro com menos dinheiro.\n\n"
                   "**Cuidado:** um ROE muito alto pode vir de **dívida**. Quando o patrimônio é pequeno, qualquer lucro parece enorme.\n\n"
                   "**Na prática:** prefira olhar o ROE de vários anos, junto com a dívida, e comparar com empresas do mesmo setor.",
         intermediario="O ROE pode ser aberto em três partes: **margem** (quanto sobra por venda), **giro** (quanto se vende com os bens que se tem) e **alavancagem** (quanto de dívida se usa). "
                       "Duas empresas com o mesmo ROE podem ter qualidades diferentes se uma chegou lá pela margem e a outra pela dívida. Compare também com a taxa básica de juros: "
                       "um retorno abaixo dela, por muito tempo, é motivo de investigar."),
]


def _q(fonte, **kw):
    return dict(kw, fonte=[fonte] if isinstance(fonte, str) else list(fonte), validado=V)


LICOES = [
    dict(id="lfu_intro", unidade=UNIDADE, titulo="O que é análise fundamentalista", icone="🏢", icone_svg="predio", aula="afu_intro", exercicios=[
        _q("b3_fundamentalista", tipo="escolha", pergunta="A análise fundamentalista estuda uma empresa para...",
           opcoes=["adivinhar o preço de amanhã", "estimar quanto ela vale e comparar com o preço da ação", "copiar a carteira de um famoso", "escolher a ação mais barata em reais"], correta=1,
           explicacao="Ela estima o valor da empresa pelos fundamentos e compara com o preço que o mercado está pagando."),
        _q("b3_fundamentalista", tipo="multipla", pergunta="Quais camadas ela costuma observar?",
           opcoes=["A economia do país", "O setor em que a empresa atua", "O signo do dono da empresa", "Os números da própria empresa"], correta=[0, 1, 3],
           explicacao="Vai do geral ao particular: economia, setor e empresa."),
        _q(["b3_fundamentalista", "b3_analise_tecnica"], tipo="pares", pergunta="Ligue cada análise ao que ela observa.",
           pares=[("Análise fundamentalista", "Lucro, dívida e setor da empresa"), ("Análise gráfica", "Preço e volume no gráfico")],
           explicacao="Uma olha o negócio; a outra, o comportamento do preço. Dá para estudar as duas."),
        _q("b3_fundamentalista", tipo="completar", pergunta="O documento que mostra se a empresa teve lucro ou prejuízo no período é a ___.",
           opcoes=["ata da reunião", "nota de corretagem", "DRE", "carteira"], correta=2,
           explicacao="DRE é a Demonstração do Resultado do Exercício."),
        _q("b3_valuation", tipo="vf", pergunta="Duas pessoas que estudam a mesma empresa sempre chegam ao mesmo valor.", correta=False,
           explicacao="O valor estimado depende de suposições sobre o futuro, e cada pessoa pode supor coisas diferentes."),
    ]),
    dict(id="lfu_negocio", unidade=UNIDADE, titulo="Como a empresa ganha dinheiro", icone="🏭", icone_svg="alvo", aula="afu_negocio", exercicios=[
        _q("b3_stock_picking", tipo="escolha", pergunta="Qual é uma boa primeira pergunta sobre uma empresa?",
           opcoes=["A ação subiu ontem?", "O logotipo é bonito?", "O que ela vende e para quem?", "Ela aparece nas redes sociais?"], correta=2,
           explicacao="Entender o negócio vem antes dos números: é dele que o lucro vem."),
        _q("b3_stock_picking", tipo="multipla", pergunta="O que faz parte dos fundamentos de uma empresa?",
           opcoes=["O modelo de negócio", "A concorrência", "A equipe que comanda", "A cor do aplicativo da corretora"], correta=[0, 1, 2],
           explicacao="Negócio, concorrência e gestão mostram se o lucro de hoje tem chance de continuar."),
        _q("b3_stock_picking", tipo="vf", pergunta="Uma empresa que depende de um único cliente corre mais risco se ele for embora.", correta=True,
           explicacao="Quando a receita vem de um lugar só, qualquer mudança ali atinge a empresa inteira."),
        _q("b3_stock_picking", tipo="completar", pergunta="Para saber se uma empresa vai bem, compare com outras do mesmo ___.",
           opcoes=["prédio", "setor", "tamanho de logotipo", "dia da semana"], correta=1,
           explicacao="Empresas do mesmo setor enfrentam condições parecidas, então a comparação é mais justa."),
        _q("b3_stock_picking", tipo="escolha", pergunta="O que ajuda uma empresa a manter o lucro quando aparecem rivais?",
           opcoes=["Trocar de nome todo ano", "Ter a ação mais barata em reais", "Aparecer mais no noticiário", "Uma vantagem difícil de copiar, como custo menor ou marca forte"], correta=3,
           explicacao="É a chamada vantagem competitiva: algo que a concorrente não consegue repetir com facilidade."),
    ]),
    dict(id="lfu_lucro", unidade=UNIDADE, titulo="Receita, lucro e margem", icone="🧾", icone_svg="grafico", aula="afu_lucro", exercicios=[
        _q(["b3_balanco", "bb_balanco"], tipo="ordenar", pergunta="Coloque em ordem o caminho do dinheiro na DRE.",
           itens=["Receita das vendas", "Menos custos e despesas", "Menos juros e impostos", "Lucro líquido"],
           explicacao="A DRE começa no que foi vendido e vai descontando tudo até sobrar o lucro líquido."),
        _q(["b3_balanco", "bb_balanco"], tipo="escolha", pergunta="O lucro líquido é...",
           opcoes=["o que sobra depois de pagar tudo", "tudo o que a empresa vendeu", "o dinheiro guardado no banco", "o valor da empresa na bolsa"], correta=0,
           explicacao="Ele vem depois de custos, despesas, juros e impostos."),
        _q("b3_fundamentalista", tipo="completar", pergunta="A margem líquida mostra quanto sobra de ___ em cada real vendido.",
           opcoes=["dívida", "imposto", "estoque", "lucro"], correta=3,
           explicacao="É o lucro líquido comparado com a receita líquida."),
        _q(["b3_balanco", "bb_balanco"], tipo="vf", pergunta="Vender mais garante lucro maior.", correta=False,
           explicacao="Se os custos crescerem mais que as vendas, o lucro cai mesmo com a receita subindo."),
        _q("bb_balanco", tipo="escolha", pergunta="Por que olhar vários períodos, e não um só?",
           opcoes=["Porque a lei obriga", "Porque o primeiro ano não vale", "Porque um período isolado pode ter um ganho ou uma perda que não se repete", "Porque a receita nunca muda"], correta=2,
           explicacao="A evolução ao longo do tempo mostra se o resultado é constante ou foi um evento único."),
    ]),
    dict(id="lfu_divida", unidade=UNIDADE, titulo="Dívida e caixa", icone="🏦", icone_svg="cofre", aula="afu_divida", exercicios=[
        _q("bb_alavancagem", tipo="escolha", pergunta="Quando a dívida de uma empresa vira um problema?",
           opcoes=["Sempre que ela existe", "Quando fica grande demais para o que a empresa gera", "Só quando a ação cai", "Nunca: dívida é sempre boa"], correta=1,
           explicacao="Dívida pode financiar crescimento. O risco aparece quando a operação não gera o bastante para pagá-la."),
        _q("bb_alavancagem", tipo="completar", pergunta="A dívida menos o dinheiro que a empresa tem guardado chama-se dívida ___.",
           opcoes=["líquida", "bruta", "antiga", "secreta"], correta=0,
           explicacao="Ela mostra o que faltaria pagar se a empresa usasse todo o caixa que tem."),
        _q("bb_alavancagem", tipo="escolha", pergunta="A relação entre dívida líquida e EBITDA dá uma ideia de...",
           opcoes=["quantos funcionários a empresa tem", "quanto ela paga de dividendos", "quando a ação vai subir", "quantos anos de geração ela precisaria para pagar a dívida"], correta=3,
           explicacao="Por isso, no geral, quanto menor o número, mais folga a empresa tem. O nível normal muda de setor para setor."),
        _q("b3_ebitda", tipo="vf", pergunta="Uma empresa pode ter EBITDA positivo e, mesmo assim, dar prejuízo.", correta=True,
           explicacao="O EBITDA não desconta os juros. Com dívida cara, eles podem consumir todo o resultado."),
        _q("b3_ebitda", tipo="escolha", pergunta="Para não se enganar com o EBITDA, o melhor é...",
           opcoes=["olhar só ele, porque resume tudo", "ignorar as dívidas", "ver junto a dívida, o caixa e o retorno da empresa", "comparar com o preço do dólar"], correta=2,
           explicacao="Ele não mostra juros nem investimentos em máquinas. Outros números completam a história."),
    ]),
    dict(id="lfu_multiplos", unidade=UNIDADE, titulo="P/L e P/VP", icone="🔎", icone_svg="balanca", aula="afu_multiplos", exercicios=[
        _q(["b3_pl", "b3_6_indicadores"], tipo="pares", pergunta="Ligue cada indicador ao que ele compara com o preço da ação.",
           pares=[("P/L", "O lucro por ação"), ("P/VP", "O patrimônio por ação")],
           explicacao="O P é sempre o preço. O que muda é a comparação: com o lucro ou com o patrimônio."),
        _q(["b3_pl", "b3_acao_barata"], tipo="vf", pergunta="P/L baixo quer dizer que a ação está barata.", correta=False,
           explicacao="O mercado pode estar esperando que o lucro caia. Número baixo é motivo para investigar, não para comprar."),
        _q(["b3_pl", "b3_acao_barata"], tipo="escolha", pergunta="Qual é a comparação mais útil para o P/L de uma empresa?",
           opcoes=["Com o de uma empresa de qualquer setor", "Com o preço do dólar", "Com o histórico dela e o das concorrentes", "Com o número de seguidores dela"], correta=2,
           explicacao="O passado da própria empresa e as empresas parecidas dão o contexto que falta ao número."),
        _q("b3_6_indicadores", tipo="completar", pergunta="O patrimônio de uma empresa é tudo o que ela tem menos o que ela ___.",
           opcoes=["vende", "deve", "anuncia", "contrata"], correta=1,
           explicacao="Bens e direitos menos as dívidas. É a base do P/VP."),
        _q("b3_acao_barata", tipo="vf", pergunta="Uma ação que caiu muito fica barata automaticamente.", correta=False,
           explicacao="Se o lucro e o caixa pioraram junto, o preço menor pode estar certo."),
    ]),
    dict(id="lfu_roe", unidade=UNIDADE, titulo="ROE: o retorno da empresa", icone="⚙️", icone_svg="alvo", aula="afu_roe", exercicios=[
        _q("b3_roe", tipo="escolha", pergunta="O ROE mostra...",
           opcoes=["o preço justo da ação", "quanto a ação subiu no ano", "quanto a empresa deve", "quanto lucro a empresa gera com o dinheiro dos donos"], correta=3,
           explicacao="É o lucro líquido comparado com o patrimônio líquido."),
        _q("b3_roe", tipo="escolha", pergunta="Duas empresas têm o mesmo lucro. Uma usou menos dinheiro dos sócios. O que se pode dizer?",
           opcoes=["Ela tem ROE maior", "Ela tem ROE menor", "As duas têm o mesmo ROE", "Não existe ROE nesse caso"], correta=0,
           explicacao="O mesmo lucro com menos patrimônio significa um retorno maior."),
        _q("b3_balanco", tipo="vf", pergunta="Um ROE muito alto pode ser efeito de muita dívida.", correta=True,
           explicacao="Com patrimônio pequeno e muita dívida, o ROE sobe sem que o negócio seja melhor. Olhe os dois juntos."),
        _q(["b3_roe", "b3_6_indicadores"], tipo="completar", pergunta="O jeito mais justo de comparar o ROE é entre empresas do mesmo ___.",
           opcoes=["estado", "ano de fundação", "setor", "nome"], correta=2,
           explicacao="Cada setor precisa de um tanto diferente de capital, então o ROE normal muda de um para outro."),
        _q("b3_roe", tipo="completar", pergunta="O ROE compara o lucro líquido com o ___ líquido.",
           opcoes=["preço", "patrimônio", "salário", "estoque"], correta=1,
           explicacao="Patrimônio líquido é a parte da empresa que pertence aos donos: o que ela tem menos o que ela deve."),
    ]),
]
