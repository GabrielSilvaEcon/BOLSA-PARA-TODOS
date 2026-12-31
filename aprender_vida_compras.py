"""Aprender · ECONOMIZAR, trilhas novas (contas da casa e direitos na compra) — SÓ DADOS.

Fontes conferidas em 2026-12-31: Código de Defesa do Consumidor (arts. 18, 26, 30, 35, 39, 42, 49 e 50) lido no Planalto; as outras, por pesquisa nas páginas oficiais.
Preços de exemplo, sem marca. Nos outros idiomas os direitos são os de cada país (app/assets/idiomas/licoes)."""
from __future__ import annotations

from aprender_caderno import C, Caderno, E
from aprender_formatos import G, M, O, P, T, V, W

FONTES_NOVAS = {
    "cdc": ("Código de Defesa do Consumidor — Lei 8.078/1990", "https://www.planalto.gov.br/ccivil_03/leis/l8078compilado.htm"),
    "procon_luz": ("Procon-SP — Consumo de água e energia elétrica", "https://www.procon.sp.gov.br/wp-content/uploads/2021/04/ConsumodeAguaedeEnergiaEletrica.pdf"),
    "pi_bandeiras": ("Governo do Piauí — Bandeiras tarifárias: o que significam",
                     "https://www.pi.gov.br/bandeiras-tarifarias-na-energia-o-que-significam-e-como-consumidores-podem-se-proteger/"),
    "anatel_porta": ("Anatel — Portabilidade", "https://www.gov.br/anatel/pt-br/consumidor/conheca-seus-direitos-2/telefonia-movel/portabilidade"),
    "procon_porta": ("Assembleia de Minas (Procon) — Portabilidade na telefonia", "https://www.almg.gov.br/acompanhe/noticias/arquivos/2019/09/09_procon_release_portabilidade.html"),
    "procon_rs": ("Procon-RS — Direito de arrependimento", "https://procon.rs.gov.br/direito-de-arrependimento"),
    "procon_pr": ("Procon-PR — Prazos para reclamação", "https://www.procon.pr.gov.br/Pagina/Dicas-e-Direitos-Prazos-para-Reclamacao"),
}
K = Caderno("2026-12-31")

# ============================================================ Contas da casa
K.trilha('uv_contas', 'economizar', 'Contas da casa mais leves', '🔌', 'raio', '#FFB84D',
         'Luz, internet e celular, assinaturas esquecidas, transporte e compra de usados.')

K.licao('lv_ec_luz', 'Entendendo a conta de luz', '💡', 'raio', 'iniciante', 'procon_luz pi_bandeiras',
        'Bento apagava todas as lâmpadas e a conta não baixava. O vilão estava no banheiro, fazendo barulho de chuva.',
        'A conta de luz é uma multiplicação: **potência × horas de uso × preço**.\n\n'
        '**Quem pesa:** o que esquenta ou esfria. Chuveiro elétrico, ar-condicionado, ferro e geladeira gastam muito mais que uma lâmpada.\n\n'
        '**Exemplo:** um chuveiro de 5.000 watts ligado 1 hora gasta 5 kWh. Uma lâmpada de 10 watts precisaria de 500 horas para gastar o mesmo.\n\n'
        '**A cor da bandeira:** verde não tem acréscimo. Amarela e vermelha deixam a energia mais cara naquele mês.\n\n'
        '**Onde agir:** banhos mais curtos, juntar roupa para passar de uma vez, borracha da geladeira em bom estado e selo de eficiência na hora de comprar.\n\n'
        '**Em uma frase:** para baixar a conta, comece pelo que esquenta e esfria.',
        E('Qual destes costuma pesar mais na conta de luz?', 'Chuveiro elétrico|Lâmpada de LED|Carregador de celular|Relógio da cozinha', 'Aparelhos que esquentam usam muita potência.'),
        E('Um aparelho de 1.000 watts fica ligado 3 horas por dia. Quanto gasta em 30 dias?', '90 kWh|3 kWh|30 kWh|900 kWh', '1.000 watts por 1 hora são 1 kWh. São 3 por dia, 90 no mês.'),
        P('Ligue a cor da bandeira ao efeito.', 'Verde=Sem acréscimo|Amarela=Um acréscimo na tarifa|Vermelha=O maior acréscimo', 'Ela avisa quando está mais caro gerar energia.'),
        W('Monte a dica da conta de luz.', 'Comece a economizar|pelo que esquenta|e pelo que esfria,|não pelas lâmpadas.', 'É ali que cada minuto a menos aparece na conta.'),
        V('Reduzir o banho de 15 para 8 minutos quase não muda o gasto do chuveiro elétrico.', False, 'O gasto acompanha o tempo. Quase metade do tempo, quase metade do gasto.'),
        C('Na conta de luz, o consumo do mês aparece em ___.', 'kWh|litros|graus|metros', 'Compare esse número com o do mesmo mês do ano passado.'),
        T('Este é o consumo de uma casa, mês a mês. Toque no mês em que o ar-condicionado mais trabalhou.', G([180, 190, 210, 320, 300, 220, 185], 'Consumo em kWh (exemplo).', [(1, 190, 'acima'), (3, 320, 'acima'), (6, 185, 'esq')]), 1, 'Em B o consumo dá um salto. O gráfico da conta ajuda a achar o motivo.'),
        O('Coloque a investigação de uma conta alta em ordem.', 'Comparar o kWh com o mês passado|Ver a bandeira do mês|Listar os aparelhos que esquentam e esfriam|Reduzir o uso do maior deles', 'Às vezes o consumo é igual, e foi a tarifa que subiu.'))

