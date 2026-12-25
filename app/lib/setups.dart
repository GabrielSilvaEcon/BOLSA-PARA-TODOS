import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

/// Barra dos setups juntados (anima de `de` até `frag`).
class BarraFragmentos extends StatelessWidget {
  const BarraFragmentos({super.key, required this.frag, required this.custo, this.de, this.cor = const Color(0xFFFFC93C), this.altura = 14});
  final int frag, custo;
  final int? de;
  final Color cor;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final fim = custo <= 0 ? 1.0 : (frag / custo).clamp(0.0, 1.0);
    final ini = custo <= 0 ? fim : ((de ?? frag) / custo).clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: ini, end: fim),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Stack(alignment: Alignment.center, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(altura),
          child: Stack(children: [
            Container(height: altura, color: const Color(0xFF1B2B55)),
            FractionallySizedBox(
              widthFactor: v,
              child: Container(height: altura, decoration: BoxDecoration(gradient: LinearGradient(colors: [cor.withValues(alpha: .75), cor]))),
            ),
          ]),
        ),
        Text('${(v * custo).round().clamp(0, custo)} / $custo', style: TextStyle(fontSize: altura * .72, fontWeight: FontWeight.w900, color: Colors.white, shadows: const [Shadow(blurRadius: 3)])),
      ]),
    );
  }
}
