"""Aprender · GESTÃO DE RISCO e PSICOLOGIA, trilhas novas — SÓ DADOS.

Mesmo desenho da área Economia: cartão de abertura, 8 perguntas por lição em formatos variados e um Desafio de 10 no fim de cada trilha.
Exemplos hipotéticos, nenhum ativo real, nada recomenda compra ou venda e nada promete ganho.
Fontes conferidas em 2026-12-30: Caderno CVM 15 (day trade), CVM Comportamental volume 1 e página do Ministério da Saúde lidos por inteiro; as da B3, por pesquisa na web.
O telefone de apoio emocional é o de cada país: nos outros idiomas, a tradução traz o de lá (app/assets/idiomas/licoes)."""
from __future__ import annotations

from aprender_formatos import C, E, G, M, O, P, T, V, W

V_ = "2026-12-30"
FONTES_NOVAS = {
    "ms_cvv": ("Ministério da Saúde — CVV 188", "https://www.gov.br/saude/pt-br/assuntos/saude-de-a-a-z/s/suicidio-prevencao"),
}

UNIDADES: list[dict] = []
AULAS: list[dict] = []
LICOES: list[dict] = []
NIVEIS: dict[str, str] = {}


def _u(uid, area, titulo, icone, svg, cor, descricao):
    UNIDADES.append(dict(id=uid, area=area, titulo=titulo, icone=icone, icone_svg=svg, cor=cor, descricao=descricao, licoes=[]))


def _por(lid, nivel, exercicios, **campos):
    LICOES.append(dict(id=lid, unidade=UNIDADES[-1]["id"], exercicios=exercicios, **campos))
    UNIDADES[-1]["licoes"].append(lid)
    NIVEIS[lid] = nivel


def _l(lid, titulo, icone, svg, nivel, fontes, cartao, texto, *exercicios):
    """Uma lição na última trilha aberta: cartão, aula curta e 8 perguntas."""
    AULAS.append(dict(id="a" + lid[1:], titulo=titulo, min=3, assunto="risco", dificuldade=nivel, relacionadas=[], fontes=fontes.split(), iniciante=texto))
    _por(lid, nivel, [dict(e, fonte=fontes.split(), validado=V_) for e in exercicios], titulo=titulo, icone=icone, icone_svg=svg, aula="a" + lid[1:], cartao=cartao)


def _desafio(uid, *perguntas):
    """O fim da trilha: 10 perguntas misturadas, cada uma com as fontes da lição de onde ela sai."""
    aulas = {a["id"]: a["fontes"] for a in AULAS}
    u = UNIDADES[-1]
    assert u["id"] == uid
    _por("l_desafio_" + uid, "avancado", [dict(e, fonte=list(aulas["a" + lid[1:]]), validado=V_) for lid, e in perguntas], titulo="Desafio: " + u["titulo"],
         icone="🏆", icone_svg="estrela", aula=None, desafio=True, cartao="Hora de misturar tudo o que você viu nesta trilha. São 10 perguntas, com casos e manchetes inventados.")


_u('ur_capital', 'risco', 'Protegendo o capital', '🛡️', 'escudo', '#35B45F',
   'A conta da perda, limites, alavancagem e expectativa: o que mantém você no jogo.')