K.licao('lv_ec_internet', 'Internet e celular pelo preço certo', '📶', 'lupa', 'iniciante', 'anatel_porta procon_porta',
        'Cliente há oito anos, Sônia paga mais que o vizinho que chegou ontem. A fidelidade dela virou desconto para os outros.',
        'Planos novos costumam ser melhores que o seu antigo, e a operadora raramente avisa.\n\n'
        '**Olhe o uso:** quantos gigas você usa no mês? Muita gente paga por 50 e usa 8.\n\n'
        '**Peça de novo:** ligue uma vez por ano, diga o preço do concorrente e pergunte por uma oferta para quem já é cliente.\n\n'
        '**Trocar é possível:** com a **portabilidade**, você muda de operadora e mantém o número. O pedido é feito na operadora **nova**. Não cancele a linha antiga antes.\n\n'
        '**Fidelidade:** se há desconto com prazo mínimo, sair antes pode gerar multa **proporcional** ao que falta.\n\n'
        '**Pacotes:** some só o que usa. O canal extra que ninguém vê também está na conta.\n\n'
        '**Em uma frase:** uma ligação por ano pode valer o ano inteiro.',
        E('Sônia usa 8 gigas e paga por 50. O que fazer primeiro?', 'Pedir um plano do tamanho do uso|Usar mais gigas|Comprar outro chip|Esperar o plano acabar', 'O uso real aparece no aplicativo da operadora.'),
        E('Quer trocar de operadora e manter o número. Onde se faz o pedido?', 'Na operadora nova|Na operadora antiga|No banco|Na loja do aparelho', 'Ela cuida da mudança. Cancelar a linha antes pode fazer você perder o número.'),
        V('Quem sai antes do fim da fidelidade paga sempre o valor do contrato inteiro.', False, 'A multa deve ser proporcional ao tempo que falta e ao benefício recebido.'),
        W('Monte a frase da ligação anual.', 'Pergunte todo ano|se existe|um plano melhor|para quem já é cliente.', 'O preço para clientes novos é um bom argumento.'),
        P('Ligue a palavra do contrato de celular ao significado.', 'Portabilidade=Mudar de empresa com o mesmo número|Prazo de fidelidade=Tempo mínimo combinado|Franquia de dados=Gigas incluídos no mês', 'Conhecer as três ajuda a ler qualquer oferta.'),
        E('Uma ligação de 20 minutos baixou o plano de 120 para 90. Quanto isso rende no ano?', '360|30|90|1.080', '30 a menos por mês, 12 vezes.'),
        M('O que conferir antes de aceitar uma oferta?', 'O preço depois da promoção|Se há prazo mínimo|A voz do atendente|O que está incluído', [0, 1, 3], 'Preço de três meses não é preço do plano.'),
        O('Coloque a troca de plano em ordem.', 'Ver quanto você usa|Pesquisar as ofertas|Pedir um preço melhor à sua operadora|Trocar, se não chegarem perto', 'Muitas vezes a troca nem é necessária.'))

