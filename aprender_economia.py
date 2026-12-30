"""Aprender · área ECONOMIA (ciência econômica) — SÓ DADOS. Formato das lições em jornada_conteudo.py; aulas como em edu_conteudo.py.

Lições curtas, uma ideia por vez, do fácil ao difícil: pensamento econômico, micro e macroeconomia, políticas monetária e fiscal,
câmbio, estrutura do mercado, matemática financeira, comportamento e teoria dos jogos. Exemplos hipotéticos, contas só com números redondos,
nada recomenda compra ou venda. Fontes conferidas por pesquisa na web em 2026-12-30 (sem revisão de especialista).
Por enquanto só em português do Brasil: a área fica fora de `areasTraduzidas` no app."""
from __future__ import annotations

from aprender_economia_mais import DESAFIOS, MAIS
from aprender_formatos import C, E, M, O, P, V

V_ = "2026-12-30"
AREA = "economia"

_ENAP = "https://repositorio.enap.gov.br"
_BI = "https://borainvestir.b3.com.br"
_INV = "https://www.gov.br/investidor/pt-br/educacional/publicacoes-educacionais"
FONTES_NOVAS = {
    "usp_principios": ("USP — Apostila de Princípios de Economia", "https://repositorio.usp.br/directbitstream/21596660-901b-44dc-8c77-b74da1d45134/Princ%C3%ADpios%20de%20Economia%20(Apostila).pdf"),
    "ifmg_economia": ("IFMG — Fundamentos de Economia", "https://www2.ifmg.edu.br/ceadop3/apostilas/fundamentos-de-economia/@@download/file/vers%C3%A3o_Final_-_Fundamentos_de_Economia_04.06.12.pdf"),
    "ms_micro": ("Ministério da Saúde — Microeconomia", "https://bvsms.saude.gov.br/bvs/publicacoes/cadernos_economia_saude_2_microeconomia.pdf"),
    "enap_micro": ("Enap — Microeconomia", _ENAP + "/server/api/core/bitstreams/8ff0491c-2350-410f-a33f-6800efb3ad50/content"),
    "fmi_oferta": ("FMI — Back to Basics: oferta e demanda", "https://www.imf.org/external/pubs/ft/fandd/2010/06/basics.htm"),
    "fmi_externalidades": ("FMI — Back to Basics: externalidades", "https://www.imf.org/external/pubs/ft/fandd/basics/external.htm"),
    "ibge_desemprego": ("IBGE Explica — Desemprego", "https://www.ibge.gov.br/explica/desemprego.php"),
    "ibge_gini": ("IBGE — Indicadores Sociais Mínimos", "https://www.ibge.gov.br/estatisticas/sociais/educacao/17374-indicadores-sociais-minimos.html"),
    "fgv_ciclos": ("FGV IBRE — Portal do Ciclo Econômico", "https://ciclo-economico-ibre.fgv.br/"),
    "bcb_politica": ("Banco Central — Relatório de Política Monetária", "https://www.bcb.gov.br/content/ri/relatorioinflacao/202603/rpm202603p.pdf"),
    "lcp179": ("Lei Complementar 179/2021 — objetivos do Banco Central", "https://www.planalto.gov.br/ccivil_03/leis/lcp/lcp179.htm"),
    "bcb_externo": ("Banco Central — Notas explicativas ao Balanço de Pagamentos", "https://www.bcb.gov.br/content/estatisticas/notas_metodologicas/balanco_pagamentos/bpm5/NotasExplBPM5.pdf"),
    "cade_cartel": ("Cade — Cartilha do Cade", "https://cdn.cade.gov.br/Portal/acesso-a-informacao/perguntas-frequentes/cartilha-do-cade.pdf"),
    "enap_divida": ("Enap — A Dívida Pública e o Financiamento Orçamentário", _ENAP + "/bitstream/1/3169/1/Modulo%203%20-%20A%20Divida%20Publica%20e%20o%20Financiamento%20Orcamentario.pdf"),
    "tesouro_didatico": ("Tesouro Nacional — Material didático", "https://www.tesourotransparente.gov.br/sobre/outras-informacoes-de-transparencia/material-didatico-do-tesouro-nacional"),
    "b3_regras": ("B3 — Mercado de ações: características e regras", "https://www.b3.com.br/pt_br/produtos-e-servicos/negociacao/renda-variavel/mercado-de-acoes/caracteristicas-e-regras.htm"),
    "b3_guia": ("B3 — Guia Por dentro da B3", "https://edu.b3.com.br/documents/d/guest/guia_por_dentro_da_b3_2024_final-min-1"),
    "b3_formador": ("B3 — Programas de formador de mercado", "https://www.b3.com.br/data/files/59/27/6B/D2/CE07B9105B12E5A9AC094EA8/Programas%20de%20Formador%20de%20Mercado_v1_PT-BR.pdf"),
    "bcb_calculadora": ("Banco Central — Calculadora do cidadão", "https://www3.bcb.gov.br/CALCIDADAO/jsp/ajudaGeralCalCidadao.jsp"),
    "enap_matfin": ("Enap — Matemática Financeira", _ENAP + "/bitstream/1/2256/1/MATEMATICA%20FINANCEIRA_apostila%20nova.pdf"),
    "cvm_vieses": ("CVM — Vieses do investidor", _INV + "/cvm-comportamental/volume-1-vieses-do-investidor.pdf"),
    "cvm_vieses_consumidor": ("CVM — Vieses do consumidor", _INV + "/cvm-comportamental/volume-3-vieses-do-consumidor.pdf"),
    "khan_nash": ("Khan Academy — Dilema dos prisioneiros e equilíbrio de Nash", "https://pt.khanacademy.org/economics-finance-domain/microeconomics/nash-equilibrium-tutorial/nash-eq-tutorial/v/prisoners-dilemma-and-nash-equilibrium"),
}

UNIDADES: list[dict] = []
AULAS: list[dict] = []
LICOES: list[dict] = []
NIVEIS: dict[str, str] = {}


def _u(uid, titulo, icone, svg, cor, descricao):
    UNIDADES.append(dict(id=uid, area=AREA, titulo=titulo, icone=icone, icone_svg=svg, cor=cor, descricao=descricao, licoes=[]))


def _intercalar(base, mais):
    """Prática no meio e no fim, para os formatos se alternarem: 2 da base, 1 extra, 2 da base, 1 extra, 1 da base, 1 extra."""
    b, m = list(base), list(mais)
    return b[:2] + m[:1] + b[2:4] + m[1:2] + b[4:] + m[2:]


def _desafio():
    """Fecha a última trilha aberta: 10 perguntas misturadas, sem aula (é a revisão da trilha)."""
    u = UNIDADES[-1]
    fontes, perguntas = DESAFIOS[u["id"]]
    lid = "lec_desafio_" + u["id"][3:]
    LICOES.append(dict(id=lid, unidade=u["id"], titulo="Desafio: " + u["titulo"], icone="🏆", icone_svg="estrela", aula=None, desafio=True,
                       cartao="Hora de misturar tudo o que você viu nesta trilha. São 10 perguntas, com situações do dia a dia e manchetes inventadas.",
                       exercicios=[dict(e, fonte=fontes.split(), validado=V_) for e in perguntas]))
    u["licoes"].append(lid)
    NIVEIS[lid] = "avancado"


def _l(nome, titulo, icone, svg, nivel, fontes, texto, *exercicios):
    """Uma lição na última trilha aberta: a aula curta e as perguntas, todas com as fontes da lição."""
    fontes = fontes.split()
    cartao, mais = MAIS[nome]
    AULAS.append(dict(id="aec_" + nome, titulo=titulo, min=3, assunto="economia", dificuldade=nivel, relacionadas=[], fontes=fontes, iniciante=texto))
    LICOES.append(dict(id="lec_" + nome, unidade=UNIDADES[-1]["id"], titulo=titulo, icone=icone, icone_svg=svg, aula="aec_" + nome, cartao=cartao,
                       exercicios=[dict(e, fonte=fontes, validado=V_) for e in _intercalar(exercicios, mais)]))
    UNIDADES[-1]["licoes"].append("lec_" + nome)
    NIVEIS["lec_" + nome] = nivel


INI, MED, AVA = "iniciante", "intermediario", "avancado"

# ------------------------------------------------------------------ 1. pensamento econômico
_u("ux_pensar", "Pensamento econômico", "🧠", "lupa", "#5AD1A0", "Escassez, escolhas, incentivos e trocas: o jeito de pensar do economista.")
_l("escassez", "Escassez e escolhas", "⏳", "balanca", INI, "usp_principios ifmg_economia",
   "Você tem um dia com poucas horas e uma lista enorme de vontades. Essa é a pergunta central da economia: **como escolher quando não dá para ter tudo?**\n\n"
   "**Escassez:** os recursos (tempo, dinheiro, terra, trabalho) são limitados, e as vontades não.\n\n"
   "**Quem enfrenta:** todo mundo. A família escolhe entre viajar e reformar; a empresa, entre contratar e comprar uma máquina; o governo, entre uma estrada e um hospital.\n\n"
   "**Exemplo do dia a dia:** Lia tem uma noite livre. Estudar, trabalhar ou descansar? Qualquer escolha deixa outra de fora.\n\n"
   "**Em uma frase:** economia é o estudo de como as pessoas e a sociedade escolhem o que fazer com recursos limitados.",
   E("O que é escassez, para a economia?", "Falta de dinheiro só entre os pobres|Uma crise que passa logo|Recursos limitados para vontades maiores que eles|Produto em falta no mercado", 2, "Escassez existe sempre, até em países ricos: os recursos são limitados e as vontades não."),
   V("Uma pessoa muito rica não enfrenta escassez.", False, "O dia dela também tem 24 horas. Tempo é um recurso escasso para qualquer pessoa."),
   M("Quais destes são recursos escassos?", "Tempo|Trabalho|Terra|Vontades", [0, 1, 2], "Vontades não são recursos: são elas que passam do que os recursos conseguem atender."),
   C("Por haver escassez, somos obrigados a ___.", "poupar tudo|escolher|parar de comprar|trabalhar sozinhos", 1, "Se não dá para ter tudo, é preciso escolher."),
   E("Qual situação mostra um governo lidando com escassez?", "Decidir entre uma estrada e um hospital com a mesma verba|Mudar as cores da bandeira|Trocar o horário de um evento|Escolher o nome de uma praça", 0, "A mesma verba não paga as duas obras: escolher uma é deixar a outra para depois."))
