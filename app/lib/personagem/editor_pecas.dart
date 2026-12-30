import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import '../idioma/idioma.dart' show tr;
import '../idioma/pecas.dart';
import '../notif_icones.dart' show semAcento;
import '../animacoes.dart' show Pressionavel;
import '../perfil_pecas.dart';
import 'personagem.dart' show comoGanhaLiga;
import '../toque.dart';

/// Peças do editor de avatar, nas medidas da arte aprovada (largura 1125): `u` = largura da tela / 1125.
const _ouro = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF4D169), Color(0xFFDB9F3A)]);
const _marrom = Color(0xFF3F2C10);

/// O traço dourado que separa as faixas da tela.
class LinhaOuro extends StatelessWidget {
  const LinhaOuro({super.key, required this.u});
  final double u;
  @override
  Widget build(BuildContext context) => Container(
        height: 5 * u,
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFAF7F31), Color(0xFFE6B749), Color(0xFFF3D472), Color(0xFFE6B749), Color(0xFFAF7F31)])),
      );
}

/// "EDITAR AVATAR": letra dourada com contorno marrom.
class TituloEditor extends StatelessWidget {
  const TituloEditor(this.t, {super.key, required this.u});
  final String t;
  final double u;
  @override
  Widget build(BuildContext context) {
    TextStyle e({Paint? p, List<Shadow>? s}) => TextStyle(fontFamily: 'Rubik', fontSize: 59.5 * u, fontWeight: FontWeight.w700, height: 1.18, letterSpacing: 0, foreground: p, color: p == null ? Colors.white : null, shadows: s);
    return Stack(children: [
      ExcludeSemantics(
        child: Text(t,
            maxLines: 1,
            style: e(
                p: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 8 * u
                  ..strokeJoin = StrokeJoin.round
                  ..color = const Color(0xFF9D6D21),
                s: [Shadow(color: const Color(0xB0000000), blurRadius: 8 * u, offset: Offset(0, 5 * u))])),
      ),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.2, .5, .85], colors: [Color(0xFFFFFBEA), Color(0xFFF4D98A), Color(0xFFE6AB3A)]).createShader(r),
        child: Text(t, maxLines: 1, style: e()),
      ),
    ]);
  }
}

/// O fundo do palco: a grade, os raios dourados e o gráfico em alta. O desenho vai de y 197 a 872 da arte.
class FundoPalco extends CustomPainter {
  FundoPalco(this.v, {this.calmo = false});
  final double v;
  final bool calmo;

  /// (x, topo do pavio, topo do corpo, base do corpo, base do pavio, alta), medidos na arte.
  static const _barras = [
    (60, 665, 704, 781, 821, true), (104, 616, 656, 704, 740, true), (149, 565, 620, 661, 703, true), (193, 624, 657, 730, 767, false), (237, 677, 712, 751, 791, false), (281, 622, 658, 711, 743, true),
    (325, 575, 608, 659, 687, true), (844, 424, 455, 503, 530, true), (888, 404, 457, 530, 566, true), (932, 476, 515, 554, 602, true), (976, 435, 472, 516, 558, true), (1020, 370, 410, 474, 514, true),
    (1064, 288, 331, 408, 442, true), //
  ];

  /// Mercado calmo: andando de lado, em azul.
  static const _barrasCalmas = [
    (60, 560, 593, 632, 668, true), (104, 569, 602, 638, 674, false), (149, 554, 587, 629, 662, true), (193, 563, 596, 635, 671, false), (237, 557, 590, 626, 665, true), (281, 566, 599, 638, 674, false), (325, 560, 593, 632, 665, true),
    (844, 420, 453, 492, 528, true), (888, 429, 462, 498, 534, false), (932, 414, 447, 489, 522, true), (976, 423, 456, 495, 531, false), (1020, 417, 450, 486, 525, true), (1064, 426, 459, 498, 534, false), //
  ];