_l('lr_perda', 'A matemática da perda', '📉', 'grafico', 'iniciante', 'b3_risco cvm_daytrade',
   'Beto perdeu metade do dinheiro e pensou: "agora é só ganhar 50% e volto ao zero". Será que volta?',
   'Perder e recuperar **não são a mesma conta**. Depois de uma perda, sobra menos dinheiro para trabalhar, e o ganho precisa ser maior que a queda.\n\n'
   '**Exemplo:** de 1.000, uma queda de 50% deixa 500. Para voltar a 1.000, os 500 precisam **dobrar**: um ganho de 100%.\n\n'
   '**Quanto menor a perda, mais fácil a volta:** quem perde 10% precisa de cerca de 11%. Quem perde 20% precisa de 25%.\n\n'
   '**Na prática:** o primeiro trabalho de quem opera é não deixar uma perda pequena virar grande.\n\n'
   '**Em uma frase:** perdas grandes cobram um preço maior do que parecem, então corte cedo.',
   E('De 1.000, uma perda de 50% deixa 500. Que ganho leva de volta a 1.000?', '25%|50%|100%|200%', 2, 'Os 500 precisam dobrar. Dobrar é ganhar 100%.'),
   V('Cair 20% e depois subir 20% deixa o dinheiro igual ao começo.', False, '100 cai para 80. Subir 20% sobre 80 dá 96, ainda abaixo de 100.'),
   P('Ligue a perda ao ganho necessário para empatar.', 'Perda de 10%=Cerca de 11%|Perda de 20%=25%|Perda de 50%=100%', 'A distância cresce rápido. Por isso a perda grande é tão difícil de recuperar.'),
   W('Monte a frase sobre recuperar uma perda.', 'Quanto maior a perda,|maior ainda|o ganho necessário|para voltar.', 'O ganho é calculado sobre o que sobrou, que é menos do que havia antes.'),
   T('Este é o dinheiro de uma conta ao longo do mês. Toque no ponto mais DIFÍCIL de recuperar.', G([100, 96, 90, 72, 60, 64, 70], 'Saldo da conta (exemplo).', [(1, 96, 'acima'), (4, 60, 'abaixo'), (6, 70, 'esq')]), 1, 'Em B a conta caiu 40%. Dali, voltar ao começo exige ganhar cerca de 67%.'),
   E('Por que cortar uma perda cedo ajuda?', 'Porque a volta exige um ganho menor|Porque a corretora premia|Porque o preço sempre volta|Porque evita o imposto', 0, 'Uma perda de 5% se recupera com pouco mais de 5%. Uma de 50% pede 100%.'),
   C('Depois de perder, sobra menos dinheiro. Por isso o ganho para empatar precisa ser ___.', 'menor que a perda|igual à perda|mais lento que a perda|maior que a perda', 3, 'A mesma porcentagem sobre um valor menor rende menos dinheiro.'),
   O('Coloque as contas da mais fácil para a mais difícil de recuperar.', 'Perdeu 3%|Perdeu 15%|Perdeu 40%|Perdeu 80%', 'Quem perde 80% precisa multiplicar o que sobrou por cinco.'))

_l('lr_limites', 'Limites do dia e do mês', '🚦', 'alvo', 'iniciante', 'b3_risco cvm_daytrade',
   'O semáforo não discute com o motorista: fechou, parou. O limite de perda funciona do mesmo jeito.',
   'O stop protege **uma operação**. O limite protege **o dia** e **o mês**, quando várias operações dão errado em sequência.\n\n'
   '**Limite do dia:** o valor que, se for perdido, encerra o pregão para você. A tela é fechada, sem exceção.\n\n'
   '**Limite do mês:** se for atingido, é hora de parar e rever o método, e não de arriscar mais.\n\n'
   '**Exemplo (hipotético):** risco de 1% por operação, limite de 3% no dia e de 6% no mês.\n\n'
   '**Em uma frase:** decida quanto pode perder antes de começar, porque depois a emoção decide por você.',
   P('Ligue cada proteção ao que ela segura.', 'Stop loss=Uma operação|Limite do dia=Uma sequência ruim no pregão|Limite do mês=Uma fase ruim do método', 'Cada camada cuida de um tamanho de problema.'),
   E('Risco de 1% por operação e limite de 3% no dia. Quantas perdas cheias encerram o dia?', 'Uma|Três|Seis|Dez', 1, 'Três perdas de 1% somam 3%, o limite combinado.'),
   V('Atingir o limite do dia é sinal de que falta só mais uma operação para recuperar.', False, 'Essa é a voz da revanche. O limite existe para encerrar o dia nessa hora.'),
   W('Monte a regra do limite.', 'Um bom limite|se define antes|e se respeita|na hora.', 'Mudar o limite durante o pregão é o mesmo que não ter limite.'),
   T('O limite do dia é uma perda de 3%. Toque onde o pregão acaba para esta pessoa.', G([0, -0.8, 0.4, -0.6, -1.6, -2.2, -3, -2.6], 'Resultado do dia, em % (exemplo).', [(1, -0.8, 'abaixo'), (4, -1.6, 'esq'), (6, -3, 'abaixo')]), 2, 'Em C a perda chega a 3%. O que o preço fizer depois já não importa.'),
   E('Rita atingiu o limite do mês no dia 12. Qual é a atitude mais prudente?', 'Aumentar o risco para recuperar até o dia 30|Apagar o limite|Trocar de corretora|Parar, rever o diário e treinar no simulador', 3, 'Uma fase ruim pede revisão. Mais risco em cima dela costuma piorar o resultado.'),
   C('Quando o limite do dia é atingido, a decisão já foi tomada ___.', 'bem antes|pelo mercado|pelo vizinho|na raiva', 0, 'Ela foi tomada com calma, quando nenhum dinheiro estava em jogo.'),
   M('O que combina com um bom limite de perda?', 'Ser definido antes|Estar escrito|Mudar conforme a vontade|Caber no seu bolso', [0, 1, 3], 'Um limite que muda na hora da emoção não limita nada.'))

