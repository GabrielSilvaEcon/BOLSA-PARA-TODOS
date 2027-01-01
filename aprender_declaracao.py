"""Aprender > Vida prática: Declaração na prática (passo a passo, pré-preenchida, dependentes, investimentos e carnê-leão).

Regras conferidas em 1º/1/2027 no site da Receita Federal e no "Perguntas e Respostas IRPF 2026". Limites, valores e prazos do ano ficam de fora, porque
mudam a cada declaração. Nos outros idiomas as regras são as de cada país (app/assets/idiomas/licoes)."""
from __future__ import annotations

from aprender_caderno import C, Caderno, E
from aprender_formatos import M, O, P, V, W

_IR = "https://www.gov.br/receitafederal/pt-br/assuntos/meu-imposto-de-renda/"
FONTES_NOVAS = {
    "rf_pr": ("Receita Federal: Perguntas e Respostas IRPF 2026", "https://www.gov.br/receitafederal/pt-br/centrais-de-conteudo/publicacoes/perguntas-e-respostas/dirpf/p-r-irpf-2026-v1-00-2026-04-23.pdf"),
    "rf_leao": ("Receita Federal: Carnê-leão", _IR + "pagamento/carne-leao"),
    "rf_bens": ("Receita Federal: Bens financeiros na declaração", _IR + "preenchimento/manual-mir/patrimonio/bens-financeiros"),
    "rf_retif": ("Receita Federal: Declaração retificadora", _IR + "preenchimento/retificadora"),
    "rf_ajuda": ("Receita Federal: Como preencher e onde ter ajuda", _IR + "preenchimento"),
}
K = Caderno("2027-01-01")

K.trilha('uv_declara', 'especializacoes', 'Declaração na prática', '📝', 'livro', '#FFB03D',
         'Passo a passo, pré-preenchida, dependentes, investimentos e o imposto de todo mês.')

K.licao('lv_dc_passo', 'Passo a passo da entrega', '📝', 'livro', 'iniciante', 'rf_comecar rf_ajuda rf_retif',
        'Dona Cida abriu a declaração, viu um monte de fichas e fechou na hora. Só que quase ninguém precisa preencher todas.',
        '**Onde fazer:** no site, no aplicativo da Receita Federal ou no programa de computador. Os três são grátis.\n\n'
        '**Para entrar no site:** use a conta gov.br de nível prata ou ouro.\n\n'
        '**Como começar:** com a pré-preenchida, com a cópia do ano anterior ou do zero.\n\n'
        '**O que preencher:** o que você ganhou, o que pagou, o que tem e o que deve.\n\n'
        '**Antes de enviar:** compare os dois descontos e veja as pendências. Erro impede o envio. Aviso não impede, mas vale olhar.\n\n'
        '**O resultado:** imposto a pagar, dinheiro a receber ou zero.\n\n'
        '**Depois:** guarde o recibo e os comprovantes por cinco anos. Nenhum papel vai junto.\n\n'
        '**Ajuda de graça:** os NAF, em faculdades parceiras da Receita, orientam quem não pode pagar contador.\n\n'
        '**Em uma frase:** junte os papéis, preencha, confira, envie e guarde o recibo.',
        O('Coloque a entrega da declaração em ordem.', 'Juntar informes e recibos|Preencher as fichas|Conferir pendências e descontos|Enviar e guardar o recibo', 'Quem começa pelos papéis não precisa parar no meio.'),
        E('Na hora de enviar, aparece um erro na tela. O que isso quer dizer?', 'Precisa corrigir para enviar|Já foi aceita|Vai ter multa|Tem dinheiro a receber', 'O erro trava o envio. Falta um dado obrigatório, ou ele foi digitado errado.'),
        V('É preciso mandar os recibos junto com a declaração.', False, 'Nada vai junto. Mas guarde tudo, porque podem pedir depois.'),
        P('Ligue cada ficha ao que entra nela.', 'Rendimentos=Salário e aluguel recebido|Pagamentos=Consulta médica e escola|Bens e direitos=Casa, carro e investimentos', 'É o que você ganhou, o que pagou e o que tem.'),
        C('Depois de enviar, guarde o ___ de entrega.', 'recibo|cartaz|envelope|crachá', 'Ele prova a entrega e ajuda se for preciso corrigir algo.'),
        M('Por onde dá para fazer a declaração com segurança?', 'Site oficial|Aplicativo oficial|Link que chegou no chat|Programa oficial', [0, 1, 3], 'Link que chega por mensagem é a porta preferida do golpe.'),
        W('Monte a ordem de quem não se enrola.', 'Primeiro os papéis,|depois as fichas,|por último|o botão de enviar.', 'Metade do trabalho é ter os papéis na mão.'),
        E('Rui viu um número errado depois de enviar. O que ele faz?', 'Envia a declaração corrigida|Espera a multa chegar|Apaga o programa|Não mexe mais', 'A declaração corrigida se chama retificadora. Quanto antes, melhor.'))

