import 'dart:math';

import '../api.dart';
import 'passos.dart';

/// Mercado de TREINO: roda inteiro dentro do app (nenhuma chamada ao servidor).
///
/// Os gráficos são feitos para ensinar. Na partida [Treino.primeira] o preço anda para o lado que a pessoa escolheu, então ela sempre vence. Na
/// [Treino.estrategia] ele volta ao suporte, forma um Martelo (o setup avisa), dá um susto sem encostar no stop e sobe até o alvo.
/// O dinheiro é de mentira: nada daqui toca no saldo, no ranking, no XP ou nas estatísticas.
///
/// Fala o mesmo "idioma" da partida de verdade (os mesmos campos que o servidor manda para a mesa), por isso a tela da partida e a mesa do jogo
/// são as mesmas: a pessoa aprende nos botões reais.
class MercadoTreino {
  MercadoTreino(this.treino, {this.segPorVela = 1.4});

  final Treino treino;

  static const capitalInicial = 10000.0;
  static const nHistorico = 60, nPartida = 24;
  static const suporte = 20.03;
  static const ticker = 'Ação de treino', rival = 'Rival de treino';

  /// O Martelo da segunda partida: em que vela da partida ele aparece, o stop e o alvo (o dobro do risco).
  static const velaSetup = 5, stopSetup = 19.80, alvoSetup = 20.82;

  /// Segundos de relógio por vela revelada (enquanto [rodando]).
  final double segPorVela;

  late List<Map<String, dynamic>> velas = gerarVelas(treino, 'alta');

  String fase = 'analise'; // analise · replay · fim
  String? estrategia; // alta · baixa
  int revelados = 0;
  bool rodando = false; // o Mentor segura o relógio enquanto explica
  double _acumulado = 0; // segundos de relógio já corridos na vela atual

  Map<String, dynamic>? posicao; // {direcao, preco_entrada, q, stop, alvo}
  final List<Map<String, dynamic>> operacoes = [];
  int _idOp = 0;

  /// O setup avisou e espera a decisão (a partida fica parada).
  bool setupAberto = false;

  /// A linha que o Mentor pediu agora ('stop' ou 'alvo'): a mesa mostra a mãozinha e só deixa puxar essa.
  String? linhaPedida;

  /// Avisos para quem conduz o treino (abriu posição, o setup avisou, saiu no alvo...).
  void Function(String evento)? aoEvento;

  // ------------------------------------------------------------------ gráfico de ensino
  // quanto o preço anda a favor em cada vela da primeira partida: sempre no lucro, com uns respiros no caminho
  static const _favor = [.08, .16, .13, .24, .33, .30, .40, .50, .46, .57, .66, .74, .70, .80, .89, .97, .93, 1.02, 1.10, 1.17, 1.14, 1.22, 1.30, 1.36];
  // fechamentos da segunda partida: volta ao suporte, Martelo na 5ª vela, susto e alta até o alvo
  static const _martelo = [20.38, 20.27, 20.18, 20.10, 20.14, 20.22, 20.08, 19.97, 20.09, 20.21, 20.34, 20.30, 20.44, 20.56, 20.68, 20.79, 20.90, 20.96, 20.92, 21.0, 21.05, 21.02, 21.10, 21.15];