_l('lr_correlacao', 'Muitas operações, um risco só', '🧺', 'moeda', 'intermediario', 'b3_diversificacao b3_fatores_risco',
   'Cinco guarda-chuvas abertos parecem muita proteção. Mas, se o vento virar, viram os cinco juntos.',
   'Ter várias operações abertas **não é** o mesmo que dividir o risco. Se todas dependem da mesma coisa, elas caem juntas.\n\n'
   '**Correlação:** mostra o quanto dois ativos costumam andar na mesma direção. Alta: sobem e caem juntos. Baixa: cada um segue o seu caminho.\n\n'
   '**Exemplo:** comprar ações de três bancos é quase fazer a mesma aposta três vezes. Uma notícia ruim para o setor atinge as três.\n\n'
   '**Na prática:** some o risco das operações parecidas e trate o conjunto como uma só.\n\n'
   '**Em uma frase:** o que importa não é quantas operações você tem, mas quantos riscos diferentes.',
   E('Caio comprou ações de três bancos e disse que diversificou. Qual é o ponto fraco?', 'Bancos não têm ações|Três é número ímpar|As três dependem do mesmo setor|Ele deveria comprar dez bancos', 2, 'Uma notícia ruim para os bancos derruba as três ao mesmo tempo.'),
   C('Quando dois ativos costumam subir e cair juntos, a ___ entre eles é alta.', 'liquidez|correlação|idade|comissão', 1, 'Ela mede o quanto os movimentos se parecem, e não quanto cada um rende.'),
   V('Quatro operações parecidas, com 1% de risco cada, podem se comportar como uma de 4%.', True, 'Se todas caírem pelo mesmo motivo, os quatro stops são acionados juntos.'),
   W('Monte a frase sobre risco repetido.', 'Muitas operações|iguais|são um risco|só, repetido.', 'Antes de abrir mais uma, pergunte se ela depende do mesmo motivo das outras.'),
   P('Ligue cada dupla ao tipo de relação mais provável.', 'Duas empresas de petróleo=Costumam andar juntas|Uma padaria e um satélite=Quase sem relação|Guarda-chuva e protetor solar=Um sobe quando o outro cai', 'A terceira dupla é o caso raro em que um lado compensa o outro.'),
   E('Qual conjunto espalha melhor o risco?', 'Empresas de setores diferentes|Cinco bancos|Quatro mineradoras|A mesma ação comprada em cinco dias', 0, 'Setores diferentes dependem de motivos diferentes. Nenhum conjunto elimina o risco.'),
   O('Coloque em ordem a checagem antes de abrir mais uma operação.', 'Listar o que já está aberto|Ver o que depende do mesmo motivo|Somar o risco do grupo|Decidir se cabe mais uma', 'Se a soma passar do limite, a nova operação fica para depois.'),
   E('Numa crise forte, quase tudo cai junto. O que isso ensina?', 'Que diversificar é inútil|Que só existe um ativo|Que a correlação é sempre zero|Que diversificar reduz, mas não elimina o risco', 3, 'Em pânico, muita gente vende tudo. Por isso limite e reserva continuam importantes.'))

