import 'package:flutter/material.dart';

/// Os elementos que o Mentor pode acender na tela. Para ligar um: `Alvo(id: '...', child: ...)`.
class Alvos {
  static final _chaves = <String, GlobalKey>{};

  /// Retângulo do elemento na tela, só se ele estiver à mostra (aba aberta e tela do topo).
  static Rect? retangulo(String id) {
    final c = _chaves[id]?.currentContext;
    if (c == null || !c.mounted) return null;
    if (!TickerMode.valuesOf(c).enabled) return null;
    if (ModalRoute.of(c)?.isCurrent == false) return null;
    final ro = c.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
    // posição E tamanho já com a escala da tela (no tablet a tela inicial é montada em tamanho de celular e ampliada)
    return MatrixUtils.transformRect(ro.getTransformTo(null), Offset.zero & ro.size);
  }

  /// Junta vários elementos num retângulo só.
  static Rect? juntos(List<String> ids) => ids.map(retangulo).nonNulls.fold<Rect?>(null, (a, r) => a == null ? r : a.expandToInclude(r));

  /// Quem está conduzindo o treino ouve aqui o que a pessoa fez numa tela que não passa pelo mercado de treino (escolheu uma ferramenta, desenhou).
  static void Function(String evento)? ouvinte;
  static void avisar(String evento) => ouvinte?.call(evento);
}

class Alvo extends StatefulWidget {
  const Alvo({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  State<Alvo> createState() => _AlvoState();
}

class _AlvoState extends State<Alvo> {
  final _k = GlobalKey();

  @override
  void initState() {
    super.initState();
    Alvos._chaves[widget.id] = _k;
  }

  @override
  void dispose() {
    if (Alvos._chaves[widget.id] == _k) Alvos._chaves.remove(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(key: _k, child: widget.child);
}