_l("oportunidade", "Custo de oportunidade", "🚪", "alvo", INI, "usp_principios ifmg_economia",
   "O verdadeiro custo de uma escolha não é só o que você paga. É também **aquilo de que você abre mão**.\n\n"
   "**Custo de oportunidade:** o valor da melhor alternativa que ficou para trás.\n\n"
   "**Exemplo do dia a dia:** um ingresso grátis para um show não custa dinheiro. Mas, se naquela noite você ganharia R$ 100 trabalhando, ir ao show custou os R$ 100.\n\n"
   "**Nos investimentos:** deixar o dinheiro parado tem custo: o rendimento que ele teria em outro lugar.\n\n"
   "**Em uma frase:** antes de escolher, pergunte \"o que eu deixo de ter com isso?\".",
   E("O custo de oportunidade é...", "o preço na etiqueta|o imposto da compra|a soma de todas as alternativas|o valor da melhor alternativa deixada de lado", 3, "Conta só a melhor das alternativas que ficaram para trás, porque você só poderia fazer uma delas."),
   V("Algo gratuito pode ter custo de oportunidade.", True, "Mesmo sem pagar, você gasta tempo que poderia usar em outra coisa."),
   E("Bruno larga um emprego para estudar. Além da mensalidade, o que entra no custo?", "O salário que ele deixa de receber|O preço da casa dele|O salário do professor|Nada mais", 0, "O salário perdido é a alternativa de que ele abriu mão para estudar."),
   C("Dinheiro parado na gaveta tem custo: o ___ que ele deixou de ter.", "imposto|troco|rendimento|desconto", 2, "Em uma aplicação ele renderia. Esse rendimento é o custo de deixar parado."),
   P("Ligue cada escolha ao que se abre mão.", "Dormir até tarde=A manhã de trabalho|Gastar o bônus=Investir o bônus|Plantar milho no campo=Plantar soja no mesmo campo", "Toda escolha tem um outro lado, mesmo quando ele não aparece no preço."))
_l("incentivos", "Incentivos", "🥕", "alvo", INI, "usp_principios",
   "Pessoas mudam de comportamento quando os **custos e benefícios** mudam. É isso que os economistas chamam de **incentivo**.\n\n"
   "**Incentivo positivo:** um prêmio, como o desconto para quem paga adiantado.\n\n"
   "**Incentivo negativo:** um custo, como a multa por atraso.\n\n"
   "**Cuidado com o efeito inesperado:** uma regra pode provocar o contrário do que queria. Se a loja paga o vendedor só pela quantidade, ele pode empurrar produtos de que o cliente não precisa.\n\n"
   "**No mercado:** pergunte sempre como ganha dinheiro quem está dando o conselho.\n\n"
   "**Em uma frase:** para prever o que alguém vai fazer, olhe para os incentivos.",
   E("O que é um incentivo?", "Uma obrigação da lei|Um elogio qualquer|Um tipo de imposto|Algo que muda o custo ou o benefício de agir", 3, "Quando o custo ou o benefício muda, muita gente muda o que faz."),
   P("Ligue cada medida ao tipo de incentivo.", "Desconto para pagar adiantado=Prêmio|Multa por atraso=Punição", "Os dois mudam o comportamento: um atrai, o outro afasta."),
   V("Uma regra bem-intencionada pode causar o efeito contrário.", True, "Se ela criar o incentivo errado, as pessoas se adaptam de um jeito que ninguém queria."),
   E("Um vendedor ganha comissão por um produto. O que isso indica?", "Que o produto é ruim|Que o conselho dele pode ter interesse próprio|Que ele é desonesto|Que o produto é garantido", 1, "Não prova má-fé, mas é motivo para comparar com outras opções antes de decidir."),
   C("As pessoas reagem a ___.", "sorteios|boatos|incentivos|feriados", 2, "É um dos princípios mais usados da economia."))
_l("margem", "Pensar na margem", "➕", "percent", MED, "usp_principios",
   "Poucas decisões são \"tudo ou nada\". Quase sempre a pergunta é: **vale a pena um pouco mais?**\n\n"
   "**Margem:** a próxima unidade: mais uma hora de estudo, mais um pão, mais um funcionário.\n\n"
   "**A regra:** siga em frente enquanto o **benefício** da próxima unidade for maior que o **custo** dela.\n\n"
   "**Exemplo do dia a dia:** a primeira fatia de pizza é ótima. A quinta, nem tanto. Você para quando a próxima fatia não compensa.\n\n"
   "**Exemplo de empresa:** o ônibus vai sair com lugares vazios. Vender um lugar barato na última hora pode compensar, porque levar mais um passageiro custa quase nada.\n\n"
   "**Em uma frase:** decida olhando para o próximo passo, e não para o que já passou.",
   E("Pensar na margem é comparar...", "o total gasto no ano|o custo e o benefício de um pouco mais|o preço de ontem e o de hoje|a sua vida com a do vizinho", 1, "O que importa é o que muda com a próxima unidade."),
   E("Quando parar de estudar para a prova, segundo essa ideia?", "Quando acabar o livro|Nunca|Quando mais uma hora ajudar menos do que custa|Depois de dez horas exatas", 2, "Se o cansaço custa mais do que a hora acrescenta, é hora de parar."),
   V("Para uma pessoa com sede, o quinto copo de água vale tanto quanto o primeiro.", False, "O benefício de cada copo a mais costuma cair: é o chamado benefício marginal decrescente."),
   C("Vale a pena continuar enquanto o benefício da próxima unidade for ___ que o custo dela.", "maior|menor|mais antigo|mais famoso", 0, "Quando o custo passa o benefício, cada passo a mais piora o resultado."),
   E("Por que um hotel pode dar desconto em um quarto vazio na última hora?", "Porque perdeu dinheiro o ano todo|Porque o quarto é ruim|Porque a lei manda|Porque receber mais um hóspede custa pouco para ele", 3, "O custo de mais um hóspede é baixo, e o quarto vazio não rende nada."))
_l("trocas", "Por que trocar", "🤝", "balanca", MED, "usp_principios",
   "Ninguém faz tudo sozinho: você não planta o próprio café nem costura a própria roupa. **Trocar permite que cada um se dedique ao que faz com menor custo.**\n\n"
   "**Vantagem absoluta:** fazer algo usando menos recursos que o outro.\n\n"
   "**Vantagem comparativa:** fazer algo abrindo mão de menos coisas, ou seja, com menor **custo de oportunidade**.\n\n"
   "**Exemplo do dia a dia:** uma médica digita mais rápido que o seu assistente. Mesmo assim, compensa que ele digite: cada hora dela digitando é uma hora sem atender.\n\n"
   "**Entre países:** vale a mesma lógica. Mesmo quem é melhor em tudo ganha ao se especializar e trocar.\n\n"
   "**Em uma frase:** a troca pode ser boa para os dois lados, porque cada um foca no que lhe custa menos.",
   E("O que define a vantagem comparativa?", "Ter o maior território|Ser o mais rápido em tudo|Ter o menor custo de oportunidade|Ter a moeda mais forte", 2, "Não é ser o melhor: é abrir mão de menos para produzir aquilo."),
   V("Uma troca voluntária pode deixar os dois lados melhor.", True, "Cada um entrega o que valoriza menos e recebe o que valoriza mais."),
   V("Quem é melhor em tudo não ganha nada trocando.", False, "Ainda ganha: o tempo é limitado, e vale usá-lo no que rende mais."),
   E("Uma chef lava louça mais rápido que o ajudante. Por que deixar a louça com ele?", "Porque cada hora dela na pia é uma hora sem cozinhar|Porque ele lava melhor|Porque louça não importa|Porque ela não sabe lavar", 0, "O custo de oportunidade da chef na pia é alto."),
   P("Ligue o termo ao significado.", "Vantagem absoluta=Usar menos recursos para produzir|Vantagem comparativa=Abrir mão de menos para produzir|Especialização=Dedicar-se ao que custa menos fazer", "A especialização seguida da troca é a base do comércio."))
_desafio()

# ------------------------------------------------------------------ 2. microeconomia
_u("ux_micro", "Microeconomia", "🔬", "lupa", "#4DA3FF", "Como pessoas e empresas decidem e como os preços se formam.")
_l("demanda", "A lei da demanda", "🛍️", "carrinho", INI, "fmi_oferta enap_micro",
   "**Demanda** é quanto as pessoas querem e podem comprar a cada preço.\n\n"
   "**A lei da demanda:** quando o preço sobe, e nada mais muda, as pessoas compram **menos**. Quando cai, compram **mais**.\n\n"
   "**Por que isso acontece:** com o preço alto, parte das pessoas troca por algo parecido, e a renda compra menos.\n\n"
   "**O que muda a demanda sem mexer no preço:** a renda, o gosto, o preço de produtos parecidos e o que se espera do futuro.\n\n"
   "**Exemplo do dia a dia:** o sorvete vende mais no calor pelo mesmo preço. Não foi o preço que mudou: foi a vontade.\n\n"
   "**Em uma frase:** preço mais alto, quantidade comprada menor, se o resto ficar igual.",
   C("Se o preço sobe e nada mais muda, a quantidade comprada tende a ___.", "subir|dobrar|cair|sumir", 2, "É a lei da demanda: preço e quantidade comprada andam em sentidos opostos."),
   E("O café ficou caro e o chá vendeu mais. O que aconteceu?", "O chá ficou mais caro também|As pessoas trocaram por um produto parecido|As pessoas pararam de beber|Foi só coincidência, sempre", 1, "Chá e café são substitutos: quando um encarece, parte dos clientes vai para o outro."),
   M("O que pode mudar a demanda por um produto, mesmo com o preço igual?", "A renda das pessoas|A moda e o gosto|O preço de um produto parecido|A cor da etiqueta de preço", [0, 1, 2], "Renda, gosto e preço dos parecidos mudam a vontade ou a condição de comprar."),
   V("O sorvete vender mais no verão prova que a lei da demanda está errada.", False, "A lei fala do efeito do preço com o resto igual. No verão, o que muda é o clima."),
   P("Ligue o par de produtos à relação entre eles.", "Manteiga e margarina=Substitutos|Impressora e tinta=Complementares", "Substitutos ocupam o lugar um do outro; complementares são usados juntos."))
_l("oferta", "A lei da oferta", "🏭", "predio", INI, "fmi_oferta enap_micro",
   "**Oferta** é quanto os produtores querem e conseguem vender a cada preço.\n\n"
   "**A lei da oferta:** quando o preço sobe, e nada mais muda, produzir compensa mais, e a quantidade oferecida **aumenta**.\n\n"
   "**O que muda a oferta sem mexer no preço de venda:** o custo dos insumos, a tecnologia, o clima, os impostos e o número de vendedores.\n\n"
   "**Exemplo do dia a dia:** uma geada estraga parte do café. Há menos café para vender, mesmo que as pessoas queiram a mesma quantidade.\n\n"
   "**Em uma frase:** preço mais alto atrai produção; custo mais alto afasta.",
   C("Com o preço mais alto e o resto igual, os produtores tendem a oferecer ___.", "mais unidades|menos unidades|nada|só à noite", 0, "Vender passa a compensar mais, então produz-se mais."),
   E("Uma geada destrói parte da colheita de café. O que muda primeiro?", "A vontade de beber café|A renda das pessoas|A oferta, que diminui|O preço do chá", 2, "Há menos produto para vender: é um choque de oferta."),
   P("Ligue o acontecimento ao efeito na oferta.", "Máquina mais eficiente=Oferta aumenta|Adubo mais caro=Oferta diminui", "Custo menor facilita produzir; custo maior dificulta."),
   V("Uma tecnologia que barateia a produção tende a aumentar a oferta.", True, "Com custo menor, mais unidades passam a compensar."),
   E("Qual destes muda a DEMANDA, e não a oferta?", "Imposto sobre a fábrica|Alta do salário dos consumidores|Quebra de safra|Entrada de novos produtores", 1, "A renda do consumidor mexe com quem compra. Os outros mexem com quem produz."))
