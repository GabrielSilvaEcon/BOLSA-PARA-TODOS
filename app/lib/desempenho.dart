import 'package:flutter/material.dart';

const _lila = Color(0xFFB5C8E6);

String _ts(num v) {
  final c = (v.abs() * 100).round();
  final i = (c ~/ 100).toString();
  final b = StringBuffer();
  for (var k = 0; k < i.length; k++) {
    if (k > 0 && (i.length - k) % 3 == 0) b.write('.');
    b.write(i[k]);
  }
  return '${v < 0 ? '- ' : '+ '}T\$ $b,${(c % 100).toString().padLeft(2, '0')}';
}

String _pct(num v) => '${v >= 0 ? '+' : '-'}${v.abs().toStringAsFixed(2).replaceAll('.', ',')}%';

/// Card "Seu desempenho no Trade": lucro total, retorno médio, melhor e pior partida e Top 5 (só partidas online).
Widget cardDesempenhoTrade(Map d, {String titulo = 'Desempenho no Trade'}) {
  const verde = Color(0xFF3DDC84), vermelho = Color(0xFFFF5C7A);
  Color cor(Object? v) => v is num ? (v >= 0 ? verde : vermelho) : Colors.white;
  Widget col(IconData ic, Color ci, String rot, String val, Color cv, String? sub) => Expanded(
        child: Column(children: [
          Icon(ic, size: 26, color: ci),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(rot, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white))),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, child: Text(val, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: cv))),
          if (sub != null && sub.isNotEmpty) FittedBox(fit: BoxFit.scaleDown, child: Text(sub, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: cv == Colors.white ? _lila : cv))),
        ]),
      );
  Widget div() => Container(width: 1, height: 64, margin: const EdgeInsets.symmetric(horizontal: 3), color: const Color(0x446CA3FF));
  final lucro = d['lucro'], rt = d['ret_total'], rm = d['ret_medio'];
  final mel = d['melhor'] as Map?, pio = d['pior'] as Map?, t5 = d['top5'] as Map?;
  return Container(
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF2E6BE0), width: 1.6),
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0132A5A), Color(0xF00A1838)]),
    ),
    child: Column(children: [
      Row(children: [
        const Text('👑', style: TextStyle(fontSize: 18)),
        const SizedBox(width: 8),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(titulo, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      if (d['partidas'] == null || d['partidas'] == 0)
        const Text('Jogue partidas online do Trade Battle para ver seu lucro, retorno e melhores trades aqui.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: _lila))
      else
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          col(Icons.bar_chart_rounded, verde, 'Lucro Total', lucro is num ? _ts(lucro) : '—', cor(lucro), rt is num ? '(${_pct(rt)})' : null),
          div(),
          col(Icons.autorenew_rounded, const Color(0xFF6CC8FF), 'Retorno Médio', rm is num ? _pct(rm) : '—', cor(rm), null),
          div(),
          col(Icons.workspace_premium_rounded, const Color(0xFFFFC83A), 'Melhor Trade', mel == null ? '—' : _pct(mel['ret'] as num), cor(mel?['ret']), '${mel?['ativo'] ?? ''}'),
          div(),
          col(Icons.arrow_circle_down_rounded, vermelho, 'Pior Trade', pio == null ? '—' : _pct(pio['ret'] as num), cor(pio?['ret']), '${pio?['ativo'] ?? ''}'),
          div(),
          col(Icons.star_rounded, const Color(0xFFFFD84A), 'Top 5', t5 == null ? '—' : '${t5['vitorias']} / ${t5['partidas']}', const Color(0xFF6CC8FF), 'vitórias'),
        ]),
    ]),
  );
}

