"""Aprender · TRADING, trilhas novas — SÓ DADOS: modalidades, ferramentas, métodos de análise, Wyckoff, Ondas de Elliott, emoções e impostos.

Mesmo desenho da área Economia: cartão de abertura, 8 perguntas por lição em formatos variados e um Desafio de 10 no fim de cada trilha.
Exemplos hipotéticos, nenhum ativo real, nada recomenda compra ou venda e nada promete ganho.
Fontes conferidas em 2026-12-30: Caderno CVM 15 e páginas da Receita Federal lidas por inteiro; as demais, por pesquisa na web.
Imposto, corretora e regras mudam em cada país: nos outros idiomas, as traduções trazem as de lá (app/assets/idiomas/licoes)."""
from __future__ import annotations

from aprender_formatos import C, E, G, M, O, P, T, V, W

V_ = "2026-12-30"
_RF = "https://www.gov.br/receitafederal/pt-br/assuntos/meu-imposto-de-renda/pagamento/renda-variavel/bolsa-de-valores-1"
_BI = "https://borainvestir.b3.com.br"
_DT = _BI + "/tipos-de-investimentos/renda-variavel/day-trade/"
FONTES_NOVAS = {
    "cvm_daytrade": ("CVM — Caderno 15: Day trade", "https://www.gov.br/investidor/pt-br/educacional/publicacoes-educacionais/cadernos/caderno-cvm-15-day_trade.pdf"),
    "b3_scalping": ("B3 (Bora Investir) — Glossário: scalping", _BI + "/glossario/scalping/"),
    "b3_tape": ("B3 (Bora Investir) — Glossário: tape reading", _BI + "/glossario/tape-reading/"),
    "b3_swing_dt": ("B3 (Bora Investir) — Day trade x swing trade", _DT + "day-trade-x-swing-trade-qual-a-diferenca/"),
    "b3_plataforma": ("B3 (Bora Investir) — Como configurar a plataforma de trading", _DT + "veja-como-configurar-sua-plataforma-de-trading-para-comecar-a-investir/"),
    "b3_stop_gain": ("B3 (Bora Investir) — Stop loss e stop gain", _DT + "stop-loss-stop-gain-e-o-day-trade-o-que-voce-precisa-saber/"),
    "infomoney_modal": ("InfoMoney — Day trade, swing trade e position trade", "https://www.infomoney.com.br/mercados/diferencas-day-trade-swing-trade-position-trade/"),
    "oco_ordem": ("Bitsgap Academia — Ordem OCO", "https://bitsgap.com/pt/academia/fundamentos/ordem-oco"),
    "xtb_elliott": ("XTB — Teoria das Ondas de Elliott", "https://www.xtb.com/pt/educacao/trading-academy-teoria-de-ondas-de-elliott"),
    "suno_elliott": ("Suno — Ondas de Elliott", "https://www.suno.com.br/artigos/ondas-de-elliott"),
    "ebc_elliott": ("EBC — Ondas de Elliott: um guia, não uma bola de cristal", "https://www.ebc.com/pt/forex/teoria-das-ondas-de-elliott-um-guia-nao-uma-bola-de-cristal"),
    "wyckoff_bio": ("Wikipedia — Richard Wyckoff (em inglês)", "https://en.wikipedia.org/wiki/Richard_Wyckoff"),
    "wyckoff_metodo": ("Trading Wyckoff — O método Wyckoff", "https://tradingwyckoff.com/pt/o-metodo-wyckoff/"),
    "wyckoff_rankia": ("Rankia — Teoria de Wyckoff", "https://www.rankia.com.br/teoria-de-wyckoff"),
    "rf_bolsa": ("Receita Federal — Bolsa de valores", _RF),
    "rf_calculo": ("Receita Federal — Cálculo e pagamento do imposto", _RF + "/calculo-e-pagamento-do-imposto"),
    "rf_isencoes": ("Receita Federal — Isenções em bolsa", _RF + "/isencoes"),
    "rf_compensacoes": ("Receita Federal — Compensação de perdas", _RF + "/compensacoes"),
    "rf_retencoes": ("Receita Federal — Retenções na fonte", _RF + "/retencoes"),
    "rf_deducoes": ("Receita Federal — Deduções", _RF + "/deducoes"),
}

UNIDADES: list[dict] = []
AULAS: list[dict] = []
LICOES: list[dict] = []
NIVEIS: dict[str, str] = {}
INI, MED, AVA = "iniciante", "intermediario", "avancado"


def _u(uid, titulo, icone, svg, cor, descricao):
    UNIDADES.append(dict(id=uid, area="trading", titulo=titulo, icone=icone, icone_svg=svg, cor=cor, descricao=descricao, licoes=[]))


def _por(lid, nivel, fontes, exercicios, **campos):
    u = UNIDADES[-1]
    LICOES.append(dict(id=lid, unidade=u["id"], exercicios=[dict(e, fonte=fontes.split(), validado=V_) for e in exercicios], **campos))
    u["licoes"].append(lid)
    NIVEIS[lid] = nivel


def _l(nome, titulo, icone, svg, nivel, fontes, cartao, texto, *exercicios):
    """Uma lição na última trilha aberta: cartão, aula curta e 8 perguntas."""
    AULAS.append(dict(id="atm_" + nome, titulo=titulo, min=3, assunto="tecnica", dificuldade=nivel, relacionadas=[], fontes=fontes.split(), iniciante=texto))
    _por("ltm_" + nome, nivel, fontes, exercicios, titulo=titulo, icone=icone, icone_svg=svg, aula="atm_" + nome, cartao=cartao)


def _desafio(fontes, *exercicios):
    """Fecha a trilha: 10 perguntas misturadas, sem aula."""
    u = UNIDADES[-1]
    _por("ltm_desafio_" + u["id"][3:], AVA, fontes, exercicios, titulo="Desafio: " + u["titulo"], icone="🏆", icone_svg="estrela", aula=None, desafio=True,
         cartao="Hora de misturar tudo o que você viu nesta trilha. São 10 perguntas, com casos e manchetes inventados.")


# ================================================================== 1. modalidades operacionais
_u("ut_modal", "Modalidades operacionais", "⏱️", "alvo", "#FFB84D", "Scalping, day trade, swing trade e position: o que muda e quanto custa.")
_l("modal_prazos", "Quatro prazos, quatro estilos", "⏱️", "alvo", INI, "cvm_daytrade infomoney_modal b3_swing_dt",
   "Ana fecha tudo antes do jantar. Beto fica duas semanas na mesma operação. Os dois são traders. O que muda entre eles?",
   "O que separa as modalidades é o **tempo** que a posição fica aberta.\n\n"
   "**Scalping:** segundos ou poucos minutos, muitas operações no dia.\n\n"
   "**Day trade:** abre e fecha no **mesmo dia**.\n\n"
   "**Swing trade:** dura de alguns dias a algumas semanas.\n\n"
   "**Position:** semanas, meses ou mais, seguindo um movimento maior.\n\n"
   "**Na prática:** quanto mais curto o prazo, mais tempo de tela, mais operações e mais custos.\n\n"
   "**Em uma frase:** escolher a modalidade é escolher quanto tempo a operação vai durar.",
   E("O que mais diferencia as modalidades de trading?", "A cor dos candles|O tempo com a posição aberta|O nome da corretora|O tamanho da tela", 1, "Do scalping ao position, o que muda é a duração da operação."),
   P("Ligue a modalidade ao prazo.", "Scalping=Segundos ou minutos|Day trade=Dentro do mesmo dia|Swing trade=Dias ou semanas", "O nome da modalidade já diz quanto tempo ela costuma durar."),
   W("Monte a regra do day trade.", "Comprar|e vender|o mesmo ativo|no mesmo dia.", "Se a posição passa para o dia seguinte, deixou de ser day trade."),
   V("Uma operação de swing trade pode durar duas semanas.", True, "O swing trade fica aberto de alguns dias a algumas semanas."),
   E("Beto comprou na segunda e vendeu na quinta. Que modalidade foi essa?", "Scalping|Day trade|Swing trade|Nenhuma, isso é proibido", 2, "A posição atravessou alguns dias, então foi swing trade."),
   O("Coloque da operação mais curta para a mais longa.", "Scalping|Day trade|Swing trade|Position", "A cada passo, a posição fica mais tempo aberta."),
   C("Ficar meses numa operação para seguir um movimento maior é ___.", "scalping|day trade|leilão|position", 3, "O position tem o prazo mais longo entre as modalidades de trading."),
   E("Quanto mais curto o prazo, o que costuma aumentar?", "O número de operações e os custos|O tempo livre|A certeza do resultado|O valor da empresa", 0, "Mais entradas e saídas significam mais custos somados."))
