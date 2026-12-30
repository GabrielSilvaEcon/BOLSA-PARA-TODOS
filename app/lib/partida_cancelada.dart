import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'cena_arte.dart';
import 'efeitos_home.dart' show Efeitos;
import 'pecas_ouro.dart' show barlow;
import 'resultado_paineis.dart' show PainelResultado;

/// A partida não começou: foi cancelada antes de valer ou, com [motivo], o servidor recusou abrir. Medidas em pontos da tela aprovada (1189 x 2576).
class PartidaCancelada extends StatefulWidget {
  const PartidaCancelada({super.key, this.motivo, required this.rotulo, required this.aoSeguir, required this.aoVoltar});
  final String? motivo;

  /// O botão verde.
  final String rotulo;
  final VoidCallback aoSeguir, aoVoltar;

  @override
  State<PartidaCancelada> createState() => _PartidaCanceladaState();
}

class _PartidaCanceladaState extends State<PartidaCancelada> with SingleTickerProviderStateMixin {
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Efeitos.ligados(context)) {
      if (!_vivo.isAnimating) _vivo.repeat();
    } else {
      _vivo.stop();
    }
  }

  @override
  void dispose() {
    _vivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sombra = [Shadow(color: const Color(0xCC000000), blurRadius: 8, offset: const Offset(0, 3))];
    Widget botao(double u, String arte, Rect r, String t, double tam, VoidCallback toque, Key chave) => Positioned(
          left: r.left * u,
          top: r.top * u,
          width: r.width * u,
          height: r.height * u,
          child: Pressionavel(
            key: chave,
            aoTocar: toque,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(child: Image.asset('assets/cancelada/$arte.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              Padding(padding: EdgeInsets.symmetric(horizontal: 40 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: barlow(tam * u, forte: true).copyWith(shadows: sombra)))),
            ]),
          ),
        );
    return Material(
      color: const Color(0xFF102055),
      child: MediaQuery.withNoTextScaling(
        child: CenaArte(
          foco: 1300,
          // as luzes seguem a arte, que em tablet é maior que a cena
          fundo: LayoutBuilder(builder: (_, c) => Stack(fit: StackFit.expand, children: [
            Image.asset('assets/cancelada/fundo.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
            IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Luzes(_vivo, c.maxWidth / 1189)))),
          ])),
          filhos: (u) => [
            Positioned(
              left: 100 * u,
              right: 100 * u,
              top: 1553 * u,
              height: 256 * u,
              child: Semantics(
                header: true,
                label: widget.motivo == null ? 'Partida cancelada' : 'Não deu para começar',
                child: ExcludeSemantics(child: Center(child: LetraRelevo(widget.motivo == null ? 'PARTIDA\nCANCELADA' : 'NÃO DEU\nPARA COMEÇAR', tam: 121, u: u, cores: letraPrata, altura: 1.035))),
              ),
            ),
            Positioned(
              left: 110 * u,
              right: 110 * u,
              top: 1815 * u,
              height: 96 * u,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 969 * u),
                  child: Text(widget.motivo ?? 'A partida não chegou a começar', key: const Key('pc_motivo'), textAlign: TextAlign.center, style: barlow(54.5 * u, cor: const Color(0xFFEAC678)).copyWith(height: 1.12, shadows: sombra)),
                ),
              ),
            ),
            Positioned(
              left: 129 * u,
              top: 1950 * u,
              width: 931 * u,
              child: PainelResultado(
                u: u,
                alt: 186,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(66 * u, 12 * u, 40 * u, 12 * u),
                  child: Row(children: [
                    DecoratedBox(
                      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x66F0B637), blurRadius: 36 * u, spreadRadius: -8 * u)]),
                      child: Image.asset('assets/liga/taca.webp', width: 114 * u, filterQuality: FilterQuality.medium),
                    ),
                    SizedBox(width: 42 * u),
                    Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Fique tranquilo: seus troféus\ncontinuam iguais', style: barlow(48 * u, cor: const Color(0xFFF1F4F9)).copyWith(height: 1.18)))),
                  ]),
                ),
              ),
            ),
            botao(u, 'verde', const Rect.fromLTWH(122, 2186, 945, 170), widget.rotulo, 64, widget.aoSeguir, const Key('pc_seguir')),
            botao(u, 'noite', const Rect.fromLTWH(364, 2392, 460, 123), 'Voltar ao início', 51, widget.aoVoltar, const Key('pc_voltar')),
          ],
        ),
      ),
    );
  }
}

/// O que se mexe na arena vazia: o refletor azul respira, o do lado vermelho tenta acender e apaga, e o X pulsa.
class _Luzes extends CustomPainter {
  _Luzes(this.vivo, this.u) : super(repaint: vivo);
  final Animation<double> vivo;
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final s = vivo.value * 60;
    if (s == 0) return; // parado: vale a arte como ela é
    void facho(Offset o, Offset a, Offset b, Color cor, double forca) {
      if (forca <= 0) return;
      final p = Path()..addPolygon([o * u, a * u, b * u], true);
      c.drawPath(p, Paint()
        ..blendMode = BlendMode.plus
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u)
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: forca), cor.withValues(alpha: 0)]).createShader(p.getBounds()));
      c.drawCircle(o * u, 30 * u, Paint()
        ..blendMode = BlendMode.plus
        ..color = cor.withValues(alpha: min(1, forca * 2.2))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * u));
    }

    facho(const Offset(131, 500), const Offset(100, 1160), const Offset(470, 1160), const Color(0xFF4FB4F0), .10 + .10 * sin(s * 2 * pi * 13 / 60));
    // a cada 5 s pisca duas vezes e morre
    final f = s % 5, pisca = f < .09 || (f > .2 && f < .42) ? .30 * (f < .2 ? 1 : 1 - (f - .2) / .22) : 0.0;
    facho(const Offset(1057, 500), const Offset(725, 1160), const Offset(1090, 1160), const Color(0xFFFF6A6A), pisca);
    final o = const Offset(595, 681) * u, bate = .5 + .5 * sin(s * 2 * pi * 40 / 60), r = 240 * u;
    c.drawCircle(o, r, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [const Color(0xFFFF3030).withValues(alpha: .06 * bate), const Color(0xFFFF3030).withValues(alpha: .20 * bate), const Color(0x00FF3030)], stops: const [0, .62, 1]).createShader(Rect.fromCircle(center: o, radius: r)));
    for (final (i, (x, y, t)) in const [(743.0, 548.0, 24.0), (771.0, 596.0, 12.0), (416.0, 757.0, 15.0), (410.0, 590.0, 12.0), (776.0, 785.0, 14.0)].indexed) {
      final k = max(0.0, sin(s * 2 * pi * (18 + 5 * i) / 60 + i * 1.9));
      if (k > 0) pintaEstrela(c, Offset(x, y) * u, t * u * (.6 + .7 * k), const Color(0xFFFFB3A6).withValues(alpha: k));
    }
  }

  @override
  bool shouldRepaint(_Luzes o) => o.u != u;
}
