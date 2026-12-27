import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;

import 'idioma/pecas.dart';

import 'pecas_ouro.dart' show barlow;
import 'toque.dart';

/// Peças do Ticker Pass nas medidas da arte aprovada (largura 1189): `u` = largura / 1189.

Shader _deg(Rect a, List<int> l, {List<double>? s, bool deitado = false}) =>
    LinearGradient(begin: deitado ? Alignment.centerLeft : Alignment.topCenter, end: deitado ? Alignment.centerRight : Alignment.bottomCenter, colors: [for (final c in l) Color(c)], stops: s).createShader(a);

/// Letra com contorno grosso; em ouro quando [ouro].
class LetraPasse extends StatelessWidget {
  const LetraPasse(this.t, {super.key, required this.tam, this.ouro = false, this.contorno = const Color(0xFF2A1A0E), this.grossura = .16});
  final String t;
  final double tam, grossura;
  final bool ouro;
  final Color contorno;

  @override
  Widget build(BuildContext context) {
    final e = barlow(tam, forte: true);
    final miolo = Text(t, maxLines: 1, style: e);
    return Stack(children: [
      ExcludeSemantics(
        child: Text(t,
            maxLines: 1,
            style: TextStyle(fontFamily: e.fontFamily, fontSize: e.fontSize, height: e.height, letterSpacing: 0, fontWeight: e.fontWeight,
                shadows: [Shadow(color: contorno, offset: Offset(0, tam * .05))],
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = tam * grossura
                  ..strokeJoin = StrokeJoin.round
                  ..color = contorno)),
      ),
      ouro
          ? ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => _deg(r, const [0xFFFFF6C0, 0xFFFCD247, 0xFFF2A827, 0xFFFAC849], s: const [.12, .45, .74, .95]),
              child: miolo,
            )
          : miolo,
    ]);
  }
}

/// A moeda de ouro com o número do nível.
class MoedaNivel extends StatelessWidget {
  const MoedaNivel(this.n, {super.key, required this.tam, this.chave});
  final int n;
  final double tam;
  final Key? chave;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _PintorMoeda(),
        child: SizedBox.square(
          dimension: tam,
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(tam * .16),
              child: FittedBox(fit: BoxFit.scaleDown, child: LetraPasse('$n', key: chave, tam: tam * .56, ouro: true, contorno: const Color(0xFF6B350A), grossura: .2)),
            ),
          ),
        ),
      );
}

class _PintorMoeda extends CustomPainter {
  const _PintorMoeda();
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, o = a.center, r = s.width / 2;
    c.drawCircle(o.translate(0, r * .07), r, Paint()..color = const Color(0x88000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .08));
    c.drawCircle(o, r, Paint()..color = const Color(0xFF5E3710));
    c.drawCircle(o, r * .955, Paint()..shader = _deg(a, const [0xFFFFEE91, 0xFFF7C138, 0xFFEA9B24, 0xFFF5B838]));
    c.drawCircle(o, r * .8, Paint()..shader = _deg(a, const [0xFFA45808, 0xFFD68521]));
    c.drawCircle(o, r * .765, Paint()..shader = _deg(a, const [0xFFF0A829, 0xFFF3B72F, 0xFFF7C340]));
    // reflexo no canto de cima
    c.drawArc(Rect.fromCircle(center: o, radius: r * .875), math.pi * 1.08, math.pi * .36, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .07
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xCCFFFBE0));
  }

  @override
  bool shouldRepaint(_PintorMoeda o) => false;
}

/// Pintura que só muda com o tamanho da tela.
abstract class _Fixa extends CustomPainter {
  _Fixa(this.u);
  final double u;
  @override
  bool shouldRepaint(covariant _Fixa o) => o.u != u;
}

void _barraOuro(Canvas c, Rect a, double u) {
  c.drawRect(a.inflate(2 * u), Paint()..color = const Color(0xFF3A2410));
  c.drawRect(a, Paint()..shader = _deg(a, const [0xFFF8CB5E, 0xFFD9A338, 0xFFDFA03E, 0xFFAD7328], s: const [.05, .3, .75, 1]));
}