_l("modal_daytrade", "Day trade sem ilusão", "🎢", "balanca", INI, "cvm_daytrade",
   "Um vídeo promete: \"viva de day trade em 30 dias\". A CVM acompanhou quem tentou. O que será que apareceu?",
   "O day trade é uma atividade de **alto risco**. A própria CVM publicou os números de um estudo com pessoas físicas no Brasil.\n\n"
   "**O que o estudo viu:** entre 1.558 pessoas que insistiram no mini índice por mais de 300 pregões, **91% tiveram prejuízo**.\n\n"
   "**E com a prática?** Os pesquisadores não encontraram sinal de que insistir mais tempo melhorasse o resultado.\n\n"
   "**Por que é tão difícil:** custos em cada operação, alavancagem, decisões rápidas e emoção à flor da pele.\n\n"
   "**Na prática:** treine em simulador, nunca use dinheiro de contas ou da reserva e desconfie de quem promete renda fixa com trade.\n\n"
   "**Em uma frase:** day trade existe, é legal e é difícil; promessa de ganho fácil é sinal de alerta.",
   E("No estudo citado pela CVM, o que aconteceu com a maioria de quem insistiu no mini índice?", "Ficou rica|Empatou|Teve prejuízo|Virou corretora", 2, "Entre os que passaram de 300 pregões, 91% tiveram prejuízo."),
   V("O estudo mostrou que quem insiste mais tempo passa a ganhar.", False, "Os resultados não melhoraram com o tempo de atividade."),
   E("\"Ganhe R$ 500 por dia, garantido!\" Como tratar essa oferta?", "Como sinal de alerta|Como oportunidade única|Como regra da bolsa|Como salário", 0, "Em renda variável não existe ganho garantido."),
   C("Dinheiro da reserva de emergência ___ ser usado em day trade.", "sempre deve|precisa|costuma|não deve", 3, "A reserva precisa estar disponível, e o day trade pode consumi-la depressa."),
   M("O que torna o day trade difícil?", "Custos em cada operação|Alavancagem|Decisões rápidas sob pressão|Ganho certo no fim do mês", [0, 1, 2], "Os três primeiros pesam contra. O último não existe."),
   E("Caio perdeu três dias seguidos e quer usar o dinheiro do aluguel. Qual é o melhor passo?", "Dobrar a aposta|Parar e voltar ao simulador|Pedir empréstimo para operar|Copiar um grupo", 1, "Parar protege o dinheiro que tem outro destino."),
   W("Monte o aviso que todo iniciante deveria ler.", "Sem ganho garantido,|treine antes|e arrisque só|o que pode perder.", "É a versão curta de todo gerenciamento de risco."),
   V("Day trade é ilegal no Brasil.", False, "É permitido. O problema é o risco alto, e não a lei."))
_l("modal_escolha", "Qual combina com a sua rotina", "🧩", "lupa", MED, "cvm_daytrade infomoney_modal b3_swing_dt",
   "Lia trabalha das 9h às 18h e só olha o celular no almoço. Que modalidade cabe no dia dela?",
   "A melhor modalidade não é a mais famosa: é a que cabe na sua **rotina**, no seu **bolso** e no seu **sono**.\n\n"
   "**Tempo:** scalping e day trade pedem atenção durante o pregão. Swing e position pedem consultas mais espaçadas.\n\n"
   "**Custo:** operar muito faz as taxas se somarem.\n\n"
   "**Risco de um dia para o outro:** no swing, uma notícia à noite pode fazer o preço abrir bem diferente. É o **gap**.\n\n"
   "**Na prática:** escolha uma modalidade, escreva as regras e teste por várias semanas antes de trocar.\n\n"
   "**Em uma frase:** a modalidade certa é a que você consegue seguir com calma.",
   E("Lia só consegue olhar o mercado uma vez por dia. O que combina mais com a rotina dela?", "Scalping|Day trade|Operar escondida no trabalho|Swing trade", 3, "O swing não exige acompanhar cada minuto do pregão."),
   P("Ligue a modalidade ao que ela mais exige.", "Scalping=Atenção a cada segundo|Swing trade=Paciência por dias|Position=Paciência por meses", "Cada estilo cobra um preço diferente em tempo e calma."),
   C("O salto de preço entre o fechamento de um dia e a abertura do outro se chama ___.", "gap|stop|book|lote", 0, "Ele aparece quando algo muda enquanto a bolsa está fechada."),
   V("Quem faz day trade puro não dorme com posição aberta.", True, "Tudo é encerrado no mesmo dia, então o gap da noite não o atinge."),
   E("Quem fica mais exposto ao gap da noite?", "Quem não tem conta|Quem está em swing trade|Quem faz scalping|Quem encerrou tudo à tarde", 1, "A posição atravessa a noite, com o mercado fechado."),
   W("Monte o conselho sobre a escolha.", "Escolha um estilo,|escreva as regras|e teste|antes de trocar.", "Trocar toda semana impede saber o que funciona."),
   E("Rui faz 40 operações por dia; Bia, 2 por semana. Com o mesmo custo por operação, quem paga mais?", "Bia|Os dois pagam igual|Rui|Ninguém paga", 2, "O custo se repete em cada entrada e saída."),
   M("O que vale olhar antes de escolher a modalidade?", "Tempo livre no pregão|Custos|Tolerância ao risco|A modalidade do influenciador", [0, 1, 2], "A rotina que importa é a sua."))
_desafio("cvm_daytrade infomoney_modal b3_swing_dt",
   E("Manchete fictícia: \"Trader encerra 60 operações em uma manhã\". Que estilo parece ser?", "Scalping|Position|Swing trade|Buy and hold", 0, "Muitas operações bem curtas são a marca do scalping."),
   V("Se você compra hoje e vende amanhã, fez um day trade.", False, "Passou de um dia para o outro: já é swing trade."),
   E("Uma notícia à noite derruba o preço na abertura. Quem é pego de surpresa?", "Quem zerou no dia anterior|Quem carregou a posição|Quem estava no simulador|Quem nunca operou", 1, "Só quem ficou com a posição aberta sente o gap."),
   C("No estudo citado pela CVM, 91% dos que insistiram no mini índice tiveram ___.", "lucro|salário|prejuízo|desconto", 2, "O número mostra como a atividade é difícil."),
   P("Ligue a pessoa ao estilo.", "Olha a tela o dia todo=Day trade|Confere à noite, por semanas=Swing trade|Segue o movimento por meses=Position", "Rotina e modalidade andam juntas."),
   O("Coloque em ordem um começo prudente.", "Entender os riscos|Escolher uma modalidade|Treinar no simulador|Começar com valor pequeno", "Pular o treino costuma sair caro."),
   E("Uma plataforma oferece alavancagem alta. O que isso faz?", "Garante o lucro|Tira o risco|Reduz o custo a zero|Aumenta ganhos e perdas", 3, "A alavancagem multiplica o resultado para os dois lados."),
   W("Monte a ideia sobre custos.", "Quanto mais|você opera,|mais os custos|pesam.", "É por isso que o número de operações importa."),
   M("Quais frases são sinais de alerta?", "\"Renda garantida com trade\"|\"Vagas só até hoje\"|\"Existe risco de perda\"|\"Largue o emprego já\"", [0, 1, 3], "Avisar sobre o risco é honestidade. O resto é pressão."),
   E("Qual é a melhor modalidade?", "A mais rápida|A que cabe na sua rotina e no seu risco|A mais cara|A da moda", 1, "Não existe estilo melhor para todo mundo."))

# ================================================================== 2. ferramentas
_u("ut_ferramentas", "Ferramentas do trader", "🛠️", "lupa", "#4DA3FF", "Plataforma, ordens automáticas, simulador, diário e calculadora de posição.")
_l("ferr_plataforma", "Home broker e plataforma", "🖥️", "predio", INI, "b3_home_broker b3_plataforma cvm_daytrade",
   "Você apertou COMPRAR no celular. Por onde esse pedido passa até chegar à bolsa?",
   "O **home broker** é o sistema da corretora, no site ou no aplicativo, que envia as suas ordens para a bolsa.\n\n"
   "**Plataforma de trading:** um programa mais completo, com gráficos, indicadores e o livro de ofertas.\n\n"
   "**Para começar:** o home broker costuma bastar. A plataforma ajuda quem opera com frequência.\n\n"
   "**Confira sempre:** se a cotação é em tempo real ou com atraso, quanto custa e se a corretora é autorizada.\n\n"
   "**Segurança:** use senha forte e verificação em duas etapas, e nunca passe a senha a ninguém.\n\n"
   "**Em uma frase:** a ferramenta leva a sua decisão até a bolsa, mas não decide por você.",
   E("O que é o home broker?", "O escritório do corretor|Um tipo de ação|O sistema da corretora para enviar ordens|Um imposto", 2, "Ele liga você à bolsa pela internet, por meio da corretora."),
   O("Coloque em ordem o caminho da ordem de compra até a bolsa.", "Você envia a ordem|A corretora repassa|A bolsa encontra um vendedor|O negócio é fechado", "Você nunca negocia direto na bolsa: a corretora faz a ponte."),
   V("Com uma plataforma cara, o lucro é certo.", False, "A ferramenta mostra informação. O resultado depende das decisões e do mercado."),
   W("Monte a dica de segurança.", "Senha|e código|não se passam|a ninguém.", "Nem ao suposto atendente da corretora."),
   E("A cotação do aplicativo está com 15 minutos de atraso. Qual é o risco?", "Decidir com um preço velho|Pagar menos imposto|Nenhum|Ganhar em dobro", 0, "O preço real já pode ser outro quando a ordem chega."),
   P("Ligue a ferramenta ao uso.", "Home broker=Enviar ordens simples|Plataforma=Gráficos e indicadores|Livro de ofertas=Ver quem quer comprar e vender", "Cada uma responde a uma necessidade."),
   C("Antes de abrir conta, confira se a corretora é ___.", "famosa|autorizada|barulhenta|parente", 1, "O site da CVM permite consultar quem tem autorização."),
   E("Um \"suporte\" liga e pede a sua senha para liberar um bônus. O que fazer?", "Passar só metade|Passar e trocar depois|Pedir o bônus antes|Desligar e procurar o canal oficial", 3, "Empresa séria não pede senha. O pedido já é o golpe."))
