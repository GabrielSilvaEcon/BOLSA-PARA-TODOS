import 'dart:math';

import 'package:flutter/material.dart';

import 'passos.dart';

/// Gráfico de ensino do Módulo 1: as velas do mercado de treino com as camadas de cada lição (média, volume, suporte e
/// resistência, rompimento) e o "teste de toque" de cada tarefa. Com [realce], acende a resposta (o tutorial ajuda quem errou).
class GraficoEscola extends StatelessWidget {
  const GraficoEscola({super.key, required this.velas, required this.visao, this.realce, this.aoTocar, this.iRompimento = -1, this.suporte = 20.0, this.resistencia = 21.0, this.pulso = 0});
  final List<Map<String, dynamic>> velas;
  final VisaoGrafico visao;
  final TarefaGrafico? realce;
  final void Function(Offset local, Size tamanho)? aoTocar;
  final int iRompimento;
  final double suporte, resistencia;

  /// 0..1, anima o brilho do realce.
  final double pulso;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      final tam = Size(c.maxWidth, c.maxHeight);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: aoTocar == null ? null : (d) => aoTocar!(d.localPosition, tam),
        child: CustomPaint(size: tam, painter: PintorEscola(this)),
      );
    });
  }

  /// A vela grande da "lupa" (corpo e pavios): abre 20,20, fecha 20,70, máxima 21,00, mínima 20,05.
  static const lupa = {'o': 20.2, 'h': 21.0, 'l': 20.05, 'c': 20.7};

  /// Confere se o toque em [p] (no tamanho [s]) acerta a [tarefa].
  bool acertou(TarefaGrafico tarefa, Offset p, Size s) {
    final g = Geometria(this, s);
    if (visao.lupa) {
      final x = s.width / 2;
      final yH = g.yLupa(lupa['h']!), yTopo = g.yLupa(max(lupa['o']!, lupa['c']!)), yBase = g.yLupa(min(lupa['o']!, lupa['c']!));
      return switch (tarefa) {
        TarefaGrafico.pavio => (p.dx - x).abs() < 34 && p.dy >= yH - 16 && p.dy <= yTopo + 2,
        TarefaGrafico.corpo => (p.dx - x).abs() < 50 && p.dy > yTopo && p.dy < yBase,
        _ => false,
      };
    }
    final i = g.indice(p.dx);
    Map<String, dynamic>? v = (i >= 0 && i < velas.length) ? velas[i] : null;
    bool cor(bool verde) {
      // tolera o vizinho (velas finas no celular)
      for (final k in [i, i - 1, i + 1]) {
        if (k < 0 || k >= velas.length) continue;
        final w = velas[k];
        final sobe = (w['c'] as num) > (w['o'] as num);
        if (sobe == verde && p.dy >= g.y((w['h'] as num).toDouble()) - 14 && p.dy <= g.y((w['l'] as num).toDouble()) + 14) return true;
      }
      return false;
    }

    switch (tarefa) {
      case TarefaGrafico.ultimaVela:
        return i >= velas.length - 2 && p.dx <= s.width;
      case TarefaGrafico.velaVerde:
        return cor(true);
      case TarefaGrafico.velaVermelha:
        return cor(false);
      case TarefaGrafico.media:
        final mm = g.media();
        if (v == null || mm[i] == null) return false;
        return (p.dy - g.y(mm[i]!)).abs() < 18;
      case TarefaGrafico.volume:
        return visao.volume && p.dy >= g.topoVolume - 6;
      case TarefaGrafico.suporte:
        return (p.dy - g.y(suporte)).abs() < 18 && p.dy < g.baseGrafico;
      case TarefaGrafico.resistencia:
        return (p.dy - g.y(resistencia)).abs() < 18 && p.dy < g.baseGrafico;
      case TarefaGrafico.rompimento:
        return (i - iRompimento).abs() <= 1 && p.dy < g.baseGrafico;
      default:
        return false;
    }
  }
}

/// Contas de posição do gráfico (as mesmas para desenhar e para conferir o toque).
class Geometria {
  Geometria(this.g, this.s) {
    final vs = g.velas;
    var lo = double.infinity, hi = -double.infinity;
    for (final v in vs) {
      lo = min(lo, (v['l'] as num).toDouble());
      hi = max(hi, (v['h'] as num).toDouble());
    }
    if (g.visao.niveis) {
      lo = min(lo, g.suporte);
      hi = max(hi, g.resistencia);
    }
    final folga = (hi - lo) * 0.08;
    this.lo = lo - folga;
    this.hi = hi + folga;
  }

