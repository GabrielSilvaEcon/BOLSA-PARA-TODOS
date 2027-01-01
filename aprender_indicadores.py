"""Aprender > Análise técnica: Indicadores na prática (médias, IFR, MACD, Bollinger, VWAP, ADX, ATR, OBV e Fibonacci).

Os números de cada indicador são os do jogo (setups.py e indicadores_cartas.py): mudou lá, muda aqui. Nenhuma lição promete acerto: todas dizem onde o
indicador falha."""
from __future__ import annotations

from aprender_caderno import C, Caderno, E
from aprender_formatos import G, M, O, P, T, V, W

_SC = "https://chartschool.stockcharts.com/table-of-contents/technical-indicators-and-overlays/"
_FI = "https://www.fidelity.com/learning-center/trading-investing/technical-analysis/technical-indicator-guide/"
FONTES_NOVAS = {
    "sc_intro": ("StockCharts ChartSchool: Introduction to Technical Indicators", _SC + "introduction-to-technical-indicators-and-oscillators"),
    "sc_medias": ("StockCharts ChartSchool: Moving Averages", _SC + "technical-overlays/moving-averages-simple-and-exponential"),
    "sc_ifr": ("StockCharts ChartSchool: Relative Strength Index", _SC + "technical-indicators/relative-strength-index-rsi"),
    "fi_ifr": ("Fidelity: Relative Strength Index", _FI + "RSI"),
    "sc_macd": ("StockCharts ChartSchool: MACD", _SC + "technical-indicators/macd-moving-average-convergence-divergence-oscillator"),
    "sc_boll": ("StockCharts ChartSchool: Bollinger Bands", _SC + "technical-overlays/bollinger-bands"),
    "schwab_vol": ("Charles Schwab: How to Use Volume-Weighted Indicators", "https://international.schwab.com/story/how-to-use-volume-weighted-indicators-trading"),
    "sc_adx": ("StockCharts ChartSchool: Average Directional Index", _SC + "technical-indicators/average-directional-index-adx"),
    "sc_atr": ("StockCharts ChartSchool: Average True Range", _SC + "technical-indicators/average-true-range-atr"),
    "fi_obv": ("Fidelity: On Balance Volume", _FI + "obv"),
    "sc_fibo": ("StockCharts ChartSchool: Fibonacci Retracements", "https://chartschool.stockcharts.com/table-of-contents/chart-analysis/chart-annotation-tools/fibonacci-retracements"),
}
K = Caderno("2027-01-01")


def _com(g: dict, *alturas) -> dict:
    """A mesma figura com linhas tracejadas (sem etiqueta: a etiqueta empurraria os pontos de tocar)."""
    g["linhas"] = [{"y": y, "cor": "neutra"} for y in alturas]
    return g


K.trilha('ut_indica', 'tecnica', 'Indicadores na prática', '🎛️', 'grafico', '#FFB03D',
         'Médias, IFR, MACD, Bollinger, VWAP, ADX, ATR, OBV e Fibonacci: como ler e onde cada um falha.')

