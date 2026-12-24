import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'corpo_inteiro.dart';

/// O palco do resultado: os dois jogadores de corpo inteiro nos pódios, o título e o placar. Medidas em pontos da tela aprovada (1189 de largura,
/// 1390 de altura até o fim do placar). [r] = a escala das peças; a largura usa sempre a tela toda.
class PalcoResultado extends StatefulWidget {
  const PalcoResultado({super.key, required this.estado, required this.avatarVoce, required this.avatarAdv, required this.nomeAdv, required this.placar, required this.r, required this.animar, this.aoTocarAdv});
  final String estado, nomeAdv; // estado: vitoria | derrota | empate
  final Object? avatarVoce, avatarAdv;

  /// Lucro de cada um já em texto, com a cor: (você, adversário).
  final Widget Function(bool voce) placar;
  final double r;
  final bool animar;
  final Widget Function(Widget filho)? aoTocarAdv;

  static const altura = 1390.0;

  @override
  State<PalcoResultado> createState() => _PalcoResultadoState();
}

class _PalcoResultadoState extends State<PalcoResultado> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(0);
  Ticker? _tk;

  @override
  void initState() {
    super.initState();
    if (widget.animar) {
      _tk = createTicker((d) => _t.value = d.inMicroseconds / 1e6)..start();
    } else {
      _t.value = 60;
    }
  }

  @override
  void dispose() {
    _tk?.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final w = bc.maxWidth, u = w / 1189, r = widget.r, empate = widget.estado == 'empate', venci = widget.estado == 'vitoria';
        // cada lado: centro, tamanho do corpo, chão, pódio e faixa. O vencedor é maior e está mais alto; no empate os dois são iguais
        Widget lado(bool voce) {
          final ganhou = !empate && voce == venci, x = (voce ? (empate ? 318.0 : (ganhou ? 338.0 : 322.0)) : (empate ? 871.0 : (ganhou ? 851.0 : 866.0))) * u;
          final corpo = (empate ? .612 : (ganhou ? .6425 : .587)) * r, chao = (ganhou ? 1153.0 : 1166.0) * r;
          final lp = (empate ? 450.0 : (ganhou ? 497.0 : 418.0)) * r, tp = (ganhou ? 1094.0 : 1114.0) * r, hp = (ganhou ? 188.0 : 168.0) * r;
          final lf = (empate ? 440.0 : (ganhou ? 454.0 : 426.0)) * r;
          final m = empate ? Movimento.pronto : (ganhou ? Movimento.festa : Movimento.triste), z = CorpoInteiro.tamanho(m, corpo), pes = CorpoInteiro.pes(m, corpo);
          return AnimatedBuilder(
            animation: _t,
            builder: (_, filho) {
              final k = Curves.easeOutBack.transform(((_t.value - (voce ? .15 : .3)) / .45).clamp(0.0, 1.0));
              return Opacity(opacity: k.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, (1 - k) * 70 * r), child: filho));
            },
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: x - lp / 2, top: tp, width: lp, height: hp, child: Image.asset('assets/resultado/podio_${ganhou ? 'ouro' : 'prata'}.webp', fit: BoxFit.fill)),
Positioned(left: x - 150 * r, top: chao - 40 * r, width: 300 * r, height: 52 * r, child: CustomPaint(painter: _Sombra(r))),
              Positioned(left: x - pes.dx, top: chao - pes.dy, width: z.width, height: z.height, child: CorpoInteiro(key: Key('corpo_${voce ? 'voce' : 'adv'}_${m.name}'), movimento: m, avatar: voce ? widget.avatarVoce : widget.avatarAdv, tempo: _t, escala: corpo, parado: !widget.animar)),
              Positioned(
                left: x - lf / 2,
                top: 1184 * r,
                width: lf,
                height: 114 * r,
                child: DecoratedBox(
                  decoration: BoxDecoration(image: DecorationImage(image: AssetImage('assets/resultado/faixa_${voce ? 'azul' : 'verm'}.webp'), fit: BoxFit.fill)),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(50 * r, 3 * r, 50 * r, 34 * r),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(voce ? 'Você' : widget.nomeAdv, maxLines: 1, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w700, fontSize: 53 * r, height: 1.1, color: Colors.white, shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, 2.5 * r), blurRadius: 3 * r)]))),
                  ),
                ),
              ),
              Positioned(left: x - min(x, w - x) + 8 * u, width: 2 * min(x, w - x) - 16 * u, top: 1280 * r, height: 98 * r, child: FittedBox(fit: BoxFit.scaleDown, child: widget.placar(voce))),
            ]),
          );
        }

        final adv = lado(false);
        final luz = empate ? null : (venci ? 338.0 : 851.0);
        return SizedBox(
          width: w,
          height: PalcoResultado.altura * r,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: AnimatedBuilder(animation: _t, builder: (_, f) => Opacity(opacity: ((_t.value - .1) / .5).clamp(0.0, 1.0), child: f), child: RepaintBoundary(child: CustomPaint(painter: _Fachos(u, r, luz))))),
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Festa(_t, u, r, venci)))),
            Positioned.fill(child: adv),
            Positioned.fill(child: lado(true)),
            if (widget.aoTocarAdv != null) Positioned(left: w * .56, right: 0, top: 520 * r, height: 780 * r, child: widget.aoTocarAdv!(const SizedBox.expand())),
            Positioned(
              left: w / 2 - 302 * r,
              top: 143 * r,
              width: 604 * r,
              height: 352 * r,
              child: AnimatedBuilder(
                animation: _t,
                builder: (_, f) {
                  final k = ((_t.value - .1) / .3).clamp(0.0, 1.0), s = 1 + (1 - Curves.easeIn.transform(k)) * .9 + (venci && widget.animar ? .012 * sin(_t.value * 2.4) : 0);
                  return Opacity(opacity: min(1, k * 2), child: Transform.scale(scale: s, child: f));
                },
                child: Image.asset('assets/resultado/t_${widget.estado}.webp', key: const Key('resultado_titulo'), fit: BoxFit.contain, semanticLabel: switch (widget.estado) { 'vitoria' => 'Vitória', 'derrota' => 'Derrota', _ => 'Empate' }),
              ),
            ),
          ]),
        );
      });
}