K.licao('lv_dc_pre', 'Pré-preenchida: confira antes de confiar', '🔎', 'lupa', 'iniciante', 'rf_pr rf_faq rf_comecar',
        'Bia abriu a declaração, e ela já veio quase pronta. Só que o dentista não estava lá, e um salário aparecia duas vezes.',
        'A **pré-preenchida** já vem com dados que outros mandaram para a Receita Federal: a empresa, o banco, o médico, a imobiliária.\n\n'
        '**Como ter:** com a conta gov.br de nível prata ou ouro, sua ou de quem você autorizar.\n\n'
        '**O que costuma vir:** salário, saldos, gastos de saúde e os bens da declaração passada.\n\n'
        '**O que pode faltar:** um recibo que ninguém informou ou um bem novo. Também pode vir um valor trocado, porque quem mandou também erra.\n\n'
        '**De quem é a responsabilidade?** Sua. Mesmo o que veio pronto precisa bater com os seus papéis.\n\n'
        '**Faltou ou está errado?** Inclua ou corrija, com o comprovante na mão.\n\n'
        '**A vantagem:** menos digitação, menos erro e menos tempo.\n\n'
        '**Em uma frase:** a pré-preenchida adianta o trabalho, mas quem confere é você.',
        V('Se a declaração já veio preenchida, ninguém precisa conferir.', False, 'A responsabilidade continua sendo de quem declara.'),
        E('O gasto com o dentista não veio pronto, e Bia tem o recibo. O que ela faz?', 'Inclui o gasto|Deixa para lá|Inventa outro valor|Desiste de declarar', 'Com o comprovante na mão, ela pode incluir o que faltou.'),
        P('Ligue cada dado a quem costuma informar.', 'Salário do ano=Empresa|Saldo e rendimento=Banco|Gasto com consulta=Médico ou clínica', 'Por isso os seus papéis precisam bater com os deles.'),
        M('O que conferir em uma declaração que veio pronta?', 'Os salários|Os gastos com desconto|A cor da tela|Os saldos', [0, 1, 3], 'Compare cada número com o informe ou o recibo.'),
        C('Mesmo com tudo pronto, a responsabilidade é de quem ___.', 'declara|contrata|atende|vende', 'Quem envia responde pelo que está escrito.'),
        W('Monte a regra da declaração que vem pronta.', 'Ela adianta o começo,|mas quem confere|com os papéis|é você.', 'Pronta não quer dizer certa.'),
        O('Coloque a conferência em ordem.', 'Abrir a declaração pronta|Comparar com os informes|Corrigir e incluir o que falta|Só então enviar', 'Enviar é sempre o último passo.'),
        E('A empresa informou 50.000, mas os papéis de Léo somam 40.000. Qual é o primeiro passo?', 'Falar com a empresa|Aceitar calado|Apagar o salário|Não declarar', 'Se o erro é dela, ela precisa corrigir o que mandou.'))

