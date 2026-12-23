import 'navegacao.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'ativo_mercado.dart';
import 'grafico_velas.dart';

/// Pop-up de um ativo da Carteira: cartão do ativo, gráfico, quanto você tem, e compra/venda rápida com quantidade.
/// Devolve true se uma ordem foi executada (a Carteira recarrega).
Future<bool?> abrirAtivoCarteira(BuildContext context, Api api, Map<String, dynamic> p) => showDialog<bool>(
      context: context,
      barrierColor: const Color(0xCC020614),
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        child: AtivoCarteira(api: api, p: p),
      ),
    );

class AtivoCarteira extends StatefulWidget {
  const AtivoCarteira({super.key, required this.api, required this.p});
  final Api api;
  final Map<String, dynamic> p;

  @override
  State<AtivoCarteira> createState() => _AtivoCarteiraState();
}

class _AtivoCarteiraState extends State<AtivoCarteira> {
  static const _azul = Color(0xFF3FA2FF), _lila = Color(0xFF9FB4E8), _verde = Color(0xFF2BE36A), _verm = Color(0xFFFF3B55);
  String _lado = 'C';
  int _qtd = 1;
  bool _ocupado = false;
  String? _aviso;
  Map<String, dynamic>? _info; // setor e série (quando o servidor tem análise do ativo)

  Map<String, dynamic> get p => widget.p;
  String get _classe => (p['classe'] as String?) ?? 'acao';
  String get _id => '${p['id'] ?? ''}';
  String get _rot => (p['nome'] as String?) ?? _id;
  String get _codigo => _rot.contains(' · ') ? _rot.split(' · ').last : _rot;
  String get _nome => _rot.contains(' · ') ? _rot.split(' · ').first : '';
  double get _preco => ((p['preco'] as num?) ?? 0).toDouble();

  AtivoMercado? _merc; // o ativo no jogo, quando ele tem gráfico
  String? get _rotaHist => _merc?.caminho;

  @override
  void initState() {
    super.initState();
    _lerGrafico();
  }

  Future<void> _lerGrafico() async {
    try {
      final a = await AtivoMercado.doCodigo(widget.api, _codigo);
      if (a == null || !mounted) return;
      setState(() => _merc = a);
      final v = await widget.api.get(a.caminho);
      if (mounted) setState(() => _info = v);
    } catch (_) {} // sem gráfico: o cartão continua com preço, compra e venda
  }

  String _rs(num v) {
    final s = v.toStringAsFixed(2).split('.');
    final inteiro = s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return 'R\$ $inteiro,${s[1]}';
  }

  String _q(Object? v) {
    final n = (v as num?) ?? 0;
    return n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(4).replaceFirst(RegExp(r'0+$'), '').replaceAll('.', ',');
  }

