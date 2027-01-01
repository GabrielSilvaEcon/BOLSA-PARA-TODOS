"""Aprender > Economia: Reforma tributária do consumo e split payment (CBS, IBS e Imposto Seletivo).

Regras conferidas em 1º/1/2027 na cartilha da Receita (31/12/2026), no comunicado RFB/CGIBS de 30/12/2026 e na LC 214/2025. A data de início já mudou
uma vez (de janeiro para 1º/3/2027): mudou de novo, ajuste aqui. Alíquotas e limites de renda ficam de fora; os 10% dos exemplos são inventados.
Nos outros idiomas a trilha conta o caso do Brasil (app/assets/idiomas/licoes)."""
from __future__ import annotations

from aprender_caderno import C, Caderno, E
from aprender_formatos import M, O, P, V, W

_RFB = "https://www.gov.br/receitafederal/pt-br/"
FONTES_NOVAS = {
    "rt_cartilha": ("Receita Federal: cartilhas da reforma tributária do consumo", _RFB + "centrais-de-conteudo/publicacoes/cartilhas-e-folhetos/cartilhas-da-reforma-tributaria-do-consumo"),
    "rt_split": ("Receita Federal e Comitê Gestor do IBS: comunicado sobre o split payment", _RFB + "assuntos/noticias/2026/dezembro/comunicado-conjunto-rfb-cgibs"),
    "rt_lei": ("Lei Complementar 214/2025", "https://www2.camara.leg.br/legin/fed/leicom/2025/leicomplementar-214-16-janeiro-2025-796905-publicacaooriginal-174141-pl.html"),
    "rt_fazenda": ("Ministério da Fazenda: perguntas e respostas da reforma tributária", "https://www.gov.br/fazenda/pt-br/acesso-a-informacao/acoes-e-programas/reforma-tributaria/perguntas-e-respostas"),
}
K = Caderno("2027-01-01")

K.trilha('ux_reforma', 'economia', 'Reforma tributária', '🧾', 'percent', '#E88B5A',
         'CBS, IBS, split payment, cashback e o calendário até 2033.')

K.licao('lec_rt_muda', 'O que muda nos impostos', '🧾', 'percent', 'iniciante', 'rt_cartilha rt_fazenda',
        'A nota do mercado esconde uma sopa de letras: PIS, Cofins, IPI, ICMS e ISS. A reforma quer trocar a sopa por três nomes.',
        'A reforma tributária muda os impostos **sobre o consumo**, aqueles que vão embutidos em cada compra. O Imposto de Renda é outro assunto.\n\n'
        '**CBS:** é federal. Entra no lugar do PIS e da Cofins.\n\n'
        '**IBS:** é dos estados e dos municípios. Entra aos poucos no lugar do ICMS e do ISS.\n\n'
        '**Imposto Seletivo:** pesa sobre o que a lei considera ruim para a saúde ou para o meio ambiente, como cigarro e bebida alcoólica.\n\n'
        '**E o IPI?** Vai a zero para quase todos os produtos.\n\n'
        '**Por que mudar?** No modelo antigo há imposto cobrado sobre imposto, e cada lugar tem a sua regra. O novo quer uma regra parecida no país todo.\n\n'
        '**Quando?** A cobrança começa em **1º de março de 2027**, e a troca termina em 2033. Conferimos isso em janeiro de 2027. A data já mudou uma vez, então olhe o site da Receita Federal.\n\n'
        '**Em uma frase:** as siglas antigas dão lugar, aos poucos, a CBS, IBS e Imposto Seletivo.',
        E('Esta reforma tributária mexe em quais impostos?', 'Nos do consumo|Nos do salário|Nos da herança|Nos do carro', 'São os que vão embutidos em cada compra. O Imposto de Renda é outro assunto.'),
        P('Ligue cada nome novo ao que ele faz.', 'CBS=Substitui o PIS e a Cofins|IBS=Substitui o ICMS e o ISS|Imposto Seletivo=Pesa sobre cigarro e bebida alcoólica', 'Um é federal, outro é dos estados e municípios, e o terceiro desestimula o consumo.'),
        V('A CBS é um imposto a mais, somado ao PIS e à Cofins.', False, 'Ela entra no lugar dos dois, que deixam de existir.'),
        C('O IBS é o imposto dos estados e dos ___.', 'municípios|bancos|cartórios|países', 'Ele substitui aos poucos o ICMS, dos estados, e o ISS, das cidades.'),
        M('Quais siglas perdem lugar com a reforma?', 'PIS e Cofins|ICMS|CBS|ISS', [0, 1, 3], 'A CBS é uma das que chegam, junto com o IBS.'),
        W('Monte a frase do Imposto Seletivo.', 'O Seletivo pesa|sobre produtos ruins|para a saúde|ou para o ambiente.', 'A ideia é desestimular o consumo desses itens.'),
        O('Coloque em ordem o que fazer com uma notícia de imposto.', 'Ler até o fim, não só o título|Ver a data e quem publicou|Conferir no site oficial|Só então decidir ou avisar alguém', 'Notícia velha de imposto engana tanto quanto notícia falsa.'),
        E('Manchete inventada: "Imposto novo começa amanhã, corra e pague". O que fazer primeiro?', 'Conferir no site oficial|Pagar na hora|Repassar à família|Parar de comprar', 'A pressa é a marca do golpe. As datas certas estão no site da Receita Federal.'))