  final GraficoEscola g;
  final Size s;
  late final double lo, hi;

  double get baseGrafico => g.visao.volume ? s.height * 0.74 : s.height - 8;
  double get topoVolume => s.height * 0.78;
  double get passo => s.width / g.velas.length;
  double x(int i) => (i + 0.5) * passo;
  int indice(double px) => (px / passo).floor();
  double y(double preco) => 8 + (hi - preco) / (hi - lo) * (baseGrafico - 8);

  double yLupa(double preco) {
    const lo = 19.9, hi = 21.15;
    return 24 + (hi - preco) / (hi - lo) * (s.height - 48);
  }

  List<double?> media([int n = 9]) {
    final out = <double?>[];
    for (var i = 0; i < g.velas.length; i++) {
      if (i < n - 1) {
        out.add(null);
        continue;
      }
      var soma = 0.0;
      for (var k = i - n + 1; k <= i; k++) {
        soma += (g.velas[k]['c'] as num).toDouble();
      }
      out.add(soma / n);
    }
    return out;
  }
}

class PintorEscola extends CustomPainter {
  PintorEscola(this.g);
  final GraficoEscola g;

  static const verde = Color(0xFF26D07C), verm = Color(0xFFFF4D6D), ouro = Color(0xFFFFD66B), azul = Color(0xFF5BE0FF);

