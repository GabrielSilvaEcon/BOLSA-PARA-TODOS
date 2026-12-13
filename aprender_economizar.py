"""Aprender · área ECONOMIZAR — SÓ DADOS. Cinco lições curtas sobre economia no dia a dia.

Cada lição tem quatro perguntas de resposta única (tipo "escolha") e uma final de múltipla seleção (tipo "multipla",
com `correta` = lista de índices: acerta só quem marca todas as certas e nenhuma errada). Todas têm cinco alternativas (A a E).
"""
from __future__ import annotations

AREA = "economizar"

UNICA = "Escolha apenas UMA alternativa correta."
MULTI = "Selecione TODAS as alternativas corretas. Esta questão possui mais de uma resposta correta; você pode marcar várias opções."

UNIDADES = [
    dict(id="ue_economizar", area=AREA, titulo="Economizar no dia a dia", icone="🐷", icone_svg="moeda", cor="#2DD4A0",
         descricao="Pequenas escolhas que fazem o dinheiro render.",
         licoes=["le_impulso", "le_mercado", "le_poupar", "le_casa", "le_desafio"]),
]

NIVEIS: dict[str, str] = {}

_L = "ABCDE"


def _u(pergunta, opcoes, correta, explicacao):
    return dict(tipo="escolha", pergunta=pergunta, opcoes=[f"{_L[i]}) {o}" for i, o in enumerate(opcoes)], correta=correta,
                explicacao=explicacao, instrucao=UNICA)


def _m(pergunta, opcoes, corretas, explicacao):
    return dict(tipo="multipla", pergunta=pergunta, opcoes=[f"{_L[i]}) {o}" for i, o in enumerate(opcoes)], correta=list(corretas),
                explicacao=explicacao, instrucao=MULTI)


_A = dict(assunto="economizar", dificuldade="iniciante", fontes=[], relacionadas=[], min=1)

AULAS = [
    dict(_A, id="ae_impulso", titulo="Compras por impulso",
         iniciante="**Objetivo:** aprender a pensar antes de comprar e evitar gastos desnecessários.\n\n"
                   "Antes de levar algo que não estava na lista, pergunte: **eu preciso disso agora?** Compare preços e, se sobrar dinheiro, guarde para um objetivo."),
    dict(_A, id="ae_mercado", titulo="Economizando no supermercado",
         iniciante="**Objetivo:** fazer compras com planejamento e evitar desperdícios.\n\n"
                   "Leve uma **lista**, compare o preço pela **quantidade**, confira a **validade** e planeje as refeições da semana."),
    dict(_A, id="ae_poupar", titulo="Criando o hábito de poupar",
         iniciante="**Objetivo:** aprender a guardar dinheiro e estabelecer metas possíveis.\n\n"
                   "Poupar é guardar parte do dinheiro para depois. Comece com **pouco**, tenha uma **meta** e acompanhe quanto já guardou."),
    dict(_A, id="ae_casa", titulo="Economizando em casa",
         iniciante="**Objetivo:** reduzir desperdícios e perceber como hábitos domésticos ajudam a economizar.\n\n"
                   "Apague luzes sem uso, feche a torneira, conserte vazamentos e reaproveite o que ainda funciona."),
    dict(_A, id="ae_desafio", titulo="Pequenas escolhas, grandes economias",
         iniciante="**Objetivo:** revisar o que foi aprendido e aplicar no dia a dia.\n\n"
                   "Planejar, comparar, evitar desperdícios e registrar os gastos: pequenas atitudes repetidas fazem diferença."),
]

