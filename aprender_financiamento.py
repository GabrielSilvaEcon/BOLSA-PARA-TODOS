"""Aprender · FINANCIAMENTOS E CONSÓRCIO, lições novas da trilha ue_financiamento (Educação financeira) — SÓ DADOS.

Cartão de abertura, aula curta e 8 perguntas por lição, no mesmo desenho das outras trilhas. A ordem da trilha está em aprender_reforco.TRILHAS.
Fontes conferidas em 2026-12-31: Leis 11.795/2008 e 9.514/1997 e Decreto-Lei 911/1969 lidos no Planalto; FGTS, registro do imóvel e baixa da garantia do
carro, por pesquisa nas páginas oficiais. Exemplos hipotéticos; nada recomenda banco, loja ou administradora.
Nos outros idiomas o conteúdo é adaptado: nos Estados Unidos e em Portugal o consórcio vira leasing; no México, autofinanciamiento."""
from __future__ import annotations

from aprender_formatos import C, E, G, M, O, P, T, V, W

V_ = "2026-12-31"
FONTES_NOVAS = {
    "lei_consorcio": ("Lei 11.795/2008 — Sistema de Consórcios", "https://www.planalto.gov.br/ccivil_03/_ato2007-2010/2008/lei/l11795.htm"),
    "lei_garantia_movel": ("Decreto-Lei 911/1969 — Alienação fiduciária de bens móveis", "https://www.planalto.gov.br/ccivil_03/decreto-lei/1965-1988/del0911.htm"),
    "lei_garantia_imovel": ("Lei 9.514/1997 — Alienação fiduciária de imóvel", "https://www.planalto.gov.br/ccivil_03/leis/l9514.htm"),
    "lei_fgts": ("Lei 8.036/1990 — FGTS (uso na casa própria, art. 20)", "https://www.planalto.gov.br/ccivil_03/leis/l8036consol.htm"),
    "caixa_fgts_casa": ("Caixa — Utilização do FGTS na casa própria", "https://www.caixa.gov.br/voce/habitacao/Paginas/utilizacao-fgts.aspx"),
    "tjdft_registro": ("TJDFT — O cartório de registro de imóveis",
                       "https://www.tjdft.jus.br/publicacoes/edicoes/manuais-e-cartilhas/cartilha-de-cartorios-extrajudiciais/o-cartorio-de-registro-de-imoveis"),
    "detran_baixa": ("Detran Tocantins — Baixa da alienação do veículo",
                     "https://www.to.gov.br/noticias/detran-orienta-proprietarios-de-veiculos-sobre-como-fazer-a-baixa-de-alienacao/6re44t4gfapl"),
}
UNIDADES: list[dict] = []                                  # a trilha já existe (aprender_especializacoes.py)
AULAS: list[dict] = []
LICOES: list[dict] = []
NIVEIS: dict[str, str] = {}


def _l(lid, titulo, icone, svg, fontes, cartao, texto, *exercicios):
    aula = "a" + lid[1:]
    AULAS.append(dict(id=aula, titulo=titulo, min=4, assunto="fundamentos", dificuldade="iniciante", relacionadas=[], fontes=fontes.split(), iniciante=texto))
    LICOES.append(dict(id=lid, unidade="ue_financiamento", titulo=titulo, icone=icone, icone_svg=svg, aula=aula, cartao=cartao,
                       exercicios=[dict(e, fonte=fontes.split(), validado=V_) for e in exercicios]))
    NIVEIS[lid] = "iniciante"


