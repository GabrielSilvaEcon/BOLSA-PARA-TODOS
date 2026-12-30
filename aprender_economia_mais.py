"""Aprender · ECONOMIA: o cartão de abertura e as perguntas de prática de cada lição, e o Desafio que fecha cada trilha.

MAIS[lição] = (cartão curto que abre a lição, [3 perguntas: montar a regra, dia a dia, causa e efeito]).
DESAFIOS[trilha] = (fontes, [10 perguntas misturadas]). As manchetes são inventadas e ditas como tal."""
from __future__ import annotations

from aprender_formatos import C, E, G, M, O, P, T, V, W

_SOBE, _DESCE = [1, 2, 3, 4, 5, 6, 7, 8, 9], [9, 8, 7, 6, 5, 4, 3, 2, 1]
_CICLO = [3, 4, 5.5, 7, 8, 7, 5, 3.5, 3, 4, 5.5]
G_OFERTA = lambda pts: G(_DESCE, "De baixo para cima: preço. Da esquerda para a direita: quantidade.", pts, _SOBE, ("Demanda", "Oferta"))
G_CICLO = lambda pts: G(_CICLO, "A atividade da economia ao longo do tempo.", pts)

MAIS = {
    # -------------------------------------------------------------- pensamento econômico
    "escassez": ("Um dia tem 24 horas. Trabalhar, estudar, dormir, ver a família… Não cabe tudo. É aí que a economia começa.", [
        W("Monte a ideia central da economia.", "Os recursos|são limitados,|mas as|vontades|não.", "Dessa diferença nasce a necessidade de escolher."),
        E("No supermercado, Rita tem R$ 50 e uma lista de R$ 80. O que ela enfrenta?", "Escassez: vai ter de escolher|Inflação|Um monopólio|Falta de produto", 0, "O dinheiro não cobre tudo. Escolher o que fica de fora é lidar com a escassez."),
        V("Se um país descobre petróleo, a escassez acaba.", False, "Ele passa a ter mais recursos, mas ainda precisa escolher como usar cada um.")]),
    "oportunidade": ("Show de graça hoje à noite! Só que nessa mesma noite você ganharia R$ 100 trabalhando. Quanto custa o show?", [
        W("Monte a frase sobre toda escolha.", "Escolher|uma coisa|é abrir mão|de outra.", "O valor daquilo que ficou para trás é o custo de oportunidade."),
        E("Leo passa 3 horas na fila para economizar R$ 10. O que faltou pôr na conta?", "O preço da gasolina do vizinho|O valor da loja|A cor do produto|O valor das 3 horas dele", 3, "O tempo na fila tinha outros usos: trabalhar, estudar ou descansar."),
        C("Se a melhor alternativa fica mais valiosa, o custo de oportunidade ___.", "sobe|cai|some|não muda", 0, "Abrir mão de algo mais valioso custa mais.")]),
    "incentivos": ("Uma loja dá 10% de desconto a quem leva a própria sacola. Na semana seguinte, quase todo mundo leva. Por quê?", [
        W("Monte a regra dos incentivos.", "Mude|o custo|ou o benefício|e o comportamento|muda.", "É por isso que descontos, multas e prêmios funcionam."),
        E("O app paga o entregador por entrega, e não por hora. O que se espera?", "Que ele durma mais|Que ele cobre mais do cliente|Que ele tente fazer mais entregas|Que nada mude", 2, "O prêmio está em cada entrega. O efeito ruim pode ser a pressa no trânsito."),
        P("Ligue o incentivo ao efeito provável.", "Imposto sobre cigarro=Menos consumo|Meia-entrada para estudante=Mais estudantes no cinema", "Custo maior afasta; custo menor atrai.")]),
    "margem": ("A primeira fatia de pizza é maravilhosa. A sexta… nem tanto. Em qual delas você para?", [
        T("Toque no ponto em que vale a pena parar.", G([9, 8, 7, 6, 5, 4, 3, 2, 1], "Cada passo para a direita é uma unidade a mais.", [(1, 8, "dir"), (4, 5, "acima"), (7, 2, "abaixo")], [5] * 9, ("Benefício", "Custo")), 1,
          "Em B, o benefício de mais uma unidade fica igual ao custo. Depois dele, cada passo custa mais do que rende."),
        E("Uma padaria assa mais um pão se...", "o forno for novo|o padeiro estiver feliz|a receita desse pão a mais superar o custo dele|todos os outros foram vendidos ontem", 2, "A decisão olha só para o próximo pão: quanto ele traz e quanto custa."),
        W("Monte a regra de quem pensa na margem.", "Continue|enquanto|o próximo passo|render mais|do que custa.", "Quando deixa de compensar, é hora de parar.")]),
    "trocas": ("Você troca R$ 8 por um café. Você queria mais o café; a dona da cafeteria, os R$ 8. Quem saiu perdendo?", [
        W("Monte a ideia da especialização.", "Cada um|faz|o que lhe|custa menos|e troca|o resto.", "Assim, juntos, todos conseguem mais do que sozinhos."),
        E("Duas amigas dividem as tarefas da casa. Qual divisão rende mais?", "Cada uma faz metade de cada tarefa|Quem tem mais força faz tudo|Cada uma faz a tarefa que lhe custa menos|Sorteio todos os dias", 2, "É a vantagem comparativa dentro de casa."),
        V("Só os países ricos ganham com o comércio.", False, "Os dois lados podem ganhar, porque cada um se dedica ao que lhe custa menos.")]),
    # -------------------------------------------------------------- microeconomia
    "demanda": ("Barraca de limonada, 40 °C na rua. A fila dobra a esquina. O preço nem mudou: o que mudou foi a sede.", [
        W("Monte a lei da demanda.", "Quanto|maior o preço,|menor é|a quantidade|comprada.", "Vale quando o resto fica igual."),
        E("O ônibus ficou bem mais caro. O que se espera do uso da bicicleta?", "Que caia|Que acabe|Que fique igual para sempre|Que aumente", 3, "A bicicleta substitui o ônibus para parte das pessoas."),
        C("Se a renda das famílias aumenta, a demanda pela maioria dos produtos ___.", "aumenta|diminui|congela|desaparece", 0, "Com mais renda, dá para comprar mais a cada preço.")]),
    "oferta": ("O preço do tomate dobrou. O agricultor olha para o campo vazio e pensa: \"vou plantar mais\".", [
        W("Monte a lei da oferta.", "Quanto maior|o preço,|mais produto|os produtores|querem vender.", "Produzir passa a compensar mais."),
        E("O trigo ficou mais caro. O que tende a acontecer com o pão?", "Fica mais barato|O preço sobe, porque produzir custa mais|Some a vontade de comer pão|Nada muda", 1, "O custo do insumo reduz a oferta de pão naquele preço."),
        P("Ligue cada choque a quem ele atinge primeiro.", "Greve na fábrica=Oferta|Moda nas redes sociais=Demanda", "A greve reduz a produção; a moda aumenta a vontade de comprar.")]),
    "equilibrio": ("Só existem 5 copos de limonada e 50 pessoas com sede. O que você acha que acontece com o preço?", [
        T("Toque no ponto de equilíbrio.", G_OFERTA([(1, 8, "dir"), (4, 5, "acima"), (7, 8, "esq"), (1, 2, "dir")]), 1, "Em B as duas linhas se cruzam: a quantidade procurada é igual à oferecida."),
        E("Em dezembro muita gente quer viajar, e o número de voos quase não muda. Por que a passagem fica cara?", "Porque o avião pesa mais|Porque o combustível acaba|Porque é uma regra dos aeroportos|Porque há muita demanda para uma oferta limitada", 3, "Mais gente disputa os mesmos assentos, e o preço sobe."),
        W("Monte a regra da oferta curta.", "Quanto|menor a oferta,|maior é|o preço.", "Se a procura continua igual, menos produto significa preço maior.")]),
    "elasticidade": ("O preço do sal dobra: você nem percebe. O do cinema dobra: você fica em casa. Mesma alta, reações diferentes.", [
        E("A farmácia sobe o preço do único remédio de uma doença grave. As vendas...", "acabam|dobram|caem pouco|caem muito", 2, "Sem substituto e com necessidade, a demanda é inelástica. Por isso alguns preços são regulados."),
        W("Monte a dica para reconhecer demanda elástica.", "Muitos|substitutos:|o cliente|troca|fácil.", "Com alternativas por perto, uma pequena alta já afasta compradores."),
        C("Com demanda inelástica, a empresa repassa custos com mais ___.", "medo|facilidade|imposto|atraso", 1, "Poucos clientes deixam de comprar quando o preço sobe.")]),
    "concorrencia": ("Uma só padaria no bairro: pão a R$ 2. Abre outra na mesma rua. Quanto custa o pão na semana seguinte?", [
        E("Só uma empresa leva internet a uma cidade. O que o morador costuma sentir?", "Preço alto e pouca escolha|Preço baixo e muita escolha|Internet grátis|Nenhuma diferença", 0, "Sem rival, a empresa tem menos motivo para melhorar ou baixar o preço."),
        W("Monte a relação entre concorrência e preço.", "Mais|concorrência,|menos poder|sobre o preço.", "Quem cobra demais perde clientes para o vizinho."),
        V("Duas empresas grandes se juntarem pode reduzir a concorrência.", True, "Por isso, no Brasil, fusões grandes são analisadas pelo Cade.")]),
    "falhas": ("A fábrica vende barato. O rio ao lado fica sujo. Quem está pagando a diferença?", [
        E("Um imposto sobre a poluição serve para...", "fazer a empresa sentir o custo que causa aos outros|aumentar a poluição|premiar a empresa|baixar salários", 0, "O custo que caía sobre os vizinhos passa a entrar na conta da empresa."),
        W("Monte a definição de externalidade.", "É um efeito|sobre quem|não participou|da troca.", "Pode ser ruim, como a fumaça, ou bom, como a vacina."),
        P("Ligue o problema a uma solução comum.", "Comprador sem informação=Laudo e garantia|Poluição=Imposto ou limite|Rua escura=Serviço pago por todos", "Cada falha pede um remédio diferente.")]),
    # -------------------------------------------------------------- macroeconomia
    "pib": ("Uma padaria vende um pão por R$ 1. Dentro dele há trigo, fermento e trabalho. Quanto entra no PIB?", [
        W("Monte a definição de PIB.", "É o valor|dos bens|e serviços finais|produzidos|no período.", "Finais, para não contar a mesma coisa duas vezes."),
        E("Qual destas atividades aumenta o PIB?", "Vender o sofá usado para o vizinho|Fazer um corte de cabelo no salão|Cozinhar para a própria família|Passar dinheiro de uma conta para outra", 1, "É um serviço novo e pago. Os outros não produzem algo novo que seja vendido."),
        C("Se as famílias gastam menos e nada mais muda, o PIB tende a ___.", "subir|dobrar|virar inflação|cair", 3, "O consumo das famílias é uma das maiores partes da conta.")]),
    "inflacao": ("Com R$ 50 você enchia uma sacola. Hoje ela volta pela metade. A nota é a mesma: o que ela compra, não.", [
        V("Imprimir mais dinheiro deixa um país mais rico.", False, "Se a produção não aumenta, mais dinheiro disputa os mesmos produtos, e os preços sobem."),
        W("Monte o que a inflação faz.", "O mesmo|dinheiro|já compra|cada vez|menos coisas.", "É a perda do poder de compra."),
        E("A gasolina subiu, e o frete também. Por que o preço da alface pode subir?", "Porque a alface usa gasolina para crescer|Porque é inverno|Porque o transporte entra no custo dela|Porque alface é importada", 2, "É a inflação de custos: a alta de um insumo passa para os produtos.")]),
    "desemprego": ("Ana está sem trabalho e manda currículos todo dia. Beto está sem trabalho e desistiu de procurar. Só um conta como desempregado.", [
        E("Beto desistiu de procurar emprego porque acha que não há vaga. Ele é...", "ocupado|desocupado|aposentado|desalentado", 3, "Ele gostaria de trabalhar, mas não procura, e por isso não entra na taxa."),
        O("Coloque em ordem o efeito de uma queda nas vendas.", "As pessoas compram menos|As empresas produzem menos|Vagas são cortadas|A renda das famílias cai", "A queda da renda reduz de novo as compras, e o ciclo pode se repetir."),
        W("Monte quem entra na taxa de desocupação.", "Quem está|sem trabalho,|procurou|e pode|começar.", "As três condições precisam valer juntas.")]),
    "ciclos": ("A economia parece uma montanha-russa: sobe, chega ao topo, desce, chega ao fundo e sobe de novo.", [
        T("Toque onde a economia está em recessão.", G_CICLO([(2, 5.5, "esq"), (4, 8, "acima"), (6, 5, "dir"), (8, 3, "abaixo")]), 2, "Em C a atividade está caindo. A é expansão, B é o pico e D é o vale."),
        E("Na recessão, qual destes negócios costuma sofrer menos?", "Viagens de luxo|Carros novos|Joias|Supermercado de itens básicos", 3, "As pessoas cortam primeiro o que não é essencial."),
        W("Monte a ordem do ciclo.", "Expansão,|pico,|recessão,|vale.", "E, depois do vale, uma nova expansão.")]),
    "gini": ("Dez amigos no bar. Entra um bilionário. A renda média da mesa explode, e nenhum dos dez ficou mais rico.", [
        E("Duas cidades têm Gini 0,30 e 0,60. Qual é a mais desigual?", "A de 0,60|A de 0,30|As duas são iguais|Não dá para comparar", 0, "Quanto mais perto de 1, maior a concentração da renda."),
        W("Monte o cuidado com a média.", "A média|mostra|o tamanho,|não a|divisão.", "Por isso ela deve ser lida junto com um índice como o Gini."),
        V("Se a renda de todos dobra, o Gini continua igual.", True, "A divisão não mudou: cada um tem a mesma parte do total.")]),
    # -------------------------------------------------------------- política monetária
    "bc": ("Se o Brasil fosse um carro, o Banco Central cuidaria do acelerador e do freio. O nome do pedal é Selic.", [
        E("A inflação disparou para 10% ao ano. Você preside o Banco Central. Qual é a medida clássica?", "Subir os juros|Imprimir mais dinheiro|Baixar os juros|Fechar a bolsa", 0, "Juros maiores esfriam o consumo e ajudam a segurar os preços."),
        W("Monte a divisão de tarefas.", "O CMN fixa|a meta;|o Copom|escolhe|a taxa.", "Um diz aonde chegar, o outro decide como."),
        P("Ligue a decisão ao efeito imediato.", "Selic mais alta=Crédito mais caro|Selic mais baixa=Crédito mais barato", "A taxa básica serve de referência para as outras.")]),
    "transmissao": ("O Copom sobe a Selic hoje. O carnê da geladeira fica mais caro. Meses depois, a loja para de aumentar os preços.", [
        E("Paulo ia financiar um carro, mas os juros subiram. O mais provável é que ele...", "compre dois carros|adie a compra|abra uma fábrica|pague menos juros", 1, "Muitas decisões assim, somadas, esfriam a demanda."),
        W("Monte o alerta sobre a demora.", "O efeito|dos juros|leva|meses|para aparecer.", "É a chamada defasagem da política monetária."),
        C("Juros maiores costumam deixar a renda fixa mais ___ em comparação com as ações.", "arriscada|escassa|atraente|secreta", 2, "Ela passa a render mais com menos risco, e parte do dinheiro muda de lugar.")]),
    "expectativas": ("Dona Célia acha que tudo vai subir. Então ela já sobe o preço do salgado hoje. Agora imagine todos fazendo igual.", [
        O("Coloque em ordem como a expectativa vira inflação.", "As pessoas esperam preços maiores|Pedem reajustes antes|Os custos das empresas sobem|Os preços sobem de verdade", "A previsão ajuda a causar o próprio resultado."),
        E("Qual atitude ajuda a manter as expectativas ancoradas?", "Mudar a meta toda semana|Esconder os dados|Prometer inflação zero amanhã|Explicar as decisões e perseguir a meta", 3, "Clareza e constância fazem as pessoas confiarem na meta."),
        W("Monte a força da confiança.", "Meta|confiável|segura|os reajustes|de preços.", "Quem confia na meta usa ela como referência.")]),
    # -------------------------------------------------------------- política fiscal
    "orcamento": ("Todo real que o governo gasta veio de algum lugar: imposto de hoje ou empréstimo a pagar amanhã.", [
        W("Monte a diferença entre as políticas.", "Fiscal|é imposto e gasto;|monetária|é juro|e moeda.", "Confundir as duas é um dos erros mais comuns."),
        E("Na crise, o governo corta impostos para as famílias. O objetivo é...", "aumentar a Selic|estimular o consumo|reduzir as compras|acabar com a moeda", 1, "Com mais dinheiro no bolso, as famílias tendem a gastar mais."),
        P("Ligue o gasto ao tipo.", "Construir uma ponte=Investimento|Pagar aposentadorias=Benefício social|Juros da dívida=Despesa financeira", "Saber o tipo ajuda a entender o que cabe em cada orçamento.")]),
    "primario": ("Seu salário cobriu as contas do mês e sobrou um pouco. Aí chegou o juro do cartão. E agora, sobrou ou faltou?", [
        E("Hipotético: receitas de 200, despesas de 190. O resultado primário é...", "superávit de 10|déficit de 10|zero|superávit de 390", 0, "Entrou mais do que saiu, antes dos juros: 200 − 190 = 10."),
        W("Monte a definição de resultado primário.", "Receitas|menos despesas,|sem contar|os juros.", "Com os juros, a conta passa a ser a do resultado nominal."),
        V("Um superávit primário ajuda a conter o crescimento da dívida.", True, "A sobra pode pagar parte dos juros, e a dívida cresce menos.")]),
    "divida": ("Uma família de renda alta deve R$ 100 mil. Outra, de renda baixa, deve R$ 50 mil. Quem está mais apertada?", [
        W("Monte a melhor forma de avaliar uma dívida.", "Compare|a dívida|com a|capacidade|de pagar.", "Para um país, usa-se a dívida em relação ao PIB."),
        E("O governo pega emprestado para uma ferrovia usada por 50 anos. Um argumento a favor é que...", "a dívida some sozinha|juros não existem em obras|quem usar no futuro também ajuda a pagar|ferrovias não custam", 2, "O custo se espalha pelo tempo em que a obra é usada."),
        C("Se a economia cresce mais rápido que a dívida, a relação dívida/PIB ___.", "cai|sobe|trava|vira zero", 0, "O PIB, que divide a conta, aumentou mais.")]),
    # -------------------------------------------------------------- câmbio
    "regimes": ("Na casa de câmbio, o painel muda o dia inteiro. Ninguém do governo está digitando os números.", [
        E("Um país com câmbio fixo vê todos querendo dólares. O que ele precisa fazer?", "Nada|Vender dólares das reservas|Proibir viagens|Imprimir dólares", 1, "Para manter o preço prometido, ele entrega dólares a quem quer comprar."),
        W("Monte como funciona no Brasil.", "O dólar|flutua|conforme|a oferta|e a procura.", "O Banco Central só age para conter exageros."),
        P("Ligue o movimento ao nome.", "Dólar cai de R$ 6 para R$ 5=Real se valoriza|Dólar sobe de R$ 5 para R$ 6=Real se desvaloriza", "Quando o dólar encarece, o real perde valor, e o contrário também vale.")]),
    "oque_move": ("Notícia ruim no mundo às 9h. Às 9h05 o dólar já subiu. Muita gente correu para a moeda que considera segura.", [
        O("Coloque em ordem o caminho do dólar até o pão.", "O dólar sobe|O trigo importado encarece|A padaria gasta mais|O pão fica mais caro", "É o repasse do câmbio para os preços."),
        E("O dólar subiu muito. Qual empresa tende a receber mais reais pelo mesmo produto?", "A que importa peças|A que vende viagens ao exterior|A que exporta café|A que tem dívida em dólar", 2, "Ela recebe em dólar, que agora vale mais reais."),
        W("Monte o efeito da procura por dólares.", "Mais gente|comprando|dólares|empurra|a cotação para cima.", "É oferta e demanda, só que de moeda.")]),
    "externas": ("O Brasil vende soja e compra celulares. A diferença entre o que entra e o que sai em mercadorias tem nome.", [
        W("Monte a conta da balança comercial.", "Exportações|de bens|menos as|importações.", "Se o resultado é positivo, há superávit comercial."),
        E("Brasileiros gastam muito em viagens ao exterior. Isso entra em qual conta?", "Transações correntes, nos serviços|Conta financeira|Resultado primário|Dívida pública", 0, "Viagem é um serviço comprado de fora."),
        P("Ligue quem paga ao sentido do dinheiro.", "Turista estrangeiro no Rio=Entram dólares|Assinatura de um serviço de fora=Saem dólares", "Receber turistas funciona como uma exportação de serviço.")]),
    # -------------------------------------------------------------- estrutura do mercado
    "estrutura": ("Você toca em COMPRAR. Em menos de um segundo, cinco participantes trabalharam para você sem você ver.", [
        E("A corretora de Lúcia fechou. O que costuma acontecer com as ações dela?", "Viram dinheiro da corretora|Somem|Continuam no nome dela e podem ir para outra corretora|São vendidas pela CVM", 2, "As ações ficam registradas na depositária, em nome da investidora."),
        W("Monte o papel da bolsa.", "Ela junta|quem quer|comprar|com quem|quer vender.", "Ela oferece o ambiente e as regras; não escolhe por você."),
        P("Ligue o problema a quem procurar.", "Dúvida sobre uma ordem=Corretora|Oferta suspeita de investimento=CVM", "A CVM recebe denúncias e mantém alertas sobre ofertas irregulares.")]),
    "book": ("No livro: compram a R$ 10,00 e vendem a R$ 10,02. Os dois centavos no meio têm nome e custam dinheiro.", [
        E("Hipotético: compra a R$ 5,00 e venda a R$ 5,40. O que esse livro indica?", "Mercado muito cheio|Pouca liquidez: spread grande|Lucro garantido|Erro da tela", 1, "O spread é de R$ 0,40, grande para um papel de R$ 5."),
        W("Monte a definição de spread.", "É a distância|entre|a melhor compra|e a|melhor venda.", "Quanto menor, mais barato entrar e sair."),
        C("Quem vende a mercado recebe o preço da melhor oferta de ___.", "ontem|amanhã|feriado|compra", 3, "A ordem encontra quem está disposto a comprar naquele momento.")]),
    "liquidez": ("Vender um celular popular leva minutos. Vender uma casa leva meses. Na bolsa também existem \"celulares\" e \"casas\".", [
        E("Você precisa vender rápido um papel que quase ninguém negocia. O risco é...", "vender por menos do que esperava|pagar dois impostos|ganhar demais|virar sócio da bolsa", 0, "Com poucos compradores, é preciso aceitar um preço pior."),
        W("Monte a proteção contra a derrapagem.", "Ordem|limitada|define|o pior preço|aceito.", "Em troca, ela pode não ser executada."),
        O("Do mais fácil ao mais difícil de vender rápido, coloque em ordem.", "Dinheiro em conta|Ação muito negociada|Ação pouco negociada|Imóvel", "Liquidez é a facilidade de virar dinheiro sem perder valor.")]),
    "formador": ("Feira vazia, um só feirante que sempre compra e sempre vende. Graças a ele, ninguém volta para casa sem negócio.", [
        W("Monte o trabalho do formador.", "Ele mantém|ofertas|de compra|e de venda.", "Assim, há sempre alguém do outro lado, dentro das regras."),
        E("Um papel ganhou um formador de mercado. O que se espera do spread?", "Que dobre|Que suma para sempre|Que vire imposto|Que diminua", 3, "Ele precisa respeitar um spread máximo, o que aproxima as pontas."),
        V("O formador de mercado sabe para onde o preço vai.", False, "Ele também corre risco. O papel dele é dar liquidez, e não prever.")]),
    "leiloes": ("Antes de o pregão abrir, compradores e vendedores já deixaram suas ofertas. Falta só achar o preço que atende mais gente.", [
        O("Coloque em ordem um leilão.", "As ofertas são enviadas|A bolsa calcula o preço|Os negócios são fechados juntos|A negociação contínua segue", "O preço único atende a maior quantidade possível."),
        E("Saiu uma notícia bombástica, e a ação entrou em leilão. Para você, isso significa...", "que a empresa quebrou|uma pausa para formar um preço melhor|que é proibido vender|que a ordem será grátis", 1, "O leilão dá tempo para mais participantes reagirem."),
        W("Monte a vantagem do leilão.", "Um só preço|que atende|o maior número|de pessoas.", "Ele troca a pressa por um preço mais representativo.")]),
    # -------------------------------------------------------------- matemática financeira
    "tempo": ("R$ 100 hoje ou R$ 100 daqui a um ano? Quase todo mundo escolhe hoje, e a matemática concorda.", [
        E("Uma loja oferece R$ 100 à vista ou R$ 110 em um ano. Seu dinheiro rende 5% ao ano. O que sai mais barato?", "Pagar R$ 100 à vista|Pagar R$ 110 em um ano|Tanto faz|Não dá para saber", 0, "Guardando os R$ 100, você teria R$ 105 em um ano, menos do que os R$ 110."),
        W("Monte a regra de ouro das datas.", "Compare|valores|sempre|na mesma|data.", "Leve todos para hoje ou todos para o futuro."),
        C("Quanto maior a taxa, ___ é o valor hoje de um dinheiro futuro.", "maior|igual|menor|mais antigo", 2, "Uma taxa maior desconta mais.")]),
    "juros": ("Dois potes de R$ 1.000. Num, os juros ficam de fora. No outro, os juros também rendem. Espere alguns anos e compare.", [
        T("Toque na linha dos juros compostos.", G([10, 11, 12, 13, 14, 15, 16, 17, 18], "O mesmo valor inicial e a mesma taxa, ao longo do tempo.", [(7, 17, "abaixo"), (6, 17.7, "esq")], [10, 11, 12.1, 13.3, 14.6, 16.1, 17.7, 19.5, 21.4], ("Linha 1", "Linha 2")), 1,
          "Em B a linha faz uma curva para cima, porque os juros também rendem juros. A linha reta é a dos juros simples."),
        W("Monte a força dos juros compostos.", "Os juros|também|rendem|novos juros.", "Por isso o crescimento acelera com o tempo."),
        V("Nos juros compostos, começar antes pode valer mais do que guardar mais.", True, "O tempo multiplica várias vezes o que foi guardado no começo.")]),
    "taxas": ("O cartaz diz \"só 5% ao mês\". Parece pouco. Em um ano, a dívida cresce quase 80%.", [
        E("Um empréstimo cobra 3% ao mês, e outro, 30% ao ano. Qual é mais caro?", "O de 30% ao ano|São iguais|O de 3% ao mês|Depende da cor do contrato", 2, "3% ao mês dá cerca de 42% ao ano em juros compostos."),
        W("Monte o cuidado ao comparar taxas.", "Coloque|as duas|no mesmo|período|antes de comparar.", "Taxa de mês com taxa de ano engana."),
        V("Uma taxa pequena por mês pode ser enorme no ano.", True, "Os juros de cada mês se acumulam sobre os anteriores.")]),
    "real": ("Seu dinheiro rendeu 8%. O mercado do mês subiu 8%. Você está mais rico ou no mesmo lugar?", [
        W("Monte a conta rápida do ganho real.", "Rendimento|menos a|inflação.", "É uma aproximação; a conta exata divide os fatores."),
        E("Seu salário subiu 4%, e a inflação foi de 6%. Seu poder de compra...", "subiu 10%|ficou igual|subiu 2%|caiu", 3, "Os preços subiram mais do que o salário."),
        O("Do pior para o melhor ganho real, coloque em ordem.", "Rende 3%, inflação 6%|Rende 6%, inflação 6%|Rende 8%, inflação 6%|Rende 12%, inflação 6%", "Só acima da inflação o dinheiro compra mais.")]),
    "parcelas": ("Duas pessoas, a mesma dívida, a mesma taxa. Uma paga parcelas iguais; a outra começa pagando mais. Quem paga menos no total?", [
        T("Toque na linha das parcelas pelo SAC.", G([6] * 9, "O valor da parcela, do primeiro ao último mês.", [(2, 6, "abaixo"), (6, 5, "abaixo")], [8, 7.5, 7, 6.5, 6, 5.5, 5, 4.5, 4], ("Linha 1", "Linha 2")), 1,
          "Em B a parcela diminui mês a mês. A linha reta é a da tabela Price."),
        W("Monte o que há dentro de cada parcela.", "Parcela|é|juros|mais amortização.", "Só a amortização diminui a dívida."),
        E("Sobrou dinheiro e você vai adiantar parcelas do fim do contrato. O ganho está em...", "aumentar a dívida|trocar de banco|pagar o seguro em dobro|não pagar os juros que ainda viriam", 3, "Os juros são cobrados pelo tempo. Menos tempo, menos juros.")]),
    "vpl": ("Uma máquina custa R$ 100 mil e promete devolver R$ 30 mil por ano, durante 4 anos. Parece bom. Mas e o valor do tempo?", [
        W("Monte o que o VPL compara.", "Ele compara|as entradas,|em valor de hoje,|com o que|foi investido.", "Se as entradas valem mais, o VPL é positivo."),
        E("A TIR de um projeto é 8% ao ano, e a taxa mínima exigida é 12%. O que se conclui?", "Rende menos do que o exigido|É um ótimo projeto|Não tem risco|O VPL é positivo", 0, "Se a TIR fica abaixo da taxa mínima, o VPL é negativo."),
        V("O VPL depende de previsões que podem estar erradas.", True, "As entradas futuras são estimativas. Vale testar cenários piores.")]),
    # -------------------------------------------------------------- comportamento
    "perda": ("Você acha R$ 50 na rua: bom! Você perde R$ 50 na rua: estraga o dia. O valor é o mesmo; o peso, não.", [
        W("Monte a ideia da aversão à perda.", "Perder|dói mais|do que ganhar|alegra.", "Por isso evitamos assumir prejuízos."),
        E("O investimento caiu, e o motivo da compra deixou de existir. O mais racional é...", "dobrar para recuperar|esperar voltar ao preço pago|decidir pelo que se espera agora|nunca mais olhar", 2, "O preço pago não muda o futuro do investimento."),
        O("Coloque em ordem uma decisão com menos emoção.", "Definir o motivo da compra|Definir o limite de perda|Comprar|Sair se o limite chegar", "O plano vem antes do dinheiro em risco.")]),
    "manada": ("Dois restaurantes: um lotado, outro vazio. Você entra no lotado sem nem ler o cardápio. Isso também acontece na bolsa.", [
        T("Bolha: toque no ponto em que comprar era mais arriscado.", G([2, 2.2, 2.6, 3.3, 4.5, 6.5, 9, 6, 3.5, 2.4, 2.1], "O preço de um ativo ao longo do tempo.", [(1, 2.2, "acima"), (3, 3.3, "esq"), (6, 9, "esq"), (9, 2.4, "acima")]), 2,
          "Em C o preço estava mais longe do ponto de partida. Na hora, porém, ninguém sabe que é o topo."),
        E("No grupo, todos dizem: \"corre, vai dobrar!\". O que fazer primeiro?", "Comprar antes de subir|Chamar mais amigos|Pegar um empréstimo|Parar e procurar um motivo próprio", 3, "Pressa e promessa de ganho são sinais de alerta."),
        W("Monte a defesa contra a manada.", "Tenha|um motivo|seu,|não|dos outros.", "Se o motivo for a multidão, pare e estude.")]),
    "afundado": ("O filme é péssimo e ainda falta uma hora. \"Mas eu já paguei!\" Ficar devolve o dinheiro?", [
        E("A obra já consumiu R$ 500 mil e precisa de mais R$ 300 mil para valer R$ 200 mil. O que fazer?", "Continuar, porque já se gastou muito|Parar: gastar 300 para ter 200 não compensa|Gastar 600|Começar de novo igual", 1, "Os 500 mil já foram. A decisão compara 300 com 200."),
        W("Monte a regra do custo afundado.", "O que|já foi gasto|não deve|decidir|o futuro.", "Olhe só para o que ainda pode mudar."),
        V("Parar um projeto ruim pode ser uma boa decisão.", True, "Evita gastar mais em algo que não compensa.")]),
    # -------------------------------------------------------------- teoria dos jogos
    "prisioneiro": ("Dois postos na mesma esquina. Se um baixa o preço, ganha os clientes. Se os dois baixam, os dois lucram menos.", [
        W("Monte a definição de equilíbrio de Nash.", "Ninguém|fica melhor|mudando|sozinho.", "Pode ser um resultado ruim para todos, e mesmo assim estável."),
        E("Duas marcas gastam fortunas em propaganda e nenhuma cresce. Por que nenhuma para?", "Porque é proibido parar|Porque propaganda é grátis|Porque combinaram|Porque quem parasse sozinha perderia clientes", 3, "Sozinha, nenhuma melhora parando. É o dilema em forma de anúncio."),
        V("Se os dois suspeitos pudessem combinar e confiar, o resultado poderia ser melhor.", True, "O problema é a falta de confiança: cada um teme ser traído.")]),
    "cooperar": ("Você emprestaria a furadeira ao vizinho? E a um estranho que nunca mais vai ver?", [
        E("Por que um vendedor de feira fixa costuma ser mais honesto que um de passagem?", "Porque quer que o cliente volte|Porque é mais velho|Porque paga mais imposto|Porque vende menos", 0, "As próximas vendas valem mais do que a esperteza de hoje."),
        W("Monte por que a repetição ajuda.", "Quem|trai hoje|pode perder|amanhã.", "A chance de punição futura faz a cooperação compensar."),
        P("Ligue a combinação ao que ela é.", "Empresas acertam preços altos=Cartel ilegal|Vizinhos dividem a internet do prédio=Cooperação", "O cartel prejudica quem está de fora: o consumidor.")]),
}

