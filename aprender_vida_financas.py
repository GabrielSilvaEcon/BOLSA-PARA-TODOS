"""Aprender · EDUCAÇÃO FINANCEIRA, trilhas novas (conta de banco, salário, você e o dinheiro, grandes planos) — SÓ DADOS.

Fontes conferidas em 2026-12-31: CLT (arts. 129, 130, 143, 145 e 477) lida no Planalto; as outras, por pesquisa nas páginas oficiais.
Taxas e valores que mudam ficam de fora. Exemplos hipotéticos; nada recomenda banco, casa de apostas ou empresa.
Nos outros idiomas o conteúdo é adaptado às regras de cada país (app/assets/idiomas/licoes)."""
from __future__ import annotations

from aprender_caderno import C, Caderno, E
from aprender_formatos import G, M, O, P, T, V, W

FONTES_NOVAS = {
    "bcb_res3919": ("Banco Central — Resolução CMN 3.919/2010 (tarifas)", "https://normativos.bcb.gov.br/Lists/Normativos/Attachments/49514/Res_3919_v6_L.pdf"),
    "gov_tarifas": ("gov.br — Quais tarifas podem ou não ser cobradas",
                    "https://www.gov.br/pt-br/noticias/financas-impostos-e-gestao-publica/2021/12/entenda-quais-tarifas-podem-ou-nao-ser-cobradas-dos-clientes"),
    "bcb_cheque": ("Banco Central — Resolução CMN 4.765/2019 (cheque especial)", "https://normativos.bcb.gov.br/Lists/Normativos/Attachments/50875/Res_4765_v2_L.pdf"),
    "clt": ("CLT — Decreto-Lei 5.452/1943", "https://www.planalto.gov.br/ccivil_03/decreto-lei/del5452compilado.htm"),
    "mte_13": ("Ministério do Trabalho — Décimo terceiro: direito, regras e prazos",
               "https://www.gov.br/trabalho-e-emprego/pt-br/noticias-e-conteudo/2025/novembro/decimo-terceiro-salario-entenda-o-direito-regras-e-prazos-de-pagamento"),
    "tst_ferias": ("TST — Férias: direito garantido por lei", "https://www.tst.jus.br/en/-/f%C3%A9rias-direito-garantido-por-lei-mas-ainda-desrespeitado"),
    "trt_rescisao": ("TRT da 4ª Região — Rescisão e término do contrato", "https://www.trt4.jus.br/portais/trt4/rescisao-termino"),
    "tst_demissao": ("TST — Pedido de demissão: quais verbas são devidas",
                     "https://www.tst.jus.br/en/-/pedido-de-demissao-quais-verbas-rescisorias-sao-devidas-1"),
    "lei_8036": ("Lei 8.036/1990 — FGTS", "https://www.planalto.gov.br/ccivil_03/leis/l8036consol.htm"),
    "mf_autoexclusao": ("Ministério da Fazenda — Autoexclusão de apostas: perguntas frequentes",
                        "https://www.gov.br/fazenda/pt-br/composicao/orgaos/secretaria-de-premios-e-apostas/autoexclusao/perguntas-frequentes-autoexclusao"),
    "cvm_influ": ("CVM — Influenciadores que recomendam investimentos",
                  "https://www.gov.br/cvm/pt-br/assuntos/noticias/2020/area-tecnica-da-cvm-esclarece-duvidas-sobre-atuacao-de-influenciadores-que-recomendam-"
                  "investimentos-dddc1973876d4cc78c734b8ceeaaa740"),
    "lei_inquilinato": ("Lei 8.245/1991 — Locação de imóveis", "https://www.planalto.gov.br/ccivil_03/leis/l8245.htm"),
}
K = Caderno("2026-12-31")

# ============================================================ Conta de banco
K.trilha('uv_banco', 'financas', 'Conta de banco sem mistério', '🏦', 'predio', '#4DA3FF',
         'Tipos de conta, tarifas, cheque especial e o Pix de todo dia.')

K.licao('lv_bc_tipos', 'Que conta combina com você', '🏦', 'predio', 'iniciante', 'emp_cidadania bcb_caderno gov_tarifas',
        'Uma conta para receber, uma para guardar, outra que veio junto com um aplicativo. Você sabe para que serve cada uma?',
        'Uma conta é um lugar para **receber, pagar e guardar**. Nem toda conta faz as três coisas bem.\n\n'
        '**Conta corrente:** é a do dia a dia. Recebe o salário, paga boletos e pode ter cartão.\n\n'
        '**Conta poupança:** feita para guardar. Serve de cofrinho, mas não para ficar entrando e saindo dinheiro.\n\n'
        '**Conta digital:** funciona pelo aplicativo, sem agência. Costuma ter menos tarifas, e o atendimento é pela tela.\n\n'
        '**Como escolher:** liste o que você usa no mês. Precisa sacar? Depositar dinheiro vivo? Falar com gente? A melhor conta é a que faz isso cobrando menos.\n\n'
        '**Em uma frase:** escolha a conta pelo seu uso, e não pelo brinde da abertura.',
        E('Lia recebe o salário, paga contas e usa cartão todo dia. Que conta foi feita para isso?', 'A conta corrente|A poupança|A conta de investimentos|A conta de outra pessoa', 'Ela é a conta do movimento: entra salário, saem os pagamentos.'),
        P('Ligue cada conta ao seu ponto forte.', 'Conta corrente=Movimentar no dia a dia|Conta poupança=Separar o que vai ser guardado|Conta digital=Resolver tudo pelo aplicativo', 'Uma pessoa pode ter mais de uma, cada qual com a sua função.'),
        V('Para ter uma boa conta é obrigatório ir a uma agência.', False, 'Há contas abertas e usadas só pelo aplicativo. O que importa é ser de uma instituição autorizada.'),
        W('Monte a regra para escolher a conta.', 'Primeiro veja|o que você usa,|depois compare|quanto cada uma cobra.', 'Sem saber o seu uso, qualquer comparação vira propaganda.'),
        E('Davi vende na feira e recebe muito dinheiro vivo. O que ele precisa conferir antes de abrir uma conta digital?', 'Como depositar dinheiro em espécie|A cor do cartão|Quantos seguidores o banco tem|O brinde da abertura', 'Algumas contas digitais têm poucos pontos de depósito ou cobram por ele.'),
        C('Uma conta serve para receber, pagar e ___.', 'guardar|sortear|apostar|emprestar o nome', 'E nunca empreste a sua conta: quem usa pode deixar problema no seu nome.'),
        O('Coloque a escolha da conta em ordem.', 'Listar o que você usa no mês|Ver o custo de cada opção|Conferir se a instituição é autorizada|Abrir a conta', 'O banco central de cada país publica a lista das instituições autorizadas.'),
        E('Um conhecido oferece dinheiro para usar a sua conta "só uma vez". Qual é o risco?', 'Você responder por dinheiro de golpe|Perder pontos no cartão|O aplicativo ficar lento|Ganhar pouco', 'Emprestar a conta para dinheiro de origem ilegal pode virar crime, mesmo sem saber de tudo.'))

