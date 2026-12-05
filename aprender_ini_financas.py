"""Aprender para iniciantes · FINANÇAS PESSOAIS — SÓ DADOS (regras em aprender_iniciante.py: um assunto por lição, sem conta, fonte e data
em cada pergunta). Sem valores em reais, porcentagens ou prazos: o que se ensina é conceito e hábito."""
from __future__ import annotations

V = "2026-12-05"

FONTES = {
    "bcb_superendividamento": ("Banco Central — É possível sair do superendividamento", "https://www.bcb.gov.br/pre/pef/port/folder_serie_II_%E9_possivel_sair_do_superendividamento.pdf"),
    "bcb_dividas": ("Banco Central — Como lidar com dívidas", "https://www.bcb.gov.br/pre/pef/port/folder_serie_ii_como_lidar_dividas.pdf"),
    "procon_vermelho": ("Procon-SP — 5 ações para quitar suas dívidas e sair do vermelho", "https://www.procon.sp.gov.br/wp-content/uploads/2021/02/5AcoesparaSairdoVermelho-fev2021.pdf"),
}


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

NOVAS = ["lb_para_onde", "lb_necessidades_desejos", "lb_habitos"]

AULAS = [
    dict(_A, id="ab_necessidades_desejos", titulo="Necessidades e desejos", min=3, fontes=["bcb_caderno"],
         iniciante="Todo gasto responde a uma **necessidade** (o que você precisa) ou a um **desejo** (o que você quer). Saber separar os dois é o começo do controle do dinheiro.\n\n"
                   "- **Necessidade:** moradia, comida, saúde, transporte para trabalhar.\n"
                   "- **Desejo:** o que melhora a vida, mas dá para adiar ou dispensar, como o modelo mais novo do celular ou um passeio extra.\n\n"
                   "O Banco Central ensina que o dinheiro deve primeiro **atender às necessidades** e, na medida do possível, também pode atender aos desejos. "
                   "Os desejos não são proibidos: eles só precisam **caber no orçamento**.\n\n"
                   "**Exemplo do dia a dia:** Bruno precisa de um celular para trabalhar, e isso é necessidade. Mas ele quer o modelo mais caro, e isso é desejo. "
                   "Ele escolheu um modelo que atende ao trabalho e guardou a diferença para uma viagem.\n\n"
                   "**Na prática:** antes de comprar, pergunte-se: eu preciso ou eu quero? E, se quero, cabe agora?\n\n"
                   "**Em uma frase:** primeiro as necessidades, depois os desejos que cabem no orçamento."),
    dict(_A, id="ab_habitos", titulo="Hábitos financeiros", min=3, fontes=["bcb_caderno"],
         iniciante="Quem controla bem o dinheiro quase nunca depende de força de vontade: depende de **hábitos**.\n\n"
                   "**Alguns hábitos que ajudam:**\n"
                   "- **Anotar** o que entra e o que sai.\n"
                   "- **Planejar o consumo** antes de comprar, em vez de decidir no calor do momento.\n"
                   "- **Guardar** uma parte assim que o dinheiro chega.\n"
                   "- **Revisar** o orçamento de tempos em tempos.\n\n"
                   "**Por que planejar:** o Banco Central lembra que fatores de fora, como propaganda e promoções, e vieses de comportamento influenciam as decisões de compra. "
                   "Quem planeja antes decide com mais calma.\n\n"
                   "**Exemplo do dia a dia:** Letícia faz uma lista do que precisa comprar antes de ir ao mercado. Resultado: compra o que planejou e se deixa levar menos pelas ofertas.\n\n"
                   "**Em uma frase:** bons hábitos, como anotar, planejar e guardar, valem mais do que decisões de última hora."),
    # ------------------------------------------------------------------ reescritas
    dict(_A, id="ab_r_salario", titulo="Organizar o salário", min=3, fontes=["bcb_caderno"],
         iniciante="Organizar o salário é decidir **para onde cada parte do dinheiro vai antes de gastar**, e não descobrir no fim do mês para onde ele foi.\n\n"
                   "**Passo a passo:**\n"
                   "1. Saiba quanto entra de verdade.\n"
                   "2. Separe primeiro as **contas fixas**, como moradia, luz e transporte.\n"
                   "3. Separe uma parte para **guardar logo que o dinheiro chega**. O Banco Central ensina a poupar assim que a renda entra, e não a esperar sobrar.\n"
                   "4. O que sobra é para o dia a dia e o lazer.\n\n"
                   "**Exemplo do dia a dia:** Ana usa uma conta ou caixinha separada para cada destino: contas fixas, reserva e dia a dia. Assim, o dinheiro de cada coisa não se mistura.\n\n"
                   "**Em uma frase:** primeiro as contas e o que guardar, depois o resto: nessa ordem, o dinheiro rende mais."),
    dict(_A, id="ab_r_despesas", titulo="Controle de despesas", min=3, fontes=["bcb_caderno"],
         iniciante="Controlar despesas é **anotar o que sai** e separar por tipo, para decidir o que dá para reduzir.\n\n"
                   "**Os tipos de despesa:**\n"
                   "- **Fixas:** quase iguais todo mês.\n"
                   "- **Variáveis:** mudam conforme o consumo, como luz, água e mercado.\n"
                   "- **Eventuais:** aparecem só em alguns meses, como impostos, seguros e matrícula escolar.\n\n"
                   "**Por que anotar:** sem anotar, a gente acha que gastou menos do que gastou. O registro mostra para onde o dinheiro vai de verdade.\n\n"
                   "**Na prática:** use o aplicativo do banco, uma planilha ou um caderno. O melhor método é o que você consegue manter.\n\n"
                   "**Exemplo do dia a dia:** João anotou por um mês e viu que o delivery pesava mais do que o mercado. Reduziu o delivery e sobrou dinheiro para a reserva.\n\n"
                   "**Em uma frase:** anote e separe os gastos por tipo: só assim dá para saber onde cortar."),
    dict(_A, id="ab_r_orcamento", titulo="Orçamento mensal", min=3, fontes=["bcb_caderno"],
         iniciante="O **orçamento** é o plano do mês: o que vai entrar e o que vai sair, **feito antes do mês começar**.\n\n"
                   "**Como montar:**\n"
                   "1. Liste o que vai **entrar**.\n"
                   "2. Liste as despesas **fixas**.\n"
                   "3. Estime as **variáveis** pelo que gastou nos meses anteriores.\n"
                   "4. Reserve uma parte para **objetivos**.\n"
                   "5. Confira: a conta fecha? A meta é **gastar menos do que entra**.\n\n"
                   "**Se não fechar:** corte antes de gastar, e não depois.\n\n"
                   "**Por que ele serve:** o orçamento é uma ferramenta para entender os próprios hábitos de consumo e escolher o que realmente importa.\n\n"
                   "**Exemplo do dia a dia:** Carla montou o orçamento do mês e viu que as despesas passavam do que entrava. Cortou um gasto antes do mês começar e fechou a conta.\n\n"
                   "**Em uma frase:** orçamento é o plano que garante que o mês termina com a conta fechada."),
    dict(_A, id="ab_r_reserva", titulo="Reserva de emergência", min=3, fontes=["bcb_caderno"],
         iniciante="A **reserva de emergência** é um dinheiro guardado **só para imprevistos**: um conserto, um problema de saúde, um período sem renda.\n\n"
                   "**Para que serve:** o Banco Central a apresenta como fundamental para realizar sonhos, se proteger de eventos inesperados e ter mais tranquilidade hoje e no futuro.\n\n"
                   "**O que a reserva evita:** precisar de empréstimo ou de rotativo do cartão quando algo dá errado, o que aumenta o problema com juros.\n\n"
                   "**Regra de uso:** a reserva é **só para emergências**. Uma viagem ou uma compra planejada não é emergência.\n\n"
                   "**Exemplo do dia a dia:** Marta teve de trocar o freezer de casa de uma hora para outra. Como tinha reserva, pagou sem pegar empréstimo.\n\n"
                   "**Em uma frase:** a reserva de emergência protege você dos imprevistos sem precisar de dívida."),
    dict(_A, id="ab_r_metas", titulo="Metas financeiras", min=3, fontes=["bcb_caderno"],
         iniciante="Uma **meta financeira** é transformar um **sonho em projeto**: algo que você quer, com um objetivo claro e um plano para chegar lá.\n\n"
                   "**Como definir:**\n"
                   "- Escolha **o que** você quer (uma viagem, uma reforma, a reserva de emergência).\n"
                   "- Defina **até quando**.\n"
                   "- Defina **quanto precisa guardar por mês** para chegar lá.\n"
                   "- **Acompanhe** o avanço.\n\n"
                   "**Por que funciona:** sem meta, o dinheiro some em gastos pequenos. Com meta, cada real guardado tem um destino.\n\n"
                   "**Exemplo do dia a dia:** Diego quer viajar daqui a um ano. Ele definiu o valor da viagem, dividiu pelos meses e passou a guardar todo mês.\n\n"
                   "**Em uma frase:** meta é um sonho com objetivo, prazo e plano, e é isso que mantém você guardando."),
    dict(_A, id="ab_r_div_mapa", titulo="Entendendo as dívidas", min=3, fontes=["bcb_superendividamento", "bcb_dividas"],
         iniciante="Para sair de uma dívida, o primeiro passo é **enxergar todas**.\n\n"
                   "**Faça um mapa:** para cada dívida, anote **quanto você deve**, **qual é o prazo** e **quais são os juros**. O Banco Central recomenda esse mapeamento e evitar contrair novas dívidas.\n\n"
                   "**Priorize as mais caras:** pague primeiro as dívidas com **juros mais altos**. O cheque especial e o rotativo do cartão costumam estar entre elas.\n\n"
                   "**Por que mapear:** quem não sabe o que deve toma decisões piores. Com o mapa, é possível negociar com mais clareza.\n\n"
                   "**Exemplo do dia a dia:** Sérgio listou as dívidas e viu que a do cartão tinha os maiores juros. Concentrou o esforço nela primeiro.\n\n"
                   "**Em uma frase:** liste todas as dívidas com valores, prazos e juros, e comece pagando a mais cara."),
    dict(_A, id="ab_r_div_negociar", titulo="Negociar e trocar dívidas", min=3, fontes=["bcb_superendividamento", "procon_vermelho"],
         iniciante="Dívida pode ser **negociada**. O credor, em geral, prefere receber de um jeito diferente do que não receber.\n\n"
                   "**Como negociar:**\n"
                   "- Procure o credor **antes de a dívida crescer**.\n"
                   "- Peça **redução de juros** ou um novo prazo. Uma proposta que não reduz juros costuma não ajudar.\n"
                   "- Aceite só uma parcela que **caiba no orçamento**.\n\n"
                   "**Trocar uma dívida cara por uma mais barata:** o Banco Central indica trocar dívidas de juros altos por outras com juros menores, e a portabilidade de crédito pode ajudar a buscar melhores condições. "
                   "O Procon-SP lembra de ter cuidado com os encargos da nova dívida.\n\n"
                   "**Exemplo do dia a dia:** Lia negociou a dívida do cartão e conseguiu juros menores e uma parcela que cabia no orçamento.\n\n"
                   "**Em uma frase:** negocie cedo, peça juros menores e só aceite parcela que caiba."),
    dict(_A, id="ab_r_div_nunca_mais", titulo="Para não voltar às dívidas", min=3, fontes=["bcb_superendividamento", "bcb_caderno"],
         iniciante="Sair da dívida é só metade do caminho: a outra metade é **não voltar**.\n\n"
                   "**O que ajuda:**\n"
                   "- **Reservar** uma parte da renda para imprevistos.\n"
                   "- **Evitar novas dívidas** enquanto as antigas não acabam.\n"
                   "- **Manter o orçamento** em dia, gastando menos do que entra.\n"
                   "- **Cuidar do uso do crédito**, deixando o cartão e o cheque especial para o que realmente precisa.\n\n"
                   "**Por que as dívidas voltam:** quando algo inesperado acontece e não há reserva, o crédito vira a saída, e os juros trazem o problema de volta.\n\n"
                   "**Exemplo do dia a dia:** depois de quitar as dívidas, Paulo passou a guardar um pouco todo mês e a usar o cartão só dentro do orçamento.\n\n"
                   "**Em uma frase:** reserva, orçamento e uso consciente do crédito evitam que a dívida volte."),
    dict(_A, id="ab_r_juros", titulo="Juros compostos", min=3, fontes=["bcb_caderno", "bcb_glossario"],
         iniciante="**Juros compostos** são **juros que rendem juros**. A cada período, os juros são somados ao valor, e no período seguinte os juros passam a incidir sobre esse total maior.\n\n"
                   "**O efeito:** com o tempo, o valor cresce cada vez mais rápido. Isso vale nos dois sentidos.\n\n"
                   "- **A seu favor:** quem investe e deixa o dinheiro render vê o ganho crescer.\n"
                   "- **Contra você:** quem deixa uma dívida cara crescer vê o valor devido aumentar rápido, como no rotativo do cartão.\n\n"
                   "**A lição principal:** o tempo é o maior aliado de quem poupa e o maior inimigo de quem deve.\n\n"
                   "**Exemplo do dia a dia:** Vera começou a guardar cedo e deixou o dinheiro render. Já seu irmão deixou a dívida do cartão se arrastar, e o saldo devedor só crescia.\n\n"
                   "**Em uma frase:** juros compostos são juros sobre juros: aumentam o ganho de quem poupa e o peso de quem deve."),
    dict(_A, id="ab_r_plano", titulo="Planejamento de longo prazo", min=3, fontes=["bcb_caderno"],
         iniciante="**Planejar a longo prazo** é pensar no dinheiro que você vai precisar daqui a **muitos anos**: a casa, os estudos dos filhos, a aposentadoria.\n\n"
                   "**Como começar:**\n"
                   "- Liste os sonhos de **curto, médio e longo prazo**.\n"
                   "- Transforme cada um em **meta**, com objetivo e prazo.\n"
                   "- Faça da **poupança** um hábito: guarde todo mês, mesmo que pouco.\n"
                   "- **Revise o plano** de tempos em tempos, porque a vida muda.\n\n"
                   "**Por que começar cedo:** quanto antes você começa, mais tempo o dinheiro tem para render e menos você precisa guardar por mês.\n\n"
                   "**Exemplo do dia a dia:** Olga fez uma lista com sonhos de curto, médio e longo prazo e começou a guardar para cada um. Todo ano, revisa o plano.\n\n"
                   "**Em uma frase:** planejar o longo prazo é transformar sonhos em metas, guardar todo mês e revisar o plano."),
]