  @override
  void paint(Canvas c, Size s) {
    final area = Offset.zero & s;
    c.drawRect(area, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF142E62), Color(0xFF11337B)]).createShader(area));
    Offset pt(num x, num y) => Offset(s.width / 2 + (x - 562.5) * v, (y - 197) * v);
    final centro = pt(563, 526);
    final grade = Paint()
      ..strokeWidth = 1.6 * v
      ..color = const Color(0x244A85C4);
    for (var y = 272; y < 872; y += 72) {
      c.drawLine(Offset(0, pt(0, y).dy), Offset(s.width, pt(0, y).dy), grade);
    }
    for (var x = -12; x < 1200; x += 71) {
      c.drawLine(pt(x - 8, 197), pt(x - 8, 872), grade);
    }
    final raio = 480 * v;
    final luz = Paint()..shader = RadialGradient(colors: calmo ? const [Color(0x4D6FB4F0), Color(0x2E6FB4F0), Color(0x126FB4F0), Color(0x006FB4F0)] : const [Color(0x5CE6B641), Color(0x3DDBA638), Color(0x1ADBA638), Color(0x00DBA638)], stops: const [.5, .6, .8, 1]).createShader(Rect.fromCircle(center: centro, radius: raio));
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8, l = i % 4 == 0 ? .1 : i.isEven ? .06 : .045;
      c.drawPath(
          Path()
            ..moveTo(centro.dx, centro.dy)
            ..lineTo(centro.dx + math.cos(a - l) * raio, centro.dy + math.sin(a - l) * raio)
            ..lineTo(centro.dx + math.cos(a + l) * raio, centro.dy + math.sin(a + l) * raio)
            ..close(),
          luz);
    }
    c.drawCircle(centro, 345 * v, Paint()..shader = RadialGradient(colors: calmo ? const [Color(0x666FB4F0), Color(0x1F6FB4F0), Color(0x006FB4F0)] : const [Color(0x73F0C149), Color(0x1FF0C149), Color(0x00F0C149)], stops: const [.72, .84, 1]).createShader(Rect.fromCircle(center: centro, radius: 345 * v)));
    for (final (x, a, b, d, e, alta) in calmo ? _barrasCalmas : _barras) {
      final cor = calmo ? (alta ? const Color(0xFF5AA9E8) : const Color(0xFF4B6EA8)) : (alta ? const Color(0xFF45A268) : const Color(0xFFB0484B));
      final base = calmo ? (alta ? const Color(0xFF2654A1) : const Color(0xFF365393)) : (alta ? const Color(0xFF256144) : const Color(0xFF70323C));
      final pavio = Paint()..strokeWidth = 3.4 * v;
      c.drawLine(pt(x, a), pt(x, b), pavio..color = cor);
      c.drawLine(pt(x, d), pt(x, e), pavio..color = calmo ? cor : (alta ? const Color(0xFFAF943F) : const Color(0xFF9A4246)));
      final r = Rect.fromPoints(pt(x - 14, b), pt(x + 14, d));
      c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor, base]).createShader(r));
      c.drawRect(
          r.deflate(v),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * v
            ..color = cor);
    }
    for (final (x, y, g) in const [(796, 322, 21), (323, 340, 17), (346, 742, 17), (829, 690, 11), (273, 405, 5)]) {
      final o = pt(x, y), q = g * v;
      final p = Path()..moveTo(o.dx, o.dy - q);
      for (var i = 1; i <= 4; i++) {
        final f = -math.pi / 2 + i * math.pi / 2;
        p.quadraticBezierTo(o.dx + math.cos(f - math.pi / 4) * q * .14, o.dy + math.sin(f - math.pi / 4) * q * .14, o.dx + math.cos(f) * q, o.dy + math.sin(f) * q);
      }
      c.drawPath(p, Paint()..color = calmo ? const Color(0xFFCFE6FF) : const Color(0xFFF4CE6D));
    }
  }

  @override
  bool shouldRepaint(FundoPalco o) => o.v != v || o.calmo != calmo;
}

/// A seta de desfazer da arte: ponta à esquerda e a volta por baixo.
class SetaDesfazer extends StatelessWidget {
  const SetaDesfazer(this.t, {super.key});
  final double t;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(t), painter: _PintorSeta());
}

