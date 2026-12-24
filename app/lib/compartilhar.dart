import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import 'corpo_inteiro.dart';
import 'efeitos_home.dart' show Efeitos;
import 'escudo.dart';
import 'pecas_ouro.dart' show DiscoOuro, barlow;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado, verdeResultado;
import 'resultado_palco.dart' show FachosResultado, FestaResultado;
import 'resultado_partida.dart';

/// Entrega a imagem ao menu de compartilhar do Android. Os testes trocam esta função por uma falsa.
Future<void> Function(Uint8List png, String texto) compartilharPng = _compartilharDeVerdade;

Future<void> _compartilharDeVerdade(Uint8List png, String texto) async {
  final f = File('${Directory.systemTemp.path}/resultado_tickerhunters.png');
  await f.writeAsBytes(png, flush: true);
  await Share.shareXFiles([XFile(f.path, mimeType: 'image/png')], text: texto);
}

/// Guarda a imagem na galeria do aparelho; devolve false se a pessoa não deu permissão. Os testes trocam esta função por uma falsa.
Future<bool> Function(Uint8List png) salvarPng = _salvarDeVerdade;

Future<bool> _salvarDeVerdade(Uint8List png) async {
  if (!await Gal.requestPermission()) return false;
  await Gal.putImageBytes(png, name: 'tickerhunters_${DateTime.now().millisecondsSinceEpoch}');
  return true;
}

String _textoDe(ResultadoPartida r) => switch (r.estado) {
      'vitoria' => 'Venci um duelo de trading no TickerHunters! 🏆 Bora tentar me vencer?',
      'empate' => 'Empatei um duelo de trading no TickerHunters. Bora a revanche?',
      _ => 'Perdi um duelo no TickerHunters, mas aprendi. Bora a revanche?',
    };

const _noite = 0xFF0B1A33;

/// A imagem que vai para as redes (3:4): a arena, o personagem do jogador, a liga, o lucro, os pontos e os troféus.
/// Nada que identifique a conta: sem e-mail e sem o nome de ninguém. Medidas em pontos da tela aprovada (1191 x 1588).
class CartaCompartilhar extends StatelessWidget {
  const CartaCompartilhar({super.key, required this.r, required this.u, required this.tempo, this.avatar});
  final ResultadoPartida r;
  final double u;
  final Object? avatar;

  /// Segundos de cena: fogos, estrelas e papéis se mexem na prévia.
  final ValueNotifier<double> tempo;

  static const largura = 1191.0, altura = 1588.0;

  /// O quadro da comemoração com os dois punhos no alto.
  static final _pose = ValueNotifier<double>(36.5 / 12);

