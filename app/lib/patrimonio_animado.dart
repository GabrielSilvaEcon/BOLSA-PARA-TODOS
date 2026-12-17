import 'package:flutter/material.dart';

import 'resultado_partida.dart';
import 'recordes.dart';
import 'som.dart';

/// Cartão do patrimônio da Home com "dopamina": quando o valor SOBE (fim de partida, ponte, dividendos), o número conta até o novo valor,
/// o cartão pulsa, toca o som de moedas e sobe um "+T$ X" verde. Quando desce, só troca o número (sem festa). Primeira leitura: sem animação.
class PatrimonioAnimado extends StatefulWidget {
  const PatrimonioAnimado({super.key, required this.trade, this.carteira, this.som = true});
  final num trade;
  final num? carteira;
  final bool som;

  @override
  State<PatrimonioAnimado> createState() => _PatrimonioAnimadoState();
}

class _PatrimonioAnimadoState extends State<PatrimonioAnimado> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late double _de = _total(), _para = _de;
  double _ganho = 0;

  double _total() => (widget.trade + (widget.carteira ?? 0)).toDouble();

  @override
  void initState() {
    super.initState();
    if (_para > 0) Recordes.bater(Recordes.patrimonio, _para, primeiraConta: false); // primeira vez: só guarda, sem festa
  }

  /// Patrimônio acima do maior já visto: faixa "Novo recorde!" depois da contagem do número.
  void _verRecorde(double v) {
    Recordes.bater(Recordes.patrimonio, v, primeiraConta: false).then((bateu) {
      if (!bateu || !widget.som) return;
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) mostrarRecorde(context, 'Maior patrimônio', ResultadoPartida.moeda(v, sinal: false));
      });
    });
  }

  @override
  void didUpdateWidget(PatrimonioAnimado old) {
    super.didUpdateWidget(old);
    final novo = _total();
    if (novo == _para) return;
    final atual = _de + (_para - _de) * Curves.easeOutCubic.transform(_c.value);
    if (novo > _para + 0.004) {
      _ganho = novo - _para;
      _de = atual;
      _para = novo;
      if (widget.som) Som.tocar('moeda');
      _c.forward(from: 0);
      _verRecorde(novo);
    } else {
      _de = _para = novo;
      _ganho = 0;
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String m(num v) => ResultadoPartida.moeda(v, sinal: false);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.isAnimating || _c.value < 1 ? _c.value : 1.0;
        final festa = _ganho > 0 && _c.isAnimating;
        final valor = _de + (_para - _de) * Curves.easeOutCubic.transform(t);
        final pulso = festa ? 1 + 0.12 * Curves.easeOut.transform((1 - (t * 2 - 1).abs()).clamp(0, 1)) : 1.0;
        final corTotal = festa ? Color.lerp(const Color(0xFF7CFF8A), const Color(0xFFFFE680), t)! : const Color(0xFFFFE680);
        final principal = widget.carteira == null
            ? Text('Saldo Trade ${m(valor)}  ⊕', style: TextStyle(color: festa ? corTotal : Colors.white, fontSize: 12, fontWeight: FontWeight.w800))
            : Text('Patrimônio ${m(valor)}  ⊕', style: TextStyle(color: corTotal, fontSize: 13, fontWeight: FontWeight.w900));
        return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Transform.scale(
            scale: pulso,
            child: widget.carteira == null
                ? principal
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    principal,
                    Text('Trade ${m(widget.trade)} · Carteira ${m(widget.carteira!)}',
                        style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
                  ]),
          ),
          if (festa)
            Positioned(
              top: -14 - 18 * t,
              child: Opacity(
                opacity: (1 - t).clamp(0, 1),
                child: Text('+${m(_ganho)}', style: const TextStyle(color: Color(0xFF7CFF8A), fontSize: 13, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 4)])),
              ),
            ),
        ]);
      },
    );
  }
}
