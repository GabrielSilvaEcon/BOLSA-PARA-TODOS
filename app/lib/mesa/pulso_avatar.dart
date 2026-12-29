import 'package:flutter/material.dart';

import '../efeitos_home.dart' show Efeitos;

/// O avatar no topo da batalha pisca com o resultado da posição aberta: avermelhado no prejuízo, esverdeado no lucro.
/// Sem posição (nulo) ou no zero a zero, fica como está. Com os efeitos reduzidos, a cor fica parada.
class PulsoAvatar extends StatefulWidget {
  const PulsoAvatar({super.key, required this.resultado, required this.child});
  final double? resultado;
  final Widget child;

  static const lucro = Color(0xFF26D07C), prejuizo = Color(0xFFFF2D4E);

  /// A cor do pisca para este resultado; nula quando não pisca.
  static Color? corDe(double? r) => r == null || r == 0 ? null : (r > 0 ? lucro : prejuizo);

  @override
  State<PulsoAvatar> createState() => _PulsoAvatarState();
}

class _PulsoAvatarState extends State<PulsoAvatar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650), value: .5);

  void _acerta() {
    final liga = PulsoAvatar.corDe(widget.resultado) != null && Efeitos.ligados(context);
    if (liga && !_c.isAnimating) _c.repeat(reverse: true);
    if (!liga && _c.isAnimating) _c.value = .5; // também para a animação
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _acerta();
  }

  @override
  void didUpdateWidget(PulsoAvatar o) {
    super.didUpdateWidget(o);
    _acerta();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cor = PulsoAvatar.corDe(widget.resultado);
    return Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
      widget.child,
      if (cor != null)
        IgnorePointer(
          child: AnimatedBuilder(
            key: const Key('pulso_avatar'),
            animation: _c,
            builder: (_, __) {
              final t = Curves.easeInOut.transform(_c.value);
              return DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cor.withValues(alpha: .06 + .32 * t),
                  border: Border.all(color: cor.withValues(alpha: .35 + .65 * t), width: 1.5),
                ),
              );
            },
          ),
        ),
    ]);
  }
}
