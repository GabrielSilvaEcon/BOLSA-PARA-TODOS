"""Aprender · ESPECIALIZAÇÕES, trilhas novas (Imposto de Renda e Seguros) — SÓ DADOS.

Fontes conferidas em 2026-12-31, por pesquisa nas páginas da Receita Federal e da Susep. Limites, alíquotas e tetos mudam todo ano e ficam de fora:
a lição manda olhar a regra do ano. Nada recomenda seguradora ou produto.
Nos outros idiomas as regras são as de cada país (app/assets/idiomas/licoes)."""
from __future__ import annotations

from aprender_caderno import C, Caderno, E
from aprender_formatos import M, O, P, V, W

FONTES_NOVAS = {
    "rf_regras": ("Ministério da Fazenda — Regras da declaração de 2026",
                  "https://www.gov.br/fazenda/pt-br/assuntos/noticias/2026/marco/receita-federal-anuncia-regras-para-declaracao-do-imposto-de-renda-da-pessoa-fisica-2026"),
    "rf_regimes": ("Receita Federal — Descontos na declaração", "https://www.gov.br/receitafederal/pt-br/assuntos/meu-imposto-de-renda/preenchimento/regimes"),
    "rf_modelo": ("Receita Federal — Deduções legais ou desconto simplificado?",
                  "https://www.gov.br/receitafederal/pt-br/acesso-a-informacao/perguntas-frequentes/imposto-de-renda/dirpf/declaracao/deducoes"),
    "rf_comecar": ("Receita Federal — Por onde começar?", "https://www.gov.br/receitafederal/pt-br/assuntos/meu-imposto-de-renda/preenchimento/por-onde-comecar"),
    "rf_faq": ("Receita Federal — Perguntas frequentes do Imposto de Renda", "https://www.gov.br/receitafederal/pt-br/acesso-a-informacao/perguntas-frequentes/imposto-de-renda/dirpf"),
    "rf_lote": ("Receita Federal — Prioridade na restituição",
                "https://www.gov.br/receitafederal/pt-br/canais_atendimento/fale-conosco/cidadao/irpf/restituicao-do-imposto-de-renda/"
                "sou-contribuinte-com-prioridade-no-recebimento-mas-minha-restituicao-nao-veio-no-1o-lote-o-aconteceu"),
    "ctn": ("Código Tributário Nacional — Lei 5.172/1966 (prazo de cinco anos, art. 173)", "https://www.planalto.gov.br/ccivil_03/leis/l5172compilado.htm"),
    "susep_auto": ("Susep — Seguro de automóveis",
                   "https://www.gov.br/susep/pt-br/assuntos/meu-futuro-seguro/seguros-previdencia-e-capitalizacao/seguros/seguro-de-automoveis"),
    "susep_vida": ("Susep — Seguro de vida e acidentes pessoais",
                   "https://www.gov.br/susep/pt-br/assuntos/meu-futuro-seguro/seguros-previdencia-e-capitalizacao/seguros/seguro-de-vida-e-acidentes-pessoais"),
    "susep_guia": ("Susep — Guia de orientação e defesa do segurado", "https://www2.susep.gov.br/download/cartilha/cartilha_susep2e.pdf"),
}
K = Caderno("2026-12-31")

# ============================================================ Imposto de Renda
K.trilha('uv_ir', 'especializacoes', 'Imposto de Renda', '🦁', 'livro', '#FF8A3D',
         'Quem declara, o que guardar, qual modelo escolher, restituição e malha fina.')