K.licao('lti_base', 'O que um indicador mostra', '🎛️', 'lupa', 'iniciante', 'sc_intro',
        'Nico pôs nove indicadores no gráfico, e mal dava para ver o preço. Seis deles diziam a mesma coisa.',
        'Um **indicador** é uma conta feita com o preço ou o volume **que já aconteceu**. Ele resume o passado, não adivinha o futuro.\n\n'
        '**Tendência:** médias móveis, MACD e ADX. Ajudam a ver a direção ou a força dela.\n\n'
        '**Ritmo:** o IFR mostra se o preço andou demais em pouco tempo.\n\n'
        '**Agitação:** Bollinger e ATR medem o tamanho das oscilações.\n\n'
        '**Volume:** VWAP e OBV olham quanto foi negociado.\n\n'
        '**O erro comum:** juntar vários da mesma família. Eles concordam porque fazem quase a mesma conta.\n\n'
        '**Como usar:** escolha um ou dois, de famílias diferentes, e defina o stop antes de entrar.\n\n'
        '**Em uma frase:** o indicador organiza o que já aconteceu, e a decisão continua sendo sua.',
        E('De onde vem o número que um indicador mostra?', 'De preços e volumes que já aconteceram|De uma previsão da bolsa|Da opinião dos analistas|Do lucro da empresa', 'É uma conta sobre o passado. Por isso ele reage, e não adivinha.'),
        V('Se cinco indicadores de tendência concordam, a chance de acerto é cinco vezes maior.', False, 'Eles fazem contas parecidas com o mesmo preço. Concordar é o esperado.'),
        P('Ligue cada indicador à pergunta que ele ajuda a responder.', 'Média móvel=Para que lado o preço vai?|IFR=O preço andou demais?|ATR=Quanto o preço costuma balançar?|OBV=O volume acompanha?', 'Cada família responde a uma pergunta diferente.'),
        M('Quais duplas olham para coisas diferentes?', 'Média móvel e OBV|Média de 9 e média de 10|ADX e volume|IFR e ATR', [0, 2, 3], 'As médias de 9 e 10 são quase a mesma linha.'),
        C('Um indicador é uma conta feita com dados do ___.', 'passado|futuro|governo|vizinho', 'Ele só usa o que já foi negociado.'),
        W('Monte a regra de quem usa indicador.', 'O indicador|organiza o passado,|mas quem decide|é você.', 'Ele apoia a decisão. Não decide por ninguém.'),
        O('Coloque em ordem o uso de um indicador.', 'Olhar a tendência do preço|Conferir o sinal do indicador|Definir o stop|Decidir se entra', 'O stop vem antes da entrada, sempre.'),
        E('O gráfico de Nico tem nove indicadores, e ele não consegue decidir. Qual é a melhor saída?', 'Ficar com um ou dois|Pôr mais três|Trocar as cores|Entrar no palpite', 'Menos linhas, de famílias diferentes, deixam a leitura mais clara.'))

K.licao('lti_medias', 'Médias móveis', '〰️', 'grafico', 'iniciante', 'sc_medias',
        'O preço sobe, desce e confunde. A média móvel passa uma linha no meio dessa bagunça.',
        'A **média móvel** é o preço médio das últimas velas. A cada vela nova, a mais antiga sai da conta.\n\n'
        '**Curta ou longa?** A de 9 acompanha o preço de perto. A de 21 é mais lenta e mais lisa.\n\n'
        '**Simples ou exponencial?** A simples dá o mesmo peso a todas as velas. A exponencial dá mais peso às recentes e vira antes.\n\n'
        '**O cruzamento:** quando a rápida passa para cima da lenta, a direção recente melhorou. Para baixo, piorou.\n\n'
        '**Onde falha:** ela chega atrasada. E, no mercado de lado, as linhas se cruzam toda hora e dão sinal falso.\n\n'
        '**No jogo:** o setup Cruzamento de Médias usa as exponenciais de 9 e 21.\n\n'
        '**Em uma frase:** a média mostra a direção, com um pouco de atraso.',
        E('Os três últimos fechamentos foram 10, 12 e 14. Qual é a média simples deles?', '12|14|10|36', '10 mais 12 mais 14 dá 36. Dividido por 3, 12.'),
        T('Toque onde a média rápida passou para cima da lenta.', G([10, 9, 8, 7.5, 8, 9, 10.5, 12, 13], 'Linha 1: média rápida. Linha 2: média lenta.', [(2, 8, 'abaixo'), (5, 9, 'abaixo'), (8, 13, 'esq')], [11, 10.5, 10, 9.5, 9.2, 9, 9.3, 9.9, 10.6], ('Linha 1', 'Linha 2')), 1, 'Em B as duas se cruzam. Dali em diante, a rápida fica por cima.'),
        P('Ligue cada média ao jeito dela.', 'Média de 9=Perto do preço, vira rápido|Média de 200=Lenta, mostra o quadro maior|Exponencial=Dá mais peso ao que é recente', 'Quanto mais velas na conta, mais lenta é a linha.'),
        V('A média móvel muda de direção antes do preço.', False, 'Ela é feita com preços que já passaram. Por isso chega depois.'),
        C('No mercado de lado, o cruzamento de médias dá muito sinal ___.', 'falso|perfeito|raro|grátis', 'O preço vai e volta, e as linhas se cruzam toda hora.'),
        W('Monte o lembrete das médias.', 'A média|mostra a direção,|mas chega|com atraso.', 'É o preço que se paga por uma linha mais lisa.'),
        O('Coloque as médias em ordem, da mais rápida para a mais lenta.', 'Média de 9|Média de 21|Média de 50|Média de 200', 'Menos velas na conta, reação mais rápida.'),
        E('O preço anda de lado há semanas e as médias já se cruzaram seis vezes. O que isso pede?', 'Cautela com o sinal|Entrar em todos|Dobrar a aposta|Tirar o stop', 'Sem tendência, o cruzamento perde o sentido. Esperar também é decisão.'))

