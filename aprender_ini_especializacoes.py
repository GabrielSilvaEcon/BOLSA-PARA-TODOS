"""Aprender para iniciantes · ESPECIALIZAÇÕES ("Comece por aqui": negócio próprio e aposentadoria) — SÓ DADOS (mesmas regras de
aprender_iniciante.py: um assunto por lição, sem conta, fonte e data em cada pergunta; nada de valor, limite, prazo ou alíquota
apresentado como permanente — esses números mudam todo ano e ficam de fora)."""
from __future__ import annotations

V = "2026-12-06"

FONTES = {
    "gov_mei_registro": ("gov.br — Registro como Microempreendedor Individual (MEI)",
                         "https://www.gov.br/pt-br/servicos/realizar-registro-como-microempreendedor-individual-mei"),
    "gov_mei_faq": ("gov.br/empreendedor — Perguntas frequentes (Portal do Empreendedor)", "https://www.gov.br/empreendedor/perguntas-frequentes"),
    "sebrae_deveres_mei": ("Sebrae — Conheça os deveres e obrigações do MEI",
                           "https://sebrae.com.br/Sebrae/Portal%20Sebrae/UFs/PE/Anexos/Conhe%C3%A7a%20os%20deveres%20e%20obriga%C3%A7%C3%B5es%20do%20MEI.pdf"),
    "sebrae_gestao_mei": ("Sebrae — Guia de gestão financeira para MEI",
                          "https://sebrae.com.br/Sebrae/Portal%20Sebrae/Arquivos/ebook_sebrae_guia-de-gestao-financeira-para-mei.pdf"),
    "sebrae_separar": ("Sebrae PR — Como separar finanças pessoais e empresariais",
                       "https://sebraepr.com.br/comunidade/artigo/educacao-financeira-como-separar-financas-pessoais-e-empresariais"),
    "sebrae_preco": ("Sebrae — Saiba como fazer seu preço de venda",
                     "https://sebrae.com.br/Sebrae/Portal%20Sebrae/Arquivos/ebook_sebrae_saiba_como_fazer_seu_preco_de_venda.pdf"),
    "sebrae_margem": ("Sebrae PR — Precificação, margem de lucro e ponto de equilíbrio",
                      "https://sebraepr.com.br/comunidade/artigo/precificacao%2C-margem-de-lucro-e-ponto-de-equilibrio-voce-domina-esses-conceitos"),
    "gov_meu_inss": ("gov.br — Meu INSS", "https://www.gov.br/pt-br/temas/meu-inss"),
    "gov_cnis": ("gov.br — Emitir extrato de contribuição (CNIS)", "https://www.gov.br/pt-br/servicos/emitir-extrato-de-contribuicao-cnis"),
    "susep_prev": ("SUSEP (gov.br) — Previdência complementar aberta",
                   "https://www.gov.br/susep/pt-br/planos-e-produtos/previdencia-complementar-aberta"),
}

TRILHAS = {
    "ub_mei": ["lb_mei_o_que_e", "lb_mei_das", "lb_mei_separar", "lb_mei_preco"],
    "ub_apos": ["lb_apos_inss", "lb_apos_cnis", "lb_apos_mei", "lb_apos_privada"],
}
NOVAS = TRILHAS["ub_mei"] + TRILHAS["ub_apos"]


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