K.licao('lv_bc_tarifas', 'Tarifas: o que é grátis e o que não é', '🧾', 'lupa', 'iniciante', 'bcb_res3919 gov_tarifas',
        'Todo mês somem uns trocados da conta de Rui, com um nome que parece uma sigla secreta. É o pacote que ele nunca pediu.',
        'Banco pode cobrar por alguns serviços, mas existe um conjunto **grátis** que ele é obrigado a oferecer.\n\n'
        '**Serviços essenciais:** cartão de débito, alguns saques, transferências entre contas do mesmo banco e extratos por mês, e consultas pela internet, sem tarifa.\n\n'
        '**Pacote de serviços:** é uma mensalidade que junta vários serviços. Ele é **opcional**: você pode ficar só com os essenciais.\n\n'
        '**Onde olhar:** no extrato, procure palavras como tarifa, pacote ou cesta. Some o ano inteiro para sentir o peso.\n\n'
        '**Exemplo:** 30 por mês viram 360 em um ano, por algo que talvez você nem use.\n\n'
        '**Em uma frase:** peça só o que você usa e troque o resto pelos serviços essenciais.',
        E('Rui paga um pacote de 30 por mês e quase não usa. Quanto isso custa em um ano?', '360|30|120|3.600', '30 vezes 12 meses. Pequeno por mês, grande no ano.'),
        V('Você é obrigado a contratar um pacote de tarifas para ter conta corrente.', False, 'O pacote é opcional. Dá para ficar só com os serviços essenciais, que não têm tarifa.'),
        W('Monte a frase sobre o pacote.', 'O pacote é opcional:|você pode ficar|só com os serviços|essenciais.', 'O pedido de mudança costuma ser feito pelo aplicativo ou pelo atendimento.'),
        C('A lista de serviços que o banco oferece sem cobrar tarifa se chama serviços ___.', 'essenciais|de luxo|secretos|extras', 'Ela tem limites por mês. Passando deles, pode haver cobrança.'),
        P('Ligue o que aparece no extrato ao que significa.', 'Tarifa de pacote=Mensalidade por um conjunto de serviços|Tarifa de saque=Você passou dos saques sem custo|Estorno de tarifa=O banco devolveu uma cobrança', 'Se não reconhecer um nome, pergunte ao banco antes de aceitar.'),
        O('Coloque em ordem o plano para parar de pagar à toa.', 'Achar as tarifas no extrato|Ver o que você usa de verdade|Pedir os serviços essenciais|Conferir o extrato do mês seguinte', 'O último passo confirma se a mudança valeu.'),
        M('O que ajuda a gastar menos com tarifas?', 'Olhar o extrato todo mês|Agrupar os saques|Aceitar todo pacote oferecido|Comparar com outras contas', [0, 1, 3], 'Aceitar sem ler é o jeito mais comum de pagar por algo que não se usa.'),
        E('O gerente diz que o pacote "vem junto" com a conta. Qual é a melhor resposta?', 'Quero só os serviços essenciais|Então assino|Vou pensar por um ano|Quero dois pacotes', 'Você tem direito a essa opção. Se negarem, registre a reclamação.'))

K.licao('lv_bc_especial', 'Cheque especial: o dinheiro que não é seu', '⚠️', 'percent', 'iniciante', 'bcb_cheque bcb_glossario bcb_dividas',
        'O aplicativo mostra 1.500 disponíveis. Só 300 são seus. Os outros 1.200 são um empréstimo esperando você cair.',
        'O **cheque especial** é um empréstimo **pré-aprovado** dentro da conta. Ele entra sozinho quando o saldo acaba.\n\n'
        '**O perigo:** ele parece saldo. E é uma das formas de crédito mais caras, porque está pronto e não pede garantia.\n\n'
        '**Exemplo (hipotético):** a 8% ao mês, dever 1.000 por um mês custa 80. Deixar rolar faz juros sobre juros.\n\n'
        '**Como sair:** cubra o quanto antes. Se não der, troque por um empréstimo com juros menores e parcelas que caibam no mês.\n\n'
        '**Como evitar:** peça para reduzir ou desligar o limite, e olhe o saldo **sem** ele.\n\n'
        '**Em uma frase:** limite não é saldo, é dívida com a porta aberta.',
        E('A tela mostra 1.500 disponíveis, com 1.200 de limite. Quanto dinheiro é seu?', '300|1.500|1.200|2.700', 'O resto é do banco, e ele cobra juros se você usar.'),
        V('O cheque especial só começa se você assinar um pedido na hora.', False, 'O limite já foi aprovado antes. Ele entra sozinho quando o saldo termina.'),
        E('A 8% ao mês, quanto custa ficar um mês devendo 1.000 no cheque especial?', '80|8|18|800', '8% de 1.000 são 80, sem contar outros encargos. No mês seguinte, a conta cresce.'),
        W('Monte o alerta do cheque especial.', 'O limite da conta|não é saldo:|é um empréstimo|já aprovado.', 'Muitos aplicativos deixam esconder o limite da tela.'),
        C('Quem não consegue cobrir o cheque especial deve trocá-lo por uma dívida com juros ___.', 'menores|parecidos|maiores|escondidos', 'Um empréstimo com parcelas fixas costuma custar menos e tem data para acabar.'),
        T('Esta é a conta de Nina ao longo do mês. Toque onde ela começou a usar o cheque especial.', G([900, 600, 350, 120, -150, -300, -420], 'Saldo da conta (exemplo).', [(1, 600, 'acima'), (4, -150, 'esq'), (6, -420, 'abaixo')]), 1, 'Em B o saldo ficou abaixo de zero. Dali em diante, cada dia tem juros.'),
        M('O que ajuda a ficar longe do cheque especial?', 'Reduzir ou desligar o limite|Ter uma pequena reserva|Contar o limite como renda|Pôr as contas para depois do salário', [0, 1, 3], 'Contar o limite como renda é justamente o que leva ao uso todo mês.'),
        O('Coloque as dívidas da mais barata para a mais cara, no caso mais comum.', 'Financiamento da casa|Empréstimo com desconto na folha|Empréstimo pessoal|Cheque especial', 'Quanto mais garantia, menor o juro. O cheque especial não tem nenhuma.'))

K.licao('lv_bc_pix', 'Pix no dia a dia', '📲', 'raio', 'iniciante', 'bcb_med emp_cidadania',
        'Ana digitou um número errado e pagou o almoço de um desconhecido. Dez segundos de conferência teriam resolvido.',
        'O Pix cai na hora, a qualquer dia. Essa é a vantagem e também o cuidado: **depois de confirmar, não há botão de desfazer**.\n\n'
        '**Antes de confirmar:** leia o **nome** de quem recebe e o **valor**. É a última chance de corrigir.\n\n'
        '**Mandou errado?** Fale com quem recebeu e peça a devolução, e avise o seu banco. A devolução especial do Pix é para golpe e fraude, e não para engano.\n\n'
        '**Vai receber?** Veja se o dinheiro **entrou na sua conta**. Print de comprovante e pagamento agendado não são dinheiro.\n\n'
        '**Limites:** ajuste no aplicativo um valor menor para a noite.\n\n'
        '**Em uma frase:** confira o nome antes de enviar e o saldo antes de entregar.',
        E('Qual é a última conferência antes de confirmar um Pix?', 'O nome de quem recebe e o valor|A cor da tela|O nível da bateria|A foto do contato', 'O nome aparece antes da confirmação justamente para você notar o erro.'),
        V('Um comprovante de pagamento agendado prova que o dinheiro já caiu.', False, 'O agendamento pode ser cancelado ou falhar. Só vale o saldo na sua conta.'),
        E('Ana mandou o Pix para a pessoa errada, sem golpe. Qual é o caminho?', 'Pedir a devolução a quem recebeu e avisar o banco|Esperar o dinheiro voltar sozinho|Mandar de novo|Apagar o aplicativo', 'Quem recebe por engano deve devolver, mas o banco não pode simplesmente tirar o dinheiro da conta dele.'),
        W('Monte a regra de quem vende.', 'Só entregue|depois de ver|o dinheiro entrar|na sua conta.', 'Print pode ser montado em segundos. O extrato, não.'),
        P('Ligue a situação ao que fazer.', 'Mandei para a pessoa errada=Pedir a devolução a ela|Caí em um golpe=Avisar o banco na hora|Vou receber de um cliente=Conferir o meu extrato', 'Em caso de golpe, cada minuto conta.'),
        C('Depois de confirmado, um Pix não tem botão de ___.', 'desfazer|comprovante|compartilhar|ajuda', 'Por isso a conferência vem antes, e não depois.'),
        O('Coloque um Pix cuidadoso em ordem.', 'Digitar a chave|Ler o nome que aparece|Conferir o valor|Confirmar com a senha', 'Os dois passos do meio levam poucos segundos.'),
        E('Por que vale reduzir o limite do Pix à noite?', 'Diminui a perda em um roubo|O Pix fica mais rápido|O banco paga juros|A tarifa some', 'O limite segura o estrago se alguém obrigar você a transferir.'))

