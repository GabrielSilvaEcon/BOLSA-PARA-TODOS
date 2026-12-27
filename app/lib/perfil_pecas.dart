import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';
import 'toque.dart';

/// Peças do Meu Perfil, desenhadas nas medidas da arte aprovada (largura 924): `u` = largura da tela / 924.
const ouroClaro = Color(0xFFF8DB79), ouroMedio = Color(0xFFECBD48), ouroEscuro = Color(0xFFCE922D);
const perfilVerde = Color(0xFF44C06C), perfilVermelho = Color(0xFFFF6B6E), perfilCinza = Color(0xFFA2B5CA), perfilTitulo = Color(0xFF98B0CD);

TextStyle rubik(double t, {FontWeight p = FontWeight.w400, Color cor = Colors.white, bool italico = false, List<Shadow>? sombra}) =>
    TextStyle(fontFamily: 'Rubik', fontSize: t * .975, fontWeight: p, color: cor, height: 1.18, letterSpacing: 0, fontStyle: italico ? FontStyle.italic : null, shadows: sombra);

/// Texto com o degradê dourado.
class TextoOuro extends StatelessWidget {
  const TextoOuro(this.t, {super.key, required this.tam, this.peso = FontWeight.w600, this.linhas = 1});
  final String t;
  final double tam;
  final FontWeight peso;
  final int linhas;
  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ouroClaro, Color(0xFFE0A93C)]).createShader(r),
        child: Text(t, maxLines: linhas, overflow: linhas > 1 ? TextOverflow.ellipsis : null, style: rubik(tam, p: peso)),
      );
}

/// Letra branca com contorno dourado ("MEU PERFIL" e o nome do jogador).
class TextoContorno extends StatelessWidget {
  const TextoContorno(this.t, {super.key, required this.tam});
  final String t;
  final double tam;
  @override
  Widget build(BuildContext context) {
    final e = rubik(tam, p: FontWeight.w700);
    return Stack(children: [
      ExcludeSemantics(
        child: Text(t,
            maxLines: 1,
            style: TextStyle(fontFamily: 'Rubik', fontSize: tam * .975, fontWeight: FontWeight.w700, height: 1.18, letterSpacing: 0,
                shadows: [Shadow(color: const Color(0xB0000000), blurRadius: tam * .12, offset: Offset(0, tam * .05))],
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = tam * .065
                  ..strokeJoin = StrokeJoin.round
                  ..color = const Color(0xFFD29335))),
      ),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.45, 1], colors: [Colors.white, Color(0xFFF3E4C4)]).createShader(r),
        child: Text(t, maxLines: 1, style: e),
      ),
    ]);
  }
}

/// Botão redondo do topo (voltar e editar).
class BotaoRedondo extends StatelessWidget {
  const BotaoRedondo({super.key, required this.u, required this.icone, required this.rotulo, required this.aoTocar, this.desenho});
  final double u;
  final IconData icone;

  /// Desenho próprio no lugar do ícone.
  final Widget? desenho;
  final String rotulo;
  final VoidCallback aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: rotulo,
        child: Toque(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: Container(
            width: 98 * u,
            height: 98 * u,
            padding: EdgeInsets.all(4 * u),
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ouroClaro, ouroEscuro])),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF173369), width: 2.5 * u), gradient: const RadialGradient(colors: [Color(0xFF224891), Color(0xFF19397F)])),
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ouroClaro, Color(0xFFDC9F36)]).createShader(r),
                child: desenho ?? Icon(icone, size: (icone == Icons.chevron_left_rounded ? 86 : 58) * u, color: Colors.white),
              ),
            ),
          ),
        ),
      );
}

/// Painel azul de cantos redondos.
class PainelPerfil extends StatelessWidget {
  const PainelPerfil({super.key, required this.u, required this.child, this.padding});
  final double u;
  final Widget child;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding ?? EdgeInsets.fromLTRB(34 * u, 24 * u, 34 * u, 22 * u),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28 * u),
          border: Border.all(color: const Color(0xFF335594), width: 3 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF244886), Color(0xFF233D74)]),
          boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 18 * u, offset: Offset(0, 8 * u))],
        ),
        child: child,
      );
}