K.licao('lv_ec_assinaturas', 'Assinaturas esquecidas', '🔁', 'lupa', 'iniciante', 'bcb_caderno cvm_vieses_consumidor',
        'O teste era grátis por sete dias. Isso foi há catorze meses. Fábio nunca mais abriu o aplicativo.',
        'Assinatura é um gasto que **não pede licença**: ela se repete enquanto você não disser não.\n\n'
        '**Por que passa batido:** o valor é pequeno e cai sozinho no cartão. Cinco de 20 são 100 por mês, 1.200 por ano.\n\n'
        '**A caça:** leia três meses de fatura e marque tudo o que se repete. Veja também as assinaturas na loja de aplicativos do celular.\n\n'
        '**A pergunta:** usei nos últimos 30 dias? Se não, cancele. Dá para voltar quando quiser.\n\n'
        '**Teste grátis:** no dia em que assinar, ponha um lembrete para **dois dias antes** do fim.\n\n'
        '**Rodízio:** em vez de quatro serviços de vídeo, assine um por vez.\n\n'
        '**Em uma frase:** assine de propósito, e não por esquecimento.',
        E('Cinco assinaturas de 20 por mês. Quanto em um ano?', '1.200|100|240|600', '100 por mês, 12 vezes. Valor pequeno repetido vira grande.'),
        W('Monte a pergunta da faxina.', 'Se não usei|nos últimos|trinta dias,|cancelo hoje.', 'Quase todas deixam você voltar com um toque.'),
        V('Apagar o aplicativo do celular cancela a assinatura.', False, 'O aplicativo some, e a cobrança continua. É preciso cancelar na loja ou no site.'),
        E('Quando pôr o lembrete de um teste grátis de sete dias?', 'No dia em que assinar|Quando chegar a fatura|No mês seguinte|Nunca', 'Depois a gente esquece, e é com isso que a empresa conta.'),
        P('Ligue cada caso à atitude.', 'Uso toda semana=Manter|Uso só em uma época do ano=Assinar só nela|Nem lembrava que tinha=Cancelar', 'O segundo caso é o que mais gera economia sem perda.'),
        C('Assinar um serviço de vídeo por vez e ir trocando é fazer um ___.', 'rodízio|empréstimo novo|desperdício|investimento', 'Você vê tudo do mesmo jeito, pagando um de cada vez.'),
        M('Onde procurar assinaturas esquecidas?', 'Fatura do cartão|Loja de aplicativos do celular|Gaveta da cozinha|Extrato da conta', [0, 1, 3], 'Olhe três meses, porque algumas cobram de tempos em tempos.'),
        O('Coloque a faxina em ordem.', 'Listar tudo o que se repete|Marcar o que foi usado no mês|Cancelar o resto|Conferir a próxima fatura', 'A última etapa pega a cobrança que teimou em ficar.'))

K.licao('lv_ec_transporte', 'Quanto custa ir e vir', '🚌', 'balanca', 'iniciante', 'bcb_caderno emp_meubolso',
        'Olga vendeu o carro "que já estava pago" e passou a sobrar dinheiro. Pago, sim. De graça, nunca.',
        'Carro quitado continua custando. Só que o gasto vem em pedaços.\n\n'
        '**O custo escondido:** combustível, seguro, impostos, manutenção, estacionamento e a **desvalorização**, que é o quanto ele perde de preço por ano.\n\n'
        '**Exemplo (hipotético):** 9.600 de gastos e 3.600 de desvalorização no ano são 13.200, ou 1.100 por mês.\n\n'
        '**Compare com o seu uso:** quanto você gastaria com transporte público, aplicativo, bicicleta ou carona para os mesmos trajetos?\n\n'
        '**Não é tudo ou nada:** dá para usar ônibus na semana e carro no fim de semana, ou dividir a carona do trabalho.\n\n'
        '**Tempo e segurança também contam.** A opção mais barata nem sempre é a melhor para você.\n\n'
        '**Em uma frase:** some o ano inteiro do carro antes de dizer que ele é barato.',
        E('Um carro custa 13.200 por ano, somando tudo. Quanto dá por mês?', '1.100|132|1.320|3.300', '13.200 divididos por 12 meses são 1.100.'),
        V('Carro quitado não tem custo mensal.', False, 'Combustível, seguro, impostos, manutenção e perda de valor continuam.'),
        C('A perda de preço do carro com o passar do tempo se chama ___.', 'desvalorização|combustível|rodízio|revisão', 'Ninguém manda boleto dela, mas ela aparece na hora de vender.'),
        P('Ligue o gasto à frequência mais comum.', 'Combustível=Toda semana|Seguro e impostos do carro=Todo ano|Troca de pneus=A cada poucos anos', 'O gasto raro precisa ser dividido por mês para entrar no orçamento.'),
        W('Monte a conta do carro.', 'Some o ano,|divida por doze|e compare|com as outras opções.', 'Só com o número do mês dá para comparar com a passagem.'),
        E('Quatro colegas dividem a carona, que custa 40 por dia. Quanto cada um paga?', '10|40|20|4', '40 divididos por 4. Nos dias úteis, a diferença é grande.'),
        M('O que entra na conta do carro?', 'Estacionamento|Manutenção|O preço da casa|Seguro', [0, 1, 3], 'E ainda impostos, combustível e desvalorização.'),
        O('Coloque a decisão sobre o carro em ordem.', 'Somar o gasto do ano|Listar os seus trajetos|Calcular os trajetos de outro jeito|Decidir com custo, tempo e segurança', 'O número ajuda, e a decisão continua sendo sua.'))

