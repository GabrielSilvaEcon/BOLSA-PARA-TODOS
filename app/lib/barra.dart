import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'ds.dart' show dsAlturaBase;
import 'pecas_ouro.dart' show barlow;
import 'treino/alvos.dart';
import 'recursos.dart';
import 'toque.dart';

/// Menu de baixo do app: Loja, Aprender, o botão do meio, Carteira e Ranking (medidas da arte da tela inicial, com 1125 de largura).
/// Na tela inicial o meio é o BATALHAR, que sobe para fora da barra; nas outras seções é a volta para o Início.
class BarraPrincipal extends StatefulWidget {
  const BarraPrincipal({super.key, required this.aba, required this.naHome, required this.aoTocar, required this.aoBatalhar});

  /// 0 Início, 2 Aprender, 3 Ranking, 4 Loja, 6 Carteira.
  final int aba;
  final bool naHome;
  final void Function(int) aoTocar;
  final VoidCallback aoBatalhar;

  /// Quanto o BATALHAR passa para cima da barra.
  static const sobe = 74.0;

  @override
  State<BarraPrincipal> createState() => _BarraPrincipalState();
}

const _nomes = {4: 'Loja', 2: 'Aprender', 6: carteiraLigada ? 'Carteira' : 'Clã', 3: 'Ranking'};
const _artes = {4: 'loja', 2: 'aprender', 6: carteiraLigada ? 'carteira' : 'cla', 3: 'ranking'};