/// Moldura dourada de cantos recortados (faixa da liga e Conquistas).
class MolduraOuro extends StatelessWidget {
  const MolduraOuro({super.key, required this.u, required this.child, required this.padding});
  final double u;
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PintorMoldura(u), child: Padding(padding: padding, child: child));
}

class _PintorMoldura extends CustomPainter {
  _PintorMoldura(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final r = Radius.circular(30 * u), k = 30 * u, m = 2 * u;
    final w = s.width - m, h = s.height - m;
    final p = Path()
      ..moveTo(m + k, m)
      ..lineTo(w - k, m)
      ..arcToPoint(Offset(w, m + k), radius: r, clockwise: false)
      ..lineTo(w, h - k)
      ..arcToPoint(Offset(w - k, h), radius: r, clockwise: false)
      ..lineTo(m + k, h)
      ..arcToPoint(Offset(m, h - k), radius: r, clockwise: false)
      ..lineTo(m, m + k)
      ..arcToPoint(Offset(m + k, m), radius: r, clockwise: false)
      ..close();
    final area = Offset.zero & s;
    c.drawPath(p.shift(Offset(0, 6 * u)), Paint()..color = const Color(0x66050B16)..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u));
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF23498A), Color(0xFF213D77)]).createShader(area));
    c.drawRect(
        Rect.fromLTRB(11 * u, 11 * u, s.width - 11 * u, s.height - 11 * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * u
          ..color = const Color(0xFFBE9443));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * u
          ..strokeJoin = StrokeJoin.round
          ..shader = const LinearGradient(colors: [Color(0xFFDCA63C), Color(0xFFF5DA7E), Color(0xFFDCA63C)]).createShader(area));
  }

  @override
  bool shouldRepaint(_PintorMoldura o) => o.u != u;
}

/// O fundo do medalhão: raios dourados, a grade e o gráfico em alta. Centro em (461, 463) da arte, com o topo em [y0].
class FundoMedalhao extends CustomPainter {
  FundoMedalhao(this.u, this.y0, {this.calmo = false});
  final double u, y0;
  final bool calmo;

  /// (x, topo do pavio, topo do corpo, base do corpo, base do pavio), medidos na arte.
  static const _barras = [
    (49, 628, 661, 728, 762), (85, 586, 620, 662, 693), (122, 543, 590, 626, 662), (158, 594, 622, 684, 716), (195, 640, 668, 703, 737), (231, 593, 622, 668, 700), (267, 553, 579, 624, 655), (302, 505, 536, 583, 608),
    (620, 500, 517, 552, 573), (656, 463, 487, 521, 543), (693, 421, 448, 490, 513), (729, 405, 450, 514, 543), (765, 468, 500, 534, 575), (801, 432, 463, 500, 530), (838, 375, 409, 466, 498), (874, 305, 342, 408, 437), //
  ];

  /// Mercado calmo: andando de lado, em azul.
  static const _barrasCalmas = [
    (49, 560, 588, 620, 650), (85, 568, 595, 625, 655), (122, 555, 582, 618, 645), (158, 562, 590, 622, 652), (195, 558, 585, 615, 648), (231, 565, 592, 625, 655), (267, 560, 588, 620, 648), (302, 560, 588, 620, 650),
    (620, 440, 468, 500, 530), (656, 448, 475, 505, 535), (693, 435, 462, 498, 525), (729, 442, 470, 502, 532), (765, 438, 465, 495, 528), (801, 445, 472, 505, 535), (838, 440, 468, 500, 528), (874, 440, 468, 500, 530), //
  ];