  static ShapeDecoration _neon({Color borda = _azul, double brilho = 0.35, List<Color>? cores}) => ShapeDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores ?? const [Color(0xF0132A5E), Color(0xF00A1838)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borda, width: 1.6)),
        shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: 12)],
      );

  Future<void> _confirmar() async {
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    try {
      final r = await widget.api.post('/carteira/ordem', {'ativo': _codigo.toUpperCase(), 'qtd': _qtd, 'lado': _lado});
      saldoMudou.value++; // patrimônio da Carteira novo na Home e no topo
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r['msg']?.toString() ?? 'Ordem executada.')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _aviso = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = p['pct'] is num ? (p['pct'] as num) * 100 : null;
    final sobe = (res ?? 0) >= 0;
    final logo = p['logo'];
    final setor = '${_info?['setor'] ?? ''}';
    final compra = _lado == 'C';
    return Stack(clipBehavior: Clip.none, children: [
      Container(
        constraints: const BoxConstraints(maxWidth: 480),
        padding: const EdgeInsets.all(12),
        decoration: _neon(brilho: 0.6),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // cartão do ativo
            Row(children: [
              Container(
                width: 92,
                height: 104,
                decoration: _neon(cores: const [Color(0xFF1B3F8F), Color(0xFF0A1838)]),
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  Expanded(child: logo is String ? Image.asset('assets/logos/$logo', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.business_rounded, color: Colors.white, size: 44)) : const Icon(Icons.business_rounded, color: Colors.white, size: 44)),
                  const SizedBox(height: 4),
                  FittedBox(child: Text(_codigo, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white))),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text(_codigo, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white))),
                  if (_nome.isNotEmpty) Text(_nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _lila)),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(children: [
                      Icon(sobe ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: sobe ? _verde : _verm, size: 30),
                      Text(_rs(_preco), style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: sobe ? _verde : _verm)),
                      if (res != null) Text('  ${res >= 0 ? '+' : ''}${res.toStringAsFixed(2).replaceAll('.', ',')}%', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: sobe ? _verde : _verm)),
                    ]),
                  ),
                  if (setor.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0xFF5C8CFF)), color: const Color(0x660A1838)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.bolt_rounded, color: Color(0xFFFFC93C), size: 18),
                        const SizedBox(width: 4),
                        Flexible(child: Text('Setor: $setor', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white))),
                      ]),
                    ),
                ]),
              ),
            ]),
            if (_rotaHist != null) ...[
              const SizedBox(height: 10),
              GraficoVelas(
                periodoInicial: '1m',
                moeda: _merc!.moeda,
                carregar: (per) => widget.api.get('${_rotaHist!}/historico?periodo=$per'),
              ),
              const SizedBox(height: 8),
              BotaoVerGrafico(aoTocar: () => _merc!.abrirGrafico(context, widget.api)),
            ],
            const SizedBox(height: 10),
            // você possui / valor atual
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: _neon(brilho: 0.2),
              child: IntrinsicHeight(
                child: Row(children: [
                  const Icon(Icons.view_in_ar_rounded, color: Color(0xFF5CC8FF), size: 32),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const FittedBox(fit: BoxFit.scaleDown, child: Text('Você possui', style: TextStyle(fontSize: 12, color: _lila))),
                      FittedBox(fit: BoxFit.scaleDown, child: Text('${_q(p['qtd'])} ${_classe == 'acao' ? 'ações' : 'un.'}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white))),
                    ]),
                  ),
                  const VerticalDivider(color: _azul, width: 16, thickness: 1.5),
                  const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFC93C), size: 32),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const FittedBox(fit: BoxFit.scaleDown, child: Text('Valor atual', style: TextStyle(fontSize: 12, color: _lila))),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(_rs((p['valor'] as num?) ?? 0), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white))),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            // comprar / vender
            Row(children: [
              Expanded(child: _lado2('C', 'Comprar', Icons.trending_up_rounded, const [Color(0xFF2BD15E), Color(0xFF0E7A32)], _verde)),
              const SizedBox(width: 10),
              Expanded(child: _lado2('V', 'Vender', Icons.trending_down_rounded, const [Color(0xFFD62B3E), Color(0xFF7A0E1C)], _verm)),
            ]),
            const SizedBox(height: 10),
            // quantidade
            Container(
              padding: const EdgeInsets.all(10),
              decoration: _neon(brilho: 0.2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.view_in_ar_rounded, color: Color(0xFF5CC8FF), size: 22),
                  SizedBox(width: 8),
                  Text('Quantidade', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  _mais(Icons.remove_rounded, () => setState(() => _qtd = (_qtd - 1).clamp(1, 1000000))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: const Color(0xCC081638), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF2E6BE0))),
                      child: Text('$_qtd', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _mais(Icons.add_rounded, () => setState(() => _qtd++)),
                ]),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0xCC081638), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF2E6BE0))),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFC93C), size: 32),
                    const SizedBox(width: 10),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Valor da operação', style: TextStyle(fontSize: 12, color: _lila)),
                      Text(_rs(_preco * _qtd), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
                    ]),
                  ]),
                ),
              ]),
            ),
            if (_aviso != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: _neon(borda: _verm, brilho: 0.3),
                child: Row(children: [
                  const Icon(Icons.error_outline_rounded, color: Color(0xFF5CC8FF)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_aviso!, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white))),
                ]),
              ),
            ],
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _ocupado ? null : _confirmar,
              child: Opacity(
                opacity: _ocupado ? 0.6 : 1,
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFFF1A8), width: 2),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD84D), Color(0xFFF2A71B)]),
                    boxShadow: const [BoxShadow(color: Color(0x88F2B84B), blurRadius: 14)],
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    const SizedBox(width: 28),
                    Expanded(child: Text(compra ? 'Confirmar compra' : 'Confirmar venda', textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF1A1030)))),
                    const Icon(Icons.keyboard_double_arrow_right_rounded, color: Color(0xFFFFF6D0), size: 28),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
      Positioned(
        right: -6,
        top: -10,
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(width: 48, height: 48, decoration: _neon(brilho: 0.6), child: const Icon(Icons.close_rounded, color: Colors.white, size: 30)),
        ),
      ),
    ]);
  }

  Widget _lado2(String id, String rot, IconData ic, List<Color> cores, Color borda) {
    final on = _lado == id;
    return GestureDetector(
      onTap: () => setState(() => _lado = id),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: on ? 1 : 0.5,
        child: Container(
          height: 52,
          decoration: _neon(borda: borda, brilho: on ? 0.7 : 0.1, cores: cores),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [
              Icon(ic, color: Colors.white, size: 26),
              const SizedBox(width: 8),
              Text(rot, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _mais(IconData ic, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(width: 56, height: 46, decoration: _neon(cores: const [Color(0xFF2F7BFF), Color(0xFF1546C0)]), child: Icon(ic, color: Colors.white, size: 28)),
      );
}