_l('lr_alavancagem', 'Alavancagem: força dos dois lados', '🏗️', 'alvo', 'intermediario', 'cvm_daytrade',
   'Com uma alavanca, uma criança levanta uma pedra enorme. Se a alavanca escapa, a pedra cai com a mesma força.',
   '**Alavancagem** é operar um valor **maior** do que o dinheiro que você tem na conta. A corretora pede só uma parte como garantia, a **margem**.\n\n'
   '**Exemplo:** com 1.000 na conta e alavancagem de 5 vezes, a posição é de 5.000. Se o preço cai 10%, a perda é de 500: **metade** do dinheiro.\n\n'
   '**O risco escondido:** a perda também é multiplicada, pode acontecer em minutos e pode até passar do valor que estava na conta.\n\n'
   '**Em uma frase:** a alavancagem aumenta o tamanho do resultado, nunca a chance de acertar.',
   E('O que é alavancagem?', 'Um desconto da corretora|Operar um valor maior que o dinheiro na conta|Um tipo de candle|Uma ordem sem risco', 1, 'A garantia é só uma parte do valor. O resultado vale para a posição inteira.'),
   E('Conta de 1.000 com alavancagem de 5 vezes. O preço cai 10%. Quanto se perde?', '50|100|500|1.000', 2, 'A posição é de 5.000. Dez por cento dela são 500, metade da conta.'),
   V('A alavancagem aumenta a chance de o preço ir para o lado que você quer.', False, 'Ela muda o tamanho do ganho e da perda. O mercado não sabe quanto você alavancou.'),
   P('Conta de 1.000 e queda de 5%. Ligue a alavancagem à perda.', 'Sem alavancagem=50|3 vezes=150|10 vezes=500', 'A queda é a mesma. O que muda é o tamanho da posição.'),
   W('Monte o alerta da alavancagem.', 'Ela multiplica|o ganho|e também|a perda.', 'Quem olha só para a primeira parte da frase costuma descobrir a segunda do pior jeito.'),
   C('A parte do dinheiro que fica como garantia de uma operação alavancada se chama ___.', 'margem|gorjeta|surpresa|herança', 0, 'Se a perda come a garantia, a corretora pode pedir mais dinheiro ou encerrar a posição.'),
   E('Para quem está começando, qual é o uso mais prudente da alavancagem?', 'O máximo permitido|Só em dias de notícia|Com dinheiro emprestado|Nenhum, até ter método e limite testados', 3, 'Errar faz parte do aprendizado. Alavancado, cada erro custa várias vezes mais.'),
   O('Coloque as situações da menor para a maior exposição, com 1.000 na conta.', 'Comprar 500 em ações|Comprar 1.000 em ações|Posição de 3.000 com margem|Posição de 10.000 com margem', 'Exposição é o valor que balança com o preço, e não o dinheiro depositado.'))

_l('lr_expectativa', 'Expectativa: a conta do método', '🎲', 'percent', 'avancado', 'b3_risco cvm_daytrade',
   'Ivo acerta 7 em cada 10 e perde dinheiro. Lia acerta 4 em cada 10 e ganha. Como pode?',
   'A **expectativa** junta duas coisas: **com que frequência** se acerta e **quanto** se ganha ou perde em cada operação.\n\n'
   '**A conta:** (acertos × ganho médio) − (erros × perda média). Se der positivo ao longo de muitas operações, o método ganhou mais do que perdeu.\n\n'
   '**Lia:** 4 acertos de 30 dão 120. 6 erros de 10 dão 60. Sobram 60. **Ivo:** 7 acertos de 10 dão 70. 3 erros de 40 dão 120. Faltam 50.\n\n'
   '**Cuidado:** o passado não garante o futuro, poucos casos enganam e os custos entram na conta.\n\n'
   '**Em uma frase:** acertar muito não basta, importa quanto se ganha quando acerta e quanto se perde quando erra.',
   E('Em 10 operações: 5 ganhos de 20 e 5 perdas de 10. Qual foi o resultado?', 'Perda de 50|Zero|Ganho de 10|Ganho de 50', 3, '5 × 20 são 100. 5 × 10 são 50. Sobram 50, antes dos custos.'),
   V('Dá para acertar menos da metade das vezes e ainda ter resultado positivo.', True, 'Basta que os ganhos sejam bem maiores que as perdas, como no caso da Lia.'),
   E('Ivo acerta 7 em 10 e perde dinheiro. O que ele precisa olhar?', 'O tamanho das perdas|A cor da tela|O horário do almoço|O número de seguidores', 0, 'As poucas perdas são grandes demais e engolem os muitos ganhos pequenos.'),
   W('Monte a ideia da expectativa.', 'Olhe a taxa de acerto|junto com|o tamanho do ganho|e da perda.', 'Um número sem o outro conta só metade da história.'),
   P('Ligue cada trader ao resultado de 10 operações.', '8 ganhos de 5 e 2 perdas de 30=Perdeu 20|3 ganhos de 40 e 7 perdas de 10=Ganhou 50|5 ganhos de 10 e 5 perdas de 10=Ficou no zero a zero', 'Quem acertou mais vezes foi quem perdeu. O tamanho decidiu.'),
   C('Três operações boas não provam nada. É preciso olhar ___ operações.', 'as melhores|as de hoje|muitas|as dos outros', 2, 'Poucos casos podem ser sorte. O conjunto mostra se o método se sustenta.'),
   E('O método ganha 2 por operação, em média, e o custo de cada uma é 3. O que acontece?', 'Ganha dinheiro devagar|Perde dinheiro a cada operação|Empata|O custo não conta', 1, 'Um resultado bom no papel pode sumir depois das taxas. Quanto mais operar, pior.'),
   O('Coloque a avaliação de um método em ordem.', 'Definir regras claras|Registrar muitas operações|Somar ganhos, perdas e custos|Decidir se continua, ajusta ou para', 'Sem registro, sobra só a memória, que costuma guardar os melhores dias.'))