K.desafio(
    ('lv_bc_tipos', E('Manchete inventada: "Banco dá fone de ouvido para quem abrir conta". O que olhar primeiro?', 'Quanto a conta cobra por mês|A marca do fone|A fila da promoção|A cor do aplicativo', 'O brinde é pago uma vez. A tarifa volta todo mês.')),
    ('lv_bc_tarifas', E('Um pacote custa 25 por mês. Quanto Bia economiza em dois anos se cancelar?', '600|300|50|250', '25 vezes 24 meses são 600. O pacote parecia barato.')),
    ('lv_bc_especial', V('Usar o limite por poucos dias nunca custa nada.', False, 'Os juros podem ser cobrados por dia de uso. Alguns bancos dão poucos dias sem juros: confira no contrato.')),
    ('lv_bc_pix', E('O comprador mostra na tela "pagamento agendado" e pede o produto. O que fazer?', 'Esperar o dinheiro entrar na conta|Entregar e confiar|Dar desconto|Pedir outro print', 'Agendado quer dizer que ainda não foi pago.')),
    ('lv_bc_tarifas', W('Monte a dica do extrato.', 'Tarifa que você|não reconhece|se pergunta ao banco,|não se ignora.', 'Cobrança errada que ninguém reclama costuma se repetir.')),
    ('lv_bc_especial', P('Ligue o que a tela mostra ao que é.', 'Saldo=Dinheiro seu|Limite da conta=Empréstimo do banco|Valor agendado=Ainda não saiu', 'Olhar só o total disponível mistura as três coisas.')),
    ('lv_bc_tipos', C('Emprestar a sua conta para outra pessoa receber dinheiro é um ___.', 'risco para o seu nome|favor sem perigo|investimento|serviço essencial', 'Se o dinheiro vier de golpe, quem aparece no extrato é você.')),
    ('lv_bc_pix', M('O que faz parte de um Pix seguro?', 'Ler o nome antes de confirmar|Ter limite menor à noite|Confiar em print|Avisar o banco se houver golpe', [0, 1, 3], 'Print não é prova de pagamento.')),
    ('lv_bc_especial', E('Téo deve 2.000 no cheque especial e não consegue cobrir. Qual é a saída mais barata?', 'Trocar por um empréstimo com juros menores|Pedir aumento do limite|Esperar para ver|Sacar o resto do limite', 'Trocar a dívida cara por uma mais barata reduz os juros e dá uma data para terminar.')),
    ('lv_bc_tarifas', O('Coloque os passos de uma revisão da conta.', 'Abrir o extrato de três meses|Marcar toda tarifa|Somar quanto dá no ano|Pedir a mudança ao banco', 'Ver o total do ano dá coragem de pedir.')))

# ============================================================ Meu salário
K.trilha('uv_salario', 'financas', 'Meu salário', '💼', 'moeda', '#3DDC84',
         'Holerite, férias, 13º, FGTS, CLT ou PJ e o dinheiro de quem sai do emprego.')

K.licao('lv_sl_holerite', 'Lendo o holerite', '📄', 'livro', 'iniciante', 'clt bcb_caderno',
        'A vaga dizia 3.000. Na conta caíram 2.650. Ninguém roubou Caio: ele só não tinha lido o holerite.',
        'O **holerite** mostra três números: o que você ganhou, o que foi descontado e o que sobrou.\n\n'
        '**Salário bruto:** o valor combinado no contrato, antes de qualquer desconto.\n\n'
        '**Descontos:** a contribuição para a previdência, o imposto de renda (para quem chega na faixa) e a sua parte em benefícios, como o transporte.\n\n'
        '**Salário líquido:** o que cai na conta. É com **ele** que se faz o orçamento.\n\n'
        '**Todo mês confira:** o salário, as horas extras, as faltas e se cada desconto faz sentido.\n\n'
        '**Em uma frase:** combine pelo bruto, mas viva pelo líquido.',
        E('Caio tem salário bruto de 3.000 e descontos de 350. Quanto cai na conta?', '2.650|3.350|3.000|350', 'Bruto menos descontos é o líquido.'),
        P('Ligue cada linha do holerite ao que ela é.', 'Salário bruto=Valor do contrato|Descontos=O que sai antes de cair na conta|Salário líquido=O que você recebe de fato', 'Os três aparecem todo mês. A conta entre eles precisa fechar.'),
        V('O orçamento do mês deve ser feito com o salário bruto.', False, 'Uma parte do bruto nunca chega à sua conta. O orçamento usa o líquido.'),
        W('Monte a frase do holerite.', 'O bruto está|no contrato,|o líquido está|na sua conta.', 'Ao comparar duas vagas, compare os dois números.'),
        E('Apareceu um desconto que Caio não conhece. O que fazer?', 'Perguntar ao RH o que é|Ignorar, deve estar certo|Pedir demissão|Rasgar o holerite', 'Erros acontecem, e é mais fácil corrigir no mesmo mês.'),
        C('A contribuição para a previdência é descontada para garantir proteção como ___.', 'aposentadoria e auxílio-doença|desconto no cinema|juros menores|viagem grátis', 'Ela é um desconto que volta como direito.'),
        O('Coloque a leitura do holerite em ordem.', 'Ver o salário bruto|Somar horas extras e outros ganhos|Conferir cada desconto|Comparar o líquido com o que caiu na conta', 'Cinco minutos por mês evitam surpresas no fim do ano.'),
        E('Duas vagas: A paga 3.000 com plano de saúde. B paga 3.100 sem nada. O que comparar?', 'O pacote todo, com os benefícios|Só o bruto|Só o nome da empresa|O tamanho da mesa', 'Um plano de saúde pago do próprio bolso pode custar bem mais que 100.'))

K.licao('lv_sl_ferias', 'Férias e 13º', '🏖️', 'estrela', 'iniciante', 'clt mte_13 tst_ferias',
        'O 13º nem chegou, e Malu já gastou. As férias também. Em janeiro, ela descobre que o mês tem trinta dias.',
        'Férias e 13º são dinheiro **esperado**. Dá para planejar com meses de antecedência.\n\n'
        '**Férias:** depois de 12 meses de trabalho, quem tem carteira assinada ganha até 30 dias de descanso, com o salário **mais um terço**. O pagamento sai antes de elas começarem.\n\n'
        '**Cuidado:** esse pagamento já é o salário do mês. Na volta, demora até o próximo.\n\n'
        '**13º:** um salário a mais por ano, proporcional aos meses trabalhados. Vem em duas partes: a primeira até 30 de novembro e a segunda até 20 de dezembro. Os descontos caem na segunda.\n\n'
        '**Bons usos:** dívida cara primeiro, depois as contas do começo do ano e a reserva.\n\n'
        '**Em uma frase:** dê um destino ao dinheiro extra antes que ele chegue.',
        E('Quando saem as férias de quem completou 12 meses de carteira assinada, quanto vem junto com o salário?', 'Mais um terço do salário|Mais um salário inteiro|Nada a mais|Metade do salário', 'O terço a mais existe para ajudar no descanso.'),
        V('O dinheiro das férias é um extra que se soma ao salário normal do mês.', False, 'O extra é só o terço. O resto é o salário daqueles dias, pago antes.'),
        E('Malu trabalhou 6 meses neste ano, com salário de 2.400. Qual é o 13º dela, antes dos descontos?', '1.200|2.400|600|4.800', 'Ele é proporcional: 6 de 12 meses, metade do salário.'),
        W('Monte o cuidado com as férias.', 'O salário vem antes,|então guarde|uma parte|para a volta.', 'Muita gente volta descansada e sem dinheiro.'),
        O('Coloque um bom uso do 13º em ordem de prioridade.', 'Pagar a dívida com juros altos|Separar as contas de janeiro|Reforçar a reserva|Comprar os presentes que cabem', 'A dívida cara vem antes porque cresce todo mês.'),
        P('Ligue cada dinheiro ao momento em que ele chega.', 'Primeira parte do 13º=Até o fim de novembro|Segunda parte do 13º=Até 20 de dezembro|Dinheiro das férias=Antes de o descanso começar', 'Saber a data ajuda a não gastar por conta.'),
        C('Por que a segunda parte do 13º costuma ser menor? Porque nela entram os ___.', 'descontos da lei|presentes|juros do banco|dias de folga', 'Quem conta com duas partes iguais leva um susto em dezembro.'),
        M('Quais contas costumam chegar no começo do ano?', 'Impostos do carro e da casa|Material escolar|A conta do 13º|Fatura das festas', [0, 1, 3], 'Elas voltam todo ano, então dá para se preparar.'))