_l("ferr_ordens", "Ordens que trabalham por você", "🤖", "escudo", MED, "b3_stop_gain b3_tipos_ofertas oco_ordem cvm_daytrade",
   "Você entrou na operação e o telefone tocou. Quem cuida da saída enquanto você fala?",
   "Dá para deixar a saída **programada** antes de precisar dela.\n\n"
   "**Stop loss:** encerra a operação se o preço chegar à perda máxima que você aceitou.\n\n"
   "**Stop gain (alvo):** encerra quando o ganho planejado é atingido.\n\n"
   "**Ordem OCO:** junta as duas. Quando uma é executada, a outra é **cancelada**.\n\n"
   "**Alerta de preço:** só avisa. Não compra nem vende.\n\n"
   "**Um cuidado:** em queda muito brusca, o stop pode sair por um preço pior que o programado.\n\n"
   "**Em uma frase:** programe a saída quando estiver calmo, para não decidir no susto.",
   E("O que uma ordem OCO faz?", "Compra sem parar|Garante o lucro|Congela o preço|Cancela uma saída quando a outra é executada", 3, "Alvo e stop ficam ligados: só um deles vale no fim."),
   P("Ligue a ferramenta ao que ela faz.", "Stop loss=Limita a perda|Stop gain=Realiza o ganho planejado|Alerta=Apenas avisa", "Só as duas primeiras mexem na sua posição."),
   T("Compra em 10, com stop em 9 e alvo em 12. Toque onde o STOP é acionado.", G([10, 10.6, 11.2, 10.7, 10, 9.4, 9, 9.3, 9.8], "Preço depois da compra (exemplo).", [(2, 11.2, "acima"), (4, 10, "dir"), (6, 9, "abaixo")]), 2, "Em C o preço chega a 9, a perda máxima combinada."),
   V("Um alerta de preço vende a ação sozinho.", False, "Ele só manda o aviso. A decisão continua com você."),
   E("Compra em R$ 20, stop em R$ 19 e alvo em R$ 23. O preço foi direto a R$ 23. O que houve com o stop?", "Foi cancelado, se era uma OCO|Vendeu também|Virou compra|Dobrou", 0, "A posição já saiu no alvo, então a outra ordem perde a função."),
   W("Monte a regra da saída.", "Defina|a saída|antes|da entrada.", "Com o dinheiro em jogo, fica mais difícil pensar com calma."),
   E("Numa queda muito brusca, o stop pode...", "virar lucro|sair por um preço pior|sumir para sempre|ser pago pela bolsa", 1, "Entre um negócio e outro, o preço pode pular o valor programado."),
   C("Programar a saída ajuda a tirar a ___ da decisão.", "matemática|corretora|emoção|internet", 2, "A escolha foi feita antes, com a cabeça fria."))
_l("ferr_treino", "Simulador, diário e calculadora", "📒", "estrela", MED, "b3_simuladores b3_risco cvm_daytrade",
   "Piloto treina no simulador antes de voar. E antes de operar com dinheiro de verdade?",
   "Três ferramentas simples valem mais que qualquer indicador secreto.\n\n"
   "**Simulador:** treina com dinheiro virtual e preços de mercado. Mostra se o plano faz sentido.\n\n"
   "**Diário:** anote o motivo da entrada, o stop, o alvo, o resultado e como você se sentia.\n\n"
   "**Calculadora de posição:** diz **quanto** comprar. Divida a perda aceita pelo risco de cada ação.\n\n"
   "**Exemplo hipotético:** perda aceita de R$ 50 e risco de R$ 0,50 por ação: 100 ações.\n\n"
   "**O limite do simulador:** ele não reproduz o frio na barriga de arriscar o próprio dinheiro.\n\n"
   "**Em uma frase:** treine, anote e calcule antes de arriscar.",
   E("Para que serve o simulador?", "Adivinhar o futuro|Treinar sem arriscar dinheiro|Ganhar dinheiro virtual e sacar|Pagar imposto", 1, "Ele permite errar barato enquanto você aprende."),
   C("Perda aceita ÷ risco por ação = ___.", "imposto|lucro|quantidade de ações|taxa da corretora", 2, "É a conta que define o tamanho da posição."),
   E("Perda aceita de R$ 100. Entrada em R$ 10 e stop em R$ 9. Quantas ações?", "10|50|1.000|100", 3, "O risco é R$ 1 por ação: 100 ÷ 1 = 100."),
   W("Monte o hábito do bom trader.", "Anote|o motivo,|o resultado|e a emoção.", "O diário mostra erros que se repetem."),
   V("Quem vai bem no simulador com certeza vai bem com dinheiro real.", False, "Falta a pressão emocional, que muda as decisões."),
   M("O que vale anotar no diário?", "Por que entrei|Onde estava o stop|Como eu me sentia|O signo da empresa", [0, 1, 2], "Os três primeiros ajudam a revisar as decisões."),
   E("O diário de Téo mostra que ele perde quase sempre depois das 16h. O que isso oferece?", "Uma pista para mudar a rotina|Uma prova de azar|Um motivo para arriscar mais|Nada", 0, "Padrões assim só aparecem quando se anota."),
   O("Coloque em ordem o ciclo de melhora.", "Planejar|Operar no simulador|Anotar|Revisar e ajustar", "Depois da revisão, o ciclo recomeça melhor."))
_desafio("b3_plataforma b3_simuladores b3_stop_gain cvm_daytrade",
   E("Você quer sair sozinho no ganho OU na perda. Que ordem usa?", "Alerta|A mercado|OCO|Nenhuma existe", 2, "A OCO liga o alvo e o stop."),
   V("O home broker é oferecido pela corretora.", True, "É por ele que a sua ordem segue até a bolsa."),
   E("Manchete fictícia: \"Robô promete 10% ao mês sem risco\". O que pensar?", "Que é alerta de golpe|Que é a nova regra|Que o risco acabou|Que é da bolsa", 0, "Não existe ganho alto sem risco, com robô ou sem."),
   C("Perda aceita de R$ 200 e risco de R$ 2 por ação dão ___ ações.", "20|100|200|400", 1, "Perda aceita dividida pelo risco: 200 ÷ 2 = 100."),
   P("Ligue o problema à ferramenta.", "Não sei quanto comprar=Calculadora de posição|Repito os mesmos erros=Diário|Tenho medo de começar=Simulador", "Cada dúvida tem uma ferramenta simples."),
   O("Coloque em ordem a preparação de uma operação.", "Definir o stop|Calcular a quantidade|Enviar a ordem com stop e alvo|Anotar no diário", "A quantidade depende da distância até o stop."),
   E("Qual destes cuidados é de segurança?", "Usar tela grande|Trocar de indicador|Operar mais cedo|Ativar a verificação em duas etapas", 3, "Ela protege a conta mesmo se a senha vazar."),
   W("Monte o limite do simulador.", "Ele treina|a técnica,|mas não|o frio na barriga.", "Por isso se começa pequeno com dinheiro real."),
   M("O que o alerta de preço faz?", "Avisa no celular|Vende sozinho|Poupa você de olhar a tela o tempo todo|Garante o preço", [0, 2], "Alerta informa; ordem executa."),
   V("Uma cotação atrasada pode levar a uma decisão errada.", True, "O preço que você vê já não é o preço do mercado."))

# ================================================================== 3. métodos de análise
_u("ut_analise", "Métodos de análise", "🔬", "lupa", "#38D0E0", "Técnica, fundamentalista, fluxo e quantitativa: que pergunta cada uma responde.")
_l("ana_duas", "Gráfico ou empresa?", "⚖️", "balanca", INI, "b3_analise_tecnica b3_fundamentalista cvm_daytrade",
   "Dois amigos olham a mesma ação. Um abre o gráfico; o outro, o balanço da empresa. Quem está certo?",
   "Os dois podem estar: eles fazem **perguntas diferentes**.\n\n"
   "**Análise técnica:** estuda preço e volume no gráfico. Ajuda a pensar em **quando** entrar e sair.\n\n"
   "**Análise fundamentalista:** estuda lucro, dívida, setor e economia. Ajuda a pensar em **o que** comprar e quanto vale.\n\n"
   "**Quem costuma usar:** prazos curtos se apoiam mais no gráfico; prazos longos, nos fundamentos.\n\n"
   "**Dá para juntar:** no position, é comum escolher a empresa pelos fundamentos e o momento pelo gráfico.\n\n"
   "**Em uma frase:** fundamentos ajudam a escolher o quê; o gráfico ajuda a escolher quando.",
   E("O que a análise técnica estuda?", "Preço e volume no gráfico|O balanço da empresa|A vida do presidente|O clima", 0, "Ela procura padrões no comportamento do preço."),
   P("Ligue cada informação à análise que mais a usa.", "Suporte e resistência=Técnica|Lucro e dívida=Fundamentalista", "Uma olha o gráfico; a outra, a empresa."),
   W("Monte o resumo das duas.", "Fundamentos dizem|o quê;|o gráfico ajuda|no quando.", "É uma boa forma de lembrar a diferença."),
   E("Quem pretende ficar anos com uma ação deveria olhar mais...", "o gráfico de 1 minuto|a cor do logotipo|os fundamentos da empresa|os boatos", 2, "No longo prazo, pesa a saúde do negócio."),
   V("As duas análises podem ser usadas juntas.", True, "Muita gente escolhe a empresa por uma e o momento pela outra."),
   E("O lucro da empresa caiu por três anos seguidos. Quem percebe isso primeiro?", "Quem só olha candles|Quem segue memes|Ninguém|Quem lê os balanços", 3, "Essa informação está nos fundamentos."),
   C("Para um day trade de minutos, costuma pesar mais a análise ___.", "fundamentalista|técnica|contábil|jurídica", 1, "Em minutos, o balanço não muda; o preço, sim."),
   V("A análise técnica garante o próximo movimento do preço.", False, "Ela trabalha com probabilidades, e nunca com certeza."))