class _PintorSeta extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final t = s.width;
    c.drawPath(
        Path()
          ..moveTo(t * .3, t * .08)
          ..lineTo(t * .07, t * .31)
          ..lineTo(t * .3, t * .54)
          ..moveTo(t * .07, t * .31)
          ..lineTo(t * .65, t * .31)
          ..arcToPoint(Offset(t * .65, t * .87), radius: Radius.circular(t * .28))
          ..lineTo(t * .3, t * .87),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = t * .125
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PintorSeta o) => false;
}

/// O botão redondo com o dado: monta um rosto ao acaso.
class BotaoSortear extends StatelessWidget {
  const BotaoSortear({super.key, required this.u, required this.giros, required this.aoTocar});
  final double u;
  final int giros;
  final VoidCallback? aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Sortear um avatar',
        excludeSemantics: true,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: SizedBox(
            width: 144 * u,
            height: 148 * u,
            child: Stack(alignment: Alignment.topCenter, clipBehavior: Clip.none, children: [
              Container(
                width: 141 * u,
                height: 141 * u,
                padding: EdgeInsets.all(6 * u),
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: _ouro, boxShadow: [BoxShadow(color: const Color(0x4DF0C149), blurRadius: 16 * u)]),
                child: Container(
                  padding: EdgeInsets.all(5 * u),
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1A408A)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF3661A3), width: 3 * u), gradient: const RadialGradient(colors: [Color(0xFF1F4D9F), Color(0xFF19408D)])),
                  ),
                ),
              ),
              Positioned(
                top: 31 * u,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(giros),
                  tween: Tween(begin: giros == 0 ? 1 : 0, end: 1),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutBack,
                  builder: (_, x, dado) => Transform.rotate(angle: x * 2 * math.pi, child: dado),
                  child: CustomPaint(size: Size(68 * u, 73 * u), painter: _PintorDado()),
                ),
              ),
              Positioned(
                top: 110 * u,
                child: Stack(children: [
                  Text('SORTEAR',
                      style: TextStyle(fontFamily: 'Rubik', fontSize: 28 * u, fontWeight: FontWeight.w600, height: 1.18, letterSpacing: 0, foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 9 * u
                        ..strokeJoin = StrokeJoin.round
                        ..color = const Color(0xFF133477))),
                  ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: _ouro.createShader, child: Text('SORTEAR', style: TextStyle(fontFamily: 'Rubik', fontSize: 28 * u, fontWeight: FontWeight.w600, height: 1.18, letterSpacing: 0, color: Colors.white))),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Um dado visto de canto: três faces douradas com os pontos vazados.
class _PintorDado extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    // cada face: canto de origem e os dois lados (em frações do desenho)
    final faces = [
      (Offset(0, h * .22), Offset(w * .5, -h * .22), Offset(w * .5, h * .22), const [(.5, .5), (.24, .24), (.76, .24), (.24, .76), (.76, .76)], const Color(0xFFF0C758)),
      (Offset(0, h * .22), Offset(w * .5, h * .22), Offset(0, h * .56), const [(.5, .5), (.24, .22), (.76, .22), (.24, .78), (.76, .78)], const Color(0xFFE6B546)),
      (Offset(w * .5, h * .44), Offset(w * .5, -h * .22), Offset(0, h * .56), const [(.5, .5), (.24, .78), (.76, .22)], const Color(0xFFD9A039)),
    ];
    for (final (o, a, b, pontos, cor) in faces) {
      c.save();
      c.transform((Matrix4.identity()
            ..setEntry(0, 0, a.dx)
            ..setEntry(1, 0, a.dy)
            ..setEntry(0, 1, b.dx)
            ..setEntry(1, 1, b.dy)
            ..setEntry(0, 3, o.dx)
            ..setEntry(1, 3, o.dy))
          .storage);
      final p = Path()
        ..fillType = PathFillType.evenOdd
        ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(.035, .035, .965, .965), const Radius.circular(.13)));
      for (final (x, y) in pontos) {
        p.addOval(Rect.fromCircle(center: Offset(x, y), radius: .105));
      }
      c.drawPath(p, Paint()..color = cor);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_PintorDado o) => false;
}