_desafio('ur_capital',
   ('lr_perda', E('Manchete inventada: "Fundo cai 50% em um ano e sobe 50% no outro". Quem ficou os dois anos está...', 'No zero a zero|Ainda com 25% de perda|Com 50% de lucro|Com o dobro', 1, '100 vira 50, e 50 mais metade dá 75. Faltam 25.')),
   ('lr_limites', P('Ligue cada situação à proteção que falta.', 'Perdeu tudo numa só operação=Stop|Perdeu dez vezes no mesmo dia=Limite do dia|Perdeu um pouco todos os dias=Limite do mês', 'As três camadas trabalham juntas. Tirar uma abre um buraco.')),
   ('lr_correlacao', V('Dez ações do mesmo setor protegem tanto quanto dez de setores diferentes.', False, 'As do mesmo setor sofrem com as mesmas notícias. O número engana.')),
   ('lr_alavancagem', E('Com alavancagem de 10 vezes, que queda do preço apaga todo o dinheiro da conta?', '1%|5%|10%|100%', 2, 'Dez por cento multiplicado por dez são cem por cento da conta.')),
   ('lr_expectativa', W('Monte a frase sobre taxa de acerto.', 'Acertar muitas vezes|não salva quem|perde demais|quando erra.', 'É o caso do Ivo: sete acertos pequenos e três perdas grandes.')),
   ('lr_limites', O('Um dia ruim: coloque a reação prudente em ordem.', 'O limite do dia é atingido|A tela é fechada|O diário é preenchido|A revisão fica para o dia seguinte', 'Revisar com a cabeça fria mostra mais do que tentar entender tudo na raiva.')),
   ('lr_alavancagem', M('O que aumenta o estrago de uma operação errada?', 'Alavancagem alta|Falta de stop|Várias operações iguais|Diário em dia', [0, 1, 2], 'Os três primeiros fazem a perda crescer. O diário ajuda a enxergar o problema.')),
   ('lr_expectativa', C('Quem avalia o método por uma semana boa pode estar vendo só ___.', 'custos|regras|prazos|sorte', 3, 'Uma semana tem poucos casos. O conjunto maior conta a história de verdade.')),
   ('lr_correlacao', E('Nina tem 3 operações abertas, todas em empresas que exportam. O dólar despenca. O que tende a acontecer?', 'As três sofrem juntas|Só uma sofre|As três sobem|Nada, são empresas diferentes', 0, 'O nome muda, mas o motivo é o mesmo. É um risco só, repetido três vezes.')),
   ('lr_perda', E('Qual destas contas tem o caminho de volta mais curto?', 'A que perdeu 60%|A que perdeu 8%|A que perdeu 35%|A que perdeu 50%', 1, 'Uma perda de 8% pede perto de 9% de ganho. A de 60% pede 150%.')))

_u('up_mente', 'psicologia', 'Armadilhas da mente', '🧠', 'alvo', '#8A5CD6',
   'Confirmação, ancoragem, excesso de confiança e a rotina que protege quem opera.')