  @override
  void paint(Canvas c, Size s) {
    Offset pt(num x, num y) => Offset(x * u, (y - y0) * u);
    final centro = pt(461, 463);
    final grade = Paint()
      ..strokeWidth = 1.2 * u
      ..color = const Color(0x142A63A8);
    for (var y = 350; y < 830; y += 62) {
      c.drawLine(pt(0, y), pt(924, y), grade);
    }
    for (var x = 58; x < 924; x += 62) {
      c.drawLine(pt(x, 290), pt(x, 830), grade);
    }
    final raio = 320 * u;
    final luz = Paint()
      ..shader = RadialGradient(colors: calmo ? const [Color(0x4D6FB4F0), Color(0x266FB4F0), Color(0x106FB4F0), Color(0x006FB4F0)] : const [Color(0x5CE6B641), Color(0x30DBA638), Color(0x12DBA638), Color(0x00DBA638)], stops: const [.5, .7, .86, 1]).createShader(Rect.fromCircle(center: centro, radius: raio));
    for (var i = 0; i < 14; i++) {
      final a = i * math.pi / 7 + (i.isEven ? .02 : -.05), l = i.isEven ? .085 : .05;
      c.drawPath(
          Path()
            ..moveTo(centro.dx, centro.dy)
            ..lineTo(centro.dx + math.cos(a - l) * raio, centro.dy + math.sin(a - l) * raio)
            ..lineTo(centro.dx + math.cos(a + l) * raio, centro.dy + math.sin(a + l) * raio)
            ..close(),
          luz);
    }
    c.drawCircle(centro, 237 * u, Paint()..shader = RadialGradient(colors: calmo ? const [Color(0x806FB4F0), Color(0x306FB4F0), Color(0x0D6FB4F0), Color(0x006FB4F0)] : const [Color(0x99F0C149), Color(0x3CF0C149), Color(0x10F0C149), Color(0x00F0C149)], stops: const [.7, .8, .9, 1]).createShader(Rect.fromCircle(center: centro, radius: 237 * u)));
    final corpo = Paint()..color = calmo ? const Color(0xB33C71B0) : const Color(0xB3AB8F47), linha = Paint()
      ..color = calmo ? const Color(0xB35F9BD4) : const Color(0xB3C39F46)
      ..strokeWidth = 2.6 * u;
    for (final (x, a, b, d, e) in calmo ? _barrasCalmas : _barras) {
      c.drawLine(pt(x, a), pt(x, e), linha);
      c.drawRect(Rect.fromLTRB((x - 11.5) * u, (b - y0) * u, (x + 11.5) * u, (d - y0) * u), corpo);
    }
    for (final (x, y, r) in const [(626, 324, 16), (294, 337, 13), (311, 620, 13), (646, 583, 8), (259, 382, 5)]) {
      final o = pt(x, y), g = r * u;
      final p = Path()..moveTo(o.dx, o.dy - g);
      for (var i = 1; i <= 4; i++) {
        final f = -math.pi / 2 + i * math.pi / 2;
        p.quadraticBezierTo(o.dx + math.cos(f - math.pi / 4) * g * .12, o.dy + math.sin(f - math.pi / 4) * g * .12, o.dx + math.cos(f) * g, o.dy + math.sin(f) * g);
      }
      c.drawPath(p, Paint()..color = calmo ? const Color(0xFFCFE6FF) : const Color(0xFFF8E6A6));
    }
  }

  @override
  bool shouldRepaint(FundoMedalhao o) => o.u != u || o.calmo != calmo;
}

/// O medalhão do rosto (raio 240 na arte): um aro só, fino e dourado, que vai ficando azul conforme o XP (`pct` de 0 a 1, a partir do topo).
class Medalhao extends CustomPainter {
  Medalhao(this.u, this.pct, {this.fundo, this.arco = const [Color(0xFF8CEBFF), Color(0xFF63BFF7), Color(0xFF3C80E6)]});
  final double u, pct;

  /// O fundo escolhido pelo jogador; null = ouro.
  final List<Color>? fundo;
  final List<Color> arco;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero);
    void disco(double r, List<Color> cores) =>
        c.drawCircle(o, r * u, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(Rect.fromCircle(center: o, radius: r * u)));
    c.drawCircle(o.translate(0, 6 * u), 242 * u, Paint()..color = const Color(0x88050B16)..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * u));
    disco(240, const [Color(0xFFFBEAA5), Color(0xFFE4B043), Color(0xFFD69638), Color(0xFFEDBE4A)]);
    disco(236, const [Color(0xFFF5D369), Color(0xFFE9B748), Color(0xFFDCA039), Color(0xFFE9B442)]);
    if (pct > 0) {
      final volta = Rect.fromCircle(center: o, radius: 230 * u);
      c.drawArc(volta, -math.pi / 2, pct.clamp(.004, 1.0) * 2 * math.pi, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14 * u
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: arco).createShader(volta));
    }
    disco(222, const [Color(0xFF926120), Color(0xFF926120)]);
    disco(219, fundo ?? const [Color(0xFFF5C951), Color(0xFFE9AE39), Color(0xFFD18A25)]);
  }

  @override
  bool shouldRepaint(Medalhao o) => o.u != u || o.pct != pct || '${o.fundo}' != '$fundo';
}