K.licao('lv_sl_fgts', 'FGTS: a reserva que a empresa deposita', '🏗️', 'cofre', 'iniciante', 'lei_8036 trt_rescisao',
        'Existe uma conta no seu nome que cresce todo mês, e muita gente nunca olhou para ela.',
        'O **FGTS** é uma conta no nome do trabalhador com carteira assinada. Todo mês **a empresa** deposita nela um valor igual a **8%** do salário.\n\n'
        '**Não sai do seu bolso:** o depósito é obrigação da empresa e não pode ser descontado do seu salário.\n\n'
        '**Não é livre:** a lei diz quando sacar. Os casos mais conhecidos são a demissão sem justa causa, a compra da casa própria, a aposentadoria e doenças graves.\n\n'
        '**Confira:** veja o extrato pelo aplicativo oficial. Se faltar depósito, pergunte à empresa.\n\n'
        '**Pense antes de adiantar:** alguns bancos emprestam com o FGTS como garantia. É um empréstimo, com juros, e o dinheiro faltará depois.\n\n'
        '**Em uma frase:** o FGTS é uma reserva para momentos grandes, então acompanhe e não gaste por impulso.',
        E('Quem deposita o dinheiro do FGTS?', 'A empresa|O trabalhador|O banco|O governo', 'O valor não é descontado do seu salário.'),
        E('Com salário de 2.000, quanto a empresa deposita por mês no FGTS, a 8%?', '160|80|800|1.600', '8% de 2.000 são 160, todo mês.'),
        V('O dinheiro do FGTS pode ser sacado a qualquer hora, por qualquer motivo.', False, 'A lei lista os casos, como demissão sem justa causa e compra da casa própria.'),
        M('Quais destes casos costumam permitir o saque do FGTS?', 'Demissão sem justa causa|Compra da casa própria|Troca de celular|Aposentadoria', [0, 1, 3], 'Há outros casos na lei. Consulte o aplicativo oficial.'),
        W('Monte a frase sobre o extrato do FGTS.', 'Confira os depósitos|de vez em quando:|erro antigo|é mais difícil de corrigir.', 'O extrato mostra mês a mês o que a empresa depositou.'),
        C('Adiantar o FGTS em um banco é, na verdade, fazer um ___.', 'empréstimo com juros|saque sem custo|investimento|seguro', 'O banco entrega agora e recebe o seu FGTS depois, com juros.'),
        P('Ligue a pergunta à resposta.', 'De quem é o dinheiro?=Do trabalhador|Quem faz o depósito?=A empresa contratante|Quem diz quando sacar?=A lei', 'O dinheiro é seu, mas com regras de uso.'),
        O('Coloque em ordem o que fazer se faltar um depósito.', 'Abrir o extrato|Comparar com os holerites|Perguntar à empresa|Procurar a fiscalização do trabalho, se não resolver', 'Guardar os holerites ajuda a provar.'))

K.licao('lv_sl_clt_pj', 'CLT ou PJ', '⚖️', 'balanca', 'intermediario', 'clt lei_8036 emp_meubolso',
        'Uma proposta de 4.000 com carteira. Outra de 5.000 "como PJ". A segunda parece maior. Será que é?',
        'As duas formas pagam pelo trabalho, mas entregam coisas diferentes.\n\n'
        '**CLT (carteira assinada):** férias pagas, 13º, FGTS e proteção na demissão. A empresa cuida dos descontos.\n\n'
        '**PJ (pessoa jurídica):** você abre uma empresa e emite nota. Recebe mais por mês, mas paga os próprios impostos e a previdência, e **não tem** férias, 13º nem FGTS garantidos.\n\n'
        '**Como comparar:** olhe **o ano**. Some 12 salários, 13º, terço de férias, FGTS e benefícios. Do outro lado, 12 notas menos impostos, contador e o que você terá de guardar.\n\n'
        '**Atenção:** se há chefe, horário fixo e ordens como as de um empregado, o contrato PJ pode ser irregular.\n\n'
        '**Em uma frase:** compare o ano inteiro, e não o valor do mês.',
        E('Qual é o jeito justo de comparar uma vaga CLT com uma PJ?', 'Somar tudo o que se ganha e se paga no ano|Olhar só o valor do mês|Escolher o cargo mais bonito|Perguntar a um amigo', 'O valor do mês esconde o 13º, as férias, o FGTS e os impostos.'),
        P('Ligue cada item a quem cuida dele.', 'Férias pagas na CLT=A empresa paga|Impostos do PJ=O próprio profissional paga|FGTS na CLT=A empresa deposita', 'No PJ, quase tudo passa a ser responsabilidade sua.'),
        V('Quem trabalha como PJ recebe 13º por lei.', False, 'O 13º é direito de quem tem carteira assinada. O PJ precisa guardar por conta própria.'),
        W('Monte a frase do PJ.', 'Quem é PJ|precisa guardar|para as próprias férias|e para os impostos.', 'O dinheiro da nota ainda não é todo seu.'),
        E('Gil ganha 5.000 como PJ e separa 20% para impostos e mais 15% para férias e reserva. Quanto sobra no mês?', '3.250|4.000|4.250|1.750', 'Ele separa 35%, que são 1.750. Sobram 3.250.'),
        C('Se há horário fixo, chefe e ordens todo dia, o contrato PJ pode estar ___.', 'escondendo um emprego|pagando demais|dobrando as férias|pronto para a bolsa', 'Quando a relação é de emprego, a lei protege como emprego.'),
        M('O que um PJ precisa pagar ou guardar por conta própria?', 'Impostos da empresa|Contribuição para a previdência|O salário do chefe|Dinheiro para as férias', [0, 1, 3], 'Esses custos saem do valor da nota.'),
        O('Coloque a comparação das propostas em ordem.', 'Somar o ano da vaga CLT, com benefícios|Somar o ano da vaga PJ|Tirar impostos e custos do PJ|Comparar o que sobra', 'Só depois dessa conta o número maior aparece de verdade.'))

K.licao('lv_sl_saida', 'Saí do emprego: e o dinheiro?', '📦', 'escudo', 'intermediario', 'clt trt_rescisao tst_demissao',
        'Joana foi demitida e recebeu uma quantia que nunca tinha visto junta. O maior risco agora é achar que é muito.',
        'O que você recebe depende de **como** o contrato acabou.\n\n'
        '**Demitido sem justa causa:** saldo do mês, aviso prévio, férias com um terço, 13º proporcional, multa de 40% do FGTS, saque do FGTS e seguro-desemprego, para quem cumpre as regras.\n\n'
        '**Pediu demissão:** saldo do mês, férias e 13º proporcionais. Não há multa, saque do FGTS nem seguro-desemprego.\n\n'
        '**Prazo:** a empresa tem até **dez dias** depois do fim do contrato para pagar.\n\n'
        '**O que fazer com o dinheiro:** calcule quantos meses ele cobre. Corte o que der no primeiro mês, e não no último. Evite pagar tudo à vista e ficar sem nada.\n\n'
        '**Em uma frase:** esse dinheiro não é prêmio, é o tempo para achar o próximo trabalho.',
        E('Joana recebeu 12.000 e gasta 3.000 por mês. Quantos meses o dinheiro cobre?', '4 meses|12 meses|3 meses|1 mês', '12.000 divididos por 3.000 são 4 meses. Cortando gastos, dura mais.'),
        P('Ligue o tipo de saída ao que acontece.', 'Demissão sem justa causa=Dá direito ao seguro-desemprego, com regras|Pedido de demissão=Não tem multa do FGTS|As duas=Pagam o saldo do mês', 'Antes de pedir para sair, faça essa conta.'),
        V('Quem pede demissão recebe a multa de 40% do FGTS.', False, 'A multa é para quem é demitido sem justa causa.'),
        O('Coloque em ordem os primeiros passos depois da demissão.', 'Conferir o que foi pago|Pedir o seguro-desemprego, se tiver direito|Refazer o orçamento|Guardar o resto em lugar seguro e fácil de sacar', 'O seguro tem prazo para pedir, então não deixe para depois.'),
        W('Monte a frase de quem recebeu a rescisão.', 'Divida o total|pelo gasto do mês|e descubra|quanto tempo você tem.', 'O número muda a forma de olhar para o dinheiro.'),
        E('Qual é o melhor momento para cortar gastos depois de perder o emprego?', 'No primeiro mês|Quando o dinheiro acabar|No próximo emprego|Só no Natal', 'Cada corte no começo estica o dinheiro por mais tempo.'),
        C('Depois do fim do contrato, a empresa tem até ___ para pagar o que deve.', 'dez dias|um ano|seis meses|uma hora', 'Se passar do prazo, a lei prevê multa a favor do trabalhador.'),
        E('Um amigo sugere pôr toda a rescisão em um negócio de risco. Qual é o problema?', 'Esse dinheiro paga as contas até o próximo trabalho|O amigo vai ganhar mais|Negócio é proibido|O banco não deixa', 'Dinheiro com data para ser usado não combina com risco alto.'))