_l('lp_confirmacao', 'Só vejo o que quero ver', '🔍', 'grafico', 'iniciante', 'cvm_vieses cvm_daytrade',
   'Gil comprou a ação e agora só lê notícia boa sobre ela. As ruins, ele diz que são exagero. Reconhece?',
   '**Viés de confirmação** é a tendência de procurar e acreditar no que **confirma** o que já pensamos, e de descartar o resto.\n\n'
   '**Por que engana:** a pessoa sente que pesquisou muito, mas só olhou um lado. Fica cega para o que está mudando no ativo.\n\n'
   '**O antídoto:** antes de comprar, escreva um motivo para **não** comprar. E defina o que faria você mudar de ideia.\n\n'
   '**Em uma frase:** procure primeiro a prova de que você está errado, porque a outra você acha sozinho.',
   E('O que é o viés de confirmação?', 'Conferir a ordem antes de enviar|Dar mais valor ao que concorda com a gente|Confirmar o e-mail da corretora|Mudar de ideia toda hora', 1, 'O cérebro gosta de ter razão. Por isso ele separa as notícias que agradam.'),
   W('Monte a pergunta que quebra o viés.', 'O que precisaria|acontecer|para eu perceber|que errei?', 'Se não existe resposta, a opinião virou torcida.'),
   V('Quem lê vinte notícias a favor de uma ação pesquisou bem.', False, 'Quantidade não basta. Faltou ler o que diz o contrário e entender os riscos.'),
   P('Ligue cada atitude ao seu efeito.', 'Entrar só em grupos que concordam=Alimenta o viés|Ler quem pensa diferente=Enfraquece o viés|Escrever quando sair da operação=Tira a decisão do calor da hora', 'Um limite escrito antes não depende de como a pessoa se sente depois.'),
   E('Gil acha que o preço vai subir. Qual busca ajuda mais?', '"Por que esta ação vai subir"|"Ganhos incríveis com esta ação"|"Quem já ficou rico com ela"|"Principais riscos desta ação"', 3, 'As três primeiras só trazem o que ele já quer ouvir.'),
   C('Antes de comprar, anote também um motivo para ___ comprar.', 'depressa|sempre|não|muito', 2, 'Escrever o outro lado obriga a olhar para ele pelo menos uma vez.'),
   T('Compra perto de 8, com o plano: "se cair abaixo de 7, eu errei". Toque no primeiro ponto em que o plano manda SAIR.', G([6, 7, 8, 7.4, 6.6, 5.4, 4.2, 3], 'Preço depois da compra (exemplo).', [(2, 8, 'acima'), (4, 6.6, 'dir'), (7, 3, 'esq')]), 1, 'Em B o preço já está abaixo de 7. Quem procura desculpas só sai lá no ponto C.'),
   O('Coloque a decisão sem viés em ordem.', 'Escrever o motivo da compra|Procurar motivos contra|Definir quando desistir|Só então decidir', 'A parte que mais protege é a segunda, e é a que mais gente pula.'))

_l('lp_ancoragem', 'O preço que gruda na cabeça', '⚓', 'alvo', 'iniciante', 'cvm_vieses cvm_daytrade',
   '"De 300 por 150!" Você nem sabia o valor do tênis, mas já achou barato. O primeiro número grudou.',
   '**Ancoragem** é usar o primeiro número que aparece como referência, mesmo quando ele **não importa** para a decisão.\n\n'
   '**Na bolsa:** "já valeu 50, agora está 20, está barato". O preço antigo é uma âncora. A empresa pode ter mudado.\n\n'
   '**O seu preço de compra também é uma âncora:** o mercado não sabe quanto você pagou. Esperar "voltar ao meu preço" é decidir por um número que só existe para você.\n\n'
   '**Em uma frase:** pergunte quanto vale hoje e o que mudou, e não quanto já custou um dia.',
   E('"Já custou 80, agora está 30. Está barato!" Que armadilha é essa?', 'Ancoragem|Diversificação|Alavancagem|Liquidez', 0, 'O 80 virou referência só por ter aparecido antes. Ele não diz quanto vale hoje.'),
   C('Na ancoragem, a decisão fica presa ao ___ número que apareceu.', 'mais redondo|primeiro|último|mais bonito', 1, 'Ele puxa a nossa opinião mesmo quando não tem relação com o valor real.'),
   V('O mercado não leva em conta o preço que você pagou.', True, 'Compradores e vendedores olham para o que o ativo vale agora. A sua compra é passado.'),
   W('Monte a pergunta que solta a âncora.', 'Se eu não soubesse|o preço antigo,|eu compraria|pelo de hoje?', 'Tirar o número velho da conta ajuda a enxergar o de agora.'),
   P('Ligue cada frase à âncora que está por trás.', '"Só vendo quando empatar"=O preço que paguei|"Já valeu o triplo"=A máxima do passado|"O influenciador disse 100"=O palpite de outra pessoa', 'Nenhum desses números diz como está a empresa hoje.'),
   E('A ação caiu de 40 para 25 porque a empresa perdeu o maior cliente. O que deve guiar a decisão?', 'Os 40 de antes|O meu preço de compra|O número da sorte|A situação da empresa agora', 3, 'O motivo da queda mudou o valor. O preço antigo era de outra empresa, na prática.'),
   M('Quais perguntas ajudam a fugir da ancoragem?', 'O que mudou desde então?|Quanto já custou um dia?|Quanto vale com os dados de hoje?|Qual foi o meu preço?', [0, 2], 'As outras duas trazem o número antigo de volta para o centro da conversa.'),
   O('Coloque em ordem como a âncora leva a uma decisão ruim.', 'A pessoa vê o preço antigo|Acha o atual barato|Compra sem olhar o motivo da queda|O preço continua caindo', 'O erro acontece no segundo passo, quando "caiu" vira "está barato".'))

