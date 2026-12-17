import 'package:flutter/material.dart';

import 'api.dart';
import 'main.dart' show FundoApp;

/// Gestão da carteira: como o dinheiro está dividido (classe, setor, país, moeda, fator de risco, ativo),
/// quão concentrada está a carteira e os pontos de atenção.
class GestaoTela extends StatefulWidget {
  const GestaoTela({super.key, required this.api});
  final Api api;

  @override
  State<GestaoTela> createState() => _GestaoTelaState();
}

class _GestaoTelaState extends State<GestaoTela> {
  Map? _d;
  String? _erro;
  String _campo = 'classe';

  static const _azul = Color(0xFF3FA2FF);
  static const _lila = Color(0xFFB7CCFF);
  static const _cores = [Color(0xFF3FA2FF), Color(0xFF2BE36A), Color(0xFFF2B84B), Color(0xFFB46BFF), Color(0xFFFF6B8A), Color(0xFF39E1D6), Color(0xFFFF9F43)];
  static const _abas = [('classe', 'Classe'), ('setor', 'Setor'), ('ativo', 'Ativo'), ('pais', 'País'), ('moeda', 'Moeda'), ('fator', 'Risco')];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/carteira/gestao');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = 'Não consegui carregar a gestão agora.');
    }
  }

  static ShapeDecoration _neon({Color borda = _azul, double brilho = .4}) => ShapeDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0132A5E), Color(0xF00A1838)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borda, width: 1.6)),
        shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: 12)],
      );

  String _moeda(num v) {
    final s = v.toStringAsFixed(2).split('.');
    final i = s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return 'T\$ $i,${s[1]}';
  }

  Widget _titulo(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
      );

  Widget _metrica(String rot, String val, String dica) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: _neon(brilho: .25),
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(val, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
            Text(rot, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _lila)),
            const SizedBox(height: 2),
            Text(dica, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9.5, color: Color(0xFF8FA6D8))),
          ]),
        ),
      );

  Widget _distribuicao() {
    final lista = (((_d?['por'] as Map?)?[_campo] as List?) ?? const []).cast<Map>();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _neon(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (id, rot) in _abas)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: GestureDetector(
                  onTap: () => setState(() => _campo = id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _campo == id ? _azul : const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(rot, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        if (lista.isEmpty) const Text('Nada para mostrar ainda.', style: TextStyle(color: _lila)),
        if (lista.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 14,
              child: Row(children: [
                for (final (i, x) in lista.indexed)
                  Expanded(flex: ((x['pct'] as num? ?? 0) * 10).round().clamp(1, 1000), child: Container(color: _cores[i % _cores.length])),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        for (final (i, x) in lista.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: _cores[i % _cores.length], shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text('${x['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))),
              Text(_moeda(x['valor'] as num? ?? 0), style: const TextStyle(fontSize: 11.5, color: _lila)),
              SizedBox(
                width: 54,
                child: Text('${(x['pct'] as num? ?? 0).toStringAsFixed(1)}%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ]),
          ),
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
    final c = _d!['concentracao'] as Map?;
    final alertas = ((_d!['alertas'] as List?) ?? const []).cast<Map>();
    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _neon(),
            child: Column(children: [
              const Text('Patrimônio total', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _lila)),
              FittedBox(fit: BoxFit.scaleDown, child: Text(_moeda(_d!['total'] as num? ?? 0), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white))),
            ]),
          ),
          _titulo('Como seu dinheiro está dividido'),
          _distribuicao(),
          if (c != null) ...[
            _titulo('Concentração'),
            Row(children: [
              _metrica('Ativos', '${c['n']}', 'na carteira'),
              const SizedBox(width: 6),
              _metrica('Efetivos', '${c['n_efetivo']}', 'quanto ela "pesa" de verdade'),
              const SizedBox(width: 6),
              _metrica('Maior', '${c['top1']}%', 'maior posição'),
              const SizedBox(width: 6),
              _metrica('Top 3', '${c['top3']}%', '3 maiores juntas'),
            ]),
          ],
          _titulo('Pontos de atenção'),
          if (alertas.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: _neon(borda: const Color(0xFF2BE36A), brilho: .3),
              child: const Row(children: [
                Icon(Icons.verified_rounded, color: Color(0xFF2BE36A)),
                SizedBox(width: 8),
                Expanded(child: Text('Carteira bem distribuída. Nenhum ponto de atenção.', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
              ]),
            ),
          for (final a in alertas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: _neon(borda: const Color(0xFFF2B84B), brilho: .3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFF2B84B)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${a['texto']}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          const Text('Os limites são referências para diversificar, não regras do mercado.', style: TextStyle(fontSize: 11, color: Color(0xFF8FA6D8))),
        ],
      ),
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
                  Icon(Icons.shield_outlined, color: Color(0xFF9AD8FF)),
                  SizedBox(width: 8),
                  Text('Gestão da carteira', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: Colors.white)),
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