K.licao('lti_ifr', 'IFR: o preço esticado', '🌡️', 'grafico', 'iniciante', 'sc_ifr fi_ifr',
        'O IFR é o termômetro do preço: vai de 0 a 100. Mas febre alta não diz a hora em que ela vai passar.',
        'O **IFR** (em inglês, RSI) compara a força das altas com a das quedas nas últimas 14 velas. O resultado vai de 0 a 100.\n\n'
        '**Acima de 70:** subiu muito em pouco tempo. O nome disso é sobrecompra.\n\n'
        '**Abaixo de 30:** caiu muito em pouco tempo. É a sobrevenda.\n\n'
        '**O erro comum:** vender só porque passou de 70. Em tendência forte, o IFR pode ficar lá em cima por muito tempo.\n\n'
        '**Uma leitura mais calma:** esperar ele **voltar** da zona extrema.\n\n'
        '**No jogo:** o setup IFR só ativa quando ele sai de baixo de 30 ou de cima de 70.\n\n'
        '**Em uma frase:** o IFR mostra exagero, mas não marca a hora da virada.',
        E('O IFR está em 78. O que dá para dizer?', 'O preço subiu muito em pouco tempo|O preço vai cair hoje|A empresa deu lucro|Ninguém está comprando', 'Ele descreve o que já aconteceu. A queda pode demorar ou nem vir.'),
        T('Toque onde o IFR acabou de sair da zona de baixo.', _com(G([55, 45, 36, 27, 22, 26, 34, 44, 52], 'O IFR ao longo do tempo. Tracejado: 30 e 70.', [(4, 22, 'abaixo'), (6, 34, 'dir'), (8, 52, 'acima')]), 30, 70), 1, 'Em A ele ainda está abaixo de 30. Em B, acabou de voltar.'),
        V('Em uma tendência forte de alta, o IFR pode ficar acima de 70 por bastante tempo.', True, 'Por isso vender só porque passou de 70 costuma sair caro.'),
        P('Ligue o número do IFR à leitura.', 'IFR em 20=Caiu demais, depressa|IFR em 50=Equilíbrio entre os lados|IFR em 85=Subiu demais, depressa', 'Os extremos ficam abaixo de 30 e acima de 70.'),
        C('IFR abaixo de 30 é chamado de ___.', 'sobrevenda|sobremesa|dividendo|corretagem', 'Quer dizer que as quedas dominaram as últimas velas.'),
        W('Monte a leitura certa do IFR.', 'O IFR|mostra o exagero,|mas não marca|a hora da virada.', 'Ele avisa que esticou. Quando volta, ninguém sabe.'),
        O('Coloque em ordem o setup IFR na compra.', 'O preço cai forte|O IFR passa para baixo de 30|O IFR volta para cima de 30|O setup ativa', 'O sinal está na volta, e não na queda.'),
        M('O que ajuda a ler melhor um IFR em 75?', 'Ver se há tendência forte|Esperar ele voltar de 70|Vender tudo na hora|Ter um stop definido', [0, 1, 3], 'Um número sozinho não é ordem de venda.'))