_l('lp_confianca', 'Eu sabia! O excesso de confiança', '😎', 'alvo', 'intermediario', 'cvm_vieses cvm_daytrade',
   'Quatro acertos seguidos e a Sol se sente invencível. Na quinta, ela triplica o tamanho. Adivinhe o resto.',
   '**Excesso de confiança** é achar que sabemos ou controlamos mais do que é verdade. Ele costuma crescer **depois dos acertos**.\n\n'
   '**Falácia do jogador:** é achar que o próximo resultado "deve" compensar os anteriores. "Já caiu quatro dias, amanhã sobe." O passado recente não obriga nada.\n\n'
   '**O efeito no bolso:** quem se acha certo demais opera mais vezes, com posição maior e com menos proteção.\n\n'
   '**O antídoto:** risco fixo por operação, com sequência boa ou ruim, e um diário que mostre os erros além dos acertos.\n\n'
   '**Em uma frase:** o mercado não conhece a sua sequência, então não mude o tamanho por causa dela.',
   E('Quando o excesso de confiança costuma crescer?', 'Depois de uma perda grande|Antes de começar|Depois de vários acertos|Durante as férias', 2, 'A sequência boa parece prova de talento. Às vezes foi só um bom momento do mercado.'),
   V('Se o preço caiu cinco dias seguidos, a chance de subir no sexto é quase certa.', False, 'É a falácia do jogador. A queda pode continuar, parar ou virar.'),
   E('Sol acertou quatro e quer triplicar a posição na quinta. O que o plano deveria dizer?', 'Aproveite a maré|Use o mesmo risco de sempre|Tire o stop|Peça dinheiro emprestado', 1, 'Com o risco fixo, uma perda na quinta não apaga os quatro acertos.'),
   W('Monte a regra contra a sequência.', 'Ganhando ou perdendo,|o risco|por operação|é o mesmo.', 'Assim nem a euforia nem a raiva decidem o tamanho da posição.'),
   P('Ligue cada pensamento ao nome dele.', '"Não tem como eu errar"=Excesso de confiança|"Já perdi três, a próxima vem"=Falácia do jogador|"Li só quem concorda comigo"=Viés de confirmação', 'Quem reconhece o pensamento ganha um segundo para não obedecer a ele.'),
   C('Uma moeda deu cara cinco vezes. A chance de dar cara na próxima é ___.', 'zero|bem menor|bem maior|a mesma de sempre', 3, 'A moeda não tem memória. Cada lançamento começa do zero.'),
   M('Quais são sinais de excesso de confiança?', 'Aumentar a posição sem motivo|Usar stop em toda operação|Deixar de anotar os erros|Achar que o plano já não é preciso', [0, 2, 3], 'O stop é o contrário: ele admite que qualquer um pode errar.'),
   O('Coloque em ordem a queda de quem se achou invencível.', 'Vários acertos seguidos|O plano é deixado de lado|A posição aumenta|Uma perda apaga os ganhos', 'O problema não foi a perda, e sim o tamanho dela.'))

