import 'package:flutter/material.dart' hide Semantics, Text;

import '../efeitos_home.dart' show Efeitos;
import '../idioma/pecas.dart';

/// A boleta que se recolhe: arrastar para baixo deixa só a alça, e o gráfico cresce; arrastar para cima (ou tocar na alça) traz de volta.
class BoletaDobravel extends StatefulWidget {
  const BoletaDobravel({super.key, required this.child, required this.fundo, this.aberta = true, this.presa = false, this.aoMudar});
  final Widget child;
  final BoxDecoration fundo;

  /// [presa] = não se recolhe (a aula aponta para os botões dela).
  final bool aberta, presa;
  final void Function(bool aberta)? aoMudar;

  @override
  State<BoletaDobravel> createState() => _BoletaDobravelState();
}

class _BoletaDobravelState extends State<BoletaDobravel> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: widget.aberta || widget.presa ? 1 : 0);
  final _miolo = GlobalKey();

  double get _altura => _miolo.currentContext?.size?.height ?? 170;

  @override
  void didUpdateWidget(BoletaDobravel o) {
    super.didUpdateWidget(o);
    if (widget.presa && _c.value < 1 && !_c.isAnimating) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _vai(bool abre) {
    if (!abre) FocusManager.instance.primaryFocus?.unfocus();
    if (Efeitos.ligados(context)) {
      _c.animateTo(abre ? 1 : 0, curve: Curves.easeOutCubic);
    } else {
      _c.value = abre ? 1 : 0;
    }
    widget.aoMudar?.call(abre);
  }

  void _solta(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    _vai(v.abs() > 250 ? v < 0 : _c.value > .5);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: widget.presa ? null : (d) => _c.value -= (d.primaryDelta ?? 0) / _altura,
        onVerticalDragEnd: widget.presa ? null : _solta,
        child: DecoratedBox(
          decoration: widget.fundo,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, miolo) => Column(mainAxisSize: MainAxisSize.min, children: [
              if (!widget.presa)
                Semantics(
                  button: true,
                  label: _c.value > .5 ? 'Recolher a boleta' : 'Mostrar a boleta',
                  child: GestureDetector(
                    key: const Key('boleta_alca'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _vai(_c.value <= .5),
                    child: SizedBox(
                      height: 14 + 26 * (1 - _c.value),
                      width: double.infinity,
                      child: Stack(alignment: Alignment.center, children: [
                        Positioned(top: 6, child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(2)))),
                        if (_c.value < .5)
                          Positioned(
                            top: 13,
                            child: Opacity(
                              opacity: 1 - _c.value * 2,
                              child: const Text('Puxe para operar', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 13)),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
              ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: _c.value,
                  child: ExcludeFocus(excluding: _c.value < .5, child: IgnorePointer(ignoring: _c.value < .5, child: miolo)),
                ),
              ),
            ]),
            child: KeyedSubtree(key: _miolo, child: widget.child),
          ),
        ),
      );
}