K.licao('lti_macd', 'MACD: o ritmo do movimento', '🏃', 'grafico', 'intermediario', 'sc_macd',
        'O corredor bateu o próprio recorde, mas chegou mais ofegante do que antes. O MACD mede esse fôlego.',
        'O **MACD** é a distância entre duas médias: a exponencial de 12 menos a de 26.\n\n'
        '**Acima de zero:** a média rápida está por cima. O movimento recente é de alta.\n\n'
        '**Abaixo de zero:** a média rápida está por baixo. O recente é de queda.\n\n'
        '**A linha de sinal:** é a média de 9 do próprio MACD. O cruzamento das duas é o sinal mais comum.\n\n'
        '**A divergência:** o preço faz um topo maior, e o MACD faz um topo menor. A alta continua, mas com menos força.\n\n'
        '**Onde falha:** em tendência forte, a divergência pode aparecer várias vezes, e o preço seguir em frente.\n\n'
        '**No jogo:** o setup MACD procura essa divergência.\n\n'
        '**Em uma frase:** o MACD mostra se o movimento ganha ou perde fôlego.',
        E('A média de 12 está em 52 e a de 26 está em 50. Quanto marca o MACD?', '2|102|51|26', '52 menos 50 dá 2. Está acima de zero: a rápida vai por cima.'),
        T('O preço fez um topo maior. Toque no topo do MACD que não acompanhou.', G([5, 7, 9, 7.5, 6.5, 8, 10, 9, 8], 'Linha 1: preço. Linha 2: MACD.', [(2, 4.2, 'abaixo'), (6, 3.2, 'abaixo'), (6, 10, 'acima')], [2, 3.2, 4.2, 3, 2, 2.6, 3.2, 2.4, 1.6], ('Linha 1', 'Linha 2')), 1, 'O preço subiu mais em C, mas o MACD ficou mais baixo em B do que em A.'),
        V('Se aparece uma divergência no MACD, o preço vai virar com certeza.', False, 'Ela avisa que a força caiu. A tendência pode continuar mesmo assim.'),
        P('Ligue cada cena ao que o MACD diz.', 'MACD passa de zero para cima=A média rápida ficou por cima|Preço sobe e MACD cai=A alta perde força|MACD colado no zero=As duas médias estão juntas', 'Tudo no MACD vem da distância entre as duas médias.'),
        C('Quando o preço faz topo maior e o MACD faz topo menor, há uma ___.', 'divergência|neblina|passeata|vacina', 'Um diz uma coisa, o outro diz outra.'),
        W('Monte a ideia da divergência.', 'O preço subiu mais,|mas o MACD|subiu menos:|falta fôlego.', 'É um aviso para olhar com atenção.'),
        O('Coloque a conta do MACD em ordem.', 'Calcular a média de 12|Calcular a média de 26|Subtrair uma da outra|Comparar com a linha de sinal', 'O MACD é a diferença. A linha de sinal é a média dele.'),
        M('O que esperar antes de agir em uma divergência?', 'Um sinal do próprio preço|Um stop definido|A certeza da virada|Uma tendência cansada', [0, 1, 3], 'Certeza não existe. Por isso o stop vem junto.'))

K.licao('lti_boll', 'Bandas de Bollinger', '🎈', 'grafico', 'intermediario', 'sc_boll',
        'Pense em um elástico em volta do preço. Mercado agitado, ele abre. Mercado parado, ele fecha.',
        'As **Bandas de Bollinger** são três linhas: a média de 20 no meio, uma banda em cima e outra embaixo.\n\n'
        '**A distância muda sozinha:** as bandas ficam a dois desvios-padrão da média. Desvio-padrão mede o quanto o preço se espalha.\n\n'
        '**Bandas abertas:** o preço está balançando muito.\n\n'
        '**Bandas fechadas:** está calmo. Depois da calma costuma vir agitação, mas as bandas não dizem para que lado.\n\n'
        '**O erro comum:** achar que tocar na banda é ordem de compra ou de venda. Não é.\n\n'
        '**Em tendência forte:** o preço pode andar colado na banda por muitas velas.\n\n'
        '**No jogo:** ligue as Bandas de Bollinger na mesa, no botão dos indicadores.\n\n'
        '**Em uma frase:** as bandas medem a agitação, e não a direção.',
        E('O preço encostou na banda de cima. O que isso quer dizer?', 'Está alto em relação à média recente|Precisa cair agora|Vai subir para sempre|O gráfico travou', 'O toque mostra força ou exagero. Sozinho, não é sinal.'),
        T('Toque onde o mercado está mais calmo.', G([14, 13.5, 12.8, 12, 11.6, 11.5, 12.5, 14, 15.5], 'Linha 1: banda de cima. Linha 2: banda de baixo.', [(0, 14, 'dir'), (5, 11.5, 'acima'), (8, 15.5, 'esq')], [6, 6.5, 7.2, 8, 8.4, 8.5, 7.5, 6, 4.5], ('Linha 1', 'Linha 2')), 1, 'Em B as bandas estão mais juntas: o preço quase não balança.'),
        V('Bandas bem fechadas avisam para que lado o preço vai sair.', False, 'Elas avisam que pode vir movimento. O lado, não.'),
        C('A linha do meio das Bandas de Bollinger é uma ___ de 20 velas.', 'média|multa|aposta|senha', 'As outras duas ficam em volta dela.'),
        P('Ligue o desenho das bandas ao mercado.', 'Bandas se abrindo=Agitação crescendo|Bandas bem juntas=Mercado calmo|Preço colado na banda de cima=Tendência forte de alta', 'O desenho conta a história da agitação.'),
        W('Monte a regra das bandas.', 'Tocar na banda|não é ordem|de compra|nem de venda.', 'É só um aviso de onde o preço está.'),
        O('Coloque em ordem o que costuma acontecer depois da calma.', 'O preço balança pouco|As bandas se fecham|O preço sai com força|As bandas se abrem', 'É comum, mas não tem hora nem lado marcados.'),
        E('Em plena alta forte, Lia vende toda vez que o preço toca a banda de cima. Qual é o risco?', 'Vender cedo, várias vezes|Ganhar demais|Pagar menos taxa|Nenhum', 'Na tendência forte, o preço pode andar colado na banda.'))