_l("equilibrio", "Como o preço se forma", "⚖️", "balanca", INI, "fmi_oferta",
   "O preço não sai da cabeça de uma pessoa só. Ele surge do **encontro entre oferta e demanda**.\n\n"
   "**Equilíbrio:** o preço em que a quantidade que querem comprar é igual à que querem vender.\n\n"
   "**Preço acima dele:** sobra produto, e os vendedores baixam o preço.\n\n"
   "**Preço abaixo dele:** falta produto, e o preço sobe.\n\n"
   "**Na bolsa é igual:** mais gente querendo comprar do que vender empurra o preço para cima; o contrário empurra para baixo.\n\n"
   "**Em uma frase:** preço é o ponto em que compradores e vendedores se acertam.",
   E("O preço de equilíbrio é aquele em que...", "o governo decide|o lucro é máximo para todos|ninguém compra|a quantidade procurada é igual à oferecida", 3, "Nesse preço não sobra nem falta produto."),
   P("Ligue a situação ao que costuma acontecer.", "Sobra produto na prateleira=O preço tende a cair|Falta produto na prateleira=O preço tende a subir", "O preço se move até acabar a sobra ou a falta."),
   V("Se muito mais gente quer comprar uma ação do que vender, o preço tende a subir.", True, "É a mesma força de oferta e demanda, só que a cada segundo."),
   O("Coloque em ordem o que acontece depois de uma quebra de safra.", "A colheita diminui|Há menos produto à venda|O preço sobe|Parte das pessoas compra menos", "O preço mais alto distribui o produto que sobrou entre quem ainda quer comprar."),
   C("Preço tabelado abaixo do equilíbrio costuma causar ___ do produto.", "sobra|falta|melhora|propaganda", 1, "Mais gente quer comprar e menos gente quer vender: faltam unidades."))
_l("elasticidade", "Elasticidade", "🪀", "percent", MED, "ms_micro enap_micro",
   "Se o preço sobe, as pessoas compram menos. **Mas quanto menos?** A elasticidade responde.\n\n"
   "**Demanda elástica:** a quantidade reage **muito**. Uma pequena alta espanta muitos clientes.\n\n"
   "**Demanda inelástica:** a quantidade reage **pouco**. É o caso de um remédio essencial.\n\n"
   "**O que deixa a demanda inelástica:** não ter substituto, ser necessário e pesar pouco no bolso.\n\n"
   "**Na prática:** uma empresa que vende algo sem substituto consegue repassar a alta de custos com mais facilidade.\n\n"
   "**Em uma frase:** elasticidade mede o tamanho da reação do comprador ao preço.",
   E("Demanda elástica quer dizer que...", "o preço nunca muda|a quantidade comprada reage muito ao preço|o produto estica|ninguém liga para o preço", 1, "Uma variação de preço provoca uma variação maior na quantidade."),
   P("Ligue o produto ao tipo de demanda mais provável.", "Remédio de uso contínuo=Inelástica|Uma marca de biscoito entre várias=Elástica", "Sem substituto, a pessoa compra de qualquer jeito. Com muitas marcas, ela troca."),
   M("O que costuma deixar a demanda menos sensível ao preço?", "Falta de substitutos|Ser um item necessário|Pesar pouco no orçamento|Ter muitos concorrentes iguais", [0, 1, 2], "Com muitos concorrentes iguais é o contrário: o cliente troca fácil."),
   V("Se a demanda é elástica, subir o preço pode diminuir a receita total.", True, "A perda de clientes pesa mais do que o ganho por unidade."),
   E("O preço subiu 10% e a quantidade caiu 2%. A demanda é...", "inelástica|elástica|infinita|negativa para sempre", 0, "A quantidade reagiu menos do que o preço: demanda inelástica."))
_l("concorrencia", "Concorrência e monopólio", "🏪", "predio", MED, "ms_micro",
   "Quantas empresas disputam o cliente? A resposta muda o preço e a qualidade.\n\n"
   "**Concorrência perfeita:** muitos vendedores, produto igual. Nenhum deles escolhe o preço sozinho.\n\n"
   "**Oligopólio:** poucas empresas grandes, que ficam de olho umas nas outras.\n\n"
   "**Monopólio:** uma só empresa. Costuma cobrar mais e produzir menos do que haveria com concorrência.\n\n"
   "**Para quem investe:** empresa protegida da concorrência lucra mais, mas pode atrair regulação do governo.\n\n"
   "**Em uma frase:** quanto menos concorrência, maior o poder da empresa sobre o preço.",
   P("Ligue cada mercado à sua característica.", "Concorrência perfeita=Muitos vendedores e produto igual|Oligopólio=Poucas empresas grandes|Monopólio=Uma só empresa", "O número de concorrentes muda o poder de cada um sobre o preço."),
   E("Comparado a um mercado com concorrência, o monopólio costuma...", "cobrar menos e produzir mais|cobrar igual|cobrar mais e produzir menos|não ter lucro", 2, "Sem rival, ele pode reduzir a quantidade e vender mais caro."),
   V("Em um oligopólio, uma empresa costuma reagir às decisões das outras.", True, "São poucas, então o que uma faz afeta o resultado de todas."),
   C("Na concorrência perfeita, cada vendedor ___ o preço do mercado.", "escolhe|dobra|esconde|aceita", 3, "Ele é pequeno demais para mudar o preço: se cobrar mais, o cliente compra do vizinho."),
   E("Por que alguns governos dão exclusividade temporária a quem inventa algo?", "Para acabar com a concorrência para sempre|Para permitir recuperar o que foi gasto na criação|Para aumentar impostos|Para proibir cópias em outros países", 1, "Sem essa proteção por um tempo, menos gente investiria em criar."))
_l("falhas", "Falhas de mercado", "🌫️", "alvo", MED, "fmi_externalidades ms_micro",
   "Mercados funcionam bem em muitas situações, mas não em todas. Quando o resultado é ruim para a sociedade, há uma **falha de mercado**.\n\n"
   "**Externalidade negativa:** o custo cai sobre quem não participou, como a fumaça de uma fábrica.\n\n"
   "**Externalidade positiva:** o benefício vaza para os outros, como uma pesquisa científica.\n\n"
   "**Bem público:** todos usam, e não dá para excluir quem não paga, como a iluminação da rua.\n\n"
   "**Informação desigual:** um lado sabe mais que o outro, como o vendedor de um carro usado.\n\n"
   "**Em uma frase:** quando o preço não conta a história toda, o mercado pode errar.",
   E("Uma fábrica polui o rio usado pelos vizinhos. Isso é...", "um bem público|um monopólio|uma externalidade negativa|um imposto", 2, "O custo da poluição cai sobre quem não comprou nem vendeu o produto."),
   P("Ligue o exemplo ao tipo de falha.", "Fumaça no bairro=Externalidade negativa|Iluminação da rua=Bem público|Defeito escondido no carro=Informação desigual", "Em cada caso, o preço deixa algo importante de fora."),
   V("Uma vacina protege também quem está em volta: é uma externalidade positiva.", True, "O benefício vai além de quem tomou."),
   E("Por que é difícil uma empresa cobrar pela iluminação da rua?", "Porque a luz é barata|Porque ninguém gosta de luz|Porque é proibido vender luz|Porque não dá para impedir de usar quem não pagou", 3, "Quem não paga também é iluminado, e muita gente deixaria os outros pagarem."),
   C("Quando o vendedor sabe mais do que o comprador, há informação ___.", "desigual|pública|perfeita|gratuita", 0, "Por isso existem laudos, garantias e regras de transparência."))
_desafio()

# ------------------------------------------------------------------ 3. macroeconomia
_u("ux_macro", "Macroeconomia", "🌎", "grafico", "#38D0E0", "O país inteiro: produção, preços, emprego e os altos e baixos da economia.")
_l("pib", "O PIB por dentro", "🧮", "grafico", INI, "ibge_pib",
   "O **PIB** soma o valor dos bens e serviços **finais** produzidos em um lugar durante um período.\n\n"
   "**Por que só os finais:** o trigo já está dentro do preço do pão. Somar os dois contaria o trigo duas vezes.\n\n"
   "**As partes, pelo lado do gasto:** consumo das famílias + investimento + gasto do governo + exportações − importações.\n\n"
   "**O que ele não mostra:** como a renda é dividida, o trabalho doméstico não pago nem a qualidade de vida.\n\n"
   "**PIB por pessoa:** o PIB dividido pela população. Ajuda a comparar países de tamanhos diferentes.\n\n"
   "**Em uma frase:** o PIB mede o tamanho da produção, e não a felicidade nem a justiça.",
   E("O PIB soma o valor de quais bens e serviços?", "Todos os que existem no país|Só os do governo|Os finais, produzidos no período|Só os exportados", 2, "Produtos finais e novos: o carro usado que troca de dono não foi produzido agora."),
   E("Por que o trigo do pão não entra separado na conta?", "Porque trigo é barato|Porque já está no preço do pão|Porque é importado|Porque estraga", 1, "Somar os dois contaria o mesmo valor duas vezes."),
   M("O que entra no PIB pelo lado do gasto?", "Consumo das famílias|Investimento das empresas|Gasto do governo|Venda de um carro usado", [0, 1, 2], "O carro usado entrou na conta no ano em que foi fabricado."),
   V("PIB alto garante que a renda está bem dividida.", False, "Ele mede quanto se produz, não quem fica com o resultado."),
   C("Para comparar países de tamanhos diferentes, usa-se o PIB ___.", "nominal|por pessoa|antigo|do governo", 1, "Dividir pela população mostra quanto se produz, em média, por habitante."))
_l("inflacao", "De onde vem a inflação", "🎈", "chama", MED, "ibge_inflacao bcb_politica",
   "Inflação é o aumento **geral** dos preços. Mas o que faz os preços subirem juntos?\n\n"
   "**Demanda:** as pessoas querem comprar mais do que a economia consegue produzir.\n\n"
   "**Custos:** produzir ficou mais caro, por causa da energia, do dólar ou de uma safra ruim.\n\n"
   "**Expectativas:** todos esperam preços maiores e já reajustam salários, aluguéis e tabelas.\n\n"
   "**Inércia:** contratos corrigidos pela inflação passada levam a alta de ontem para amanhã.\n\n"
   "**Por que importa saber a causa:** os juros agem sobre a demanda e as expectativas, mas não fazem chover na lavoura.\n\n"
   "**Em uma frase:** inflação tem mais de uma origem, e cada origem pede um remédio.",
   P("Ligue o exemplo à causa da inflação.", "Lojas lotadas e estoque acabando=Demanda|Conta de luz da fábrica disparou=Custos|Todos reajustam porque esperam alta=Expectativas", "As causas podem aparecer juntas."),
   E("Contratos corrigidos pela inflação do ano passado alimentam a...", "deflação|concorrência|inércia|poupança", 2, "A inflação passada entra nos preços de agora e se arrasta."),
   V("O preço de um único produto subir já é inflação.", False, "Inflação é o aumento geral. Um produto só pode subir por motivos dele."),
   E("Contra qual causa a alta de juros tem MENOS efeito direto?", "Uma seca que quebrou a safra|Crédito fácil demais|Consumo aquecido|Expectativa de alta", 0, "Juros não aumentam a colheita. Eles esfriam a demanda e ajudam a segurar as expectativas."),
   C("Quando a procura passa do que a economia consegue produzir, há inflação de ___.", "custos|sorte|exportação|demanda", 3, "Muita procura para pouco produto empurra os preços."))
