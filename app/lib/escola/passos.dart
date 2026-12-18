/// Os passos da Escola do Caçador. Cada módulo é uma lista; para ensinar algo novo no futuro, basta acrescentar passos
/// (ou um módulo) aqui, sem mexer na camada nem no mercado de treino.
library;

/// Um passo guiado.
class PassoEscola {
  const PassoEscola({
    required this.id,
    required this.titulo,
    required this.texto,
    this.alvos = const [],
    this.espera,
    this.dica,
    this.velas = 0,
    this.solto = false,
    this.tarefa,
  });

  /// Identificador estável (o progresso salvo usa este id).
  final String id;
  final String titulo, texto;

  /// Elementos acesos (ids marcados com TourAlvo na tela). Vazio: balão no meio, tudo escuro.
  final List<String> alvos;

  /// Evento que conclui o passo ('abriu', 'stop', 'alvo', 'estrategia', 'saiu', 'fim', 'toque'...). Sem evento: botão Próximo.
  final String? espera;

  /// Texto mais simples, mostrado depois de 2 tentativas erradas (o tutorial percebe a dificuldade).
  final String? dica;

  /// Deixa o relógio andar este número de velas e então segue sozinho.
  final int velas;

  /// O jogador joga livre (sem escurecer a tela): só um lembrete no topo. Usado quando o mercado anda.
  final bool solto;

  /// Módulo 1 (gráfico): o que tocar no gráfico de ensino (ver GraficoEscola).
  final TarefaGrafico? tarefa;
}

/// O que o jogador precisa tocar no gráfico de ensino.
enum TarefaGrafico { ultimaVela, velaVerde, velaVermelha, pavio, corpo, media, volume, suporte, resistencia, rompimento }

/// Camadas do gráfico de ensino que cada passo mostra.
class VisaoGrafico {
  const VisaoGrafico({this.media = false, this.volume = false, this.niveis = false, this.rompimento = false, this.lupa = false});
  final bool media, volume, niveis, rompimento;

  /// Uma vela grande, desenhada sozinha, para mostrar corpo e pavios.
  final bool lupa;
}

