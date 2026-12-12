import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Modo de efeitos reduzidos, decidido sozinho (o jogador não precisa configurar):
/// - liga se o celular pede menos animação (acessibilidade: "remover animações");
/// - liga se o aparelho está demorando para desenhar (média acima de ~22 ms por quadro nos primeiros segundos).
/// Com ele ligado, partículas, reflexos e pulsos somem; os toques e a navegação continuam iguais.
class Efeitos {
  static final reduzidos = ValueNotifier<bool>(false);
  static bool _medindo = false;
  static final _tempos = <int>[];

  /// Chamado uma vez na tela inicial: começa a medir o desempenho dos primeiros quadros.
  static void iniciar(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) reduzidos.value = true;
    if (_medindo || reduzidos.value) return;
    _medindo = true;
    SchedulerBinding.instance.addTimingsCallback(_mediu);
  }

  static void _mediu(List<FrameTiming> ts) {
    for (final t in ts) {
      _tempos.add(math.max(t.buildDuration.inMicroseconds, t.rasterDuration.inMicroseconds));
    }
    if (_tempos.length < 90) return;
    SchedulerBinding.instance.removeTimingsCallback(_mediu);
    _tempos.sort();
    final mediana = _tempos[_tempos.length ~/ 2], p90 = _tempos[(_tempos.length * 0.9).floor()];
    if (mediana > 22000 || p90 > 40000) reduzidos.value = true;
    _tempos.clear();
  }

  /// Efeitos ligados neste contexto (sem modo reduzido e sem o pedido de "remover animações" do sistema).
  static bool ligados(BuildContext context) => !reduzidos.value && MediaQuery.maybeDisableAnimationsOf(context) != true;
}

/// Partículas e luzes da tela inicial, num único pintor guiado pelo relógio [t] (0..1, repetindo).
/// Poucas partículas e só formas simples, para ficar leve em qualquer celular.
class ParticulasHome extends CustomPainter {
  ParticulasHome({required this.t, required this.arena, required this.repaint}) : super(repaint: repaint);
  final Animation<double> t;
  final Rect arena;
  final Listenable repaint;

  static final _azuis = List.generate(16, (i) {
    final r = math.Random(i * 7 + 3);
    return (r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 1.8, 0.3 + r.nextDouble() * 0.7, r.nextDouble());
  });
  static final _douradas = List.generate(10, (i) {
    final r = math.Random(i * 13 + 5);
    return (r.nextDouble(), r.nextDouble(), 1.0 + r.nextDouble() * 1.6, 0.5 + r.nextDouble(), r.nextDouble());
  });

  @override
  void paint(Canvas c, Size s) {
    final v = t.value;
    // luz ambiente azul/ciano respirando no centro
    final amb = 0.10 + 0.05 * math.sin(v * math.pi * 2 * 2);
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = RadialGradient(center: const Alignment(0, -0.2), radius: 0.9, colors: [const Color(0xFF3FD0FF).withValues(alpha: amb), Colors.transparent]).createShader(Offset.zero & s),
    );
    // pontos de luz azuis subindo devagar
    final azul = Paint();
    for (final (x, y, raio, vel, fase) in _azuis) {
      final yy = ((y - v * vel) % 1.0) * s.height;
      final xx = x * s.width + math.sin((v * 2 + fase) * math.pi * 2) * 8;
      final a = (0.25 + 0.35 * math.sin((v * 3 + fase) * math.pi * 2).abs());
      azul
        ..color = const Color(0xFF8FDCFF).withValues(alpha: a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
      c.drawCircle(Offset(xx, yy), raio, azul);
    }
    // partículas douradas em volta da arena
    final ouro = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    for (final (x, y, raio, vel, fase) in _douradas) {
      final f = (v * vel + fase) % 1.0;
      final xx = arena.left + x * arena.width + math.sin((f + fase) * math.pi * 4) * 6;
      final yy = arena.bottom - f * arena.height * 1.1 + (y - 0.5) * 20;
      final a = math.sin(f * math.pi) * 0.8;
      ouro.color = const Color(0xFFFFD36B).withValues(alpha: a);
      c.drawCircle(Offset(xx, yy), raio, ouro);
    }
    // reflexo de luz cruzando o cenário de vez em quando (uma passada a cada volta do relógio)
    final passo = (v * 2) % 1.0;
    if (passo < 0.25) {
      final k = passo / 0.25;
      final x0 = -s.width * 0.5 + k * s.width * 2;
      final faixa = Path()
        ..moveTo(x0, 0)
        ..lineTo(x0 + 60, 0)
        ..lineTo(x0 - s.height * 0.35 + 60, s.height)
        ..lineTo(x0 - s.height * 0.35, s.height)
        ..close();
      c.drawPath(faixa, Paint()..shader = LinearGradient(colors: [Colors.transparent, Colors.white.withValues(alpha: 0.06 * math.sin(k * math.pi)), Colors.transparent]).createShader(faixa.getBounds()));
    }
  }

  @override
  bool shouldRepaint(ParticulasHome o) => o.arena != arena;
}

/// Brilho pulsante discreto em volta de um botão (Batalha).
class BrilhoPulsante extends StatelessWidget {
  const BrilhoPulsante({super.key, required this.t, required this.cor, required this.child, this.raio = 16});
  final Animation<double> t;
  final Color cor;
  final Widget child;
  final double raio;

  @override
  Widget build(BuildContext context) {
    if (!Efeitos.ligados(context)) return child;
    return AnimatedBuilder(
      animation: t,
      child: child,
      builder: (_, f) {
        final k = 0.5 + 0.5 * math.sin(t.value * math.pi * 2 * 5);
        return DecoratedBox(
          decoration: ShapeDecoration(
            shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(raio)),
            shadows: [BoxShadow(color: cor.withValues(alpha: 0.25 + 0.4 * k), blurRadius: 10 + 14 * k, spreadRadius: 1 + 2 * k)],
          ),
          child: f,
        );
      },
    );
  }
}

/// Faíscas douradas ocasionais em volta de um botão (Carteira).
class Faiscas extends StatelessWidget {
  const Faiscas({super.key, required this.t, required this.child});
  final Animation<double> t;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Efeitos.ligados(context)) return child;
    return Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
      child,
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Faiscas(t)))),
    ]);
  }
}

class _Faiscas extends CustomPainter {
  _Faiscas(this.t) : super(repaint: t);
  final Animation<double> t;
  static final _p = List.generate(6, (i) {
    final r = math.Random(i * 31 + 11);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble());
  });

  @override
  void paint(Canvas c, Size s) {
    final ciclo = (t.value * 3) % 1.0; // a cada ~3 s, uma rajada curta
    if (ciclo > 0.3) return;
    final k = ciclo / 0.3;
    final p = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
    for (final (x, y, fase) in _p) {
      final f = (k + fase * 0.3).clamp(0.0, 1.0);
      final a = math.sin(f * math.pi);
      p.color = const Color(0xFFFFE08A).withValues(alpha: a);
      final o = Offset(s.width * (0.15 + 0.7 * x), s.height * (0.1 + 0.5 * y) - f * 14);
      c.drawCircle(o, 1.6 + a * 1.2, p);
      c.drawLine(o.translate(-3 * a, 0), o.translate(3 * a, 0), p..strokeWidth = 1);
      c.drawLine(o.translate(0, -3 * a), o.translate(0, 3 * a), p);
    }
  }

  @override
  bool shouldRepaint(_Faiscas o) => false;
}