  /// Velas fixas (sempre as mesmas): o histórico anda de lado entre 20 e 21, tocando o suporte três vezes; depois vem a partida.
  static List<Map<String, dynamic>> gerarVelas(Treino treino, String direcao) {
    final rnd = Random(7), out = <Map<String, dynamic>>[];
    var preco = 19.4;
    double fecha(int i) {
      if (i < 14) return 19.4 + i * 0.045; // chega ao canal
      if (i < nHistorico) return 20.5 + 0.47 * sin((i - 13) / 46 * 2 * pi * 2.75 - pi / 2);
      final k = i - nHistorico;
      return treino == Treino.estrategia ? _martelo[k] : 20.5 + (direcao == 'alta' ? _favor[k] : -_favor[k]);
    }

    double d2(double v) => double.parse(v.toStringAsFixed(2));
    for (var i = 0; i < nHistorico + nPartida; i++) {
      final k = i - nHistorico, partida = k >= 0;
      final o = preco, c = d2(fecha(i) + (partida || i == nHistorico - 1 ? 0 : (rnd.nextDouble() - .5) * .07));
      var h = d2(max(o, c) + .02 + rnd.nextDouble() * (partida ? .05 : .1)), l = d2(min(o, c) - .02 - rnd.nextDouble() * (partida ? .05 : .1));
      if (treino == Treino.estrategia && k == velaSetup - 1) (h, l) = (d2(max(o, c) + .02), 19.88); // o Martelo: corpo pequeno em cima, pavio longo embaixo
      final minutos = i * 15, m = 10 * 60 + minutos % (8 * 60);
      out.add({
        't': '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
        'o': d2(o),
        'h': h,
        'l': l,
        'c': c,
        'v': (40000 + rnd.nextInt(30000) + (treino == Treino.estrategia && k == velaSetup - 1 ? 60000 : 0)).toDouble(),
        'd': 1 + minutos ~/ (8 * 60),
      });
      preco = c;
    }
    return out;
  }

  List<Map<String, dynamic>> get visiveis => velas.sublist(0, nHistorico + revelados);
  double get precoAtual => (visiveis.last['c'] as num).toDouble();
  int get segRestantes => fase == 'replay' ? ((nPartida - revelados) * segPorVela - _acumulado).ceil().clamp(0, 99999) : 0;

  double get realizado => operacoes.fold(0.0, (s, o) => s + (o['val'] as num).toDouble());
  double get aberto {
    final p = posicao;
    if (p == null) return 0;
    final d = precoAtual - (p['preco_entrada'] as num).toDouble();
    return double.parse(((p['direcao'] == 'alta' ? d : -d) * (p['q'] as num)).toStringAsFixed(2));
  }

  double get total => double.parse((realizado + aberto).toStringAsFixed(2));
  double get saldo => capitalInicial + total;

  /// O rival também opera, mas termina sempre atrás.
  double get totalRival {
    if (revelados == 0) return 0;
    final v = const <double>[6, 14, 9, 21, 17, 26, 22, 31, 27, 35][(revelados - 1) % 10];
    return fase == 'fim' ? min(v, max<double>(0, total * .6)) : v;
  }

  // ------------------------------------------------------------------ relógio
  /// Anda o relógio [seg] segundos (só com [rodando]): revela as velas que couberem.
  void andar(double seg) {
    if (fase != 'replay' || !rodando || setupAberto) return;
    _acumulado += seg;
    while (_acumulado >= segPorVela && fase == 'replay' && rodando && !setupAberto) {
      _acumulado -= segPorVela;
      revelarUma();
    }
  }

  /// Revela a próxima vela e confere stop e alvo nela.
  void revelarUma() {
    if (fase != 'replay') return;
    final v = velas[nHistorico + revelados], p = posicao;
    if (treino == Treino.primeira && p != null && _toca(p, v)) {
      _acumulado = 0; // na primeira partida quem encerra é a pessoa: o preço para antes de encostar no stop ou no alvo que ela marcou
      rodando = false;
      return aoEvento?.call('segurou');
    }
    revelados++;
    if (p != null) {
      final compra = p['direcao'] == 'alta';
      final st = (p['stop'] as num?)?.toDouble(), al = (p['alvo'] as num?)?.toDouble();
      final o = (v['o'] as num).toDouble(), h = (v['h'] as num).toDouble(), l = (v['l'] as num).toDouble();
      // o stop vale primeiro (se os dois cabem na mesma vela, a regra do jogo é a mesma: stop prevalece)
      if (st != null && (compra ? l <= st : h >= st)) {
        _fechar((compra ? o < st : o > st) ? o : st, 'stop');
      } else if (al != null && (compra ? h >= al : l <= al)) {
        _fechar((compra ? o > al : o < al) ? o : al, 'alvo');
      }
    }
    if (fase != 'replay') return; // fechou no alvo: a partida acabou nesta vela
    aoEvento?.call('vela');
    if (treino == Treino.estrategia && revelados == velaSetup && posicao == null) {
      setupAberto = true;
      _acumulado = 0;
      aoEvento?.call('setup');
    }
    if (revelados >= nPartida) posicao == null ? _fim() : _fechar(precoAtual, 'fim');
  }