class _BarraPrincipalState extends State<BarraPrincipal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  /// A luz do BATALHAR só anda quando ele está na tela: nas outras seções o relógio dela gastava bateria sem desenhar nada.
  void _luz() => widget.naHome ? (_c.isAnimating ? null : _c.repeat()) : _c.stop();

  @override
  void initState() {
    super.initState();
    _luz();
  }

  @override
  void didUpdateWidget(BarraPrincipal o) {
    super.didUpdateWidget(o);
    if (o.naHome != widget.naHome) _luz();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, cs) {
        final w = cs.maxWidth, base = dsAlturaBase(w), v = base / 182, sistema = MediaQuery.paddingOf(context).bottom;
        final sobe = widget.naHome ? BarraPrincipal.sobe * v : 0.0, meio = w / 2;
        double x(double de) => meio + (de - 562.5) * v;
        return MediaQuery.withNoTextScaling(
          child: SizedBox(
            height: sobe + base + sistema,
            child: Stack(children: [
              Positioned(left: 0, right: 0, top: sobe, bottom: 0, child: CustomPaint(painter: _Fundo(v, base, widget.naHome))),
              for (final (i, cx) in const [(4, 111.0), (2, 314.0), (6, 812.0), (3, 1012.0)]) Positioned(left: x(cx) - 100 * v, width: 200 * v, top: sobe, height: base, child: _botao(i, v)),
              if (widget.naHome)
                Positioned(left: meio - 116 * v, width: 232 * v, top: 0, height: 232 * v, child: Alvo(id: 'home_trade', child: RepaintBoundary(child: _batalhar(v))))
              else
                Positioned(left: meio - 100 * v, width: 200 * v, top: 0, height: base, child: _inicio(v)),
            ]),
          ),
        );
      });

  Widget _botao(int i, double v) {
    final ativo = i == widget.aba;
    return Alvo(
      id: 'nav_$i',
      child: Semantics(
        button: true,
        selected: ativo,
        label: _nomes[i],
        excludeSemantics: true,
        child: Toque(
          key: Key('nav_$i'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.aoTocar(i),
          child: CustomPaint(
            painter: ativo ? _Aceso(v) : null,
            child: Stack(alignment: Alignment.topCenter, children: [
              Positioned(top: 44 * v, height: 68 * v, width: 90 * v, child: Image.asset('assets/inicio/${_artes[i]}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
              Positioned(top: 116 * v, child: Text(_nomes[i]!, maxLines: 1, style: barlow(31 * v, forte: true, cor: ativo ? const Color(0xFFFFF0C8) : const Color(0xFFFFDB8A)))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _inicio(double v) => Semantics(
        button: true,
        label: 'Início',
        excludeSemantics: true,
        child: Toque(
          key: const Key('nav_0'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.aoTocar(0),
          child: Center(
            child: CustomPaint(
              painter: _Moeda(v),
              child: SizedBox(
                width: 158 * v,
                height: 158 * v,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Image.asset('assets/inicio/nav_inicio.webp', height: 58 * v, filterQuality: FilterQuality.medium),
                  Text('Início', style: barlow(28 * v, forte: true, cor: const Color(0xFFFFF0C8))),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _batalhar(double v) => Semantics(
        button: true,
        label: 'Batalhar',
        excludeSemantics: true,
        child: Pressionavel(
          key: const Key('home_batalhar'),
          aoTocar: widget.aoBatalhar,
          child: CustomPaint(
            painter: _BotaoVerde(v, _c),
            child: Stack(alignment: Alignment.topCenter, children: [
              Positioned(top: 48 * v, height: 62 * v, child: Image.asset('assets/inicio/grafico.webp', filterQuality: FilterQuality.medium)),
              Positioned(top: 112 * v, child: Text('BATALHAR', style: barlow(32.5 * v, forte: true, cor: Colors.white).copyWith(shadows: [Shadow(color: const Color(0xB3083A1C), blurRadius: 5 * v, offset: Offset(0, 2 * v))]))),
              Positioned(top: 149 * v, child: Text('2 minutos', style: barlow(24.5 * v, cor: const Color(0xFFE2FFE4)))),
            ]),
          ),
        ),
      );
}

const _ouro = Color(0xFFD69F46), _petroleo = Color(0xFF366497);

/// A barra: um fio dourado em cima, outro azul-petróleo logo abaixo, e os dois descem em volta do BATALHAR.
class _Fundo extends CustomPainter {
  const _Fundo(this.v, this.base, this.curva);
  final double v, base;
  final bool curva;

  @override
  void paint(Canvas c, Size s) {
    final m = s.width / 2, lado = max(m, 562.5 * v);
    Path fio(double d, double raio) {
      final p = Path()..moveTo(m - lado, (23 + d) * v);
      if (!curva) return p..lineTo(m + lado, (23 + d) * v);
      final cy = 42 * v, r = raio * v;
      p
        ..lineTo(m - 186 * v, d * v)
        ..cubicTo(m - 128 * v, (d - 2) * v, m - 136 * v, cy, m - r, cy)
        ..arcToPoint(Offset(m + r, cy), radius: Radius.circular(r), clockwise: false)
        ..cubicTo(m + 136 * v, cy, m + 128 * v, (d - 2) * v, m + 186 * v, d * v)
        ..lineTo(m + lado, (23 + d) * v);
      return p;
    }

    Path cheio(Path f) => Path.from(f)
      ..lineTo(m + lado, s.height)
      ..lineTo(m - lado, s.height)
      ..close();
    final de = curva ? 3.0 : -20.0;
    c.drawPath(cheio(fio(de, 112)), Paint()..color = curva ? const Color(0xFF082356) : const Color(0xFF152D60));
    c.drawPath(cheio(fio(de + 16, 124)), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: curva ? const [Color(0xFF103F7C), Color(0xFF0B2A62)] : const [Color(0xFF24467D), Color(0xFF1C3A70)]).createShader(Offset.zero & s));
    final t = Paint()..style = PaintingStyle.stroke;
    c.drawPath(fio(de + 16, 124), t
      ..strokeWidth = 2.6 * v
      ..color = _petroleo);
    c.drawPath(fio(de, 112), t
      ..strokeWidth = 4 * v
      ..color = _ouro);
  }

  @override
  bool shouldRepaint(_Fundo o) => o.v != v || o.base != base || o.curva != curva;
}

/// A seção aberta: um clarão dourado por trás e um traço de luz embaixo.
class _Aceso extends CustomPainter {
  const _Aceso(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final m = Offset(s.width / 2, 92 * v);
    c.drawCircle(m, 92 * v, Paint()..shader = const RadialGradient(colors: [Color(0x52F1B846), Color(0x00F1B846)]).createShader(Rect.fromCircle(center: m, radius: 92 * v)));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, s.height - 12 * v), width: 84 * v, height: 6 * v), Radius.circular(3 * v)), Paint()..color = const Color(0xFFF6C456));
  }

  @override
  bool shouldRepaint(_Aceso o) => o.v != v;
}

class _Moeda extends CustomPainter {
  const _Moeda(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, m = a.center, r = s.width / 2;
    c.drawCircle(m, r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3D074), Color(0xFFC78C32)]).createShader(a));
    c.drawCircle(m, r - 5 * v, Paint()..color = const Color(0xFF152D60));
    c.drawCircle(m, r - 9 * v, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E5694), Color(0xFF224476)]).createShader(a));
  }

  @override
  bool shouldRepaint(_Moeda o) => o.v != v;
}

/// O BATALHAR: anel de ouro, vidro verde com brilho em cima e uma luz verde que respira em volta.
class _BotaoVerde extends CustomPainter {
  _BotaoVerde(this.v, this.t) : super(repaint: t);
  final double v;
  final Animation<double> t;
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), k = .5 + .5 * sin(t.value * 2 * pi);
    Rect em(double r) => Rect.fromCircle(center: m, radius: r * v);
    c.drawCircle(m, 104 * v, Paint()
      ..color = const Color(0xFF39F07A).withValues(alpha: .22 + .26 * k)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, (16 + 12 * k) * v));
    c.drawCircle(m, 107 * v, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE07A), Color(0xFFFFAE1F)]).createShader(em(107)));
    c.drawCircle(m, 101.5 * v, Paint()..color = const Color(0xFF0C2A1E));
    c.drawCircle(m, 96 * v, Paint()..shader = const RadialGradient(center: Alignment(0, .15), colors: [Color(0xFF17A64C), Color(0xFF15B352), Color(0xFF3FE07C)], stops: [0, .62, 1]).createShader(em(96)));
    c.drawCircle(m, 94 * v, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * v
      ..color = Color.lerp(const Color(0xFF45E27A), const Color(0xFF8BFFAE), k)!);
    // reflexo do vidro no alto, à esquerda
    c.drawArc(em(80), pi * 1.12, pi * .34, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 9 * v
      ..color = const Color(0x59D8FFE2));
  }

  @override
  bool shouldRepaint(_BotaoVerde o) => o.v != v;
}