/// Sombra dos pés no pódio.
class _Sombra extends CustomPainter {
  const _Sombra(this.r);
  final double r;

  @override
  void paint(Canvas c, Size z) => c.drawOval(Offset.zero & z, Paint()
    ..color = const Color(0x52301C08)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * r));

  @override
  bool shouldRepaint(_Sombra o) => o.r != r;
}

/// Os holofotes nos jogadores: o de quem venceu é dourado e mais forte. Desenhado uma vez só.
class _Fachos extends CustomPainter {
  const _Fachos(this.u, this.r, this.vencedor);
  final double u, r;
  final double? vencedor; // centro de quem venceu, em pontos da tela aprovada; null = empate

  void _facho(Canvas c, double x, double topo, double larg, double base, Color cor, double a) {
    final p = Path()
      ..moveTo(x - topo, 120 * r)
      ..lineTo(x + topo, 120 * r)
      ..lineTo(x + larg, base)
      ..quadraticBezierTo(x, base + 40 * r, x - larg, base)
      ..close();
    final q = Rect.fromLTRB(x - larg, 120 * r, x + larg, base + 20 * r);
    c.drawPath(p, Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * r)
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: a * .2), cor.withValues(alpha: a), cor.withValues(alpha: a * .85)], stops: const [0, .45, 1]).createShader(q));
    c.drawOval(Rect.fromCenter(center: Offset(x, base), width: larg * 2.5, height: 120 * r), Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 26 * r)
      ..color = cor.withValues(alpha: a * .55));
  }

  @override
  void paint(Canvas c, Size z) {
    if (vencedor == null) {
      for (final x in [318.0, 871.0]) {
        _facho(c, x * u, 70 * r, 215 * r, 1190 * r, const Color(0xFF9CC4FF), .2);
      }
      return;
    }
    _facho(c, vencedor! * u, 80 * r, 232 * r, 1185 * r, const Color(0xFFFFD98A), .36);
    _facho(c, (vencedor! < 594 ? 866.0 : 322.0) * u, 60 * r, 185 * r, 1200 * r, const Color(0xFF8FB4E8), .15);
  }

  @override
  bool shouldRepaint(_Fachos o) => o.u != u || o.r != r || o.vencedor != vencedor;
}

/// Na vitória: raios girando atrás do título, fogos, estrelas e confete dourado. Nos outros: papéis prateados caindo devagar.
class _Festa extends CustomPainter {
  _Festa(this.t, this.u, this.r, this.festa) : super(repaint: t);
  final ValueNotifier<double> t;
  final double u, r;
  final bool festa;

  static final _g = List.generate(40, (i) {
    final x = Random(i * 41 + 5);
    return (x.nextDouble(), x.nextDouble(), x.nextDouble());
  });