AULAS = [
    dict(_A, id="ab_e_mei", titulo="O que é ser MEI", min=4, fontes=["gov_mei_registro", "gov_mei_faq"],
         iniciante="**MEI** é a sigla de **Microempreendedor Individual**: a forma de a pessoa que trabalha por conta própria se **formalizar** "
                   "com um CNPJ, de um jeito simples.\n\n"
                   "**O que muda ao se formalizar:**\n"
                   "- Você passa a ter um **CNPJ**, o número de registro do negócio.\n"
                   "- Pode **emitir nota fiscal**, o que abre portas para vender a empresas e ao governo.\n"
                   "- Passa a contribuir para a **Previdência Social** e ganha acesso a alguns benefícios.\n"
                   "- Tem um jeito simples de pagar impostos, com **um valor mensal único**.\n\n"
                   "**Como se formaliza:** o registro é feito pela internet, no **Portal do Empreendedor**, do governo federal, com a sua conta gov.br. "
                   "O registro pelo portal **não é cobrado**: desconfie de sites que cobram para fazer isso por você.\n\n"
                   "**Atenção:** o MEI tem **regras e limites**, como um teto de faturamento por ano e uma lista de atividades permitidas. Esses "
                   "valores e regras mudam, então confira no site oficial antes de se formalizar.\n\n"
                   "**Exemplo do dia a dia:** Rosa faz bolos e vende para vizinhos. Ao se formalizar como MEI, passa a ter CNPJ, pode emitir nota "
                   "para uma cafeteria que quer comprar dela e passa a contribuir para a Previdência.\n\n"
                   "**Em uma frase:** ser MEI é formalizar o pequeno negócio, de forma simples e gratuita no registro, com regras e limites próprios."),
    dict(_A, id="ab_e_mei_das", titulo="O pagamento mensal e as obrigações do MEI", min=4, fontes=["sebrae_deveres_mei", "gov_mei_faq"],
         iniciante="Quem é MEI não paga vários impostos diferentes: paga **uma guia única por mês**, chamada **DAS**. Ela reúne os valores devidos "
                   "pelo MEI, entre eles a **contribuição para a Previdência Social**.\n\n"
                   "**O que o MEI precisa fazer:**\n"
                   "- **Pagar o DAS todos os meses**, até a data de vencimento. A guia é gerada no Portal do Empreendedor.\n"
                   "- **Fazer a declaração anual de faturamento**, a DASN-SIMEI, informando o quanto o negócio faturou no ano anterior. Há um "
                   "prazo por ano, e atrasar gera multa.\n"
                   "- **Guardar as notas** de compras e de vendas.\n\n"
                   "**Por que pagar em dia importa:** o DAS atrasado gera encargos e, se ficar sem pagar, o MEI pode perder **benefícios da "
                   "Previdência** que dependem das contribuições e acumular dívida. O valor do DAS é atualizado todos os anos.\n\n"
                   "**Exemplo do dia a dia:** Caio programou um lembrete no celular para pagar o DAS antes do vencimento e coloca a declaração anual "
                   "na agenda. Assim não perde prazo nem paga multa.\n\n"
                   "**Em uma frase:** o MEI paga uma guia mensal, declara o faturamento uma vez por ano e precisa manter essas obrigações em dia."),
    dict(_A, id="ab_e_mei_separar", titulo="Separar o dinheiro do negócio do pessoal", min=4, fontes=["sebrae_separar", "sebrae_gestao_mei"],
         iniciante="Um dos erros mais comuns de quem tem um negócio pequeno é **misturar o dinheiro da empresa com o dinheiro pessoal**. O Sebrae "
                   "recomenda separar desde o começo.\n\n"
                   "**Por que misturar atrapalha:**\n"
                   "- Você **não sabe se o negócio está dando lucro**, porque os gastos pessoais se misturam com os do negócio.\n"
                   "- Fica difícil **controlar o caixa** e planejar compras.\n"
                   "- Pode atrapalhar o enquadramento como MEI.\n\n"
                   "**Como separar:**\n"
                   "- Tenha uma **conta bancária só para o negócio**. Se não der, ao menos duas contas diferentes.\n"
                   "- Defina uma **retirada fixa**, o **pró-labore**: um valor que você tira da empresa como se fosse um salário.\n"
                   "- Não confunda **retirada** com **lucro**: o lucro é o que sobra depois de pagar todos os custos e a sua retirada.\n\n"
                   "**Exemplo do dia a dia:** Rosa recebia as encomendas no mesmo cartão em que pagava o mercado. No fim do mês, não sabia quanto "
                   "tinha ganhado. Ao abrir uma conta só para os bolos e transferir um valor combinado para si, passou a enxergar o resultado.\n\n"
                   "**Em uma frase:** conta do negócio é uma, conta pessoal é outra, e você recebe uma retirada combinada."),
    dict(_A, id="ab_e_mei_preco", titulo="Como pensar no preço do que você vende", min=4, fontes=["sebrae_preco", "sebrae_margem"],
         iniciante="Muita gente define o preço **olhando o concorrente** ou \"no chute\". O problema é que, assim, é possível vender muito e ainda "
                   "**perder dinheiro**. O Sebrae ensina a pensar primeiro nos **custos**.\n\n"
                   "**Os três ingredientes do preço:**\n"
                   "- **Custos variáveis:** mudam conforme você produz ou vende, como os ingredientes e a embalagem.\n"
                   "- **Custos fixos:** existem mesmo que você não venda nada, como aluguel, internet e a sua retirada.\n"
                   "- **Margem de lucro:** o que sobra para o negócio crescer e para o risco.\n\n"
                   "**A ideia central:** o preço precisa **cobrir todos os custos** e ainda deixar a margem desejada. Se o preço só cobre o custo "
                   "do produto, o negócio não paga as contas fixas e acaba no prejuízo.\n\n"
                   "**Cuidado:** copiar o preço de outra pessoa pode funcionar para ela e não para você, porque os custos são diferentes. "
                   "Também é preciso **revisar o preço** de vez em quando, porque os custos mudam.\n\n"
                   "**Exemplo do dia a dia:** Rosa vendia o bolo pelo mesmo preço da concorrente. Ao somar os ingredientes, o gás, a embalagem e o "
                   "seu tempo, viu que quase não sobrava lucro. Ajustou o preço e passou a ganhar de verdade.\n\n"
                   "**Em uma frase:** o preço deve cobrir os custos, fixos e variáveis, e ainda deixar uma margem de lucro."),
    dict(_A, id="ab_e_inss", titulo="O que é a Previdência Social (INSS)", min=4, fontes=["gov_meu_inss", "gov_cnis"],
         iniciante="A **Previdência Social** é o sistema público que protege quem **contribui** quando a pessoa não consegue mais trabalhar ou "
                   "precisa de apoio. Quem cuida dela é o **INSS**, o Instituto Nacional do Seguro Social.\n\n"
                   "**Como funciona:** quem trabalha **contribui** todo mês. Quando acontece um evento coberto, a pessoa pode ter direito a um "
                   "**benefício**. Alguns exemplos:\n"
                   "- **Aposentadoria**, na velhice ou por invalidez.\n"
                   "- **Auxílio por doença**, quando a pessoa fica temporariamente sem poder trabalhar.\n"
                   "- **Pensão por morte**, para a família da pessoa que contribuía.\n"
                   "- **Salário-maternidade**, para quem tem um filho.\n\n"
                   "**Quem contribui:** quem trabalha com carteira assinada tem a contribuição descontada do salário. Quem trabalha por conta própria, "
                   "inclusive o MEI, **precisa pagar a sua própria contribuição**. Sem contribuir, a pessoa pode não ter direito a esses benefícios.\n\n"
                   "As regras de cada benefício, como idade, tempo de contribuição e valor, **mudam com as leis**. Consulte o Meu INSS para saber o seu caso.\n\n"
                   "**Exemplo do dia a dia:** Ana contribui todo mês. Quando fica doente e não consegue trabalhar por um tempo, ela pede o auxílio "
                   "pelo Meu INSS, e as contribuições entram na análise.\n\n"
                   "**Em uma frase:** a Previdência protege quem contribui, e quem trabalha por conta própria precisa cuidar da própria contribuição."),
    dict(_A, id="ab_e_cnis", titulo="Seu histórico no Meu INSS", min=4, fontes=["gov_cnis", "gov_meu_inss"],
         iniciante="Se você quer saber **como está a sua situação** na Previdência, existe um jeito simples: consultar o seu **histórico de "
                   "contribuições**.\n\n"
                   "**CNIS** é o Cadastro Nacional de Informações Sociais, o sistema do INSS que guarda o seu histórico de trabalho e de contribuições. "
                   "Ele é usado para comprovar **tempo de contribuição** e outros períodos.\n\n"
                   "**Como consultar:** pelo **Meu INSS**, no aplicativo ou no site, com a sua conta **gov.br**. Lá você pode emitir o **extrato "
                   "de contribuição (CNIS)**, acompanhar pedidos e consultar benefícios. É gratuito e não precisa de intermediário.\n\n"
                   "**Por que conferir:** erros acontecem. Se faltar um período em que você contribuiu ou trabalhou, é melhor descobrir cedo e "
                   "corrigir, antes de precisar pedir um benefício.\n\n"
                   "**Cuidado com golpes:** desconfie de quem cobra para \"liberar\" ou \"destravar\" benefícios. Os serviços do Meu INSS são "
                   "gratuitos e é preciso usar apenas os canais oficiais.\n\n"
                   "**Exemplo do dia a dia:** Bruno abriu o Meu INSS e viu que um emprego antigo não aparecia no extrato. Ele guardou os documentos "
                   "e pediu a correção, evitando problemas no futuro.\n\n"
                   "**Em uma frase:** o extrato do CNIS no Meu INSS mostra o seu histórico, e vale conferi-lo antes de precisar dele."),
    dict(_A, id="ab_e_mei_inss", titulo="O MEI e a Previdência", min=4, fontes=["sebrae_deveres_mei", "gov_mei_registro"],
         iniciante="Uma das vantagens de ser MEI é que, **ao pagar o DAS em dia**, parte do valor vai para a **Previdência Social**. Isso dá ao MEI "
                   "acesso a **benefícios previdenciários**, como o auxílio por doença, a aposentadoria e a pensão para a família, dentro das "
                   "regras de cada um.\n\n"
                   "**Cada benefício tem as suas condições:** em geral há um período mínimo de contribuições, a **carência**, antes de a pessoa poder "
                   "pedir. Por isso, **começar cedo e não deixar de pagar** faz diferença.\n\n"
                   "**O que acontece se atrasar o DAS:** os meses sem pagamento **podem não contar** para a Previdência. Sem esses meses, o MEI "
                   "pode ter dificuldade para provar a contribuição e perder o direito a algum benefício.\n\n"
                   "**Mais atenção:** a contribuição do MEI foi pensada para ser **baixa**, e isso pode limitar o valor de alguns benefícios. "
                   "Quem quer uma aposentadoria maior pode pensar em complementar por conta própria. As regras mudam, então vale consultar o INSS.\n\n"
                   "**Exemplo do dia a dia:** Caio ficou meses sem pagar o DAS. Quando precisou pedir um auxílio, descobriu que esses meses não "
                   "contavam. Hoje ele paga em dia e acompanha o extrato no Meu INSS.\n\n"
                   "**Em uma frase:** o DAS em dia garante a contribuição do MEI para a Previdência, e meses sem pagar podem não contar."),
    dict(_A, id="ab_e_privada", titulo="Previdência privada", min=4, fontes=["susep_prev"],
         iniciante="Além da Previdência Social, existe a **previdência privada**, também chamada de **previdência complementar**. Ela é "
                   "**voluntária**: você entra se quiser, e **complementa** o que vem do INSS.\n\n"
                   "**Como funciona:** você contribui, em geral todo mês, para um plano oferecido por uma **seguradora** ou por uma entidade de "
                   "previdência. O dinheiro é aplicado, e mais tarde você pode receber como **renda** ou como valor de uma vez, conforme o plano.\n\n"
                   "**Os planos mais conhecidos são o PGBL e o VGBL.** As diferenças entre eles envolvem principalmente o **imposto de renda**, e as regras "
                   "de tributação e de dedução **mudam** e são complexas. Por isso, antes de contratar, é importante pedir explicação por escrito.\n\n"
                   "**O que conferir antes de contratar:**\n"
                   "- As **taxas** cobradas, porque elas reduzem o que você junta.\n"
                   "- As **regras para resgatar** o dinheiro e o que acontece se você parar de contribuir.\n"
                   "- Se a seguradora e o plano são **autorizados pela Susep**, o órgão que fiscaliza o setor.\n\n"
                   "**Não é garantia de rentabilidade:** o resultado depende do que o plano aplica, e há riscos.\n\n"
                   "**Exemplo do dia a dia:** Marcos quer guardar para o futuro e pensa em um plano. Antes de assinar, pergunta sobre as taxas, as "
                   "regras de resgate e a tributação, e confere se a empresa é autorizada pela Susep.\n\n"
                   "**Em uma frase:** previdência privada é voluntária e complementa o INSS, mas exige conferir taxas, regras e autorização."),
]