DESAFIOS = {
    "ux_pensar": ("usp_principios ifmg_economia", [
        E("Manchete fictícia: \"Prefeitura troca reforma da praça por creche\". Qual ideia aparece aqui?", "Inflação|Custo de oportunidade|Câmbio|Monopólio", 1, "A creche custou, além do dinheiro, a reforma que deixou de ser feita."),
        C("A economia estuda como usamos recursos ___.", "infinitos|secretos|importados|limitados", 3, "Sem limite, não haveria escolha a fazer."),
        E("Manchete fictícia: \"Multa por atraso faz devoluções na biblioteca triplicarem\". O que explica?", "Incentivo|Vantagem absoluta|Sorte|Escassez de livros", 0, "O custo de atrasar aumentou, e o comportamento mudou."),
        P("Ligue a frase à ideia.", "Vale mais uma hora de estudo?=Margem|Do que eu abro mão?=Custo de oportunidade|Quem perde menos ao fazer isto?=Vantagem comparativa", "Três perguntas que servem para quase toda decisão."),
        V("Ser o melhor em tudo significa ter vantagem comparativa em tudo.", False, "Ela depende do custo de oportunidade. Ninguém tem o menor custo em tudo ao mesmo tempo."),
        E("Uma academia cobra plano anual. O aluno já pagou e falta pouco para o mês acabar. Ir mais um dia custa...", "o plano inteiro|a matrícula|só o tempo e o esforço daquele dia|nada, em nenhum sentido", 2, "Na margem, a mensalidade já foi paga: resta o custo do dia."),
        M("Quais frases falam de incentivo?", "Desconto para quem indica um amigo|Multa para quem estaciona errado|A cor da parede da loja|Bônus por meta batida", [0, 1, 3], "As três mudam o custo ou o benefício de agir."),
        O("Coloque em ordem uma boa decisão econômica.", "Listar as alternativas|Ver o que se perde em cada uma|Comparar custo e benefício|Fazer a escolha", "Sem listar as alternativas, o custo de oportunidade fica escondido."),
        E("O governo paga por rato morto, e algumas pessoas passam a criar ratos. Qual é a lição?", "Ratos são escassos|Prêmios nunca funcionam|O preço estava baixo|Incentivos podem ter efeito inesperado", 3, "A regra premiou o número de ratos, e não o fim deles."),
        W("Monte o resumo da trilha.", "Pessoas|escolhem|sob escassez|e reagem|a incentivos.", "Guarde essa frase: ela explica boa parte da economia.")]),
    "ux_micro": ("fmi_oferta enap_micro ms_micro", [
        E("Manchete fictícia: \"Seca derruba safra de feijão\". O que se espera do preço?", "Que suba|Que caia|Que não mude|Que seja proibido", 0, "Menos oferta com a mesma procura empurra o preço para cima."),
        E("Manchete fictícia: \"Imposto maior sobre refrigerante; venda de suco dispara\". Suco e refrigerante são...", "complementares|bens públicos|monopólios|substitutos", 3, "Quando um encarece, parte das pessoas passa para o outro."),
        T("O preço está alto demais e sobra produto. Toque onde está quem quer VENDER nesse preço.", G_OFERTA([(1, 8, "dir"), (4, 5, "acima"), (7, 8, "esq")]), 2, "Em C, na linha da oferta, a quantidade é bem maior que a procurada em A. A diferença é a sobra."),
        V("Se a demanda sobe e a oferta não muda, o preço tende a subir.", True, "Mais gente disputa a mesma quantidade."),
        C("Quando a demanda sobe e a oferta cai, o preço tende a ___.", "cair|subir|estagnar|sumir", 1, "As duas forças empurram na mesma direção."),
        P("Ligue a situação ao conceito.", "Uma só empresa de água na cidade=Monopólio|Fumaça da fábrica no bairro=Externalidade|Remédio sem substituto=Demanda inelástica", "Reconhecer o conceito no dia a dia é o objetivo da trilha."),
        E("O governo fixa um preço máximo bem abaixo do equilíbrio para o aluguel. Qual é o efeito provável?", "Sobram casas|Nada muda|Faltam casas para alugar|Os donos oferecem mais casas", 2, "Mais gente procura e menos gente oferece."),
        O("Coloque em ordem o efeito de uma moda nas redes.", "Um produto viraliza|A procura dispara|O preço sobe|Mais fabricantes entram", "O preço alto atrai novos vendedores, o que depois pode aliviar a alta."),
        V("Se a demanda é inelástica, a quantidade comprada muda muito com o preço.", False, "É o contrário: ela muda pouco."),
        W("Monte a regra do preço.", "O preço|surge|do encontro|entre oferta|e demanda.", "É a ideia mais importante da microeconomia.")]),
    "ux_macro": ("ibge_pib ibge_inflacao ibge_desemprego fgv_ciclos", [
        E("Manchete fictícia: \"PIB cai, indústria demite e comércio encolhe\". Essa é a descrição de uma...", "expansão|deflação|bolha|recessão", 3, "A queda é espalhada e atinge o emprego."),
        T("Toque no vale do ciclo.", G_CICLO([(2, 5.5, "esq"), (4, 8, "acima"), (6, 5, "dir"), (8, 3, "abaixo")]), 3, "Em D a queda termina e a nova expansão vai começar."),
        E("Manchete fictícia: \"Preço do tomate dobra; os demais produtos ficam estáveis\". Isso é inflação?", "Não: é a alta de um produto só|Sim, sempre|Sim, porque dobrou|Não, porque tomate é fruta", 0, "Inflação é o aumento geral dos preços."),
        C("O PIB conta apenas bens e serviços ___, para não somar duas vezes.", "usados|finais|importados|baratos", 1, "O valor do trigo já está no preço do pão."),
        P("Ligue a causa à inflação.", "Seca na lavoura=De custos|Crédito farto e lojas cheias=De demanda|Aluguel corrigido pelo índice passado=Inercial", "Cada causa pede um remédio diferente."),
        V("Se a taxa de desemprego caiu, com certeza mais gente foi contratada.", False, "Ela também cai quando as pessoas desistem de procurar vaga."),
        M("O que o PIB NÃO mostra?", "Como a renda é dividida|O trabalho de casa não pago|A produção de carros|A qualidade de vida", [0, 1, 3], "A produção de carros entra na conta. O resto fica de fora."),
        E("Um país dobra a quantidade de dinheiro, mas produz o mesmo. O resultado provável é...", "todos ficam ricos|os preços caem|os preços sobem|o PIB dobra", 2, "Há mais dinheiro para os mesmos produtos."),
        O("Coloque em ordem uma recuperação.", "As vendas param de cair|As empresas produzem mais|Voltam as contratações|A renda das famílias sobe", "O emprego costuma reagir depois da produção."),
        W("Monte o cuidado com um número só.", "Nenhum indicador|sozinho|conta a|história toda.", "PIB, inflação, emprego e desigualdade se completam.")]),
    "ux_monetaria": ("bcb_politica bcb_copom bcb_metas_inflacao", [
        E("Manchete fictícia: \"Copom sobe a Selic pela terceira vez seguida\". O motivo mais provável é...", "inflação muito baixa|falta de moedas|feriado bancário|inflação acima da meta", 3, "A alta dos juros busca trazer a inflação de volta."),
        P("Ligue a Selic alta aos seus efeitos.", "Crédito=Fica mais caro|Consumo=Esfria|Renda fixa=Fica mais atraente", "É o caminho dos juros pela economia."),
        E("A economia está parada e a inflação está abaixo da meta. Como presidente do Banco Central, você...", "baixa os juros|sobe os juros|fecha os bancos|dobra os impostos", 0, "Juros menores barateiam o crédito e estimulam a atividade. Impostos não são tarefa do Banco Central."),
        V("O Copom define o valor dos impostos.", False, "Impostos são política fiscal. O Copom define a Selic."),
        C("Quem fixa a meta de inflação é o ___.", "Copom|CMN|IBGE|Procon", 1, "O Banco Central trabalha para cumprir a meta que o CMN define."),
        O("Coloque em ordem da causa ao efeito.", "A inflação sobe|O Copom aumenta a Selic|O crédito encarece|O consumo esfria|A inflação perde força", "Entre o segundo passo e o último, passam muitos meses."),
        E("Manchete fictícia: \"Inflação segue alta um mês após a alta dos juros\". Isso prova que os juros não funcionam?", "Sim|Sim, se for terça|Não: o efeito demora meses|Não: a inflação não existe", 2, "A política monetária tem defasagem."),
        V("Se todos esperam inflação maior, controlá-la fica mais caro.", True, "Expectativas ruins exigem juros mais altos."),
        E("Juros altos por muito tempo têm um custo. Qual?", "Crescimento e emprego menores|Mais chuva|Fim da moeda|Inflação maior no dia seguinte", 0, "Por isso a decisão busca equilíbrio: conter preços sem frear mais do que o necessário."),
        W("Monte o resumo da política monetária.", "Juros|altos|freiam;|baixos,|aceleram.", "É a imagem do acelerador e do freio.")]),
    "ux_fiscal": ("tesouro_didatico enap_divida", [
        E("Manchete fictícia: \"Governo reduz imposto da linha branca\". Que política é essa?", "Monetária|Fiscal expansionista|Cambial|Fiscal contracionista", 1, "Mexe em imposto (fiscal) para estimular a economia (expansionista)."),
        E("Manchete fictícia: \"Banco Central mantém a Selic\". Que política é essa?", "Fiscal|Agrícola|Externa|Monetária", 3, "Juros são política monetária."),
        C("Receitas menores que despesas, antes dos juros, formam um déficit ___.", "primário|escolar|privado|comercial", 0, "Com os juros, ele passaria a ser o resultado nominal."),
        V("Vender títulos públicos é uma forma de o governo pegar dinheiro emprestado.", True, "Quem compra o título é o credor."),
        O("Coloque em ordem como nasce a dívida pública.", "O governo gasta mais do que arrecada|Vende títulos para cobrir a diferença|Passa a pagar juros|Os juros entram nos gastos seguintes", "Sem controle, os juros alimentam novos déficits."),
        E("Hipotético: receitas de 100, despesas de 105 e juros de 10. O resultado nominal é...", "déficit de 5|superávit de 5|déficit de 15|zero", 2, "100 − 105 = −5. Com os juros: −15."),
        P("Ligue a medida ao efeito na economia.", "Mais obras públicas=Estimula|Mais impostos=Desacelera", "Uma coloca dinheiro em circulação, a outra retira."),
        V("Um país com dívida alta em reais está sempre pior que um com dívida menor.", False, "Depende do tamanho da economia e dos juros. Compare com o PIB."),
        E("Os investidores ficam com medo das contas do governo. Os juros pedidos por eles tendem a...", "subir|cair|virar zero|ser proibidos", 0, "Mais risco pede mais retorno."),
        W("Monte o resumo da política fiscal.", "Quem|gasta mais|do que arrecada|precisa|pegar emprestado.", "Vale para a família, para a empresa e para o governo.")]),
    "ux_cambio": ("bcb_politica bcb_externo", [
        E("Manchete fictícia: \"Safra recorde: exportação de soja traz enxurrada de dólares\". A pressão no dólar é...", "para cima|para baixo|nenhuma, nunca|para os lados", 1, "Mais dólares entrando aumentam a oferta da moeda."),
        E("Manchete fictícia: \"Crise internacional assusta investidores\". O que costuma acontecer com o real?", "Valoriza muito|Vira moeda fixa|Some|Perde valor", 3, "Em momentos de medo, muita gente procura moedas consideradas mais seguras."),
        C("No Brasil, o regime de câmbio é ___.", "flutuante|fixo|proibido|secreto", 0, "O preço vem da oferta e da demanda, com atuação do Banco Central em exageros."),
        P("Ligue cada pessoa ao dólar que ela prefere.", "Exportador de café=Dólar alto|Turista indo ao exterior=Dólar baixo", "O mesmo preço ajuda uns e atrapalha outros."),
        O("Coloque em ordem o efeito de juros maiores no Brasil.", "O Copom sobe os juros|Aplicar aqui rende mais|Entram mais dólares|O dólar tende a cair", "É uma tendência, e não uma garantia: o risco também pesa."),
        V("Superávit comercial quer dizer que o governo gastou menos do que arrecadou.", False, "Isso é superávit fiscal. O comercial compara exportações e importações de bens."),
        E("Uma fábrica estrangeira se instala no Brasil. Isso entra em qual conta?", "Balança comercial|Resultado primário|Conta financeira|Inflação", 2, "É um investimento vindo de fora."),
        M("O que pode fazer o dólar subir?", "Medo dos investidores|Queda das exportações|Entrada forte de dólares|Dúvida sobre as contas do governo", [0, 1, 3], "Entrada forte de dólares age no sentido contrário."),
        V("Dólar alto encarece produtos que usam peças importadas.", True, "O custo sobe e parte dele chega ao preço final."),
        W("Monte o resumo da trilha de câmbio.", "O câmbio|junta|juros,|risco|e comércio.", "Por isso é tão difícil prever o dólar.")]),
    "ux_mercado": ("b3_regras b3_guia b3_formador b3_liquidez", [
        E("Hipotético: melhor compra R$ 8,00 e melhor venda R$ 8,03. O spread é de...", "R$ 8,03|R$ 0,30|R$ 16,03|R$ 0,03", 3, "É a melhor venda menos a melhor compra: 8,03 − 8,00 = 0,03."),
        E("Manchete fictícia: \"Ação dispara 20% e entra em leilão\". Para que serve a pausa?", "Para formar um preço com mais participantes|Para punir quem comprou|Para fechar a empresa|Para mudar o nome da ação", 0, "O leilão reúne as ofertas e busca um preço que atenda a mais gente."),
        P("Ligue a função ao participante.", "Fica entre comprador e vendedor=Contraparte central|Mantém ofertas dos dois lados=Formador de mercado|Fiscaliza=CVM", "Cada peça reduz um risco."),
        V("Ordem a mercado garante o preço que aparece na tela.", False, "Ela garante a pressa, e não o preço. O livro pode mudar ou não ter quantidade."),
        C("Quando a ordem é grande demais para o livro, acontece a ___.", "assembleia|derrapagem|inflação|depositária", 1, "Parte da ordem é executada em preços piores."),
        O("Coloque em ordem o caminho da ordem.", "Investidor|Corretora|Bolsa|Contraparte central|Depositária", "O dinheiro e o papel passam por etapas que protegem os dois lados."),
        E("Qual destes papéis deve ter o maior spread?", "O mais negociado do dia|Um com formador ativo|Um com três negócios por semana|Um com milhares de ofertas", 2, "Pouca gente negociando deixa as pontas afastadas."),
        V("Um livro com muitas ofertas perto do preço absorve melhor ordens grandes.", True, "É a profundidade do mercado."),
        E("Bia quer comprar, mas não aceita pagar mais de R$ 15. Qual ordem usar?", "A mercado|Nenhuma|Limitada a R$ 15|De venda", 2, "A ordem limitada só é executada a R$ 15 ou menos."),
        W("Monte o alerta sobre o preço da tela.", "O preço|da tela|só vale|para a quantidade|que está ali.", "Lembre disso antes de enviar uma ordem grande.")]),
    "ux_matfin": ("enap_matfin bcb_calculadora caixa_sac_price", [
        E("Manchete fictícia: \"Rendimento de 12% no ano; inflação de 9%\". O ganho real foi de cerca de...", "21%|12%|9%|3%", 3, "12 − 9 = 3. Pela conta exata, um pouco menos."),
        E("Hipotético: R$ 1.000 a 10% ao ano, juros compostos, 2 anos. Total?", "R$ 1.210|R$ 1.200|R$ 1.020|R$ 1.100", 0, "1.000 × 1,10 × 1,10 = 1.210."),
        C("Trazer um valor do futuro para hoje é ___.", "capitalizar|descontar|parcelar|poupar", 1, "Descontar é o contrário de capitalizar."),
        V("2% ao mês é o mesmo que 24% ao ano nos juros compostos.", False, "Dá cerca de 26,8%, porque os juros também rendem."),
        P("Ligue o termo ao significado certo.", "VPL=Valor criado, em dinheiro de hoje|TIR=Taxa que zera o VPL|Amortização=Parte que diminui a dívida", "Três siglas e nomes que aparecem em todo projeto e financiamento."),
        O("Da menor para a maior dívida depois de um ano, coloque em ordem as taxas.", "10% ao ano|1% ao mês|2% ao mês|5% ao mês", "1% ao mês já passa de 12% ao ano."),
        E("Loja: R$ 500 à vista ou 10 vezes de R$ 60. O que a parcela esconde?", "Desconto de R$ 100|Nada|Frete grátis|R$ 100 a mais, em juros", 3, "10 × 60 = 600. Os R$ 100 a mais são o preço do prazo."),
        T("Toque no ponto em que as duas parcelas são iguais.", G([6] * 9, "Linha 1: Price. Linha 2: SAC.", [(0, 6, "abaixo"), (4, 6, "acima"), (8, 4, "acima")], [8, 7.5, 7, 6.5, 6, 5.5, 5, 4.5, 4], ("Linha 1", "Linha 2")), 1, "Antes de B, o SAC custa mais por mês. Depois, custa menos."),
        V("VPL negativo significa que o projeto rende menos do que a taxa mínima exigida.", True, "Trazidas para hoje, as entradas não cobrem o investimento."),
        W("Monte a frase que resume a trilha.", "Dinheiro|tem|data|e taxa|tem prazo.", "Com isso você evita os erros mais comuns.")]),
    "ux_comporta": ("cvm_vieses cvm_vieses_consumidor", [
        E("\"Só vendo quando voltar ao preço que paguei.\" Qual armadilha é essa?", "Efeito manada|Juros compostos|Diversificação|Aversão à perda", 3, "A pessoa evita assumir a perda e deixa de olhar para o futuro."),
        E("Manchete fictícia: \"Fila dobra o quarteirão para comprar o ativo da moda\". O viés mais provável é...", "efeito manada|custo afundado|aversão ao lucro|escassez de filas", 0, "A decisão vem do que os outros estão fazendo."),
        E("\"Já gastei tanto neste curso ruim que vou até o fim.\" Isso é...", "disciplina de investidor|custo afundado|efeito manada|taxa real", 1, "O que já foi gasto não volta, e não deveria pesar na decisão."),
        V("Conhecer os vieses faz com que eles desapareçam.", False, "Eles continuam. O que ajuda é ter regras definidas com calma."),
        P("Ligue a armadilha à defesa.", "Aversão à perda=Limite definido antes|Manada=Motivo próprio por escrito|Custo afundado=Olhar só para o futuro", "Uma defesa simples para cada armadilha."),
        C("Vender cedo o que sobe e segurar o que cai é um efeito da aversão à ___.", "leitura|bolsa|perda|espera", 2, "Guardar o ganho alivia; assumir a perda dói."),
        M("O que ajuda a decidir melhor?", "Esperar um dia antes de decidir|Escrever o motivo|Decidir com raiva|Definir o limite antes", [0, 1, 3], "Emoção forte e pressa pioram a decisão."),
        O("Coloque em ordem o caminho até uma decisão ruim.", "Ver todos ganhando|Sentir medo de ficar de fora|Comprar sem estudar|Vender no susto", "Interromper no segundo passo evita o resto."),
        V("Um plano escrito antes ajuda quando a emoção aparece.", True, "Ele foi feito com calma e serve de guia na hora difícil."),
        W("Monte a regra de ouro contra os vieses.", "Decida|com calma|antes;|siga|o plano depois.", "A melhor defesa é preparar a decisão antes da emoção.")]),
    "ux_jogos": ("khan_nash cade_cartel", [
        E("Manchete fictícia: \"Companhias aéreas entram em guerra de preços e todas perdem\". Isso lembra...", "o custo afundado|a inflação|o dilema do prisioneiro|o câmbio fixo", 2, "Cada uma age pelo próprio interesse, e o grupo termina pior."),
        E("Manchete fictícia: \"Donos de postos combinam o preço da gasolina\". Isso é...", "concorrência|cartel, que é ilegal|formador de mercado|promoção", 1, "Combinar preços entre concorrentes prejudica o consumidor."),
        V("No equilíbrio de Nash, cada um faz o melhor que pode, dada a escolha do outro.", True, "Por isso ninguém tem motivo para mudar sozinho."),
        C("Quando o jogo se repete, a ___ passa a valer dinheiro.", "sorte|pressa|altura|reputação", 3, "Quem trai perde os negócios futuros."),
        P("Ligue o comportamento ao resultado.", "Todos pescam sem limite=O peixe acaba|Todos respeitam a cota=Há peixe no ano seguinte", "Uma regra pode levar o grupo ao resultado melhor."),
        E("Dois irmãos dividem um bolo: um corta, o outro escolhe. Por que funciona?", "Quem corta tem incentivo para dividir igual|Porque bolo é barato|Porque os dois cortam|Porque a mãe olha", 0, "Se cortar desigual, fica com o menor. A regra muda o jogo."),
        V("Um cartel é estável porque ninguém ganha ao trair.", False, "Cada membro ganharia vendendo um pouco mais barato em segredo."),
        O("Coloque em ordem como pensar num jogo.", "Ver quem são os jogadores|Listar as escolhas de cada um|Ver o resultado de cada combinação|Achar onde ninguém quer mudar", "O último passo é encontrar o equilíbrio."),
        E("Você e um colega dividem um trabalho valendo nota. Qual regra reduz a chance de um só trabalhar?", "Não falar sobre o assunto|Sortear a nota|Dar uma nota individual por parte|Entregar em branco", 2, "O esforço de cada um passa a ter consequência própria."),
        W("Monte a ideia da teoria dos jogos.", "O meu|resultado|depende|da sua|escolha.", "É o que separa um jogo de uma decisão solitária.")]),
}