K.licao('lv_dc_depend', 'Dependentes: quem entra e quando compensa', '👨‍👩‍👧', 'escudo', 'intermediario', 'rf_faq rf_pr',
        '"Põe a vó como dependente, que o imposto cai." Pode até cair. Mas a aposentadoria da vó entra junto na conta.',
        '**Dependente** é quem entra na sua declaração. Cada um dá um desconto, e os gastos dele com saúde e estudo também podem contar.\n\n'
        '**Quem pode:** filho ou enteado até 21 anos, ou até 24 se estiver na faculdade ou em escola técnica. Cônjuge também. Pais e avós, só com renda baixa.\n\n'
        '**A renda vem junto:** o salário, a aposentadoria e os bens do dependente entram na sua declaração.\n\n'
        '**Um lugar só:** em regra, a mesma pessoa não pode estar em duas declarações. Pais separados precisam combinar.\n\n'
        '**O CPF:** todo dependente precisa ter o seu, até o bebê.\n\n'
        '**Quando compensa?** Quando o desconto e os gastos valem mais do que a renda que entra junto. Teste com e sem a pessoa.\n\n'
        '**Em uma frase:** o dependente traz desconto, mas traz a renda dele também.',
        E('A filha de 20 anos ganha 30.000 no ano, e o desconto por ela é bem menor. O que costuma compensar?', 'Ela declarar por conta própria|Incluir sem contar a renda|Incluir em duas declarações|Esconder o salário', 'Se ela entrar, os 30.000 entram junto e a conta pode subir.'),
        V('Pais separados podem pôr o mesmo filho como dependente nas duas declarações do ano.', False, 'Em regra, cada pessoa só entra em uma. Os dois precisam combinar.'),
        M('O que entra na declaração junto com o dependente?', 'A renda dele|Os bens dele|O boletim dele|Os gastos de saúde dele', [0, 1, 3], 'Não dá para trazer só o desconto e deixar a renda de fora.'),
        C('Para entrar na declaração, o dependente precisa de ___.', 'CPF próprio|carro próprio|emprego fixo|casa própria', 'Vale para todas as idades, até para o bebê.'),
        P('Ligue cada pessoa à regra dela.', 'Filho de 10 anos=Pode ser dependente|Filha de 23 na faculdade=Pode, enquanto estuda|Filho de 30 que trabalha=Declara por conta própria', 'A idade e o estudo mudam a resposta.'),
        W('Monte a regra do dependente.', 'O dependente traz|um desconto,|mas traz também|a renda dele.', 'Por isso nem sempre compensa.'),
        O('Coloque em ordem a decisão sobre um dependente.', 'Ver se a regra permite|Somar os gastos e a renda dele|Testar com e sem ele|Ficar com a conta menor', 'O próprio programa mostra o resultado de cada teste.'),
        E('Com a avó, entram 20.000 de renda e saem 6.000 em descontos. O que houve com a renda que paga imposto?', 'Subiu 14.000|Caiu 6.000|Ficou a mesma|Caiu 14.000', '20.000 − 6.000 = 14.000 a mais. Neste caso, não compensa.'))