  @override
  void paint(Canvas c, Size z) {
    final s = t.value, w = z.width, acende = ((s - .1) / .5).clamp(0.0, 1.0);
    if (!festa) {
      // papéis prateados caindo devagar
      for (final g in _g.take(16)) {
        final f = (s * (.05 + .04 * g.$3) + g.$2) % 1.0;
        c.save();
        c.translate(g.$1 * w + sin(s + g.$3 * 9) * 14 * r, f * 1250 * r);
        c.rotate(s * (.6 + g.$3) + g.$1 * 6);
        c.scale(1, cos(s * 2 + g.$2 * 6).abs() * .8 + .2);
        c.drawRect(Rect.fromCenter(center: Offset.zero, width: 20 * r, height: 11 * r), Paint()..color = const Color(0xFFB9C8DE).withValues(alpha: .5 * sin(f * pi)));
        c.restore();
      }
      return;
    }
    // raios atrás do título
    final o = Offset(w / 2, 300 * r);
    for (var i = 0; i < 16; i++) {
      final a = i * pi / 8 + s * .1, d = 620 * r * (i.isEven ? 1 : .8), e = i.isEven ? .075 : .045;
      final p = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + cos(a - e) * d, o.dy + sin(a - e) * d)
        ..lineTo(o.dx + cos(a + e) * d, o.dy + sin(a + e) * d)
        ..close();
      c.drawPath(p, Paint()
        ..blendMode = BlendMode.plus
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * r)
        ..shader = RadialGradient(colors: [const Color(0xFFFFD36B).withValues(alpha: .2 * acende), const Color(0x00FFD36B)], stops: const [.3, 1]).createShader(Rect.fromCircle(center: o, radius: d)));
    }
    // fogos: três lugares, cada um no seu tempo
    for (final (i, (x, y, raio, cor)) in const [(212.0, 282.0, 128.0, Color(0xFFFFD27A)), (1012.0, 338.0, 104.0, Color(0xFFFF7A86)), (882.0, 142.0, 86.0, Color(0xFFE8C27A)), (120.0, 610.0, 80.0, Color(0xFF7FE0A8))].indexed) {
      final f = ((s + i * .85) / 2.9) % 1.0, ab = Curves.easeOutCubic.transform(min(1, f / .5)), some = (1 - (f - .45) / .5).clamp(0.0, 1.0), q = Offset(x * u, y * r);
      final luz = Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [cor.withValues(alpha: .3 * some), cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: q, radius: raio * r * 1.1));
      c.drawCircle(q, raio * r * 1.1, luz);
      final risco = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4 * r
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: some), cor.withValues(alpha: some), cor.withValues(alpha: some * .9)], stops: const [0, .35, 1]).createShader(Rect.fromCircle(center: q, radius: raio * r * 1.1));
      for (var k = 0; k < 26; k++) {
        final g = _g[(k + i * 7) % 40], a = k * 2 * pi / 26 + g.$1 * .2, d = raio * r * (k.isEven ? .85 + .2 * g.$2 : .5 + .25 * g.$2), dir = Offset(cos(a), sin(a));
        final cai = Offset(0, 40 * r * f * f), de = max(0.0, (f - .25) / .75) * .7;
        final p0 = q + dir * d * (.12 + de) * ab, p1 = q + dir * d * ab + cai;
        c.drawLine(p0, p1, risco);
        c.drawCircle(p1, 3.4 * r, Paint()..color = Color.lerp(cor, Colors.white, .5)!.withValues(alpha: some));
      }
    }
    // estrelas de quatro pontas em volta do título
    for (final (i, (x, y, l)) in const [(468.0, 146.0, 22.0), (707.0, 139.0, 22.0), (431.0, 98.0, 12.0), (372.0, 468.0, 15.0), (795.0, 476.0, 21.0), (517.0, 520.0, 11.0), (863.0, 453.0, 12.0), (661.0, 511.0, 10.0)].indexed) {
      final b = (.35 + .65 * sin(s * 2.6 + i * 1.7).abs()) * acende, q = Offset(w / 2 + (x - 594.5) * r, y * r), k = l * r * (.7 + .3 * b), p = Path()..moveTo(q.dx, q.dy - k);
      for (final (dx, dy, mx, my) in const [(1.0, 0.0, 1.0, -1.0), (0.0, 1.0, 1.0, 1.0), (-1.0, 0.0, -1.0, 1.0), (0.0, -1.0, -1.0, -1.0)]) {
        p.quadraticBezierTo(q.dx + mx * k * .12, q.dy + my * k * .12, q.dx + dx * k, q.dy + dy * k);
      }
      c.drawPath(p, Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: b));
    }
    // confete dourado sem parar, leve
    for (final (i, g) in _g.take(22).indexed) {
      final f = (s * (.07 + .06 * g.$3) + g.$2) % 1.0;
      c.save();
      c.translate(g.$1 * w + sin(s * 1.3 + i) * 18 * r, f * 1280 * r);
      c.rotate(s * (1 + g.$3) + i);
      c.scale(1, cos(s * 3 + i).abs() * .75 + .25);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 38 * r, height: 17 * r), Radius.circular(4 * r)), Paint()..color = (i % 3 == 0 ? const Color(0xFFFFE08A) : const Color(0xFFE0A93A)).withValues(alpha: .9 * min(1, sin(f * pi) * 2.5)));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Festa o) => o.r != r || o.u != u || o.festa != festa;
}