K.licao('lti_vwap', 'VWAP: o preço médio com peso', '⚖️', 'moeda', 'intermediario', 'schwab_vol',
        'Um pão vendido caro e mil vendidos barato: qual foi o preço médio? A VWAP faz essa conta direito.',
        'A **VWAP** é o preço médio de tudo o que foi negociado, com mais peso onde houve mais volume.\n\n'
        '**Preço acima dela:** em média, quem comprou no período está ganhando.\n\n'
        '**Preço abaixo dela:** em média, quem comprou no período está perdendo.\n\n'
        '**Quem usa:** grandes investidores comparam o preço que pagaram com a VWAP. Comprar abaixo dela é comprar melhor do que a média.\n\n'
        '**Cuidado com o período:** a VWAP tradicional começa do zero a cada dia.\n\n'
        '**Onde falha:** no fim do dia ela já soma muito volume e quase não se mexe.\n\n'
        '**No jogo:** ela conta as últimas 50 velas. O setup VWAP procura o preço que volta até ela, em tendência, e repica.\n\n'
        '**Em uma frase:** a VWAP mostra o preço médio que o mercado pagou de verdade.',
        E('Foram negociadas 100 ações a 10 e 300 ações a 14. Qual é a VWAP?', '13|12|14|10', '1.000 mais 4.200 dá 5.200. Dividido por 400 ações, 13.'),
        V('Na VWAP, um negócio grande pesa mais do que um pequeno.', True, 'É isso que a separa de uma média comum.'),
        C('A VWAP é uma média de preço com peso pelo ___.', 'volume|horário|sorteio|imposto', 'Onde se negociou mais, o preço conta mais.'),
        P('Ligue a cena ao que a VWAP mostra.', 'Preço acima da VWAP=Quem comprou, em média, ganha|Preço abaixo da VWAP=Quem comprou, em média, perde|Preço em cima da VWAP=Quem comprou, em média, empata', 'Ela funciona como o preço de custo do período.'),
        M('O que é verdade sobre a VWAP tradicional?', 'Recomeça a cada dia|Usa o volume|Adivinha o fechamento|Fica mais lenta no fim do dia', [0, 1, 3], 'Ela descreve o que foi pago. O fechamento, ninguém sabe.'),
        W('Monte a ideia da VWAP.', 'É o preço médio|que o mercado pagou,|com mais peso|onde houve mais volume.', 'Mil negócios pesam mais do que um.'),
        O('Coloque em ordem o setup VWAP na compra.', 'O preço está em alta|O preço volta até a VWAP|O preço repica|O setup ativa', 'Sem tendência antes, o toque na VWAP vale pouco.'),
        E('Um fundo comprou a 48, e a VWAP do dia foi 50. Como foi a compra?', 'Melhor do que a média|Pior do que a média|Igual à média|Não dá para comparar', 'Pagou 2 a menos do que o preço médio do dia.'))