K.licao('lv_ir_quem', 'Quem precisa declarar', '📋', 'livro', 'iniciante', 'rf_regras rf_comecar',
        'Todo ano, em março, a mesma pergunta no grupo da família: "eu preciso declarar?". Ninguém sabe, e todos opinam.',
        'Declarar é **contar** ao governo o que você ganhou, gastou e tem. Não é o mesmo que **pagar**.\n\n'
        '**Quem declara:** quem passou de certos limites no ano anterior. Os mais comuns são a renda, o valor dos bens e operações como venda de imóvel ou na bolsa.\n\n'
        '**Os limites mudam:** confira todo ano no site da Receita Federal, e não em um vídeo antigo.\n\n'
        '**Declarar não é pagar:** se o imposto já foi descontado no salário, a conta final pode dar zero ou até **dinheiro de volta**.\n\n'
        '**Quem não é obrigado também pode:** vale a pena se houve desconto durante o ano.\n\n'
        '**O prazo:** perdeu, tem multa. Deixe um lembrete.\n\n'
        '**Em uma frase:** veja a regra do ano, junte os papéis cedo e entregue no prazo.',
        E('O que é a declaração do Imposto de Renda?', 'Um acerto de contas do ano que passou|Um novo imposto|Um empréstimo do governo|Uma multa', 'Ela compara o que você já pagou com o que devia ter pago.'),
        V('Todo mundo que declara precisa pagar mais imposto.', False, 'A conta pode dar imposto a pagar, zero ou dinheiro de volta.'),
        E('Onde confirmar se você precisa declarar neste ano?', 'No site oficial do órgão de impostos|Em um vídeo de três anos atrás|No grupo da família|Na loja da esquina', 'Os limites mudam. Só vale a regra do ano.'),
        P('Ligue a situação ao que pode acontecer.', 'Pagou mais do que devia no ano=Recebe de volta|Pagou menos do que devia=Paga a diferença|Entregou depois do prazo=Pode ter multa', 'O resultado só aparece quando a declaração fica pronta.'),
        W('Monte a frase sobre declarar.', 'Declarar é contar|o que aconteceu,|e nem sempre|é pagar.', 'Muita gente deixa de receber dinheiro por medo de declarar.'),
        C('Quem não é obrigado a declarar, mas teve imposto descontado, pode declarar para ___.', 'receber de volta|pagar em dobro|mudar de emprego|ganhar pontos', 'Sem a declaração, o dinheiro fica com o governo.'),
        M('O que costuma obrigar alguém a declarar?', 'Renda acima do limite do ano|Venda de um imóvel com lucro|Ter um animal de estimação|Bens acima de certo valor', [0, 1, 3], 'A lista completa sai todo ano no site oficial.'),
        O('Coloque a preparação em ordem.', 'Ver a regra do ano|Juntar os documentos|Preencher e revisar|Entregar no prazo e guardar o recibo', 'O recibo será útil no ano seguinte.'))

K.licao('lv_ir_papeis', 'O que guardar durante o ano', '🗂️', 'cofre', 'iniciante', 'rf_comecar rf_faq ctn',
        'Na última noite do prazo, Otávio procura um recibo de dentista de janeiro. Achou três garantias de liquidificador.',
        'Declarar é fácil para quem guardou os papéis e um castigo para quem não guardou.\n\n'
        '**Do que você ganhou:** o informe de rendimentos da empresa, dos bancos e das corretoras. Ele chega no começo do ano.\n\n'
        '**Do que você gastou:** recibos de saúde e de educação, com nome, documento e data de quem recebeu.\n\n'
        '**Do que você tem:** documentos de imóvel, carro e investimentos, com o valor **de compra**.\n\n'
        '**Por quanto tempo:** pelo menos **cinco anos**. É o prazo em que podem pedir explicações.\n\n'
        '**O jeito fácil:** uma pasta no celular por ano. Recebeu, fotografou, guardou.\n\n'
        '**Em uma frase:** dois minutos por mês valem mais que uma noite inteira na véspera.',
        E('Por quanto tempo guardar os comprovantes da declaração?', 'Pelo menos cinco anos|Uma semana|Até entregar|Um mês', 'É o prazo em que o governo ainda pode pedir as provas.'),
        P('Ligue o documento ao que ele prova.', 'Informe da empresa=O que você ganhou|Recibo do dentista=Um gasto com saúde|Contrato do imóvel=O que você tem', 'Ganhos, gastos e bens: as três pastas do ano.'),
        V('Um papel escrito "paguei 500 no médico", sem nome nem data, serve de comprovante.', False, 'Precisa mostrar quem recebeu, quem pagou, a data e o serviço.'),
        W('Monte o hábito do ano todo.', 'Recebeu o recibo,|tire uma foto|e guarde|na pasta do ano.', 'Papel some e apaga. A foto na nuvem fica.'),
        C('Na declaração brasileira, o imóvel aparece, em geral, pelo valor da ___.', 'compra feita|venda sonhada|conta de luz|apólice', 'O valor não é atualizado só porque o mercado subiu.'),
        E('Otávio mudou de emprego em junho. De quantas empresas ele precisa do informe?', 'Das duas|Só da última|Só da primeira|De nenhuma', 'Esquecer a renda de uma delas é um dos erros mais comuns.'),
        M('O que um bom recibo de saúde precisa ter?', 'Nome de quem recebeu|Data e valor|A cor da parede do consultório|Nome de quem foi atendido', [0, 1, 3], 'Peça completo na hora. Depois, é mais difícil.'),
        O('Coloque a organização do ano em ordem.', 'Criar a pasta em janeiro|Guardar cada recibo que chega|Juntar os informes no começo do ano seguinte|Preencher a declaração', 'Quando chega a hora, o trabalho já está quase pronto.'))