_l("ana_fluxo", "Tape reading: ler o fluxo", "🌊", "grafico", MED, "b3_tape b3_liquidez",
   "Imagine ver, ao vivo, cada pessoa que entra na fila para comprar ou vender. É isso que o tape reading faz.",
   "**Tape reading** é a leitura do **fluxo de ordens**: quem está comprando e vendendo agora, e com que força.\n\n"
   "**De onde vem o nome:** da fita de papel (*tape*) que imprimia os negócios antigamente.\n\n"
   "**O que se olha:** o livro de ofertas, com os pedidos à espera, e o histórico de negócios, com o que já foi fechado.\n\n"
   "**Agressão:** quem aceita o preço do outro para fechar na hora. Mais agressão de compra mostra pressa em comprar.\n\n"
   "**O cuidado:** ofertas podem ser retiradas a qualquer momento. O livro mostra intenção; o negócio fechado mostra fato.\n\n"
   "**Em uma frase:** tape reading é observar as ordens em tempo real para sentir a força de cada lado.",
   E("O que o tape reading observa?", "O balanço anual|O fluxo de ordens em tempo real|A previsão do tempo|O dividendo", 1, "Ele acompanha as ordens e os negócios do momento."),
   C("Quem aceita o preço do outro para fechar na hora está ___.", "esperando|cancelando|dormindo|agredindo", 3, "A agressão mostra pressa: a pessoa não quis esperar na fila."),
   P("Ligue a tela ao que ela mostra.", "Livro de ofertas=Pedidos à espera|Histórico de negócios=O que já foi fechado", "Um mostra intenção; o outro, fato."),
   V("Uma oferta grande no livro pode ser retirada antes de ser executada.", True, "Por isso ela sozinha não prova nada."),
   E("Aparecem muitas compras aceitando o preço do vendedor. O que isso sugere?", "Pressa de compradores|Falta de internet|Feriado|Fim da empresa", 0, "Compradores com pressa pressionam o preço para cima, pelo menos naquele momento."),
   W("Monte a diferença mais importante.", "Oferta|é intenção;|negócio fechado|é fato.", "Guardar isso evita cair em ofertas de fachada."),
   E("Em qual modalidade o tape reading é mais usado?", "Aposentadoria|Position|Operações bem curtas|Poupança", 2, "O fluxo muda em segundos, então serve melhor ao curtíssimo prazo."),
   O("Coloque em ordem a leitura do fluxo.", "Ver as ofertas dos dois lados|Observar quem agride|Ver se o preço responde|Decidir ou esperar", "Se o preço não responde à agressão, algo está segurando."))
_l("ana_quant", "Quantitativa: regras e números", "🧮", "grafico", AVA, "cvm_robos cvm_daytrade b3_simuladores",
   "\"Compre quando chover na terça.\" Dá para testar se isso funciona? Dá. E é assim que pensa a análise quantitativa.",
   "A **análise quantitativa** transforma uma ideia em **regra testável** e mede o resultado com dados.\n\n"
   "**Backtest:** aplicar a regra ao passado para ver como teria ido.\n\n"
   "**Robô (algoritmo):** programa que segue a regra sozinho. Ele não pensa: repete o que mandaram.\n\n"
   "**A armadilha:** ajustar tanto a regra ao passado que ela só funciona lá. É o **sobreajuste**.\n\n"
   "**O que diz a CVM:** não há estudos indicando que robôs deem mais lucro para pessoas físicas. Verifique o registro de quem oferece.\n\n"
   "**Em uma frase:** testar é ótimo, mas passado bom não garante futuro bom.",
   E("O que é um backtest?", "Um exame médico|Uma ordem de venda|Testar a regra com dados do passado|Um imposto antigo", 2, "Ele mostra como a regra teria se saído antes."),
   V("Se o backtest foi ótimo, o lucro futuro está garantido.", False, "O mercado muda, e a regra pode ter sido moldada ao passado."),
   C("Ajustar demais a regra ao passado se chama ___.", "sobreajuste|dividendo|corretagem|leilão", 0, "A regra decora o passado em vez de aprender com ele."),
   W("Monte a ideia da quantitativa.", "Transforme|a opinião|em regra|e teste.", "Sem regra clara, não há o que medir."),
   E("Qual destas é uma regra testável?", "Comprar quando parecer bom|Comprar se a média de 20 dias cruzar a de 50|Comprar com fé|Comprar o que o primo disse", 1, "Ela é clara: qualquer pessoa aplicaria do mesmo jeito."),
   E("Vão vender um robô \"que nunca perde\" para você. O que checar primeiro?", "A cor do site|O número de curtidas|Se tem desconto|O registro de quem oferece na CVM", 3, "Além disso, \"nunca perde\" já é um grande sinal de alerta."),
   P("Ligue o termo da análise quantitativa ao significado.", "Backtest=Teste no passado|Robô=Programa que segue regras|Sobreajuste=Regra decorada", "Os três aparecem em quase toda conversa sobre algoritmos."),
   V("Um robô de investimento segue as regras que alguém programou.", True, "Se a regra for ruim, ele erra depressa e sem cansar."))
_desafio("b3_analise_tecnica b3_fundamentalista b3_tape cvm_robos",
   P("Ligue a pergunta ao método.", "A empresa dá lucro?=Fundamentalista|O preço está num suporte?=Técnica|Quem está agredindo agora?=Tape reading|A regra funcionou antes?=Quantitativa", "Quatro métodos, quatro perguntas."),
   E("Manchete fictícia: \"Empresa triplica dívida em um ano\". Que método usa essa notícia?", "Tape reading|Fundamentalista|Só o gráfico de 5 minutos|Nenhum", 1, "Dívida é um fundamento da empresa."),
   V("No tape reading, o livro de ofertas mostra negócios já fechados.", False, "Ele mostra pedidos à espera. Os fechados ficam no histórico de negócios."),
   C("Testar uma regra com dados antigos é fazer um ___.", "leilão|desdobramento|aporte|backtest", 3, "É o primeiro filtro de uma ideia."),
   T("Uma regra compra no menor preço da figura. Toque nesse ponto.", G([7, 6, 5, 3, 4, 6, 7, 6, 8], "Preço ao longo do tempo (exemplo).", [(0, 7, "dir"), (3, 3, "abaixo"), (6, 7, "acima"), (8, 8, "esq")]), 1, "B é o fundo. No passado é fácil ver; na hora, ninguém sabe se já é o fundo."),
   E("Por que escolher um só método é uma limitação?", "Porque é proibido|Porque custa caro|Cada um deixa de ver algo|Porque todos dizem o mesmo", 2, "O gráfico não mostra dívida, e o balanço não mostra o momento."),
   M("Quais são dados da análise técnica?", "Preço|Volume|Topos e fundos|Folha de pagamento", [0, 1, 2], "A folha de pagamento é assunto dos fundamentos."),
   W("Monte o alerta sobre testes.", "Passado bom|não garante|futuro bom.", "Vale para backtest, robô e fundo de investimento."),
   O("Coloque em ordem a criação de uma regra.", "Ter uma ideia|Escrever a regra|Testar no passado|Testar no simulador", "Só depois disso se pensa em dinheiro real."),
   E("Dois métodos dão sinais opostos. O que costuma ser prudente?", "Escolher o que agrada mais|Operar em dobro|Esperar um sinal mais claro|Jogar moeda", 2, "Ficar de fora também é uma decisão."))

# ================================================================== 4. Wyckoff na prática
_u("ut_wyckoff2", "Richard Wyckoff na prática", "🕵️", "alvo", "#B07CFF", "Quem foi Wyckoff, as três leis em casos e a leitura de preço com volume.")
_l("wy_quem", "Quem foi Richard Wyckoff", "🎩", "estrela", INI, "wyckoff_bio wyckoff_metodo",
   "Nova York, início dos anos 1900. Um jovem observa os grandes investidores e anota tudo. Nasce um método usado até hoje.",
   "**Richard Wyckoff** (1873–1934) foi um investidor e editor americano. Trabalhou em Wall Street desde cedo e observou os grandes operadores de perto.\n\n"
   "**A revista:** em 1907 fundou uma publicação sobre o mercado, que depois se chamou *The Magazine of Wall Street*.\n\n"
   "**A ideia central:** o preço se move pela disputa entre compradores e vendedores, e o **volume** ajuda a ver quem está mais forte.\n\n"
   "**O objetivo dele:** ensinar o público a entender o que os grandes estavam fazendo.\n\n"
   "**Em uma frase:** Wyckoff ensinou a ler o preço e o volume como rastros dos grandes participantes.",
   E("Quem foi Richard Wyckoff?", "O inventor do computador|Um presidente americano|Um economista brasileiro|Um investidor e editor de Wall Street", 3, "Ele observou o mercado de perto e ensinou o público."),
   C("Wyckoff lia o preço junto com o ___.", "volume|horóscopo|dividendo|câmbio", 0, "O volume mostra a força por trás do movimento."),
   E("O que ele queria ensinar ao público?", "A imprimir dinheiro|A entender os rastros dos grandes participantes|A evitar bancos|A abrir jornais", 1, "Quem compra muito deixa marcas no preço e no volume."),
   V("O método de Wyckoff nasceu com os computadores.", False, "Ele é do início do século 20, quando os preços vinham numa fita de papel."),
   W("Monte a ideia central dele.", "O preço|se move|pela disputa|entre compra e venda.", "Tudo no método parte dessa disputa."),
   P("Ligue o dado ao que ele conta.", "Preço=Para onde foi|Volume=Com quanta força", "Um sem o outro conta metade da história."),
   E("Por que um grande investidor compra aos poucos?", "Por preguiça|Para não fazer o preço disparar contra ele|Porque a lei obriga|Para pagar mais", 1, "Uma compra enorme de uma vez empurraria o preço para cima."),
   V("Para Wyckoff, compras grandes deixam sinais no gráfico.", True, "O volume e o jeito como o preço reage são esses sinais."))
