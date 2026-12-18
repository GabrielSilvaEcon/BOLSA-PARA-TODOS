import 'dart:math';

import 'package:flutter/material.dart';

import 'setups.dart' show SetupCarta;
import 'som.dart';

/// Festa de "SUBIU DE NÍVEL!" de uma carta: raios dourados girando atrás, a carta cresce, um clarão,
/// o selo troca do nível antigo para o novo com estrelas voando e, por fim, o bônus novo da carta.
/// Só mostra: quem decide o nível é o servidor.
Future<void> celebrarNivel(BuildContext context, Map carta, int nivel) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Subiu de nível',
    barrierColor: const Color(0xF0030A1C),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, __) => SubiuNivel(carta: carta.cast<String, dynamic>(), nivel: nivel),
  );
}

class SubiuNivel extends StatefulWidget {
  const SubiuNivel({super.key, required this.carta, required this.nivel});
  final Map<String, dynamic> carta;
  final int nivel;

  @override
  State<SubiuNivel> createState() => _SubiuNivelState();
}

class _SubiuNivelState extends State<SubiuNivel> with TickerProviderStateMixin {
  static const _ouro = Color(0xFFFFC93C);
  static const _pop = 0.42;                                          // momento em que o nível troca
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _giro = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  bool _tocouPop = false;

  @override
  void initState() {
    super.initState();
    Som.tocar('ativar');
    _a.addListener(() {
      if (!_tocouPop && _a.value >= _pop) {
        _tocouPop = true;
        Som.tocar('sino');
      }
    });
    _a.forward();
  }

  @override
  void dispose() {
    _a.dispose();
    _giro.dispose();
    super.dispose();
  }

  double _faixa(double t, double ini, double fim, [Curve c = Curves.easeOut]) => c.transform(((t - ini) / (fim - ini)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final larg = min(220.0, MediaQuery.sizeOf(context).width * .55);
    final nv = widget.nivel;
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: Listenable.merge([_a, _giro]),
        builder: (ctx, _) {
          final t = _a.value;
          final entrada = _faixa(t, 0, .3, Curves.easeOutBack);
          final depois = t >= _pop;
          final pop = _faixa(t, _pop, _pop + .18, Curves.elasticOut);
          final flash = t < _pop ? 0.0 : (1 - _faixa(t, _pop, _pop + .12)).clamp(0.0, 1.0);
          final textos = _faixa(t, .55, .8);
          final botao = _faixa(t, .85, 1);
          final carta = {...widget.carta, 'nivel': depois ? nv : max(1, nv - 1)};
          return Stack(alignment: Alignment.center, children: [
            // raios girando atrás da carta
            Positioned.fill(
              child: Opacity(
                opacity: entrada.clamp(0.0, 1.0) * (depois ? 1 : .6),
                child: CustomPaint(painter: _Raios(_giro.value * 2 * pi, _ouro)),
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Opacity(opacity: textos, child: Transform.scale(scale: .6 + .4 * textos, child: Image.asset('assets/efeitos/nivel.webp', height: 90))),
              Opacity(
                opacity: textos,
                child: Transform.translate(
                  offset: Offset(0, 20 * (1 - textos)),
                  child: const Text('SUBIU DE NÍVEL!',
                      key: Key('subiu_titulo'),
                      style: TextStyle(fontFamily: 'Baloo2', fontSize: 34, fontWeight: FontWeight.w800, color: _ouro, shadows: [Shadow(color: Color(0xAAFFC93C), blurRadius: 18)])),
                ),
              ),
              const SizedBox(height: 30),
              Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Transform.scale(
                  scale: (0.6 + .4 * entrada) * (1 + .12 * sin(pi * _faixa(t, _pop, _pop + .25))),
                  child: Container(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: _ouro.withValues(alpha: depois ? .8 : .3), blurRadius: depois ? 40 : 16, spreadRadius: 2)]),
                    child: SetupCarta(key: ValueKey('subiu_carta_${carta['nivel']}'), setup: carta, largura: larg),
                  ),
                ),
                // estrelas voando para fora no momento da troca
                if (depois)
                  for (var i = 0; i < 14; i++)
                    Transform.translate(
                      offset: Offset.fromDirection(i * 2 * pi / 14 + .2, (larg * .35) + larg * .9 * _faixa(t, _pop, _pop + .45)),
                      child: Opacity(
                        opacity: (1 - _faixa(t, _pop + .2, _pop + .5)).clamp(0.0, 1.0),
                        child: Icon(Icons.star_rounded, color: i.isEven ? _ouro : Colors.white, size: i.isEven ? 26 : 16),
                      ),
                    ),
                // selo do nível: troca do antigo para o novo com um pulo
                Positioned(
                  top: -18,
                  child: Transform.scale(
                    scale: depois ? 0.4 + .8 * pop : entrada,
                    child: Container(
                      key: const Key('subiu_selo'),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE07A), Color(0xFFE09A1E)]),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x99FFC93C), blurRadius: 14)],
                      ),
                      child: Text('Nível ${depois ? nv : max(1, nv - 1)}',
                          style: const TextStyle(fontFamily: 'Baloo2', fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF2A1400))),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              Opacity(
                opacity: textos,
                child: Column(children: [
                  Container(
                    key: const Key('subiu_bonus'),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(color: const Color(0x33FFD76A), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFFD76A))),
                    child: Text('+$nv% nos ganhos · −$nv% nas perdas', style: const TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 4),
                  const Text('nas operações que entram pelo sinal desta carta', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
              const SizedBox(height: 16),
              Opacity(
                opacity: botao,
                child: IgnorePointer(
                  ignoring: botao < 1,
                  child: FilledButton(
                    key: const Key('subiu_continuar'),
                    style: FilledButton.styleFrom(backgroundColor: _ouro, foregroundColor: const Color(0xFF2A1400), padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12)),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Continuar', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                ),
              ),
            ]),
            // clarão branco na troca de nível
            if (flash > 0) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Colors.white.withValues(alpha: .7 * flash)))),
          ]);
        },
      ),
    );
  }
}

class _Raios extends CustomPainter {
  _Raios(this.angulo, this.cor);
  final double angulo;
  final Color cor;

  @override
  void paint(Canvas c, Size s) {
    final centro = s.center(Offset.zero);
    final r = s.longestSide;
    final p = Paint()
      ..shader = RadialGradient(colors: [cor.withValues(alpha: .45), cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: centro, radius: r * .6));
    for (var i = 0; i < 12; i++) {
      final a = angulo + i * 2 * pi / 12;
      final path = Path()
        ..moveTo(centro.dx, centro.dy)
        ..lineTo(centro.dx + r * cos(a - .11), centro.dy + r * sin(a - .11))
        ..lineTo(centro.dx + r * cos(a + .11), centro.dy + r * sin(a + .11))
        ..close();
      c.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_Raios old) => old.angulo != angulo;
}