K.licao('lv_ir_modelo', 'Completa ou simplificada', '⚖️', 'balanca', 'intermediario', 'rf_regimes rf_modelo',
        'Dois caminhos levam ao mesmo lugar: um tem desconto pronto, o outro pede a lista dos gastos. Qual é o mais curto?',
        'Há duas formas de diminuir a renda sobre a qual o imposto é calculado. Você escolhe **uma**.\n\n'
        '**Simplificada:** um desconto pronto de **20%** da renda tributável, até um teto que muda. Não precisa provar gasto nenhum.\n\n'
        '**Completa (deduções legais):** você soma os gastos que a lei permite, como saúde, educação até um limite, dependentes e previdência.\n\n'
        '**A regra prática:** se a soma dos gastos permitidos passa do desconto pronto, a completa ganha.\n\n'
        '**Exemplo (hipotético):** renda de 60.000. O desconto pronto dá 12.000. Quem tem 15.000 em deduções fica melhor na completa.\n\n'
        '**Não precisa adivinhar:** o programa mostra o resultado das duas.\n\n'
        '**Em uma frase:** preencha tudo e escolha a que cobra menos.',
        E('Renda de 60.000 e 5.000 em gastos permitidos. O desconto pronto dá 12.000. Qual forma tende a ser melhor?', 'A simplificada|A completa|As duas juntas|Nenhuma', '12.000 de desconto é mais do que 5.000.'),
        E('Agora os gastos permitidos somam 15.000, contra os mesmos 12.000. E então?', 'A completa passa a valer mais|A simplificada continua melhor|Dá para somar os dois|Não faz diferença', 'A soma dos gastos passou do desconto pronto.'),
        V('Dá para usar o desconto pronto e ainda somar os gastos com saúde.', False, 'É um ou outro. O desconto pronto substitui todos os gastos.'),
        W('Monte a regra da escolha.', 'Preencha tudo,|compare as duas|e fique com|a que cobra menos.', 'O programa faz a comparação sozinho.'),
        P('Ligue a pessoa ao caminho mais provável.', 'Mora só e gasta pouco com saúde=Simplificada|Tem filhos e paga plano de saúde=Completa|Está em dúvida=Comparar as duas', 'São tendências. Quem decide é a conta.'),
        C('Na forma simplificada, você não precisa ___ os seus gastos.', 'comprovar|pagar|lembrar|fazer', 'O desconto é igual para quem gastou muito e para quem gastou pouco.'),
        M('O que costuma entrar na soma da forma completa?', 'Gastos com saúde|Dependentes|A troca do celular|Previdência', [0, 1, 3], 'Cada item tem suas regras e, às vezes, um limite.'),
        O('Coloque a escolha da forma de declarar em ordem.', 'Lançar todas as rendas|Lançar os gastos permitidos|Ver o resultado das duas formas|Escolher a melhor e entregar', 'Quem pula o segundo passo pode pagar mais sem saber.'))

K.licao('lv_ir_malha', 'Malha fina: o que é e como sair', '🕸️', 'lupa', 'intermediario', 'rf_faq rf_lote',
        'Vera recebeu o aviso e não dormiu. Era um número trocado: 1.350 em vez de 1.530. Cinco minutos, resolvido.',
        'O governo **cruza** o que você contou com o que os outros contaram: a empresa, o banco, o médico. Quando não bate, a declaração para para conferência. É a **malha fina**.\n\n'
        '**Por que acontece:** renda esquecida, número digitado errado, gasto sem comprovante, dependente em duas declarações.\n\n'
        '**Não é acusação:** muitas vezes é só um engano.\n\n'
        '**Como saber:** consulte pelo site ou aplicativo oficial, com a sua conta gov.br. Não espere uma carta.\n\n'
        '**Como sair:** se errou, envie uma **retificadora**, que é a declaração corrigida. Se está certo, separe as provas.\n\n'
        '**Cuidado com golpe:** desconfie de mensagem com link e ameaça.\n\n'
        '**Em uma frase:** confira o andamento, corrija cedo e só use o site oficial.',
        E('Por que uma declaração cai na malha fina?', 'As informações não batem|A pessoa é pobre|O computador é antigo|Foi entregue cedo', 'O que você contou difere do que a empresa ou o médico contou.'),
        V('Cair na malha fina quer dizer que a pessoa cometeu um crime.', False, 'Na maior parte das vezes é um erro simples, que se corrige.'),
        E('Vera digitou 1.350 em vez de 1.530. O que fazer?', 'Enviar a declaração corrigida|Esperar o ano que vem|Apagar o aplicativo|Pagar a alguém pelo link que chegou', 'A correção substitui a anterior.'),
        W('Monte o cuidado contra golpe.', 'Recebeu um aviso?|Não toque no link:|entre você mesmo|no site oficial.', 'Mensagem com ameaça e pressa é o disfarce preferido.'),
        P('Ligue o erro ao cuidado que evita.', 'Esquecer uma renda=Juntar todos os informes|Trocar um número=Revisar antes de enviar|Lançar gasto sem prova=Guardar os recibos', 'Dez minutos de revisão poupam meses de espera.'),
        C('A declaração enviada para corrigir a anterior se chama ___.', 'retificadora|simplificada|premiada|provisória', 'Ela entra no lugar da que tinha o erro.'),
        M('Quais erros costumam levar à malha fina?', 'Dependente em duas declarações|Renda esquecida|Entregar no primeiro dia|Gasto de saúde sem recibo', [0, 1, 3], 'Entregar cedo não é erro, e ainda dá tempo de corrigir.'),
        O('Coloque a saída da malha fina em ordem.', 'Consultar o motivo no site oficial|Comparar com os seus documentos|Corrigir, se houver erro|Acompanhar até ser liberada', 'Se tudo estiver certo, guarde as provas para apresentar.'))