_l('le_qual_escolher', 'Empréstimo, financiamento ou consórcio?', '🧭', 'balanca', 'emp_bcb emp_meubolso lei_consorcio',
   'Três portas levam ao mesmo carro. Uma cobra mais caro, outra segura o carro como garantia e a terceira pede paciência.',
   'Os três servem para comprar algo sem ter todo o dinheiro hoje. O que muda é **quando você recebe**, **quanto custa** e **o que acontece se você não pagar**.\n\n'
   '**Empréstimo:** o dinheiro cai na conta e você usa como quiser. É o mais livre e, sem garantia, costuma ter os juros mais altos.\n\n'
   '**Financiamento:** o dinheiro vai direto para a compra, e o próprio bem costuma ficar de garantia. Os juros tendem a ser menores, mas quem para de pagar pode perder o bem.\n\n'
   '**Consórcio:** um grupo junta dinheiro todo mês. Não há juros, mas há **taxa de administração**, e ninguém sabe quando vai ser contemplado.\n\n'
   '**Como decidir:** pergunte primeiro se você precisa do bem agora. Se precisa, compare financiamento e empréstimo pelo **CET** e pelo total a pagar. '
   'Se pode esperar, compare o consórcio com juntar o dinheiro e pagar à vista.\n\n'
   '**Em uma frase:** a pressa escolhe o caminho, e o total a pagar escolhe a proposta.',
   P('Ligue cada caminho ao que ele tem de diferente.', 'Empréstimo=Dinheiro livre na conta|Financiamento=O bem comprado fica de garantia|Consórcio=Um grupo junta dinheiro e contempla aos poucos',
     'Liberdade, garantia e espera: é isso que separa os três.'),
   E('O carro de Nina quebrou de vez e ela precisa de outro nesta semana. Qual caminho já fica de fora?',
     'O consórcio, porque não tem data certa|Pagar à vista com desconto|O financiamento do banco|O empréstimo pessoal', 0, 'No consórcio, a contemplação pode vir no começo ou só no fim do grupo.'),
   V('Com um bem de garantia, os juros costumam ser menores do que sem garantia.', True, 'A garantia diminui o risco de quem empresta, e isso costuma baixar a taxa.'),
   W('Monte a pergunta que vem antes de todas.', 'Preciso|disso agora|ou posso|esperar?', 'A resposta já elimina alguns caminhos e deixa a comparação mais fácil.'),
   C('Para comparar duas propostas de crédito, olhe o CET e o ___.', 'brinde da loja|total a pagar|nome do vendedor|tamanho do banco', 1, 'O CET junta juros, tarifas e seguros. O total mostra quanto sai do seu bolso.'),
   E('Rui pode esperar dois anos pelo carro. Com o que vale a pena comparar o consórcio?',
     'Com a opinião do vendedor|Com o carro mais caro da loja|Com juntar o dinheiro e pagar à vista|Com o limite do cartão', 2, 'Quem pode esperar também pode guardar o mesmo valor todo mês, sem pagar taxa de administração.'),
   O('Coloque a escolha em ordem.', 'Ver se precisa do bem agora|Separar os caminhos que servem|Pedir o CET de cada proposta|Ler o contrato e assinar', 'Começar pela necessidade evita comparar propostas que nem servem para você.'),
   M('O que pode acontecer com quem para de pagar um financiamento?', 'Perder o bem que ficou de garantia|Ganhar mais prazo sem pedir|Pagar multa e juros do atraso|Receber as parcelas de volta', [0, 2],
     'Por isso a parcela precisa caber com folga, e o banco deve ser procurado antes do atraso.'))