K.licao('lec_rt_cadeia', 'Imposto só sobre o que você acrescenta', '🧵', 'grafico', 'iniciante', 'rt_cartilha rt_lei rt_fazenda',
        'A fábrica vende para a loja, e a loja vende para você. Se os dois pagam sobre tudo, o mesmo pano é cobrado duas vezes.',
        'O modelo novo é um **IVA**, o imposto sobre valor agregado. Cada empresa paga só sobre o que **acrescentou**.\n\n'
        '**Crédito:** é o imposto já pago na etapa anterior. A empresa desconta esse valor do que deve.\n\n'
        '**Um exemplo com 10%, número inventado:** a fábrica vende por 100 e recolhe 10. A loja vende por 150: deve 15, desconta os 10 e recolhe 5.\n\n'
        '**A soma:** 10 da fábrica mais 5 da loja dão 15. É o mesmo que 10% do preço final, sem imposto sobre imposto.\n\n'
        '**Por fora:** o imposto aparece separado. O preço é 150, o imposto é 15 e a conta dá 165.\n\n'
        '**No destino:** em regra, o IBS fica com o estado e a cidade de quem compra, e não de onde está a fábrica.\n\n'
        '**Quem paga no fim?** O consumidor. As empresas só recolhem a parte delas pelo caminho.\n\n'
        '**Em uma frase:** cada etapa paga sobre o que acrescentou e desconta o que já foi pago antes.',
        E('A loja deve 15 de imposto, e a fábrica já recolheu 10. Quanto a loja recolhe?', '5|10|15|25', '15 − 10 = 5. O que a fábrica pagou virou crédito da loja.'),
        C('O imposto pago na etapa anterior vira um ___ para a empresa.', 'crédito|prejuízo|empréstimo|prêmio', 'Ela desconta esse valor do imposto que deve.'),
        V('No modelo novo, o imposto da etapa anterior é cobrado outra vez na loja.', False, 'A loja desconta o que já foi pago. É isso que acaba com o imposto sobre imposto.'),
        P('Ligue cada etapa ao que ela recolhe, com imposto de 10%.', 'Fábrica vende por 100=10|Loja revende por 150=5|As duas juntas=15', '15 é exatamente 10% do preço final de 150.'),
        E('Preço de 200 e imposto de 10% por fora. Quanto dá a conta?', '220|200|210|180', '10% de 200 são 20, somados no fim: 220.'),
        W('Monte a regra do valor agregado.', 'Cada empresa|paga imposto|só sobre o que|acrescentou.', 'O resto já foi pago por quem veio antes.'),
        O('Coloque o caminho da camiseta em ordem.', 'A tecelagem vende o pano e recolhe|A confecção costura e desconta o crédito|A loja revende e desconta o crédito|O cliente vê o imposto separado na nota', 'A cada etapa, só entra na conta o que foi acrescentado.'),
        M('O que é verdade sobre o imposto cobrado por fora?', 'Aparece separado do preço|É calculado sobre o preço|Some da conta|É somado no fim', [0, 1, 3], 'Ele continua na conta, só que à vista.'))