_l("desemprego", "Como se mede o desemprego", "👷", "alvo", INI, "ibge_desemprego",
   "Nem todo mundo sem emprego é **desempregado** para a estatística.\n\n"
   "**Desocupado:** quem está sem trabalho, **procurou** e está disponível para trabalhar.\n\n"
   "**Força de trabalho:** ocupados + desocupados, a partir de 14 anos.\n\n"
   "**Taxa de desocupação:** a parte da força de trabalho que está desocupada.\n\n"
   "**Fora da força de trabalho:** quem não procura vaga, como quem só estuda.\n\n"
   "**Desalentado:** queria trabalhar, mas desistiu de procurar porque acha que não vai encontrar. Ele não entra na taxa.\n\n"
   "**Em uma frase:** a taxa conta quem procura, por isso vale olhar também quem desistiu.",
   E("Para o IBGE, quem é desocupado?", "Qualquer pessoa sem emprego|Quem está sem trabalho e procurou um|Quem só estuda|Quem trabalha por conta própria", 1, "É preciso estar sem trabalho, ter procurado e estar disponível."),
   P("Ligue cada pessoa ao grupo.", "Dona de uma loja=Ocupada|Procura vaga há meses=Desocupada|Desistiu de procurar=Desalentada", "Quem tem o próprio negócio também está ocupado."),
   V("Quem só estuda e não procura vaga aumenta a taxa de desocupação.", False, "Está fora da força de trabalho, então não entra na conta."),
   C("A força de trabalho é a soma dos ocupados e dos ___.", "aposentados|estudantes|desocupados|turistas", 2, "É o grupo que trabalha ou está em busca de trabalho."),
   E("Como a taxa pode cair sem ninguém ser contratado?", "Se o salário subir|Se o ano acabar|Se mais jovens procurarem vaga|Se muita gente desistir de procurar", 3, "Quem desiste sai da força de trabalho e deixa de contar como desocupado."))
_l("ciclos", "Ciclos econômicos", "🎢", "grafico", MED, "fgv_ciclos",
   "A economia não cresce em linha reta. Ela alterna fases, chamadas de **ciclo econômico**.\n\n"
   "**Expansão:** produção, emprego e renda sobem.\n\n"
   "**Pico:** o ponto mais alto, em que a expansão termina.\n\n"
   "**Recessão:** a atividade cai de forma espalhada por vários setores e atinge o emprego.\n\n"
   "**Vale:** o ponto mais baixo. Depois dele começa uma nova expansão.\n\n"
   "**Quem dá a data:** no Brasil, um comitê da FGV identifica os picos e os vales, sempre **depois** que aconteceram.\n\n"
   "**Em uma frase:** as fases são claras no retrovisor e difíceis de ver na hora.",
   O("Coloque as fases em ordem, a partir da expansão.", "Expansão|Pico|Recessão|Vale", "Depois do vale começa outra expansão, e o ciclo recomeça."),
   E("O que caracteriza uma recessão?", "Queda da atividade espalhada por vários setores|Um dia ruim na bolsa|Um produto mais caro|A troca de governo", 0, "Ela atinge muitos setores e chega ao emprego e à renda."),
   V("Dá para saber o dia exato em que a economia chegou ao pico na mesma hora.", False, "Os dados chegam com atraso e a data só é definida depois."),
   C("O ponto mais baixo do ciclo se chama ___.", "degrau|pico|vale|margem", 2, "É o fim da recessão e o começo da próxima expansão."),
   E("Ações costumam se mexer antes da economia porque o mercado olha para...", "o ano passado|o futuro esperado|o feriado|o tamanho das empresas", 1, "O preço tenta antecipar o que vem. E também erra: antecipar não é adivinhar."))
_l("gini", "Renda e desigualdade", "🍰", "balanca", MED, "ibge_gini",
   "Dois países com a mesma renda média podem ser muito diferentes por dentro.\n\n"
   "**Média engana:** se uma pessoa ganha R$ 9 mil e outra R$ 1 mil, a média é R$ 5 mil, e ninguém ganha isso.\n\n"
   "**Índice de Gini:** resume a distribuição da renda em um número de 0 a 1. **Zero** é igualdade total; **um** é toda a renda com uma pessoa só.\n\n"
   "**O que ele não diz:** se o país é rico ou pobre. Todos pobres por igual também dá Gini baixo.\n\n"
   "**Em uma frase:** olhe a renda média e a distribuição juntas.",
   E("Índice de Gini igual a zero significa...", "pobreza total|igualdade total de renda|riqueza total|falta de dados", 1, "Zero é o caso extremo em que todos têm a mesma renda."),
   V("Um Gini baixo prova que o país é rico.", False, "Ele mede a divisão, não o tamanho da renda."),
   C("Quanto mais perto de 1, ___ a desigualdade.", "menor|mais antiga|mais justa|maior", 3, "Um é o caso extremo em que uma pessoa fica com tudo."),
   E("Por que só a média de renda pode enganar?", "Porque esconde como a renda se divide|Porque é difícil de calcular|Porque muda todo dia|Porque só conta os ricos", 0, "Poucas rendas muito altas puxam a média para cima."),
   P("Ligue o indicador ao que ele mede.", "PIB por pessoa=Produção média por habitante|Índice de Gini=Distribuição da renda", "Um mostra o tamanho, o outro a divisão."))
_desafio()

# ------------------------------------------------------------------ 4. política monetária
_u("ux_monetaria", "Política monetária", "🏦", "cofre", "#B07CFF", "Juros, Banco Central e o controle da inflação.")
_l("bc", "O que faz o Banco Central", "🏛️", "predio", INI, "lcp179 bcb_copom",
   "O Banco Central cuida do valor da moeda. Seu objetivo principal é a **estabilidade de preços**, ou seja, manter a inflação sob controle.\n\n"
   "**Outras tarefas:** cuidar da saúde do sistema financeiro, suavizar altos e baixos da economia e ajudar o emprego.\n\n"
   "**A ferramenta principal:** a **Selic**, a taxa básica de juros.\n\n"
   "**Quem decide:** o **Copom**, comitê do Banco Central que se reúne oito vezes por ano.\n\n"
   "**A meta:** quem define é o **CMN**. O Banco Central trabalha para cumprir.\n\n"
   "**Em uma frase:** o CMN diz aonde chegar, e o Copom escolhe os juros para chegar lá.",
   P("Ligue cada nome ao seu papel.", "CMN=Define a meta de inflação|Copom=Define a taxa Selic|IPCA=Mede a inflação da meta", "Separar quem define a meta de quem age ajuda a cobrar resultados."),
   E("Qual é o objetivo principal do Banco Central?", "Dar lucro ao governo|Aumentar as exportações|Manter os preços estáveis|Fazer a bolsa subir", 2, "Preço estável protege o poder de compra e ajuda a planejar."),
   C("A taxa básica de juros da economia brasileira é a ___.", "Selic|TED|CVM|DARF", 0, "Ela serve de referência para os outros juros."),
   V("O Copom decide a Selic uma vez por ano.", False, "São oito reuniões por ano."),
   E("Por que a decisão do Copom mexe com a bolsa?", "Porque o Copom compra ações|Porque fecha o pregão|Porque muda o nome das empresas|Porque os juros mudam o custo do crédito e o valor dado aos lucros futuros", 3, "Juros mais altos encarecem dívidas e tornam a renda fixa mais atraente."))
_l("transmissao", "Como os juros chegam aos preços", "🔗", "raio", MED, "bcb_politica",
   "Subir a Selic não baixa o preço do arroz no dia seguinte. O efeito passa por vários **canais** e leva tempo.\n\n"
   "**Crédito:** empréstimos ficam mais caros, e as pessoas compram menos a prazo.\n\n"
   "**Investimento:** empresas adiam obras e máquinas.\n\n"
   "**Câmbio:** juros maiores podem atrair dinheiro de fora, o que ajuda a segurar o dólar.\n\n"
   "**Expectativas:** se as pessoas confiam que a inflação vai cair, reajustam menos.\n\n"
   "**A demora:** os efeitos mais fortes só aparecem depois de vários meses.\n\n"
   "**Em uma frase:** o Banco Central age hoje pensando na inflação do futuro.",
   O("Coloque em ordem o caminho de uma alta da Selic pelo crédito.", "O Copom sobe a Selic|O crédito fica mais caro|As pessoas compram menos|A pressão sobre os preços diminui", "É um caminho de meses, não de dias."),
   V("O efeito mais forte dos juros sobre a inflação aparece no dia seguinte.", False, "Há defasagem: ele leva meses para aparecer por inteiro."),
   P("Ligue o canal ao efeito de juros maiores.", "Crédito=Parcelas mais caras|Câmbio=Pode segurar o dólar|Investimento=Empresas adiam máquinas", "Vários canais agem ao mesmo tempo."),
   E("Quando a economia está muito fraca e a inflação está baixa, o Banco Central tende a...", "fechar os bancos|baixar os juros|proibir empréstimos|subir os juros", 1, "Juros menores barateiam o crédito e estimulam a atividade."),
   C("Como o efeito demora, a decisão de hoje mira a inflação do ___.", "passado|vizinho|futuro|mês anterior", 2, "Olhar só para a inflação de hoje seria chegar atrasado."))
_l("expectativas", "Metas e expectativas", "🎯", "alvo", MED, "bcb_metas_inflacao bcb_politica",
   "Se todos acham que os preços vão subir, eles sobem mais. Por isso o Banco Central cuida também do que as pessoas **esperam**.\n\n"
   "**Regime de metas:** o país anuncia uma meta de inflação, com um intervalo de tolerância.\n\n"
   "**Âncora:** quando a meta é confiável, salários e preços são ajustados olhando para ela.\n\n"
   "**Expectativa desancorada:** as pessoas deixam de acreditar na meta. Controlar a inflação passa a exigir juros mais altos por mais tempo.\n\n"
   "**Por que o mercado lê cada palavra:** os comunicados do Copom mexem com as expectativas antes mesmo dos juros.\n\n"
   "**Em uma frase:** a credibilidade faz parte do trabalho dos juros.",
   E("Para que serve o intervalo de tolerância da meta?", "Para dar margem a choques que não se controlam|Para esconder a inflação|Para agradar o mercado|Para trocar a meta todo mês", 0, "Uma seca ou uma alta do petróleo pode desviar a inflação por um tempo."),
   V("Esperar inflação alta pode ajudar a causar inflação alta.", True, "Quem espera alta reajusta antes, e o reajuste de cada um vira a inflação de todos."),
   C("Quando as pessoas confiam na meta, dizemos que as expectativas estão ___.", "perdidas|zeradas|atrasadas|ancoradas", 3, "A meta funciona como uma âncora para os reajustes."),
   E("O que costuma acontecer se a meta perde a credibilidade?", "A inflação some|O PIB dobra|Fica mais caro controlar a inflação|Os juros deixam de existir", 2, "Com menos confiança, são precisos juros maiores para o mesmo resultado."),
   E("Por que um comunicado pode mexer no mercado sem mudar a Selic?", "Porque muda o imposto|Porque muda o que se espera para as próximas decisões|Porque suspende a bolsa|Porque é secreto", 1, "Os preços refletem o que se espera dos juros daqui para a frente."))