/// O painel azul do nível, entre duas barras de ouro, com rebites nos cantos (1189 x 224).
class PainelNivel extends _Fixa {
  PainelNivel(super.u);
  @override
  void paint(Canvas c, Size s) {
    final p = Rect.fromLTRB(0, 22 * u, s.width, 205 * u);
    c.drawRect(p, Paint()..shader = _deg(p, const [0xFF415E98, 0xFF2F4F8E, 0xFF274483, 0xFF2C4987], s: const [0, .1, .75, 1]));
    final fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..color = const Color(0xFF46649E);
    for (final (x, y) in [(0.0, 22.0), (s.width / u, 22.0), (0.0, 205.0), (s.width / u, 205.0)]) {
      c.save();
      c.clipRect(p);
      c.drawCircle(Offset(x * u, y * u), 56 * u, fio);
      c.restore();
      final r = Offset((x == 0 ? 26 : x - 27) * u, (y < 100 ? 45 : 183) * u);
      c.drawCircle(r.translate(0, 2 * u), 11 * u, Paint()..color = const Color(0xFF203A72));
      c.drawCircle(r, 9 * u, Paint()..shader = _deg(Rect.fromCircle(center: r, radius: 9 * u), const [0xFFF9CA66, 0xFFB67D3B]));
    }
    _barraOuro(c, Rect.fromLTWH(0, 4 * u, s.width, 16 * u), u);
    _barraOuro(c, Rect.fromLTWH(0, 206 * u, s.width, 16 * u), u);
  }
}

/// O tubo dourado dos pontos, cheio até [pct].
class TuboPontos extends CustomPainter {
  TuboPontos(this.u, this.pct);
  final double u, pct;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular(s.height / 2));
    c.drawRRect(r(-3), Paint()..color = const Color(0xFF4A3214));
    c.drawRRect(r(0), Paint()..shader = _deg(a, const [0xFFFFD663, 0xFFD29430, 0xFFE49E3D]));
    c.drawRRect(r(7), Paint()..color = const Color(0xFF785221));
    c.drawRRect(r(9), Paint()..shader = _deg(a, const [0xFF213C6C, 0xFF28417A, 0xFF2D467D]));
    if (pct <= 0) return;
    c.save();
    c.clipRRect(r(10));
    final cheio = Rect.fromLTRB(0, 10 * u, s.width * pct, s.height - 10 * u);
    c.drawRRect(RRect.fromRectAndCorners(cheio, topRight: Radius.circular(14 * u), bottomRight: Radius.circular(14 * u)),
        Paint()..shader = _deg(cheio, const [0xFFFEE75B, 0xFFFBD043, 0xFFF7B123, 0xFFEB901B, 0xFFF7B933], s: const [0, .25, .5, .8, 1]));
    c.restore();
  }

  @override
  bool shouldRepaint(TuboPontos o) => o.u != u || o.pct != pct;
}

/// O trilho do meio de um andar: duas barras de ouro com luzes correndo para baixo; azul até o nível do jogador, roxo depois.
class TrilhoPasse extends CustomPainter {
  TrilhoPasse(this.u, this.t, {required this.de, required this.ate, this.anda = true}) : super(repaint: t);
  final double u;
  final Animation<double> t;

  /// Quanto de roxo no começo e no fim deste andar (0 = azul, 1 = roxo).
  final double de, ate;
  final bool anda;
  static const _azul = Color(0xFF2C71B4), _roxo = Color(0xFFA568B7), _luzAzul = Color(0xFF7FD4FF), _luzRoxa = Color(0xFFEFA8FF);

  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    c.drawRect(a, Paint()..shader = _deg(a, const [0xFF3A2410, 0xFFDFAD41, 0xFFEAB859, 0xFF96672B, 0xFF30487F, 0xFF30487F, 0xFF96672B, 0xFFEAB859, 0xFFDFA43B, 0xFF3A2410], s: const [0, .06, .16, .23, .26, .74, .77, .86, .94, 1], deitado: true));
    final m = Rect.fromLTRB(s.width * .29, 0, s.width * .71, s.height), x = m.center.dx;
    c.drawRect(m, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(_azul, _roxo, de)!, Color.lerp(_azul, _roxo, ate)!]).createShader(m));
    c.drawRect(m, Paint()..shader = _deg(m, const [0x66000A1E, 0x00000000, 0x66000A1E], deitado: true));
    const passo = 67.35; // 6 luzes por andar: a fila continua no andar de baixo
    final d = anda ? (t.value * 4 % 1) * passo : 0;
    c.save();
    c.clipRect(a);
    for (var k = -1; k < 7; k++) {
      final y = (k * passo + passo / 2 + d) * u, cor = Color.lerp(_luzAzul, _luzRoxa, de + (ate - de) * (y / s.height).clamp(0, 1))!;
      c.drawCircle(Offset(x, y), 17 * u, Paint()..shader = RadialGradient(colors: [cor.withValues(alpha: .75), cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: Offset(x, y), radius: 17 * u)));
      c.drawCircle(Offset(x, y), 7 * u, Paint()..color = Color.lerp(cor, Colors.white, .55)!);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(TrilhoPasse o) => o.u != u || o.de != de || o.ate != ate || o.t != t || o.anda != anda;
}