K.licao('lec_rt_split', 'Split payment: o que é', '✂️', 'moeda', 'iniciante', 'rt_split rt_lei',
        'Uma empresa paga 165 a outra. No caminho, o dinheiro se divide: 150 para quem vendeu, 15 para o imposto. Isso é split payment.',
        '**Split payment** quer dizer **pagamento dividido**. Quando o dinheiro cai, a parte do imposto vai direto para o governo, e o resto vai para quem vendeu.\n\n'
        '**Do jeito comum:** o vendedor recebe tudo e paga o imposto depois.\n\n'
        '**Com o split:** o banco ou a empresa de pagamento usa os dados da nota, separa a CBS e o IBS e entrega o resto ao vendedor.\n\n'
        '**O que ele não é:** não é imposto novo, não é taxa e não é cobrança sobre Pix ou transferência. É outro jeito de pagar um imposto que já existe.\n\n'
        '**Para quem é no começo?** Só para vendas **entre empresas**, e a adesão é opcional. A compra da pessoa comum fica fora da primeira etapa.\n\n'
        '**Quando?** Ele entra aos poucos, a partir de 2027. Conferimos isso em janeiro de 2027.\n\n'
        '**Em uma frase:** o split payment não aumenta o imposto, só muda o caminho do dinheiro.',
        E('O que quer dizer split payment?', 'Pagamento dividido|Pagamento atrasado|Pagamento em dobro|Pagamento perdoado', 'O dinheiro se divide: uma parte é do imposto, a outra é de quem vendeu.'),
        V('O split payment cria uma cobrança nova sobre o Pix.', False, 'Ele só muda o jeito de recolher o imposto da venda. Transferir dinheiro não paga CBS nem IBS.'),
        E('Uma empresa paga 165, sendo 15 de imposto a recolher. Com o split, quanto chega ao vendedor?', '150|165|15|180', 'Os 15 vão direto para o governo, e os 150 vão para quem vendeu.'),
        C('No split payment, o imposto é separado na hora do ___.', 'pagamento|orçamento|transporte|conserto', 'Antes de o dinheiro chegar ao vendedor, a parte do imposto já saiu.'),
        M('O que é verdade na primeira etapa do split payment?', 'É só entre empresas|É opcional|Vale na padaria do bairro|Entra aos poucos', [0, 1, 3], 'A compra do consumidor comum fica fora desta etapa.'),
        O('Coloque o caminho do dinheiro em ordem.', 'A venda sai com a nota|A empresa que comprou paga|O imposto é separado no caminho|O vendedor recebe o resto', 'A nota vem primeiro porque é ela que diz quanto é o imposto.'),
        P('Ligue cada um ao papel no split payment.', 'Nota fiscal=Diz quanto é o imposto|Banco ou empresa de pagamento=Separa a parte do imposto|Vendedor=Recebe o que sobra', 'Sem a nota certa, o sistema não sabe o que separar.'),
        W('Monte a frase que derruba o boato.', 'O split payment|não é imposto novo:|é outro caminho|para o mesmo dinheiro.', 'O valor do imposto não muda por causa dele.'))