  static bool _toca(Map p, Map v) {
    final st = p['stop'] as num?, al = p['alvo'] as num?, h = v['h'] as num, l = v['l'] as num;
    return p['direcao'] == 'alta' ? (st != null && l <= st) || (al != null && h >= al) : (st != null && h >= st) || (al != null && l <= al);
  }

  void _fim() {
    fase = 'fim';
    rodando = false;
    aoEvento?.call('fim');
  }

  // ------------------------------------------------------------------ jogadas
  /// Devolve o erro em texto, ou null. Na segunda partida o certo é Subir: a pessoa acabou de marcar o suporte.
  String? confirmarEstrategia(String? direcao) {
    if (direcao == null) return 'Escolha SUBIR ou CAIR.';
    if (treino == Treino.estrategia && direcao != 'alta') return 'O preço está chegando no suporte, onde já virou três vezes. Tente SUBIR.';
    estrategia = direcao;
    velas = gerarVelas(treino, direcao);
    fase = 'replay';
    aoEvento?.call('estrategia');
    return null;
  }

  /// A janela do setup: Entrar abre a operação com o stop e o alvo dele.
  String? decidirSetup(String acao, double q) {
    if (!setupAberto) return 'Esse aviso já passou.';
    if (acao != 'aceitar') return 'No treino, vamos entrar nessa juntos. Toque em ENTRAR.';
    setupAberto = false;
    final n = min(maxQ(), max(1, q.toInt()));
    posicao = {'direcao': 'alta', 'preco_entrada': precoAtual, 'indice_entrada': nHistorico + revelados - 1, 'q': n, 'stop': stopSetup, 'alvo': alvoSetup, 'trail': null};
    aoEvento?.call('abriu');
    return null;
  }

  int maxQ() {
    final livre = capitalInicial + realizado - _exposicao();
    return max(0, (livre / precoAtual).floor());
  }

  double _exposicao() => posicao == null ? 0 : (posicao!['q'] as num) * precoAtual;

  /// Ação da mesa (os mesmos campos que a mesa manda ao servidor). Devolve o erro em texto, ou null.
  String? acao(Map<String, dynamic> d) {
    if (fase != 'replay') return 'A partida ainda não começou.';
    final tipo = '${d['tipo']}';
    final p = posicao;
    switch (tipo) {
      case 'mercado':
        final dir = '${d['direcao']}';
        var q = (d['q'] as num?)?.toInt() ?? 0;
        if (q <= 0) return 'Escolha um valor maior que o preço de 1 ação.';
        if (p == null || p['direcao'] == dir) {
          q = min(q, maxQ());
          if (q <= 0) return 'Seu saldo de treino não dá para mais ações.';
          if (p == null) {
            posicao = {'direcao': dir, 'preco_entrada': precoAtual, 'indice_entrada': nHistorico + revelados - 1, 'q': q, 'stop': null, 'alvo': null, 'trail': null};
          } else {
            final q0 = (p['q'] as num).toInt();
            final pm = ((p['preco_entrada'] as num) * q0 + precoAtual * q) / (q0 + q);
            p['preco_entrada'] = double.parse(pm.toStringAsFixed(4));
            p['q'] = q0 + q;
          }
          aoEvento?.call('abriu');
        } else {
          final q0 = (p['q'] as num).toInt();
          if (q >= q0) {
            _fechar(precoAtual, 'manual');
          } else {
            _registrar(p, precoAtual, 'manual', q);
            p['q'] = q0 - q;
          }
        }
        return null;
      case 'encerrar':
        if (p == null) return 'Você não tem operação aberta.';
        _fechar(precoAtual, 'manual');
        return null;
      case 'definir_stop' || 'mover_stop' || 'definir_alvo' || 'mover_alvo':
        if (p == null) return 'Abra uma operação antes.';
        final k = tipo.endsWith('stop') ? 'stop' : 'alvo';
        p[k] = (d['preco'] as num).toDouble();
        aoEvento?.call(k);
        return null;
      default:
        return 'No treino, use Comprar, Vender, Stop, Alvo e Zerar.';
    }
  }

