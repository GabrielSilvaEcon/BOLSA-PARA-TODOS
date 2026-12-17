import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cartas.dart' show coresRaridade, rotulosRaridade;

/// Proporção da arte das cartas de setup (altura ÷ largura): 768 x 1108.
const double proporcaoCartaSetup = 1108 / 768;

const _verde = Color(0xFF26D07C);
const _vermelho = Color(0xFFFF4D6D);

Color _hex(Object? v, [Color padrao = const Color(0xFF8FB4F0)]) {
  final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch('$v');
  return m == null ? padrao : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

/// Texto que escolhe sozinho o maior tamanho de letra (entre [max] e [min]) em que cabe na caixa, em até [maxLines] linhas.
class TextoAjustado extends StatelessWidget {
  const TextoAjustado(this.spans, {super.key, required this.max, required this.min, this.maxLines = 2, this.align = TextAlign.center, this.cor = Colors.white, this.peso = FontWeight.w700, this.italico = false});
  final List<InlineSpan> spans;
  final double max, min;
  final int maxLines;
  final TextAlign align;
  final Color cor;
  final FontWeight peso;
  final bool italico;

  /// Quantas vezes o laço de medição rodou de verdade (os testes conferem que reconstruir a mesma carta não mede de novo).
  static int calculos = 0;
  static final Map<String, double> _memoria = {};

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      TextStyle estilo(double f) => TextStyle(fontSize: f, color: cor, fontWeight: peso, fontStyle: italico ? FontStyle.italic : FontStyle.normal, height: 1.12, shadows: const [Shadow(color: Color(0xCC000814), blurRadius: 3)]);
      final chave = '${TextSpan(children: spans).toPlainText()}|${c.maxWidth.round()}|${c.maxHeight.round()}|$max|$min|$maxLines|${align.index}|${peso.index}|${italico ? 1 : 0}|${spans.length}';
      var f = _memoria[chave];
      if (f == null) {
        calculos++;
        f = max;
        while (f! > min) {
          final tp = TextPainter(text: TextSpan(style: estilo(f), children: spans), textDirection: TextDirection.ltr, maxLines: maxLines, textAlign: align)..layout(maxWidth: c.maxWidth);
          if (!tp.didExceedMaxLines && tp.height <= c.maxHeight * 0.94) break;      // folga: a altura medida é um pouco menor que a desenhada
          f -= 0.5;
        }
        if (_memoria.length > 600) _memoria.clear();
        _memoria[chave] = f;
      }
      return Align(
        alignment: align == TextAlign.center ? Alignment.center : Alignment.centerLeft,
        child: Text.rich(TextSpan(style: estilo(f < min ? min : f), children: spans), maxLines: maxLines, overflow: TextOverflow.ellipsis, textAlign: align),
      );
    });
  }
}

/// Uma linha de texto que nunca é cortada: se for maior que a caixa, a letra encolhe.
class TextoUmaLinha extends StatelessWidget {
  const TextoUmaLinha(this.texto, {super.key, required this.tamanho, this.cor = Colors.white, this.peso = FontWeight.w700});
  final String texto;
  final double tamanho;
  final Color cor;
  final FontWeight peso;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(texto, maxLines: 1, softWrap: false, style: TextStyle(fontSize: tamanho, color: cor, fontWeight: peso, shadows: const [Shadow(color: Color(0xCC000814), blurRadius: 3)])),
      );
}

/// Uma face da carta de setup: a arte (frente ou verso, na cor da raridade) com os textos do cadastro por cima e, na frente,
/// o desenho do padrão. Tudo é medido na arte de 768 x 1108 e escala com [largura]; em cartas pequenas só ficam o desenho e o nome.
class CartaSetup extends StatelessWidget {
  const CartaSetup({super.key, required this.setup, required this.largura, this.verso = false});
  final Map<String, dynamic> setup;
  final double largura;
  final bool verso;

  // por enquanto toda carta de setup usa a arte e o rótulo comum (as raridades virão depois)
  String get _rar => 'comum';
  Map get _c => (setup['carta'] as Map?) ?? const {};
  String _t(String k) => '${_c[k] ?? ''}';

  String get _gatilho {
    final g = _t('gatilho');
    if (g.isNotEmpty) return g;
    final r = '${setup['resumo'] ?? ''}';
    return r.length > 90 ? '${r.substring(0, 87)}…' : r;
  }

  @override
  Widget build(BuildContext context) {
    final k = largura / 768;
    final alt = largura * proporcaoCartaSetup;
    final (_, clara, _) = coresRaridade[_rar]!;
    final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 2;
    Widget caixa(double x0, double y0, double x1, double y1, Widget f) => Positioned(left: x0 * k, top: y0 * k, width: (x1 - x0) * k, height: (y1 - y0) * k, child: f);
    final detalhado = largura >= 200;
    return SizedBox(
      width: largura,
      height: alt,
      child: Stack(children: [
        Positioned.fill(child: Image.asset('assets/cartas_setup/${verso ? 'verso' : 'frente'}_$_rar.webp', fit: BoxFit.fill, cacheWidth: (largura * dpr).round().clamp(200, 768), filterQuality: FilterQuality.medium)),
        ...(verso ? _verso(k, clara, caixa) : _frente(k, clara, caixa, detalhado)),
      ]),
    );
  }