/// Uma categoria (CABELO, ROSTO...): o ícone e, embaixo, o nome.
class BotaoCategoria extends StatelessWidget {
  const BotaoCategoria({super.key, required this.id, required this.nome, required this.u, required this.escolhida, required this.aoTocar});
  final String id, nome;
  final double u;
  final bool escolhida;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    Widget simbolo(IconData i) => ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: _ouro.createShader, child: Icon(i, size: 38 * u, color: Colors.white));
    final icone = switch (id) {
      'cabelo' || 'acessorios' => CustomPaint(size: Size((id == 'cabelo' ? 34 : 43) * u, 34 * u), painter: _PintorIcone(id)),
      'corpo' => simbolo(Icons.checkroom_rounded),
      'fundo' => simbolo(Icons.palette_rounded),
      _ => simbolo(Icons.face_rounded),
    };
    return Semantics(
      selected: escolhida,
      button: true,
      child: Pressionavel(
        aoTocar: aoTocar,
        child: Container(
          height: 122 * u,
          padding: EdgeInsets.fromLTRB(8 * u, 14 * u, 8 * u, 10 * u),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22 * u),
            border: Border.all(color: escolhida ? const Color(0xFFEFC24E) : const Color(0xFF355798), width: 4 * u),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: escolhida ? const [Color(0xFF1D438D), Color(0xFF2A519D)] : const [Color(0xFF24427F), Color(0xFF223F7A)]),
            boxShadow: [if (escolhida) BoxShadow(color: const Color(0x80F0C149), blurRadius: 14 * u)],
          ),
          child: Column(children: [
            Expanded(child: FittedBox(child: icone)),
            SizedBox(height: 6 * u),
            FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: rubik(28 * u, p: FontWeight.w600, cor: escolhida ? const Color(0xFFF2F2EE) : const Color(0xFFC6CCD2)))),
          ]),
        ),
      ),
    );
  }
}

/// Um tipo de peça dentro do grupo: a figura do que ele muda, o nome e quantas opções tem.
class AbaPeca extends StatelessWidget {
  const AbaPeca({super.key, required this.nome, required this.quantas, required this.u, required this.escolhida, required this.aoTocar, required this.child});
  final String nome;
  final int quantas;
  final double u;
  final bool escolhida;
  final VoidCallback aoTocar;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: escolhida,
        button: true,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: Container(
            height: 156 * u,
            padding: EdgeInsets.fromLTRB(6 * u, 10 * u, 6 * u, 8 * u),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20 * u),
              color: escolhida ? const Color(0xFF2A519D) : const Color(0xFF1F3A73),
              border: Border.all(color: escolhida ? const Color(0xFFEFC24E) : const Color(0xFF2E4F8C), width: (escolhida ? 5 : 3) * u),
            ),
            child: Column(children: [
              Expanded(
                child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                  AspectRatio(aspectRatio: 1, child: child),
                  if (quantas > 0)
                    Positioned(
                      right: 0,
                      top: -2 * u,
                      child: Container(
                        height: 34 * u,
                        constraints: BoxConstraints(minWidth: 34 * u),
                        padding: EdgeInsets.symmetric(horizontal: 9 * u),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(17 * u), gradient: _ouro),
                        child: Text('$quantas', style: rubik(24 * u, p: FontWeight.w600, cor: _marrom)),
                      ),
                    ),
                ]),
              ),
              SizedBox(height: 6 * u),
              FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: rubik(27 * u, p: FontWeight.w600, cor: escolhida ? const Color(0xFFF7D27A) : const Color(0xFFD6DCE4)))),
            ]),
          ),
        ),
      );
}

/// No fim de cada lista, o caminho para o próximo tipo de peça: rolando, a pessoa passa por todos.
class BotaoProximaPeca extends StatelessWidget {
  const BotaoProximaPeca({super.key, required this.nome, required this.u, required this.aoTocar});
  final String nome;
  final double u;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: Container(
            height: 96 * u,
            padding: EdgeInsets.symmetric(horizontal: 26 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22 * u), color: const Color(0xFF284680), border: Border.all(color: const Color(0xFFDCA741), width: 4 * u)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('A SEGUIR', style: rubik(28 * u, cor: const Color(0xFFC6CCD2))),
              SizedBox(width: 16 * u),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: rubik(36 * u, p: FontWeight.w600, cor: const Color(0xFFF7D27A))))),
              Icon(Icons.chevron_right_rounded, size: 52 * u, color: const Color(0xFFF7D27A)),
            ]),
          ),
        ),
      );
}