K.desafio(
    ('lv_sl_holerite', E('Bruto de 4.000, descontos de 600 e plano de saúde de 150 no holerite. Qual é o líquido?', '3.250|3.400|3.850|4.750', '4.000 menos 600, menos 150. É com esse valor que se faz o orçamento.')),
    ('lv_sl_ferias', E('Rita recebeu o dinheiro das férias e viajou com tudo. O que ela esqueceu?', 'Que aquilo já era o salário do mês|Que férias são proibidas|Que o terço é do banco|Que o 13º já veio', 'Na volta, falta dinheiro até o próximo pagamento.')),
    ('lv_sl_fgts', V('O FGTS é descontado do salário do trabalhador.', False, 'Quem deposita é a empresa, além do salário.')),
    ('lv_sl_clt_pj', E('Vaga A: 4.000 com carteira. Vaga B: 4.300 como PJ, sem benefícios. Qual tende a render mais no ano?', 'A vaga A|A vaga B|As duas dão igual|Não dá para saber nada', 'O 13º, o terço de férias e o FGTS valem mais que os 300 de diferença, que ainda pagam imposto.')),
    ('lv_sl_saida', E('Manchete inventada: "Demitido compra carro com a rescisão e vende três meses depois". Qual foi o erro?', 'Gastar o dinheiro que pagaria as contas|Comprar na cor errada|Vender rápido demais|Não financiar', 'A rescisão existe para atravessar o tempo sem salário.')),
    ('lv_sl_holerite', W('Monte a regra do orçamento.', 'O orçamento começa|pelo que cai na conta,|e não pelo que está|no contrato.', 'Parece óbvio, mas é o erro mais comum no primeiro emprego.')),
    ('lv_sl_ferias', C('Quem trabalhou 3 dos 12 meses do ano recebe ___ do 13º.', 'um quarto|a metade|o valor inteiro|nenhuma parte', 'São 3 de 12 meses, ou seja, um quarto do salário.')),
    ('lv_sl_clt_pj', P('Ligue a pessoa ao que ela precisa guardar.', 'Ivo, com carteira assinada=Reserva de emergência|Gil, que é PJ=Impostos, férias e reserva|Lia, recém-demitida=Meses de contas', 'Quanto menos proteção no contrato, maior a reserva necessária.')),
    ('lv_sl_saida', M('Quem pede demissão costuma receber...', 'O saldo do mês|O 13º proporcional|O seguro-desemprego|As férias proporcionais', [0, 1, 3], 'O seguro-desemprego é para quem perdeu o emprego sem querer.')),
    ('lv_sl_fgts', O('Coloque estas reservas da mais livre para a mais presa.', 'Dinheiro na conta corrente|Aplicação com resgate no mesmo dia|Aplicação com vencimento em um ano|Saldo do FGTS', 'O FGTS só sai nos casos da lei, por isso não substitui a reserva.')))

# ============================================================ Você e o dinheiro
K.trilha('uv_mente', 'financas', 'Você e o dinheiro', '🧠', 'balanca', '#B07CFF',
         'Comprar por ansiedade, comparação nas redes, apostas e influenciadores.')

K.licao('lv_mt_ansiedade', 'Comprar para se sentir melhor', '🛍️', 'carrinho', 'iniciante', 'cvm_vieses_consumidor bcb_caderno',
        'Dia ruim, carrinho cheio. A caixa chega na quinta, e a tristeza já tinha ido embora na quarta. A fatura ficou.',
        'Às vezes não compramos **a coisa**. Compramos um alívio rápido para o cansaço, a tristeza ou o tédio.\n\n'
        '**Por que funciona (e passa):** escolher algo novo dá uma sensação boa na hora. Ela dura pouco, e o gasto dura parcelas.\n\n'
        '**O gatilho:** repare **quando** você compra. Tarde da noite? Depois de uma briga? No dia do pagamento?\n\n'
        '**A pausa:** deixe no carrinho por 24 horas. Se a vontade sumir, era a emoção que queria comprar.\n\n'
        '**Troque o alívio:** caminhar, ligar para alguém, dormir. Tenha uma lista pronta para os dias difíceis.\n\n'
        '**Se virou sofrimento**, com dívidas escondidas e culpa, vale buscar ajuda profissional. Não é falta de caráter.\n\n'
        '**Em uma frase:** antes de comprar, pergunte o que você está sentindo.',
        E('Léo compra roupas toda vez que discute com o chefe. O que ele está comprando de verdade?', 'Um alívio para a emoção|Roupas para o trabalho|Um investimento|Tempo livre', 'O gatilho é a discussão, e não a falta de roupa.'),
        W('Monte a regra da pausa.', 'Espere um dia:|se a vontade passar,|era a emoção|que queria comprar.', 'Muita coisa do carrinho perde a graça na manhã seguinte.'),
        V('Quem compra para aliviar a tristeza só precisa de mais força de vontade.', False, 'Ajuda mais entender o gatilho, mudar o caminho até a compra e, se preciso, buscar apoio.'),
        P('Ligue o gatilho a uma troca possível.', 'Cansaço no fim do dia=Dormir mais cedo|Solidão=Ligar para um amigo|Tédio no celular=Sair para caminhar', 'A troca funciona melhor quando já foi pensada antes.'),
        C('A sensação boa da compra passa rápido, mas as ___ ficam.', 'parcelas|caixas|vitrines|ofertas', 'Alívio de minutos, conta de meses.'),
        M('O que dificulta a compra por emoção?', 'Apagar o cartão salvo nas lojas|Sair dos avisos de promoção|Comprar de madrugada|Esperar um dia', [0, 1, 3], 'Quanto mais passos até pagar, mais tempo para pensar.'),
        O('Coloque a pausa de quem quer comprar por emoção em ordem.', 'Notar a vontade de comprar|Dar nome ao que está sentindo|Esperar 24 horas|Decidir com calma', 'Dar nome à emoção já tira parte da força dela.'),
        E('Qual sinal mostra que vale procurar ajuda?', 'Esconder compras e dívidas da família|Comprar um presente de aniversário|Pesquisar preços|Trocar um tênis furado', 'Segredo, culpa e dívida juntos pedem apoio, sem vergonha.'))

K.licao('lv_mt_redes', 'A grama do vizinho tem filtro', '📱', 'lupa', 'iniciante', 'cvm_vieses_consumidor bcb_caderno',
        'Na tela, todo mundo viaja, troca de carro e janta fora. Ninguém posta a fatura do dia 10.',
        'Comparar-se é natural. O problema é comparar **a sua vida inteira** com **os melhores minutos** dos outros.\n\n'
        '**O que não aparece:** parcelas, dívidas, ajuda da família e fotos tiradas em um carro emprestado.\n\n'
        '**O efeito no bolso:** gastar para parecer. A pessoa compra algo que não quer, com dinheiro que não tem, para impressionar quem nem está olhando.\n\n'
        '**O truque da loja:** "todo mundo já tem o seu" usa a mesma pressa.\n\n'
        '**O que ajuda:** compare você com **você** de um ano atrás. A dívida diminuiu? A reserva cresceu?\n\n'
        '**Limpe a tela:** deixe de seguir quem só faz você querer gastar.\n\n'
        '**Em uma frase:** a rede mostra o palco, e a conta de cada um fica nos bastidores.',
        E('Duda viu a viagem de uma colega e quer parcelar uma igual. O que ela não sabe?', 'Como a colega pagou|O nome do hotel|A hora do voo|A cor da mala', 'A foto mostra a praia, e nunca a fatura.'),
        W('Monte a comparação que ajuda.', 'Compare-se|com você mesmo|de um ano atrás,|não com a foto dos outros.', 'É a única comparação em que você conhece os dois lados.'),
        V('Quem mostra luxo nas redes com certeza tem dinheiro guardado.', False, 'Gastar muito e ter muito são coisas diferentes. O que se vê é só o gasto.'),
        C('"Todo mundo já tem o seu" é uma frase que usa a ___ para vender.', 'pressão do grupo|qualidade|matemática|garantia do produto', 'Se todos têm, parece que falta algo em você. É essa a ideia.'),
        P('Ligue o que se vê ao que pode estar escondido.', 'Carro novo=60 parcelas|Festa enorme=Empréstimo no nome do casal|Viagem dos sonhos=Meses de economia', 'O último caso também existe: há quem poste depois de planejar.'),
        E('Qual medida mostra melhor se a sua vida financeira melhorou?', 'A reserva maior que no ano passado|Mais curtidas|Um celular mais novo|Roupas de marca', 'Ela depende só de você e não precisa de plateia.'),
        M('O que diminui a vontade de gastar para parecer?', 'Deixar de seguir perfis que só mostram consumo|Lembrar da sua meta|Postar cada compra|Combinar programas baratos com amigos', [0, 1, 3], 'Trocar o programa mantém a amizade e poupa o bolso.'),
        O('Coloque em ordem o que fazer quando bater a vontade de ter igual.', 'Perceber de onde veio a vontade|Perguntar se você queria isso ontem|Ver se cabe no plano|Decidir', 'Se ontem você nem pensava nisso, a vontade é emprestada.'))