  List<Widget> _frente(double k, Color clara, Widget Function(double, double, double, double, Widget) caixa, bool detalhado) {
    final dir = '${setup['direcao']}';
    final (dirTxt, dirCor) = switch (dir) { 'venda' => ('▼ Venda', _vermelho), 'ambos' => ('▲▼ Ambos', const Color(0xFFFFD76A)), _ => ('▲ Compra', _verde) };
    final tipo = '${setup['tipo']}' == 'candle' ? 'Candle' : '${setup['tipo']}' == 'indicador' ? 'Indicador' : 'Método';
    final alvo = _t('alvo_curto').isEmpty ? 'Alvo' : _t('alvo_curto');
    final cores = (setup['cores'] as Map?) ?? const {};
    Widget rotulo(double cx, String t, Color cor) => caixa(cx - 100, 822, cx + 100, 862, Center(child: TextoUmaLinha(t, tamanho: 30 * k, cor: cor, peso: FontWeight.w900)));
    return [
      if (detalhado) caixa(200, 70, 560, 126, TextoAjustado([TextSpan(text: 'SETUP · ${rotulosRaridade[_rar]}')], max: 34 * k, min: 12 * k, maxLines: 1, cor: clara, peso: FontWeight.w900)),
      caixa(95, 215, 685, 525, CustomPaint(painter: IlustracaoSetup('${setup['id']}', _hex(cores['principal']), _hex(cores['brilho'], const Color(0xFFFFD76A))))),
      caixa(110, 578, 658, 640, TextoAjustado([TextSpan(text: '${setup['nome']}'.toUpperCase())], max: 52 * k, min: 14 * k, maxLines: 1, peso: FontWeight.w900)),
      if (detalhado) ...[
        rotulo(180, tipo, Colors.white),
        rotulo(384, alvo, const Color(0xFFFFD76A)),
        rotulo(587, dirTxt, dirCor),
        caixa(110, 900, 658, 980, TextoAjustado([TextSpan(text: '${setup['subtitulo']}')], max: 28 * k, min: 11 * k, maxLines: 2, cor: const Color(0xFFD6E6FF))),
      ],
    ];
  }