K.licao('lv_ir_volta', 'Restituição: o dinheiro que volta', '💸', 'moeda', 'iniciante', 'rf_lote rf_regras',
        'Caiu um dinheiro do governo na conta de Bruna. Ela comemorou o presente. Mas aquele dinheiro sempre foi dela.',
        '**Restituição** é a devolução do imposto que você pagou **a mais** durante o ano. Não é prêmio: é troco.\n\n'
        '**Quem recebe antes:** ela sai em **lotes**. Alguns grupos têm prioridade, como pessoas mais velhas. Depois conta a data: quem entrega cedo e sem erro tende a receber antes.\n\n'
        '**Erro atrasa:** com pendência, a devolução espera.\n\n'
        '**Onde cai:** em uma conta **no seu nome**. Confira os dados.\n\n'
        '**Antecipar no banco?** É um empréstimo, com juros. Só faz sentido para trocar uma dívida mais cara.\n\n'
        '**Bom uso:** dívida cara, reserva, ou um plano que já existia.\n\n'
        '**Em uma frase:** é o seu dinheiro voltando, então dê a ele um destino antes que chegue.',
        E('O que é a restituição?', 'Imposto pago a mais que volta|Um prêmio do governo|Um empréstimo|Um aumento de salário', 'Durante o ano foi descontado mais do que o devido.'),
        E('Bruna teve 2.000 descontados no ano, e o imposto devido era 1.400. Quanto ela recebe?', '600|2.000|1.400|3.400', '2.000 menos 1.400 são 600 de volta.'),
        V('Antecipar a restituição em um banco não tem custo.', False, 'É um empréstimo com juros. Compare com o tempo que falta esperar.'),
        W('Monte a frase da fila.', 'Quem entrega cedo|e sem erro|costuma receber|antes.', 'A prioridade de alguns grupos vem primeiro.'),
        C('Se houver erro na declaração, a restituição ___ até a correção.', 'fica parada|dobra|vira prêmio|vai para outra pessoa', 'Por isso revisar vale mais do que correr.'),
        P('Ligue a situação ao melhor uso do dinheiro.', 'Dívida no cartão=Pagar a dívida|Sem dívida e sem reserva=Começar a reserva|Reserva pronta=Pôr em um plano', 'O destino depende de onde você está.'),
        M('O que pode atrasar a restituição?', 'Conta bancária errada|Renda que não bate|Entregar no começo do prazo|Número digitado errado', [0, 1, 3], 'Entregar no começo costuma adiantar.'),
        O('Coloque o caminho da restituição em ordem.', 'Entregar a declaração|Acompanhar o andamento|Corrigir uma pendência, se houver|Receber na conta', 'O acompanhamento é gratuito, no site oficial.'))