/// MÓDULO 1 · Lendo o gráfico (itens 1 a 7). Um passo de explicação e um de prática para cada ideia.
const moduloGrafico = <(PassoEscola, VisaoGrafico)>[
  (
    PassoEscola(
      id: 'g_oque',
      titulo: '1 · O que é o gráfico',
      texto: 'Este é o gráfico do preço de uma ação. Cada "palitinho" é uma VELA e mostra o que aconteceu com o preço em 15 minutos.\n\n'
          'Da esquerda para a direita o tempo passa: a vela mais à DIREITA é a mais recente.',
    ),
    VisaoGrafico(),
  ),
  (
    PassoEscola(
      id: 'g_ultima',
      titulo: 'Sua vez!',
      texto: 'Toque na vela mais RECENTE do gráfico.',
      espera: 'toque',
      tarefa: TarefaGrafico.ultimaVela,
      dica: 'É a última vela, colada na borda direita do gráfico.',
    ),
    VisaoGrafico(),
  ),
  (
    PassoEscola(
      id: 'g_cores',
      titulo: '2 · Velas verdes e vermelhas',
      texto: 'VERDE: o preço SUBIU naqueles 15 minutos (terminou mais alto do que começou).\n\n'
          'VERMELHA: o preço CAIU (terminou mais baixo do que começou).',
    ),
    VisaoGrafico(),
  ),
  (
    PassoEscola(id: 'g_verde', titulo: 'Sua vez!', texto: 'Toque numa vela VERDE: um momento em que o preço subiu.', espera: 'toque', tarefa: TarefaGrafico.velaVerde, dica: 'Procure uma vela pintada de verde, em qualquer lugar do gráfico.'),
    VisaoGrafico(),
  ),
  (
    PassoEscola(id: 'g_vermelha', titulo: 'Agora a outra', texto: 'Toque numa vela VERMELHA: um momento em que o preço caiu.', espera: 'toque', tarefa: TarefaGrafico.velaVermelha, dica: 'Procure uma vela pintada de vermelho.'),
    VisaoGrafico(),
  ),
  (
    PassoEscola(
      id: 'g_corpo',
      titulo: '3 · Corpo e pavios',
      texto: 'O CORPO (a parte grossa) vai do preço de ABERTURA ao de FECHAMENTO.\n\n'
          'Os PAVIOS (os fios finos) mostram até onde o preço chegou: o de cima é o mais alto, o de baixo é o mais baixo daqueles 15 minutos.',
    ),
    VisaoGrafico(lupa: true),
  ),
  (
    PassoEscola(id: 'g_pavio', titulo: 'Sua vez!', texto: 'Toque no PAVIO de cima: o fio fino que mostra o preço mais alto.', espera: 'toque', tarefa: TarefaGrafico.pavio, dica: 'É o fio fininho que sai do topo da vela.'),
    VisaoGrafico(lupa: true),
  ),
  (
    PassoEscola(
      id: 'g_media',
      titulo: '4 · Média móvel',
      texto: 'A linha amarela é a MÉDIA MÓVEL: a média dos últimos preços. Ela "alisa" o sobe e desce.\n\n'
          'Preço ACIMA da média e a média subindo: sinal de alta. Preço ABAIXO e a média caindo: sinal de queda.',
    ),
    VisaoGrafico(media: true),
  ),
  (
    PassoEscola(id: 'g_media_t', titulo: 'Sua vez!', texto: 'Toque na linha da média móvel (a amarela).', espera: 'toque', tarefa: TarefaGrafico.media, dica: 'É a linha amarela que passa no meio das velas.'),
    VisaoGrafico(media: true),
  ),
  (
    PassoEscola(
      id: 'g_ind',
      titulo: '5 · Indicadores',
      texto: 'INDICADORES são contas feitas com o preço para ajudar na leitura. A média móvel é um. O VOLUME (as barrinhas embaixo) é outro: mostra quantas ações foram negociadas.\n\n'
          'Barra alta = muita gente negociando. Um movimento com volume alto costuma ser mais forte.',
    ),
    VisaoGrafico(media: true, volume: true),
  ),
  (
    PassoEscola(id: 'g_vol', titulo: 'Sua vez!', texto: 'Toque numa barra de VOLUME (embaixo do gráfico).', espera: 'toque', tarefa: TarefaGrafico.volume, dica: 'São as barrinhas na parte de baixo do gráfico.'),
    VisaoGrafico(media: true, volume: true),
  ),
  (
    PassoEscola(
      id: 'g_sr',
      titulo: '6 · Suporte e resistência',
      texto: 'SUPORTE (verde) é um "chão": o preço desceu até ali e voltou a subir várias vezes.\n\n'
          'RESISTÊNCIA (vermelha) é um "teto": o preço subiu até ali e voltou a cair.',
    ),
    VisaoGrafico(niveis: true),
  ),
  (
    PassoEscola(id: 'g_sup', titulo: 'Sua vez!', texto: 'Toque na linha de SUPORTE: o chão.', espera: 'toque', tarefa: TarefaGrafico.suporte, dica: 'É a linha verde, a de baixo.'),
    VisaoGrafico(niveis: true),
  ),
  (
    PassoEscola(id: 'g_res', titulo: 'Agora o teto', texto: 'Toque na linha de RESISTÊNCIA.', espera: 'toque', tarefa: TarefaGrafico.resistencia, dica: 'É a linha vermelha, a de cima.'),
    VisaoGrafico(niveis: true),
  ),
  (
    PassoEscola(
      id: 'g_romp',
      titulo: '7 · Rompimento',
      texto: 'Quando o preço FURA o teto (ou o chão) e fecha do outro lado, é um ROMPIMENTO. Muitas vezes o preço continua andando para aquele lado.\n\n'
          'Olhe a direita do gráfico: o preço rompeu a resistência, e com volume alto!',
    ),
    VisaoGrafico(niveis: true, volume: true, rompimento: true),
  ),
  (
    PassoEscola(id: 'g_romp_t', titulo: 'Sua vez!', texto: 'Toque na vela que ROMPEU a resistência (a que fechou acima da linha vermelha).', espera: 'toque', tarefa: TarefaGrafico.rompimento, dica: 'É a primeira vela verde grande que fecha ACIMA da linha vermelha.'),
    VisaoGrafico(niveis: true, volume: true, rompimento: true),
  ),
];