_l('le_carro', 'Financiar um carro', '🚗', 'cofre', 'lei_garantia_movel emp_cdc emp_bcb detran_baixa',
   'A parcela coube no bolso. Aí chegaram o seguro, o imposto, o combustível e o primeiro conserto.',
   'No financiamento, o banco paga a loja e você paga o banco em parcelas. Até a última, o carro fica em **alienação fiduciária**: você usa, mas ele é a garantia da dívida.\n\n'
   '**Se parar de pagar:** o banco pode tomar o carro e vender. Se a venda não cobrir a dívida, o que falta continua sendo cobrado.\n\n'
   '**A entrada:** quanto maior, menos dinheiro emprestado e menos juros. Só não gaste nela a sua reserva inteira.\n\n'
   '**O custo de ter o carro:** some seguro, IPVA, combustível e manutenção à parcela. É esse total que precisa caber no mês.\n\n'
   '**Cuidado com a oferta:** parcela pequena pode esconder um prazo longo, e "taxa zero" pode vir com um preço maior. Peça o **CET** e compare com o preço à vista.\n\n'
   '**Depois de quitar:** confira se a garantia saiu do documento do carro. Sem isso, a venda fica travada.\n\n'
   '**Em uma frase:** some o custo de ter o carro e compare o total antes de olhar a parcela.',
   E('Até a última parcela, o que o carro financiado é para o banco?', 'Um presente|Um carro reserva|Um investimento sem risco|A garantia da dívida', 3, 'Você usa o carro, mas ele responde pela dívida até o fim do contrato.'),
   V('Se o banco tomar e vender o carro, a dívida sempre acaba ali.', False, 'Se a venda não cobrir tudo, o que falta continua sendo cobrado.'),
   M('O que entra no custo mensal de ter um carro?', 'Seguro e imposto|O preço do carro do vizinho|Combustível e manutenção|O brinde da loja', [0, 2], 'A parcela é só uma parte. O carro também gasta parado na garagem.'),
   W('Monte a frase sobre a entrada.', 'Entrada maior,|menos dívida|e menos juros|no total.', 'O que você paga na hora não rende juros para o banco.'),
   E('A loja anuncia "taxa zero", mas à vista o mesmo carro sai bem mais barato. O que isso mostra?',
     'Que a loja errou o preço|Que o custo pode estar dentro do preço|Que pagar à vista é pior|Que não há custo nenhum', 1, 'Compare sempre o total parcelado com o preço à vista: a diferença é o custo do prazo.'),
   T('Uma linha é o valor do carro e a outra é a dívida. Toque onde vender o carro NÃO pagaria a dívida.',
     G([50, 40, 34, 30, 27, 25, 23], 'Valor do carro e dívida ao longo do tempo (exemplo).', [(2, 34, 'abaixo'), (4, 27, 'acima'), (6, 23, 'acima')], [48, 45, 41, 32, 22, 12, 0], ['Valor do carro', 'Dívida']),
     0, 'Em A, a dívida ainda é maior que o valor do carro. Uma entrada maior encurta essa fase.'),
   C('Depois de quitar o carro, confira se a ___ saiu do documento.', 'cor do carro|placa do carro|garantia do banco|marca do carro', 2, 'Enquanto ela aparece no documento, a transferência para outra pessoa fica travada.'),
   O('Coloque a compra do carro em ordem.', 'Somar quanto custa ter o carro|Juntar a entrada|Pedir o CET em mais de um banco|Ler o contrato e só então assinar', 'Quem começa pela parcela costuma descobrir os outros gastos tarde demais.'))

_l('le_casa_propria', 'Financiar a casa própria', '🏡', 'predio', 'lei_garantia_imovel lei_fgts caixa_fgts_casa tjdft_registro',
   'Dona Rita juntou a entrada durante anos. Na semana da assinatura, descobriu que ainda faltava pagar outra conta.',
   'O financiamento da casa costuma ser a dívida mais longa da vida. Em tantos anos, uma diferença pequena na taxa vira muito dinheiro.\n\n'
   '**A entrada:** o banco costuma financiar só uma parte do valor do imóvel. O resto sai do seu bolso.\n\n'
   '**O FGTS:** quem tem pelo menos três anos de trabalho com FGTS pode usar o saldo na casa própria: na entrada, para abater a dívida ou para ajudar nas parcelas, conforme as regras.\n\n'
   '**Os custos que quase ninguém conta:** o **ITBI**, que é o imposto da prefeitura, a escritura, o registro, a avaliação do imóvel, a mudança e, em prédio, o condomínio.\n\n'
   '**O registro:** a casa só passa para o seu nome quando a compra é registrada no **Registro de Imóveis**. Contrato na gaveta não basta.\n\n'
   '**Se faltar dinheiro:** o imóvel é a garantia, e quem para de pagar pode perdê-lo. Procure o banco antes do primeiro atraso.\n\n'
   '**Em uma frase:** junte para a entrada e para os custos da compra, e entre com uma folga para os primeiros meses.',
   E('Além da entrada, o que Dona Rita precisava ter guardado?', 'O valor de um segundo imóvel|O dinheiro do imposto, da escritura e do registro|As parcelas dos vizinhos|Um presente para o corretor', 1,
     'Esses custos aparecem perto da assinatura e costumam ser pagos à vista.'),
   V('Contrato assinado e guardado na gaveta já põe a casa no seu nome.', False, 'A propriedade só muda de dono com o registro no Registro de Imóveis.'),
   P('Ligue cada gasto da casa ao que ele é.', 'ITBI=Imposto da prefeitura na compra|Registro=Põe a casa no seu nome|Condomínio=Divide os gastos do prédio', 'Os dois primeiros vêm na compra. O último volta todo mês.'),
   C('O FGTS pode ajudar na compra da casa ___.', 'de praia|de um amigo|própria|de aluguel', 2, 'Ele pode entrar na entrada, no saldo da dívida ou nas parcelas, seguindo as regras do fundo.'),
   W('Monte o cuidado com o atraso.', 'Vai atrasar?|Fale com o banco|antes do vencimento,|não depois.', 'Antes do atraso há mais saídas, e a casa não corre risco.'),
   T('A taxa é a mesma nos três pontos. Toque no prazo em que se paga MAIS juros no total.',
     G([20, 45, 72, 100, 130], 'Total de juros conforme o prazo aumenta (exemplo).', [(0, 20, 'acima'), (2, 72, 'acima'), (4, 130, 'esq')]), 2, 'Prazo maior baixa a parcela, mas os juros correm por mais tempo.'),
   M('O que costuma deixar o financiamento da casa mais barato no total?', 'Dar uma entrada maior|Esticar o prazo ao máximo|Abater a dívida antes da hora|Assinar sem comparar bancos', [0, 2], 'Menos dívida e menos tempo: são os dois jeitos de pagar menos juros.'),
   E('O banco aprovou uma parcela que leva quase tudo o que sobra no mês de Igor. O que é mais prudente?',
     'Assinar, já que o banco aprovou|Pedir um cartão para completar|Contar com um aumento de salário|Buscar uma casa ou um prazo que deixe folga', 3, 'A aprovação diz quanto o banco aceita emprestar, e não quanto cabe com segurança na sua vida.'))