class _PintorIcone extends CustomPainter {
  _PintorIcone(this.id);
  final String id;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final p = Paint()..shader = _ouro.createShader(Offset.zero & s);
    if (id == 'cabelo') {
      // cabelo repartido, com as pontas dos lados
      c.drawPath(
          Path()
            ..moveTo(w * .06, h * .96)
            ..cubicTo(-w * .08, h * .5, w * .08, h * .06, w * .46, h * .04)
            ..cubicTo(w * .95, -h * .02, w * 1.1, h * .5, w * .93, h * .96)
            ..cubicTo(w * .86, h * .9, w * .8, h * .8, w * .8, h * .62)
            ..cubicTo(w * .66, h * .6, w * .5, h * .5, w * .42, h * .36)
            ..cubicTo(w * .38, h * .5, w * .3, h * .58, w * .2, h * .62)
            ..cubicTo(w * .2, h * .8, w * .15, h * .9, w * .06, h * .96)
            ..close(),
          p);
    } else {
      final t = p
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * .085
        ..strokeCap = StrokeCap.round;
      for (final x in [.24, .76]) {
        c.drawRRect(RRect.fromRectAndCorners(Rect.fromCenter(center: Offset(w * x, h * .54), width: w * .38, height: h * .46), topLeft: Radius.circular(h * .13), topRight: Radius.circular(h * .13), bottomLeft: Radius.circular(h * .24), bottomRight: Radius.circular(h * .24)), t);
      }
      c.drawArc(Rect.fromCenter(center: Offset(w * .5, h * .5), width: w * .15, height: h * .2), math.pi, math.pi, false, t);
      c.drawLine(Offset(w * .05, h * .4), Offset(0, h * .34), t);
      c.drawLine(Offset(w * .95, h * .4), Offset(w, h * .34), t);
    }
  }

  @override
  bool shouldRepaint(_PintorIcone o) => o.id != id;
}

/// O selo redondo de "escolhido".
class _Certo extends StatelessWidget {
  const _Certo(this.d);
  final double d;
  @override
  Widget build(BuildContext context) => Container(
        width: d,
        height: d,
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: _ouro),
        child: Icon(Icons.check_rounded, size: d * .78, color: const Color(0xFF334B7F)),
      );
}

/// O painel de borda dourada das opções: aberto embaixo, continua por trás do rodapé.
class PainelOpcoes extends StatelessWidget {
  const PainelOpcoes({super.key, required this.u, required this.child});
  final double u;
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _PintorPainel(u),
        child: ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28 * u)),
          child: ColoredBox(color: const Color(0xFF1F3A73), child: Padding(padding: EdgeInsets.symmetric(horizontal: 4 * u), child: child)),
        ),
      );
}

class _PintorPainel extends CustomPainter {
  _PintorPainel(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final m = 2 * u, r = 26 * u;
    c.drawPath(
        Path()
          ..moveTo(m, s.height)
          ..lineTo(m, m + r)
          ..arcToPoint(Offset(m + r, m), radius: Radius.circular(r))
          ..lineTo(s.width - m - r, m)
          ..arcToPoint(Offset(s.width - m, m + r), radius: Radius.circular(r))
          ..lineTo(s.width - m, s.height),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * u
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE6B749), Color(0xFFC7923B), Color(0xFFDCA741)]).createShader(Offset.zero & s));
  }

  @override
  bool shouldRepaint(_PintorPainel o) => o.u != u;
}

/// A etiqueta TESTAR; na opção que a pessoa está vendo em si, [onde] ela está.
class SeloTestar extends StatelessWidget {
  const SeloTestar({super.key, required this.u, this.onde});
  final double u;
  final String? onde;
  @override
  Widget build(BuildContext context) => Container(
        height: 46 * u,
        padding: EdgeInsets.symmetric(horizontal: 12 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12 * u), gradient: onde != null ? _ouro : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3E7BD0), Color(0xFF2A57A6)])),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(onde ?? 'TESTAR', style: rubik(27 * u, p: FontWeight.w600, cor: onde != null ? _marrom : Colors.white))),
      );
}