K.licao('lti_adx', 'ADX e ATR: força e agitação', '💪', 'escudo', 'intermediario', 'sc_adx sc_atr',
        'Vento forte não diz para onde sopra. O ADX mede a força do vento, e o ATR, o tamanho das ondas.',
        'Dois indicadores que **não dizem o lado**, mas ajudam muito.\n\n'
        '**ADX:** mede a força da tendência. Acima de 25, ela costuma ser forte. Abaixo de 20, quase não há tendência.\n\n'
        '**E a direção?** Vem de duas linhas ao lado: com o +DI por cima, alta. Com o −DI por cima, baixa.\n\n'
        '**O erro comum:** ler ADX subindo como preço subindo. Em uma queda forte, o ADX também sobe.\n\n'
        '**ATR:** mede quanto o preço costuma andar em cada vela, contando os saltos entre uma e outra.\n\n'
        '**Para que serve?** Para pôr o stop fora do balanço normal. Mercado agitado, stop mais longe e posição menor.\n\n'
        '**No jogo:** o setup ADX ativa quando ele passa de 25. Nos setups de indicador, o stop fica a 1,5 ATR.\n\n'
        '**Em uma frase:** o ADX mede a força, e o ATR mede o balanço.',
        E('O ADX subiu de 18 para 32 enquanto o preço caía. O que isso mostra?', 'A queda ganhou força|O preço vai subir|O indicador quebrou|O mercado está parado', 'O ADX mede a força, e a força pode ser de queda.'),
        T('Toque onde o ADX acabou de mostrar tendência forte.', _com(G([14, 15, 17, 19, 22, 26, 31, 36, 39], 'O ADX ao longo do tempo. Tracejado: 25.', [(2, 17, 'acima'), (5, 26, 'dir'), (8, 39, 'esq')]), 25), 1, 'Em B ele passou de 25. Em C, a força já era conhecida.'),
        E('A entrada é em 50, e o ATR é 2. Onde fica um stop de compra a 1,5 ATR?', '47|48|53|35', '1,5 vezes 2 dá 3. E 50 menos 3 dá 47.'),
        V('Com o ATR maior, o stop precisa de mais espaço para aguentar o balanço normal.', True, 'E, com o stop mais longe, a posição fica menor para o risco ser o mesmo.'),
        P('Ligue cada um ao que ele mede.', 'ADX=A força da tendência|ATR=O balanço de cada vela|+DI e −DI=O lado da tendência', 'Cada um responde a uma pergunta. Juntos, completam o quadro.'),
        C('O ADX mede a ___ da tendência, e não o lado.', 'força|cor|idade|origem', 'Para saber o lado, olhe o +DI, o −DI ou o próprio preço.'),
        W('Monte a diferença entre ADX e ATR.', 'O ADX mede|a força,|e o ATR mede|o balanço.', 'Nenhum dos dois diz se é hora de comprar.'),
        O('Coloque em ordem a conta do stop com o ATR.', 'Ver o valor do ATR|Multiplicar por 1,5|Descontar do preço de entrada|Calcular o tamanho da posição', 'O tamanho da posição vem por último, a partir do stop.'))