K.desafio(
    ('lv_ir_quem', E('O primo garante: "ganhei pouco, então não preciso ver nada". O que ele esqueceu?', 'Que bens e vendas também contam|Que ganhar pouco é proibido|Que o prazo acabou|Que só empresas declaram', 'A renda é um dos critérios, e não o único.')),
    ('lv_ir_papeis', E('Manchete inventada: "Contribuinte perde desconto por recibo sem nome". Qual é a lição?', 'Pedir o recibo completo na hora|Nunca ir ao médico|Pagar sem recibo|Inventar os dados', 'Sem os dados, o gasto não é aceito.')),
    ('lv_ir_modelo', E('Renda de 50.000, desconto pronto de 20% e 13.000 em gastos permitidos. Qual forma desconta mais?', 'A completa, com 13.000|A simplificada, com 10.000|A soma, com 23.000|Dá empate', '20% de 50.000 são 10.000, menos que 13.000.')),
    ('lv_ir_malha', V('Se a declaração está certa e foi parada, vale separar os comprovantes.', True, 'Eles mostram que o que você contou é verdade.')),
    ('lv_ir_volta', C('A restituição é parecida com receber um ___.', 'troco|presente de aniversário|salário novo|empréstimo barato', 'Você pagou a mais, e a diferença volta.')),
    ('lv_ir_quem', W('Monte a dica do prazo.', 'Quem começa cedo|tem tempo|de achar o papel|que falta.', 'Na última noite, o site também fica cheio.')),
    ('lv_ir_malha', E('Chega uma mensagem: "seu nome será bloqueado, pague aqui". O que fazer?', 'Não tocar e consultar o site oficial|Pagar logo|Mandar seus dados|Repassar aos amigos', 'O golpe usa medo e pressa. A consulta oficial é grátis.')),
    ('lv_ir_papeis', P('Ligue a pasta ao que vai dentro.', 'Ganhos=Informes da empresa e do banco|Gastos=Recibos de saúde e educação|Bens=Documentos da casa e do carro', 'Três pastas por ano resolvem quase tudo.')),
    ('lv_ir_volta', M('Quais são bons destinos para a restituição?', 'Quitar o cartão|Reforçar a reserva|Apostar tudo|Pagar as contas do começo do ano', [0, 1, 3], 'Dinheiro com destino marcado não some.')),
    ('lv_ir_modelo', O('Coloque o ano do contribuinte em ordem.', 'Guardar recibos o ano todo|Receber os informes|Comparar as duas formas|Entregar e acompanhar', 'Tudo começa muito antes do prazo.')))

# ============================================================ Seguros
K.trilha('uv_seguros', 'especializacoes', 'Seguros', '🛡️', 'escudo', '#5AD1A0',
         'Como funciona, carro, vida, casa e celular, e quando o seguro não vale a pena.')

K.licao('lv_sg_como', 'Como funciona um seguro', '☂️', 'escudo', 'iniciante', 'susep_guia susep_auto',
        'Mil vizinhos põem 100 em um pote. A casa de um pega fogo, e o pote paga. Acabaram de inventar o seguro.',
        'Seguro é **dividir um prejuízo grande** entre muita gente que paga pouco.\n\n'
        '**Prêmio do seguro:** é o que **você paga**. O nome engana: não é o que se ganha.\n\n'
        '**Sinistro:** é o problema acontecendo, como a batida, o roubo ou o incêndio.\n\n'
        '**Indenização:** é o que a seguradora paga a você.\n\n'
        '**Franquia:** é a parte do prejuízo que **fica com você**. Conserto de 5.000 com franquia de 2.000: a seguradora paga 3.000.\n\n'
        '**Apólice:** é o contrato. Leia o que está **coberto** e, principalmente, o que **não está**.\n\n'
        '**Antes de assinar:** veja se a seguradora e o corretor têm registro na Susep.\n\n'
        '**Em uma frase:** você troca um risco enorme por um custo pequeno e certo.',
        P('Ligue a palavra do seguro ao significado.', 'Prêmio do seguro=O que você paga|Indenização=O que a seguradora paga|Franquia do seguro=A parte que fica com você', 'O primeiro nome confunde muita gente.'),
        E('O conserto custou 5.000, e a franquia é de 2.000. Quanto a seguradora paga?', '3.000|5.000|2.000|7.000', '5.000 menos a parte que fica com você.'),
        V('No seguro, "prêmio" é o dinheiro que você recebe depois do acidente.', False, 'Prêmio é o que você paga pelo seguro. O que se recebe é a indenização.'),
        W('Monte a ideia do seguro.', 'Muita gente|paga um pouco|para ninguém|perder tudo.', 'É por isso que quem nunca usa também ajuda.'),
        E('O amassado custa 1.200, e a franquia é de 2.000. O que acontece?', 'Você paga o conserto sozinho|A seguradora paga 800|A seguradora paga tudo|O seguro acaba', 'O prejuízo ficou abaixo da parte que é sua.'),
        C('O documento que diz o que está e o que não está coberto se chama ___.', 'apólice|fatura do cartão|recibo|bilhete', 'A parte do que não está coberto é a mais importante.'),
        M('O que conferir antes de contratar?', 'O que não está coberto|O valor da franquia|O brinde do corretor|O registro da seguradora', [0, 1, 3], 'A consulta do registro é gratuita, no site oficial.'),
        O('Coloque a história de um seguro em ordem.', 'Contratar e receber a apólice|Pagar o prêmio|Acontecer o problema e avisar a seguradora|Receber a indenização', 'Avise logo: demorar pode atrapalhar o pagamento.'))