K.licao('lv_ec_usado', 'Comprar usado sem cair em cilada', '♻️', 'carrinho', 'iniciante', 'cdc emp_consumidor',
        'Metade do preço, quase novo e o vendedor "com pressa porque vai viajar". Uma dessas três coisas é um aviso.',
        'Usado bom economiza dinheiro e lixo. O segredo está em **ver, testar e pagar com cuidado**.\n\n'
        '**Pesquise o preço:** veja quanto custa novo e quanto pedem por outros usados. Muito abaixo de todos é sinal de problema.\n\n'
        '**Teste:** ligue, abra, carregue, conecte. Peça nota fiscal ou outra prova de origem.\n\n'
        '**Encontro:** lugar público e movimentado, de dia, e com companhia se der.\n\n'
        '**Pagamento:** só depois de ver. Desconfie de sinal para "segurar" o produto e de quem pede para sair do site.\n\n'
        '**Bons usados:** livros, móveis, roupas, bicicletas. **Evite:** capacete e cadeirinha de criança, que podem ter sofrido batida sem deixar marca.\n\n'
        '**Em uma frase:** preço bom com pressa demais costuma sair caro.',
        E('Um celular usado custa metade dos outros anúncios, e pedem sinal hoje. O que é mais provável?', 'Golpe|Sorte|Promoção oficial|Erro de digitação', 'Preço baixo, pressa e pagamento antecipado são o trio clássico.'),
        P('Ligue o item ao cuidado.', 'Celular usado=Testar e pedir a prova de origem|Cadeirinha de criança=Preferir nova|Livro usado=Olhar se faltam páginas', 'O que protege a vida pede histórico conhecido.'),
        V('Pagar um sinal antes de ver o produto é a forma mais segura de garantir a compra.', False, 'Se o vendedor sumir, o sinal vai junto. Veja primeiro, pague depois.'),
        W('Monte a ordem da compra.', 'Primeiro veja,|depois teste|e só então|pague.', 'Quem vende de verdade aceita essa ordem.'),
        C('O melhor lugar para se encontrar com quem vende é um local ___.', 'público e movimentado|escuro e vazio|bem distante|sem nome', 'Se o vendedor insistir em outro lugar, desista.'),
        E('O sofá novo custa 2.000. O usado, 700, mais 200 de frete. Quanto se economiza?', '1.100|1.300|900|2.700', '700 mais 200 são 900. 2.000 menos 900 são 1.100.'),
        M('O que combina com uma boa compra de usado?', 'Comparar vários anúncios|Testar na hora|Sair do site para pagar|Pedir a nota', [0, 1, 3], 'Fora do site, você perde a proteção que ele oferece.'),
        O('Coloque a compra do usado em ordem.', 'Pesquisar o preço normal|Conversar pelo próprio site|Encontrar e testar|Pagar e pegar um recibo', 'O recibo ajuda se aparecer um defeito escondido.'))