_l("wy_leis", "As três leis em ação", "⚖️", "balanca", MED, "b3_wyckoff_leis wyckoff_rankia wyckoff_metodo",
   "Você empurra um carro com toda a força e ele não anda. Algo está segurando. No gráfico, isso também acontece.",
   "Wyckoff resumiu o mercado em **três leis**.\n\n"
   "**1. Oferta e demanda:** mais gente querendo comprar, o preço sobe. Mais gente querendo vender, cai.\n\n"
   "**2. Causa e efeito:** quanto mais longa a preparação de lado, maior tende a ser o movimento depois.\n\n"
   "**3. Esforço e resultado:** o volume é o esforço; o avanço do preço é o resultado. Eles deveriam combinar.\n\n"
   "**Quando não combinam:** volume enorme e preço parado mostram que alguém está segurando o outro lado.\n\n"
   "**Em uma frase:** compare a força feita com a distância andada.",
   E("Volume enorme e preço quase parado. Que lei chama a atenção?", "Oferta e demanda|Esforço e resultado|Causa e efeito|Nenhuma", 1, "Muito esforço e pouco resultado: algo está segurando o preço."),
   P("Ligue a cena à lei.", "Empurrei muito e andou pouco=Esforço e resultado|Mola apertada por mais tempo salta mais=Causa e efeito|Cem compradores e um vendedor=Oferta e demanda", "As três cabem em cenas simples."),
   C("Para Wyckoff, uma lateralização longa é a ___ de um movimento maior.", "multa|prova|causa|data", 2, "O efeito é o movimento que vem depois."),
   V("As leis de Wyckoff dizem o dia exato em que o preço vai subir.", False, "Elas ajudam a interpretar. Não marcam data nem dão garantia."),
   E("O preço sobe bastante com volume crescente. O que isso mostra?", "Esforço e resultado combinando|Fraude|Fim da alta|Falta de compradores", 0, "A força feita aparece no avanço do preço."),
   W("Monte a terceira lei.", "O volume|é o esforço;|o avanço do preço|é o resultado.", "Quando os dois discordam, preste atenção."),
   E("O preço faz um novo topo, mas com volume bem menor. O que Wyckoff faria?", "Compraria tudo|Ignoraria|Festejaria|Desconfiaria da força da alta", 3, "O avanço veio com pouco esforço de compradores."),
   O("Coloque em ordem a leitura de um movimento.", "Ver o volume|Ver quanto o preço andou|Comparar os dois|Decidir se confia no movimento", "A comparação é o coração da terceira lei."))
_l("wy_ler", "Lendo um gráfico com Wyckoff", "🗺️", "grafico", AVA, "wyckoff_metodo wyckoff_rankia b3_breakout",
   "O preço caiu, andou de lado por semanas e, de repente, furou o fundo… e voltou. Armadilha ou queda de verdade?",
   "Use as fases como um **mapa** e o volume como **bússola**.\n\n"
   "**1. Onde estamos?** Depois de uma queda e andando de lado, pode ser acumulação. Depois de uma alta, distribuição.\n\n"
   "**2. A falsa quebra:** no **spring**, o preço fura o suporte e volta para dentro da faixa.\n\n"
   "**3. A confirmação:** a saída da faixa com volume maior é mais convincente.\n\n"
   "**4. O plano:** defina antes o ponto em que a leitura está errada. É ali que fica o stop.\n\n"
   "**O cuidado:** só se tem certeza da fase depois que ela termina.\n\n"
   "**Em uma frase:** fase dá o contexto, volume confirma e stop protege.",
   T("Toque no ponto do SPRING: a falsa quebra do suporte.", G([9, 7, 5, 6.5, 5.2, 6.4, 4.2, 6, 7.5, 9], "Queda, lateralização e saída (exemplo). O suporte está perto de 5.", [(2, 5, "abaixo"), (5, 6.4, "acima"), (6, 4.2, "abaixo"), (9, 9, "esq")]), 2, "Em C o preço fura o suporte e logo volta para dentro da faixa."),
   E("O preço andou de lado depois de uma longa ALTA. Que fase pode ser?", "Distribuição|Acumulação|Abertura|Feriado", 0, "Depois da alta, a lateralização pode esconder vendas graduais."),
   V("Durante a lateralização, já dá para ter certeza de qual fase é.", False, "A certeza só vem depois da saída da faixa. Antes, é hipótese."),
   C("A saída da faixa convence mais quando o volume ___.", "some|para|aumenta|é secreto", 2, "O volume maior mostra participação no movimento."),
   E("Onde faz sentido colocar o stop de quem compra depois de um spring?", "Em lugar nenhum|Acima do topo|No preço de compra|Abaixo do ponto mais baixo do spring", 3, "Se o preço passar dali, a leitura de falsa quebra estava errada."),
   W("Monte o resumo da leitura.", "A fase dá contexto,|o volume confirma|e o stop|protege.", "Os três juntos evitam operar só pelo desenho."),
   E("O preço furou o suporte com volume alto e continuou caindo. O que foi?", "Um spring perfeito|Uma quebra de verdade|Uma acumulação garantida|Um erro da bolsa", 1, "No spring, o preço volta depressa para a faixa. Aqui, não voltou."),
   O("Coloque em ordem a acumulação que dá certo.", "Queda forte|Preço anda de lado|Falsa quebra do suporte|Saída para cima com volume", "É o roteiro clássico, mas nem todo gráfico o segue."))
_desafio("wyckoff_metodo wyckoff_rankia b3_wyckoff_leis",
   E("Manchete fictícia: \"Ação negocia volume recorde e fecha no mesmo preço\". O que chama a atenção?", "Nada|A cor do gráfico|Muito esforço sem resultado|O feriado", 2, "Alguém absorveu toda aquela força."),
   P("Ligue o momento à fase provável.", "De lado depois da queda=Acumulação|De lado depois da alta=Distribuição", "O que veio antes dá o contexto."),
   V("O spring é uma quebra para baixo que volta depressa.", True, "Ele engana quem vende na quebra."),
   C("Na lei de causa e efeito, a lateralização é a causa e o ___ é o efeito.", "movimento seguinte|imposto|dividendo|horário", 0, "Quanto maior a causa, maior tende a ser o efeito."),
   E("Por que grandes participantes gostam de mercado de lado?", "Porque é proibido operar|Porque dá sono|Porque não há taxa|Porque conseguem comprar sem chamar atenção", 3, "Eles precisam de tempo para montar posições grandes."),
   T("Toque onde a saída da lateralização se CONFIRMA.", G([8, 6, 5, 6, 5.1, 6.1, 5.3, 7.4, 9], "Queda, lateralização entre 5 e 6 e saída (exemplo).", [(1, 6, "dir"), (3, 6, "acima"), (6, 5.3, "abaixo"), (7, 7.4, "esq")]), 3, "Em D o preço passa com folga do teto da faixa."),
   M("O que ajuda a confiar numa saída da faixa?", "Volume maior|Preço que não volta logo|Contexto da fase|Boato no grupo", [0, 1, 2], "Boato não aparece no gráfico."),
   W("Monte o cuidado com o método.", "Wyckoff|é um mapa,|e não|uma garantia.", "O mercado nem sempre segue o roteiro."),
   E("Em que ano Wyckoff fundou sua revista sobre o mercado?", "1500|1907|1985|2010", 1, "Foi em 1907, muito antes dos gráficos no computador."),
   O("Coloque em ordem as quatro fases do ciclo.", "Preparação de compra|Subida|Preparação de venda|Descida", "São a acumulação, a alta, a distribuição e a baixa."))

# ================================================================== 5. Ondas de Elliott
_IMPULSO = [1, 3, 2, 6, 4.5, 8, 6, 7, 5]
_ONDAS = "Preço ao longo do tempo (exemplo): cinco ondas para cima e três de correção."
_u("ut_elliott", "Ondas de Elliott", "🌊", "grafico", "#5B8CFF", "O desenho de 5 ondas a favor e 3 contra, as três regras e os limites do método.")
_l("ell_ondas", "Cinco para lá, três para cá", "🌊", "grafico", MED, "xtb_elliott suno_elliott",
   "A maré sobe em ondas: avança, recua um pouco, avança mais. E se o preço fizesse o mesmo?",
   "Nos anos 1930, o contador **Ralph Nelson Elliott** notou que os preços pareciam andar em **ondas** que se repetiam.\n\n"
   "**O impulso:** cinco ondas a favor da tendência. As ondas **1, 3 e 5** avançam; a **2** e a **4** recuam.\n\n"
   "**A correção:** depois vêm três ondas contra, chamadas **A, B e C**.\n\n"
   "**Dentro de cada onda** há ondas menores, com o mesmo desenho.\n\n"
   "**Por que aconteceria:** otimismo e medo se alternam na multidão.\n\n"
   "**Em uma frase:** cinco ondas a favor e três de correção formam o ciclo básico de Elliott.",
   E("Quantas ondas tem o impulso, segundo Elliott?", "Duas|Cinco|Oito|Doze", 1, "São cinco: três avançam e duas recuam."),
   T("Toque no FIM da terceira onda, o topo do meio.", G(_IMPULSO, _ONDAS, [(1, 3, "acima"), (3, 6, "acima"), (5, 8, "acima"), (8, 5, "abaixo")]), 1, "O primeiro topo é o fim da onda 1; o segundo, em B, é o da onda 3."),
   C("Depois das cinco ondas, vem a correção com ___ ondas.", "nenhuma|sete|três|cem", 2, "Elas são chamadas de A, B e C."),
   W("Monte o ciclo de Elliott.", "Cinco ondas|a favor|e três|de correção.", "Oito ondas completam o ciclo básico."),
   P("Ligue as ondas ao papel no impulso.", "1, 3 e 5=Avançam|2 e 4=Recuam", "Mesmo numa alta há pausas pelo caminho."),
   V("Elliott era contador e estudou os mercados nos anos 1930.", True, "Ele percebeu desenhos que se repetiam nos preços."),
   E("O que explicaria as ondas, na visão dele?", "A posição da Lua|O feriado bancário|A cor dos gráficos|O humor da multidão, que alterna otimismo e medo", 3, "O padrão viria do comportamento das pessoas em grupo."),
   E("Numa ALTA, o que a onda 2 faz?", "Recua um pouco|Sobe mais que todas|Encerra o ciclo|Some do gráfico", 0, "É a primeira pausa depois do avanço inicial."))