K.licao('lv_mt_apostas', 'Aposta não é investimento', '🎰', 'escudo', 'iniciante', 'mf_autoexclusao',
        'Ganhar 50 na primeira aposta foi o pior que aconteceu com Nando. Ele passou o ano tentando repetir.',
        'Aposta é **gasto com diversão**, como o ingresso de um show. Não é renda, e não é investimento.\n\n'
        '**A conta da casa:** os prêmios são calculados para que, no conjunto, os apostadores recebam **menos** do que pagaram. É assim que a empresa ganha.\n\n'
        '**A armadilha:** tentar recuperar a perda com uma aposta maior. O jogo não tem memória, e o azar de ontem não aumenta a sorte de hoje.\n\n'
        '**Sinais de alerta:** apostar dinheiro das contas, mentir sobre o valor, pedir emprestado, não conseguir parar.\n\n'
        '**Ajuda existe:** a plataforma oficial de autoexclusão, no gov.br, bloqueia de uma vez os sites autorizados, e o SUS oferece atendimento.\n\n'
        '**Em uma frase:** se apostar, que seja um valor que você aceita perder inteiro.',
        E('De cada 100 apostados, um jogo devolve em média 90 em prêmios. Quem fica com os outros 10?', 'A empresa de apostas|O apostador|O time|O banco', 'No conjunto, os apostadores saem com menos do que puseram.'),
        V('Depois de cinco derrotas seguidas, a chance de ganhar a próxima aumenta.', False, 'O jogo não lembra do que passou. A chance é a mesma de antes.'),
        T('Este é o saldo de quem apostou 100 vezes no mesmo jogo. Toque no ponto que mostra o resultado mais provável no longo prazo.', G([100, 115, 98, 104, 82, 70, 61], 'Saldo ao longo das apostas (exemplo).', [(1, 115, 'acima'), (3, 104, 'acima'), (6, 61, 'abaixo')]), 2, 'Há subidas pelo caminho, mas a vantagem da casa aparece com o tempo.'),
        W('Monte o limite de quem aposta por diversão.', 'Só aposte|o que você aceita|perder inteiro,|sem mexer nas contas.', 'É o mesmo raciocínio de pagar por um passeio.'),
        P('Ligue cada coisa ao que ela é.', 'Aposta=Gasto com diversão|Investimento=Dinheiro posto para render, com risco|Reserva=Proteção para imprevistos', 'Trocar os nomes é o primeiro passo para o prejuízo.'),
        E('Nando perdeu 200 e quer apostar 400 para recuperar. Qual é o nome desse erro?', 'Correr atrás da perda|Diversificar|Poupar|Fazer reserva', 'Cada tentativa costuma aumentar o buraco.'),
        M('Quais sinais mostram que a aposta virou problema?', 'Apostar o dinheiro do aluguel|Mentir sobre quanto perdeu|Assistir a um jogo na TV|Pedir emprestado para apostar', [0, 1, 3], 'Com esses sinais, procure ajuda. Quanto antes, mais fácil.'),
        O('Coloque em ordem os passos de quem quer parar.', 'Contar para alguém de confiança|Pedir o bloqueio nos sites de apostas|Deixar o dinheiro fora do alcance|Buscar atendimento de saúde', 'Parar com apoio é bem mais fácil do que sozinho.'))

K.licao('lv_mt_influ', 'Quem está falando de dinheiro?', '🎤', 'lupa', 'iniciante', 'cvm_influ cvm_golpe',
        'O vídeo tem carrão, piscina e a frase "eu mudei de vida com isto". Só falta dizer quem está pagando pela propaganda.',
        'Há gente boa ensinando finanças na internet. E há quem ganhe **com você**, e não junto com você.\n\n'
        '**Pergunte como a pessoa ganha:** publicidade, comissão por indicação, venda de curso. Nada disso é errado, desde que esteja **claro**.\n\n'
        '**Quem pode recomendar:** indicar investimentos como profissão exige registro. A frase "isto não é recomendação" não resolve tudo.\n\n'
        '**Sinais ruins:** ganho garantido, pressa, prints de lucro, "últimas vagas" e pedido de dinheiro por mensagem.\n\n'
        '**Perfil falso:** golpistas copiam a foto de quem é famoso. Confira o endereço do perfil.\n\n'
        '**Como usar bem:** aprenda **ideias**, compare com uma fonte oficial e decida para o seu caso.\n\n'
        '**Em uma frase:** seguidores mostram fama, e não que o conselho serve para você.',
        E('Um influenciador elogia uma corretora e deixa um link. O que perguntar primeiro?', 'Ele ganha comissão por esse link?|Qual é a câmera dele?|Quantos vídeos ele fez?|Onde fica a piscina?', 'O interesse não invalida a opinião, mas você precisa conhecê-lo.'),
        V('Ter milhões de seguidores prova que a dica de investimento é boa.', False, 'Fama mede atenção. Não mede acerto nem conhece a sua situação.'),
        W('Monte a pergunta que protege você.', 'Antes de seguir|a dica, descubra|como essa pessoa|ganha dinheiro.', 'A resposta explica boa parte do entusiasmo.'),
        P('Ligue o que foi dito ao que costuma significar.', '"Ganho garantido"=Sinal de golpe|"Publicidade"=Alguém pagou pelo vídeo|"Fale comigo no privado"=Tentativa de tirar você de um lugar público', 'Nenhum investimento de verdade garante ganho alto.'),
        C('Quem recomenda investimentos como profissão precisa de ___.', 'registro|piscina|muitos vídeos|carro novo', 'O registro pode ser consultado no site do órgão que fiscaliza o mercado.'),
        E('Um famoso chama você por mensagem e oferece um "grupo de lucros". O que é mais provável?', 'Um perfil falso|Uma amizade nova|Um prêmio|Um emprego', 'Pessoas conhecidas não procuram estranhos para pedir dinheiro.'),
        M('O que é um bom uso de um canal de finanças?', 'Aprender um conceito|Comparar com a fonte oficial|Copiar a carteira sem entender|Anotar dúvidas para pesquisar', [0, 1, 3], 'Copiar sem entender deixa você sem saber quando sair.'),
        O('Coloque a checagem de uma dica em ordem.', 'Ver quem fala e como ganha|Procurar o registro, se há recomendação|Ler uma fonte oficial|Decidir se serve para você', 'Dica boa aguenta a checagem. Golpe tem pressa.'))