/// O selo de nível: hexágono dourado com asas (185 x 135 na arte).
class SeloNivel extends StatelessWidget {
  const SeloNivel({super.key, required this.u, required this.nivel});
  final double u;
  final Object? nivel;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorSelo(u),
        child: SizedBox(
          width: 185 * u,
          height: 137 * u,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('NÍVEL', style: rubik(23 * u, p: FontWeight.w600, sombra: _s)),
            Text('$nivel', style: TextStyle(fontFamily: 'Rubik', fontSize: 47 * u, letterSpacing: 0, fontWeight: FontWeight.w700, height: 1, color: Colors.white, shadows: _s)),
            SizedBox(height: 6 * u),
          ]),
        ),
      );
  List<Shadow> get _s => [Shadow(color: const Color(0xAA5F3F10), blurRadius: 3 * u, offset: Offset(0, 2 * u))];
}

class _PintorSelo extends CustomPainter {
  _PintorSelo(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero);
    Path poli(List<(double, double)> ps) {
      final p = Path()..moveTo(o.dx + ps.first.$1 * u, o.dy + ps.first.$2 * u);
      for (final (x, y) in ps.skip(1)) {
        p.lineTo(o.dx + x * u, o.dy + y * u);
      }
      return p..close();
    }

    void peca(Path p, List<Color> cores) {
      c.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cores).createShader(p.getBounds()));
      c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 * u
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFFBE8328));
    }

    Path hexa(double r) => poli([for (var i = 0; i < 6; i++) (math.sin(i * math.pi / 3) * r, -math.cos(i * math.pi / 3) * r)]);
    const claro = [Color(0xFFF8E197), Color(0xFFE6B141), Color(0xFFD29331)];
    for (final l in const [-1.0, 1.0]) {
      peca(poli([(l * 50, -34), (l * 92, -47), (l * 82, -22), (l * 50, -4)]), claro);
      peca(poli([(l * 50, -10), (l * 83, -18), (l * 74, 5), (l * 50, 20)]), claro);
      peca(poli([(l * 50, 14), (l * 73, 9), (l * 65, 27), (l * 46, 38)]), claro);
    }
    peca(poli(const [(-38, -61), (38, -61), (42, -40), (42, 44), (32, 63), (-32, 63), (-42, 44), (-42, -40)]), const [Color(0xFFF1C355), Color(0xFFCE902F)]);
    peca(hexa(68), claro);
    peca(hexa(56), const [Color(0xFFD69738), Color(0xFFE6AF41), Color(0xFFCE8F2D)]);
  }

  @override
  bool shouldRepaint(_PintorSelo o) => o.u != u;
}

/// A faixa dourada do título ("INVESTIDOR EM FORMAÇÃO").
class FaixaTitulo extends StatelessWidget {
  const FaixaTitulo(this.t, {super.key, required this.u});
  final String t;
  final double u;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorFaixa(u),
        child: Container(height: 55 * u, padding: EdgeInsets.symmetric(horizontal: 35 * u), alignment: Alignment.center, child: Text(t, maxLines: 1, style: rubik(29 * u, p: FontWeight.w600, cor: const Color(0xFF57390F)))),
      );
}

class _PintorFaixa extends CustomPainter {
  _PintorFaixa(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final k = 18 * u;
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width - k, s.height / 2)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..lineTo(k, s.height / 2)
      ..close();
    c.drawPath(p.shift(Offset(0, 5 * u)), Paint()..color = const Color(0x77050B16)..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * u));
    c.drawPath(p, Paint()..shader = const LinearGradient(colors: [Color(0xFFDC9E37), Color(0xFFEDBD49), Color(0xFFFAE48B), Color(0xFFEDBD49), Color(0xFFDC9E37)]).createShader(Offset.zero & s));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * u
          ..color = const Color(0xFFF7E198));
  }

  @override
  bool shouldRepaint(_PintorFaixa o) => o.u != u;
}