_l("ell_regras", "As três regras", "📏", "balanca", AVA, "xtb_elliott suno_elliott ebc_elliott",
   "Qualquer um consegue desenhar ondas num gráfico. Como saber se a contagem é válida? Existem três regras.",
   "Se uma destas regras for quebrada, a contagem está **errada** e precisa ser refeita.\n\n"
   "**Regra 1:** a onda **2** nunca passa do início da onda 1.\n\n"
   "**Regra 2:** a onda **3** nunca é a menor entre a 1, a 3 e a 5.\n\n"
   "**Regra 3:** a onda **4** não entra na área de preço da onda 1.\n\n"
   "**O que costuma ocorrer, sem ser regra:** a onda 3 é muitas vezes a mais longa, e as correções param perto de proporções de **Fibonacci**.\n\n"
   "**Na prática:** as regras servem para **descartar** contagens. Elas não provam que a restante está certa.\n\n"
   "**Em uma frase:** regra quebrada, contagem descartada.",
   C("A onda 3 nunca pode ser a ___ entre a 1, a 3 e a 5.", "mais longa|primeira|última|mais curta", 3, "Se ela for a mais curta, a contagem está errada."),
   E("A onda 2 caiu abaixo do início da onda 1. O que concluir?", "Está tudo certo|A onda 5 começou|A contagem está errada|O preço vai dobrar", 2, "A primeira regra foi quebrada."),
   T("Toque no fundo da QUARTA onda, que não pode entrar na área da primeira.", G(_IMPULSO, _ONDAS, [(2, 2, "abaixo"), (4, 4.5, "abaixo"), (6, 6, "abaixo"), (8, 5, "abaixo")]), 1, "Em B o preço para em 4,5, acima do topo da onda 1, que foi 3."),
   P("Ligue a onda à regra.", "Onda 2=Não passa do início da 1|Onda 3=Nunca é a menor|Onda 4=Não invade a área da 1", "São as três regras que toda contagem precisa respeitar."),
   V("A onda 3 costuma ser a mais longa, mas isso não é uma regra.", True, "A regra só proíbe que ela seja a menor."),
   W("Monte o uso das regras.", "Quebrou|uma regra?|Refaça|a contagem.", "Insistir na contagem errada é o erro mais comum."),
   E("A onda 1 foi de 10 a 14. A onda 4 caiu até 13. E agora?", "A contagem foi invalidada|Nada muda|A onda 4 virou 5|É hora de dobrar a aposta", 0, "O 13 está dentro da área da onda 1, que vai de 10 a 14."),
   V("Respeitar as três regras prova que a contagem está certa.", False, "Elas só eliminam as contagens impossíveis. Pode sobrar mais de uma."))
_l("ell_usar", "Guia, não bola de cristal", "🔮", "escudo", AVA, "ebc_elliott suno_elliott b3_stop",
   "Dois especialistas olham o mesmo gráfico. Um conta a onda 3; o outro, a onda 5. Os dois têm certeza. E você?",
   "A maior crítica ao método é ser **subjetivo**: pessoas diferentes contam ondas diferentes no mesmo gráfico.\n\n"
   "**O que ele oferece:** um mapa de cenários e um ponto claro que diz \"eu estava errado\".\n\n"
   "**O que ele não oferece:** certeza, data ou garantia de lucro.\n\n"
   "**Como usar:** monte um cenário principal e um alternativo, e confirme com tendência, suporte e volume.\n\n"
   "**O stop vem da regra:** se a contagem morre em certo preço, é ali que a ideia acaba.\n\n"
   "**Em uma frase:** use as ondas para organizar cenários, e não para adivinhar o futuro.",
   E("Qual é a principal crítica às Ondas de Elliott?", "A contagem é subjetiva|São proibidas|Só funcionam à noite|Usam cores demais", 0, "Duas pessoas podem contar o mesmo gráfico de formas diferentes."),
   W("Monte o jeito certo de usar.", "Pense|em cenários,|e não|em certezas.", "Um cenário pode ser trocado; uma certeza prende você."),
   E("Como as regras ajudam a colocar o stop?", "Não ajudam|Mostram o dia da alta|Mostram o preço em que a contagem deixa de valer|Eliminam o risco", 2, "Se a contagem acabou, o motivo da operação também acabou."),
   V("Vale ter um cenário alternativo quando se usa Elliott.", True, "Como a leitura é subjetiva, o plano B evita teimosia."),
   M("Com o que vale confirmar a contagem?", "Tendência|Volume|Suporte e resistência|Palpite do vizinho", [0, 1, 2], "Sinais que concordam dão mais apoio à leitura."),
   E("O preço quebrou a sua contagem. Qual é a atitude correta?", "Mudar as regras|Esperar para sempre|Dobrar a posição|Aceitar o erro e sair pelo stop", 3, "O método já avisou onde a ideia estaria errada."),
   C("Elliott é um guia, e não uma ___ de cristal.", "taça|bola|mesa|porta", 1, "Ele organiza possibilidades, mas não vê o futuro."),
   O("Coloque em ordem o uso prudente das ondas.", "Contar as ondas|Checar as três regras|Confirmar com outros sinais|Definir o stop", "Só depois disso se pensa em entrar."))
_desafio("xtb_elliott suno_elliott ebc_elliott",
   T("Toque no topo que encerra o IMPULSO de cinco ondas.", G(_IMPULSO, _ONDAS, [(1, 3, "acima"), (3, 6, "acima"), (5, 8, "acima"), (7, 7, "acima")]), 2, "Em C termina a onda 5. Depois dela começa a correção."),
   E("Quantas ondas tem o ciclo completo, com a correção?", "Três|Cinco|Seis|Oito", 3, "Cinco do impulso mais três da correção."),
   V("Na correção, as ondas se chamam A, B e C.", True, "No impulso são números; na correção, letras."),
   E("Manchete fictícia: \"Método das ondas acerta 100% das vezes\". O que pensar?", "É exagero: o método trabalha com cenários|É a regra 4|É verdade comprovada|É aviso da bolsa", 0, "Nenhum método acerta sempre."),
   C("A onda 4 não pode entrar na área da onda ___.", "3|1|5|B", 1, "É a terceira regra da contagem."),
   E("As ondas 1, 3 e 5 medem 4, 2 e 3 pontos. A contagem é válida?", "Sim, é perfeita|Só às segundas|Não: a onda 3 é a menor|Só se o volume cair", 2, "Com 2 pontos, a onda 3 é a menor das três, e isso é proibido."),
   P("Ligue a pessoa à ideia dela.", "Elliott=Ondas de 5 e 3|Wyckoff=Preço, volume e fases", "Os dois tentaram ler o comportamento da multidão."),
   W("Monte a primeira regra.", "A onda dois|não passa|do início|da onda um.", "Se passar, não houve impulso: refaça a contagem."),
   M("O que é verdade sobre o método?", "É subjetivo|Ajuda a montar cenários|Garante a data da virada|Tem regras que eliminam contagens", [0, 1, 3], "Garantia de data não existe em método nenhum."),
   E("Depois de cinco ondas de alta completas, o que Elliott esperaria?", "Outra alta sem pausa|O fechamento da bolsa|Uma correção em três ondas|Nada, nunca mais", 2, "É a parte A, B e C do ciclo."))

# ================================================================== 6. psicologia emocional
_u("ut_emocoes", "Psicologia emocional", "🧘", "escudo", "#FF7AB6", "Medo, ganância, FOMO, revanche e os hábitos que protegem você de você mesmo.")
_l("emo_medo", "Medo e ganância", "🎭", "balanca", INI, "cvm_daytrade cvm_vieses",
   "O preço sobe um pouquinho e a mão coça para vender. Cai bastante e… você espera. Por que fazemos o contrário do plano?",
   "Duas emoções comandam boa parte dos erros.\n\n"
   "**Medo:** faz sair cedo do que vai bem, ou travar e não entrar quando o plano manda.\n\n"
   "**Ganância:** faz tirar o alvo do lugar, aumentar a posição e querer sempre mais.\n\n"
   "**O padrão mais comum:** realizar o ganho depressa e segurar a perda. A CVM alerta que ficar preso à operação perdedora aumenta o prejuízo.\n\n"
   "**No corpo:** coração acelerado, respiração curta, vontade de decidir já. São sinais de pausa.\n\n"
   "**O antídoto:** regras escritas antes e um tamanho de posição que deixe você dormir.\n\n"
   "**Em uma frase:** se a emoção está alta, a posição está grande ou o plano está faltando.",
   P("Ligue a emoção à atitude.", "Medo=Vender cedo o que ia bem|Ganância=Tirar o alvo para querer mais", "As duas tiram você do plano, cada uma para um lado."),
   E("Segundo a CVM, o que acontece com quem não aceita a perda e segura a operação ruim?", "Ganha um bônus|O prejuízo pode crescer|A bolsa devolve|Nada muda", 1, "Adiar a decisão dá tempo para a perda aumentar."),
   V("Sentir medo ao operar é sinal de que a pessoa é fraca.", False, "Todo mundo sente. O que muda é ter um plano para quando ele aparecer."),
   E("Você não consegue dormir pensando na operação. O que isso sugere?", "Que vai dar lucro|Que falta café|Que o mercado errou|Que a posição está grande demais", 3, "Reduzir o tamanho costuma devolver a calma e a clareza."),
   W("Monte o antídoto.", "Decida|com calma|e obedeça|sob pressão.", "O plano é um recado do seu eu calmo para o seu eu nervoso."),
   C("Tirar o alvo do lugar para ganhar mais é sinal de ___.", "ganância|disciplina|estudo|paciência", 0, "O alvo foi definido com calma. Mudá-lo na empolgação quebra o plano."),
   M("Quais são sinais de que é hora de uma pausa?", "Coração acelerado|Vontade de decidir já|Plano sendo seguido|Raiva do mercado", [0, 1, 3], "Seguir o plano é bom sinal. Os outros pedem uma volta e um copo d'água."),
   E("Nina vende com ganho de R$ 10 e segura perdas de R$ 100. O que tende a acontecer?", "Ela enriquece|Ela empata|Uma perda apaga vários ganhos|A corretora paga a diferença", 2, "São necessários dez ganhos para cobrir uma única perda."))
