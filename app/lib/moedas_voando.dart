import 'dart:math';

import 'package:flutter/material.dart';

/// Moedas de TC ou notas de T\$ que saem do meio da tela e voam, uma atrás da outra, até o widget de [alvo] (ex.: o saldo T$ do topo).
/// Só visual: o valor certo já veio do servidor. Não faz nada sem Overlay ou se o alvo ainda não tem tamanho.
/// [para]: ponto de chegada na tela (em vez do centro do widget de [alvo]); [de]: ponto de partida (padrão: meio da tela).
void moedasVoando(BuildContext alvo, {int n = 8, Duration duracao = const Duration(milliseconds: 1100), Offset? para, Offset? de, bool tc = false}) {
  final caixa = alvo.findRenderObject();
  final overlay = Overlay.maybeOf(alvo, rootOverlay: true);
  if (para == null && (caixa is! RenderBox || !caixa.hasSize || !caixa.attached)) return;
  if (overlay == null) return;
  final fim = para ?? (caixa as RenderBox).localToGlobal(caixa.size.center(Offset.zero));
  final tela = MediaQuery.maybeSizeOf(alvo) ?? const Size(400, 800);
  final ini = de ?? Offset(tela.width / 2, tela.height * 0.55);
  late OverlayEntry e;
  e = OverlayEntry(builder: (_) => _Voo(ini: ini, fim: fim, n: n, duracao: duracao, tc: tc, acabou: () => e.remove()));
  overlay.insert(e);
}

class _Voo extends StatefulWidget {
  const _Voo({required this.ini, required this.fim, required this.n, required this.duracao, required this.acabou, required this.tc});
  final Offset ini, fim;
  final int n;
  final Duration duracao;
  final VoidCallback acabou;
  final bool tc;

  @override
  State<_Voo> createState() => _VooState();
}

class _VooState extends State<_Voo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duracao)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.acabou();
    })
    ..forward();
  final _r = Random(7);
  late final _desvio = [for (var i = 0; i < widget.n; i++) Offset((_r.nextDouble() - 0.5) * 140, (_r.nextDouble() - 0.5) * 80)];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Stack(key: const Key('moedas_voando'), children: [
          for (var i = 0; i < widget.n; i++)
            Builder(builder: (_) {
              // cada moeda começa um pouco depois da anterior: primeiro se espalha, depois voa em curva até o alvo
              final atraso = i / widget.n * 0.4;
              final t = ((_c.value - atraso) / 0.6).clamp(0.0, 1.0);
              if (t <= 0 || t >= 1) return const SizedBox.shrink();
              final espalha = widget.ini + _desvio[i] * Curves.easeOut.transform((t / 0.25).clamp(0.0, 1.0));
              final v = Curves.easeInCubic.transform(((t - 0.2) / 0.8).clamp(0.0, 1.0));
              final meio = Offset.lerp(espalha, widget.fim, 0.5)! + const Offset(-40, -60);
              // curva de Bézier quadrática: espalhada → ponto de controle → alvo
              final p = espalha * ((1 - v) * (1 - v)) + meio * (2 * (1 - v) * v) + widget.fim * (v * v);
              final esc = 1.0 - 0.45 * v;
              return Positioned(left: p.dx - 13 * esc, top: p.dy - 13 * esc, child: Transform.scale(scale: esc, child: Image.asset('assets/moedas/${widget.tc ? 'tc' : 'ts'}.webp', width: 28, height: 28, fit: BoxFit.contain, filterQuality: FilterQuality.medium)));
            }),
        ]),
      ),
    );
  }
}
