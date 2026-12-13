import 'package:flutter/material.dart';

import 'api.dart';
import 'main.dart' show FundoApp;

/// Planos: o plano da pessoa e o que cada um libera no jogo. Ainda não há compra pelo app.
class PlanosTela extends StatefulWidget {
  const PlanosTela({super.key, required this.api});
  final Api api;

  @override
  State<PlanosTela> createState() => _PlanosTelaState();
}

class _PlanosTelaState extends State<PlanosTela> {
  Map? _d;
  String? _erro;

  static const _azul = Color(0xFF3FA2FF);
  static const _lila = Color(0xFFB7CCFF);
  static const _cor = {'gratuito': Color(0xFF3FA2FF), 'plus': Color(0xFFB46BFF), 'premium': Color(0xFFF2B84B)};
  static const _icone = {'gratuito': Icons.person_rounded, 'plus': Icons.star_rounded, 'premium': Icons.workspace_premium_rounded};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/planos');
      if (mounted) setState(() => _d = r);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não consegui carregar os planos agora.');
    }
  }

  static ShapeDecoration _neon({Color borda = _azul, double brilho = .4, bool forte = false}) => ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: forte ? [Color.lerp(borda, const Color(0xFF0A1838), .7)!, const Color(0xF00A1838)] : const [Color(0xF0132A5E), Color(0xF00A1838)],
        ),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borda, width: forte ? 2.4 : 1.6)),
        shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: forte ? 18 : 12)],
      );

  String _preco(Object? p) {
    if (p is! num) return '';
    return 'R\$ ${p.toStringAsFixed(2).replaceAll('.', ',')}/mês';
  }

  Widget _plano(Map p, String meu) {
    final id = '${p['id']}';
    final cor = _cor[id] ?? _azul;
    final atual = id == meu;
    final rec = ((p['recursos'] as List?) ?? const []).cast<Map>();
    final preco = _preco(p['preco']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _neon(borda: cor, brilho: atual ? .6 : .3, forte: atual),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(_icone[id] ?? Icons.star_rounded, color: cor, size: 30, shadows: [Shadow(color: cor, blurRadius: 10)]),
          const SizedBox(width: 8),
          Expanded(child: Text('${p['rotulo']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white))),
          if (atual)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(20)),
              child: const Text('SEU PLANO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF101830))),
            ),
        ]),
        if (id == 'gratuito')
          const Padding(padding: EdgeInsets.only(top: 4), child: Text('Grátis para sempre', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _lila)))
        else if (preco.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(preco, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cor))),
        const SizedBox(height: 10),
        for (final r in rec)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Icon((r['valor'] as num? ?? 0) > 0 ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  size: 18, color: (r['valor'] as num? ?? 0) > 0 ? const Color(0xFF2BE36A) : const Color(0xFF6B7BA8)),
              const SizedBox(width: 8),
              Expanded(child: Text('${r['rotulo']}', style: const TextStyle(fontSize: 13, color: Colors.white))),
              Text((r['valor'] as num? ?? 0) > 0 ? '${r['valor']}' : '—', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
            ]),
          ),
        if (!atual && id != 'gratuito') ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: const Color(0x33FFFFFF),
                shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Color(0x55FFFFFF))),
              ),
              child: const Text('Assinatura em breve', style: TextStyle(fontWeight: FontWeight.w900, color: _lila)),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _corpo() {
    if (_erro != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_erro!, style: const TextStyle(color: Colors.white)),
        TextButton(onPressed: _carregar, child: const Text('Tentar de novo')),
      ]));
    }
    if (_d == null) return const Center(child: CircularProgressIndicator());
    final meu = '${_d!['meu'] ?? 'gratuito'}';
    final dias = _d!['dias'] as num?;
    final planos = ((_d!['planos'] as List?) ?? const []).cast<Map>();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      children: [
        if (meu != 'gratuito' && dias != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(dias >= 0 ? 'Seu plano vale por mais $dias dias.' : 'Seu plano venceu. Renove para não perder os benefícios.',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _lila)),
          ),
        for (final p in planos) _plano(p, meu),
        const Text('Duelos, clãs, trilhas e a loja continuam iguais para todos os planos.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF8FA6D8))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FundoApp(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          toolbarHeight: 62,
          titleSpacing: 10,
          title: Row(children: [
            Container(width: 52, height: 44, decoration: _neon(), child: const BackButton(color: Colors.white)),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: _neon(),
                child: const Row(children: [
                  Icon(Icons.workspace_premium_rounded, color: Color(0xFFF2B84B)),
                  SizedBox(width: 8),
                  Text('Planos', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: Colors.white)),
                ]),
              ),
            ),
          ]),
        ),
        body: _corpo(),
      ),
    );
  }
}
