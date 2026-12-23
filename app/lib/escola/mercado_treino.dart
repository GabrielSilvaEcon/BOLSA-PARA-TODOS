import 'dart:math';

import '../api.dart';

/// Mercado de TREINO da Escola do Caçador: roda inteiro dentro do app (nenhuma chamada ao servidor).
///
/// O gráfico é feito para ensinar (fica rotulado como treino): um histórico que sobe até um canal com SUPORTE e RESISTÊNCIA bem
/// claros e, na partida, o ROMPIMENTO da resistência seguido de alta com um respiro no meio. O saldo é fictício (T$ 10.000) e
/// nada daqui toca no saldo do Trade, no ranking, no XP ou nas estatísticas: o servidor nem fica sabendo do treino.
///
/// Fala o mesmo "idioma" da partida de verdade (os mesmos campos que o servidor manda para a mesa), por isso a tela da partida
/// e a mesa do jogo são as mesmas: o jogador aprende nos botões reais.
class MercadoTreino {
  MercadoTreino({this.segPorVela = 2.0});

  static const capitalInicial = 10000.0;
  static const nHistorico = 60, nPartida = 40;
  static const suporte = 20.0, resistencia = 21.0;
  static const ticker = 'Ação de treino';

  /// Segundos de relógio por vela revelada (enquanto [rodando]).
  final double segPorVela;

  late final List<Map<String, dynamic>> velas = gerarVelas();

  String fase = 'analise'; // analise · replay · fim
  String? estrategia; // alta · baixa
  int revelados = 0;
  bool rodando = false; // o tutorial pausa o relógio enquanto explica
  double _acumulado = 0; // segundos de relógio já corridos na vela atual

  Map<String, dynamic>? posicao; // {direcao, preco_entrada, q, stop, alvo}
  final List<Map<String, dynamic>> operacoes = [];
  int _idOp = 0;

  /// Avisos para o tutorial (abriu posição, marcou stop, saiu no alvo...).
  void Function(String evento, Map<String, dynamic> dados)? aoEvento;

  // ------------------------------------------------------------------ gráfico de ensino
  /// Velas fixas (sempre as mesmas): 60 de histórico + 40 da partida.
  static List<Map<String, dynamic>> gerarVelas() {
    final rnd = Random(7);
    final out = <Map<String, dynamic>>[];
    var preco = 18.6;
    double alvo(int i) {
      if (i < 14) return 18.6 + i * 0.1; // subida até o canal
      if (i < nHistorico) {
        // canal entre 20 e 21: toca o suporte e a resistência várias vezes
        final f = sin((i - 14) / 46 * 2 * pi * 2.5 - pi / 2);
        return 20.5 + 0.47 * f;
      }
      final k = i - nHistorico;
      if (k < 3) return 20.85 + k * 0.04; // encosta na resistência
      if (k == 3) return 21.4; // ROMPIMENTO
      if (k < 12) return 21.4 + (k - 3) * 0.09; // sobe
      if (k < 16) return 22.2 - (k - 11) * 0.17; // respiro: volta perto da antiga resistência
      return 21.55 + (k - 16) * 0.045; // retoma a alta
    }

    for (var i = 0; i < nHistorico + nPartida; i++) {
      final o = preco;
      final c = double.parse((alvo(i) + (rnd.nextDouble() - 0.5) * 0.08).toStringAsFixed(2));
      final corpoMax = max(o, c), corpoMin = min(o, c);
      final h = double.parse((corpoMax + 0.03 + rnd.nextDouble() * 0.12).toStringAsFixed(2));
      final l = double.parse((corpoMin - 0.03 - rnd.nextDouble() * 0.12).toStringAsFixed(2));
      final minutos = 10 * 60 + i * 15;
      final dia = 1 + minutos ~/ (8 * 60);
      final m = 10 * 60 + minutos % (8 * 60);
      out.add({
        't': '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
        'o': double.parse(o.toStringAsFixed(2)),
        'h': h,
        'l': l,
        'c': c,
        'v': (40000 + rnd.nextInt(30000) + (i == nHistorico + 3 ? 90000 : 0)).toDouble(), // o rompimento vem com volume alto
        'd': dia,
      });
      preco = c;
    }
    return out;
  }

  int get iRompimento => nHistorico + 3;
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