_l('lp_rotina', 'A rotina que protege você', '🌙', 'livro', 'iniciante', 'cvm_vieses cvm_daytrade ms_cvv',
   'Dormiu quatro horas, brigou no trânsito, não almoçou. E agora vai decidir com dinheiro? Melhor não.',
   'Cansaço, fome e estresse **pioram as decisões**. A CVM recomenda evitar escolhas financeiras nesses momentos e deixar para pensar com a cabeça fria.\n\n'
   '**Antes:** durma, coma, leia o plano. Se não está bem, não opere.\n\n'
   '**Durante:** faça pausas e respeite os limites. Olhar a tela sem parar aumenta a ansiedade.\n\n'
   '**Depois:** anote o que fez e o que sentiu. Amanhã, com calma, a anotação ensina.\n\n'
   '**Quando pedir ajuda:** se você esconde perdas, pega dinheiro emprestado para operar ou não consegue parar, isso deixou de ser estudo. Fale com alguém de confiança e procure ajuda profissional. O CVV atende de graça, 24 horas, pelo telefone 188.\n\n'
   '**Em uma frase:** cuidar de você vem antes de cuidar do gráfico.',
   E('Rui dormiu mal e está irritado. Qual é a decisão mais prudente?', 'Não operar hoje|Operar o dobro para animar|Operar sem stop|Seguir o primeiro palpite', 0, 'Cansaço e irritação atrapalham o julgamento. O mercado abre de novo amanhã.'),
   O('Coloque a rotina saudável em ordem.', 'Descansar e comer|Ler o plano|Operar com pausas e limites|Anotar o dia', 'Começa e termina fora da tela, com o corpo e com o diário.'),
   M('Quais são sinais de que é hora de pedir ajuda?', 'Esconder perdas da família|Pegar empréstimo para operar|Anotar os erros no diário|Não conseguir parar', [0, 1, 3], 'Anotar erros é saudável. Os outros mostram que o controle foi perdido.'),
   V('Ficar um dia sem operar pode ser uma boa decisão.', True, 'Não existe obrigação de operar todo dia. Esperar também é uma escolha.'),
   W('Monte o lembrete para colar na parede.', 'Cabeça cansada|decide mal:|hoje eu|só observo.', 'Observar também ensina, e não custa dinheiro.'),
   P('Ligue cada momento ao cuidado.', 'Antes de operar=Dormir e comer bem|Durante=Fazer pausas|Depois=Escrever no diário', 'Um cuidado simples em cada etapa evita a maioria das decisões no impulso.'),
   C('Decisões com dinheiro ficam melhores com a cabeça ___.', 'quente|fria|cansada|cheia', 1, 'Se a emoção está forte, a decisão pode esperar algumas horas.'),
   E('Um amigo diz que pegou empréstimo para recuperar o que perdeu operando. Como ajudar?', 'Emprestar mais|Dar uma dica de ação|Conversar sem julgar e sugerir ajuda profissional|Fazer piada', 2, 'Culpa e vergonha afastam a pessoa. Escuta e apoio abrem a porta para ela parar.'))

_desafio('up_mente',
   ('lp_confirmacao', E('Bia só segue perfis que adoram a mesma moeda que ela. O que falta?', 'Mais perfis iguais|Mais dinheiro|Mais velocidade|Uma opinião contrária bem explicada', 3, 'Quem só ouve o próprio lado descobre o risco tarde.')),
   ('lp_ancoragem', P('Ligue cada armadilha à defesa.', 'Ancoragem=Perguntar quanto vale hoje|Confirmação=Procurar motivos contra|Excesso de confiança=Manter o risco fixo', 'Cada viés tem um freio simples, que funciona melhor quando já está no plano.')),
   ('lp_confianca', V('Quem conhece os vieses deixa de cair neles.', False, 'Conhecer ajuda, mas não vacina. Regras escritas e pausas fazem o resto.')),
   ('lp_ancoragem', E('Manchete inventada: "Ação que já valeu 100 agora custa 10: pechincha?". O que perguntar primeiro?', 'Por que ela caiu tanto|Quando volta a 100|Quem comprou a 100|Quantas cabem no meu bolso', 0, 'Preço baixo pode ser oportunidade ou aviso. Só o motivo da queda ajuda a separar.')),
   ('lp_confianca', W('Monte a frase sobre a sequência de vitórias.', 'Uma boa sequência|não aumenta|a chance|da próxima.', 'Cada operação tem o seu risco. O tamanho deve ser o do plano.')),
   ('lp_confianca', C('"Já caiu quatro vezes, agora tem que subir." Isso é a falácia do ___.', 'espantalho|azarado|jogador|mercado', 2, 'O próximo movimento não tem dívida com os anteriores.')),
   ('lp_rotina', E('Qual destas cenas pede parar de operar e procurar apoio?', 'Perder pouco e anotar|Pegar dinheiro do aluguel para recuperar|Ficar um dia sem operar|Estudar no simulador', 1, 'Usar dinheiro de conta essencial é sinal de perda de controle.')),
   ('lp_confirmacao', O('Uma notícia ruim saiu sobre a sua ação. Coloque a reação em ordem.', 'Ler a notícia inteira|Conferir em outra fonte|Comparar com o plano|Agir ou esperar', 'Quem pula para o fim reage à manchete, e não ao que aconteceu.')),
   ('lp_rotina', P('Ligue cada frase ao que ela esconde.', '"Vou recuperar agora mesmo"=Revanche|"Melhor sair logo, antes que caia"=Medo|"Hoje eu não erro uma"=Excesso de confiança', 'Dar nome à emoção ajuda a parar antes de agir.')),
   ('lp_rotina', M('Depois de três perdas seguidas, quais atitudes protegem o capital?', 'Dobrar o tamanho da posição|Parar pelo resto do dia|Rever o diário com calma|Operar sem nenhum stop', [1, 2], 'Pausa e revisão quebram o impulso. As outras duas aumentam o risco na pior hora.')))