_l('le_consorcio_pratica', 'Consórcio na prática', '🎟️', 'alvo', 'lei_consorcio',
   '"Contemplação garantida no primeiro mês!", diz o anúncio. Quem entende de consórcio já desconfia.',
   'No consórcio, cada um paga a sua cota todo mês. Com o dinheiro do grupo, alguns são **contemplados** e recebem a carta de crédito para comprar o bem.\n\n'
   '**Sorteio:** depende da sorte. Pode sair no começo ou só no fim do grupo.\n\n'
   '**Lance:** é uma oferta para antecipar parcelas. Quem faz o melhor lance, pelas regras do contrato, pode ser contemplado antes.\n\n'
   '**O que você paga:** a cota, a **taxa de administração** e, se o contrato previr, fundo de reserva e seguro. As parcelas acompanham o preço do bem e podem subir.\n\n'
   '**Depois de contemplado:** você continua pagando até o fim, e o bem comprado costuma ficar de garantia.\n\n'
   '**Se desistir:** você tem direito a receber de volta o que pagou para o fundo do grupo, mas não na hora. Leia no contrato quando e quanto.\n\n'
   '**Em uma frase:** ninguém pode garantir a data, então entre só se puder esperar até o fim.',
   E('Um vendedor promete contemplação em um mês, com certeza. O que pensar?', 'Que é um dia de sorte|Que vale pagar uma taxa por fora|Que ninguém pode garantir a data|Que todo grupo é assim', 2,
     'A lei só prevê sorteio e lance, e depende de o grupo ter dinheiro. Promessa de data é sinal de alerta.'),
   V('Quem é contemplado para de pagar as parcelas.', False, 'As parcelas seguem até o fim do grupo. É assim que os outros também recebem.'),
   P('Ligue cada palavra do consórcio ao que ela quer dizer.', 'Sorteio=Depende da sorte|Lance=Oferta para antecipar parcelas|Carta de crédito=Valor para comprar o bem', 'O sorteio e o lance são os dois caminhos até a carta.'),
   W('Monte a regra de quem entra num consórcio.', 'Só entro|se puder esperar|até o último mês|do grupo.', 'Se a contemplação vier antes, ótimo. O plano não pode depender disso.'),
   E('As parcelas do consórcio de Lia subiram no meio do grupo. Qual costuma ser a causa?', 'O preço do bem subiu|Alguém do grupo casou|Ela pagou em dia|O sorteio mudou de dia', 0, 'As parcelas são uma parte do preço do bem. Se ele sobe, elas sobem junto.'),
   C('Quem desiste do consórcio recebe o que pagou ___.', 'na hora do pedido|no prazo que está no contrato|em dobro|em prêmios da loja', 1, 'A devolução segue a lei e o contrato, e quase sempre é preciso esperar.'),
   M('O que somar para saber quanto custa o consórcio?', 'A taxa de administração do grupo|A opinião do vendedor|O fundo de reserva e o seguro|O número de participantes', [0, 2], 'Sem juros não é sem custo. Some tudo e compare com o preço à vista.'),
   O('Coloque o caminho do consórcio em ordem.', 'Assinar o contrato|Pagar as parcelas do grupo|Ser contemplado|Comprar o bem com a carta', 'Depois da compra, as parcelas continuam até o fim do grupo.'))