K.desafio(
    ('lv_ec_luz', E('A família quer baixar a conta de luz. Qual mudança tende a render mais?', 'Encurtar os banhos quentes|Tirar o relógio da tomada|Trocar a cor da lâmpada|Desligar a campainha', 'O chuveiro elétrico está entre os que mais gastam.')),
    ('lv_ec_internet', E('Manchete inventada: "Cliente cancela a linha antes de trocar e perde o número". O que faltou saber?', 'Que o pedido é feito na operadora nova|Que o número é do banco|Que só dá para trocar no Natal|Que o chip tem validade', 'A nova cuida de tudo. A linha antiga fica ativa até a mudança.')),
    ('lv_ec_assinaturas', E('Três assinaturas de 25 sem uso há um ano. Quanto já foi embora?', '900|75|300|250', '75 por mês, 12 vezes. Cancelar hoje já poupa o próximo ano.')),
    ('lv_ec_transporte', V('A desvalorização é um custo do carro, mesmo sem boleto.', True, 'Ela aparece quando se vende: é o que faltou em relação ao preço pago.')),
    ('lv_ec_usado', M('Quais são sinais de anúncio falso?', 'Preço muito abaixo dos outros|Pressa para receber|Fotos feitas na hora, com o produto ligado|Pedido para pagar fora do site', [0, 1, 3], 'Foto feita na hora, a seu pedido, é um bom sinal.')),
    ('lv_ec_luz', P('Ligue o aparelho à forma de gastar.', 'Chuveiro elétrico=Muita potência, pouco tempo|Geladeira=Potência média, o dia inteiro|Lâmpada de LED=Pouca potência', 'Consumo é potência vezes tempo. Os dois importam.')),
    ('lv_ec_assinaturas', W('Monte a regra do teste grátis.', 'Assinou o teste?|Crie na hora|um lembrete|para decidir.', 'Dois dias antes do fim é uma boa folga.')),
    ('lv_ec_internet', C('Um plano barato por três meses pode ficar caro depois. Por isso, pergunte o preço ___ da promoção.', 'depois|antes|dentro|por causa', 'É esse valor que você vai pagar na maior parte do tempo.')),
    ('lv_ec_transporte', E('O carro de Olga custa 1.000 por mês. Os mesmos trajetos sem ele custam 450. Quanto sobra em um ano?', '6.600|550|5.400|12.000', '550 por mês, 12 vezes. Falta pesar o tempo e o conforto.')),
    ('lv_ec_usado', O('Coloque a revisão das contas da casa em ordem de esforço, do menor ao maior.', 'Cancelar uma assinatura parada|Ligar para a operadora|Mudar o hábito do banho|Trocar o jeito de ir ao trabalho', 'Comece pelo fácil: o dinheiro que sobra anima para o próximo passo.')))

# ============================================================ Direitos
K.trilha('uv_direitos', 'economizar', 'Seus direitos na compra', '🧾', 'escudo', '#4DA3FF',
         'Troca, arrependimento, garantia, cobrança errada e como reclamar.')