K.desafio(
    ('lv_mt_ansiedade', E('São duas da manhã, e Bel está com um tênis no carrinho depois de um dia péssimo. Qual é a melhor jogada?', 'Fechar a loja e olhar de novo amanhã|Parcelar em dez vezes|Comprar dois|Pedir limite maior', 'De manhã, a vontade vira uma decisão. Ou some.')),
    ('lv_mt_redes', E('Manchete inventada: "Casal famoso posta mansão e deve o aluguel". O que a notícia ensina?', 'Que a foto não mostra as dívidas|Que toda mansão é alugada|Que famoso não paga|Que postar dá azar', 'O que aparece é o palco. A conta fica escondida.')),
    ('lv_mt_apostas', V('Uma aposta pode fazer parte do plano de aposentadoria.', False, 'No conjunto, quem aposta recebe menos do que pagou. É gasto, e não plano.')),
    ('lv_mt_influ', E('No vídeo aparece "conteúdo patrocinado". O que isso informa?', 'Que alguém pagou por ele|Que é mentira|Que é oficial do governo|Que o lucro é certo', 'É um aviso útil: ouça sabendo do interesse.')),
    ('lv_mt_ansiedade', P('Ligue a frase ao que há por trás dela.', '"Eu mereço, foi um dia horrível"=Emoção|"Meu tênis furou"=Necessidade|"É só hoje!"=Pressa criada pela loja', 'Saber de onde vem a vontade muda a decisão.')),
    ('lv_mt_apostas', E('Qual conta mostra a vantagem da casa?', 'Pagar 100 em apostas e receber 92, em média|Ganhar uma vez|Perder uma vez|Assistir de graça', 'Os 8 de diferença, repetidos muitas vezes, são o lucro da empresa.')),
    ('lv_mt_redes', C('Gastar para impressionar é comprar com o seu dinheiro a ___ dos outros.', 'opinião|poupança|renda|saúde', 'E a opinião costuma mudar antes da última parcela.')),
    ('lv_mt_influ', M('Quais frases pedem distância?', '"Lucro garantido"|"Só até hoje, corre"|"Pesquise antes"|"Me mande o dinheiro que eu aplico"', [0, 1, 3], 'Quem quer ensinar manda pesquisar. Quem quer o seu dinheiro tem pressa.')),
    ('lv_mt_apostas', W('Monte a frase para um amigo que perdeu.', 'Aumentar a aposta|para recuperar|costuma aumentar|o prejuízo.', 'Dizer isso com carinho, e sem julgar, ajuda mais.')),
    ('lv_mt_ansiedade', O('Coloque do passo mais fácil ao mais fundo para comprar menos por emoção.', 'Apagar o cartão salvo|Esperar 24 horas|Descobrir os seus gatilhos|Buscar apoio, se virar sofrimento', 'Comece pelo fácil. Ele já corta muita compra.')))

# ============================================================ Grandes planos
K.trilha('uv_planos', 'financas', 'Grandes planos', '🎯', 'alvo', '#FFB84D',
         'Viagem, casamento, estudar fora e o primeiro apartamento, sem susto no fim.')

K.licao('lv_pl_viagem', 'Uma viagem que não vira dívida', '🧳', 'alvo', 'iniciante', 'bcb_caderno emp_meubolso',
        'A passagem em promoção custou 600. A viagem inteira, 3.400. A diferença ninguém contou para o Vini.',
        'A passagem é só a **entrada** da viagem. O resto aparece depois.\n\n'
        '**A lista toda:** transporte, hospedagem, comida, passeios, locomoção, bagagem, documentos e uma sobra para imprevistos.\n\n'
        '**A conta:** divida o total pelos meses que faltam. Uma viagem de 3.000 em 10 meses pede 300 por mês.\n\n'
        '**Ficou caro?** Mude uma peça: a data, o destino, os dias ou o prazo. Fora da alta temporada, a mesma viagem costuma custar menos.\n\n'
        '**Para fora do país:** some documentos, seguro e a variação da moeda.\n\n'
        '**Guarde separado:** dinheiro com data marcada fica em lugar seguro e fácil de sacar.\n\n'
        '**Em uma frase:** a melhor viagem é a que já está paga quando você volta.',
        E('A viagem custa 3.000 e faltam 10 meses. Quanto guardar por mês?', '300|30|1.000|3.000', '3.000 divididos por 10 meses são 300.'),
        V('Achar uma passagem barata garante que a viagem vai sair barata.', False, 'Hospedagem e comida em um lugar caro podem passar muito do valor da passagem.'),
        M('O que costuma ser esquecido no orçamento da viagem?', 'Transporte dentro da cidade|Bagagem|O próprio destino|Imprevistos', [0, 1, 3], 'Pequenos itens somados pesam tanto quanto a passagem.'),
        W('Monte a meta da viagem.', 'Some tudo,|divida pelos meses|e guarde|antes de embarcar.', 'Assim a viagem termina no aeroporto, e não na fatura.'),
        E('A conta deu 500 por mês, e só cabem 300. Qual é a melhor saída?', 'Adiar, encurtar ou mudar o destino|Parcelar a diferença sem pensar|Tirar da reserva de emergência|Desistir de viajar para sempre', 'Mudar uma peça do plano costuma bastar.'),
        P('Ligue a mudança ao efeito.', 'Viajar fora da temporada=Preços menores|Ficar menos dias=Menos diárias|Adiar três meses=Parcela mensal menor', 'Dá para combinar mais de uma.'),
        C('O dinheiro da viagem tem data para ser usado, então deve ficar em lugar ___.', 'seguro e fácil de sacar|de muito risco|preso por dez anos|emprestado', 'Uma queda na véspera do embarque acabaria com o plano.'),
        O('Coloque o plano da viagem em ordem.', 'Escolher destino e data|Listar todos os custos|Dividir pelos meses que faltam|Comprar o que já dá para pagar', 'Comprar antes de listar é o que cria o susto.'))

K.licao('lv_pl_festa', 'Casamento sem começar devendo', '💍', 'balanca', 'iniciante', 'bcb_caderno emp_meubolso',
        'A festa durou seis horas. As parcelas, trinta e seis meses. O amor continua, mas a conta também.',
        'Uma festa tem um número que manda em todos os outros: **a quantidade de convidados**.\n\n'
        '**A conta por pessoa:** comida, bebida, lugar e lembrança crescem a cada nome na lista. A 150 por pessoa, 20 convidados a menos são 3.000.\n\n'
        '**Combine antes:** os dois dizem quanto podem, quem ajuda e o que é **indispensável** para cada um. O resto é enfeite.\n\n'
        '**Contratos:** leia o que está incluído, as datas de pagamento e o que acontece se for cancelado. Deixe tudo por escrito.\n\n'
        '**Reserve 10%** para o que aparecer no caminho.\n\n'
        '**E depois da festa?** Há casa, mudança e vida a dois. Não gaste nela o dinheiro do começo.\n\n'
        '**Em uma frase:** defina o total primeiro e faça a festa caber nele.',
        E('A 150 por convidado, quanto se economiza cortando 20 nomes da lista?', '3.000|300|1.500|7.500', '150 vezes 20. A lista é a alavanca mais forte da festa.'),
        W('Monte a regra da festa.', 'Primeiro o total,|depois a lista|de convidados,|e por fim os enfeites.', 'Na ordem contrária, o total vira surpresa.'),
        V('O melhor jeito de começar é contratar o salão e depois ver quanto há para gastar.', False, 'Sem um total definido, cada escolha parece pequena e a soma foge do controle.'),
        P('Ligue o item ao que faz o custo dele crescer.', 'Comida e bebida=Número de convidados|Salão=Data e tamanho|Fotógrafo=Horas de trabalho', 'Saber o que puxa cada preço mostra onde cortar.'),
        E('Noivos têm 20.000 para a festa. Quanto separar para imprevistos, usando 10%?', '2.000|200|10.000|20', '10% de 20.000 são 2.000. Se sobrar, vira começo de vida.'),
        C('O que foi combinado com cada fornecedor deve ficar ___.', 'por escrito|na memória|em segredo|para depois', 'No papel, a data, o preço e o que está incluído não mudam.'),
        M('O que combinar antes de contratar?', 'Quanto cada um pode pagar|O que é indispensável|A opinião de todos os parentes|Quem mais vai ajudar', [0, 1, 3], 'Conversar cedo evita briga e dívida.'),
        O('Coloque as etapas da festa em ordem.', 'Definir o valor total|Fechar a lista de convidados|Pedir três orçamentos|Assinar os contratos', 'Três orçamentos mostram se o preço está fora do normal.'))