_desafio()

# ------------------------------------------------------------------ 5. política fiscal
_u("ux_fiscal", "Política fiscal", "🏗️", "predio", "#FF9B3D", "De onde vem e para onde vai o dinheiro do governo.")
_l("orcamento", "Receitas e gastos do governo", "🧾", "livro", INI, "tesouro_didatico enap_divida",
   "**Política fiscal** é o conjunto de decisões do governo sobre **arrecadar** e **gastar**.\n\n"
   "**De onde vem o dinheiro:** principalmente de impostos e contribuições.\n\n"
   "**Para onde vai:** aposentadorias, saúde, educação, segurança, salários, obras.\n\n"
   "**Política expansionista:** gastar mais ou cobrar menos imposto, para estimular a economia.\n\n"
   "**Política contracionista:** gastar menos ou cobrar mais, para conter a dívida ou a inflação.\n\n"
   "**Não confunda:** a política **fiscal** é do governo e do Congresso; a **monetária** é do Banco Central.\n\n"
   "**Em uma frase:** fiscal é imposto e gasto; monetária é juro e moeda.",
   P("Ligue a medida ao tipo de política.", "Subir a Selic=Monetária|Reduzir um imposto=Fiscal", "Juros são do Banco Central; impostos e gastos, do governo e do Congresso."),
   E("Qual é a principal fonte de dinheiro do governo?", "Venda de ações|Impostos e contribuições|Doações|Multas de trânsito", 1, "É com eles que se paga a maior parte dos serviços públicos."),
   C("Aumentar gastos para estimular a economia é uma política fiscal ___.", "secreta|neutra|expansionista|contracionista", 2, "Ela coloca mais dinheiro em circulação pela mão do governo."),
   V("A política fiscal é decidida pelo Copom.", False, "O Copom cuida dos juros. Impostos e gastos passam pelo governo e pelo Congresso."),
   M("Quais medidas são contracionistas?", "Cortar gastos|Aumentar impostos|Dar isenção de imposto|Iniciar muitas obras novas", [0, 1], "As duas primeiras retiram dinheiro da economia; as outras colocam."))
_l("primario", "Déficit e superávit", "➖", "balanca", MED, "tesouro_didatico enap_divida",
   "O governo fechou no azul ou no vermelho? Depende de qual conta se olha.\n\n"
   "**Resultado primário:** receitas menos despesas, **sem contar os juros** da dívida.\n\n"
   "**Superávit primário:** sobrou dinheiro. Ele pode ajudar a pagar os juros.\n\n"
   "**Déficit primário:** faltou dinheiro antes mesmo dos juros.\n\n"
   "**Resultado nominal:** a conta completa, **com** os juros.\n\n"
   "**Como em casa:** o primário é o que sobra do salário depois das despesas do mês, antes de pagar a prestação e os juros do cartão.\n\n"
   "**Em uma frase:** o primário mostra o esforço do dia a dia; o nominal mostra a conta inteira.",
   E("O que fica de fora do resultado primário?", "Os impostos|Os salários|As obras|Os juros da dívida", 3, "Primário é a conta antes dos juros."),
   P("Ligue cada termo ao significado.", "Superávit=Entrou mais do que saiu|Déficit=Saiu mais do que entrou|Resultado nominal=Inclui os juros", "Primeiro veja se inclui juros; depois, se sobrou ou faltou."),
   V("Um governo pode ter superávit primário e déficit nominal no mesmo ano.", True, "Basta a sobra não ser suficiente para pagar todos os juros."),
   E("Exemplo hipotético: receitas de 100, despesas de 90 e juros de 15. O resultado nominal é...", "sobra de 10|falta de 5|zero|sobra de 25", 1, "Primário: 100 − 90 = +10. Com os juros: 10 − 15 = −5."),
   C("Quando falta dinheiro, o governo costuma ___ para cobrir a diferença.", "tomar emprestado|fechar as portas|vender a moeda|parar o relógio", 0, "Ele vende títulos públicos, e a dívida aumenta."))
_l("divida", "Dívida pública", "📜", "cofre", MED, "enap_divida tesouro_didatico",
   "Quando gasta mais do que arrecada, o governo **toma emprestado**. A soma desses empréstimos é a **dívida pública**.\n\n"
   "**Como ele pega emprestado:** vendendo títulos públicos. Quem compra um título do Tesouro empresta dinheiro ao governo.\n\n"
   "**Dívida é sempre ruim?** Não. Ela pode pagar obras que duram décadas ou ajudar em uma crise.\n\n"
   "**Quando preocupa:** se cresce mais rápido do que a economia por muito tempo.\n\n"
   "**A medida mais usada:** dívida comparada ao **PIB**, como quem compara a dívida com a renda.\n\n"
   "**Efeito nos juros:** se os credores ficam com medo, cobram juros maiores para emprestar.\n\n"
   "**Em uma frase:** importa menos o tamanho da dívida em reais e mais a capacidade de pagar.",
   E("Quem compra um título do Tesouro Direto está...", "comprando um pedaço do Tesouro|pagando imposto|emprestando dinheiro ao governo|doando ao governo", 2, "Em troca, recebe o dinheiro de volta com juros, conforme as regras do título."),
   V("Toda dívida pública é sinal de má gestão.", False, "Depende do uso e da capacidade de pagar. Pode financiar obras de longo prazo."),
   E("Por que comparar a dívida com o PIB?", "Para saber quem deve mais em dólar|Para ver a dívida diante do tamanho da economia|Porque o PIB paga imposto|Porque é obrigatório na bolsa", 1, "É como comparar a dívida de uma família com a renda dela."),
   O("Coloque em ordem o que pode acontecer quando cresce o medo de calote.", "Os credores ficam receosos|Pedem juros maiores|A dívida fica mais cara|Sobra menos dinheiro para outros gastos", "O risco percebido aumenta o custo de pegar emprestado."),
   C("O governo toma dinheiro emprestado principalmente vendendo ___.", "ouro|ações de empresas|imóveis|títulos públicos", 3, "São os mesmos títulos que as pessoas compram no Tesouro Direto."))
_desafio()

# ------------------------------------------------------------------ 6. câmbio
_u("ux_cambio", "Câmbio e setor externo", "💱", "moeda", "#F7C84A", "O preço das moedas e as contas do Brasil com o mundo.")
_l("regimes", "Câmbio fixo e flutuante", "🌊", "grafico", INI, "bcb_politica",
   "A **taxa de câmbio** é o preço de uma moeda em outra. Mas quem decide esse preço?\n\n"
   "**Câmbio flutuante:** o mercado, pela oferta e demanda de dólares. É o regime do Brasil.\n\n"
   "**Câmbio fixo:** o governo promete um preço e usa suas reservas para defendê-lo.\n\n"
   "**No flutuante o Banco Central some?** Não. Ele pode agir para reduzir oscilações exageradas, sem prometer um preço.\n\n"
   "**A vantagem de flutuar:** o câmbio absorve parte do choque quando algo ruim acontece lá fora.\n\n"
   "**Em uma frase:** no Brasil o dólar flutua, e o Banco Central só age para conter exageros.",
   E("No câmbio flutuante, o preço do dólar é definido...", "por uma lei anual|pela oferta e demanda|pelos turistas|pela bolsa americana", 1, "Mais gente comprando dólares sobe o preço; mais gente vendendo derruba."),
   P("Ligue o regime à característica.", "Câmbio fixo=O governo defende um preço|Câmbio flutuante=O mercado forma o preço", "No fixo, defender o preço consome reservas."),
   V("No Brasil, o Banco Central nunca atua no mercado de câmbio.", False, "Ele pode agir para reduzir oscilações excessivas, sem fixar um preço."),
   C("Defender um câmbio fixo pode gastar as ___ do país.", "férias|ruas|reservas|eleições", 2, "São os dólares e outros ativos guardados pelo Banco Central."),
   E("O dólar passou de R$ 5 para R$ 6. O real...", "se desvalorizou|se valorizou|não mudou|deixou de existir", 0, "São precisos mais reais para comprar o mesmo dólar: o real perdeu valor."))
_l("oque_move", "O que mexe com o dólar", "🧲", "raio", MED, "bcb_politica",
   "O dólar sobe quando mais gente quer comprar dólares do que vender. O que muda essa conta?\n\n"
   "**Juros:** juros altos aqui, comparados aos de fora, tendem a atrair dólares.\n\n"
   "**Risco:** com medo, investidores buscam moedas consideradas mais seguras.\n\n"
   "**Exportações:** quando o Brasil vende mais lá fora, entram mais dólares.\n\n"
   "**Contas do governo:** dúvida sobre a dívida costuma pressionar o câmbio.\n\n"
   "**Repasse:** dólar mais alto encarece importados e insumos, e parte disso chega aos preços.\n\n"
   "**Em uma frase:** o câmbio junta juros, risco e comércio em um preço só, e por isso é tão difícil de prever.",
   P("Ligue o acontecimento ao efeito mais provável no dólar.", "Exportações disparam=Pressão de queda|Crise assusta investidores=Pressão de alta", "Entrada de dólares alivia; saída de dólares pressiona."),
   E("Juros brasileiros mais altos que os de fora tendem a...", "acabar com o comércio|expulsar dólares|atrair dólares|fixar o câmbio", 2, "Parte dos investidores busca o rendimento maior, desde que o risco compense."),
   V("O dólar alto pode aumentar a inflação no Brasil.", True, "Importados, combustíveis e insumos ficam mais caros, e parte disso vai para os preços."),
   E("Por que é tão difícil prever o dólar?", "Porque o preço é secreto|Porque só muda uma vez por ano|Porque ninguém estuda|Porque muitos fatores agem ao mesmo tempo", 3, "Juros, risco, comércio e notícias puxam para lados diferentes."),
   M("Quem costuma sofrer quando o dólar sobe?", "Quem importa peças|Quem vai viajar para fora|Empresa com dívida em dólar|Exportador que recebe em dólar", [0, 1, 2], "O exportador recebe em dólar e costuma ganhar mais reais."))