  @override
  Widget build(BuildContext context) {
    final venci = r.estado == 'vitoria', empate = r.estado == 'empate';
    final t = r.trofeus, delta = (t?['delta'] as num?)?.toInt(), dv = (t?['dv'] as Map?) ?? const {}, liga = '${dv['nome'] ?? ''}'.replaceFirst('Liga ', '');
    final m = empate ? Movimento.pronto : (venci ? Movimento.festa : Movimento.triste), corpo = .6425 * u, z = CorpoInteiro.tamanho(m, corpo), pes = CorpoInteiro.pes(m, corpo);
    final x = dv.isEmpty ? 595.5 : 374.0;
    Widget em(double l, double c, double w, double h, Widget f) => Positioned(left: l * u, top: c * u, width: w * u, height: h * u, child: f);
    Widget linha(String s, double tam, Color cor) => FittedBox(fit: BoxFit.scaleDown, child: Text(s, maxLines: 1, textScaler: TextScaler.noScaling, style: barlow(tam * u, forte: true, cor: cor).copyWith(shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, 3 * u), blurRadius: 4 * u)])));
    final numeros = [
      ('LUCRO', r.pnl == null ? '—' : ResultadoPartida.moeda(r.pnl!), (r.pnl ?? 0) < 0 ? const Color(0xFFFF6B63) : verdeResultado),
      ('PONTOS', r.pontos == null ? '—' : ResultadoPartida.num1(r.pontos!, sinal: false), const Color(0xFF4FB8F0)),
      if (delta != null) ('TROFÉUS', '${delta > 0 ? '+' : (delta < 0 ? '−' : '')}${delta.abs()}', const Color(0xFFF0BC4E)),
    ];
    final lp = numeros.length == 3 ? 325.0 : 501.0;
    return SizedBox(
      width: largura * u,
      height: altura * u,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(46 * u),
        child: Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: Color(_noite)),
          Positioned(left: 0, right: 0, top: 140 * u, child: ShaderMask(blendMode: BlendMode.dstIn, shaderCallback: (q) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xFF000000)], stops: [0, .12]).createShader(q), child: Image.asset('assets/resultado/palco.webp', fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium))),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000B1A33), Color(0x000B1A33), Color(0xE60B1A33)], stops: [0, .72, .94]))),
          em(x - 338, 91, largura, 1390, CustomPaint(painter: FachosResultado(u, u, empate ? null : 338, sozinho: true))),
          em(0, 46, largura, 1390, RepaintBoundary(child: CustomPaint(painter: FestaResultado(tempo, u, u, venci)))),
          em(x - 262, 1186, 524, 233, Image.asset('assets/resultado/podio_${venci ? 'ouro' : 'prata'}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
          Positioned(left: x * u - pes.dx, top: 1244 * u - pes.dy, width: z.width, height: z.height, child: CorpoInteiro(movimento: m, avatar: avatar, tempo: _pose, escala: corpo, parado: !venci)),
          em(282, 189, 627, 374, Image.asset('assets/resultado/t_${r.estado}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
          em(453, 36, 285, 154, Image.asset('assets/resultado/logo_ouro.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium, semanticLabel: 'TickerHunters')),
          if (dv.isNotEmpty) ...[
            em(696, 688, 366, 366, Escudo.de(dv, tamanho: 366 * u)),
            em(654, 1075, 450, 70, linha('LIGA ${liga.toUpperCase()}', 55, const Color(0xFFF0C565))),
          ],
          for (final (i, (nome, valor, cor)) in numeros.indexed)
            em(
              81 + i * 352 * (lp / 325),
              1313,
              lp,
              160,
              DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(30 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE2C077), Color(0xFFB48A45)])),
                child: Container(
                  margin: EdgeInsets.all(6 * u),
                  padding: EdgeInsets.fromLTRB(14 * u, 12 * u, 14 * u, 10 * u),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(25 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16305A), Color(0xFF0F2243)])),
                  child: Column(children: [
                    SizedBox(height: 50 * u, child: linha(nome, 41, Colors.white)),
                    Expanded(
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(child: linha(valor, 60, cor)),
                        if (nome == 'TROFÉUS') Padding(padding: EdgeInsets.only(left: 12 * u), child: Image.asset('assets/inicio/trofeu_ouro.webp', width: 62 * u, height: 62 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          CustomPaint(painter: _Moldura(u)),
          em(300, 1518, 591, 60, Center(child: linha(venci ? 'VOCÊ CONSEGUE ME VENCER?' : 'BORA PRA REVANCHE?', 44, const Color(0xFF14284A)))),
        ]),
      ),
    );
  }
}

/// A moldura dourada do cartão, com os cantos cheios e rebites, e a placa de baixo.
class _Moldura extends CustomPainter {
  const _Moldura(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset.zero & z;
    // retângulo com os quatro cantos mordidos por um arco
    Path vao(double d, double raio) {
      final q = a.deflate(d * u), k = Radius.circular(raio * u), e = raio * u;
      return Path()
        ..moveTo(q.left + e, q.top)
        ..lineTo(q.right - e, q.top)
        ..arcToPoint(Offset(q.right, q.top + e), radius: k, clockwise: false)
        ..lineTo(q.right, q.bottom - e)
        ..arcToPoint(Offset(q.right - e, q.bottom), radius: k, clockwise: false)
        ..lineTo(q.left + e, q.bottom)
        ..arcToPoint(Offset(q.left, q.bottom - e), radius: k, clockwise: false)
        ..lineTo(q.left, q.top + e)
        ..arcToPoint(Offset(q.left + e, q.top), radius: k, clockwise: false)
        ..close();
    }

    final ouro = Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE6C47A), Color(0xFFC79A4C), Color(0xFFE9CB86), Color(0xFFB98A40), Color(0xFFD9B265)], stops: [0, .28, .5, .75, 1]).createShader(a);
    Path entre(Path fora, Path dentro) => Path.combine(PathOperation.difference, fora, dentro);
    c.drawPath(entre(vao(19, 53), vao(33, 57)), Paint()..color = const Color(0xFF0C1B38));
    c.drawPath(entre(Path()..addRect(a), vao(19, 53)), ouro);
    c.drawPath(vao(36, 57), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * u
      ..shader = ouro.shader);
    c.drawPath(vao(19, 53), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * u
      ..color = const Color(0xFF8A642C));
    for (final o in [Offset(36 * u, 36 * u), Offset(z.width - 36 * u, 36 * u), Offset(36 * u, z.height - 36 * u), Offset(z.width - 36 * u, z.height - 36 * u)]) {
      final b = Rect.fromCircle(center: o, radius: 13 * u);
      c.drawCircle(o, 15 * u, Paint()..color = const Color(0xFF8A642C));
      c.drawCircle(o, 13 * u, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.4), colors: [Color(0xFFFFEDB8), Color(0xFFD6AE5F), Color(0xFFA97C38)]).createShader(b));
    }
    // a placa da pergunta
    Path placa(double d) => Path()
      ..moveTo((284 - d * .4) * u, (1511 - d) * u)
      ..lineTo((907 + d * .4) * u, (1511 - d) * u)
      ..quadraticBezierTo((918 + d) * u, (1511 - d) * u, (924 + d) * u, 1524 * u)
      ..lineTo((955 + d) * u, z.height)
      ..lineTo((236 - d) * u, z.height)
      ..lineTo((267 - d) * u, 1524 * u)
      ..quadraticBezierTo((273 - d) * u, (1511 - d) * u, (284 - d * .4) * u, (1511 - d) * u)
      ..close();
    c.drawPath(placa(5), Paint()..color = const Color(0xFF7D5A28));
    c.drawPath(placa(0), Paint()..shader = const LinearGradient(colors: [Color(0xFFC0924A), Color(0xFFEFD493), Color(0xFFF3DC9F), Color(0xFFEFD493), Color(0xFFC0924A)], stops: [0, .3, .5, .7, 1]).createShader(Rect.fromLTRB(236 * u, 1511 * u, 955 * u, z.height)));
  }

  @override
  bool shouldRepaint(_Moldura o) => o.u != u;
}