K.licao('lv_dr_troca', 'Troca e arrependimento', '↩️', 'balanca', 'iniciante', 'cdc procon_rs',
        'A blusa não serviu, e a loja disse não. Lara jurava que a troca era lei. Depende de onde ela comprou.',
        'Muita gente mistura duas coisas: **desistir** da compra e **trocar** o produto.\n\n'
        '**Comprou à distância** (internet, telefone, em casa): a lei dá **7 dias**, contados do recebimento, para desistir **sem explicar o motivo**. Devolvem tudo, inclusive o frete.\n\n'
        '**Comprou na loja física:** se não há defeito, a loja **não é obrigada** a trocar por tamanho, cor ou gosto. Muitas trocam por gentileza, e aí valem as regras delas.\n\n'
        '**Prometeu, cumpriu:** se a loja anunciou "trocamos em 30 dias", isso vira obrigação.\n\n'
        '**Antes de pagar:** pergunte a regra de troca e guarde a nota e a etiqueta.\n\n'
        '**Em uma frase:** na internet dá para se arrepender, e na loja física é bom perguntar antes.',
        E('Lara comprou uma blusa pela internet e se arrependeu no terceiro dia. O que ela pode fazer?', 'Desistir e receber tudo de volta|Nada, já abriu a caixa|Só trocar por outra cor|Pagar uma multa', 'São 7 dias a partir do recebimento, sem precisar explicar.'),
        V('A loja física é obrigada por lei a trocar um presente que não serviu.', False, 'Sem defeito, a troca é uma gentileza da loja. Pergunte a regra antes de comprar.'),
        E('O cartaz diz "trocas em até 30 dias". No dia 20 a loja se recusa. Quem está certo?', 'O cliente, porque o anúncio obriga a loja|A loja, porque cartaz não vale|Ninguém|O fabricante', 'O que é anunciado passa a fazer parte do contrato.'),
        P('Ligue a situação ao direito.', 'Comprei pela internet e me arrependi=Posso desistir no prazo|Comprei na loja e não gostei da cor=Depende da regra da loja|A loja prometeu troca=Ela precisa cumprir', 'O lugar da compra muda tudo.'),
        W('Monte a pergunta para fazer no caixa.', 'Se não servir,|vocês trocam,|e em quanto|tempo?', 'Peça para anotarem a resposta na nota.'),
        C('Quem compra pela internet e se arrepende tem ___ para desistir.', 'sete dias|poucas horas|dois meses|um ano inteiro', 'Ele conta a partir do dia em que o produto chega.'),
        M('O que ajuda na hora de trocar?', 'Nota ou comprovante|Etiqueta no produto|Usar bastante antes|Embalagem guardada', [0, 1, 3], 'Produto usado pode perder a troca por gentileza.'),
        O('Coloque a desistência de uma compra pela internet em ordem.', 'Avisar a loja por escrito dentro do prazo|Guardar o protocolo|Devolver o produto como combinado|Conferir se o dinheiro voltou', 'O aviso por escrito prova que você pediu a tempo.'))

K.licao('lv_dr_garantia', 'Garantia: quem conserta e em quanto tempo', '🛠️', 'escudo', 'iniciante', 'cdc procon_pr',
        'O liquidificador parou no segundo mês. A caixa dizia "sem garantia". A lei diz outra coisa.',
        'Existe uma garantia que ninguém precisa escrever: a **da lei**.\n\n'
        '**Garantia legal:** 30 dias para o que se consome logo, como alimentos, e **90 dias** para o que dura, como eletrodomésticos. Vale mesmo que a caixa não diga nada.\n\n'
        '**Defeito escondido:** se só aparece depois, o prazo começa quando ele aparece.\n\n'
        '**Garantia do fabricante:** é um extra por escrito, que **se soma** à da lei.\n\n'
        '**O conserto:** a empresa tem até **30 dias**. Passou disso? Você escolhe: outro produto, o dinheiro de volta ou um desconto.\n\n'
        '**Guarde:** nota, termo de garantia e o papel da assistência com a **data de entrada**.\n\n'
        '**Em uma frase:** defeito é problema de quem vendeu, desde que você avise no prazo.',
        E('A geladeira nova parou no segundo mês. A caixa não fala de garantia. E agora?', 'Vale a garantia da lei|Não há nada a fazer|É preciso comprar outra|Só o vizinho conserta', 'A garantia legal existe mesmo sem estar escrita.'),
        V('A garantia do fabricante substitui a garantia da lei.', False, 'Ela é um extra. As duas se somam.'),
        E('A assistência ficou com o aparelho por 40 dias, sem consertar. O que o cliente pode pedir?', 'Outro produto ou o dinheiro de volta|Só um novo prazo|Um pedido de desculpas|Nada', 'Passado o prazo do conserto, a escolha é do cliente.'),
        W('Monte a dica da assistência.', 'Ao deixar o produto,|peça um papel|com a data|de entrada.', 'Sem data, não dá para provar que o prazo venceu.'),
        P('Ligue cada garantia à sua origem.', 'Garantia legal=Vem da lei|Garantia do fabricante=Vem de um termo escrito|Garantia estendida=É um seguro pago à parte', 'A última é opcional: veja o preço e o que ela cobre.'),
        C('Se o defeito estava escondido, o prazo começa quando ele ___.', 'aparece|é comprado|é esquecido|sai da fábrica', 'Assim o cliente não perde o direito por algo que não podia ver.'),
        M('O que guardar para usar a garantia?', 'A nota de compra|O termo do fabricante|A caixa de som do vizinho|O protocolo da assistência', [0, 1, 3], 'Tire fotos: papel térmico apaga com o tempo.'),
        O('Coloque o caminho do conserto em ordem.', 'Avisar a loja ou o fabricante|Entregar o produto e pegar o recibo|Contar o prazo do conserto|Pedir a troca ou o dinheiro, se vencer', 'Cada passo por escrito deixa o próximo mais fácil.'))