  // ------------------------------------------------------------------ relógio
  /// Anda o relógio [seg] segundos (só com [rodando]): revela as velas que couberem.
  void andar(double seg) {
    if (fase != 'replay' || !rodando) return;
    _acumulado += seg;
    while (_acumulado >= segPorVela && fase == 'replay') {
      _acumulado -= segPorVela;
      revelarUma();
    }
  }

  /// Revela a próxima vela e confere stop e alvo nela.
  void revelarUma() {
    if (fase != 'replay') return;
    revelados++;
    final v = velas[nHistorico + revelados - 1];
    final p = posicao;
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
    aoEvento?.call('vela', {'i': revelados});
    if (revelados >= nPartida) {
      if (posicao != null) _fechar(precoAtual, 'fim');
      fase = 'fim';
      rodando = false;
      aoEvento?.call('fim', {'total': total});
    }
  }

  // ------------------------------------------------------------------ jogadas
  void confirmarEstrategia(String? direcao) {
    estrategia = direcao;
    fase = 'replay';
    aoEvento?.call('estrategia', {'direcao': direcao});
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
          aoEvento?.call('abriu', {'direcao': dir, 'q': q});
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
        aoEvento?.call(k, {'preco': p[k]});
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
  }

  void _registrar(Map<String, dynamic> p, double saida, String motivo, int q) {
    final ent = (p['preco_entrada'] as num).toDouble();
    final d = p['direcao'] == 'alta' ? saida - ent : ent - saida;
    final val = double.parse((d * q).toStringAsFixed(2));
    operacoes.add({'id': '${++_idOp}', 'direcao': p['direcao'], 'q': q, 'entrada': ent, 'saida': saida, 'val': val, 'motivo': motivo, 'de': p['indice_entrada'], 'ate': nHistorico + revelados - 1, 'stop': p['stop'] != null});
    aoEvento?.call('saiu', {'val': val, 'motivo': motivo});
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
      'sr': {'suportes': [suporte], 'resistencias': [resistencia]},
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
      'pausada': false, // o relógio do treino para sozinho enquanto o tutorial explica; os botões continuam valendo
      'setup': null,
      'treino': true, // também faz a mesa não perguntar "Por que entrou?" no treino guiado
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
          {'rotulo': 'Você', 'pct': tv / capitalInicial * 100, 'voce': true, 'pos': 1, 'txt': moeda(tv), 'cor': cor},
        ],
        'pat_txt': moeda(saldo).replaceAll('+', ''),
        'fechada': false,
      },
    };
  }

  /// Resposta no formato do servidor (`{id, fase, tela, fim?}`).
  Map<String, dynamic> resposta() => {
        'id': 'treino',
        'fase': fase == 'fim' ? 'resultado' : fase,
        'tela': tela(),
        if (fase == 'fim') 'fim': resumoFinal(),
      };

  /// Fim do treino: o que aconteceu em cada operação, para a explicação passo a passo.
  Map<String, dynamic> resumoFinal() => {
        'treino': true,
        'saldo_inicial': capitalInicial,
        'saldo_final': saldo,
        'total': total,
        'estrategia': estrategia,
        'velas': visiveis,
        'operacoes': [for (final o in operacoes) Map<String, dynamic>.from(o)],
        'resultado': {
          'fin': {'pnl': total},
        },
      };
}

/// "Servidor" do treino: atende as rotas que a tela da partida usa, com o [MercadoTreino], sem sair do aparelho.
class ApiTreino extends Api {
  ApiTreino(this.mercado, {this.aoErro}) : super(tokenAtual: null);
  final MercadoTreino mercado;

  /// Jogada recusada (o tutorial conta como tentativa errada e adapta a explicação).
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
    if (caminho.endsWith('/estrategia')) {
      mercado.confirmarEstrategia(c['direcao'] as String?);
    } else if (caminho.endsWith('/acao')) {
      final erro = mercado.acao(((c['dados'] as Map?) ?? const {}).cast<String, dynamic>());
      if (erro != null) {
        aoErro?.call(erro);
        throw ApiErro(erro);
      }
    }
    return mercado.resposta();
  }

  @override
  Future<Map<String, dynamic>> put(String caminho, [Map<String, dynamic>? corpo]) => post(caminho, corpo);
}
