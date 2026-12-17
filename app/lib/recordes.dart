import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'som.dart';

/// Recordes pessoais do jogador (ficam guardados no aparelho): maior lucro numa partida, maior sequência de acertos
/// na mesa e no Aprender e maior patrimônio. Bater um recorde mostra a faixa dourada "🏆 Novo recorde!" com som próprio.
class Recordes {
  Recordes._();

  static const lucroPartida = 'lucro_partida', seqMesa = 'seq_mesa', seqAprender = 'seq_aprender', patrimonio = 'patrimonio';

  static const chaves = [lucroPartida, seqMesa, seqAprender, patrimonio];
  static Api? _api;

  /// Ao entrar: junta os recordes do aparelho com os da conta (fica o maior de cada) e guarda o resultado nos dois.
  static Future<void> sincronizar(Api api) async {
    _api = api;
    try {
      final p = await SharedPreferences.getInstance();
      final locais = {for (final k in chaves) if (p.getDouble('recorde_$k') != null) k: p.getDouble('recorde_$k')!};
      final r = await api.post('/recordes', {'valores': locais});
      final v = (r['valores'] as Map?) ?? const {};
      for (final e in v.entries) {
        if (e.value is num) await p.setDouble('recorde_${e.key}', (e.value as num).toDouble());
      }
    } catch (_) {
      // sem servidor agora: fica o do aparelho e tenta de novo na próxima entrada
    }
  }

  /// Os recordes guardados (para o perfil).
  static Future<Map<String, double>> todos() async {
    try {
      final p = await SharedPreferences.getInstance();
      return {for (final k in chaves) if (p.getDouble('recorde_$k') != null) k: p.getDouble('recorde_$k')!};
    } catch (_) {
      return const {};
    }
  }

  /// Grava [valor] se for maior que o recorde guardado e diz se bateu. Sem recorde anterior: quando [primeiraConta]
  /// é false (ex.: patrimônio, que todo mundo já tem), só guarda o valor, sem festa.
  static Future<bool> bater(String chave, double valor, {bool primeiraConta = true}) async {
    try {
      final p = await SharedPreferences.getInstance();
      final k = 'recorde_$chave';
      final antes = p.getDouble(k);
      if (antes != null && valor <= antes + 0.004) return false;
      await p.setDouble(k, valor);
      _api?.post('/recordes', {'valores': {chave: valor}}).catchError((_) => <String, dynamic>{}); // também na conta
      return antes != null || primeiraConta;
    } catch (_) {
      return false; // sem armazenamento: o jogo segue sem recordes
    }
  }
}

/// Faixa dourada no topo da tela por 3 s, por cima de tudo (inclusive da tela de resultado).
void mostrarRecorde(BuildContext context, String titulo, String valor, {bool som = true}) {
  final ov = Overlay.maybeOf(context, rootOverlay: true);
  if (ov == null) return;
  if (som) Som.tocar('recorde');
  HapticFeedback.heavyImpact();
  late final OverlayEntry ent;
  ent = OverlayEntry(builder: (_) => FaixaRecorde(titulo: titulo, valor: valor, aoFim: () => ent.remove()));
  ov.insert(ent);
}

class FaixaRecorde extends StatefulWidget {
  const FaixaRecorde({super.key, required this.titulo, required this.valor, required this.aoFim});
  final String titulo, valor;
  final VoidCallback aoFim;

  @override
  State<FaixaRecorde> createState() => _FaixaRecordeState();
}

class _FaixaRecordeState extends State<FaixaRecorde> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))
    ..forward().whenComplete(() => widget.aoFim());

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 12,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final t = _c.value;
            // entra caindo com mola, brilha e sai subindo
            final entra = Curves.elasticOut.transform((t / 0.25).clamp(0.0, 1.0));
            final sai = Curves.easeIn.transform(((t - 0.85) / 0.15).clamp(0.0, 1.0));
            final brilho = 0.5 + 0.5 * (1 - ((t * 6) % 1 - 0.5).abs() * 2);
            return Opacity(
              opacity: (1 - sai).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -80 * (1 - entra) - 60 * sai),
                child: Transform.scale(scale: 0.8 + 0.2 * entra, child: _corpo(brilho)),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _corpo(double brilho) => Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFF2B84B), Color(0xFFE09A1F)]),
            boxShadow: [BoxShadow(color: const Color(0xFFFFD54F).withValues(alpha: 0.35 + 0.4 * brilho), blurRadius: 14 + 16 * brilho)],
          ),
          child: Row(children: [
            const Text('🏆', style: TextStyle(fontFamily: 'Baloo2', fontSize: 30)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                const Text('NOVO RECORDE!', style: TextStyle(color: Color(0xFF3A2500), fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1)),
                Text('${widget.titulo}: ${widget.valor}', style: const TextStyle(color: Color(0xFF3A2500), fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      );
}
