/// As duas partidas de treino e o que o Mentor fala em cada momento. Frases curtas: a pessoa joga, o Mentor só aponta.
library;

/// primeira = escolhe só Subir ou Cair, entra, põe o stop e o alvo e zera (nada disso dá para pular). estrategia = traça o suporte e entra pelo setup.
enum Treino { primeira, estrategia }

class Passo {
  const Passo(this.id, this.titulo, this.texto, {this.queda, this.alvos = const [], this.espera, this.velas = 0, this.anda = false, this.claro = false, this.naTela = false, this.dica});

  /// Identificador estável (testes).
  final String id;
  final String titulo, texto;

  /// O mesmo passo para quem apostou na queda: (título, texto, elementos acesos).
  final (String, String, List<String>)? queda;

  /// Elementos acesos (ids de `Alvo`). Vazio: só a fala do Mentor, com a tela toda à vista.
  final List<String> alvos;

  /// O que conclui o passo ('estrategia', 'abriu', 'stop', 'alvo', 'saiu', 'setup', 'ferramenta', 'desenhou'). Sem isto e sem [velas]: botão Entendi.
  final String? espera;

  /// Deixa o relógio andar este número de velas e segue sozinho.
  final int velas;

  /// O gráfico anda enquanto o passo está na tela.
  final bool anda;

  /// Não escurece a tela: a pessoa precisa ver o gráfico para decidir.
  final bool claro;

  /// A própria tela já traz o Mentor e a fala (a da primeira escolha).
  final bool naTela;

  /// Ajuda extra, depois de 2 tentativas erradas ou de demora.
  final String? dica;
}

const passosPrimeira = <Passo>[
  Passo('a_lado', 'Sua primeira partida!', 'Olhe o gráfico. Para onde você acha que o preço vai?', alvos: ['esc_direcao'], espera: 'estrategia', naTela: true),
  Passo('a_entra', 'Hora de entrar', 'Você acha que sobe, então compre agora para vender mais caro depois. Toque em COMPRAR.',
      queda: ('Hora de entrar', 'Você acha que cai, então venda agora para recomprar mais barato depois. Toque em VENDER.', ['esc_vender']),
      alvos: ['esc_comprar'],
      espera: 'abriu'),
  Passo('a_anda', 'Olha lá!', 'O preço está subindo, do jeito que você apostou.', queda: ('Olha lá!', 'O preço está caindo, do jeito que você apostou.', []), velas: 4),
  Passo('a_lucro', 'Este é o seu lucro', 'Ele muda junto com o preço. Só fica seu de verdade quando você encerra.', alvos: ['esc_saldo']),
  Passo('a_stop', 'Proteja a sua operação', 'Segure a linha de entrada e arraste para baixo. Esse é o STOP: se o preço chegar ali, a operação fecha sozinha e a perda fica pequena.',
      queda: ('Proteja a sua operação', 'Segure a linha de entrada e arraste para cima. Esse é o STOP: se o preço chegar ali, a operação fecha sozinha e a perda fica pequena.', ['esc_grafico']),
      alvos: ['esc_grafico'],
      espera: 'stop',
      dica: 'Ponha o dedo bem em cima da linha, onde a mãozinha aparece.'),
  Passo('a_alvo', 'Agora marque o ALVO', 'Segure a linha de entrada de novo e arraste para cima, até passar do preço. Se ele chegar no ALVO, o lucro entra sozinho.',
      queda: ('Agora marque o ALVO', 'Segure a linha de entrada de novo e arraste para baixo, até passar do preço. Se ele chegar no ALVO, o lucro entra sozinho.', ['esc_grafico']),
      alvos: ['esc_grafico'],
      espera: 'alvo',
      dica: 'Ponha o dedo bem em cima da linha, onde a mãozinha aparece.'),
  Passo('a_corre', 'Tudo pronto!', 'O STOP protege e o ALVO espera o lucro. Veja o preço andar.', velas: 3),
  Passo('a_sai', 'Você decide a hora', 'Não precisa esperar o ALVO. Toque em ZERAR para encerrar agora e guardar o lucro.', alvos: ['esc_zerar'], espera: 'saiu', claro: true),
];

const passosEstrategia = <Passo>[
  Passo('b_chao', 'Agora com estratégia', 'Repare: o preço já desceu três vezes até o mesmo lugar e voltou a subir. Esse chão se chama SUPORTE.', alvos: ['est_grafico']),
  Passo('b_ferramenta', 'Marque o chão', 'Toque em SUPORTE.', alvos: ['est_suporte'], espera: 'ferramenta'),
  Passo('b_traca', 'Marque o chão', 'Agora toque no gráfico, bem no lugar onde o preço parou de cair.', alvos: ['est_grafico'], espera: 'desenhou', dica: 'É a parte de baixo do gráfico, onde o preço bateu três vezes.'),
  Passo('b_lado', 'E agora, para onde vai?', 'O preço está voltando para o chão. Se ele segurar de novo, sobe. Escolha SUBIR e confirme.', alvos: ['esc_direcao', 'esc_confirmar'], espera: 'estrategia', claro: true),
  Passo('b_espera', 'Espere o seu setup', 'Bom trader não entra correndo. O seu setup está olhando o gráfico e avisa a hora certa.', espera: 'setup', anda: true),
  Passo('b_setup', 'O Martelo apareceu!', 'O preço bateu no chão e foi empurrado para cima. O setup já traz o limite de perda e o alvo. Toque em ENTRAR.', alvos: ['esc_setup'], espera: 'abriu'),
  Passo('b_susto', 'Calma...', 'Você entrou. Vamos ver o que o preço faz.', velas: 3),
  Passo('b_stop', 'Levou um susto?', 'O preço caiu um pouco. A linha do STOP é a sua proteção: se ele chegar ali, a operação fecha sozinha e a perda fica pequena.', alvos: ['esc_grafico']),
  Passo('b_alvo', 'Deixe o preço trabalhar', 'Se ele chegar na linha do ALVO, o lucro entra sozinho.', espera: 'saiu', anda: true),
];

List<Passo> passosDe(Treino t) => t == Treino.primeira ? passosPrimeira : passosEstrategia;
