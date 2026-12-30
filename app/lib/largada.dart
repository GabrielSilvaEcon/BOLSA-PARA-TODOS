import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import 'avisos_batalha.dart' show LetraDeOuro;
import 'idioma/pecas.dart';

/// A largada da partida: a mesa já aparece por baixo e a contagem diz quanto falta para o gráfico andar. Quem manda no tempo é o servidor ([seg]);
/// entre uma consulta e outra o número desce sozinho. Enquanto conta, nenhum toque passa para a mesa.
class LargadaPartida extends StatefulWidget {
  const LargadaPartida({super.key, required this.seg});

  /// Segundos que faltam, na última resposta do servidor.
  final int seg;

  @override
  State<LargadaPartida> createState() => _LargadaPartidaState();
}

class _LargadaPartidaState extends State<LargadaPartida> {
  late DateTime _fim = DateTime.now().add(Duration(seconds: widget.seg));
  late final Timer _t = Timer.periodic(const Duration(milliseconds: 200), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _t.isActive; // liga o relógio
  }

  @override
  void didUpdateWidget(LargadaPartida a) {
    super.didUpdateWidget(a);
    final novo = DateTime.now().add(Duration(seconds: widget.seg));
    if (novo.isBefore(_fim)) _fim = novo; // o número nunca volta para cima
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final falta = (_fim.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    return AbsorbPointer(
      key: const Key('largada'),
      child: ColoredBox(
        color: const Color(0x8C061433),
        child: LayoutBuilder(builder: (_, z) {
          final l = z.maxWidth.clamp(0.0, 520.0);
          return Center(
            child: MediaQuery.withNoTextScaling(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                LetraDeOuro(tr(falta > 0 ? 'COMEÇA EM' : 'VALENDO!'), tam: l * .11),
                if (falta > 0)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(falta),
                    tween: Tween(begin: 1.35, end: 1),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOut,
                    builder: (_, v, f) => Transform.scale(scale: v, child: f),
                    child: LetraDeOuro('$falta', key: const Key('largada_numero'), tam: l * .36),
                  ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}