_l("externas", "As contas com o mundo", "🚢", "balanca", AVA, "bcb_externo",
   "O **balanço de pagamentos** registra tudo o que o país troca com o resto do mundo.\n\n"
   "**Transações correntes:** compras e vendas de bens e serviços, juros, lucros e doações.\n\n"
   "**Balança comercial:** uma parte delas: exportações menos importações de bens.\n\n"
   "**Conta financeira:** o dinheiro que entra e sai para investir, como construir uma fábrica ou comprar títulos.\n\n"
   "**A lógica:** quem gasta lá fora mais do que recebe precisa de dinheiro de fora para cobrir a diferença.\n\n"
   "**Déficit externo é ruim?** Depende de como é coberto. Investimento em fábrica costuma ser mais estável do que dinheiro que entra e sai rápido.\n\n"
   "**Em uma frase:** todo déficit com o mundo precisa ser financiado por alguém.",
   P("Ligue o exemplo à conta.", "Venda de soja ao exterior=Balança comercial|Empresa estrangeira abre uma fábrica=Conta financeira", "Mercadorias ficam na balança comercial; investimentos, na conta financeira."),
   C("Exportações menos importações de bens é a balança ___.", "comercial|familiar|de cozinha|monetária", 0, "Se exporta mais do que importa, há superávit comercial."),
   V("Um país com déficit em transações correntes precisa de recursos de fora.", True, "Ele gasta com o exterior mais do que recebe, e alguém financia a diferença."),
   E("Qual entrada de dinheiro costuma ser mais estável?", "Aplicação de poucos dias|Compra e venda no mesmo dia|Construção de uma fábrica|Troca de moeda no aeroporto", 2, "Não dá para desmontar uma fábrica de um dia para o outro."),
   E("Superávit comercial significa que o país...", "arrecadou mais imposto|exportou mais do que importou|tem inflação zero|não deve nada", 1, "Fala só do comércio de bens, e não da dívida nem das contas do governo."))
_desafio()

# ------------------------------------------------------------------ 7. estrutura e microestrutura do mercado
_u("ux_mercado", "Microestrutura do mercado", "🏟️", "velas", "#FF5A7A", "Quem participa, como a ordem vira negócio e por que a liquidez importa.")
_l("estrutura", "Quem faz o mercado funcionar", "🧩", "predio", INI, "b3_guia b3_regras",
   "Entre o seu clique e a ação na sua conta existe uma estrutura inteira.\n\n"
   "**Corretora:** recebe a sua ordem e a envia para a bolsa.\n\n"
   "**Bolsa:** junta compradores e vendedores. No Brasil, a **B3**.\n\n"
   "**Contraparte central:** fica no meio de cada negócio e reduz o risco de um lado não cumprir a parte dele.\n\n"
   "**Depositária:** guarda os papéis em nome do investidor.\n\n"
   "**CVM:** cria regras e fiscaliza o mercado.\n\n"
   "**Em uma frase:** a corretora leva a ordem, a bolsa casa o negócio, a câmara garante, a depositária guarda e a CVM vigia.",
   P("Ligue cada participante ao seu papel.", "Corretora=Envia a sua ordem|Depositária=Guarda os papéis|CVM=Fiscaliza o mercado", "Cada um cuida de uma etapa, para ninguém concentrar tudo."),
   E("O que faz a contraparte central?", "Escolhe as melhores ações|Cobra o imposto de renda|Cria novas empresas|Fica entre comprador e vendedor e reduz o risco de calote", 3, "Você não precisa conhecer nem confiar em quem está do outro lado."),
   O("Coloque em ordem o caminho de uma compra.", "Você envia a ordem|A corretora a leva para a bolsa|O negócio é fechado|O papel fica guardado em seu nome", "Tudo é eletrônico, mas as etapas existem."),
   V("As suas ações ficam registradas em seu nome na depositária, e não só na corretora.", True, "Isso ajuda a proteger o investidor se a corretora tiver problemas."),
   C("No Brasil, quem fiscaliza o mercado de capitais é a ___.", "Selic|CVM|corretora|depositária", 1, "É a Comissão de Valores Mobiliários."))
_l("book", "Livro de ofertas e spread", "📖", "livro", INI, "b3_regras b3_formador",
   "O preço que aparece na tela é só o **último negócio**. O livro de ofertas mostra quem quer negociar **agora**.\n\n"
   "**Lado da compra (bid):** ofertas de quem quer comprar. A melhor é a **mais alta**.\n\n"
   "**Lado da venda (ask):** ofertas de quem quer vender. A melhor é a **mais baixa**.\n\n"
   "**Spread:** a diferença entre a melhor venda e a melhor compra.\n\n"
   "**Exemplo (hipotético):** melhor compra R$ 10,00 e melhor venda R$ 10,02. O spread é de R$ 0,02.\n\n"
   "**O custo escondido:** quem compra e vende na mesma hora, a mercado, perde o spread.\n\n"
   "**Em uma frase:** spread pequeno indica mercado cheio; spread grande indica mercado vazio.",
   E("O spread é a diferença entre...", "a melhor oferta de venda e a melhor de compra|o preço de ontem e o de hoje|o lucro e o imposto|a máxima e a mínima do dia", 0, "É o espaço entre quem quer vender mais barato e quem quer comprar mais caro."),
   E("Hipotético: melhor compra R$ 20,00; melhor venda R$ 20,05. Qual é o spread?", "R$ 20,05|R$ 0,50|R$ 0,05|R$ 40,05", 2, "20,05 − 20,00 = 0,05."),
   V("Quem compra a mercado costuma pagar o preço da melhor oferta de venda.", True, "A ordem a mercado aceita o que está disponível do outro lado."),
   P("Ligue o lado do livro à melhor oferta.", "Compra (bid)=A mais alta|Venda (ask)=A mais baixa", "O vendedor quer quem paga mais; o comprador quer quem cobra menos."),
   C("Um spread muito grande costuma indicar ___ liquidez.", "muita|pouca|perfeita|falsa", 1, "Há poucas ofertas, então os preços ficam distantes."))
_l("liquidez", "Liquidez e derrapagem", "💧", "alvo", MED, "b3_liquidez b3_regras",
   "**Liquidez** é conseguir comprar ou vender rápido **sem mexer muito no preço**.\n\n"
   "**Profundidade:** quantas ações há em cada preço do livro. Livro fundo aguenta ordens grandes.\n\n"
   "**Derrapagem (slippage):** a diferença entre o preço que você esperava e o que conseguiu.\n\n"
   "**Exemplo (hipotético):** você manda comprar 1.000 ações a mercado. Só há 300 a R$ 10,00; o resto sai a R$ 10,05 e R$ 10,10. O preço médio ficou acima do que você viu.\n\n"
   "**Quando piora:** ativo pouco negociado, ordem grande, notícia forte.\n\n"
   "**Como se proteger:** usar ordem **limitada**, que define o pior preço aceito.\n\n"
   "**Em uma frase:** o preço da tela só vale para a quantidade que está ali.",
   E("O que é derrapagem?", "Uma queda da bolsa|Um erro da corretora, sempre|Um tipo de imposto|Receber um preço diferente do esperado", 3, "Ela acontece quando não há quantidade suficiente no preço que você viu."),
   M("O que aumenta o risco de derrapagem?", "Ordem grande|Ativo pouco negociado|Notícia forte na hora|Livro cheio de ofertas", [0, 1, 2], "Um livro cheio faz o contrário: absorve a ordem sem mexer muito no preço."),
   E("Qual ordem define o pior preço que você aceita?", "Ordem a mercado|Ordem limitada|Ordem verbal|Nenhuma", 1, "O risco dela é outro: pode não ser executada."),
   V("Um ativo com milhões negociados por dia costuma ser mais líquido que um com poucos negócios.", True, "Mais participantes significam mais ofertas em cada preço."),
   C("A quantidade de ofertas em cada preço do livro é a ___ do mercado.", "idade|profundidade|cor|alavancagem", 1, "Quanto maior, menos uma ordem sozinha mexe no preço."))
_l("formador", "Formador de mercado", "⚙️", "moeda", MED, "b3_formador",
   "E se ninguém quiser comprar bem na hora em que você quer vender? Para isso existe o **formador de mercado**.\n\n"
   "**O que ele faz:** mantém ofertas de **compra e de venda** ao mesmo tempo, durante a negociação.\n\n"
   "**As regras dele:** spread máximo, quantidade mínima e tempo mínimo presente.\n\n"
   "**Para que serve:** aumentar a liquidez e evitar movimentos artificiais de preço.\n\n"
   "**Como ganha:** em geral, com o spread e com o contrato que tem. Também corre risco, porque o preço pode ir contra ele.\n\n"
   "**O que ele não faz:** garantir que o preço suba ou que você tenha lucro.\n\n"
   "**Em uma frase:** ele garante que haja com quem negociar, e não o resultado do negócio.",
   E("O formador de mercado se compromete a...", "fazer o preço subir|manter ofertas de compra e de venda|devolver prejuízos|escolher empresas boas", 1, "O papel dele é dar liquidez, dentro das regras combinadas."),
   V("Ter formador de mercado garante lucro para quem compra a ação.", False, "Ele ajuda a ter com quem negociar. O preço continua podendo cair."),
   C("Uma das regras do formador é respeitar um ___ máximo entre compra e venda.", "lucro|imposto|horário|spread", 3, "Assim as duas pontas ficam próximas."),
   E("Qual ativo mais se beneficia de um formador?", "Um ativo com poucos negócios por dia|O ativo mais negociado da bolsa|Dinheiro em espécie|Um imóvel", 0, "Onde há pouca oferta, a presença dele faz mais diferença."),
   E("Que risco o formador corre?", "Nenhum|Perder a licença de motorista|O preço andar contra a posição que ele carrega|Pagar o lucro dos outros", 2, "Ao comprar e vender o tempo todo, ele fica com papéis que podem perder valor."))
_l("leiloes", "Os leilões do pregão", "🔔", "raio", MED, "b3_regras",
   "Nem todo negócio acontece na hora. Em alguns momentos a bolsa **junta as ofertas** e acha um preço único: é o **leilão**.\n\n"
   "**Leilão de abertura:** acontece antes do pregão, para o dia começar com um preço justo.\n\n"
   "**Leilão de fechamento:** acontece no fim, para formar o preço de fechamento.\n\n"
   "**Leilão no meio do pregão:** pode acontecer quando o preço ou a quantidade foge muito do normal.\n\n"
   "**Como o preço é escolhido:** busca-se o preço em que o **maior volume** é negociado.\n\n"
   "**Durante o leilão:** as ofertas entram, mas os negócios só fecham no final.\n\n"
   "**Em uma frase:** o leilão troca pressa por um preço mais representativo.",
   E("Para que serve o leilão de abertura?", "Para escolher a melhor empresa|Para cobrar taxas|Para começar o pregão com um preço justo|Para vender ações do governo", 2, "Ele reúne as ofertas acumuladas antes de os negócios começarem."),
   V("Durante o leilão, cada oferta enviada vira negócio na mesma hora.", False, "As ofertas são registradas, e os negócios fecham juntos no fim."),
   E("Por que uma ação pode entrar em leilão no meio do dia?", "Porque o preço variou muito além do normal|Porque é hora do almoço|Porque a empresa pediu férias|Porque acabou o dinheiro da bolsa", 0, "A pausa dá tempo para outros participantes reagirem."),
   C("No leilão, busca-se o preço em que se negocia a maior ___.", "taxa|quantidade|notícia|empresa", 1, "Assim o maior número de ofertas é atendido."),
   P("Ligue o leilão ao momento.", "Abertura=Antes do pregão começar|Fechamento=No fim do pregão", "Os dois ajudam a formar preços de referência."))