  /// Verso: o nome e o ícone do setup, 3 textos curtos (como funciona, quando ativa, saída sugerida) e o quadro SEU DESEMPENHO com 6 espaços. A arte já traz a moldura,
  /// os títulos e os nomes dos espaços (sem nenhum texto que mude de carta): tudo que muda é escrito aqui. Coordenadas medidas na arte de 768 x 1108.
  List<Widget> _verso(double k, Color clara, Widget Function(double, double, double, double, Widget) caixa) {
    if (largura < 200) return const [];
    final est = (setup['estatisticas'] as Map?) ?? const {};
    int n(String c) => (est[c] as num?)?.toInt() ?? 0;
    final taxa = est['taxa'] as num?, ret = est['retorno_medio'] as num?, lucro = est['lucro_total'] as num?, melhor = est['melhor_entrada'] as num?;
    String pct(num v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${v.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
    String tc(num v) {
      final inteiro = v.abs().toStringAsFixed(2).split('.');
      final milhares = inteiro[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
      return '${v > 0.004 ? '+' : v < -0.004 ? '−' : ''}T\$ $milhares,${inteiro[1]}';
    }

    Color corDe(num? v) => v == null ? Colors.white : (v > 0 ? _verde : (v < 0 ? _vermelho : Colors.white));
    Widget valor(double x0, double y0, double x1, double y1, String t, Color cor) => caixa(x0, y0, x1, y1, Center(child: TextoUmaLinha(t, tamanho: 34 * k, cor: cor, peso: FontWeight.w900)));
    final tipoCandle = '${setup['tipo']}' == 'candle';
    final quando = '${tipoCandle ? 'Ao fechar o candle do padrão' : 'Ao fechar o candle'} · Região: ${_t('regiao')}';
    final alvo = _t('alvo_curto').isEmpty ? _t('alvo') : _t('alvo_curto');
    final saida = 'Stop: ${_t('stop')} | $alvo';
    return [
      caixa(203, 58, 560, 108, TextoAjustado([TextSpan(text: '${setup['nome']}'.toUpperCase())], max: 38 * k, min: 14 * k, maxLines: 1, align: TextAlign.left, peso: FontWeight.w900)),
      caixa(157, 236, 705, 292, TextoAjustado([TextSpan(text: _gatilho)], max: 23 * k, min: 10 * k, maxLines: 2, align: TextAlign.left)),
      caixa(157, 356, 697, 398, TextoAjustado([TextSpan(text: quando)], max: 23 * k, min: 10 * k, maxLines: 2, align: TextAlign.left)),
      caixa(157, 455, 697, 497, TextoAjustado([TextSpan(text: saida)], max: 23 * k, min: 10 * k, maxLines: 2, align: TextAlign.left)),
      valor(55, 650, 374, 708, '${n('ativacoes')}', Colors.white),
      valor(394, 650, 715, 708, '${n('entradas')}', Colors.white),
      valor(55, 780, 374, 836, taxa == null ? '—' : '${taxa.toInt()}%', taxa == null ? Colors.white : (taxa >= 50 ? _verde : _vermelho)),
      valor(394, 780, 715, 836, lucro == null ? '—' : tc(lucro), corDe(lucro)),
      valor(55, 910, 374, 966, ret == null ? '—' : pct(ret), corDe(ret)),
      valor(394, 910, 715, 966, melhor == null ? '—' : tc(melhor), corDe(melhor)),
    ];
  }
}

/// Detector de "segurar": só dispara depois de [duracao] com o dedo parado em cima, mostrando uma barrinha que enche enquanto isso. Mexer o dedo (rolar a tela)
/// ou soltar antes cancela. Não atrapalha toques nem a rolagem do que está em volta.
class SegurarPara extends StatefulWidget {
  const SegurarPara({super.key, required this.child, required this.aoSegurar, this.ativo = true, this.duracao = const Duration(seconds: 2), this.cor = const Color(0xFFFFD76A)});
  final Widget child;
  final VoidCallback aoSegurar;
  final bool ativo;
  final Duration duracao;
  final Color cor;

  @override
  State<SegurarPara> createState() => _SegurarParaState();
}

class _SegurarParaState extends State<SegurarPara> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duracao);
  Offset? _ini;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((st) {
      if (st == AnimationStatus.completed) {
        HapticFeedback.mediumImpact();
        _ini = null;
        _c.reset();
        widget.aoSegurar();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _cancela() {
    _ini = null;
    if (_c.isAnimating || _c.value > 0) _c.reset();      // também quando o toque foi mais curto que um quadro (value ainda 0, mas o relógio já correndo)
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (!widget.ativo) return;
          _ini = e.position;
          _c.forward(from: 0);
        },
        onPointerMove: (e) {
          if (_ini != null && (e.position - _ini!).distance > 22) _cancela();
        },
        onPointerUp: (_) => _cancela(),
        onPointerCancel: (_) => _cancela(),
        child: Stack(children: [
          widget.child,
          Positioned(
            left: 12,
            right: 12,
            bottom: 6,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => _c.value == 0
                  ? const SizedBox.shrink()
                  : ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: _c.value, minHeight: 5, color: widget.cor, backgroundColor: const Color(0x66000000))),
            ),
          ),
        ]),
      );
}

/// Carta que vira para o verso: segure por 2 segundos (a frente tem uma barrinha que enche) e a carta gira mostrando o verso; um toque no verso volta para a frente.
class CartaGirando extends StatefulWidget {
  const CartaGirando({super.key, required this.setup, required this.largura, this.inicialVerso = false});
  final Map<String, dynamic> setup;
  final double largura;
  final bool inicialVerso;

  @override
  State<CartaGirando> createState() => _CartaGirandoState();
}

class _CartaGirandoState extends State<CartaGirando> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: widget.inicialVerso ? 1 : 0);
  late bool _verso = widget.inicialVerso;
  // As faces não mudam durante a virada: ficam prontas e só a rotação é refeita a cada quadro (antes, cada quadro remontava a carta toda).
  late Widget _frente = CartaSetup(setup: widget.setup, largura: widget.largura);
  late Widget _versoW = Transform(alignment: Alignment.center, transform: Matrix4.identity()..rotateY(pi), child: CartaSetup(setup: widget.setup, largura: widget.largura, verso: true));

  @override
  void didUpdateWidget(CartaGirando o) {
    super.didUpdateWidget(o);
    if (o.setup != widget.setup || o.largura != widget.largura) {
      _frente = CartaSetup(setup: widget.setup, largura: widget.largura);
      _versoW = Transform(alignment: Alignment.center, transform: Matrix4.identity()..rotateY(pi), child: CartaSetup(setup: widget.setup, largura: widget.largura, verso: true));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _virar() {
    _verso = !_verso;
    _verso ? _c.forward() : _c.reverse();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        behavior: HitTestBehavior.opaque,      // a arte e o desenho não recebem toques sozinhos: sem isto, tocar no meio da carta não virava
        onTap: _verso ? _virar : null,         // no verso, um toque volta para a frente
        child: SegurarPara(
          ativo: !_verso,                      // na frente: segurar 2 s vira para o verso
          aoSegurar: _virar,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (ctx, _) {
                final ang = Curves.easeInOut.transform(_c.value) * pi;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(ang),
                  child: ang > pi / 2 ? _versoW : _frente,
                );
              },
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(_verso ? 'Toque na carta para voltar à frente' : 'Segure a carta por 2 segundos para ver o verso', style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
    ]);
  }
}

