import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'resultado_partida.dart' show ResultadoPartida;
import 'som.dart';

/// Resumo da semana do Trade Game (vem do /home → "semana"): T$ da semana contando até o valor, partidas,
/// melhor partida e a comparação com a semana passada. Semana boa = som de moeda e cor verde.
Future<void> abrirResumoSemana(BuildContext context, Map semana) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => ResumoSemana(semana: semana),
    );

class ResumoSemana extends StatefulWidget {
  const ResumoSemana({super.key, required this.semana});
  final Map semana;

  /// Frase da comparação com a semana passada (null quando não há semana passada para comparar).
  static String? comparacao(double total, double? anterior) {
    if (anterior == null) return null;
    final d = total - anterior;
    if (d.abs() < 0.005) return 'Igual à semana passada';
    final v = ResultadoPartida.moeda(d.abs(), sinal: false);
    return d > 0 ? '▲ $v a mais que na semana passada' : '▼ $v a menos que na semana passada';
  }

  static String _pct(num v) => '${v >= 0 ? '+' : '-'}${v.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
  static String _int(num v) => '${v >= 0 ? '+' : '-'}${v.abs().round()}';

  /// As linhas extras do resumo (as mesmas medidas do Ranking): [ícone, título, valor da semana, "hoje" ou null, cor do valor].
  /// Só entra o que o servidor mandou; sem dado, a linha some.
  static List<(String, String, String, String?, bool?)> extras(Map s) {
    final out = <(String, String, String, String?, bool?)>[];
    String? hoje(num? v, String Function(num) f) => v == null || v == 0 ? null : '${f(v)} hoje';
    final t = s['trofeus'];
    if (t is Map && t['semana'] is num) out.add(('🏆', 'Troféus${t['divisao'] != null ? ' · ${t['divisao']}' : ''}', _int(t['semana'] as num), hoje(t['hoje'] as num?, _int), (t['semana'] as num) >= 0));
    final e = s['estudo'];
    if (e is Map && e['semana'] is num && (e['semana'] as num) > 0) out.add(('📖', 'Estudo', '${(e['semana'] as num).round()} pontos', hoje(e['hoje'] as num?, _int), true));
    final c = s['carteira'];
    if (c is Map && c['semana'] is num) out.add(('💼', 'Carteira', _pct(c['semana'] as num), hoje(c['hoje'] as num?, _pct), (c['semana'] as num) >= 0));
    final tr = s['trade'];
    if (tr is Map && tr['retorno'] is num) {
      out.add(('📈', 'Retorno no Trade', _pct(tr['retorno'] as num), hoje(tr['hoje'] as num?, _pct), (tr['retorno'] as num) >= 0));
      if (tr['bonus'] is num) out.add(('📐', 'Bônus de linhas (média)', _pct(tr['bonus'] as num), null, (tr['bonus'] as num) >= 0));
    }
    return out;
  }

  @override
  State<ResumoSemana> createState() => _ResumoSemanaState();
}

class _ResumoSemanaState extends State<ResumoSemana> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  double get _total => (widget.semana['total'] as num?)?.toDouble() ?? 0;

  @override
  void initState() {
    super.initState();
    if (_total > 0) {
      Som.tocar('moeda');
      HapticFeedback.mediumImpact();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.semana;
    final partidas = (s['partidas'] as num?)?.toInt() ?? 0;
    final melhor = (s['melhor'] as num?)?.toDouble();
    final comp = ResumoSemana.comparacao(_total, (s['anterior'] as num?)?.toDouble());
    final cor = _total > 0 ? const Color(0xFF39E07A) : (_total < 0 ? const Color(0xFFFF5A6E) : Colors.white);
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16306A), Color(0xFF0A1838)]),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: Color(0xFFFFC233), width: 2)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('📅 Sua semana no Trade', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white)),
        const SizedBox(height: 14),
        if (partidas == 0) ...[
          const Text('Nenhuma partida nesta semana ainda.', style: TextStyle(fontSize: 15, color: Colors.white70)),
          const SizedBox(height: 6),
          const Text('Bora começar? Toque em Batalha! ⚔️', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFFFFE680))),
        ] else ...[
          AnimatedBuilder(
            animation: _c,
            builder: (_, __) {
              final v = _total * Curves.easeOutCubic.transform(_c.value);
              return Text(ResultadoPartida.moeda(v, sinal: true), style: TextStyle(fontFamily: 'Baloo2', fontSize: 38, fontWeight: FontWeight.w900, color: cor, shadows: [Shadow(color: cor.withValues(alpha: 0.6), blurRadius: 16)]));
            },
          ),
          const Text('resultado da semana', style: TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 14),
          Row(children: [
            _item('🎮', '$partidas', partidas == 1 ? 'partida' : 'partidas'),
            if (melhor != null) _item('⭐', ResultadoPartida.moeda(melhor, sinal: true), 'melhor partida'),
          ]),
          if (comp != null) ...[
            const SizedBox(height: 12),
            Text(comp, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: comp.startsWith('▲') ? const Color(0xFF39E07A) : (comp.startsWith('▼') ? const Color(0xFFFFB86B) : Colors.white70))),
          ],
        ],
        ..._linhasExtras(),
      ]),
    );
  }

  List<Widget> _linhasExtras() {
    final ex = ResumoSemana.extras(widget.semana);
    if (ex.isEmpty) return const [];
    const verde = Color(0xFF39E07A), verm = Color(0xFFFF5A6E);
    return [
      const SizedBox(height: 14),
      const Divider(color: Color(0x33FFFFFF), height: 1),
      const SizedBox(height: 8),
      for (final (ic, titulo, valor, hj, bom) in ex)
        Padding(
          key: Key('semana_extra_$titulo'),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Text(ic, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            Expanded(child: Text(titulo, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white))),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(valor, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: bom == false ? verm : verde)),
              if (hj != null) Text(hj, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white60)),
            ]),
          ]),
        ),
    ];
  }

  Widget _item(String ic, String v, String t) => Expanded(
        child: Column(children: [
          Text(ic, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22)),
          FittedBox(child: Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white))),
          Text(t, style: const TextStyle(fontSize: 12, color: Colors.white60)),
        ]),
      );
}