K.licao('lv_sg_carro', 'Seguro do carro', '🚗', 'escudo', 'iniciante', 'susep_auto susep_guia',
        'Zeca bateu de leve em um carro de luxo. O dele custou 900. O do outro, 38.000.',
        'O maior risco do trânsito nem sempre é o **seu** carro. É o que você pode causar **aos outros**.\n\n'
        '**Terceiros:** cobre danos ao carro e às pessoas do outro lado. É a parte mais barata e uma das mais importantes.\n\n'
        '**Seu carro:** pode cobrir batida, roubo e incêndio, ou só parte disso.\n\n'
        '**Perda total:** quando o conserto não compensa. No seguro do carro, nesse caso, **não se cobra franquia**.\n\n'
        '**Franquia maior, preço menor:** vale para quem tem reserva para pagá-la.\n\n'
        '**Diga a verdade:** onde o carro dorme, quem dirige. Informação falsa pode fazer você perder a cobertura.\n\n'
        '**Compare:** peça três cotações com **as mesmas** coberturas.\n\n'
        '**Em uma frase:** proteja primeiro o prejuízo que você não conseguiria pagar.',
        E('Zeca causou 38.000 de prejuízo no carro de outra pessoa. Que cobertura paga isso?', 'A de danos a terceiros|A do rádio|A de vidros|A do próprio carro', 'Terceiros são as pessoas que sofreram o dano que você causou.'),
        V('Mentir sobre quem dirige o carro só deixa o seguro mais barato, sem outro efeito.', False, 'A seguradora pode negar o pagamento bem na hora em que você precisa.'),
        E('Franquia de 4.000 deixa o seguro 600 mais barato por ano. Para quem faz sentido?', 'Quem tem reserva para pagar a franquia|Quem não tem nada guardado|Quem bate todo mês|Ninguém', 'Sem reserva, a franquia alta vira uma dívida no dia da batida.'),
        W('Monte a regra da cotação.', 'Só dá para comparar|o preço|se as coberturas|forem iguais.', 'O mais barato pode ser só o que cobre menos.'),
        P('Ligue a cobertura ao que ela protege.', 'Danos a terceiros=O prejuízo dos outros|Roubo e furto=O carro que sumiu|Batida=O conserto do seu carro', 'Você pode contratar juntas ou só algumas.'),
        C('Quando o conserto não compensa, a seguradora considera ___.', 'perda total|desconto|franquia dupla|revisão', 'Paga-se o valor combinado do carro, e não o conserto.'),
        M('O que costuma mudar o preço do seguro?', 'A região onde o carro fica|A idade de quem dirige|O nome do cachorro|O modelo do carro', [0, 1, 3], 'O preço acompanha o risco de roubo e de batida.'),
        O('Coloque em ordem o que fazer depois de uma batida.', 'Ver se há feridos e pedir socorro|Sinalizar o local|Fotografar e trocar contatos|Avisar a seguradora', 'Pessoas primeiro. O carro espera.'))

K.licao('lv_sg_vida', 'Seguro de vida: para quem fica', '❤️', 'escudo', 'iniciante', 'susep_vida susep_guia',
        'Ele não protege a vida de quem paga. Protege a vida de quem ficaria sem aquele salário.',
        'O seguro de vida paga um valor a quem você escolher, os **beneficiários**, se você faltar. Alguns também pagam em caso de invalidez ou doença grave.\n\n'
        '**A pergunta que decide:** alguém depende do **seu** dinheiro? Filhos, companheiro, pais? Se ninguém depende, talvez não seja prioridade.\n\n'
        '**Que valor:** pense em quantos anos de contas a família precisaria. Gasto de 3.000 por mês durante 3 anos são 108.000.\n\n'
        '**Diga a verdade sobre a saúde:** esconder uma doença pode anular o pagamento.\n\n'
        '**Mantenha em dia:** mude os beneficiários depois de casamento, filho ou separação. E conte à família que o seguro existe.\n\n'
        '**Já tem um?** Muitas empresas oferecem. Veja antes de pagar outro.\n\n'
        '**Em uma frase:** é para quem depende de você, e pelo tempo em que depender.',
        E('Quem mais precisa de um seguro de vida?', 'Quem sustenta filhos pequenos|Quem mora só e não sustenta ninguém|Um bebê|Quem já tem fortuna', 'O seguro substitui a renda que os outros perderiam.'),
        E('A família gasta 3.000 por mês, e a ideia é cobrir 3 anos. Qual é o valor?', '108.000|36.000|9.000|300.000', '3.000 vezes 36 meses são 108.000.'),
        V('Depois de contratar, os beneficiários nunca mais podem ser trocados.', False, 'Em geral dá para trocar. Revise sempre que a família mudar.'),
        W('Monte a pergunta do seguro de vida.', 'Se eu faltar,|quem fica|sem dinheiro|para viver?', 'Se a resposta for "ninguém", há outras prioridades.'),
        C('Quem recebe o dinheiro do seguro de vida se chama ___.', 'beneficiário|corretor|fiador|avalista', 'É você quem escolhe, na proposta.'),
        P('Ligue a fase da vida à necessidade.', 'Solteiro sem dependentes=Costuma ser baixa|Filhos pequenos=Costuma ser alta|Filhos adultos que se sustentam=Tende a diminuir', 'O seguro acompanha a fase, e não o contrário.'),
        M('O que a família precisa saber?', 'Que o seguro existe|Onde está a apólice|A senha do seu banco|Com quem falar na seguradora', [0, 1, 3], 'Seguro que ninguém conhece pode nunca ser pedido.'),
        O('Coloque a escolha do seguro de vida em ordem.', 'Ver quem depende de você|Ver se a empresa já oferece|Calcular o valor necessário|Comparar propostas', 'Só compare preço depois de saber de quanto precisa.'))