/// Abre a tela com a prévia da imagem e os botões de compartilhar e de salvar na galeria.
Future<void> abrirCompartilhar(BuildContext context, ResultadoPartida r, {Object? avatar}) => Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => CompartilharTela(r: r, avatar: avatar),
      transitionsBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    ));

/// A tela Compartilhar. Medidas em pontos da tela aprovada (1449 x 2576).
class CompartilharTela extends StatefulWidget {
  const CompartilharTela({super.key, required this.r, this.avatar});
  final ResultadoPartida r;
  final Object? avatar;

  @override
  State<CompartilharTela> createState() => _CompartilharTelaState();
}

class _CompartilharTelaState extends State<CompartilharTela> with SingleTickerProviderStateMixin {
  final _foto = GlobalKey(), _t = ValueNotifier<double>(_cheia);
  Ticker? _tk;
  bool _ocupado = false;
  double _u = 1;

  /// Um instante da cena com os fogos abertos: a imagem sai sempre bonita.
  static const _cheia = 61.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tk == null && Efeitos.ligados(context)) _tk = createTicker((d) => _ocupado ? null : _t.value = _cheia + d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _tk?.dispose();
    _t.dispose();
    super.dispose();
  }

  Future<void> _manda(Future<void> Function(Uint8List png) destino, String falha) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    _t.value = _cheia;
    try {
      SchedulerBinding.instance.scheduleFrame();
      await SchedulerBinding.instance.endOfFrame;
      final b = _foto.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1080 / (CartaCompartilhar.largura * _u));
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      img.dispose();
      await destino(bytes);
    } catch (_) {
      _avisa(falha);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _avisa(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  void _compartilha() => _manda((png) => compartilharPng(png, _textoDe(widget.r)), 'Não consegui compartilhar agora. Tente de novo.');

  void _salva() => _manda((png) async => _avisa(await salvarPng(png) ? 'Imagem salva na galeria!' : 'Permita o acesso às fotos para salvar a imagem.'), 'Não consegui salvar agora. Tente de novo.');

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0C1A35),
        body: Stack(fit: StackFit.expand, children: [
          // a mesma arena, desfocada e escura
          RepaintBoundary(child: ClipRect(child: FractionalTranslation(translation: const Offset(0, .11), child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 3.5, sigmaY: 3.5, tileMode: TileMode.clamp), child: Transform.scale(scale: 1.12, child: Image.asset('assets/resultado/palco.webp', fit: BoxFit.cover)))))),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C1A35), Color(0xD90C1A35), Color(0x590C1A35), Color(0x590C1A35), Color(0xF20C1A35)], stops: [.12, .22, .36, .58, .78]))),
          SafeArea(
            child: LayoutBuilder(builder: (_, c) {
              // nas telas compridas, as folgas de cima e de baixo crescem juntas
              final u = _u = min(c.maxWidth / 1449, c.maxHeight / 2500), folga = max(0.0, c.maxHeight - 2500 * u);
              Widget em(double l, double t, double w, double h, Widget f) => Positioned(left: l * u, top: (t - 40) * u, width: w * u, height: h * u, child: f);
              Text rot(String s, double tam) => Text(s, textScaler: TextScaler.noScaling, style: barlow(tam * u, forte: true).copyWith(shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, 3 * u), blurRadius: 4 * u)]));
              return Padding(
                padding: EdgeInsets.only(left: (c.maxWidth - 1449 * u) / 2, top: folga * .42),
                child: SizedBox(
                  width: 1449 * u,
                  height: 2500 * u,
                  child: Stack(clipBehavior: Clip.none, children: [
                    em(255, 210, 938, 114, Image.asset('assets/resultado/t_compartilhar.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium, semanticLabel: 'Compartilhar o resultado')),
                    em(129, 396, CartaCompartilhar.largura, CartaCompartilhar.altura, DecoratedBox(
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(46 * u), boxShadow: [BoxShadow(color: const Color(0x99030815), blurRadius: 34 * u, offset: Offset(0, 12 * u))]),
                        child: RepaintBoundary(key: _foto, child: CartaCompartilhar(r: widget.r, u: u, avatar: widget.avatar, tempo: _t)))),
                    em(129, 2040, 1191, 80, FittedBox(fit: BoxFit.scaleDown, child: rot(widget.r.estado == 'vitoria' ? 'Mostre sua vitória para os amigos' : 'Mostre a partida para os amigos', 60))),
                    em(
                      349,
                      2163,
                      751,
                      172,
                      BotaoResultado(
                        key: const Key('compartilhar_enviar'),
                        u: u,
                        alt: 172,
                        cor: CorResultado.verde,
                        aoTocar: _ocupado ? null : _compartilha,
                        child: Row(children: [Icon(Icons.reply_rounded, size: 96 * u, color: Colors.white, textDirection: TextDirection.ltr).espelhado, SizedBox(width: 16 * u), rot('COMPARTILHAR', 78)]),
                      ),
                    ),
                    em(
                      452,
                      2380,
                      546,
                      125,
                      BotaoResultado(
                        key: const Key('compartilhar_salvar'),
                        u: u,
                        alt: 125,
                        aoTocar: _ocupado ? null : _salva,
                        child: Row(children: [Icon(Icons.file_download_outlined, size: 72 * u, color: Colors.white), SizedBox(width: 16 * u), rot('Salvar imagem', 58)]),
                      ),
                    ),
                  ]),
                ),
              );
            }),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: LayoutBuilder(builder: (_, c) {
                final u = min(c.maxWidth / 1449, c.maxHeight / 2500);
                return Padding(
                  padding: EdgeInsets.only(top: 28 * u, right: 68 * u),
                  child: Semantics(
                    button: true,
                    label: 'Fechar',
                    child: GestureDetector(
                      key: const Key('compartilhar_fechar'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: DiscoOuro(u: u, tam: 131, child: CustomPaint(painter: _Xis(u))),
                    ),
                  ),
                );
              }),
            ),
          ),
        ]),
      );
}

/// O X grosso de fechar.
class _Xis extends CustomPainter {
  const _Xis(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), d = 20 * u;
    for (final (cor, dy) in [(const Color(0x80050B16), 4 * u), (const Color(0xFFF8E9C2), 0.0)]) {
      final p = Paint()
        ..color = cor
        ..strokeWidth = 14 * u
        ..strokeCap = StrokeCap.round;
      c.drawLine(o + Offset(-d, -d + dy), o + Offset(d, d + dy), p);
      c.drawLine(o + Offset(d, -d + dy), o + Offset(-d, d + dy), p);
    }
  }

  @override
  bool shouldRepaint(_Xis o) => o.u != u;
}

extension on Icon {
  /// A seta de responder virada para a direita.
  Widget get espelhado => Transform.flip(flipX: true, child: this);
}
