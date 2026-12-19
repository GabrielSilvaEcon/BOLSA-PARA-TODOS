import 'package:flutter/material.dart';

/// Pop-up compacto (sem rolagem) do fim do X1 rápido. Recebe o `payload_jogador` do servidor (x1_rapido.py).
/// Dois blocos que não se misturam:
///   1. ARENA  → vitória/derrota e troféus da liga;
///   2. SALDO REAL → lucro/prejuízo das operações, sem bônus (é o que conta no Ranking de Traders).
/// Embaixo, a revelação do ativo e da data.
class ResultadoX1 extends StatelessWidget {
  final Map dados;
  final VoidCallback aoFechar;
  const ResultadoX1({super.key, required this.dados, required this.aoFechar});

  static Future<void> mostrar(BuildContext context, Map dados) => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (c) => Dialog(backgroundColor: Colors.transparent, insetPadding: const EdgeInsets.all(16), child: ResultadoX1(dados: dados, aoFechar: () => Navigator.of(c).pop())),
      );

  static String _brl(num v) {
    final s = v.abs().toStringAsFixed(2).replaceAll('.', ',');
    return '${v < 0 ? '−' : '+'}T\$ $s';
  }

  static String _pct(num v) => '${v < 0 ? '−' : '+'}${v.abs().toStringAsFixed(2).replaceAll('.', ',')}%';

  @override
  Widget build(BuildContext context) {
    final arena = (dados['arena'] as Map?) ?? const {};
    final pnl = (dados['pnl'] as Map?) ?? const {};
    final rev = (dados['revelado'] as Map?) ?? const {};
    final res = '${arena['resultado']}';
    final (titulo, corRes) = switch (res) {
      'vitoria' => ('VITÓRIA!', const Color(0xFFFFD24A)),
      'derrota' => ('DERROTA', const Color(0xFFFF6B7A)),
      _ => ('EMPATE', const Color(0xFFB9C6F0)),
    };
    final trof = (arena['trofeus'] as num?) ?? 0;
    final meu = (pnl['meu'] as num?) ?? 0;
    final corPnl = meu >= 0 ? const Color(0xFF32D27A) : const Color(0xFFFF6B7A);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A2E66), Color(0xFF0A1433)]),
          border: Border.all(color: corRes, width: 2),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(titulo, key: const Key('x1_titulo'), style: TextStyle(fontFamily: 'Baloo2', fontSize: 34, height: 1, fontWeight: FontWeight.w900, color: corRes)),
          const SizedBox(height: 12),
          // 1) ARENA
          _bloco(
            key: const Key('x1_arena'),
            rotulo: '🏆 PLACAR DA ARENA',
            dica: 'Vale para a sua liga',
            cor: const Color(0xFFFFD24A),
            child: Text('${trof >= 0 ? '+' : ''}$trof troféus',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: trof >= 0 ? const Color(0xFFFFD24A) : const Color(0xFFFF6B7A))),
          ),
          const SizedBox(height: 10),
          // 2) SALDO REAL
          _bloco(
            key: const Key('x1_pnl'),
            rotulo: '📈 SALDO REAL DAS OPERAÇÕES',
            dica: 'Sem bônus · vale para o Ranking de Traders',
            cor: const Color(0xFF3FB8FF),
            child: Row(children: [
              Expanded(child: _lado('Você', meu, (pnl['meuPct'] as num?) ?? 0, corPnl)),
              Container(width: 1, height: 40, color: const Color(0x33FFFFFF)),
              Expanded(child: _lado('Adversário', (pnl['adversario'] as num?) ?? 0, (pnl['adversarioPct'] as num?) ?? 0, const Color(0xFFB9C6F0))),
            ]),
          ),
          const SizedBox(height: 10),
          // 3) REVELAÇÃO
          Container(
            key: const Key('x1_revelado'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0x22FFFFFF)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('🔓 O ativo secreto era ${rev['ticker'] ?? '?'} · ${rev['data'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 3),
              Text('${rev['resumo'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFFB9C6F0))),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              key: const Key('x1_ok'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF32D27A), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: aoFechar,
              child: const Text('CONTINUAR', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }

  static Widget _bloco({required Key key, required String rotulo, required String dica, required Color cor, required Widget child}) => Container(
        key: key,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: cor.withValues(alpha: 0.10), border: Border.all(color: cor.withValues(alpha: 0.6))),
        child: Column(children: [
          Text(rotulo, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: cor, letterSpacing: 0.5)),
          Text(dica, style: const TextStyle(fontSize: 10.5, color: Color(0xFF9FB0D8))),
          const SizedBox(height: 6),
          child,
        ]),
      );

  static Widget _lado(String quem, num v, num pct, Color cor) => Column(children: [
        Text(quem, style: const TextStyle(fontSize: 11.5, color: Color(0xFFB9C6F0))),
        FittedBox(child: Text(_brl(v), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: cor))),
        Text(_pct(pct), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cor)),
      ]);
}
