import 'dart:math';

import 'package:flutter/material.dart' hide Semantics;

import 'idioma/pecas.dart';

/// O símbolo VS. [batida] vai de 0 a 1: o V vem da esquerda, o S da direita, os dois batem no meio e o raio cai entre eles, com clarão
/// e estilhaços. Em 1 está montado e parado. A altura é [proporcao] da [largura].
class SimboloVs extends StatelessWidget {
  const SimboloVs({super.key, required this.largura, this.batida = 1});
  final double largura, batida;

  static const proporcao = 1090 / 1430, _choque = .42;

  @override
  Widget build(BuildContext context) {
    final u = largura / 1430, b = batida.clamp(0.0, 1.0); // u: pontos de tela por ponto da arte montada (1430 x 1090)
    final vem = Curves.easeIn.transform((b / _choque).clamp(0.0, 1.0)), pos = ((b - _choque) / (1 - _choque)).clamp(0.0, 1.0);
    // na batida as letras recuam um pouco e voltam; o raio desce de uma vez
    final recuo = b < _choque ? 0.0 : sin(pos * pi * 3) * (1 - pos) * (1 - pos) * 46 * u, raio = Curves.easeOutBack.transform((pos / .4).clamp(0.0, 1.0));
    Widget letra(String arte, double x, double larg, double lado) => Positioned(
          left: x * u + lado * ((1 - vem) * largura * .9 + recuo),
          top: 223 * u,
          width: larg * u,
          height: 655 * u,
          child: Opacity(opacity: (vem * 2.5).clamp(0.0, 1.0), child: Image.asset('assets/vs/$arte.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
        );
    return Semantics(
      label: 'VS',
      child: SizedBox(
        width: largura,
        height: largura * proporcao,
        child: Stack(clipBehavior: Clip.none, children: [
          letra('v', 0, 762, -1),
          letra('s', 662, 768, 1),
          if (pos > 0) ...[
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Estouro(pos, u)))),
            Positioned(
              left: 375 * u,
              top: 0,
              width: 660 * u,
              height: 1090 * u,
              child: Opacity(opacity: (pos / .12).clamp(0.0, 1.0), child: Transform.scale(scale: 1.7 - .7 * raio, child: Image.asset('assets/vs/raio.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium))),
            ),
          ],
        ]),
      ),
    );
  }
}

/// O clarão da batida, as faíscas e os estilhaços dourados, que param em volta das letras.
class _Estouro extends CustomPainter {
  const _Estouro(this.p, this.u);
  final double p, u;

  // onde cada estilhaço para (a partir do centro) e o tamanho dele, como na arte montada
  static const _cacos = [(-25.0, -355.0, 26.0), (80.0, -390.0, 60.0), (280.0, -395.0, 50.0), (-285.0, 390.0, 34.0), (-105.0, 400.0, 76.0), (-20.0, 375.0, 26.0)];

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), sai = Curves.easeOutCubic.transform((p / .55).clamp(0.0, 1.0)), some = (1 - p / .55).clamp(0.0, 1.0);
    if (some > 0) {
      final raio = (260 + 640 * sai) * u;
      c.drawCircle(o, raio, Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: some), const Color(0xFFFFD663).withValues(alpha: .7 * some), const Color(0x00FFAD29)], stops: const [0, .3, 1]).createShader(Rect.fromCircle(center: o, radius: raio)));
      c.drawCircle(o, (180 + 760 * sai) * u, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26 * u * some
        ..color = const Color(0xFFFFF1C2).withValues(alpha: .8 * some));
      final f = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 9 * u
        ..color = const Color(0xFFFFE391).withValues(alpha: some);
      for (var i = 0; i < 22; i++) {
        final a = i * 2 * pi / 22 + (i % 3) * .11, d = Offset(cos(a), sin(a)), l = (430 + (i * 53 % 370)) * u;
        c.drawLine(o + d * l * sai * .75, o + d * l * (sai * .75 + .22), f);
      }
    }
    for (final (x, y, t) in _cacos) {
      final q = o + Offset(x, y) * u * sai;
      c.save();
      c.translate(q.dx, q.dy);
      c.rotate(.55 + (1 - sai) * 4);
      final k = Path()
        ..moveTo(0, -t * u)
        ..lineTo(t * .34 * u, -t * .1 * u)
        ..lineTo(0, t * u)
        ..lineTo(-t * .34 * u, t * .1 * u)
        ..close();
      c.drawPath(k, Paint()..color = const Color(0xFFF1B737));
      c.drawPath(
          Path()
            ..moveTo(0, -t * u)
            ..lineTo(t * .34 * u, -t * .1 * u)
            ..lineTo(0, t * u)
            ..close(),
          Paint()..color = const Color(0xFFFFD666));
      c.drawPath(k, Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 7 * u
        ..color = const Color(0xFF6A3A10));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Estouro o) => o.p != p || o.u != u;
}