  void _fechar(double saida, String motivo) {
    final p = posicao;
    if (p == null) return;
    _registrar(p, saida, motivo, (p['q'] as num).toInt());
    posicao = null;
    aoEvento?.call('saiu');
    _fim(); // o treino é de uma operação só: guardou o lucro, acabou
  }

  void _registrar(Map<String, dynamic> p, double saida, String motivo, int q) {
    final ent = (p['preco_entrada'] as num).toDouble();
    final d = p['direcao'] == 'alta' ? saida - ent : ent - saida;
    final val = double.parse((d * q).toStringAsFixed(2));
    operacoes.add({'id': '${++_idOp}', 'direcao': p['direcao'], 'q': q, 'entrada': ent, 'saida': saida, 'val': val, 'motivo': motivo, 'de': p['indice_entrada'], 'ate': nHistorico + revelados - 1, 'stop': p['stop'] != null});
  }

  // ------------------------------------------------------------------ o que a mesa recebe
  Map<String, dynamic> tela() {
    final modo = fase == 'analise' ? 'analise' : 'replay';
    final p = posicao;
    final tv = total;
    final cor = tv > 0 ? 'up' : (tv < 0 ? 'down' : 'zero');
    String moeda(double v) {
      final s = v.abs().toStringAsFixed(2).replaceAll('.', ',');
      return '${v < 0 ? '−' : (v > 0 ? '+' : '')}T\$ $s';
    }

    return {
      'modo': fase == 'fim' ? 'replay' : modo,
      'fase_key': '1-$modo',
      'adversarios': const [],
      'multi': false,
      'candles': [for (final v in visiveis) Map<String, dynamic>.from(v)],
      'ticker': ticker,
      'tf_nome': 'Gráfico de treino · 15 minutos',
      'demo': true,
      'rodada': 1,
      'rodadas': 1,
      'seg': fase == 'analise' ? 999 : segRestantes,
      'ref': precoAtual,
      'token': 'treino',
      'sr': {'suportes': [suporte], 'resistencias': const []},
      'inicial': estrategia == null ? null : {'direcao': estrategia, 'tipo': 'continuacao', 'confianca': null, 'marcas': {'niveis': [], 'tendencias': [], 'notas': [], 'zonas': []}},
      'revelados': revelados,
      'total_replay': nPartida,
      'prox_ms': null,
      'fim': fase == 'fim',
      'corrida': true,
      'vivo': false,
      'confirmados': estrategia == null ? null : {'eu': true},
      'plano_cfg': {'capital': capitalInicial, 'taxa': 0.0},
      'motor': 2,
      'pausada': setupAberto, // fora disso o relógio do treino só para enquanto o Mentor explica; os botões continuam valendo
      'setup': treino == Treino.primeira ? null : _setup(),
      'linha_pedida': linhaPedida,
      'treino': true, // também faz a mesa não perguntar "Por que entrou?" e já sugerir metade do saldo na ordem
      'simples': treino == Treino.primeira, // na estratégia, só Subir ou Cair
      'mesa': {
        'qtd': true,
        'passo': 1.0,
        'preco_atual': precoAtual,
        'stake': capitalInicial,
        'capital': capitalInicial,
        'pat_ini': capitalInicial,
        'posicao': p == null ? null : Map<String, dynamic>.from(p),
        'ordens': const [],
        'fila': const [],
        'operacoes': [for (final o in operacoes) Map<String, dynamic>.from(o)],
        'n_encerradas': operacoes.length,
        'realizado_val': realizado,
        'aberto_val': aberto,
        'total_val': tv,
        'total_pct': tv / capitalInicial * 100,
        'aberto_txt': moeda(aberto),
        'acum_txt': moeda(tv),
        'cor_aberto': aberto > 0 ? 'up' : (aberto < 0 ? 'down' : 'zero'),
        'cor_acum': cor,
        'poder': capitalInicial + realizado - _exposicao(),
        'max_q': maxQ() + (p == null ? 0 : (p['q'] as num).toInt()),
        'taxa': 0.0,
        'pode_abrir': fase == 'replay',
        'pode_reduzir': fase == 'replay' && p != null,
        'pode_encerrar': fase == 'replay' && p != null,
        'pode_cancelar': false,
        'pode_gerir': fase == 'replay' && p != null,
        'aposta_txt': 'Saldo de treino ${moeda(capitalInicial).replaceAll('+', '')} (fictício)',
      },
      'placar': {
        'rodada': '1/1',
        'jogadores': [
          {'rotulo': 'Você', 'pct': tv / capitalInicial * 100, 'voce': true, 'pos': tv >= totalRival ? 1 : 2, 'txt': moeda(tv), 'cor': cor},
          {'rotulo': rival, 'pct': totalRival / capitalInicial * 100, 'voce': false, 'pos': tv >= totalRival ? 2 : 1, 'txt': moeda(totalRival), 'cor': totalRival > 0 ? 'up' : 'zero'},
        ],
        'pat_txt': moeda(saldo).replaceAll('+', ''),
        'fechada': false,
      },
    };
  }