/// Desenho do padrão na janela da carta: velas, linhas e rótulos de cada setup, feitos em código (nada de arte por setup).
class IlustracaoSetup extends CustomPainter {
  IlustracaoSetup(this.id, this.cor, this.brilho, {this.brilhoVelas = false});
  final String id;
  final Color cor, brilho;

  /// Velas com brilho em volta (estilo novo das cartas).
  final bool brilhoVelas;

  // vela = (abertura, máxima, mínima, fechamento) numa escala de 0 a 100
  static const _v = <String, List<List<double>>>{
    'engolfo_alta': [[72, 74, 64, 66], [66, 68, 57, 59], [59, 61, 49, 51], [51, 53, 43, 45], [46, 48, 36, 38], [40, 41, 34, 35], [33, 56, 31, 54], [54, 66, 52, 63], [63, 74, 61, 72]],
    'estrela_cadente': [[28, 36, 26, 34], [34, 44, 32, 42], [42, 52, 40, 50], [50, 60, 48, 58], [58, 68, 56, 66], [66, 76, 64, 74], [76, 98, 74, 75], [74, 76, 62, 64], [64, 66, 50, 52]],
    'martelo': [[78, 80, 70, 72], [72, 74, 63, 65], [65, 67, 56, 58], [58, 60, 49, 51], [51, 53, 42, 44], [44, 46, 36, 38], [38, 41, 14, 40], [41, 53, 39, 51], [51, 62, 49, 60]],
    'larry_williams': [[70, 72, 62, 64], [64, 66, 54, 56], [56, 58, 47, 49], [49, 51, 40, 42], [42, 47, 36, 45], [45, 55, 43, 53], [53, 66, 51, 64], [64, 76, 62, 74], [74, 84, 72, 82]],
    'mark_minervini': [[30, 46, 28, 44], [44, 76, 42, 72], [72, 74, 52, 56], [56, 78, 54, 76], [76, 78, 62, 66], [66, 79, 64, 77], [77, 78, 70, 72], [72, 79, 71, 78], [78, 98, 77, 96]],
    'setup_classico': [[30, 40, 28, 38], [38, 52, 36, 50], [50, 66, 48, 64], [64, 78, 62, 60], [60, 62, 48, 50], [50, 58, 46, 56], [56, 66, 54, 64], [64, 72, 62, 70], [70, 94, 68, 92]],
    'turtle_trading': [[50, 60, 44, 56], [56, 62, 50, 52], [52, 64, 48, 62], [62, 66, 54, 58], [58, 68, 56, 66], [66, 70, 58, 60], [60, 69, 57, 67], [67, 71, 62, 64], [64, 90, 63, 88]],
    'martelo_invertido': [[78, 80, 70, 72], [72, 74, 63, 65], [65, 67, 56, 58], [58, 60, 49, 51], [51, 53, 42, 44], [44, 46, 36, 38], [37, 58, 36, 39], [39, 50, 38, 48], [48, 60, 47, 58]],
    'enforcado': [[28, 36, 26, 34], [34, 44, 32, 42], [42, 52, 40, 50], [50, 60, 48, 58], [58, 68, 56, 66], [66, 76, 64, 74], [75, 77, 56, 76], [75, 76, 64, 66], [66, 67, 52, 54]],
    'engolfo_baixa': [[28, 36, 26, 34], [34, 43, 32, 41], [41, 51, 39, 49], [49, 57, 47, 55], [54, 64, 52, 62], [60, 66, 59, 65], [67, 69, 44, 46], [46, 48, 34, 37], [37, 39, 26, 28]],
    'penetracao': [[84, 86, 76, 78], [78, 80, 70, 72], [72, 74, 64, 66], [66, 68, 58, 60], [60, 62, 52, 54], [54, 55, 36, 38], [35, 49, 33, 47], [47, 58, 46, 56], [56, 66, 55, 64]],
    'nuvem_negra': [[16, 24, 14, 22], [22, 30, 20, 28], [28, 36, 26, 34], [34, 42, 32, 40], [40, 48, 38, 46], [46, 64, 45, 62], [65, 67, 51, 53], [53, 54, 42, 44], [44, 45, 34, 36]],
    'harami_alta': [[84, 86, 76, 78], [78, 80, 70, 72], [72, 74, 64, 66], [66, 68, 58, 60], [60, 62, 52, 54], [54, 55, 36, 38], [41, 48, 40, 47], [47, 56, 46, 54], [54, 64, 53, 62]],
    'estrela_manha': [[86, 88, 78, 80], [80, 82, 72, 74], [74, 76, 66, 68], [68, 70, 60, 62], [62, 63, 44, 46], [44, 46, 38, 42], [43, 60, 42, 58], [58, 68, 57, 66], [66, 76, 65, 74]],
    'estrela_noite': [[14, 22, 12, 20], [20, 28, 18, 26], [26, 34, 24, 32], [32, 40, 30, 38], [38, 56, 37, 54], [56, 62, 54, 58], [57, 58, 40, 42], [42, 43, 32, 34], [34, 35, 24, 26]],
    'tres_soldados': [[50, 54, 42, 44], [44, 48, 38, 40], [40, 44, 34, 36], [36, 40, 32, 38], [38, 40, 34, 36], [36, 50, 35, 49], [44, 62, 43, 61], [56, 75, 55, 74], [74, 84, 72, 82]],
    'ind_mm_cruzamento': [[70, 72, 62, 64], [64, 66, 54, 56], [56, 58, 47, 49], [49, 51, 40, 42], [42, 47, 36, 45], [45, 55, 43, 53], [53, 66, 51, 64], [64, 76, 62, 74], [74, 84, 72, 82]],
    'ind_ifr': [[78, 80, 70, 72], [72, 74, 63, 65], [65, 67, 56, 58], [58, 60, 49, 51], [51, 53, 42, 44], [44, 46, 36, 38], [38, 48, 37, 47], [47, 56, 46, 55], [55, 64, 54, 62]],
    'ind_tendencia': [[28, 36, 26, 34], [34, 43, 32, 41], [41, 51, 39, 49], [49, 57, 47, 55], [54, 64, 52, 62], [60, 66, 59, 65], [64, 66, 50, 52], [52, 54, 42, 44], [44, 46, 34, 36]],
    'ind_vwap': [[40, 47, 39, 46], [46, 53, 45, 52], [52, 61, 51, 60], [60, 63, 56, 57], [57, 58, 54, 55], [55, 56, 53, 54], [54, 60, 51, 59], [59, 66, 58, 65], [65, 72, 64, 71]],
    'ind_volume': [[78, 80, 70, 72], [72, 74, 63, 65], [65, 67, 56, 58], [58, 60, 49, 51], [51, 53, 42, 44], [44, 46, 30, 34], [34, 40, 26, 38], [38, 50, 37, 48], [48, 58, 47, 56]],
    'ind_adx': [[50, 56, 46, 52], [52, 56, 48, 50], [50, 55, 46, 53], [53, 57, 49, 51], [51, 58, 50, 57], [57, 64, 56, 63], [63, 71, 62, 70], [70, 78, 69, 77], [77, 86, 76, 85]],
    'ind_macd': [[30, 38, 28, 36], [36, 46, 34, 44], [44, 56, 42, 54], [54, 62, 50, 58], [58, 59, 48, 50], [50, 54, 46, 52], [52, 60, 50, 58], [58, 66, 56, 64], [64, 65, 54, 56]],
    'ind_obv': [[50, 56, 46, 52], [52, 58, 48, 50], [50, 54, 44, 48], [48, 56, 46, 54], [54, 57, 49, 51], [51, 55, 47, 53], [53, 57, 50, 55], [55, 58, 52, 56], [56, 64, 55, 63]],
    'ind_ichimoku': [[64, 66, 56, 58], [58, 60, 50, 52], [52, 54, 45, 47], [47, 52, 44, 50], [50, 54, 47, 52], [52, 56, 50, 54], [54, 59, 52, 57], [57, 66, 56, 65], [65, 74, 64, 72]],
    'ind_fibonacci': [[30, 36, 28, 34], [34, 46, 33, 44], [44, 58, 43, 56], [56, 70, 55, 68], [68, 72, 60, 62], [62, 63, 52, 54], [54, 55, 44, 47], [46, 56, 44, 54], [54, 64, 53, 62]],
    'ind_poc': [[46, 52, 44, 50], [50, 52, 44, 46], [46, 51, 45, 49], [49, 62, 48, 60], [60, 68, 58, 66], [66, 67, 56, 58], [58, 59, 47, 52], [52, 60, 50, 58], [58, 66, 57, 64]],
    'ind_gap': [[30, 36, 28, 34], [34, 40, 32, 38], [38, 44, 36, 42], [42, 48, 40, 46], [46, 52, 44, 50], [50, 56, 48, 54], [64, 66, 52, 53], [53, 54, 44, 46], [46, 48, 38, 40]],
    'tres_corvos': [[50, 58, 46, 56], [56, 62, 52, 60], [60, 66, 56, 64], [64, 68, 60, 62], [62, 66, 60, 64], [64, 65, 50, 51], [56, 57, 38, 39], [44, 45, 25, 26], [26, 28, 16, 18]],
  };