K.licao('lec_rt_caixa', 'Split payment no caixa da empresa', '🏪', 'cofre', 'intermediario', 'rt_split rt_lei',
        'Seu Tião vende por 500, recebe 550 e acha que tudo é dele. Com o split, os 50 do imposto nem passam pela gaveta.',
        'Do jeito comum, o dinheiro do imposto passa uns dias na conta da empresa. Tem quem gaste esse valor como se fosse seu, e ele falta na hora de pagar.\n\n'
        '**O que muda no caixa:** com o split, a empresa recebe só a parte dela. Há menos susto, mas também menos dinheiro parado para girar.\n\n'
        '**Venda parcelada:** o imposto é separado um pouco em cada parcela, na mesma proporção.\n\n'
        '**E os créditos?** O sistema consulta quanto daquele imposto já foi pago e separa só a diferença.\n\n'
        '**Se a consulta falhar:** sai o imposto inteiro da nota, e o que passou da conta volta ao vendedor em até **3 dias úteis**, pela lei.\n\n'
        '**Para que serve?** Para o imposto cobrado do cliente chegar mesmo ao destino, com menos sonegação.\n\n'
        '**Como se preparar:** nota certa, preço separado do imposto e uma reserva para o giro.\n\n'
        '**Em uma frase:** dinheiro de imposto nunca foi lucro, e o split payment deixa isso à vista.',
        E('Seu Tião vende por 500 mais 50 de imposto. Quanto é da empresa?', '500|550|50|450', 'Os 50 só passam por ele. Nunca foram lucro.'),
        V('Com o split payment, a empresa pode ficar com menos dinheiro parado para girar.', True, 'O valor do imposto deixa de passar uns dias na conta dela.'),
        C('Na venda parcelada, o imposto é separado em cada ___.', 'parcela|feriado|reunião|vitrine', 'Sai um pouco de cada vez, na mesma proporção.'),
        E('Uma venda tem 100 de imposto e foi paga em 2 parcelas iguais. Quanto de imposto sai de cada uma?', '50|100|200|25', '100 dividido por 2 parcelas iguais dá 50 em cada.'),
        E('A consulta falhou: saíram 100, mas a empresa só devia 60. E os 40?', 'Voltam para o vendedor|Viram multa|Ficam com o banco|Vão para o cliente', 'Pela lei, o que passou da conta volta em até 3 dias úteis.'),
        M('O que ajuda a empresa a se preparar para o split?', 'Emitir a nota certa|Separar preço e imposto|Gastar o dinheiro do imposto|Ter reserva para o giro', [0, 1, 3], 'Quem conta com o dinheiro do imposto sente mais a mudança.'),
        W('Monte o lembrete do caixa.', 'Dinheiro de imposto|passa pela empresa,|mas nunca foi|lucro dela.', 'Separar na hora evita o susto no fim do mês.'),
        O('Coloque em ordem a preparação da loja.', 'Ver quanto do caixa é imposto|Juntar uma reserva para o giro|Acertar o sistema de notas|Decidir se adere ao split', 'Primeiro o diagnóstico, por último a decisão.'))