_l("emo_fomo", "FOMO e revanche", "🏃", "alvo", MED, "cvm_vieses cvm_vieses_consumidor cvm_daytrade",
   "O grupo inteiro comemora um ganho, e você ficou de fora. Dá vontade de entrar agora, a qualquer preço, não dá?",
   "**FOMO** é o medo de ficar de fora. Ele empurra para entrar **tarde** e sem plano, porque os outros estão ganhando.\n\n"
   "**Revanche** é operar com raiva para recuperar uma perda. Costuma vir com posição maior e menos critério.\n\n"
   "**O que os dois têm em comum:** a decisão nasce da emoção, e não do gráfico nem do plano.\n\n"
   "**Defesas simples:** limite de perda por dia, pausa obrigatória depois de perder e uma pergunta: \"eu faria isto se ninguém tivesse me contado?\"\n\n"
   "**Lembre:** a bolsa abre de novo amanhã. Sempre haverá outra oportunidade.\n\n"
   "**Em uma frase:** se a pressa é grande, a decisão pode esperar.",
   E("O que é FOMO?", "Um indicador técnico|Um tipo de ordem|Medo de ficar de fora|Uma taxa", 2, "Ele faz a pessoa entrar só porque os outros estão ganhando."),
   E("Depois de perder R$ 200, Igor dobra a posição para \"se vingar do mercado\". Que armadilha é essa?", "Revanche|Diversificação|Paciência|Position", 0, "O mercado não sabe que ele perdeu. Só o risco aumentou."),
   C("Quem entra por FOMO costuma entrar ___.", "cedo|barato|sempre certo|tarde", 3, "Quando todo mundo comenta, boa parte do movimento já aconteceu."),
   V("Um limite de perda diário ajuda contra a revanche.", True, "Ele encerra o dia antes que a raiva decida por você."),
   W("Monte a pergunta que freia o FOMO.", "Eu faria isto|se ninguém|tivesse|me contado?", "Se a resposta for não, a ideia não é sua."),
   E("Você perdeu a alta de hoje. Qual pensamento ajuda mais?", "Preciso entrar já|Amanhã a bolsa abre de novo|Nunca mais terei chance|Vou pedir emprestado", 1, "Oportunidades se repetem; dinheiro perdido no impulso, não."),
   P("Ligue a frase à armadilha.", "Todo mundo está ganhando, menos eu=FOMO|Vou recuperar tudo agora=Revanche", "Reconhecer a frase na própria cabeça já é meio caminho."),
   O("Coloque em ordem o que fazer depois de atingir a perda do dia.", "Parar de operar|Fechar a plataforma|Anotar o que houve|Voltar outro dia", "Continuar olhando a tela só alimenta a vontade de voltar."))
_l("emo_disciplina", "Disciplina se treina", "🏋️", "estrela", MED, "cvm_daytrade cvm_vieses b3_risco",
   "Atleta não decide se treina todo dia: ele tem uma rotina. E se o trader fizesse o mesmo?",
   "Disciplina não é força de vontade. É **rotina** que tira decisões da hora do nervosismo.\n\n"
   "**Antes:** lista de checagem com motivo, stop, alvo e tamanho.\n\n"
   "**Durante:** não mexer no stop para pior.\n\n"
   "**Depois:** anotar no diário, inclusive o que sentiu.\n\n"
   "**Cuidado com o excesso de confiança:** a CVM o lista entre os vieses do investidor. Depois de alguns ganhos, a pessoa se acha melhor do que é e relaxa no risco.\n\n"
   "**Avalie o processo:** seguir o plano e perder é aceitável. Quebrar o plano e ganhar é perigoso.\n\n"
   "**Em uma frase:** julgue as suas decisões, e não só o resultado do dia.",
   E("O que é disciplina, na prática?", "Nunca perder|Ter uma rotina que você segue|Operar todos os dias|Não sentir nada", 1, "A rotina decide por você nas horas difíceis."),
   V("Quebrar o plano e ganhar dinheiro é um bom sinal.", False, "A sorte premiou um mau hábito, e ele vai se repetir."),
   O("Coloque em ordem a rotina de uma operação.", "Preencher a lista de checagem|Entrar com stop|Respeitar o plano|Anotar no diário", "Antes, durante e depois: cada etapa protege a seguinte."),
   C("Depois de muitos acertos seguidos, cuidado com o excesso de ___.", "sono|estudo|taxas|confiança", 3, "Ele leva a arriscar mais e a conferir menos."),
   E("Duda seguiu o plano e perdeu. O que deve concluir?", "Que o plano é inútil|Que deve dobrar|Que uma perda faz parte e vale revisar com mais casos|Que tem azar", 2, "Uma operação só não diz se o plano funciona."),
   W("Monte a regra do stop.", "O stop|pode proteger mais,|mas nunca|proteger menos.", "Afastá-lo transforma uma perda pequena em grande."),
   M("O que cabe na lista de checagem?", "Motivo da entrada|Stop e alvo|Tamanho da posição|Opinião do grupo", [0, 1, 2], "Se faltar um dos três, a operação ainda não está pronta."),
   E("Por que decidir antes funciona melhor?", "Você está calmo e pensa com clareza|O preço fica parado|A bolsa recomenda|O imposto cai", 0, "Com dinheiro em jogo, a emoção entra na conversa."))
_desafio("cvm_daytrade cvm_vieses cvm_vieses_consumidor",
   E("Manchete fictícia: \"Ação sobe 300% e vira febre nas redes\". Que armadilha ronda quem entra agora?", "Backtest|FOMO|Gap|Revanche", 1, "A vontade nasce de ver os outros ganhando."),
   P("Ligue a cena à emoção.", "Vendi correndo no primeiro centavo=Medo|Tirei o alvo, quero o dobro=Ganância|Vou descontar a perda de ontem=Revanche", "Dar nome à emoção ajuda a não obedecer a ela."),
   V("Uma decisão boa pode terminar em prejuízo.", True, "O resultado de uma só operação também depende da sorte."),
   C("Depois de atingir o limite de perda do dia, o melhor é ___.", "dobrar a aposta|culpar o mercado|parar|pedir crédito", 2, "O limite só funciona quando é obedecido."),
   E("Cinco ganhos seguidos, e Leo triplica o risco. Que viés é esse?", "Excesso de confiança|Aversão à perda|Medo|Paciência", 0, "Os acertos recentes fizeram o risco parecer menor."),
   W("Monte o lembrete do dia ruim.", "A bolsa|abre de novo|amanhã;|descanse hoje.", "Descansar também faz parte da estratégia."),
   E("O que vale mais ao revisar o mês?", "Só o saldo final|A opinião dos amigos|O maior ganho|Se você seguiu o plano", 3, "O processo é o que dá para repetir e melhorar."),
   O("Coloque em ordem a reação a uma emoção forte.", "Perceber o sinal no corpo|Fazer uma pausa|Reler o plano|Decidir", "A pausa separa o impulso da decisão."),
   M("Quais hábitos protegem você?", "Diário|Limite de perda diário|Dormir com posição enorme|Lista de checagem", [0, 1, 3], "Posição enorme é convite para o medo."),
   E("Ver só notícias que confirmam a sua compra é...", "análise completa|se enganar com cuidado|uma regra da CVM|diversificar", 1, "É o viés de confirmação: os avisos contrários ficam de fora."))

# ================================================================== 7. impostos
_u("ut_tributos", "Impostos do trader", "🧾", "balanca", "#F7C84A", "Alíquotas, isenção, prejuízo e DARF: como funciona o imposto na bolsa.")
_l("trib_aliquotas", "Quanto se paga", "🧾", "balanca", MED, "rf_bolsa rf_calculo rf_deducoes",
   "Você vendeu com lucro. Parabéns! Uma parte é do governo. Quanto? Depende de quanto tempo a operação durou.",
   "Na bolsa, o imposto é sobre o **ganho líquido**: o lucro depois dos custos.\n\n"
   "**Operações comuns** (compra e venda em dias diferentes): **15%**.\n\n"
   "**Day trade** (compra e venda no mesmo dia): **20%**.\n\n"
   "**Os custos entram na conta:** corretagem e taxas da bolsa diminuem o ganho e, assim, o imposto.\n\n"
   "**Exemplo hipotético:** lucro de R$ 1.000 em day trade, já sem custos: R$ 200 de imposto.\n\n"
   "**Atenção:** as regras podem mudar. Confira a página da Receita Federal antes de pagar.\n\n"
   "**Em uma frase:** 15% no comum e 20% no day trade, sempre sobre o ganho.",
   P("Ligue a operação à alíquota.", "Vendeu em outro dia=15% do ganho|Vendeu no mesmo dia=20% do ganho", "O day trade paga mais."),
   C("O imposto da bolsa é calculado sobre o ___.", "valor da compra|saldo da conta|salário|ganho líquido", 3, "Sem ganho, não há imposto sobre a operação."),
   E("Lucro líquido de R$ 1.000 em day trade. Qual é o imposto?", "R$ 200 de imposto|R$ 150 de imposto|R$ 1.000 de imposto|R$ 20 de imposto", 0, "20% de 1.000 são R$ 200."),
   V("Corretagem e taxas podem ser descontadas do ganho antes do imposto.", True, "O imposto incide sobre o que sobrou depois dos custos."),
   E("Ganho de R$ 500, com R$ 20 de custos. Sobre quanto se calcula o imposto?", "R$ 520|R$ 480|R$ 500|R$ 20", 1, "São 500 − 20 = R$ 480 de ganho líquido."),
   W("Monte a regra do trader.", "Quinze no comum,|vinte|no day trade,|sempre sobre o ganho.", "É o resumo das duas alíquotas."),
   E("Ana comprou na segunda e vendeu na terça. Que alíquota se aplica ao ganho?", "Nenhuma alíquota|20% do ganho|15% do ganho|50% do ganho", 2, "Os dias são diferentes, então é operação comum."),
   V("As regras de imposto sobre a bolsa são fixas para sempre.", False, "Elas podem mudar. A Receita Federal publica as que valem agora."))
