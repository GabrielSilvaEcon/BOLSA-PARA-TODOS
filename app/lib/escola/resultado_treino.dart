import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../som.dart';
import 'escola.dart';

String _m(double v, {bool sinal = false}) {
  final s = v.abs().toStringAsFixed(2).replaceAll('.', ',').replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '${v < 0 ? '−' : (sinal && v > 0 ? '+' : '')}T\$ $s';
}

String _p(num v) => v.toStringAsFixed(2).replaceAll('.', ',');

/// O que aconteceu numa operação, em palavras simples (uma linha por passo da conta).
List<String> explicarOperacao(Map o) {
  final compra = o['direcao'] == 'alta';
  final q = (o['q'] as num).toInt();
  final ent = (o['entrada'] as num).toDouble(), sai = (o['saida'] as num).toDouble(), val = (o['val'] as num).toDouble();
  final porAcao = compra ? sai - ent : ent - sai;
  final motivo = switch ('${o['motivo']}') {
    'alvo' => 'no seu ALVO 🎯',
    'stop' => 'no seu STOP 🛑',
    'fim' => 'quando o tempo acabou ⏱',
    _ => 'quando você ZEROU 🏁',
  };
  return [
    compra ? 'Você COMPROU $q ações a ${_p(ent)} cada.' : 'Você VENDEU $q ações a ${_p(ent)} cada (apostando na queda).',
    'A operação fechou $motivo, a ${_p(sai)}.',
    '${porAcao >= 0 ? 'Ganho' : 'Perda'} por ação: ${_p(porAcao.abs())} × $q ações = ${_m(val, sinal: true)}.',
  ];
}

/// Resultado do treino explicado passo a passo (as linhas aparecem uma a uma).
class ResultadoTreinoTela extends StatefulWidget {
  const ResultadoTreinoTela({super.key, required this.fim, required this.api});
  final Map<String, dynamic> fim;
  final Api api;

  @override
  State<ResultadoTreinoTela> createState() => _ResultadoTreinoTelaState();
}

class _ResultadoTreinoTelaState extends State<ResultadoTreinoTela> {
  int _mostradas = 0;
  late final List<(String, String, Color)> _linhas = _montar();

  List<(String, String, Color)> _montar() {
    final f = widget.fim;
    final ini = (f['saldo_inicial'] as num?)?.toDouble() ?? 10000;
    final fin = (f['saldo_final'] as num?)?.toDouble() ?? ini;
    final tot = (f['total'] as num?)?.toDouble() ?? 0;
    final ops = ((f['operacoes'] as List?) ?? const []).cast<Map>();
    const branco = Colors.white, verde = Color(0xFF7DFFAE), verm = Color(0xFFFF8FA3), ouro = Color(0xFFF7C84A);
    final out = <(String, String, Color)>[('💼', 'Você começou com ${_m(ini)} de treino (fictícios).', branco)];
    if (ops.isEmpty) {
      out.add(('🤔', 'Você não fez nenhuma operação: sem operar, não há lucro nem prejuízo.', branco));
    }
    for (final (k, o) in ops.indexed) {
      final ls = explicarOperacao(o);
      out.add(('${k + 1}️⃣', ls[0], branco));
      out.add(('➡️', ls[1], branco));
      out.add(((o['val'] as num) >= 0 ? '✅' : '❌', ls[2], (o['val'] as num) >= 0 ? verde : verm));
    }
    out.add(('🧮', 'Somando tudo: ${_m(tot, sinal: true)}.', tot >= 0 ? verde : verm));
    out.add(('🏦', 'Saldo de treino no fim: ${_m(fin)}.', ouro));
    out.add((
      '🎓',
      tot > 0
          ? 'Você comprou depois do rompimento, protegeu com o stop e realizou no alvo. É assim que um caçador opera!'
          : 'Treino é para isso: errar sem perder nada. Lembre: siga a direção do rompimento e sempre use stop.',
      branco
    ));
    out.add(('🔒', 'Nada disso mudou o seu saldo real, o ranking ou as suas estatísticas.', Colors.white60));
    return out;
  }

  @override
  void initState() {
    super.initState();
    final tot = (widget.fim['total'] as num?)?.toDouble() ?? 0;
    Som.tocar(tot > 0 ? 'vitoria' : 'empate');
    HapticFeedback.mediumImpact();
    _proxima();
  }

  void _proxima() {
    if (_mostradas >= _linhas.length) return;
    Future.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      setState(() => _mostradas++);
      Som.tocar('toque');
      _proxima();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tot = (widget.fim['total'] as num?)?.toDouble() ?? 0;
    final cor = tot > 0 ? const Color(0xFF7DFFAE) : (tot < 0 ? const Color(0xFFFF8FA3) : Colors.white);
    final pronto = _mostradas >= _linhas.length;
    return Scaffold(
      backgroundColor: const Color(0xFF070B22),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.all(18), children: [
              const Text('🎉 Treino concluído!', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFFF7C84A))),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: tot),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => Text(_m(v, sinal: true), textAlign: TextAlign.center, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: cor, shadows: [Shadow(color: cor.withValues(alpha: 0.6), blurRadius: 16)])),
              ),
              const Text('resultado do treino (fictício)', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
              const SizedBox(height: 16),
              const Text('Entenda o resultado, passo a passo:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 8),
              for (final (k, (ic, t, c)) in _linhas.indexed)
                AnimatedOpacity(
                  opacity: k < _mostradas ? 1 : 0,
                  duration: const Duration(milliseconds: 350),
                  child: AnimatedSlide(
                    offset: k < _mostradas ? Offset.zero : const Offset(0, 0.3),
                    duration: const Duration(milliseconds: 350),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 30, child: Text(ic, style: const TextStyle(fontSize: 18))),
                        Expanded(child: Text(t, style: TextStyle(fontSize: 14.5, height: 1.3, color: c, fontWeight: FontWeight.w600))),
                      ]),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              if (pronto) ...[
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF5A623), foregroundColor: const Color(0xFF3B2600), minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                  child: const Text('Estou pronto! Ir para o jogo', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), foregroundColor: Colors.white),
                  onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => PartidaGuiadaRefazer(api: widget.api))),
                  child: const Text('Treinar de novo'),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Atalho para refazer a Escola (volta à tela dos módulos).
class PartidaGuiadaRefazer extends StatelessWidget {
  const PartidaGuiadaRefazer({super.key, required this.api});
  final Api api;
  @override
  Widget build(BuildContext context) => EscolaTela(api: api);
}