K.licao('lv_sg_casa', 'Seguro da casa e do celular', '🏠', 'predio', 'iniciante', 'susep_guia bcb_caderno',
        'Muita gente segura o celular de 2.000 e deixa sem seguro a casa de 200.000. O bolso ri da ordem.',
        'Pense no **tamanho do estrago**, e não em qual você usa mais.\n\n'
        '**Casa:** incêndio, vendaval, raio, roubo, dano ao vizinho. É um prejuízo raro e enorme, e o seguro costuma custar pouco perto do que protege.\n\n'
        '**Mora de aluguel?** Veja o que o seguro do prédio e o do dono cobrem. Em geral, **os seus móveis** ficam de fora.\n\n'
        '**Celular:** leia com calma. Muitos cobrem **roubo**, com ameaça, e não a perda ou o furto sem sinal de arrombamento. Some prêmio e franquia.\n\n'
        '**Exemplo (hipotético):** celular de 2.000, seguro de 500 por ano e franquia de 500. Em dois anos você pagou 1.000 para receber, no máximo, 1.500.\n\n'
        '**Em uma frase:** segure o que quebraria você, e não o que só irrita.',
        E('Qual prejuízo é mais difícil de pagar sozinho?', 'Um incêndio na casa|Uma tela trincada|Um fone perdido|Um copo quebrado', 'O seguro faz mais sentido onde o estrago é enorme.'),
        E('Seguro de 500 por ano, durante dois anos, mais franquia de 500. Quanto você gastaria para trocar um celular de 2.000?', '1.500|500|1.000|2.000', '1.000 de prêmios e 500 de franquia. Sobra pouca vantagem.'),
        V('Todo seguro de celular cobre a perda do aparelho no ônibus.', False, 'Muitos só cobrem roubo com ameaça. Leia o que não está coberto.'),
        W('Monte a regra da prioridade.', 'Primeiro proteja|o que você não consegue|pagar de novo|sozinho.', 'O resto pode sair da reserva.'),
        P('Ligue o bem à pergunta mais útil.', 'Casa própria=Cobre incêndio e dano ao vizinho?|Casa alugada=Os meus móveis estão incluídos?|Celular=Cobre perda ou só roubo?', 'Cada um tem um ponto que costuma ficar de fora.'),
        C('Quem mora de aluguel deve ver se o seguro cobre os seus ___.', 'móveis|vizinhos de porta|amigos|sapatos', 'O seguro do prédio protege as paredes, e não o que é seu lá dentro.'),
        M('O que um seguro de casa pode cobrir?', 'Incêndio|Vendaval|Falta de limpeza|Dano causado ao vizinho', [0, 1, 3], 'Desgaste e falta de manutenção ficam de fora.'),
        O('Coloque os bens do que mais precisa de seguro ao que menos precisa.', 'A casa|O carro|O notebook|O fone de ouvido', 'A ordem segue o tamanho do prejuízo.'))