LICOES = [
    dict(id="lb_necessidades_desejos", unidade="ub_fin", titulo="Necessidades e desejos", icone="⚖️", aula="ab_necessidades_desejos", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="Qual destes gastos é uma necessidade?",
           opcoes=["Aluguel da moradia", "Passeio extra no fim de semana", "Modelo mais novo do celular", "Assinatura de mais um serviço de vídeo"], correta=0,
           explicacao="Necessidade é o que você precisa para viver e trabalhar, como a moradia. Os outros são desejos: melhoram a vida, mas dá para adiar ou dispensar."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Qual é a ordem recomendada para usar o dinheiro?",
           opcoes=["Primeiro as necessidades, e depois os desejos que couberem", "Primeiro os desejos", "Só os desejos", "Só guardar tudo, sem gastar"], correta=0,
           explicacao="O dinheiro deve atender às necessidades e, na medida do possível, também aos desejos."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Ter desejos é errado: quem controla bem o dinheiro nunca gasta com eles.", correta=False,
           explicacao="Desejos não são proibidos. O importante é que caibam no orçamento depois das necessidades."),
        _q(["bcb_caderno"], tipo="completar", pergunta="Antes de comprar algo, pergunte-se: eu ___ ou eu quero?",
           opcoes=["preciso", "ganhei", "mereço", "esqueci"], correta=0,
           explicacao="A pergunta ajuda a separar necessidade de desejo e evita a compra por impulso."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Bruno precisa de um celular para trabalhar, mas quer o modelo mais caro. O que ele pode fazer?",
           opcoes=["Escolher um que atenda ao trabalho e guardar a diferença", "Comprar o mais caro no crédito", "Não comprar celular", "Pedir empréstimo"], correta=0,
           explicacao="Atender à necessidade com uma escolha que cabe no orçamento, e usar a diferença para um objetivo, é o equilíbrio."),
    ]),
    dict(id="lb_habitos", unidade="ub_fin", titulo="Hábitos financeiros", icone="🔁", aula="ab_habitos", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="Qual destes é um hábito financeiro saudável?",
           opcoes=["Anotar o que entra e o que sai", "Decidir tudo na hora da compra", "Esconder as contas", "Gastar antes de olhar o saldo"], correta=0,
           explicacao="Anotar mostra a realidade e é a base de qualquer controle."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Propaganda e promoções podem influenciar as nossas decisões de compra.", correta=True,
           explicacao="O Banco Central lembra que fatores externos e vieses de comportamento influenciam o consumo. Planejar antes ajuda a decidir com calma."),
        _q(["bcb_caderno"], tipo="completar", pergunta="Planejar o consumo antes de comprar ajuda a decidir com mais ___.",
           opcoes=["calma", "pressa", "sorte", "desconto"], correta=0,
           explicacao="Quem planeja antes decide sem a pressão do momento."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Por que fazer uma lista antes de ir ao mercado?",
           opcoes=["Para comprar o que planejou e se deixar levar menos por ofertas", "Para gastar mais", "Porque o mercado exige", "Para esquecer o orçamento"], correta=0,
           explicacao="A lista é um exemplo de planejamento: reduz as compras por impulso."),
        _q(["bcb_caderno"], tipo="ordenar", pergunta="Coloque na ordem um hábito financeiro completo.",
           itens=["Anotar o que entra e sai", "Planejar o que vai comprar", "Guardar uma parte logo que o dinheiro chega", "Revisar o orçamento depois"],
           explicacao="Anotar, planejar, guardar e revisar formam um ciclo que se repete todo mês."),
    ]),
]