  /// Padrões de candle desenhados do mesmo jeito: (primeira vela, última vela, rótulo, linha (valor, texto) ou null, alta?).
  static const _padrao = <String, (int, int, String, (double, String)?, bool)>{
    'martelo_invertido': (6, 6, 'Martelo invertido', (35, 'Suporte'), true),
    'enforcado': (6, 6, 'Enforcado', (78, 'Resistência'), false),
    'engolfo_baixa': (5, 6, 'Engolfo', (70, 'Resistência'), false),
    'penetracao': (5, 6, 'Penetração', (32, 'Suporte'), true),
    'nuvem_negra': (5, 6, 'Nuvem negra', (68, 'Resistência'), false),
    'harami_alta': (5, 6, 'Harami', (35, 'Suporte'), true),
    'estrela_manha': (4, 6, 'Estrela da manhã', (37, 'Suporte'), true),
    'estrela_noite': (4, 6, 'Estrela da noite', (63, 'Resistência'), false),
    'tres_soldados': (5, 7, '3 soldados', null, true),
    'tres_corvos': (5, 7, '3 corvos', null, false),
  };

  /// Indicadores: linhas sobre o preço, um painel embaixo (oscilador ou volume, com níveis) e a vela do sinal.
  /// (linhas sobre o preço [(rótulo, valores)], painel (rótulo, valores, níveis, barras?) ou null, vela do sinal, rótulo do sinal, alta?, linha horizontal)
  static const _ind = <String, (List<(String, List<double>)>, (String, List<double>, List<double>, bool)?, int, String, bool, (double, String)?)>{
    'ind_mm_cruzamento': ([('MME 9', [66, 60, 54, 48, 45, 47, 53, 62, 72]), ('MME 21', [62, 60, 57, 54, 51, 50, 51, 54, 59])], null, 6, 'Cruzou', true, null),
    'ind_ifr': ([], ('IFR', [55, 45, 38, 30, 24, 20, 33, 44, 52], [30, 70], false), 6, 'Saiu dos 30', true, null),
    'ind_tendencia': ([('LTA', [26, 32.5, 39, 45.5, 52, 58.5, 65, 71.5, 78])], null, 6, 'Rompeu', false, null),
    'ind_vwap': ([('VWAP', [41, 44, 47, 50, 51, 52, 53, 54, 56])], null, 6, 'Repique', true, null),
    'ind_volume': ([], ('Volume', [10, 12, 11, 13, 14, 18, 48, 14, 12], [], true), 6, 'Clímax', true, null),
    'ind_adx': ([], ('ADX', [12, 13, 14, 15, 18, 21, 27, 32, 36], [25], false), 6, 'Passou de 25', true, null),
    'ind_macd': ([], ('MACD', [8, 18, 26, 28, 18, 12, 16, 20, 14], [], false), 7, 'Divergência', false, null),
    'ind_obv': ([], ('OBV', [10, 14, 12, 18, 20, 22, 28, 34, 40], [], false), 7, 'Recorde', true, null),
    'ind_ichimoku': ([('Nuvem', [58, 57, 56, 55, 54, 53, 52, 52, 52]), ('', [50, 51, 52, 53, 54, 55, 56, 57, 58])], null, 7, 'Atravessou', true, null),
    'ind_fibonacci': ([], null, 7, 'Reagiu', true, (44.8, '61,8%')),
    'ind_poc': ([], null, 6, 'Repique', true, (48, 'POC')),
    'ind_gap': ([], null, 6, 'Gap falhou', false, (56, 'Gap')),
  };