K.licao('lti_obv', 'OBV e Fibonacci', '🐚', 'grafico', 'intermediario', 'fi_obv sc_fibo',
        'Depois da corrida, o preço volta para respirar. Até onde? O Fibonacci marca paradas possíveis, e o OBV conta quem ficou.',
        '**OBV:** é uma soma do volume. Fechou em alta, soma o volume da vela. Fechou em baixa, subtrai.\n\n'
        '**Como ler:** OBV e preço subindo juntos mostram alta com participação. OBV caindo com o preço em alta pede atenção.\n\n'
        '**Onde falha:** um único dia de volume gigante distorce a soma.\n\n'
        '**Fibonacci:** depois de um movimento forte, mede quanto o preço já voltou. As marcas mais usadas são 38,2%, 50% e 61,8%.\n\n'
        '**Curiosidade:** os 50% não vêm da sequência de Fibonacci. Entraram pelo costume.\n\n'
        '**Onde falha:** a marca é lugar de prestar atenção, não uma parede. O preço pode passar direto.\n\n'
        '**No jogo:** o setup OBV procura o volume batendo recorde antes do preço. O Fibonacci espera o toque em 61,8% e a reação.\n\n'
        '**Em uma frase:** o OBV soma o volume, e o Fibonacci mede a volta.',
        E('Ontem fechou em alta com volume 500. Hoje fechou em baixa com volume 200. Quanto o OBV mudou nos dois dias?', '+300|+700|−300|+200', 'Soma 500, tira 200: ficou 300 a mais.'),
        E('O preço subiu de 100 para 200 e depois voltou metade da subida. Onde ele está?', '150|100|175|50', 'A subida foi de 100. Metade é 50, e 200 menos 50 dá 150.'),
        V('Ao chegar em 61,8%, o preço é obrigado a parar de cair.', False, 'É um lugar para prestar atenção. Ele pode passar direto.'),
        P('Ligue a cena à leitura do OBV.', 'Preço e OBV sobem=Alta com participação|Preço sobe e OBV cai=Alta que pede atenção|OBV em recorde antes do preço=Volume entrando primeiro', 'O OBV compara o caminho do volume com o do preço.'),
        C('Quando a vela fecha em baixa, o OBV ___ o volume dela.', 'subtrai|soma|esconde|dobra', 'Alta soma, baixa subtrai.'),
        W('Monte a regra do Fibonacci.', 'A marca|é lugar de atenção,|e não|uma parede.', 'Espere a reação do preço antes de agir.'),
        O('Coloque em ordem o setup Fibonacci na compra.', 'O preço sobe forte|O preço volta uma parte|O preço toca em 61,8%|O preço reage para cima', 'Sem a reação, o toque não basta.'),
        M('O que pode dar mais força a uma marca de Fibonacci?', 'Um suporte no mesmo lugar|Uma reação clara do preço|O palpite de um amigo|Volume na reação', [0, 1, 3], 'Mais de um motivo no mesmo lugar ajuda. Certeza não dá.'))

K.desafio(
    ('lti_base', E('Manchete inventada: "Indicador secreto acerta todas". O que pensar?', 'Nenhum indicador acerta todas|Comprar antes que acabe|Pôr todo o dinheiro|Pedir emprestado para usar', 'Promessa de acerto garantido é sinal de golpe.')),
    ('lti_base', M('Quais destes são indicadores de volume?', 'VWAP|OBV|IFR|Volume por vela', [0, 1, 3], 'O IFR usa só o preço.')),
    ('lti_medias', C('A média que dá mais peso às velas recentes é a ___.', 'exponencial|simples|antiga|parada', 'Por isso ela vira antes da simples.')),
    ('lti_ifr', E('Téo vendeu quando o IFR passou de 70, e o preço subiu mais um mês. O que ele esqueceu?', 'Tendência forte segura o IFR no alto|IFR acima de 70 é compra certa|O IFR só vale em dezembro|Precisava de nove indicadores', 'O exagero pode durar. O número sozinho não marca a virada.')),
    ('lti_macd', V('O MACD é a distância entre uma média rápida e uma lenta.', True, 'No padrão mais usado, a de 12 menos a de 26.')),
    ('lti_boll', W('Monte a leitura das bandas fechadas.', 'Bandas fechadas|mostram calma,|mas não dizem|o lado da saída.', 'A agitação pode vir para cima ou para baixo.')),
    ('lti_vwap', E('O preço está em 55 e a VWAP, em 50. Como está, em média, quem comprou no período?', 'Ganhando|Perdendo|Empatando|Sem ações', 'O preço médio pago foi 50, e agora vale 55.')),
    ('lti_adx', P('Ligue a situação ao indicador que ajuda.', 'Saber se há tendência de verdade=ADX|Escolher a distância do stop=ATR|Ver se o preço esticou demais=IFR|Comparar com o preço médio pago=VWAP', 'A pergunta vem primeiro. O indicador, depois.')),
    ('lti_adx', T('Toque onde quase não há tendência.', _com(G([38, 34, 29, 24, 20, 16, 14, 13, 13], 'A força medida pelo ADX. Tracejado: 20 e 25.', [(0, 38, 'dir'), (2, 29, 'dir'), (7, 13, 'acima')]), 20, 25), 2, 'Em C o ADX está bem abaixo de 20. Setup de tendência costuma sofrer aí.')),
    ('lti_obv', O('Coloque em ordem uma entrada bem pensada com Fibonacci.', 'Marcar a última subida|Esperar o preço voltar à marca|Ver a reação e o volume|Definir o stop e entrar', 'Primeiro o plano, depois a ordem.')))

UNIDADES, AULAS, LICOES, NIVEIS = K.unidades, K.aulas, K.licoes, K.niveis