K.licao('lec_rt_compras', 'O que muda na sua compra', '🛒', 'alvo', 'iniciante', 'rt_cartilha rt_lei',
        '"Cadastre-se aqui e receba o cashback do imposto." O cashback existe. O link é golpe: ninguém precisa de cadastro para isso.',
        '**Na nota:** a CBS e o IBS aparecem separados do preço. Dá para ver quanto é imposto.\n\n'
        '**Cesta básica:** os alimentos da lista nacional, como arroz e feijão, ficam com CBS e IBS **zero**.\n\n'
        '**Alíquota menor:** serviços de saúde e de educação têm 60% de desconto na alíquota. O desconto é no imposto, e não no preço.\n\n'
        '**Cashback:** famílias do CadÚnico com renda de até meio salário mínimo por pessoa recebem de volta uma parte da CBS. Em contas como luz e água volta toda a CBS, até um limite.\n\n'
        '**Como receber:** peça a nota com CPF. A inclusão é automática.\n\n'
        '**Cuidado com golpe:** não existe link de cadastro para o cashback. Salário e transferência por Pix não pagam CBS.\n\n'
        '**E os preços?** Uns podem subir, outros podem cair. Depende do que cada produto pagava antes e de quem vende.\n\n'
        '**Em uma frase:** olhe o imposto na nota, peça CPF e nunca toque em link de cashback.',
        V('Para receber o cashback do imposto, é preciso se cadastrar em um link.', False, 'A inclusão é automática para quem cumpre as regras. Link de cadastro é golpe.'),
        E('A compra tem 10 de CBS, e a família recebe 20% de volta. Quanto volta?', '2|10|20|8', '20% de 10 são 2. A conta é sobre o imposto, e não sobre a compra.'),
        M('O que fica com CBS e IBS zero?', 'Arroz|Feijão|Cigarro|Pão francês', [0, 1, 3], 'Os três estão na Cesta Básica Nacional. O cigarro ainda paga o Imposto Seletivo.'),
        C('Para a compra contar no cashback, peça a nota com ___.', 'CPF|assinatura|foto|carimbo', 'É assim que a Receita sabe de qual família é a compra.'),
        P('Ligue cada compra ao imposto dela.', 'Arroz e feijão=Alíquota zero|Consulta médica=Alíquota menor|Bebida alcoólica=Imposto Seletivo também', 'A lei separa o que é essencial do que quer desestimular.'),
        E('Chega a mensagem: "seu Pix vai pagar CBS, regularize aqui". O que é isso?', 'Golpe|Regra nova|Aviso do banco|Desconto', 'Transferir dinheiro não paga CBS. Não toque no link.'),
        W('Monte a frase do desconto de 60%.', 'Os 60% de desconto|valem no imposto,|e não no preço|da consulta.', 'O preço quem decide continua sendo quem vende.'),
        O('Coloque o cashback de uma compra em ordem.', 'A família pede CPF na nota|A Receita junta as notas|O valor a devolver é calculado|O depósito cai para o responsável', 'O primeiro passo é o único que depende da família.'))

K.licao('lec_rt_quando', 'Quando muda e para quem', '🗓️', 'escudo', 'intermediario', 'rt_cartilha rt_lei',
        'É como trocar os pneus com o carro andando: um de cada vez. A troca dos impostos começa em 2027 e só termina em 2033.',
        '**Em 2026:** foi o ano de teste. Muitas notas já mostraram a CBS e o IBS, sem cobrança.\n\n'
        '**Até 28 de fevereiro de 2027:** PIS, Cofins e IPI seguem como antes.\n\n'
        '**Em 1º de março de 2027:** começam a CBS, o Imposto Seletivo e um IBS bem pequeno.\n\n'
        '**De 2029 a 2032:** o ICMS e o ISS diminuem a cada ano, e o IBS cresce.\n\n'
        '**Em 2033:** o ICMS e o ISS acabam, e o sistema novo fica completo.\n\n'
        '**Quem é MEI:** continua, com a guia fixa de todo mês.\n\n'
        '**Simples Nacional:** continua. A empresa pode escolher pagar a CBS e o IBS fora da guia única.\n\n'
        '**Nanoempreendedor:** é quem ganha pouco por conta própria e não é MEI. Não paga CBS nem IBS. O limite de renda muda com o tempo: confira o do ano.\n\n'
        '**Em uma frase:** a troca vai de 2027 a 2033, e os pequenos têm regras próprias.',
        O('Coloque a reforma na linha do tempo.', 'Ano de teste, sem cobrança|A CBS começa em março|O ICMS e o ISS diminuem|O ICMS e o ISS acabam', 'De 2026 a 2033, uma etapa de cada vez.'),
        E('Em que ano o sistema novo fica completo?', '2033|2027|2029|2040', 'É quando o ICMS e o ISS deixam de existir.'),
        P('Ligue cada um à regra dele.', 'Quem é MEI=Guia fixa todo mês|Nanoempreendedor=Não paga CBS nem IBS|Empresa do Simples=Pode pagar fora da guia única', 'Os pequenos têm regras próprias na reforma.'),
        V('Com a reforma, o MEI deixa de existir.', False, 'O MEI continua, com a guia fixa de todo mês.'),
        C('Com a reforma, o Simples Nacional ___.', 'continua|acaba|dobra de preço|vira banco', 'Ninguém é obrigado a sair dele.'),
        E('Por que a troca leva tantos anos?', 'Para todos se adaptarem|Para cobrar em dobro|Porque falta papel|Por causa da bolsa', 'Preços, sistemas e contas de cidades e estados mudam aos poucos.'),
        M('O que começa em 1º de março de 2027?', 'A CBS|O Imposto Seletivo|O fim do ICMS|Um IBS bem pequeno', [0, 1, 3], 'O fim do ICMS fica para 2033.'),
        W('Monte a frase do nanoempreendedor.', 'Quem ganha pouco|por conta própria|e não é MEI|não paga CBS nem IBS.', 'O limite de renda muda com o tempo. Confira o do ano no site oficial.'))