K.licao('lv_pl_fora', 'Estudar fora: a conta em outra moeda', '✈️', 'livro', 'intermediario', 'bcb_caderno emp_cidadania',
        'O curso custa 5.000 na moeda de lá. Quanto é na sua? A resposta muda toda semana.',
        'Estudar fora tem dois desafios: juntar bastante e pagar em **outra moeda**.\n\n'
        '**O custo todo:** curso, passagem, visto, seguro, moradia, comida, transporte e uma reserva para voltar se precisar.\n\n'
        '**O câmbio mexe na conta:** se a moeda estrangeira sobe 10%, tudo o que falta pagar sobe junto.\n\n'
        '**Como suavizar:** comprar a moeda **aos poucos**, mês a mês. Você paga um preço médio e não depende de adivinhar o melhor dia.\n\n'
        '**Compare o custo final:** taxa, tarifa e imposto entram no preço. Pergunte sempre quanto sai **no total**.\n\n'
        '**Trabalho lá:** só conte com renda se o visto permitir, e nunca para pagar o básico do começo.\n\n'
        '**Em uma frase:** some tudo, compre a moeda em partes e leve uma folga.',
        E('Faltam 5.000 da moeda estrangeira, e ela vale 5. Quanto é preciso?', '25.000|5.000|1.000|10.000', '5.000 vezes 5. Se a moeda subir, o valor sobe junto.'),
        E('A moeda subiu de 5 para 5,50. Quanto os mesmos 5.000 custam agora?', '27.500|25.000|25.500|30.000', '5.000 vezes 5,50. São 2.500 a mais sem mudar nada no curso.'),
        V('Comprar a moeda aos poucos garante o menor preço possível.', False, 'Garante um preço médio. Você deixa de depender da sorte de um dia só.'),
        W('Monte a frase do câmbio.', 'Comprar em partes|divide o risco|de escolher|o pior dia.', 'Ninguém sabe qual será o melhor dia.'),
        P('Ligue o gasto ao momento em que ele aparece.', 'Visto e passagem=Antes de ir|Aluguel e comida=Todo mês, lá|Passagem de volta de emergência=Só se der errado', 'O último item é o mais esquecido, e o que mais faz falta.'),
        C('Ao comparar lugares para comprar moeda, olhe o custo ___, com taxa e imposto.', 'total|da propaganda|de ontem|do vizinho', 'Uma cotação bonita pode esconder uma tarifa alta.'),
        M('O que precisa entrar no orçamento de quem vai estudar fora?', 'Seguro-saúde|Reserva para emergências|O salário que talvez consiga lá|Moradia dos primeiros meses', [0, 1, 3], 'Renda incerta não paga conta certa.'),
        O('Coloque o plano de estudar fora em ordem.', 'Somar o custo na moeda de lá|Converter e pôr uma folga|Juntar e comprar moeda aos poucos|Pagar o curso e a passagem', 'A folga cobre a parte do câmbio que você não controla.'))

K.licao('lv_pl_ape', 'O primeiro apartamento alugado', '🔑', 'predio', 'iniciante', 'lei_inquilinato bcb_caderno',
        'O aluguel cabia no salário. O que não cabia era o condomínio, a garantia, o caminhão e a geladeira.',
        'O preço do anúncio é só o **aluguel**. Morar custa mais que ele.\n\n'
        '**A cada mês:** aluguel, condomínio, luz, água, gás, internet e imposto do imóvel, se estiver no contrato.\n\n'
        '**Para entrar:** a garantia, a mudança e os móveis básicos. Junte antes.\n\n'
        '**Garantia:** pode ser caução, fiador ou seguro. A lei permite pedir **só uma** por contrato, e a caução em dinheiro não passa de **três meses** de aluguel.\n\n'
        '**Vistoria:** fotografe tudo no primeiro dia. Ela decide quem paga o conserto na saída.\n\n'
        '**Antes de assinar:** leia o reajuste, o prazo e a multa por sair antes.\n\n'
        '**Em uma frase:** some o custo de entrar e o custo de ficar antes de pegar a chave.',
        E('Aluguel de 1.200, condomínio de 350 e contas de 250. Quanto custa morar ali por mês?', '1.800|1.200|1.550|2.400', 'O anúncio mostrava 1.200. A vida real pede 600 a mais.'),
        V('O dono pode exigir fiador e caução ao mesmo tempo, no mesmo contrato.', False, 'A lei permite só uma garantia por contrato.'),
        E('Com aluguel de 1.000, qual é a maior caução em dinheiro que podem pedir?', '3.000|1.000|6.000|12.000', 'O limite é de três meses de aluguel.'),
        W('Monte a dica da vistoria.', 'Fotografe tudo|no primeiro dia:|a foto decide|quem paga o conserto.', 'Mande as fotos por escrito para a imobiliária ou o dono.'),
        P('Ligue cada custo ao tipo dele.', 'Caminhão da mudança=Só na entrada|Condomínio=Todos os meses|Multa por sair antes=Só se quebrar o contrato', 'Separar os três evita o susto no segundo mês.'),
        C('Riscos que já existiam na parede devem aparecer na ___.', 'vistoria|conta de luz|festa de abertura|lista de compras', 'Sem registro, podem cobrar de você na saída.'),
        M('O que ler no contrato antes de assinar?', 'Como o aluguel é reajustado|A multa por sair antes|O time do dono|Quem paga o condomínio', [0, 1, 3], 'Pergunta feita antes da assinatura não custa nada.'),
        O('Coloque a mudança em ordem.', 'Somar o custo mensal de morar|Juntar o valor da entrada|Ler e assinar o contrato|Fazer a vistoria com fotos', 'Quem começa pela chave descobre os custos tarde demais.'))

K.desafio(
    ('lv_pl_viagem', E('Viagem de 4.800 daqui a um ano. Quanto por mês?', '400|480|48|800', '4.800 divididos por 12 meses dão 400.')),
    ('lv_pl_festa', E('A festa passou do orçamento. Qual corte costuma pesar mais?', 'Reduzir a lista de convidados|Trocar a cor das flores|Mudar a música|Tirar um doce', 'Quase tudo se multiplica pelo número de pessoas.')),
    ('lv_pl_fora', V('Se a moeda estrangeira cair, quem já comprou tudo perdeu a chance de pagar menos.', True, 'E se subir, ganhou proteção. Comprar em partes fica no meio dos dois casos.')),
    ('lv_pl_ape', E('Manchete inventada: "Inquilino paga pintura que já estava ruim". O que faltou?', 'Fotos da vistoria na entrada|Um fiador rico|Uma festa|Mais móveis', 'Sem prova do estado inicial, a conta pode ficar com quem sai.')),
    ('lv_pl_viagem', W('Monte a regra dos sonhos com data.', 'Sonho com data|e valor|vira plano,|sem isso vira dívida.', 'A data mostra quantos meses há para juntar.')),
    ('lv_pl_fora', P('Ligue o plano ao cuidado principal.', 'Intercâmbio=Variação da moeda|Casamento=Número de pessoas|Aluguel=Custos além do anúncio', 'Cada sonho tem um ponto que costuma estourar.')),
    ('lv_pl_ape', M('O que somar para saber quanto custa entrar em um imóvel alugado?', 'A garantia|A mudança|O salário do dono|Os móveis básicos', [0, 1, 3], 'Essa soma é paga de uma vez, antes do primeiro mês.')),
    ('lv_pl_festa', C('Um casal que gasta tudo na festa começa a vida sem ___.', 'uma reserva|fotos|convidados|bolo', 'E é justamente no começo que surgem mais gastos novos.')),
    ('lv_pl_viagem', T('Esta é a poupança da viagem de Vini. Toque no mês em que ele tirou dinheiro dela.', G([300, 600, 900, 700, 1000, 1300, 1600], 'Dinheiro guardado (exemplo).', [(2, 900, 'acima'), (3, 700, 'abaixo'), (6, 1600, 'esq')]), 1, 'Em B o valor caiu. Um saque no meio do caminho empurra a data da viagem.')),
    ('lv_pl_fora', O('Coloque os planos do prazo mais curto ao mais longo, no caso mais comum.', 'Passeio de fim de semana|Viagem de férias|Festa de casamento|Um ano estudando fora', 'Quanto maior o plano, mais cedo se começa a juntar.')))

UNIDADES, AULAS, LICOES, NIVEIS = K.unidades, K.aulas, K.licoes, K.niveis