  @override
  void paint(Canvas c, Size s) {
    final velas = _v[id] ?? _v['engolfo_alta']!;
    final n = velas.length;
    final ind = _ind[id];
    final comVolume = id == 'mark_minervini' || id == 'setup_classico' || ind?.$2 != null;
    final x0 = s.width * 0.05, larg = s.width * 0.9, topo = s.height * 0.12, alt = s.height * (comVolume ? 0.56 : 0.72);
    final lo = velas.map((v) => v[2]).reduce(min) - 3, hi = velas.map((v) => v[1]).reduce(max) + 3;
    double y(double v) => topo + (hi - v) / (hi - lo) * alt;
    final passo = larg / n, corpo = passo * 0.52;
    final tp = Paint()..color = cor.withValues(alpha: .9);

    void texto(String t, double x, double yy, {Color? c0, double f = 0.085, TextAlign al = TextAlign.left}) {
      final p = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Nunito', color: c0 ?? brilho, fontSize: s.height * f, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Color(0xFF000814), blurRadius: 4)])), textDirection: TextDirection.ltr)..layout();
      p.paint(c, Offset(al == TextAlign.right ? x - p.width : x, yy));
    }

    void linha(double v, String rot, {bool tracejada = true, Color? col}) {
      final yy = y(v);
      final p = Paint()
        ..color = (col ?? brilho).withValues(alpha: .9)
        ..strokeWidth = 2.4;
      if (tracejada) {
        for (var x = x0; x < x0 + larg; x += 14) {
          c.drawLine(Offset(x, yy), Offset(min(x + 8, x0 + larg), yy), p);
        }
      } else {
        c.drawLine(Offset(x0, yy), Offset(x0 + larg, yy), p);
      }
      texto(rot, x0 + larg, yy - s.height * 0.11, al: TextAlign.right, c0: col ?? brilho);
    }

    void desenhaVela(int i, {bool destaque = false}) {
      final v = velas[i];
      final alta = v[3] >= v[0];
      final col = alta ? _verde : _vermelho;
      final cx = x0 + passo * (i + .5);
      c.drawLine(Offset(cx, y(v[1])), Offset(cx, y(v[2])), Paint()..color = col..strokeWidth = 3);
      final r = Rect.fromLTRB(cx - corpo / 2, y(max(v[0], v[3])), cx + corpo / 2, max(y(min(v[0], v[3])), y(max(v[0], v[3])) + 3));
      if (brilhoVelas) c.drawRRect(RRect.fromRectAndRadius(r.inflate(destaque ? 6 : 2), const Radius.circular(6)), Paint()..color = col.withValues(alpha: destaque ? .75 : .45)..maskFilter = MaskFilter.blur(BlurStyle.normal, destaque ? 12 : 6));
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..color = col);
      if (destaque) c.drawRRect(RRect.fromRectAndRadius(r.inflate(5), const Radius.circular(5)), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = brilho);
    }