LICOES = [
    dict(id="lb_mei_o_que_e", unidade="ub_mei", titulo="O que é ser MEI", icone="🧑‍🍳", aula="ab_e_mei", exercicios=[
        _q(["gov_mei_registro"], tipo="escolha", pergunta="O que significa a sigla MEI?",
           opcoes=["Microempreendedor Individual", "Mercado Especial de Impostos", "Meio Empresarial Interno", "Moeda Eletrônica Imediata"], correta=0,
           explicacao="MEI é o Microempreendedor Individual, o jeito simples de formalizar quem trabalha por conta própria."),
        _q(["gov_mei_registro", "gov_mei_faq"], tipo="vf", pergunta="O registro como MEI pelo Portal do Empreendedor é cobrado.", correta=False,
           explicacao="O registro é gratuito. Quem cobra para fazer o cadastro por você merece desconfiança."),
        _q(["gov_mei_registro"], tipo="completar", pergunta="Ao se formalizar como MEI, a pessoa passa a ter um ___.",
           opcoes=["CNPJ", "cartão de crédito", "plano de saúde", "salário fixo"], correta=0,
           explicacao="O CNPJ é o número de registro do negócio, e permite, por exemplo, emitir nota fiscal."),
        _q(["gov_mei_registro", "gov_mei_faq"], tipo="vf", pergunta="O MEI não tem nenhuma regra nem limite: pode faturar e atuar em qualquer atividade.", correta=False,
           explicacao="Há um teto de faturamento anual e uma lista de atividades permitidas. Esses valores e regras mudam, então confira no site oficial."),
        _q(["gov_mei_registro"], tipo="escolha", pergunta="Rosa vende bolos e quer se formalizar. Onde ela faz o registro?",
           opcoes=["No Portal do Empreendedor, com a conta gov.br", "Em qualquer site que prometa fazer por ela", "Com um intermediário que cobra taxa", "Por mensagem em rede social"], correta=0,
           explicacao="O registro oficial é feito pela internet, no Portal do Empreendedor, com a conta gov.br."),
    ]),
    dict(id="lb_mei_das", unidade="ub_mei", titulo="O pagamento mensal e as obrigações", icone="🗓️", aula="ab_e_mei_das", exercicios=[
        _q(["sebrae_deveres_mei"], tipo="escolha", pergunta="O que é o DAS do MEI?",
           opcoes=["A guia única de pagamento mensal do MEI", "Uma nota fiscal obrigatória", "Um empréstimo para o negócio", "O nome da conta do MEI"], correta=0,
           explicacao="O DAS reúne os valores mensais devidos pelo MEI, incluindo a contribuição para a Previdência."),
        _q(["sebrae_deveres_mei", "gov_mei_faq"], tipo="vf", pergunta="O MEI precisa fazer uma declaração anual de faturamento.", correta=True,
           explicacao="É a DASN-SIMEI, feita uma vez por ano. Atrasar gera multa."),
        _q(["sebrae_deveres_mei"], tipo="completar", pergunta="O DAS deve ser pago todo ___, até a data de vencimento.",
           opcoes=["mês", "ano", "dia", "século"], correta=0,
           explicacao="É um pagamento mensal. Atrasar gera encargos e pode prejudicar os benefícios."),
        _q(["sebrae_deveres_mei"], tipo="vf", pergunta="Deixar de pagar o DAS não traz consequência nenhuma.", correta=False,
           explicacao="Atrasar gera encargos, pode acumular dívida e prejudicar o acesso a benefícios da Previdência."),
        _q(["sebrae_deveres_mei", "gov_mei_faq"], tipo="pares", pergunta="Ligue cada obrigação do MEI ao seu momento.",
           pares=[("Pagar o DAS", "Todo mês"), ("Declaração anual de faturamento", "Uma vez por ano"), ("Guardar as notas de compras e vendas", "Sempre, para comprovar o negócio")],
           explicacao="Anotar esses momentos em uma agenda evita multas e esquecimentos."),
    ]),
    dict(id="lb_mei_separar", unidade="ub_mei", titulo="Separar o negócio do pessoal", icone="🗂️", aula="ab_e_mei_separar", exercicios=[
        _q(["sebrae_separar", "sebrae_gestao_mei"], tipo="escolha", pergunta="Qual é o principal problema de misturar o dinheiro do negócio com o pessoal?",
           opcoes=["Não dá para saber se o negócio realmente dá lucro", "O banco cobra uma taxa extra", "O negócio paga menos imposto", "O CNPJ é cancelado na hora"], correta=0,
           explicacao="Com tudo misturado, os gastos pessoais escondem o resultado do negócio, e o caixa fica difícil de controlar."),
        _q(["sebrae_separar"], tipo="completar", pergunta="O valor fixo que o dono tira da empresa como se fosse um salário é o ___.",
           opcoes=["pró-labore", "dividendo", "imposto", "empréstimo"], correta=0,
           explicacao="O pró-labore é a retirada combinada do dono. Ele não se confunde com o lucro."),
        _q(["sebrae_separar"], tipo="vf", pergunta="Ter uma conta bancária só para o negócio ajuda a controlar o caixa.", correta=True,
           explicacao="Uma conta exclusiva mostra o que entra e sai do negócio. Se não for possível, o Sebrae sugere ao menos duas contas distintas."),
        _q(["sebrae_separar", "sebrae_gestao_mei"], tipo="vf", pergunta="Lucro e retirada do dono são a mesma coisa.", correta=False,
           explicacao="A retirada é o que o dono combina de tirar. O lucro é o que sobra depois de pagar todos os custos e a retirada."),
        _q(["sebrae_separar"], tipo="escolha", pergunta="Rosa recebia as encomendas no mesmo cartão em que pagava o mercado e não sabia quanto ganhava. O que ajudaria?",
           opcoes=["Abrir uma conta só para o negócio e fazer uma retirada combinada", "Parar de anotar", "Gastar tudo do negócio no pessoal", "Fechar o negócio"], correta=0,
           explicacao="Separar as contas e combinar uma retirada deixa claro o resultado do negócio."),
    ]),
    dict(id="lb_mei_preco", unidade="ub_mei", titulo="Como pensar no preço", icone="🏷️", aula="ab_e_mei_preco", exercicios=[
        _q(["sebrae_preco", "sebrae_margem"], tipo="escolha", pergunta="Por onde começar para definir o preço de um produto?",
           opcoes=["Pelos custos do negócio e pela margem de lucro desejada", "Pelo preço mais baixo do concorrente", "Por um palpite", "Pelo preço que o amigo pagaria"], correta=0,
           explicacao="O preço deve cobrir os custos e deixar uma margem. Olhar o concorrente ajuda, mas só depois de conhecer os seus custos."),
        _q(["sebrae_preco"], tipo="pares", pergunta="Ligue cada tipo de custo ao seu exemplo.",
           pares=[("Custo variável", "Ingredientes e embalagem, que mudam conforme as vendas"), ("Custo fixo", "Aluguel e internet, que existem mesmo sem vender"),
                  ("Margem de lucro", "O que sobra para o negócio crescer")],
           explicacao="Separar os custos nesses grupos ajuda a não esquecer nenhum deles no preço."),
        _q(["sebrae_preco", "sebrae_margem"], tipo="vf", pergunta="Se o preço cobre apenas o custo do produto, as contas fixas do negócio ficam pagas.", correta=False,
           explicacao="Sem cobrir os custos fixos, o negócio vai ficando no prejuízo mesmo vendendo bastante."),
        _q(["sebrae_preco"], tipo="completar", pergunta="O preço precisa ser revisado de vez em quando porque os ___ mudam.",
           opcoes=["custos", "sonhos", "gostos pessoais", "nomes"], correta=0,
           explicacao="Quando o custo dos ingredientes ou do aluguel sobe, o preço antigo pode deixar de cobrir tudo."),
        _q(["sebrae_preco", "sebrae_margem"], tipo="escolha", pergunta="Rosa cobrava o mesmo preço da concorrente, mas quase não sobrava lucro. O que ela deve fazer?",
           opcoes=["Somar todos os seus custos e ajustar o preço", "Copiar outro preço de novo", "Vender mais barato ainda", "Deixar de anotar os custos"], correta=0,
           explicacao="Cada negócio tem custos diferentes. O preço certo vem da conta dos próprios custos e da margem desejada."),
    ]),
    dict(id="lb_apos_inss", unidade="ub_apos", titulo="O que é a Previdência Social", icone="🏛️", aula="ab_e_inss", exercicios=[
        _q(["gov_meu_inss"], tipo="escolha", pergunta="Qual é a ideia da Previdência Social?",
           opcoes=["Proteger quem contribui quando não consegue trabalhar ou precisa de apoio", "Emprestar dinheiro com juros baixos", "Cobrar impostos sobre a casa própria", "Substituir o banco"], correta=0,
           explicacao="A Previdência é um sistema de proteção financiado pelas contribuições. Os benefícios dependem de regras próprias."),
        _q(["gov_meu_inss"], tipo="pares", pergunta="Ligue cada benefício à situação que ele cobre.",
           pares=[("Aposentadoria", "Quando a pessoa deixa de trabalhar por idade ou invalidez"), ("Auxílio por doença", "Quando a pessoa não pode trabalhar por um tempo"),
                  ("Pensão por morte", "Apoio à família de quem contribuía")],
           explicacao="Os três são benefícios comuns, e cada um tem as suas regras e requisitos."),
        _q(["gov_meu_inss", "gov_cnis"], tipo="vf", pergunta="Quem trabalha por conta própria precisa cuidar da própria contribuição.", correta=True,
           explicacao="Com carteira assinada, a contribuição é descontada do salário. Por conta própria, a pessoa precisa pagar a sua."),
        _q(["gov_meu_inss"], tipo="completar", pergunta="O órgão que cuida da Previdência Social é o ___.",
           opcoes=["INSS", "Banco Central", "FGC", "CVM"], correta=0,
           explicacao="O INSS é o Instituto Nacional do Seguro Social, responsável pelos benefícios da Previdência."),
        _q(["gov_meu_inss"], tipo="vf", pergunta="As regras de idade, tempo de contribuição e valor dos benefícios nunca mudam.", correta=False,
           explicacao="Elas mudam com as leis. Por isso é preciso consultar o Meu INSS para saber o seu caso."),
    ]),
    dict(id="lb_apos_cnis", unidade="ub_apos", titulo="Seu histórico no Meu INSS", icone="🔎", aula="ab_e_cnis", exercicios=[
        _q(["gov_cnis"], tipo="escolha", pergunta="O que é o CNIS?",
           opcoes=["O sistema do INSS que guarda o histórico de trabalho e de contribuições", "Um cartão de crédito", "Um tipo de seguro de carro", "Uma conta no banco"], correta=0,
           explicacao="O CNIS reúne o seu histórico de trabalho e de contribuições, usado para comprovar tempo de contribuição."),
        _q(["gov_meu_inss", "gov_cnis"], tipo="escolha", pergunta="Onde se consulta o extrato de contribuição?",
           opcoes=["No Meu INSS, com a conta gov.br", "Só em uma agência bancária", "Por um intermediário que cobra", "Em um grupo de mensagens"], correta=0,
           explicacao="O serviço é gratuito e está no Meu INSS, no aplicativo ou no site, com a conta gov.br."),
        _q(["gov_cnis"], tipo="vf", pergunta="Conferir o extrato com antecedência ajuda a corrigir períodos que não aparecem.", correta=True,
           explicacao="Descobrir um erro cedo dá tempo de reunir documentos e pedir a correção antes de precisar do benefício."),
        _q(["gov_meu_inss"], tipo="vf", pergunta="É preciso pagar a alguém para \"liberar\" o seu benefício no Meu INSS.", correta=False,
           explicacao="Os serviços do Meu INSS são gratuitos. Quem cobra para liberar benefícios costuma estar aplicando um golpe."),
        _q(["gov_meu_inss", "gov_cnis"], tipo="completar", pergunta="Para entrar no Meu INSS, usa-se a conta ___.",
           opcoes=["gov.br", "de rede social", "de e-mail do vizinho", "do supermercado"], correta=0,
           explicacao="O acesso é pela conta gov.br, que também protege os seus dados."),
    ]),
    dict(id="lb_apos_mei", unidade="ub_apos", titulo="O MEI e a Previdência", icone="🧾", aula="ab_e_mei_inss", exercicios=[
        _q(["sebrae_deveres_mei", "gov_mei_registro"], tipo="escolha", pergunta="Por que pagar o DAS em dia importa para a aposentadoria do MEI?",
           opcoes=["Parte do valor é a contribuição para a Previdência", "O DAS é um imposto sobre a casa", "Ele aumenta o limite do cartão", "Ele paga o aluguel"], correta=0,
           explicacao="Ao pagar o DAS, o MEI contribui para a Previdência e passa a ter acesso a benefícios dentro das regras."),
        _q(["sebrae_deveres_mei"], tipo="vf", pergunta="Meses sem pagar o DAS podem não contar para a Previdência.", correta=True,
           explicacao="Sem contribuição, o MEI pode ter dificuldade para provar o tempo e perder o direito a algum benefício."),
        _q(["sebrae_deveres_mei"], tipo="completar", pergunta="Para pedir alguns benefícios, é preciso um período mínimo de contribuições, chamado de ___.",
           opcoes=["carência", "feriado", "desconto", "sorteio"], correta=0,
           explicacao="A carência é um tempo mínimo de contribuição. Começar cedo e não parar de pagar ajuda a cumpri-la."),
        _q(["sebrae_deveres_mei", "gov_meu_inss"], tipo="vf", pergunta="Todo benefício do MEI tem o mesmo valor e as mesmas regras.", correta=False,
           explicacao="Cada benefício tem as suas condições, e a contribuição do MEI pode limitar o valor de alguns deles."),
        _q(["sebrae_deveres_mei", "gov_meu_inss"], tipo="escolha", pergunta="Caio ficou meses sem pagar o DAS e depois precisou pedir um auxílio. O que pode ter acontecido?",
           opcoes=["Esses meses podem não ter contado para a Previdência", "O INSS paga em dobro", "O auxílio é concedido sem análise", "O CNPJ vira pessoa física"], correta=0,
           explicacao="Sem a contribuição, o período pode não ser reconhecido. O mais seguro é pagar em dia e acompanhar o extrato."),
    ]),
    dict(id="lb_apos_privada", unidade="ub_apos", titulo="Previdência privada", icone="🐖", aula="ab_e_privada", exercicios=[
        _q(["susep_prev"], tipo="escolha", pergunta="O que é a previdência privada, ou complementar?",
           opcoes=["Um plano voluntário que complementa o que vem do INSS", "Uma obrigação de todo trabalhador", "Um tipo de conta de poupança do governo", "Um seguro de carro"], correta=0,
           explicacao="É voluntária e complementar. Quem entra escolhe contribuir para ter uma renda adicional no futuro."),
        _q(["susep_prev"], tipo="pares", pergunta="Ligue cada ponto da previdência privada ao que significa.",
           pares=[("Voluntária", "Você entra se quiser"), ("Complementar", "Soma-se ao que vem do INSS"), ("Taxas", "Reduzem o que você junta"),
                  ("Susep", "Órgão que fiscaliza o setor")],
           explicacao="Conhecer esses quatro pontos ajuda a comparar planos e a não ser surpreendido."),
        _q(["susep_prev"], tipo="vf", pergunta="Os planos de previdência privada garantem uma rentabilidade fixa.", correta=False,
           explicacao="O resultado depende do que o plano aplica e há riscos. As taxas também afetam o ganho."),
        _q(["susep_prev"], tipo="completar", pergunta="Antes de contratar um plano, confira se a empresa é autorizada e fiscalizada pela ___.",
           opcoes=["Susep", "prefeitura", "loja de esquina", "rede social"], correta=0,
           explicacao="A Susep é o órgão que supervisiona seguradoras e planos de previdência complementar aberta."),
        _q(["susep_prev"], tipo="escolha", pergunta="Marcos pensa em contratar um plano. O que é mais prudente?",
           opcoes=["Perguntar sobre taxas, regras de resgate e tributação, e conferir a autorização", "Assinar na hora, porque a oferta acaba hoje", "Contratar sem ler o contrato", "Esperar que alguém decida por ele"], correta=0,
           explicacao="Taxas, resgate e tributação mudam muito de plano para plano. Entender antes evita arrependimento."),
    ]),
]

REESCRITAS: dict[str, dict] = {}