_l("trib_isencao", "A isenção dos R$ 20 mil", "🎟️", "cofre", MED, "rf_isencoes rf_bolsa",
   "Bia vendeu R$ 15 mil em ações no mês, com lucro, e não pagou imposto. Gui vendeu R$ 25 mil e pagou. Por quê?",
   "Existe uma **isenção** para quem vende pouco no mês.\n\n"
   "**A regra:** se o total de **vendas** de ações no mês for de até **R$ 20 mil**, o ganho em operações comuns é isento.\n\n"
   "**A pegadinha:** o limite olha o total **vendido**, e não o lucro.\n\n"
   "**Não vale para:** day trade, ETFs de ações e fundos imobiliários.\n\n"
   "**Exemplo hipotético:** vendeu R$ 21 mil e lucrou R$ 300? Passou do limite: o ganho é tributado.\n\n"
   "**Isento não é invisível:** o ganho isento também pode precisar ir na declaração anual.\n\n"
   "**Em uma frase:** até R$ 20 mil em vendas de ações no mês, o ganho comum é isento.",
   E("O limite de R$ 20 mil olha para...", "o lucro do mês|o saldo na corretora|o total de vendas de ações no mês|o salário", 2, "É a confusão mais comum: vale o total vendido."),
   V("A isenção dos R$ 20 mil vale para day trade.", False, "O day trade é tributado, seja qual for o valor vendido."),
   E("Vendas de ações de R$ 25 mil no mês, com lucro de R$ 500, sem day trade. O ganho é...", "isento|tributado|proibido|devolvido", 1, "As vendas passaram de R$ 20 mil, então o ganho paga imposto."),
   M("Onde a isenção dos R$ 20 mil NÃO vale?", "Lucro em day trade|ETF de ações|Fundo imobiliário|Venda comum de R$ 5 mil em ações", [0, 1, 2], "A venda comum de ações dentro do limite é justamente o caso isento."),
   C("Vendas de ações de até R$ ___ mil no mês deixam o ganho comum isento.", "20|2|100|200", 0, "O limite vale para cada mês."),
   W("Monte o alerta da pegadinha.", "O que conta é|o total vendido,|e não|o lucro.", "Lucro pequeno com venda grande também paga."),
   E("Gui vendeu R$ 12 mil em ações em maio e R$ 12 mil em junho. Ele passou do limite?", "Sim, a soma dá R$ 24 mil|Sim, todo mês|Só em junho|Não, a conta é feita mês a mês", 3, "Cada mês começa do zero, e nos dois ele ficou abaixo de R$ 20 mil."),
   P("Ligue o caso ao resultado.", "R$ 12 mil vendidos em ações, operação comum=Ganho isento|R$ 12 mil vendidos em day trade=Ganho tributado", "O mesmo valor, com regras diferentes."))
_l("trib_prejuizo", "Prejuízo que vira desconto", "♻️", "cofre", AVA, "rf_compensacoes rf_retencoes",
   "Em março, perda de R$ 1.000. Em abril, ganho de R$ 1.500. Você paga imposto sobre quanto?",
   "Uma perda pode **diminuir** o imposto dos ganhos seguintes. É a **compensação**.\n\n"
   "**Como funciona:** o prejuízo é descontado de ganhos do mesmo mês ou de meses **seguintes**. Nunca dos anteriores.\n\n"
   "**Cada um no seu lugar:** perda de day trade só compensa ganho de day trade; perda comum, ganho comum.\n\n"
   "**No exemplo:** 1.500 − 1.000 = R$ 500. O imposto é sobre os R$ 500.\n\n"
   "**O dedo-duro:** a corretora retém uma pequena parte na fonte: **1%** do ganho no day trade e **0,005%** das vendas comuns. Esse valor é descontado do imposto devido.\n\n"
   "**Em uma frase:** guarde o registro das perdas, porque elas valem desconto.",
   E("Perda comum de R$ 1.000 em março e ganho comum tributável de R$ 1.500 em abril. O imposto é sobre...", "R$ 1.500|R$ 2.500|R$ 1.000|R$ 500", 3, "A perda anterior é descontada: 1.500 − 1.000."),
   V("Perda de day trade pode ser descontada de ganho em operação comum.", False, "Perda de day trade só compensa ganho de day trade."),
   C("O prejuízo compensa ganhos do mesmo mês ou de meses ___.", "seguintes|anteriores|bissextos|sem vendas", 0, "Para os meses anteriores não vale."),
   P("Ligue a retenção na fonte à operação.", "Ganho em day trade=1% do ganho|Venda em operação comum=0,005% da venda", "São valores pequenos, que avisam a Receita da operação."),
   E("Para que serve o imposto já retido na fonte?", "Para nada|Vira multa|É descontado do imposto devido|Vai para o vendedor", 2, "Ele é um adiantamento do que você pagaria."),
   W("Monte a regra da compensação.", "Perda de day trade|com ganho de day trade;|perda comum|com ganho comum.", "Cada perda só conversa com o seu próprio tipo."),
   E("Por que anotar as perdas de cada mês?", "Para reclamar|Para poder descontá-las depois|Para receber de volta da bolsa|Porque dá sorte", 1, "Sem o controle, você pode pagar imposto a mais."),
   V("Um prejuízo em maio pode reduzir o imposto do ganho de abril.", False, "A compensação só vale para a frente."))
_l("trib_darf", "DARF e declaração", "📅", "predio", AVA, "rf_calculo rf_bolsa rf_deducoes",
   "A corretora não paga o imposto por você. Então quem paga, como e até quando?",
   "O imposto da bolsa é **responsabilidade sua**, mês a mês.\n\n"
   "**O documento:** o **DARF**, com o código **6015** para a pessoa física.\n\n"
   "**O prazo:** até o **último dia útil do mês seguinte** ao da venda com ganho.\n\n"
   "**O passo a passo:** somar os ganhos do mês, descontar custos e perdas, aplicar a alíquota, tirar o que já foi retido e pagar.\n\n"
   "**Atrasou?** Há multa e juros.\n\n"
   "**Na declaração anual:** as operações também precisam ser informadas. Quem teve ganho em day trade precisa declarar.\n\n"
   "**Em uma frase:** teve ganho tributado no mês, pague o DARF até o fim do mês seguinte.",
   E("Quem é responsável por pagar o imposto do ganho na bolsa?", "A bolsa|A empresa da ação|O próprio investidor|O gerente", 2, "A corretora só retém uma parte pequena. O resto é com você."),
   C("O documento usado para pagar é o ___.", "RG|DARF 6015|CEP|boleto da corretora", 1, "Para pessoa física na bolsa, o código é 6015."),
   E("Ganho tributado em maio. Até quando pagar?", "Último dia útil de junho|31 de dezembro|No mesmo dia|Em abril do outro ano", 0, "O prazo é o último dia útil do mês seguinte."),
   O("Coloque em ordem a conta do imposto do mês.", "Somar os ganhos|Descontar custos e perdas|Aplicar a alíquota|Tirar o que já foi retido e pagar", "O resultado final é o valor do DARF."),
   V("Quem pagou os DARFs do ano não precisa informar nada na declaração anual.", False, "O pagamento mensal não substitui a declaração."),
   W("Monte o lembrete do prazo.", "Lucrou|neste mês?|Pague até o fim|do mês seguinte.", "Vale pôr um lembrete no celular."),
   E("Ganho de R$ 1.000 em day trade, com R$ 10 já retidos. Quanto falta pagar?", "R$ 1.000|R$ 200|R$ 10|R$ 190", 3, "20% de 1.000 são 200; menos os 10 retidos, 190."),
   V("Pagar o DARF atrasado gera multa e juros.", True, "Quanto maior o atraso, maior o acréscimo."))
_desafio("rf_bolsa rf_calculo rf_isencoes rf_compensacoes",
   E("Manchete fictícia: \"Trader lucra R$ 2 mil no mesmo dia\". Quanto de imposto, sem custos nem perdas?", "R$ 300 de imposto|R$ 400 de imposto|R$ 200 de imposto|Nenhum imposto", 1, "Day trade paga 20%: 20% de 2.000 são R$ 400."),
   V("Vender R$ 18 mil em ações no mês, em operações comuns, deixa o ganho isento.", True, "O total vendido ficou abaixo de R$ 20 mil."),
   P("Ligue o número ao significado.", "15% do ganho=Operação comum|20% do ganho=Operação de day trade|Código 6015=DARF da pessoa física", "Três números que todo trader brasileiro precisa conhecer."),
   E("Perda de R$ 300 em day trade e ganho de R$ 300 em operação comum tributável. O que acontece?", "Um anula o outro|Os dois somem|A bolsa devolve|O ganho comum continua tributado", 3, "Os tipos são diferentes e não se compensam."),
   C("O prazo do DARF é o último dia útil do mês ___ ao do ganho.", "anterior|igual|seguinte|décimo", 2, "Ganho em maio, pagamento até o fim de junho."),
   E("Vendeu cotas de fundo imobiliário com lucro, no total de R$ 5 mil. É isento?", "Não: a isenção não vale para FII|Sim, por ser pouco|Sim, todo fundo é isento|Só aos domingos", 0, "O limite dos R$ 20 mil é para ações em operações comuns."),
   M("O que diminui o imposto a pagar?", "Custos da operação|Perdas anteriores do mesmo tipo|Imposto já retido|Esquecer de declarar", [0, 1, 2], "Não declarar só cria um problema maior."),
   O("Coloque em ordem o ano do trader organizado.", "Anotar cada operação|Calcular o ganho do mês|Pagar o DARF|Informar na declaração anual", "Quem anota durante o ano não sofre na declaração."),
   W("Monte o conselho final.", "Regras mudam:|confira|a Receita|antes de pagar.", "Em caso de dúvida, um contador ajuda."),
   E("O que é o \"ganho líquido\"?", "O valor da venda|O lucro sem descontar nada|O dinheiro em conta|O lucro depois dos custos", 3, "É sobre ele que a alíquota é aplicada."))