K.licao('lv_dr_cobranca', 'Cobrança errada', '🚫', 'lupa', 'iniciante', 'cdc',
        'Na fatura, 39,90 de um "clube de vantagens". Igor nunca entrou em clube nenhum.',
        'Erros e truques na cobrança existem. A lei protege, mas **quem percebe é você**.\n\n'
        '**Cobraram a mais e você pagou?** Você pode pedir de volta **em dobro** o que passou, a não ser que a empresa prove um engano justificável.\n\n'
        '**Venda casada:** obrigar a levar uma coisa para conseguir outra é **proibido**. Exemplo: "o empréstimo só sai com este seguro".\n\n'
        '**Mandaram sem pedir?** Produto que ninguém solicitou é tratado como **amostra grátis**.\n\n'
        '**Preço anunciado vale:** se o cartaz mostra um preço, você pode exigir que seja cumprido.\n\n'
        '**O hábito:** confira a fatura todo mês e reclame logo, por escrito.\n\n'
        '**Em uma frase:** leia a conta antes de pagar e guarde a prova de tudo o que contestar.',
        E('"O empréstimo só é aprovado se você levar o seguro." Como se chama isso?', 'Venda casada, que é proibida|Desconto|Garantia|Fidelidade', 'Ninguém pode obrigar você a comprar uma coisa para ter outra.'),
        E('Igor foi cobrado e pagou 50 a mais, sem justificativa da empresa. Quanto ele pode pedir de volta?', '100|50|25|500', 'A lei fala em devolver em dobro o que foi pago em excesso.'),
        V('Se chegou um produto que você não pediu, você é obrigado a pagar.', False, 'A lei trata como amostra grátis. Não há dívida.'),
        P('Ligue o caso ao nome.', 'Só vendo se levar os dois=Venda casada|Chegou sem eu pedir=Amostra grátis|O cartaz diz um preço e o caixa outro=Oferta não cumprida', 'Saber o nome ajuda na hora de reclamar.'),
        W('Monte o hábito que protege.', 'Confira a fatura|todo mês|e conteste logo|o que não reconhece.', 'Quanto mais tempo passa, mais difícil fica provar.'),
        C('A prateleira diz 10, e o caixa cobra 14. Você pode exigir o preço ___.', 'anunciado|do caixa|do mês que vem|da concorrência', 'O que foi anunciado obriga quem vende.'),
        M('O que guardar ao contestar uma cobrança?', 'A fatura com o erro|O número do protocolo|A roupa do atendente|A data da reclamação', [0, 1, 3], 'Com isso em mãos, a segunda conversa é bem mais curta.'),
        O('Coloque a contestação em ordem.', 'Achar a cobrança estranha|Falar com a empresa e anotar o protocolo|Conferir a próxima fatura|Procurar um órgão de defesa, se continuar', 'A maioria dos casos termina no segundo passo.'))