_desafio()

# ------------------------------------------------------------------ 8. matemática financeira
_u("ux_matfin", "Matemática financeira", "🧮", "percent", "#7BD88F", "Juros, taxas, parcelas e o valor do dinheiro no tempo.")
_l("tempo", "O dinheiro no tempo", "⏱️", "moeda", INI, "enap_matfin bcb_calculadora",
   "R$ 100 hoje valem mais do que R$ 100 daqui a um ano. Por quê? Porque o dinheiro de hoje **pode render**.\n\n"
   "**Valor presente (VP):** quanto o dinheiro vale hoje.\n\n"
   "**Valor futuro (VF):** quanto ele vira depois de render.\n\n"
   "**Taxa:** a ponte entre os dois.\n\n"
   "**Exemplo (hipotético):** R$ 100 a 10% ao ano viram R$ 110 em um ano. Então, com essa taxa, R$ 110 daqui a um ano equivalem a R$ 100 hoje.\n\n"
   "**A regra de ouro:** nunca some ou compare valores de datas diferentes sem trazê-los para a mesma data.\n\n"
   "**Em uma frase:** dinheiro tem data, e a taxa leva de uma data para outra.",
   E("Por que receber hoje costuma ser melhor do que receber o mesmo valor daqui a um ano?", "Porque a nota estraga|Porque o ano pode não acabar|Porque o governo proíbe esperar|Porque o dinheiro de hoje pode render", 3, "Investido hoje, ele será maior daqui a um ano."),
   C("Quanto um valor de hoje se torna depois de render é o valor ___.", "atual|futuro|perdido|fixo", 1, "Valor presente é o de hoje; valor futuro é o de depois."),
   E("Hipotético: R$ 200 a 10% ao ano. Quanto em um ano?", "R$ 210|R$ 202|R$ 220|R$ 300", 2, "10% de 200 é 20; 200 + 20 = 220."),
   V("Somar uma parcela de hoje com uma do ano que vem, sem ajuste, dá o valor certo da dívida hoje.", False, "Os valores estão em datas diferentes. É preciso trazer a parcela futura para hoje."),
   P("Ligue a operação ao que ela faz.", "Capitalizar=Levar um valor para o futuro|Descontar=Trazer um valor para hoje", "Uma multiplica pelo fator de juros; a outra divide."))
_l("juros", "Juros simples e compostos", "📈", "grafico", INI, "enap_matfin bcb_caderno",
   "**Juros simples:** a taxa incide sempre sobre o valor **inicial**.\n\n"
   "**Juros compostos:** a taxa incide sobre o valor **acumulado**, com os juros anteriores.\n\n"
   "**Exemplo (hipotético):** R$ 1.000 a 10% ao mês, por 3 meses.\n"
   "- **Simples:** 100 + 100 + 100. Total: R$ 1.300.\n"
   "- **Composto:** 1.100, depois 1.210, depois R$ 1.331.\n\n"
   "**A diferença explode com o tempo:** no começo é pequena, e depois cresce cada vez mais.\n\n"
   "**Onde aparece:** a maior parte dos empréstimos e investimentos usa juros compostos.\n\n"
   "**Em uma frase:** no composto, os juros também rendem juros, para o bem e para o mal.",
   E("Nos juros simples, a taxa é aplicada sobre...", "o valor inicial|o valor acumulado|o maior valor do mês|o lucro do banco", 0, "Por isso o acréscimo é igual em todos os períodos."),
   E("Hipotético: R$ 1.000 a 10% ao mês, juros simples, 2 meses. Total?", "R$ 1.210|R$ 1.200|R$ 1.020|R$ 1.100", 1, "São R$ 100 por mês: 1.000 + 200 = 1.200. No composto seriam R$ 1.210."),
   V("Depois de um único período, juros simples e compostos dão o mesmo resultado.", True, "A diferença só aparece a partir do segundo período, quando há juros sobre juros."),
   C("No cartão atrasado, os juros compostos fazem a dívida crescer cada vez mais ___.", "devagar|barato|rápido|justa", 2, "Cada mês cobra juros também sobre os juros do mês anterior."),
   O("Hipotético, 10% ao mês compostos: coloque os saldos em ordem.", "R$ 2.000 (início)|R$ 2.200 (mês 1)|R$ 2.420 (mês 2)|R$ 2.662 (mês 3)", "Cada saldo é o anterior multiplicado por 1,10."))
_l("taxas", "Taxas equivalentes", "🔁", "percent", MED, "enap_matfin",
   "1% ao mês é a mesma coisa que 12% ao ano? **Não**, nos juros compostos.\n\n"
   "**Taxas equivalentes:** levam o mesmo valor ao mesmo resultado no mesmo prazo.\n\n"
   "**A conta:** 1% ao mês por 12 meses é 1,01 multiplicado por ele mesmo 12 vezes. Dá cerca de **12,68% ao ano**.\n\n"
   "**Por que é maior que 12%:** os juros de cada mês também rendem.\n\n"
   "**O erro comum:** multiplicar a taxa do mês por 12. Quanto maior a taxa, maior o erro.\n\n"
   "**Na prática:** antes de comparar um empréstimo e um investimento, coloque as duas taxas no **mesmo período**.\n\n"
   "**Em uma frase:** taxa sem prazo não diz nada, e mês não vira ano só multiplicando.",
   E("Nos juros compostos, 1% ao mês equivale a...", "exatamente 12% ao ano|menos de 12% ao ano|um pouco mais de 12% ao ano|1% ao ano", 2, "Dá cerca de 12,68% ao ano, porque os juros também rendem."),
   V("Nos juros simples, multiplicar a taxa do mês por 12 dá a taxa do ano.", True, "No regime simples, taxas proporcionais e equivalentes são iguais."),
   E("Qual comparação está correta?", "2% ao mês é menor que 10% ao ano|As duas são iguais|Não dá para comparar nunca|2% ao mês é bem maior que 10% ao ano", 3, "2% ao mês passa de 24% ao ano."),
   C("Antes de comparar duas taxas, coloque as duas no mesmo ___.", "período|banco|contrato|cofre", 0, "Mês com mês, ano com ano."),
   E("Uma dívida cobra 10% ao mês. Em um ano, a taxa equivalente é...", "120%|muito maior que 120%|100%|10%", 1, "Com juros sobre juros, passa de 200% ao ano. Por isso dívida cara cresce tão rápido."))
_l("real", "Taxa nominal e taxa real", "🛒", "carrinho", MED, "b3_juro_real enap_matfin",
   "Seu dinheiro rendeu 10%. Você ficou 10% mais rico? Só se os preços não subiram.\n\n"
   "**Taxa nominal:** o rendimento que aparece na tela.\n\n"
   "**Taxa real:** o que sobra depois da **inflação**.\n\n"
   "**Conta rápida:** nominal menos inflação. Com 10% de rendimento e 4% de inflação, sobram cerca de 6%.\n\n"
   "**Conta exata:** divida os fatores: 1,10 ÷ 1,04 = 1,0577, ou **5,77%**.\n\n"
   "**Pode ser negativa:** render 5% com inflação de 7% é perder poder de compra.\n\n"
   "**Em uma frase:** olhe a taxa real, porque é ela que diz se você consegue comprar mais.",
   E("A taxa real mostra...", "o ganho de poder de compra|o imposto pago|a taxa do banco|o rendimento na tela", 0, "Ela desconta o aumento dos preços."),
   E("Hipotético: rendimento de 8% e inflação de 8%. O ganho real foi de...", "16%|8%|1%|zero", 3, "O dinheiro cresceu no mesmo ritmo dos preços: compra o mesmo de antes."),
   V("A conta exata da taxa real divide os fatores, em vez de só subtrair.", True, "Subtrair é uma boa aproximação quando as taxas são baixas."),
   C("Se a inflação passa do rendimento, a taxa real é ___.", "alta|negativa|nominal|proibida", 1, "O saldo aumenta, mas compra menos coisas."),
   P("Ligue a situação ao resultado.", "Rende 10%, inflação 4%=Poder de compra sobe|Rende 5%, inflação 7%=Poder de compra cai", "O que vale é a comparação entre os dois números."))
_l("parcelas", "Parcelas: Price e SAC", "🏠", "predio", MED, "caixa_sac_price enap_matfin",
   "Toda parcela tem duas partes: **juros** (o aluguel do dinheiro) e **amortização** (o que diminui a dívida).\n\n"
   "**Tabela Price:** parcelas **iguais**. No começo, a maior parte é de juros.\n\n"
   "**SAC:** amortização **igual**. As parcelas começam maiores e vão **caindo**.\n\n"
   "**No total:** com a mesma taxa e o mesmo prazo, o SAC paga menos juros, porque a dívida cai mais rápido.\n\n"
   "**O outro lado:** a primeira parcela do SAC é mais pesada.\n\n"
   "**Dica:** adiantar parcelas do **fim** tira os juros que ainda viriam.\n\n"
   "**Em uma frase:** Price cabe melhor no começo; SAC custa menos no fim.",
   P("Ligue o sistema à característica.", "Sistema Price=Parcelas iguais|Sistema SAC=Parcelas que diminuem", "No SAC, o que é igual é a amortização."),
   E("O que é amortização?", "O seguro do contrato|A multa por atraso|O imposto da parcela|A parte da parcela que diminui a dívida", 3, "O resto da parcela é juros."),
   V("Com a mesma taxa e o mesmo prazo, o SAC costuma pagar menos juros no total.", True, "A dívida cai mais rápido, então os juros são cobrados sobre um valor menor."),
   E("Exemplo hipotético: dívida de R$ 1.000, juros de 2% ao mês, primeira parcela de R$ 120. Quanto diminui a dívida?", "R$ 120|R$ 100|R$ 20|R$ 140", 1, "Os juros são 2% de 1.000 = 20. Os outros 100 abatem a dívida."),
   C("Na Price, no começo do contrato, a maior parte da parcela é de ___.", "lucro|desconto|juros|entrada", 2, "Por isso a dívida cai devagar nos primeiros meses, em prazos longos."))