K.licao('lv_sg_quando', 'Quando o seguro não vale a pena', '🤔', 'balanca', 'intermediario', 'cdc susep_guia bcb_caderno',
        'No caixa: "quer proteger a sua torradeira por mais dois anos?". A torradeira custou 90. A proteção, 40.',
        'Seguro não é bom nem ruim. É uma **conta**: quanto custa, qual é a chance e se você aguentaria o prejuízo.\n\n'
        '**Não costuma valer:** quando o prejuízo é pequeno, cabe na reserva ou já está coberto por outra garantia.\n\n'
        '**Garantia estendida:** é um seguro vendido junto com o produto, e é **opcional**. Lembre que já existem a garantia da lei e a do fabricante.\n\n'
        '**Seguro duplicado:** o cartão, a empresa ou o condomínio podem já cobrir.\n\n'
        '**Empurrado:** ninguém pode obrigar você a levar um seguro para liberar outra compra.\n\n'
        '**A reserva é o seu próprio seguro:** ela cuida do que é pequeno, e a seguradora, do que é grande.\n\n'
        '**Em uma frase:** se você consegue pagar o estrago sem sofrer, provavelmente não precisa do seguro.',
        E('A torradeira custa 90, e a proteção, 40. Qual é a escolha mais sensata?', 'Recusar e usar a reserva se quebrar|Aceitar sempre|Comprar duas proteções|Parcelar a proteção', 'O prejuízo é pequeno, e a proteção custa quase metade do produto.'),
        W('Monte o teste do seguro.', 'Se eu consigo|pagar o estrago|sem sofrer,|não preciso do seguro.', 'O teste funciona para quase todo caso.'),
        V('A garantia estendida é obrigatória na compra de um eletrodoméstico.', False, 'Ela é opcional. Se vier na nota sem você pedir, mande tirar.'),
        P('Ligue o risco a quem deve cuidar dele.', 'Pneu furado=A sua reserva|Incêndio na casa=A seguradora|Defeito no primeiro mês=A garantia do produto', 'Três proteções, cada uma para um tamanho de problema.'),
        C('Pagar por uma cobertura que o cartão já oferece é ter um seguro ___.', 'duplicado|gratuito|vencido|premiado', 'Veja os benefícios que você já tem antes de contratar.'),
        E('"Só libero o financiamento com o seguro desta loja." O que está errado?', 'Obrigar a levar um para ter o outro|Oferecer financiamento|Ter uma loja|Falar de seguro', 'Isso é venda casada. Você pode recusar.'),
        M('Quando o seguro costuma valer a pena?', 'O prejuízo seria enorme|Outras pessoas dependem de você|O produto custa pouco|Você não teria como pagar sozinho', [0, 1, 3], 'Quanto maior o estrago possível, mais sentido ele faz.'),
        O('Coloque as perguntas em ordem antes de contratar.', 'Qual é o pior prejuízo possível?|Eu conseguiria pagar?|Já tenho alguma cobertura?|O preço compensa?', 'Se a segunda resposta for sim, talvez nem precise das outras.'))

K.desafio(
    ('lv_sg_como', E('Conserto de 8.000 e franquia de 2.500. Quanto sai do seu bolso?', '2.500|5.500|8.000|10.500', 'A franquia é a sua parte. A seguradora paga 5.500.')),
    ('lv_sg_carro', E('Manchete inventada: "Motorista informa outra cidade para pagar menos e fica sem indenização". Qual foi o erro?', 'Dar informação falsa à seguradora|Morar longe|Pagar em dia|Ter um carro', 'O preço foi calculado sobre um risco que não era o verdadeiro.')),
    ('lv_sg_vida', E('Tânia sustenta a mãe e uma filha. Rui mora só e ninguém depende dele. Quem precisa mais do seguro de vida?', 'Tânia|Rui|Os dois igual|Nenhum', 'Duas pessoas ficariam sem renda se Tânia faltasse.')),
    ('lv_sg_casa', V('O seguro do prédio costuma pagar os móveis do inquilino.', False, 'Em geral ele cuida do prédio. Os seus móveis pedem um seguro próprio.')),
    ('lv_sg_quando', M('Quais proteções muita gente já tem sem saber?', 'Benefícios do cartão|Seguro da empresa|Seguro do vizinho|Garantia da lei', [0, 1, 3], 'Listar o que já existe evita pagar duas vezes.')),
    ('lv_sg_como', W('Monte a frase do nome que engana.', 'No seguro,|quem paga o prêmio|é o cliente,|e não a seguradora.', 'É a palavra que mais confunde nos contratos.')),
    ('lv_sg_carro', C('Quem não tem reserva deve evitar um seguro com franquia muito ___.', 'alta|baixa|clara|simpática', 'No dia da batida, ela precisa ser paga.')),
    ('lv_sg_quando', P('Ligue o caso à decisão.', 'Casa onde você mora=Vale olhar com atenção|Fone de 80=Não compensa|Cobertura que o cartão já dá=Seria pagar duas vezes', 'O tamanho do prejuízo e o que já existe decidem quase tudo.')),
    ('lv_sg_vida', E('Por que contar à família que existe um seguro de vida?', 'Porque ela precisa pedir o pagamento|Porque é obrigatório por lei|Para pagar menos|Para ganhar pontos', 'Se ninguém sabe, o dinheiro pode nunca ser pedido.')),
    ('lv_sg_casa', O('Coloque a revisão anual dos seguros em ordem.', 'Listar todos os que você tem|Cortar os repetidos|Ver se os valores ainda fazem sentido|Pedir novas cotações', 'Uma hora por ano costuma pagar a si mesma.')))

UNIDADES, AULAS, LICOES, NIVEIS = K.unidades, K.aulas, K.licoes, K.niveis