K.licao('lv_dr_reclamar', 'Como reclamar e ser ouvido', '📣', 'livro', 'iniciante', 'emp_consumidor cdc',
        'Gritar no telefone deu a Teca uma dor de garganta. Três linhas por escrito deram o dinheiro de volta.',
        'Reclamar bem é contar uma história curta, com **provas** e um **pedido claro**.\n\n'
        '**O texto:** o que comprei, quando, o que deu errado, o que eu quero e até que dia.\n\n'
        '**Primeiro, a empresa:** use um canal que deixe registro. Anote o protocolo, a data e o nome de quem atendeu.\n\n'
        '**Não resolveu?** O **consumidor.gov.br** é um serviço público em que a empresa responde a você. O **Procon** orienta e tenta um acordo.\n\n'
        '**Último passo:** o Juizado Especial cuida de causas menores, com um caminho mais simples.\n\n'
        '**O que atrapalha:** ofender, exagerar e perder o prazo.\n\n'
        '**Em uma frase:** diga o que quer, prove o que houve e suba um degrau por vez.',
        E('Qual reclamação tem mais chance de funcionar?', 'Comprei dia 3, veio quebrado, quero outro até dia 15|Vocês são horríveis|Nunca mais compro|Quero falar com o dono já', 'Data, problema, pedido e prazo: está tudo ali.'),
        O('Coloque os degraus da reclamação em ordem.', 'Falar com a empresa|Usar a plataforma pública|Procurar o Procon|Ir ao Juizado Especial', 'Muitos casos acabam antes do último degrau.'),
        V('Uma ligação sem protocolo serve tão bem quanto uma mensagem escrita.', False, 'Sem registro, fica a sua palavra contra a deles.'),
        W('Monte uma boa reclamação.', 'Conte o fato,|mostre a prova|e diga|o que você quer.', 'Um pedido claro facilita o sim.'),
        P('Ligue cada lugar ao que ele faz.', 'Atendimento da empresa=Primeira tentativa|Órgão de defesa do consumidor=Orienta e busca acordo|Juizado Especial=Decide causas menores', 'Cada degrau pede as provas do anterior.'),
        C('Toda reclamação deve ter um pedido e um ___.', 'prazo|xingamento|segredo|presente', 'Com data marcada, você sabe quando subir o próximo degrau.'),
        M('O que levar ao órgão de defesa do consumidor?', 'Nota ou comprovante|Conversas com a empresa|Boatos da internet|Número do protocolo', [0, 1, 3], 'Organize por data: quem lê entende em um minuto.'),
        E('Teca só quer o dinheiro de volta, mas escreveu duas páginas de queixas. O que melhorar?', 'Pôr o pedido logo no começo|Escrever quatro páginas|Usar letras maiúsculas|Não mandar nada', 'Quem atende lê dezenas por dia. O pedido precisa aparecer.'))

K.desafio(
    ('lv_dr_troca', E('Um tênis comprado pela internet chegou na segunda. Até quando dá para desistir?', 'Até a segunda seguinte|Até o fim do dia|Até o Natal|Nunca', 'São 7 dias contados do recebimento.')),
    ('lv_dr_garantia', E('Manchete inventada: "Loja diz que caixa sem termo não tem garantia". O que a lei diz?', 'Que a garantia legal vale mesmo assim|Que a loja tem razão|Que só vale com seguro|Que o cliente paga metade', 'Ela não depende de papel.')),
    ('lv_dr_cobranca', E('Para liberar o cartão, a atendente exige um título de sorteio. O que responder?', 'Isso é venda casada, quero só o cartão|Tudo bem, assino|Quero dois títulos|Vou pensar', 'Condicionar uma coisa à outra é proibido.')),
    ('lv_dr_reclamar', W('Monte o jeito de subir de degrau.', 'Se o prazo vencer|sem resposta,|leve as provas|ao próximo passo.', 'Cada tentativa registrada fortalece a seguinte.')),
    ('lv_dr_troca', V('Presente comprado em loja física e sem defeito: a troca depende da regra da loja.', True, 'Por isso vale perguntar e guardar a etiqueta.')),
    ('lv_dr_garantia', C('Se o conserto passar do prazo da lei, quem escolhe a solução é o ___.', 'cliente|vendedor|fabricante|correio', 'Outro produto, dinheiro de volta ou desconto no preço.')),
    ('lv_dr_cobranca', P('Ligue a frase à resposta certa.', '"Só com o seguro"=Não aceito venda casada|"O preço do cartaz está velho"=Quero o preço anunciado|"Você recebeu, tem de pagar"=Eu não pedi esse produto', 'Falar com calma e com o nome certo resolve muita coisa.')),
    ('lv_dr_reclamar', M('Quais provas ajudam em qualquer reclamação?', 'Fotos do problema|Mensagens trocadas|A opinião de um estranho|Comprovante de pagamento', [0, 1, 3], 'Guarde tudo em uma pasta do celular com o nome da loja.')),
    ('lv_dr_garantia', E('Por que pedir a data de entrada na assistência?', 'Para contar o prazo do conserto|Para ganhar brinde|Para escolher a cor|Para pagar menos imposto', 'Sem ela, a empresa pode dizer que o prazo mal começou.')),
    ('lv_dr_reclamar', O('Coloque as partes de uma boa mensagem em ordem.', 'O que comprei e quando|O que deu errado|O que eu quero|Até que dia espero a resposta', 'Quatro linhas bastam para a maioria dos casos.')))

UNIDADES, AULAS, LICOES, NIVEIS = K.unidades, K.aulas, K.licoes, K.niveis