LICOES = [
    dict(id="le_impulso", unidade="ue_economizar", titulo="Compras por impulso", icone="🛒", aula="ae_impulso", exercicios=[
        _u("Você foi ao mercado comprar pão, mas encontrou um produto que não estava na sua lista. O que deve fazer?",
           ["Comprar imediatamente.", "Comprar porque está em promoção.", "Pensar se realmente precisa dele.", "Comprar dois produtos.", "Usar todo o dinheiro disponível."], 2,
           "Pensar antes de comprar ajuda a evitar gastos por impulso e a priorizar o que realmente é necessário."),
        _u("Qual atitude pode ajudar a economizar dinheiro durante a semana?",
           ["Comprar lanche todos os dias.", "Planejar algumas refeições em casa.", "Comprar tudo que encontrar.", "Não acompanhar os gastos.", "Ignorar os preços."], 1,
           "Planejar algumas refeições permite organizar melhor as compras e reduzir gastos com alimentação fora de casa."),
        _u("Dois produtos equivalentes possuem preços diferentes. O que fazer?",
           ["Comprar sempre o mais caro.", "Escolher o primeiro.", "Não olhar os preços.", "Comparar os valores antes de decidir.", "Comprar os dois."], 3,
           "Comparar preços ajuda a identificar a opção que oferece melhor custo-benefício."),
        _u("Você conseguiu economizar um pequeno valor. Qual seria uma boa atitude?",
           ["Gastar imediatamente.", "Guardar para um objetivo.", "Emprestar sem planejamento.", "Comprar algo desnecessário.", "Ignorar o dinheiro."], 1,
           "Guardar o valor para uma meta transforma uma pequena economia em progresso para um objetivo."),
        _m("Quais atitudes ajudam a economizar no cotidiano?",
           ["Levar água de casa.", "Comprar por impulso.", "Comparar preços.", "Evitar desperdícios.", "Comprar coisas sem necessidade."], [0, 2, 3],
           "Levar água de casa, comparar preços e evitar desperdícios são atitudes que podem reduzir gastos do dia a dia."),
    ]),
    dict(id="le_mercado", unidade="ue_economizar", titulo="Economizando no supermercado", icone="🧺", aula="ae_mercado", exercicios=[
        _u("Por que fazer uma lista antes de ir ao mercado?",
           ["Para comprar mais coisas.", "Para evitar compras desnecessárias.", "Para gastar todo o dinheiro.", "Para esquecer produtos.", "Para comprar por impulso."], 1,
           "Uma lista ajuda a manter o foco no que realmente precisa ser comprado."),
        _u("O que significa comparar preços?",
           ["Comprar sempre pela embalagem.", "Escolher o produto mais bonito.", "Verificar os valores de produtos equivalentes.", "Comprar sem olhar etiquetas.", "Escolher aleatoriamente."], 2,
           "Comparar produtos equivalentes ajuda a escolher considerando o preço e a quantidade."),
        _u("Um alimento está perto do vencimento. O que fazer?",
           ["Comprar sem verificar nada.", "Avaliar a validade e se conseguirá consumi-lo a tempo.", "Comprar em grande quantidade.", "Ignorar a embalagem.", "Comprar apenas pela promoção."], 1,
           "Uma promoção só vale a pena se o produto puder ser consumido com segurança antes do vencimento."),
        _u("Como evitar desperdício de alimentos?",
           ["Preparar mais comida do que precisa.", "Jogar fora as sobras imediatamente.", "Planejar refeições e armazenar corretamente.", "Comprar sem planejamento.", "Deixar alimentos estragarem."], 2,
           "Planejar refeições e armazenar alimentos adequadamente ajuda a aproveitar melhor as compras."),
        _m("Quais atitudes são boas práticas no supermercado?",
           ["Fazer uma lista.", "Comparar preços por quantidade.", "Comprar tudo que está em promoção.", "Verificar a validade.", "Planejar as refeições."], [0, 1, 3, 4],
           "Lista, comparação de preços, verificação da validade e planejamento das refeições ajudam a fazer compras melhores."),
    ]),
    dict(id="le_poupar", unidade="ue_economizar", titulo="Criando o hábito de poupar", icone="🐷", aula="ae_poupar", exercicios=[
        _u("O que é poupar?",
           ["Gastar todo o dinheiro.", "Guardar parte do dinheiro para usar futuramente.", "Comprar coisas diariamente.", "Fazer dívidas.", "Emprestar tudo."], 1,
           "Poupar é reservar parte do dinheiro para necessidades ou objetivos futuros."),
        _u("Qual é uma boa maneira de começar a poupar?",
           ["Esperar ficar rico.", "Guardar pequenas quantias de forma consistente.", "Gastar primeiro e pensar depois.", "Não estabelecer objetivos.", "Guardar apenas quando sobrar muito."], 1,
           "Começar com quantias pequenas e manter o hábito pode ajudar a construir uma reserva ao longo do tempo."),
        _u("O que é uma meta financeira?",
           ["Uma compra por impulso.", "Um empréstimo.", "Um objetivo relacionado ao dinheiro.", "Uma dívida.", "Uma promoção."], 2,
           "Uma meta financeira é um objetivo que exige planejamento do dinheiro, como juntar para comprar algo ou formar uma reserva."),
        _u("Por que acompanhar suas economias?",
           ["Para gastar mais.", "Para esquecer seus objetivos.", "Para saber quanto já conseguiu guardar.", "Para fazer compras desnecessárias.", "Para não planejar."], 2,
           "Acompanhar o progresso ajuda a perceber o quanto já foi guardado e quanto falta para alcançar a meta."),
        _m("Quais atitudes ajudam a desenvolver o hábito de poupar?",
           ["Definir objetivos.", "Acompanhar o dinheiro guardado.", "Gastar sem planejamento.", "Criar uma rotina de economia.", "Desistir quando o valor é pequeno."], [0, 1, 3],
           "Objetivos, acompanhamento e regularidade ajudam a transformar a economia em um hábito."),
    ]),
    dict(id="le_casa", unidade="ue_economizar", titulo="Economizando em casa", icone="🏠", aula="ae_casa", exercicios=[
        _u("Como economizar energia?",
           ["Deixar todas as luzes acesas.", "Desligar luzes que não estão sendo utilizadas.", "Deixar aparelhos ligados sem necessidade.", "Abrir a geladeira constantemente.", "Usar iluminação artificial durante todo o dia."], 1,
           "Apagar as luzes quando não são necessárias evita consumo de energia sem utilidade."),
        _u("Como economizar água?",
           ["Deixar a torneira aberta.", "Lavar calçadas com mangueira continuamente.", "Fechar a torneira enquanto escova os dentes.", "Ignorar vazamentos.", "Não observar o consumo."], 2,
           "Fechar a torneira durante atividades em que a água não é necessária reduz o desperdício."),
        _u("O que fazer com objetos que ainda funcionam?",
           ["Jogar fora.", "Comprar outro imediatamente.", "Reaproveitar quando possível.", "Descartar sem avaliar.", "Deixar acumulando sem uso."], 2,
           "Reutilizar objetos em bom estado pode evitar compras e reduzir o descarte."),
        _u("Por que evitar desperdícios?",
           ["Porque não faz diferença.", "Porque ajuda a preservar recursos e reduzir gastos.", "Porque impede qualquer compra.", "Porque tudo deve ser guardado.", "Porque economizar é deixar de viver."], 1,
           "Evitar desperdícios pode reduzir despesas e também preservar recursos naturais."),
        _m("Quais atitudes ajudam a economizar em casa?",
           ["Apagar luzes desnecessárias.", "Fechar torneiras.", "Ignorar vazamentos.", "Reaproveitar materiais.", "Deixar aparelhos ligados sem necessidade."], [0, 1, 3],
           "Economizar energia e água e reaproveitar materiais são atitudes que reduzem desperdícios."),
    ]),
    dict(id="le_desafio", unidade="ue_economizar", titulo="Desafio final: pequenas escolhas, grandes economias", icone="🏆", aula="ae_desafio", exercicios=[
        _u("O que fazer antes de comprar algo que não estava planejado?",
           ["Comprar imediatamente.", "Avaliar se precisa e se cabe no orçamento.", "Comprar porque outra pessoa comprou.", "Ignorar o preço.", "Gastar todo o dinheiro disponível."], 1,
           "Avaliar a necessidade e o orçamento ajuda a tomar decisões mais conscientes."),
        _u("Qual hábito ajuda a perceber para onde o dinheiro está indo?",
           ["Não olhar os gastos.", "Registrar as despesas.", "Comprar sem guardar comprovantes ou registros.", "Ignorar pequenas compras.", "Gastar sem planejamento."], 1,
           "Registrar despesas permite identificar hábitos de consumo e oportunidades de economia."),
        _u("Uma promoção oferece desconto em um produto de que você não precisa. Qual é a melhor decisão?",
           ["Comprar porque está barato.", "Comprar vários.", "Avaliar que não comprar também pode ser uma economia.", "Usar o cartão para aproveitar.", "Pedir dinheiro emprestado para comprar."], 2,
           "Um desconto não representa economia quando leva à compra de algo desnecessário."),
        _u("Qual é a melhor forma de manter o hábito de economizar?",
           ["Fazer mudanças impossíveis de manter.", "Economizar apenas uma vez.", "Adotar pequenas atitudes consistentes e acompanhar o progresso.", "Nunca gastar com lazer.", "Não estabelecer prioridades."], 2,
           "Hábitos pequenos e sustentáveis podem trazer resultados ao longo do tempo sem exigir mudanças extremas."),
        _m("Quais aprendizados ajudam a economizar no dia a dia?",
           ["Planejar compras.", "Comparar preços.", "Evitar desperdícios.", "Registrar e acompanhar gastos.", "Comprar por impulso."], [0, 1, 2, 3],
           "Planejamento, comparação, redução de desperdícios e acompanhamento dos gastos são hábitos que ajudam a cuidar melhor do dinheiro."),
    ]),
]