_l("vpl", "VPL e TIR", "🧭", "alvo", AVA, "enap_matfin",
   "Vale a pena investir em um projeto que devolve o dinheiro aos poucos? Duas medidas ajudam.\n\n"
   "**VPL (valor presente líquido):** traz para hoje tudo o que entra, por uma taxa mínima, e desconta o que foi investido.\n\n"
   "**Como ler:** VPL **positivo** rende mais que a taxa mínima. **Negativo** rende menos.\n\n"
   "**TIR (taxa interna de retorno):** a taxa que faz o VPL ser **zero**. Compare com a taxa mínima.\n\n"
   "**Exemplo (hipotético):** investir R$ 100 hoje e receber R$ 121 em 2 anos, com mínima de 10% ao ano. Trazendo para hoje: 121 ÷ 1,21 = 100. VPL zero, TIR de 10%.\n\n"
   "**Cuidado:** as duas dependem de previsões. Previsão errada, conta errada.\n\n"
   "**Em uma frase:** VPL diz quanto valor se cria hoje; TIR diz a que taxa.",
   E("VPL positivo indica que o projeto...", "não tem risco|rende acima da taxa mínima exigida|vai dar certo com certeza|já foi pago", 1, "Pelas previsões usadas. Se elas falharem, o resultado muda."),
   C("A TIR é a taxa que deixa o VPL igual a ___.", "cem|dez|zero|um", 2, "É o ponto em que as entradas, trazidas para hoje, empatam com o investimento."),
   E("Hipotético: investir R$ 100 e receber R$ 110 em um ano, com mínima de 10%. O VPL é...", "R$ 10|zero|negativo|R$ 110", 1, "110 ÷ 1,10 = 100. Menos os 100 investidos, dá zero."),
   V("Se a taxa mínima exigida sobe, o VPL do mesmo projeto diminui.", True, "Os valores futuros valem menos hoje. É um dos motivos de juros altos pesarem sobre ações."),
   O("Coloque em ordem o cálculo do VPL.", "Estimar as entradas futuras|Escolher a taxa mínima|Trazer cada entrada para hoje|Descontar o investimento", "O primeiro passo é o mais difícil, porque depende de previsão."))
_desafio()

# ------------------------------------------------------------------ 9. comportamento
_u("ux_comporta", "Economia comportamental", "🎭", "estrela", "#FF7AB6", "Por que decidimos mal com dinheiro, mesmo sabendo a conta certa.")
_l("perda", "Aversão à perda", "💔", "balanca", INI, "cvm_vieses",
   "Perder R$ 100 dói mais do que ganhar R$ 100 alegra. É a **aversão à perda**.\n\n"
   "**O que ela provoca:** a pessoa segura um investimento ruim só para não \"assumir o prejuízo\", ou arrisca ainda mais para recuperar.\n\n"
   "**O outro lado:** vender cedo demais o que está subindo, com medo de perder o ganho.\n\n"
   "**Como se defender:** defina **antes** o limite de perda e o motivo que faria você sair.\n\n"
   "**A pergunta que ajuda:** \"se eu não tivesse isto hoje, eu compraria agora?\"\n\n"
   "**Em uma frase:** a dor de perder empurra para decisões que aumentam a perda.",
   E("O que é aversão à perda?", "Medo de investir|Sentir a perda mais do que um ganho igual|Não gostar de perder no jogo|Evitar todo risco", 1, "O mesmo valor pesa mais quando é perda."),
   V("A aversão à perda pode levar alguém a arriscar mais para recuperar um prejuízo.", True, "Na tentativa de voltar ao zero, a pessoa aceita riscos que normalmente evitaria."),
   E("Qual atitude ajuda a se defender dela?", "Olhar o preço a cada minuto|Dobrar a aposta|Definir o limite de perda antes de entrar|Nunca vender nada", 2, "A decisão tomada com calma vale mais do que a tomada no susto."),
   C("Uma boa pergunta é: se eu não tivesse isto hoje, eu ___ agora?", "compraria|esqueceria|esconderia|contaria", 0, "Ela separa a decisão de hoje do preço que você pagou no passado."),
   E("Marta vende rápido o que sobe e segura o que cai. O que explica?", "Falta de tempo|Regra da bolsa|Excesso de informação|Medo de perder o ganho e de assumir a perda", 3, "Os dois comportamentos nascem do mesmo desconforto com a perda."))
_l("manada", "Efeito manada", "🐑", "estrela", INI, "cvm_vieses_consumidor cvm_vieses",
   "\"Todo mundo está comprando, então deve ser bom.\" Esse é o **efeito manada**.\n\n"
   "**Por que acontece:** seguir o grupo dá segurança, e ninguém quer ficar de fora.\n\n"
   "**O ciclo:** muita gente compra, o preço sobe, a alta atrai mais gente, até que faltam novos compradores.\n\n"
   "**Bolha:** quando o preço se afasta muito do valor, sustentado pela esperança de vender mais caro.\n\n"
   "**Sinais de alerta:** promessa de ganho fácil, pressa e \"não dá para perder\".\n\n"
   "**Como se defender:** escreva em uma frase o **seu** motivo para comprar. Se o motivo for \"os outros\", pare.\n\n"
   "**Em uma frase:** a multidão pode estar certa, mas isso não substitui o seu motivo.",
   E("O efeito manada é...", "investir em gado|seguir a maioria sem motivo próprio|comprar com desconto|estudar em grupo", 1, "A decisão vem do que os outros fazem, e não de uma análise."),
   O("Coloque em ordem a formação de uma bolha.", "O preço começa a subir|A alta atrai mais compradores|O preço se afasta do valor|Faltam compradores e o preço cai", "Ninguém sabe a hora exata da virada."),
   M("Quais são sinais de alerta?", "Promessa de ganho fácil|Pressa para decidir|Relatório com riscos explicados|\"Só você está de fora\"", [0, 1, 3], "Mostrar os riscos é bom sinal. Pressa e promessa, não."),
   V("Se muita gente comprou, o investimento é seguro.", False, "Popularidade não reduz o risco. Às vezes, até aumenta."),
   C("Antes de comprar, escreva o seu ___ em uma frase.", "nome|saldo|apelido|motivo", 3, "Se não houver um motivo seu, é o grupo decidindo por você."))
_l("afundado", "Custo afundado", "⚓", "cofre", MED, "cvm_vieses_consumidor usp_principios",
   "Você pagou o cinema e o filme é péssimo. Fica até o fim? O dinheiro **já foi**, ficando ou saindo.\n\n"
   "**Custo afundado:** o que já foi gasto e não volta.\n\n"
   "**A armadilha:** continuar só porque já gastou muito: na obra que não anda, no curso que não serve, na ação que não faz mais sentido.\n\n"
   "**O jeito certo de decidir:** compare só o que vem **daqui para a frente**: custo futuro e benefício futuro.\n\n"
   "**Um cuidado:** isso não quer dizer desistir sempre. Quer dizer decidir pelo futuro.\n\n"
   "**Em uma frase:** o passado ensina, mas não deve pagar a conta de novo.",
   E("Qual destes é um custo afundado?", "A parcela do mês que vem|O ingresso já pago e sem reembolso|O preço de um curso que você ainda não fez|O salário futuro", 1, "Já foi gasto e não volta, qualquer que seja a sua decisão."),
   V("Já ter gasto muito em um projeto é, sozinho, um bom motivo para continuar.", False, "O que importa é se o que falta gastar compensa o que ainda vem."),
   C("Para decidir se continua, compare custos e benefícios ___.", "passados|dos outros|futuros|secretos", 2, "Só o futuro muda com a sua decisão."),
   E("Caio pagou R$ 30 por uma ação que hoje vale R$ 20. O que deve pesar na decisão?", "O preço que ele pagou|A vontade de voltar aos R$ 30|O que o vizinho fez|O que ele espera da empresa a partir de agora", 3, "O mercado não sabe quanto ele pagou. O preço de compra não muda o futuro da empresa."),
   P("Ligue a frase ao tipo de raciocínio.", "Já investi demais para parar=Custo afundado|Daqui para a frente, compensa?=Decisão pelo futuro", "A segunda pergunta serve para continuar e também para parar."))
_desafio()

# ------------------------------------------------------------------ 10. teoria dos jogos
_u("ux_jogos", "Teoria dos jogos", "♟️", "alvo", "#8FA9FF", "Decidir quando o resultado depende do que o outro faz.")
_l("prisioneiro", "O dilema do prisioneiro", "🔒", "cofre", MED, "khan_nash",
   "Na **teoria dos jogos**, o seu resultado depende também da escolha do outro.\n\n"
   "**A história:** dois suspeitos são interrogados separados. Se os dois ficarem calados, a pena é pequena. Se um acusar e o outro calar, quem acusou sai livre. Se os dois acusarem, a pena é grande.\n\n"
   "**O que acontece:** pensando só em si, cada um acusa. E os dois terminam pior do que se tivessem calado.\n\n"
   "**Equilíbrio de Nash:** a situação em que ninguém melhora mudando **sozinho**.\n\n"
   "**No mundo real:** guerra de preços entre empresas, corrida de propaganda, pesca sem limite.\n\n"
   "**Em uma frase:** decisões boas para cada um podem dar um resultado ruim para todos.",
   E("O que define uma situação estudada pela teoria dos jogos?", "Haver sorteio|O resultado depender das escolhas de todos|Haver um tabuleiro|Um lado sempre perder", 1, "Cada um decide pensando no que o outro pode fazer."),
   C("No equilíbrio de Nash, ninguém melhora mudando ___.", "de país|de nome|sozinho|em grupo", 2, "Se todos mudassem juntos, o resultado até poderia ser melhor."),
   E("No dilema, por que os dois acabam acusando?", "Porque combinaram|Porque são obrigados|Porque erraram a conta|Porque acusar é melhor para cada um, seja qual for a escolha do outro", 3, "É a chamada estratégia dominante."),
   V("O equilíbrio de Nash é sempre o melhor resultado para todos.", False, "O dilema mostra o contrário: calar seria melhor para os dois."),
   P("Ligue o exemplo ao dilema.", "Guerra de preços=As duas empresas lucram menos|Pesca sem limite=O peixe acaba para todos", "Cada um tem motivo para avançar, e o grupo sai perdendo."))
_l("cooperar", "Por que cooperar compensa", "🔄", "estrela", AVA, "khan_nash cade_cartel",
   "Se trair compensa em uma rodada, por que tanta gente coopera? Porque a vida tem **muitas rodadas**.\n\n"
   "**Jogo repetido:** quem trai hoje pode ser punido amanhã. A reputação passa a valer dinheiro.\n\n"
   "**Regras e contratos:** mudam os prêmios e as punições, e assim mudam o jogo.\n\n"
   "**O lado ruim da cooperação:** o **cartel**, em que empresas combinam preços altos contra o consumidor. É **ilegal** no Brasil.\n\n"
   "**Por que cartéis tendem a rachar:** cada empresa ganha se baixar o preço escondida das outras. É o dilema de novo.\n\n"
   "**Em uma frase:** repetição, reputação e regras fazem a cooperação valer a pena.",
   E("O que muda quando o jogo se repete muitas vezes?", "Nada|O jogo vira sorteio|Ninguém mais escolhe|A reputação passa a pesar", 3, "Trair hoje pode custar os ganhos das próximas rodadas."),
   E("O que é um cartel?", "Empresas que combinam preços ou divisão do mercado|Um tipo de cartão|Uma empresa pública|Uma promoção", 0, "A combinação prejudica o consumidor e é ilegal."),
   V("Cada membro de um cartel tem motivo para trair a combinação.", True, "Baixar o preço escondido atrai os clientes dos outros, e isso enfraquece o acordo."),
   C("Contratos e multas mudam os ___ de cada escolha.", "nomes|resultados|dias|números de telefone", 1, "Se trair passa a custar caro, cooperar vira a melhor escolha."),
   P("Ligue a situação ao motivo da cooperação.", "Loja que atende o mesmo bairro há anos=Reputação|Contrato com multa=Regra", "Os dois tornam a traição menos atraente."))
_desafio()