K.desafio(
    ('lec_rt_muda', E('Manchete inventada: "CBS se soma ao PIS e cria imposto em dobro". Qual é o erro?', 'A CBS substitui o PIS|O PIS é das cidades|A CBS é sobre o salário|Não há erro', 'Quando a CBS começa, o PIS e a Cofins acabam.')),
    ('lec_rt_cadeia', E('A marcenaria compra madeira por 200 e vende a mesa por 300. Com imposto de 10%, quanto ela recolhe?', '10|20|30|50', 'Deve 30 pela mesa e desconta os 20 da madeira.')),
    ('lec_rt_split', V('No split payment, a parte do imposto sai antes de o dinheiro chegar ao vendedor.', True, 'É por isso que se chama pagamento dividido.')),
    ('lec_rt_split', P('Ligue a frase ao veredito.', 'O split payment é um imposto novo=Boato|Ele começa entre empresas=Verdade|Ele já vale em toda compra=Exagero', 'Na primeira etapa ele é opcional, e o consumidor comum fica de fora.')),
    ('lec_rt_caixa', E('Ana recebia 5.500, com 500 de imposto, e gastava tudo. O que o split evita?', 'Gastar o dinheiro do imposto|Ter clientes novos|Emitir nota|Pagar os fornecedores', 'Os 500 nem chegam à conta dela.')),
    ('lec_rt_caixa', C('Pela lei, o imposto separado a mais volta em até três dias ___.', 'úteis|de férias|de chuva|de festa', 'O valor volta para o vendedor quando a conta é refeita.')),
    ('lec_rt_compras', M('Quais atitudes protegem do golpe do imposto?', 'Desconfiar de links|Olhar o site oficial|Passar a senha|Não pagar com pressa', [0, 1, 3], 'Senha não se passa para ninguém.')),
    ('lec_rt_compras', W('Monte a frase do cashback do imposto.', 'O percentual|vale sobre a CBS,|e não sobre|o total da compra.', 'Por isso o valor que volta é menor do que parece.')),
    ('lec_rt_quando', O('Coloque os marcos da reforma em ordem.', '2026: notas de teste|2027: começa a CBS|2029: o IBS passa a crescer|2033: sistema completo', 'São sete anos do teste até o fim da troca.')),
    ('lec_rt_quando', E('Bia é MEI e ouviu que terá de fechar. O que é verdade?', 'O MEI continua com guia fixa|O MEI acabou|O MEI paga em dobro|O MEI virou Simples', 'A guia fixa de todo mês continua.')))

UNIDADES, AULAS, LICOES, NIVEIS = K.unidades, K.aulas, K.licoes, K.niveis