  /// O Martelo, nos campos que o servidor manda quando um setup avisa. A decisão não tem pressa: o prazo não corre.
  Map<String, dynamic> _setup() {
    if (revelados < velaSetup) return const {'evento': null, 'marcas': [], 'avisos': []};
    const candle = nHistorico + velaSetup - 1;
    final preco = (velas[candle]['c'] as num).toDouble();
    return {
      'evento': !setupAberto
          ? null
          : {
              'sinal': 'treino',
              'setup': const {'id': 'martelo', 'nome': 'Martelo', 'resumo': 'O preço rejeitou o suporte: pode virar para cima.'},
              'nivel': 1,
              'dono': 'Você',
              'voce_e_dono': true,
              'direcao': 'alta',
              'candle': candle,
              'preco': preco,
              'stop': stopSetup,
              'alvo': alvoSetup,
              'janela_ms': 15000,
              'decorrido_ms': 0,
              'restante_ms': 15000,
              'pode_decidir': true,
            },
      'marcas': [
        {'id': 'treino', 'candle': candle, 'preco': preco, 'direcao': 'alta', 'setup': 'martelo', 'estado': setupAberto ? 'aberto' : 'aceito', 'meu': true, 'combo': false},
      ],
      'avisos': const [],
    };
  }

  /// Resposta no formato do servidor (`{id, fase, tela, fim?}`).
  Map<String, dynamic> resposta() => {
        'id': 'treino',
        'fase': fase == 'fim' ? 'resultado' : fase,
        'tela': tela(),
        if (fase == 'fim') 'fim': resumoFinal(),
      };

  /// Fim do treino: quanto a pessoa e o rival fizeram.
  Map<String, dynamic> resumoFinal() => {'treino': true, 'total': total, 'rival': totalRival, 'estrategia': estrategia, 'operacoes': [for (final o in operacoes) Map<String, dynamic>.from(o)]};
}

/// "Servidor" do treino: atende as rotas que a tela da partida usa, com o [MercadoTreino], sem sair do aparelho.
class ApiTreino extends Api {
  ApiTreino(this.mercado, {this.aoErro}) : super(tokenAtual: null);
  final MercadoTreino mercado;

  /// Jogada recusada (conta como tentativa errada: na segunda, o Mentor ajuda mais).
  final void Function(String erro)? aoErro;
  DateTime? _ultima;

  static const base = '/treino';

  void _relogio() {
    final agora = DateTime.now();
    final antes = _ultima ?? agora;
    _ultima = agora;
    mercado.andar(agora.difference(antes).inMilliseconds / 1000);
  }

  @override
  Future<Map<String, dynamic>> get(String caminho) async {
    _relogio();
    return mercado.resposta();
  }

  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    _relogio();
    final c = corpo ?? const {};
    final erro = switch (caminho.split('/').last) {
      'estrategia' => mercado.confirmarEstrategia(c['direcao'] as String?),
      'acao' => mercado.acao(((c['dados'] as Map?) ?? const {}).cast<String, dynamic>()),
      'setup' => mercado.decidirSetup('${c['acao']}', (c['q'] as num?)?.toDouble() ?? 0),
      _ => null,
    };
    if (erro != null) {
      aoErro?.call(erro);
      throw ApiErro(erro);
    }
    return mercado.resposta();
  }

  @override
  Future<Map<String, dynamic>> put(String caminho, [Map<String, dynamic>? corpo]) => post(caminho, corpo);
}