/// Uma opção: a peça sozinha, o nome, TESTAR e, se for paga, a etiqueta de preço.
class CartaoOpcao extends StatelessWidget {
  const CartaoOpcao({super.key, required this.u, required this.nome, required this.preco, required this.escolhido, required this.aoTocar, required this.child});
  final double u;
  final String nome;
  final String? preco;
  final bool escolhido;
  final VoidCallback aoTocar;
  final Widget child;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: escolhido,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: Container(
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(20 * u), border: Border.all(color: escolhido ? const Color(0xFFEFC24E) : const Color(0xFF395C9A), width: (escolhido ? 6 : 4) * u)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20 * u),
              color: const Color(0xFF284680),
              gradient: escolhido ? const RadialGradient(center: Alignment(0, -.12), radius: .62, colors: [Color(0xFF3FA3D8), Color(0xFF2766A8), Color(0xFF224D9B)], stops: [.35, .66, 1]) : null,
              boxShadow: [BoxShadow(color: escolhido ? const Color(0x73F0C149) : const Color(0x40050B16), blurRadius: (escolhido ? 16 : 8) * u, offset: Offset(0, escolhido ? 0 : 4 * u))],
            ),
            child: Stack(alignment: Alignment.topCenter, children: [
              Positioned(top: 38 * u, width: 150 * u, height: 150 * u, child: child),
              Positioned(
                left: 9 * u,
                right: 9 * u,
                bottom: 68 * u,
                height: 34 * u,
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: rubik(28.5 * u, cor: const Color(0xFFF1F4F7), sombra: [Shadow(color: const Color(0xFF1F3A73), blurRadius: 5 * u), Shadow(color: const Color(0xFF1F3A73), blurRadius: 3 * u)]))),
              ),
              Positioned(left: 12 * u, right: 12 * u, bottom: 13 * u, child: SeloTestar(u: u, onde: escolhido ? 'NO AVATAR' : null)),
              if (escolhido && preco == null) Positioned(right: 16 * u, top: 16 * u, child: _Certo(38 * u)),
              if (preco != null)
                Positioned(
                  left: 8 * u,
                  right: 8 * u,
                  top: 8 * u,
                  child: Align(alignment: Alignment.topRight, child: FittedBox(fit: BoxFit.scaleDown, child: _Preco(preco!, u: u))),
                ),
            ]),
          ),
        ),
      );
}

/// O botão verde de ponta a ponta, com moldura dourada.
class BotaoVerde extends StatelessWidget {
  const BotaoVerde(this.t, {super.key, required this.u, this.ocupado = false});
  final String t;
  final double u;
  final bool ocupado;
  @override
  Widget build(BuildContext context) => Container(
        height: 116 * u,
        padding: EdgeInsets.all(6 * u),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1CF64), Color(0xFFCC9034)]),
          boxShadow: [BoxShadow(color: const Color(0x80050B16), blurRadius: 12 * u, offset: Offset(0, 5 * u))],
        ),
        child: Container(
          padding: EdgeInsets.all(4 * u),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20 * u), color: const Color(0xFF14532C)),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16 * u),
              border: Border.all(color: const Color(0xFF49B56A), width: 3 * u),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF34A757), Color(0xFF1F6A3A)]),
            ),
            child: ocupado
                ? SizedBox.square(dimension: 48 * u, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 5 * u))
                : FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: rubik(47 * u, p: FontWeight.w600, sombra: [Shadow(color: const Color(0x99103A1E), blurRadius: 4 * u, offset: Offset(0, 4 * u))]))),
          ),
        ),
      );
}