K.licao('lv_dc_invest', 'Ações, renda fixa e cripto na declaração', '📈', 'grafico', 'intermediario', 'rf_faq rf_bens rf_pr',
        'Ivo comprou ações por 5.000, e elas subiram para 8.000. Que valor ele declara? 5.000. O que vale é quanto ele pagou.',
        'Um investimento aparece de dois jeitos: **o que você tem** e **o que ele rendeu**.\n\n'
        '**O que você tem:** vai pelo valor de **compra**, e não pelo preço de hoje. Diga também a quantidade e onde está guardado.\n\n'
        '**Renda fixa e conta:** copie os saldos e os rendimentos do informe do banco.\n\n'
        '**Ações:** a nota de corretagem mostra o custo. Comprou em duas datas? Use o custo médio.\n\n'
        '**Vendeu com lucro?** Na bolsa, quando há imposto, ele é pago no mês seguinte. Na declaração, você conta o que já aconteceu.\n\n'
        '**Criptomoedas:** entram nos bens a partir de um certo valor, pelo custo. Trocar uma moeda por outra também conta como venda.\n\n'
        '**O que guardar:** notas, informes e extratos da corretora.\n\n'
        '**Em uma frase:** declare o que pagou, conte o que rendeu e guarde as provas.',
        E('Ivo pagou 5.000 por ações que hoje valem 8.000. Que valor vai na ficha de bens?', '5.000|8.000|3.000|13.000', 'Vale o custo de compra. O lucro só aparece quando ele vender.'),
        V('Se a ação caiu, a pessoa diminui o valor dela na ficha de bens.', False, 'O valor continua sendo o de compra. Subir ou cair não muda a ficha.'),
        E('Uma pessoa comprou 10 ações a 20 e depois 10 a 30. Qual é o custo médio de cada ação?', '25|20|30|50', '200 mais 300 dão 500. Divididos por 20 ações, 25 cada.'),
        C('Trocar uma criptomoeda por outra também conta como ___.', 'venda|presente|aluguel|sorteio', 'Mesmo sem passar por reais, a troca pode gerar lucro.'),
        P('Ligue o investimento ao papel que comprova.', 'Ações na bolsa=Nota de corretagem|CDB e poupança=Informe do banco|Criptomoedas guardadas=Extrato da corretora de cripto', 'Sem o papel, fica difícil provar quanto custou.'),
        M('O que anotar de cada compra de investimento?', 'A data|O preço pago|O palpite do amigo|A quantidade', [0, 1, 3], 'Com esses três, a conta do custo sai fácil.'),
        W('Monte a regra dos bens na declaração.', 'Na declaração,|vale o preço de compra,|e não|o preço de hoje.', 'Por isso as notas de compra valem tanto.'),
        O('Coloque em ordem o caminho de quem vendeu ações com lucro.', 'Achar o custo de compra|Calcular o lucro da venda|Pagar o imposto, se houver|Informar na declaração', 'Sem o custo, não dá para saber o lucro.'))

K.licao('lv_dc_leao', 'Autônomo e aluguel: o imposto de todo mês', '🦁', 'moeda', 'intermediario', 'rf_leao rf_pr',
        'Nara dá aulas particulares, e ninguém desconta imposto do que ela recebe. Então quem faz essa conta é ela, todo mês.',
        'O salário já vem com o imposto descontado. Quem recebe **de outra pessoa** ou **do exterior** faz a própria conta. É o **carnê-leão**.\n\n'
        '**Para quem é:** autônomo pago por pessoa física, quem recebe aluguel de pessoa física e quem ganha de fora do país.\n\n'
        '**Quando pagar:** até o último dia útil do mês seguinte ao que recebeu.\n\n'
        '**Ganhou pouco no mês?** Abaixo do limite de isenção, não há o que pagar naquele mês.\n\n'
        '**O que diminui a conta:** INSS, dependentes e, para o autônomo, o **livro-caixa**, com os gastos do trabalho.\n\n'
        '**O que costuma ficar fora:** combustível e estacionamento. E quem recebe aluguel não usa livro-caixa.\n\n'
        '**Atrasou?** Há multa e juros, que crescem com o tempo.\n\n'
        '**E depois?** Os dados do ano vão para a declaração seguinte.\n\n'
        '**Em uma frase:** se ninguém descontou o imposto, a conta do mês é sua.',
        E('Nara recebe de alunos, que são pessoas comuns. Como ela paga o imposto?', 'Todo mês, pelo carnê-leão|Uma vez a cada dez anos|O aluno desconta|Ela nunca paga', 'Como ninguém desconta, ela mesma calcula e paga.'),
        V('Quem só tem salário, com imposto descontado, precisa do carnê-leão.', False, 'A empresa já desconta. O carnê-leão é para o que chega sem desconto.'),
        E('Nara recebeu por aulas em maio. Até quando ela paga o imposto?', 'No último dia útil de junho|Último dia de maio|Fim de dezembro|Abril do ano seguinte', 'É sempre o último dia útil do mês seguinte.'),
        C('Os gastos do trabalho do autônomo ficam no ___.', 'livro-caixa|álbum|cardápio|mural', 'É a lista do que ele recebeu e gastou para trabalhar.'),
        M('Quais gastos são do trabalho de quem dá aulas em uma sala alugada?', 'Aluguel da sala|Material de aula|Passeio de domingo|Luz da sala', [0, 1, 3], 'Entra o que é preciso para trabalhar, com comprovante.'),
        P('Ligue cada ganho a quem cuida do imposto.', 'Salário com registro=A empresa desconta|Aula paga pelo aluno=Você paga no mês|Aluguel pago por empresa=Quem paga costuma descontar', 'A pergunta é sempre a mesma: alguém já descontou?'),
        W('Monte o lembrete do autônomo.', 'Se ninguém|descontou o imposto,|a conta do mês|é sempre sua.', 'Separar uma parte assim que recebe evita o susto.'),
        O('Coloque o mês do autônomo em ordem.', 'Anotar o que recebeu|Tirar os gastos do trabalho|Calcular o imposto|Pagar até o prazo', 'Feito todo mês, leva poucos minutos.'))