/// Os botões da tela: verde (resgatar, ativar) e dourado (rodapé).
class BotaoPasse extends StatelessWidget {
  const BotaoPasse({super.key, required this.u, required this.larg, required this.alt, required this.child, this.aoTocar, this.ouro = false, this.rotulo});
  final double u, larg, alt;
  final Widget child;
  final VoidCallback? aoTocar;
  final bool ouro;
  final String? rotulo;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: rotulo,
        child: Toque(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: CustomPaint(
            painter: _PintorBotao(u, ouro),
            child: SizedBox(width: larg * u, height: alt * u, child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 22 * u), child: FittedBox(fit: BoxFit.scaleDown, child: child)))),
          ),
        ),
      );
}

class _PintorBotao extends CustomPainter {
  _PintorBotao(this.u, this.ouro);
  final double u;
  final bool ouro;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d, [double baixo = 0]) => RRect.fromRectAndRadius(Rect.fromLTRB(d * u, d * u, s.width - d * u, s.height - (d + baixo) * u), Radius.circular((20 - d * .6) * u));
    c.drawRRect(r(0).shift(Offset(0, 5 * u)), Paint()..color = const Color(0x77000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u));
    c.drawRRect(r(0), Paint()..color = Color(ouro ? 0xFF73440C : 0xFF17502A));
    c.drawRRect(r(3), Paint()..shader = _deg(a, ouro ? const [0xFFFFDB69, 0xFFF3B32C, 0xFFBD7219] : const [0xFF9FF18F, 0xFF4FAE46, 0xFF1E6E30]));
    c.drawRRect(r(8, 5), Paint()..shader = _deg(a, ouro ? const [0xFFF9CD48, 0xFFF5BE31, 0xFFE89D20] : const [0xFF74CB60, 0xFF4FAE46, 0xFF2E8E35]));
    final luz = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * u
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xAAFFFFFF);
    c.drawArc(Rect.fromLTWH(11 * u, 11 * u, 26 * u, 26 * u), math.pi * 1.05, math.pi * .4, false, luz);
    c.drawArc(Rect.fromLTWH(s.width - 37 * u, 11 * u, 26 * u, 26 * u), math.pi * 1.55, math.pi * .4, false, luz);
  }

  @override
  bool shouldRepaint(_PintorBotao o) => o.u != u || o.ouro != ouro;
}

/// O botão quadrado de voltar, de borda dourada.
class VoltarPasse extends _Fixa {
  VoltarPasse(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((20 - d * .8) * u));
    c.drawRRect(r(0).shift(Offset(0, 5 * u)), Paint()..color = const Color(0x88000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u));
    c.drawRRect(r(0), Paint()..color = const Color(0xFF3C261B));
    c.drawRRect(r(2.5), Paint()..shader = _deg(a, const [0xFFF9D462, 0xFFDCA039, 0xFFBC7E31]));
    c.drawRRect(r(9), Paint()..shader = _deg(a, const [0xFF506895, 0xFF364F83, 0xFF2C4479]));
    final o = a.center;
    final p = Path()
      ..moveTo(o.dx + 11 * u, o.dy - 20 * u)
      ..lineTo(o.dx - 11 * u, o.dy)
      ..lineTo(o.dx + 11 * u, o.dy + 20 * u);
    Paint t(double l) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l * u
      ..strokeJoin = StrokeJoin.miter;
    c.drawPath(p, t(17)..color = const Color(0xFF31250F));
    c.drawPath(p, t(11)..shader = _deg(a, const [0xFFFFE183, 0xFFEFB641, 0xFFE0A33D], s: const [.2, .5, .8]));
  }
}