  void _texto(Canvas c, String t, Offset o, Color cor, {double tam = 12, bool centro = false}) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: cor, fontSize: tam, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Colors.black, blurRadius: 4)])), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, centro ? o - Offset(tp.width / 2, tp.height / 2) : o);
  }

  Paint _brilho(Color cor) => Paint()
    ..color = cor.withValues(alpha: 0.35 + 0.45 * g.pulso)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16)), Paint()..color = const Color(0xFF0B1A47));
    if (g.visao.lupa) return _lupa(c, s);
    final ge = Geometria(g, s);
    final r = g.realce;
    final w = max(2.0, ge.passo * 0.62);
    // grade leve
    for (var k = 1; k < 4; k++) {
      final yy = ge.baseGrafico * k / 4;
      c.drawLine(Offset(0, yy), Offset(s.width, yy), Paint()..color = const Color(0x14FFFFFF));
    }
    if (g.visao.niveis) {
      for (final (preco, cor, nome) in [(g.suporte, verde, 'SUPORTE (chão)'), (g.resistencia, verm, 'RESISTÊNCIA (teto)')]) {
        final yy = ge.y(preco);
        final aceso = (r == TarefaGrafico.suporte && cor == verde) || (r == TarefaGrafico.resistencia && cor == verm);
        if (aceso) c.drawLine(Offset(0, yy), Offset(s.width, yy), _brilho(cor)..strokeWidth = 12);
        c.drawLine(Offset(0, yy), Offset(s.width, yy), Paint()
          ..color = cor
          ..strokeWidth = 2.2);
        _texto(c, nome, Offset(6, yy + (cor == verde ? 4 : -18)), cor, tam: 11);
      }
    }
    for (var i = 0; i < g.velas.length; i++) {
      final v = g.velas[i];
      final o = (v['o'] as num).toDouble(), cl = (v['c'] as num).toDouble(), h = (v['h'] as num).toDouble(), l = (v['l'] as num).toDouble();
      final cor = cl >= o ? verde : verm;
      final xx = ge.x(i);
      final aceso = (r == TarefaGrafico.ultimaVela && i == g.velas.length - 1) ||
          (r == TarefaGrafico.rompimento && i == g.iRompimento) ||
          (r == TarefaGrafico.velaVerde && cl > o && i == g.velas.length - 3) ||
          (r == TarefaGrafico.velaVermelha && cl < o && _ultimaVermelha() == i);
      if (aceso) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(xx - w, ge.y(h) - 6, xx + w, ge.y(l) + 6), const Radius.circular(6)), _brilho(ouro));
      if (g.visao.rompimento && i == g.iRompimento) {
        _texto(c, 'ROMPEU!', Offset(xx, ge.y(h) - 16), ouro, tam: 12, centro: true);
      }
      c.drawLine(Offset(xx, ge.y(h)), Offset(xx, ge.y(l)), Paint()
        ..color = cor
        ..strokeWidth = 1.3);
      final top = ge.y(max(o, cl)), bot = ge.y(min(o, cl));
      c.drawRect(Rect.fromLTRB(xx - w / 2, top, xx + w / 2, max(bot, top + 1.2)), Paint()..color = cor);
      if (g.visao.volume) {
        final vmax = g.velas.map((e) => (e['v'] as num).toDouble()).reduce(max);
        final hv = ((v['v'] as num).toDouble() / vmax) * (s.height - ge.topoVolume - 6);
        c.drawRect(Rect.fromLTRB(xx - w / 2, s.height - 4 - hv, xx + w / 2, s.height - 4), Paint()..color = cor.withValues(alpha: r == TarefaGrafico.volume ? 0.6 + 0.4 * g.pulso : 0.45));
      }
    }
    if (g.visao.volume) _texto(c, 'VOLUME', Offset(6, ge.topoVolume - 14), Colors.white54, tam: 10);
    if (g.visao.media) {
      final mm = ge.media();
      final path = Path();
      var comecou = false;
      for (var i = 0; i < mm.length; i++) {
        final m = mm[i];
        if (m == null) continue;
        final pt = Offset(ge.x(i), ge.y(m));
        comecou ? path.lineTo(pt.dx, pt.dy) : path.moveTo(pt.dx, pt.dy);
        comecou = true;
      }
      if (r == TarefaGrafico.media) c.drawPath(path, _brilho(ouro)..style = PaintingStyle.stroke..strokeWidth = 12);
      c.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = ouro);
      _texto(c, 'MÉDIA MÓVEL', Offset(s.width - 96, ge.y(mm.last!) - 22), ouro, tam: 10);
    }
    // o "agora" (borda direita)
    _texto(c, 'agora ▸', Offset(s.width - 50, 4), Colors.white54, tam: 10);
  }

  int _ultimaVermelha() {
    for (var i = g.velas.length - 1; i >= 0; i--) {
      if ((g.velas[i]['c'] as num) < (g.velas[i]['o'] as num)) return i;
    }
    return -1;
  }

  void _lupa(Canvas c, Size s) {
    final ge = Geometria(g, s);
    const v = GraficoEscola.lupa;
    final x = s.width / 2;
    final yH = ge.yLupa(v['h']!), yL = ge.yLupa(v['l']!), yC = ge.yLupa(v['c']!), yO = ge.yLupa(v['o']!);
    if (g.realce == TarefaGrafico.pavio) c.drawLine(Offset(x, yH), Offset(x, yC), _brilho(ouro)..strokeWidth = 22);
    c.drawLine(Offset(x, yH), Offset(x, yL), Paint()
      ..color = verde
      ..strokeWidth = 4);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x - 34, yC, x + 34, yO), const Radius.circular(4)), Paint()..color = verde);
    void seta(double yy, String t, {bool dir = true, Color cor = Colors.white}) {
      final x0 = dir ? x + 44 : x - 44;
      c.drawLine(Offset(dir ? x + 6 : x - 6, yy), Offset(x0, yy), Paint()
        ..color = cor.withValues(alpha: 0.7)
        ..strokeWidth = 1.2);
      final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: cor, fontSize: 12.5, fontWeight: FontWeight.w800)), textDirection: TextDirection.ltr)..layout(maxWidth: x - 56);
      tp.paint(c, Offset(dir ? x0 + 4 : x0 - 4 - tp.width, yy - tp.height / 2));
    }

    seta(yH, 'Máxima 21,00\n(pavio de cima)', cor: ouro);
    seta(yC, 'Fechamento 20,70', dir: false);
    seta(yO, 'Abertura 20,20', dir: false);
    seta(yL, 'Mínima 20,05\n(pavio de baixo)', cor: azul);
    seta((yC + yO) / 2, 'CORPO');
    _texto(c, 'Vela VERDE: fechou acima da abertura', Offset(x, s.height - 12), verde, tam: 11.5, centro: true);
  }

  @override
  bool shouldRepaint(covariant PintorEscola o) => true;
}