/// MÓDULOS 2 e 3 · Decidir e a primeira partida guiada (itens 8 a 14), na mesa de verdade com o mercado de treino.
const moduloPartida = <PassoEscola>[
  PassoEscola(
    id: 'p_dir',
    titulo: '8 · SUBIR ou CAIR',
    texto: 'Antes da partida você escolhe a sua aposta para o preço: SUBIR ou CAIR. Acertar a direção vale bônus no lucro.\n\n'
        'Você viu o preço romper a resistência: a melhor leitura é SUBIR. Toque em Subir e depois em Confirmar.',
    alvos: ['esc_direcao', 'esc_confirmar'],
    espera: 'estrategia',
    dica: 'Toque no botão verde "Subir" e depois no botão amarelo "Confirmar estratégia".',
  ),
  PassoEscola(
    id: 'p_mesa',
    titulo: 'Esta é a mesa',
    texto: 'Aqui você opera. O gráfico vai andar vela por vela, como num pregão de verdade (só que de treino). Vamos conhecer os botões.',
    alvos: ['esc_grafico'],
  ),
  PassoEscola(
    id: 'p_cv',
    titulo: '9 · COMPRAR e VENDER',
    texto: 'COMPRAR: você ganha se o preço SUBIR depois.\n\n'
        'VENDER: você ganha se o preço CAIR depois (aqui dá para vender antes e comprar de volta mais barato).\n\n'
        'Se já estiver comprado, VENDER vira ZERAR: fecha a operação.',
    alvos: ['esc_comprar', 'esc_vender'],
  ),
  PassoEscola(
    id: 'p_valor',
    titulo: '10 · O valor da operação',
    texto: 'Aqui você escolhe quanto colocar na operação. Use − e + para ajustar; "Máx" usa tudo o que pode. Embaixo aparece quantas ações isso compra.\n\n'
        'Dica de caçador: comece com pouco. Pode deixar o valor que já está.',
    alvos: ['esc_valor'],
  ),
  PassoEscola(
    id: 'p_saldo',
    titulo: '11 · O saldo virtual',
    texto: 'Este número é o seu resultado. No treino você tem T\$ 10.000 FICTÍCIOS: o que acontecer aqui não muda o seu saldo de verdade, o ranking nem as estatísticas.',
    alvos: ['esc_saldo'],
  ),
  PassoEscola(
    id: 'p_compra',
    titulo: 'Hora de entrar!',
    texto: 'Você acha que vai subir, então toque em COMPRAR.',
    alvos: ['esc_comprar'],
    espera: 'abriu',
    dica: 'É o botão verde grande, embaixo à esquerda.',
  ),
  PassoEscola(
    id: 'p_anda',
    titulo: 'O mercado anda…',
    texto: 'Olhe o resultado mudando a cada vela.',
    velas: 3,
    solto: true,
  ),
  PassoEscola(
    id: 'p_lucro',
    titulo: '12 · Lucro e prejuízo',
    texto: 'Este número mostra quanto você está ganhando (verde) ou perdendo (vermelho) AGORA.\n\n'
        'Enquanto a operação está aberta, o resultado muda com o preço. Ele só vira lucro ou prejuízo de verdade quando a operação FECHA.',
    alvos: ['esc_saldo'],
  ),
  PassoEscola(
    id: 'p_stop',
    titulo: 'Proteja-se com o Stop',
    texto: 'O STOP é a sua saída de emergência: se o preço cair até ali, a operação fecha sozinha com uma perda pequena.\n\n'
        'Arraste a linha da sua ENTRADA no gráfico para um pouco ABAIXO do preço atual e solte.',
    alvos: ['esc_grafico'],
    espera: 'stop',
    dica: 'Encoste o dedo na linha da entrada (onde você comprou) e puxe para baixo. Abaixo do preço vira STOP.',
  ),
  PassoEscola(
    id: 'p_alvo',
    titulo: 'Marque o Alvo',
    texto: 'O ALVO é onde você embolsa o lucro sozinho. Arraste de novo a linha da ENTRADA, agora para CIMA do preço, e solte.',
    alvos: ['esc_grafico'],
    espera: 'alvo',
    dica: 'Encoste o dedo na linha da entrada e puxe para cima. Acima do preço vira ALVO.',
  ),
  PassoEscola(
    id: 'p_relogio',
    titulo: '13 · O cronômetro',
    texto: 'Este é o tempo que falta. Quando ele zerar, a partida acaba e o que estiver aberto fecha sozinho no último preço.\n\n'
        'Enquanto eu explico, o relógio fica parado. Agora ele vai andar!',
    alvos: ['esc_relogio'],
  ),
  PassoEscola(
    id: 'p_livre',
    titulo: 'Agora é com você',
    texto: 'Deixe o mercado andar. Se quiser sair antes, toque em ZERAR.',
    espera: 'saiu',
    solto: true,
  ),
  PassoEscola(
    id: 'p_fim',
    titulo: '14 · Encerramento',
    texto: 'Sua operação fechou! Você ainda pode entrar de novo até o tempo acabar. Quando o cronômetro zerar, a partida termina e eu te mostro o resultado explicado.',
    espera: 'fim',
    solto: true,
  ),
];
