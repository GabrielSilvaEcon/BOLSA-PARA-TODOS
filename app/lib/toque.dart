import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Faz [child] afundar assim que o dedo encosta, sem esperar o Flutter decidir se é toque ou rolagem (dentro de listas ele demora 100 ms,
/// e num toque rápido o "apertado" nem chegava a aparecer). O afundar sempre vai até o fim antes de voltar, então todo toque é visto.
class Afunda extends StatefulWidget {
  const Afunda({super.key, required this.child, this.ativo = true, this.volta = Curves.easeIn, this.tempoVolta = const Duration(milliseconds: 130), this.aoDescer, this.porCima});
  final Widget child;

  /// Falso = botão desligado ou ocupado: não reage.
  final bool ativo;
  final Curve volta;
  final Duration tempoVolta;
  final VoidCallback? aoDescer;

  /// Desenho extra por cima do botão, conforme ele afunda (0 solto, 1 no fundo).
  final Widget Function(BuildContext, Animation<double>)? porCima;

  @override
  State<Afunda> createState() => _AfundaState();
}

class _AfundaState extends State<Afunda> with SingleTickerProviderStateMixin {
  static const _descida = Duration(milliseconds: 70);

  /// Quem ficou com cada dedo: num botão dentro de um cartão, só o botão afunda (o de dentro recebe o dedo primeiro).
  static final _donos = <int>{};

  late final AnimationController _c = AnimationController(vsync: this, duration: _descida, reverseDuration: widget.tempoVolta)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && _dedo == null) _c.reverse();
    });
  late final CurvedAnimation _p = CurvedAnimation(parent: _c, curve: Curves.easeOut, reverseCurve: widget.volta);
  int? _dedo;
  Offset _onde = Offset.zero;
  double _quanto = .05;

  void _desce(PointerDownEvent e) {
    if (!widget.ativo || _dedo != null || !_donos.add(e.pointer)) return;
    _dedo = e.pointer;
    _onde = e.position;
    _quanto = min(.05, 10 / max(1, context.size?.width ?? 200)); // o botão largo encolhe os mesmos pontos que o pequeno, e não a mesma parcela
    widget.aoDescer?.call();
    _c.forward();
  }

  void _solta(PointerEvent e) {
    if (e.pointer != _dedo) return;
    _donos.remove(_dedo);
    _dedo = null;
    if (_c.isCompleted) _c.reverse();
  }

  @override
  void dispose() {
    _donos.remove(_dedo);
    _p.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _desce,
        onPointerMove: (e) {
          if (e.pointer == _dedo && (e.position - _onde).distance > 18) _solta(e); // virou rolagem
        },
        onPointerUp: _solta,
        onPointerCancel: _solta,
        child: AnimatedBuilder(
          animation: _p,
          builder: (_, filho) => Transform.scale(scale: 1 - _quanto * _p.value, child: filho),
          child: widget.porCima == null ? widget.child : Stack(fit: StackFit.passthrough, children: [widget.child, Positioned.fill(child: IgnorePointer(child: widget.porCima!(context, _p)))]),
        ),
      );
}

/// A área de toque dos botões do jogo: responde na hora e, se a ação demora (servidor), fica ocupada e apagada até terminar.
/// Enquanto está ocupada, tocar de novo no mesmo botão não repete a ação.
class Toque extends StatefulWidget {
  const Toque({super.key, required this.onTap, this.onLongPress, this.behavior, this.ativo = true, this.repete = false, this.volta = Curves.easeIn, this.tempoVolta = const Duration(milliseconds: 130), this.aoDescer, this.porCima, required this.child});
  final VoidCallback? onTap, onLongPress;
  final HitTestBehavior? behavior;

  /// Falso = segura o toque (não deixa cair no que está atrás), mas não afunda.
  final bool ativo;

  /// Verdadeiro = pode ser tocado de novo antes de a ação terminar (tocar e pausar, por exemplo).
  final bool repete;
  final Curve volta;
  final Duration tempoVolta;
  final VoidCallback? aoDescer;
  final Widget Function(BuildContext, Animation<double>)? porCima;
  final Widget child;

  /// Se a ação não terminar nesse tempo, o botão volta a aceitar toque.
  static const limite = Duration(seconds: 10);

  @override
  State<Toque> createState() => _ToqueState();
}

class _ToqueState extends State<Toque> {
  Timer? _espera; // ligado = ação em andamento

  void _tocar() {
    if (_espera != null) return;
    // quase toda ação do jogo é uma função assíncrona: o que ela devolve diz quando terminou
    final Object? r = (widget.onTap! as Function)() as Object?;
    if (r is! Future || widget.repete || !mounted) return;
    final t = Timer(Toque.limite, _livre);
    setState(() => _espera = t);
    r.whenComplete(() {
      if (identical(_espera, t)) _livre();
    });
  }

  void _livre() {
    _espera?.cancel();
    _espera = null;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Afunda(
        ativo: widget.ativo && _espera == null && (widget.onTap != null || widget.onLongPress != null),
        volta: widget.volta,
        tempoVolta: widget.tempoVolta,
        aoDescer: widget.aoDescer,
        porCima: widget.porCima,
        child: GestureDetector(
          behavior: widget.behavior,
          onTap: widget.onTap == null ? null : _tocar,
          onLongPress: widget.onLongPress,
          child: AnimatedOpacity(
            opacity: _espera == null ? 1 : .55,
            duration: Duration(milliseconds: _espera == null ? 120 : 450),
            curve: const Interval(.5, 1), // o que termina logo não chega a apagar
            child: widget.child,
          ),
        ),
      );
}

/// Algum botão recebe este toque?
bool temBotao(HitTestResult r) => r.path.any((e) => e.target is RenderSemanticsGestureHandler && (e.target as RenderSemanticsGestureHandler).onTap != null);

/// Dedo que cai ao lado de um botão pequeno: até 12 pontos de distância, o toque vale para ele. Só quando não há outro botão exatamente ali,
/// e nunca por cima de uma área que se arrasta (gráfico, lista de lado).
class ToquePerto extends SingleChildRenderObjectWidget {
  const ToquePerto({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderToquePerto();
}

class _RenderToquePerto extends RenderProxyBox {
  static final _volta = [
    for (final d in const [6.0, 12.0])
      for (var i = 0; i < 8; i++) Offset.fromDirection(i * pi / 4, d),
  ];

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final aqui = BoxHitTestResult();
    if (child == null || !child!.hitTest(aqui, position: position)) return false;
    var onde = position;
    if (!temBotao(aqui)) {
      final ouvem = [for (final e in aqui.path) if (e.target is RenderPointerListener) e.target];
      for (final o in _volta) {
        final la = BoxHitTestResult();
        if (!size.contains(position + o) || !child!.hitTest(la, position: position + o) || !temBotao(la)) continue;
        final alvos = {for (final e in la.path) e.target};
        if (ouvem.every(alvos.contains)) onde = position + o;
        break;
      }
    }
    child!.hitTest(result, position: onde);
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
