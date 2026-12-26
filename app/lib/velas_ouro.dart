import 'dart:math';

import 'package:flutter/material.dart' hide TextPainter;

import 'idioma/pecas.dart';

import 'pecas_ouro.dart' show barlow;

typedef Vela = ({double o, double h, double l, double c});

/// Uma operação sobre o gráfico: de que vela a que vela, e a que preços.
typedef MarcaVelas = ({int de, int ate, double entrada, double saida});

/// Lê a série do servidor ({o,h,l,c}; ou só {c}, e aí cada vela liga dois fechamentos). Acima de [maximo], junta velas vizinhas.
List<Vela> lerVelas(List serie, {int maximo = 60}) {
  final out = <Vela>[];
  double? antes;
  for (final x in serie) {
    if (x is! Map || x['c'] is! num) continue;
    final c = (x['c'] as num).toDouble(), o = (x['o'] as num?)?.toDouble() ?? antes ?? c;
    out.add((o: o, h: max((x['h'] as num?)?.toDouble() ?? c, max(o, c)), l: min((x['l'] as num?)?.toDouble() ?? c, min(o, c)), c: c));
    antes = c;
  }
  if (out.length <= maximo) return out;
  final n = (out.length / maximo).ceil();
  return [
    for (var i = 0; i < out.length; i += n)
      () {
        final g = out.sublist(i, min(i + n, out.length));
        return (o: g.first.o, h: g.map((v) => v.h).reduce(max), l: g.map((v) => v.l).reduce(min), c: g.last.c);
      }()
  ];
}

/// Velas verdes e vermelhas sobre uma grade azul, como nas telas de ordem e de treino.
class PintorVelasOuro extends CustomPainter {
  PintorVelasOuro(this.velas, this.u, {this.colunas = 6, this.linhas = 4, this.eixo = false, this.marcas = const [], this.rotulos = false, this.t = 1, this.folga = .06});
  final List<Vela> velas;
  final double u, t, folga;
  final int colunas, linhas;

  /// Desenha o eixo da esquerda e de baixo mais claros, sem a linha de cima.
  final bool eixo;
  final List<MarcaVelas> marcas;
  final bool rotulos;
  static const verde = Color(0xFF3BB273), vermelho = Color(0xFFEE4C49);
  static const _azul = Color(0xFF56A0E8), _ouro = Color(0xFFEDB946);

  @override
  void paint(Canvas c, Size s) {
    final g = Paint()
      ..color = const Color(0xFF284F94)
      ..strokeWidth = 3 * u;
    for (var i = eixo ? 1 : 0; i <= linhas; i++) {
      final y = s.height * i / linhas;
      c.drawLine(Offset(0, y), Offset(s.width, y), g);
    }
    for (var i = 1; i < colunas; i++) {
      final x = s.width * i / colunas;
      c.drawLine(Offset(x, 0), Offset(x, s.height), g);
    }
    if (eixo) {
      final e = Paint()
        ..color = const Color(0xFF2853A1)
        ..strokeWidth = 4 * u;
      c.drawLine(Offset.zero, Offset(0, s.height), e);
      c.drawLine(Offset(0, s.height), Offset(s.width, s.height), e);
    }
    if (velas.isEmpty) return;
    var hi = velas.map((v) => v.h).reduce(max), lo = velas.map((v) => v.l).reduce(min);
    for (final m in marcas) {
      hi = max(hi, max(m.entrada, m.saida));
      lo = min(lo, min(m.entrada, m.saida));
    }
    final faixa = max(hi - lo, hi.abs() * 1e-4 + 1e-9), passo = s.width / max(velas.length, 12), x0 = (s.width - passo * velas.length) / 2;
    final topo = s.height * folga, area = s.height * (1 - 2 * folga);
    double y(double p) => topo + (hi - p) / faixa * area;
    double xc(int i) => x0 + passo * (i + .5);
    final larg = min(passo * .68, 36 * u), n = (velas.length * t).ceil();
    for (var i = 0; i < n; i++) {
      final v = velas[i], x = xc(i), p = Paint()..color = v.c >= v.o ? verde : vermelho;
      c.drawRect(Rect.fromCenter(center: Offset(x, (y(v.h) + y(v.l)) / 2), width: max(1, min(5 * u, larg * .5)), height: max(1, y(v.l) - y(v.h))), p);
      final a = y(max(v.o, v.c)), b = y(min(v.o, v.c));
      c.drawRect(Rect.fromLTRB(x - larg / 2, a, x + larg / 2, max(b, a + 4 * u)), p);
    }
    if (t < 1) return;
    void bola(Offset o, Color cor) {
      c.drawCircle(o, 24 * u, Paint()..color = cor.withValues(alpha: .55)..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * u));
      c.drawCircle(o, 19 * u, Paint()..color = Color.lerp(cor, Colors.white, .25)!);
      c.drawCircle(o, 14.5 * u, Paint()..color = Color.lerp(cor, const Color(0xFF1B3E82), .28)!);
    }

    void escreve(String t, Offset o, Color cor, bool acima) {
      final p = TextPainter(text: TextSpan(text: t, style: barlow(40 * u, forte: true, cor: cor)), textDirection: TextDirection.ltr)..layout();
      final dir = o.dx + 34 * u + p.width <= s.width;
      p.paint(c, Offset(dir ? o.dx + 34 * u : o.dx - 34 * u - p.width, (o.dy + (acima ? -34 * u : 28 * u) - p.height / 2).clamp(0, s.height - p.height)));
      p.dispose();
    }

    for (final m in marcas) {
      final a = Offset(xc(m.de.clamp(0, velas.length - 1)), y(m.entrada)), b = Offset(xc(m.ate.clamp(0, velas.length - 1)), y(m.saida)), d = b - a, dist = d.distance;
      for (var k = 26 * u; k < dist - 24 * u; k += 27 * u) {
        final q = k / dist;
        c.drawLine(a + d * q, a + d * min(1, (k + 16 * u) / dist), Paint()
          ..color = q < .5 ? _azul : _ouro
          ..strokeWidth = 5 * u
          ..strokeCap = StrokeCap.round);
      }
      bola(a, _azul);
      bola(b, _ouro);
      if (rotulos) {
        final sobe = m.saida >= m.entrada;
        escreve('ENTRADA', a, _azul, !sobe);
        escreve('SAÍDA', b, _ouro, sobe);
      }
    }
  }

  @override
  bool shouldRepaint(PintorVelasOuro o) => o.velas != velas || o.u != u || o.t != t || o.marcas != marcas;
}