/// O reloginho do tempo que falta.
class RelogioPasse extends _Fixa {
  RelogioPasse(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, o = a.center, r = s.width / 2;
    final ouro = Paint()..shader = _deg(a, const [0xFFFFD571, 0xFFE29D2E]);
    c.drawCircle(o, r, ouro);
    c.drawCircle(o, r - 6 * u, Paint()..color = const Color(0xFF29417B));
    final p = Path()
      ..moveTo(o.dx, o.dy - r * .55)
      ..lineTo(o.dx, o.dy)
      ..lineTo(o.dx + r * .35, o.dy + r * .3);
    c.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFF7BD47));
  }
}

/// A caixa roxa de borda dourada do prêmio do último nível.
class CaixaFinal extends _Fixa {
  CaixaFinal(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((30 - d) * u));
    c.drawRRect(r(0).shift(Offset(0, 8 * u)), Paint()..color = const Color(0xAA000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * u));
    c.drawRRect(r(0), Paint()..color = const Color(0xFF3A2410));
    c.drawRRect(r(2), Paint()..shader = _deg(a, const [0xFFF6D66B, 0xFFE6AE42, 0xFFEFBD4A]));
    c.drawRRect(r(8), Paint()..shader = _deg(a, const [0xFF392174, 0xFF6B3392, 0xFF7E3F96, 0xFF6B3392, 0xFF4F2857], deitado: true));
  }
}

/// O rodapé azul com a barra de ouro em cima.
class RodapePasse extends _Fixa {
  RodapePasse(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    c.drawRect(a, Paint()..shader = _deg(a, const [0xFF3A5C99, 0xFF355390, 0xFF2A437C], s: const [.1, .2, 1]));
    _barraOuro(c, Rect.fromLTWH(0, 3 * u, s.width, 15 * u), u);
  }
}

/// Notas de dinheiro voando devagar na cena do topo.
class NotasVoando extends CustomPainter {
  NotasVoando(this.t) : super(repaint: t);
  final Animation<double> t;
  // onde cada nota fica na arte (parte da largura e da altura), tamanho e giro
  static const _n = [(.352, .21, .055, -.75), (.445, .32, .08, .45), (.507, .19, .046, .7), (.41, .45, .042, .5), (.663, .2, .075, -.9), (.918, .14, .08, .5), (.463, .88, .085, -.75), (.968, .83, .08, .45), (.543, .11, .027, -.6)];

  @override
  void paint(Canvas c, Size s) {
    for (final (i, (x, y, l, g)) in _n.indexed) {
      final f = 2 * math.pi * (t.value + i * .23);
      c.save();
      c.translate(s.width * x + math.sin(f) * s.width * .008, s.height * y + math.cos(f) * s.width * .012);
      c.rotate(g + math.sin(f + 1) * .16);
      final w = s.width * l, h = w * .5, o = Rect.fromCenter(center: Offset.zero, width: w, height: h), curva = h * .22 * math.sin(f + i);
      Path nota(double d) {
        final a = o.deflate(d);
        return Path()
          ..moveTo(a.left, a.top)
          ..quadraticBezierTo(0, a.top - curva, a.right, a.top)
          ..lineTo(a.right, a.bottom)
          ..quadraticBezierTo(0, a.bottom - curva, a.left, a.bottom)
          ..close();
      }

      c.drawPath(nota(0), Paint()..color = const Color(0xFF1D4A2C));
      c.drawPath(nota(w * .02), Paint()..shader = _deg(o, const [0xFF8CCB80, 0xFF5EA15E]));
      c.drawPath(nota(w * .07), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .02
        ..color = const Color(0xFF3F7F49));
      c.drawCircle(Offset(0, -curva / 2), h * .3, Paint()..color = const Color(0xFF3F7F49));
      final p = TextPainter(textDirection: TextDirection.ltr, text: TextSpan(text: r'$', style: barlow(h * .48, forte: true, cor: const Color(0xFFB9E3A6))))..layout();
      p.paint(c, Offset(-p.width / 2, -curva / 2 - p.height / 2));
      p.dispose();
      c.restore();
    }
  }

  @override
  bool shouldRepaint(NotasVoando o) => o.t != t;
}
