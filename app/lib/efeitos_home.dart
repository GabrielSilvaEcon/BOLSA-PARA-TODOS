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

/// Bolhas subindo devagar, no tema do mar. Poucas, só com círculos simples, guiadas pelo relógio [t] (0..1, repetindo sem emenda).
class Bolhas extends CustomPainter {
  Bolhas(this.t, {this.quantas = 14, this.forca = 1}) : super(repaint: t);
  final Animation<double> t;
  final int quantas;
  final double forca;

  // lugar, tamanho, voltas por ciclo do relógio e atraso de cada uma
  static final _todas = List.generate(24, (i) {
    final r = math.Random(i * 17 + 3);
    return (r.nextDouble(), 1.8 + r.nextDouble() * 4.2, 1 + r.nextInt(2), r.nextDouble());
  });

  @override
  void paint(Canvas c, Size s) {
    final cheia = Paint(), fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final (x, raio, voltas, atraso) in _todas.take(quantas)) {
      final f = (t.value * voltas + atraso) % 1.0, a = math.sin(f * math.pi) * forca;
      final o = Offset(x * s.width + math.sin((f * 3 + atraso) * math.pi * 2) * 7, s.height * (1.04 - 1.08 * f)), r = raio * (.7 + .3 * f);
      c.drawCircle(o, r, cheia..color = const Color(0xFF9FDCFF).withValues(alpha: .16 * a));
      c.drawCircle(o, r, fio..color = const Color(0xFFC9ECFF).withValues(alpha: .5 * a));
      c.drawCircle(o.translate(-r * .35, -r * .35), r * .22, cheia..color = Colors.white.withValues(alpha: .7 * a));
    }
  }

  @override
  bool shouldRepaint(Bolhas o) => o.t != t || o.quantas != quantas || o.forca != forca;
}

/// Faixa de luz atravessando uma arte recortada (o brilho segue o desenho, não o retângulo). Passa [vezes] vezes por volta do relógio [t].
class LuzNaArte extends StatelessWidget {
  const LuzNaArte(this.arte, {super.key, required this.t, this.vezes = 1, this.atraso = 0});
  final String arte;
  final Animation<double> t;
  final int vezes;
  final double atraso; // 0..1, para dois brilhos não passarem juntos

  @override
  Widget build(BuildContext context) => !Efeitos.ligados(context)
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: AnimatedBuilder(
            animation: t,
            child: Image.asset(arte, fit: BoxFit.fill, excludeFromSemantics: true),
            builder: (_, f) {
              final k = ((t.value * vezes + atraso) % 1.0) / .3;
              if (k <= 0 || k >= 1) return const SizedBox.expand();
              final x = -1.6 + 3.2 * Curves.easeInOut.transform(k);
              return ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => LinearGradient(begin: Alignment(x - .4, -1), end: Alignment(x + .4, 1), colors: const [Color(0x00FFFFFF), Color(0x80FFFFFF), Color(0x00FFFFFF)], stops: const [.3, .5, .7]).createShader(r),
                child: f,
              );
            },
          ),
        );
}

/// Raios dourados girando atrás do que merece destaque.
class RaiosLuz extends CustomPainter {
  RaiosLuz(this.t, {this.forca = 1}) : super(repaint: t);
  final Animation<double> t;
  final double forca;
  @override
  void paint(Canvas c, Size s) {
    final r = s.shortestSide / 2;
    c.translate(s.width / 2, s.height / 2);
    c.rotate(t.value * 2 * math.pi);
    final p = Paint()
      ..shader = RadialGradient(colors: [const Color(0xFFFFF0B0).withValues(alpha: .7 * forca), const Color(0xFFFFD55A).withValues(alpha: .35 * forca), const Color(0x00FFD55A)], stops: const [.3, .65, 1]).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    for (var i = 0; i < 12; i++) {
      final g = i * math.pi / 6, l = i.isEven ? .11 : .06, a = i.isEven ? r : r * .82;
      c.drawPath(Path()..addPolygon([Offset.zero, Offset(math.cos(g - l) * a, math.sin(g - l) * a), Offset(math.cos(g + l) * a, math.sin(g + l) * a)], true), p);
    }
  }

  @override
  bool shouldRepaint(RaiosLuz o) => o.t != t || o.forca != forca;
}

/// Brilhos de quatro pontas que acendem e apagam em lugares diferentes, sempre perto da borda (não cobrem o texto do meio).
class Brilhos extends CustomPainter {
  Brilhos(this.t, {this.quantos = 10, this.tam = 9, this.voltas = 3, this.cor = const Color(0xFFFFF3C4)}) : super(repaint: t);
  final Animation<double> t;
  final int quantos, voltas;
  final double tam;
  final Color cor;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    for (var i = 0; i < quantos; i++) {
      final v = t.value * voltas + i / quantos, f = v % 1.0;
      if (f > .45) continue;
      // muda de lugar a cada vez que acende; o ciclo inteiro repete sem emenda
      final r = math.Random(i * 97 + (v.floor() % voltas) * 13 + 5), volta = r.nextDouble() * 2 * (s.width + s.height), a = math.sin(f / .45 * math.pi), g = tam * (.6 + .6 * r.nextDouble()) * a;
      final o = volta < s.width
          ? Offset(volta, 0)
          : volta < s.width + s.height
              ? Offset(s.width, volta - s.width)
              : volta < 2 * s.width + s.height
                  ? Offset(volta - s.width - s.height, s.height)
                  : Offset(0, volta - 2 * s.width - s.height);
      c.drawCircle(o, g * .9, p..color = cor.withValues(alpha: .22 * a));
      final d = g * .16;
      c.drawPath(
          Path()..addPolygon([Offset(0, -g), Offset(d, -d), Offset(g, 0), Offset(d, d), Offset(0, g), Offset(-d, d), Offset(-g, 0), Offset(-d, -d)].map((q) => q + o).toList(), true),
          p..color = Color.lerp(cor, Colors.white, .5)!.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(Brilhos o) => o.t != t || o.quantos != quantos || o.tam != tam || o.cor != cor;
}

/// Uma faixa de luz atravessando um cartão de cantos redondos. [atraso] (0..1) faz os cartões acenderem em cascata.
class PassaLuz extends CustomPainter {
  PassaLuz(this.t, {this.raio = 14, this.vezes = 2, this.atraso = 0, this.cor = Colors.white}) : super(repaint: t);
  final Animation<double> t;
  final double raio, atraso;
  final int vezes;
  final Color cor;
  @override
  void paint(Canvas c, Size s) {
    final k = ((t.value * vezes - atraso) % 1.0) / .28;
    if (k >= 1) return;
    final x = -1.6 + 3.2 * Curves.easeInOut.transform(k), a = Offset.zero & s;
    c.drawRRect(RRect.fromRectAndRadius(a, Radius.circular(raio)),
        Paint()..shader = LinearGradient(begin: Alignment(x - .5, -1), end: Alignment(x + .5, 1), colors: [cor.withValues(alpha: 0), cor.withValues(alpha: .42), cor.withValues(alpha: 0)], stops: const [.3, .5, .7]).createShader(a));
  }

  @override
  bool shouldRepaint(PassaLuz o) => o.t != t || o.atraso != atraso || o.raio != raio || o.vezes != vezes || o.cor != cor;
}