/// Um cenário na folha do lápis: a miniatura larga, o nome e, se for pago, o preço.
class CartaoCenario extends StatelessWidget {
  const CartaoCenario({super.key, required this.u, required this.nome, required this.preco, required this.escolhido, required this.aoTocar, required this.child});
  final double u;
  final String nome;
  final String? preco;
  final bool escolhido;
  final VoidCallback aoTocar;
  final Widget child;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: escolhido,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: Container(
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(22 * u), border: Border.all(color: escolhido ? const Color(0xFFEFC24E) : const Color(0xFF395C9A), width: (escolhido ? 7 : 4) * u)),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22 * u), color: escolhido ? const Color(0xFF224D9B) : const Color(0xFF284680)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: Stack(fit: StackFit.expand, children: [
                  child,
                  if (escolhido && preco == null) Positioned(right: 18 * u, top: 18 * u, child: _Certo(46 * u)),
                  if (preco != null) Positioned(right: 12 * u, top: 12 * u, child: _Preco(preco!, u: u)),
                ]),
              ),
              Container(
                height: 72 * u,
                padding: EdgeInsets.symmetric(horizontal: 18 * u),
                child: Row(children: [
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: rubik(34 * u, p: FontWeight.w500))))),
                  SizedBox(width: 12 * u),
                  SeloTestar(u: u, onde: escolhido ? 'NO PERFIL' : null),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// A etiqueta dourada com o cadeado e o preço.
class _Preco extends StatelessWidget {
  const _Preco(this.t, {required this.u});
  final String t;
  final double u;
  @override
  Widget build(BuildContext context) => Container(
        height: 38 * u,
        padding: EdgeInsets.symmetric(horizontal: 9 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8 * u), gradient: _ouro, boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 5 * u)]),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock, size: 24 * u, color: _marrom),
          SizedBox(width: 5 * u),
          Text(t, style: rubik(24.5 * u, p: FontWeight.w500, cor: _marrom)),
        ]),
      );
}

/// O rodapé de quem está testando o que ainda não é seu: o nome, TIRAR e COMPRAR (ou como se ganha).
class BarraTeste extends StatelessWidget {
  const BarraTeste({super.key, required this.u, required this.item, required this.aoTirar, required this.aoComprar});
  final double u;
  final Map item;
  final VoidCallback aoTirar, aoComprar;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text('Testando: ${item['nome']}', style: rubik(34 * u, p: FontWeight.w500, cor: ouroClaro))),
        SizedBox(height: 14 * u),
        Row(children: [
          Expanded(
            flex: 3,
            child: Pressionavel(
              key: const Key('teste_tirar'),
              aoTocar: aoTirar,
              child: Container(
                height: 116 * u,
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(26 * u), color: const Color(0xFF284680), border: Border.all(color: const Color(0xFF5B82C4), width: 4 * u)),
                child: Text('TIRAR', style: rubik(42 * u, p: FontWeight.w600)),
              ),
            ),
          ),
          SizedBox(width: 24 * u),
          Expanded(
            flex: 7,
            child: item['so_em'] is Map
                ? Text('Não se vende sozinho: ${(item['so_em'] as Map)['como']}.', key: const Key('teste_exclusiva'), textAlign: TextAlign.center, style: rubik(33 * u))
                : item['so_liga'] != null
                ? Text(comoGanhaLiga(item['so_liga']), key: const Key('teste_liga'), textAlign: TextAlign.center, style: rubik(33 * u))
                : Pressionavel(key: const Key('teste_comprar'), aoTocar: aoComprar, child: BotaoVerde('COMPRAR · ${item['preco_tc']} TC', u: u)),
          ),
        ]),
      ]);
}

/// A opção de não usar nada (ou a que já veio no avatar) abre a lista, antes da ordem alfabética.
bool semPeca(Map<String, dynamic> it) => const {'nenhum', 'original', 'auto'}.contains(it['id']);

/// Em ordem alfabética, sem ligar para acento, pelo nome no idioma do jogo.
List<T> emOrdem<T>(Iterable<T> l, String Function(T) nome, {bool Function(T)? primeiro}) {
  final chave = {for (final x in l) x: '${primeiro?.call(x) ?? false ? 0 : 1}${semAcento(tr(nome(x)))}'};
  return [...l]..sort((a, b) => chave[a]!.compareTo(chave[b]!));
}

/// Primeiro o que já é da pessoa; cada parte em ordem alfabética.
List<Map<String, dynamic>> seusPrimeiro(List<Map<String, dynamic>> l, bool Function(Map<String, dynamic>) livre) {
  final ordem = emOrdem(l, (i) => '${i['nome']}', primeiro: semPeca);
  return [...ordem.where(livre), ...ordem.where((i) => !livre(i))];
}