REESCRITAS = {
    "lf_salario": dict(aula="ab_r_salario", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="O que significa \"pagar-se primeiro\"?",
           opcoes=["Separar a parte de guardar logo que o dinheiro chega", "Gastar com lazer antes das contas", "Pagar só o que sobrou", "Guardar só no fim do ano"], correta=0,
           explicacao="Guardar logo no começo do mês funciona melhor do que esperar sobrar, porque quase nunca sobra."),
        _q(["bcb_caderno"], tipo="ordenar", pergunta="Coloque na ordem a organização do salário.",
           itens=["Saber quanto entra de verdade", "Separar as contas fixas", "Guardar a parte dos objetivos", "Usar o resto no dia a dia"],
           explicacao="Primeiro saber quanto entra, depois garantir as contas e os objetivos, e só então gastar com o resto."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Manter todo o dinheiro misturado numa só conta ajuda a ver para onde ele vai.", correta=False,
           explicacao="Separar o dinheiro por destino ajuda a ver o que é de cada coisa. Misturado, ele some sem a gente perceber."),
        _q(["bcb_caderno"], tipo="completar", pergunta="O dinheiro que sobra depois das contas e da parte guardada é para o ___.",
           opcoes=["dia a dia e o lazer", "aluguel", "imposto", "empréstimo"], correta=0,
           explicacao="Depois de garantir contas e objetivos, o resto pode ser usado no dia a dia e no lazer."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Ana separa o dinheiro por destino, em caixinhas diferentes. Qual é a vantagem?",
           opcoes=["Cada parte do dinheiro tem um destino e não se mistura", "Gasta mais", "Perde o controle", "Paga mais juros"], correta=0,
           explicacao="Separar por destino evita gastar o que era de outra coisa."),
    ]),
    "lf_despesas": dict(aula="ab_r_despesas", exercicios=[
        _q(["bcb_caderno"], tipo="pares", pergunta="Ligue cada tipo de despesa ao seu exemplo.",
           pares=[("Fixa", "Aluguel, quase igual todo mês"), ("Variável", "Conta de luz ou água, muda conforme o consumo"), ("Eventual", "Imposto, seguro ou matrícula, só em alguns meses")],
           explicacao="Separar as despesas nesses três tipos ajuda a lembrar das eventuais, que costumam pegar a pessoa de surpresa."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Por que anotar as despesas?",
           opcoes=["Porque sem anotar a gente acha que gastou menos do que gastou", "Para pagar menos imposto", "Para o banco ver", "Para ganhar mais juros"], correta=0,
           explicacao="O registro mostra para onde o dinheiro vai de verdade e permite decidir onde cortar."),
        _q(["bcb_caderno"], tipo="vf", pergunta="O melhor método para controlar despesas é o que você consegue manter.", correta=True,
           explicacao="Aplicativo, planilha ou caderno: o melhor é aquele que você realmente usa todo mês."),
        _q(["bcb_caderno"], tipo="completar", pergunta="Despesas que mudam conforme o consumo são chamadas de ___.",
           opcoes=["variáveis", "fixas", "eventuais", "extras"], correta=0,
           explicacao="Luz, água e mercado variam conforme o uso, por isso são variáveis."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="João anotou por um mês e viu que o delivery pesava muito. O que ele pode fazer?",
           opcoes=["Reduzir o delivery e usar a diferença para a reserva", "Aumentar o delivery", "Parar de anotar", "Esconder a conta"], correta=0,
           explicacao="Depois de enxergar o gasto, dá para decidir o que reduzir e para onde mandar a diferença."),
    ]),
    "lf_orcamento": dict(aula="ab_r_orcamento", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="O que é o orçamento mensal?",
           opcoes=["O plano do mês: o que vai entrar e o que vai sair, feito antes do mês começar", "O extrato do banco", "Uma lista do que já foi gasto", "Uma conta de investimento"], correta=0,
           explicacao="Orçamento é planejamento. Ele é feito antes do mês começar, e não depois."),
        _q(["bcb_caderno"], tipo="ordenar", pergunta="Coloque na ordem os passos para montar o orçamento.",
           itens=["Listar o que vai entrar", "Listar as despesas fixas", "Estimar as despesas variáveis", "Conferir se a conta fecha"],
           explicacao="Primeiro saber o que entra, depois as despesas, e por fim conferir se a conta fecha."),
        _q(["bcb_caderno"], tipo="vf", pergunta="A meta do orçamento é gastar menos do que entra.", correta=True,
           explicacao="Gastar menos do que se recebe cria a sobra, que permite guardar e realizar planos."),
        _q(["bcb_caderno"], tipo="completar", pergunta="Se a conta do orçamento não fecha, corte ___ de gastar.",
           opcoes=["antes", "depois", "nunca", "só no fim do ano"], correta=0,
           explicacao="Ajustar antes evita descobrir o problema só quando o dinheiro já acabou."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Carla montou o orçamento e viu que as despesas passavam do que entrava. O que fazer?",
           opcoes=["Cortar um gasto antes do mês começar", "Pedir empréstimo", "Ignorar", "Usar o cheque especial"], correta=0,
           explicacao="Ajustar o plano antes de gastar é a função do orçamento."),
    ]),
    "l_reserva": dict(aula="ab_r_reserva", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="Para que serve a reserva de emergência?",
           opcoes=["Para imprevistos, como um conserto, um problema de saúde ou um período sem renda", "Para comprar presentes", "Para viajar", "Para pagar o aluguel de toda a vida"], correta=0,
           explicacao="A reserva protege você dos imprevistos sem precisar de dívida."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Uma viagem planejada é um bom motivo para usar a reserva de emergência.", correta=False,
           explicacao="A reserva é só para emergências. Viagem planejada é um objetivo, que deve ter a sua própria meta."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="O que a reserva ajuda a evitar?",
           opcoes=["Precisar de empréstimo ou de rotativo quando algo dá errado", "Ter dinheiro guardado", "Pagar as contas em dia", "Receber salário"], correta=0,
           explicacao="Sem reserva, o crédito vira a saída, e os juros trazem o problema de volta."),
        _q(["bcb_caderno"], tipo="completar", pergunta="A reserva de emergência traz mais ___ para o dia a dia.",
           opcoes=["tranquilidade", "dívidas", "juros", "gastos"], correta=0,
           explicacao="Saber que existe um dinheiro para os imprevistos dá mais segurança no dia a dia."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Marta teve de trocar o freezer de uma hora para outra. Como a reserva ajudou?",
           opcoes=["Ela pagou sem pegar empréstimo", "Ela ganhou um freezer novo de graça", "Ela pagou mais juros", "Ela adiou para sempre"], correta=0,
           explicacao="A reserva existe justamente para esses casos: o imprevisto é pago sem recorrer a dívidas."),
    ]),
    "lf_metas": dict(aula="ab_r_metas", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="O que é uma meta financeira?",
           opcoes=["Um sonho transformado em projeto, com objetivo, prazo e plano", "Um desejo sem prazo", "Uma dívida", "Um empréstimo"], correta=0,
           explicacao="Meta é um sonho com objetivo claro e um plano para chegar lá."),
        _q(["bcb_caderno"], tipo="ordenar", pergunta="Coloque na ordem como definir uma meta.",
           itens=["Escolher o que você quer", "Definir até quando", "Definir quanto guardar por mês", "Acompanhar o avanço"],
           explicacao="Objetivo, prazo, valor mensal e acompanhamento formam o plano completo."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Sem meta, o dinheiro tende a sumir em gastos pequenos.", correta=True,
           explicacao="Com meta, cada real guardado tem um destino e fica mais fácil resistir ao gasto pequeno."),
        _q(["bcb_caderno"], tipo="completar", pergunta="Uma boa meta tem objetivo, ___ e plano.",
           opcoes=["prazo", "sorte", "dívida", "desconto"], correta=0,
           explicacao="O prazo transforma o sonho em algo concreto, com data para acontecer."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Diego quer viajar daqui a um ano. Qual é o melhor caminho?",
           opcoes=["Definir o valor, dividir pelos meses e guardar todo mês", "Esperar sobrar dinheiro", "Pedir empréstimo no fim", "Esquecer a viagem"], correta=0,
           explicacao="Dividir a meta pelo número de meses transforma o sonho em uma ação mensal."),
    ]),
    "lf_div_mapa": dict(aula="ab_r_div_mapa", exercicios=[
        _q(["bcb_superendividamento"], tipo="escolha", pergunta="Qual é o primeiro passo para sair das dívidas?",
           opcoes=["Listar todas, com valor, prazo e juros", "Fazer mais uma dívida", "Ignorar", "Esperar a dívida prescrever"], correta=0,
           explicacao="O Banco Central recomenda mapear valores, prazos e juros de cada dívida."),
        _q(["bcb_superendividamento", "bcb_dividas"], tipo="escolha", pergunta="Qual dívida deve ser paga primeiro?",
           opcoes=["A que tem os juros mais altos", "A mais antiga", "A de menor valor sempre", "A do amigo"], correta=0,
           explicacao="Priorizar as dívidas mais caras reduz o custo total e ajuda a sair mais rápido."),
        _q(["bcb_dividas"], tipo="vf", pergunta="Cheque especial e rotativo do cartão costumam ter juros altos.", correta=True,
           explicacao="Estão entre as dívidas mais caras, e vale a pena trocá-las por dívidas mais baratas."),
        _q(["bcb_superendividamento"], tipo="completar", pergunta="Enquanto está pagando uma dívida, evite contrair ___ dívidas.",
           opcoes=["novas", "antigas", "baratas", "pequenas"], correta=0,
           explicacao="Novas dívidas aumentam o problema. O primeiro passo é parar de somar."),
        _q(["bcb_superendividamento"], tipo="escolha", pergunta="Sérgio listou as dívidas e viu que a do cartão tinha os maiores juros. O que ele deve fazer?",
           opcoes=["Concentrar o esforço nela primeiro", "Pagar a de menor juros primeiro", "Ignorar a do cartão", "Pegar mais crédito"], correta=0,
           explicacao="Pagar primeiro a dívida mais cara é o jeito mais eficiente de reduzir o custo total."),
    ]),
    "lf_div_negociar": dict(aula="ab_r_div_negociar", exercicios=[
        _q(["bcb_superendividamento", "procon_vermelho"], tipo="escolha", pergunta="Quando procurar o credor para negociar?",
           opcoes=["O quanto antes, antes de a dívida crescer", "Só depois de dois anos", "Nunca", "Só quando já tiver cobrança judicial"], correta=0,
           explicacao="Quanto antes, melhor: a dívida cresce com juros e as condições costumam ser mais favoráveis no início."),
        _q(["bcb_superendividamento"], tipo="vf", pergunta="Uma proposta de renegociação que não reduz os juros costuma ajudar pouco.", correta=True,
           explicacao="Reduzir juros é o que realmente diminui o custo. Compare a proposta antes de aceitar."),
        _q(["bcb_superendividamento", "procon_vermelho"], tipo="escolha", pergunta="Qual parcela aceitar numa renegociação?",
           opcoes=["A que cabe no orçamento", "A menor possível, sempre", "A maior, para acabar logo", "Qualquer uma, sem olhar"], correta=0,
           explicacao="Se a parcela não cabe, a dívida volta. A parcela precisa caber no orçamento."),
        _q(["bcb_superendividamento"], tipo="completar", pergunta="Trocar uma dívida cara por outra mais ___ pode ajudar.",
           opcoes=["barata", "cara", "longa", "antiga"], correta=0,
           explicacao="Trocar uma dívida de juros altos por outra de juros menores diminui o custo total."),
        _q(["procon_vermelho"], tipo="escolha", pergunta="Lia negociou a dívida do cartão e conseguiu juros menores. O que ela deve conferir antes de assinar?",
           opcoes=["Se a parcela cabe no orçamento e quais são os encargos", "Só o nome do banco", "A cor do contrato", "Nada, é só assinar"], correta=0,
           explicacao="O Procon-SP lembra de ter cuidado com os encargos da nova dívida."),
    ]),
    "lf_div_nunca_mais": dict(aula="ab_r_div_nunca_mais", exercicios=[
        _q(["bcb_superendividamento"], tipo="escolha", pergunta="O que ajuda a não voltar para as dívidas?",
           opcoes=["Ter uma reserva para imprevistos", "Usar o cartão sem controle", "Não olhar o extrato", "Esconder as contas"], correta=0,
           explicacao="Com reserva, o imprevisto não vira dívida nova."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Manter o orçamento em dia, gastando menos do que entra, ajuda a evitar novas dívidas.", correta=True,
           explicacao="O orçamento é a base: quem gasta menos do que ganha não precisa de crédito para o dia a dia."),
        _q(["bcb_superendividamento"], tipo="completar", pergunta="Enquanto as dívidas antigas não acabam, evite novas ___.",
           opcoes=["dívidas", "economias", "reservas", "metas"], correta=0,
           explicacao="Somar dívidas novas às antigas prolonga o problema."),
        _q(["bcb_superendividamento"], tipo="escolha", pergunta="Por que as dívidas costumam voltar?",
           opcoes=["Quando algo inesperado acontece e não há reserva, o crédito vira a saída", "Porque o banco manda", "Porque o salário aumenta", "Porque a dívida some e volta sozinha"], correta=0,
           explicacao="Sem reserva, o crédito caro vira a saída, e os juros trazem a dívida de volta."),
        _q(["bcb_superendividamento", "bcb_caderno"], tipo="escolha", pergunta="Depois de quitar as dívidas, Paulo passou a guardar um pouco todo mês. Qual é o efeito?",
           opcoes=["Ele cria uma reserva e fica menos exposto a novas dívidas", "Ele gasta mais", "Ele volta ao rotativo", "Ele perde o controle"], correta=0,
           explicacao="Guardar todo mês forma a reserva que protege dos imprevistos."),
    ]),
    "l_juros": dict(aula="ab_r_juros", exercicios=[
        _q(["bcb_caderno", "bcb_glossario"], tipo="escolha", pergunta="O que são juros compostos?",
           opcoes=["Juros que rendem juros", "Juros que nunca mudam", "Um tipo de imposto", "Um desconto do banco"], correta=0,
           explicacao="A cada período, os juros são somados ao valor, e no período seguinte passam a incidir sobre esse total maior."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Os juros compostos podem trabalhar a seu favor ou contra você.", correta=True,
           explicacao="A seu favor, em quem poupa e investe. Contra você, em quem deixa uma dívida cara crescer."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Por que uma dívida do cartão pode crescer rápido?",
           opcoes=["Porque os juros são cobrados sobre o saldo que já inclui juros", "Porque o banco esquece de cobrar", "Porque o cartão não cobra juros", "Porque a dívida é sempre pequena"], correta=0,
           explicacao="Quando os juros se acumulam sobre o saldo, o valor devido cresce cada vez mais rápido."),
        _q(["bcb_caderno"], tipo="completar", pergunta="O tempo é o maior aliado de quem ___.",
           opcoes=["poupa", "deve", "gasta", "adia"], correta=0,
           explicacao="Quem poupa cedo dá mais tempo para os juros compostos trabalharem."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Vera começou a guardar cedo e deixou o dinheiro render. Qual é o efeito dos juros compostos?",
           opcoes=["O ganho cresce cada vez mais com o tempo", "O valor encolhe", "O dinheiro fica parado", "Ela paga imposto dobrado"], correta=0,
           explicacao="Com o tempo, os juros sobre juros fazem o dinheiro crescer em ritmo cada vez maior."),
    ]),
    "lf_plano": dict(aula="ab_r_plano", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="O que é planejar o longo prazo?",
           opcoes=["Pensar no dinheiro que será preciso daqui a muitos anos, como casa e aposentadoria", "Planejar só o mês", "Gastar tudo agora", "Esperar para ver"], correta=0,
           explicacao="O planejamento de longo prazo prepara o dinheiro para grandes objetivos que levam anos."),
        _q(["bcb_caderno"], tipo="ordenar", pergunta="Coloque na ordem como começar um plano.",
           itens=["Listar os sonhos de curto, médio e longo prazo", "Transformar cada um em meta", "Guardar todo mês", "Revisar o plano de tempos em tempos"],
           explicacao="Listar, transformar em meta, guardar e revisar formam um plano que acompanha a vida."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Começar cedo ajuda, porque o dinheiro tem mais tempo para render.", correta=True,
           explicacao="Quanto antes você começa, mais tempo os juros trabalham e menos você precisa guardar por mês."),
        _q(["bcb_caderno"], tipo="completar", pergunta="É importante ___ o plano de tempos em tempos, porque a vida muda.",
           opcoes=["revisar", "esquecer", "esconder", "apagar"], correta=0,
           explicacao="Revisar permite ajustar metas e valores às mudanças de renda, família e objetivos."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Olga fez uma lista de sonhos de curto, médio e longo prazo. Qual é o próximo passo?",
           opcoes=["Transformar cada sonho numa meta e começar a guardar", "Esperar o dinheiro aparecer", "Esquecer os de longo prazo", "Gastar tudo primeiro"], correta=0,
           explicacao="Transformar o sonho em meta, com prazo e valor mensal, dá o primeiro passo concreto."),
    ]),
}