K.desafio(
    ('lv_dc_passo', E('Manchete inventada: "Homem não acha a prova de que declarou". O que teria evitado o aperto?', 'Guardar o recibo de entrega|Enviar duas vezes|Não declarar|Imprimir colorido', 'O recibo prova que a declaração foi entregue.')),
    ('lv_dc_passo', M('Qual pode ser o resultado de uma declaração?', 'Imposto a pagar|Dinheiro a receber|Um prêmio|Zero', [0, 1, 3], 'Depende do que já foi pago durante o ano.')),
    ('lv_dc_pre', C('O que veio errado na declaração pronta deve ser ___.', 'corrigido|ignorado|dobrado|escondido', 'E sempre com o comprovante na mão.')),
    ('lv_dc_pre', E('Qual papel serve para conferir o salário que veio pronto?', 'Informe de rendimentos|Conta de luz|Cupom do mercado|Boletim da escola', 'A empresa entrega esse informe no começo do ano.')),
    ('lv_dc_depend', V('Em regra, a mesma pessoa só pode ser dependente em uma declaração por ano.', True, 'Se aparecer em duas, as duas podem parar na conferência.')),
    ('lv_dc_depend', W('Monte o teste do dependente.', 'Calcule com ele,|calcule sem ele|e fique com|a conta menor.', 'Dois minutos de teste valem mais que um palpite.')),
    ('lv_dc_invest', E('Bruno pagou 6.000 em criptomoedas que hoje valem 9.000. Ele não vendeu. Qual é o custo que ele usa?', '6.000|9.000|3.000|15.000', 'O custo é o que ele pagou. Os 3.000 só viram lucro na venda.')),
    ('lv_dc_invest', P('Ligue a situação ao que vai na declaração.', 'Comprou e guardou=O custo de compra|Vendeu com lucro=O lucro da venda|Recebeu juros=O rendimento do informe', 'Ter, vender e render são coisas diferentes na declaração.')),
    ('lv_dc_leao', O('Nara esqueceu um mês. Coloque o conserto em ordem.', 'Ver quanto recebeu no mês|Calcular com multa e juros|Pagar a guia atualizada|Pôr um lembrete para o próximo', 'Quanto antes ela paga, menor fica a multa.')),
    ('lv_dc_leao', E('Caio mora aqui e trabalha para uma empresa de fora do país. O que ele precisa olhar?', 'O carnê-leão|O seguro do carro|A conta de luz|Nada, é de fora', 'O que vem do exterior costuma chegar sem imposto descontado.')))

UNIDADES, AULAS, LICOES, NIVEIS = K.unidades, K.aulas, K.licoes, K.niveis