    void caixaDestaque(int a, int b, {String? rot}) {
      final r = Rect.fromLTRB(x0 + passo * a + 2, topo - 4, x0 + passo * (b + 1) - 2, topo + alt + 4);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(10)), Paint()..color = brilho.withValues(alpha: .09));
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(10)), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = brilho.withValues(alpha: .8));
      if (rot != null) texto(rot, r.left + 4, r.bottom + s.height * 0.015, f: 0.075);
    }

    void seta(double xx, double v0, double v1, Color col) {
      final p = Paint()..color = col..strokeWidth = 4..strokeCap = StrokeCap.round;
      final a = Offset(xx, y(v0)), b = Offset(xx, y(v1));
      c.drawLine(a, b, p);
      final dy = v1 > v0 ? 12.0 : -12.0;      // ponta de cima: as asas descem; ponta de baixo: as asas sobem
      c.drawLine(b, Offset(b.dx - 9, b.dy + dy), p);
      c.drawLine(b, Offset(b.dx + 9, b.dy + dy), p);
    }

    // fundo de grade leve
    final g = Paint()..color = Colors.white.withValues(alpha: .05)..strokeWidth = 1;
    for (var i = 1; i < 5; i++) {
      c.drawLine(Offset(x0, topo + alt * i / 5), Offset(x0 + larg, topo + alt * i / 5), g);
    }

    if (ind != null) {
      if (ind.$6 != null) linha(ind.$6!.$1, ind.$6!.$2);
      if (id == 'ind_ichimoku') {
        final nuvem = Path();
        final a = ind.$1[0].$2, b = ind.$1[1].$2;
        for (var i = 0; i < n; i++) {
          final p = Offset(x0 + passo * (i + .5), y(a[i]));
          i == 0 ? nuvem.moveTo(p.dx, p.dy) : nuvem.lineTo(p.dx, p.dy);
        }
        for (var i = n - 1; i >= 0; i--) {
          nuvem.lineTo(x0 + passo * (i + .5), y(b[i]));
        }
        c.drawPath(nuvem, Paint()..color = cor.withValues(alpha: .28));
      }
      for (var i = 0; i < n; i++) {
        desenhaVela(i, destaque: i == ind.$3);
      }
      final cores = [brilho, cor];
      c.save();
      c.clipRect(Rect.fromLTWH(x0, topo - 6, larg, alt + 12));
      for (final (k, (_, vals)) in ind.$1.indexed) {
        final m = Path();
        for (var i = 0; i < n; i++) {
          final p = Offset(x0 + passo * (i + .5), y(vals[i]));
          i == 0 ? m.moveTo(p.dx, p.dy) : m.lineTo(p.dx, p.dy);
        }
        c.drawPath(m, Paint()..style = PaintingStyle.stroke..strokeWidth = 3.4..color = cores[k % 2]);
      }
      c.restore();
      for (final (k, (rot, _)) in ind.$1.indexed) {
        if (rot.isNotEmpty) texto(rot, x0 + k * larg * 0.3, topo - s.height * 0.09, f: 0.07, c0: cores[k % 2]);
      }
      final pn = ind.$2;
      if (pn != null) {
        final pTopo = topo + alt + s.height * 0.05, pAlt = s.height * 0.13;
        final lo2 = [...pn.$2, ...pn.$3].reduce(min) - 4, hi2 = [...pn.$2, ...pn.$3].reduce(max) + 4;
        double y2(double v) => pTopo + (hi2 - v) / (hi2 - lo2) * pAlt;
        for (final nv in pn.$3) {
          for (var x = x0; x < x0 + larg; x += 12) {
            c.drawLine(Offset(x, y2(nv)), Offset(min(x + 6, x0 + larg), y2(nv)), Paint()..color = Colors.white.withValues(alpha: .45)..strokeWidth = 1.6);
          }
        }
        if (pn.$4) {
          for (var i = 0; i < n; i++) {
            final cx = x0 + passo * (i + .5);
            c.drawRect(Rect.fromLTRB(cx - corpo / 2, y2(pn.$2[i]), cx + corpo / 2, pTopo + pAlt), Paint()..color = (i == ind.$3 ? brilho : cor).withValues(alpha: .7));
          }
        } else {
          final m = Path();
          for (var i = 0; i < n; i++) {
            final p = Offset(x0 + passo * (i + .5), y2(pn.$2[i]));
            i == 0 ? m.moveTo(p.dx, p.dy) : m.lineTo(p.dx, p.dy);
          }
          c.drawPath(m, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = brilho);
        }
        texto(pn.$1, x0, pTopo + pAlt + s.height * 0.01, f: 0.07);
      }
      texto(ind.$4, x0 + larg, topo - s.height * 0.09, al: TextAlign.right, f: 0.07, c0: ind.$5 ? _verde : _vermelho);
      c.drawRect(Rect.fromLTWH(x0, topo + alt + 1, larg, 0), tp);
      return;
    }

    switch (id) {
      case 'engolfo_alta':
        linha(34, 'Suporte');
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        caixaDestaque(5, 6, rot: 'Engolfo');
        seta(x0 + passo * 8.4, 64, 80, _verde);
      case 'estrela_cadente':
        linha(97, 'Resistência');
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        caixaDestaque(6, 6, rot: 'Estrela');
        seta(x0 + passo * 8.4, 66, 48, _vermelho);
      case 'martelo':
        linha(16, 'Suporte');
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        caixaDestaque(6, 6, rot: 'Martelo');
        seta(x0 + passo * 8.4, 52, 68, _verde);
      case 'larry_williams':
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        final m = Path();
        const med = [66, 60, 54, 48, 45, 47, 53, 62, 72];
        for (var i = 0; i < n; i++) {
          final p = Offset(x0 + passo * (i + .5), y(med[i].toDouble()));
          i == 0 ? m.moveTo(p.dx, p.dy) : m.lineTo(p.dx, p.dy);
        }
        c.drawPath(m, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..color = brilho);
        texto('MME 9', x0, topo - s.height * 0.06, f: 0.075);
        desenhaVela(5, destaque: true);
        final gy = y(velas[5][1]);
        for (var x = x0 + passo * 5.5; x < x0 + larg; x += 14) {
          c.drawLine(Offset(x, gy), Offset(x + 8, gy), Paint()..color = brilho..strokeWidth = 2.4);
        }
        texto('Gatilho', x0 + larg, gy - s.height * 0.11, al: TextAlign.right);
      case 'mark_minervini':
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        linha(80, 'Pivô');
        // volume secando e o pico no rompimento
        const vol = [34, 40, 30, 28, 20, 16, 12, 10, 44];
        for (var i = 0; i < n; i++) {
          final cx = x0 + passo * (i + .5);
          final h = alt * 0.0035 * vol[i] * 30 / 10;
          c.drawRect(Rect.fromLTRB(cx - corpo / 2, topo + alt + s.height * 0.16 - h, cx + corpo / 2, topo + alt + s.height * 0.16), Paint()..color = (i == n - 1 ? brilho : cor).withValues(alpha: .55));
        }
        texto('Contrações + volume secando', x0, topo + alt + s.height * 0.17, f: 0.07);
      case 'setup_classico':
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        linha(79, 'Pivô de alta');
        const vol = [18, 16, 20, 24, 14, 12, 14, 16, 46];
        for (var i = 0; i < n; i++) {
          final cx = x0 + passo * (i + .5);
          final h = alt * 0.0035 * vol[i] * 30 / 10;
          c.drawRect(Rect.fromLTRB(cx - corpo / 2, topo + alt + s.height * 0.16 - h, cx + corpo / 2, topo + alt + s.height * 0.16), Paint()..color = (i == n - 1 ? brilho : cor).withValues(alpha: .55));
        }
        texto('Volume acima da média', x0, topo + alt + s.height * 0.17, f: 0.07);
      case 'turtle_trading':
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        final canal = Path();
        const topos = [62, 62, 64, 66, 68, 70, 70, 71, 71];
        for (var i = 0; i < n; i++) {
          final x = x0 + passo * i, xf = x0 + passo * (i + 1);
          i == 0 ? canal.moveTo(x, y(topos[i].toDouble())) : canal.lineTo(x, y(topos[i].toDouble()));
          canal.lineTo(xf, y(topos[i].toDouble()));
        }
        c.drawPath(canal, Paint()..style = PaintingStyle.stroke..strokeWidth = 3.2..color = brilho);
        texto('Canal de máximas', x0, topo - s.height * 0.07, f: 0.07);
        seta(x0 + passo * 8.4, 66, 84, _verde);
      default:
        final pd = _padrao[id];
        if (pd != null && pd.$4 != null) linha(pd.$4!.$1, pd.$4!.$2);
        for (var i = 0; i < n; i++) {
          desenhaVela(i);
        }
        if (pd != null) {
          caixaDestaque(pd.$1, pd.$2, rot: pd.$3);
          final ult = velas[n - 1][3];
          seta(x0 + passo * 8.4, ult + (pd.$5 ? -8 : 8), ult + (pd.$5 ? 10 : -10), pd.$5 ? _verde : _vermelho);
        }
    }
    c.drawRect(Rect.fromLTWH(x0, topo + alt + 1, larg, 0), tp);
  }

  @override
  bool shouldRepaint(IlustracaoSetup o) => o.id != id || o.cor != cor || o.brilho != brilho || o.brilhoVelas != brilhoVelas;
}
