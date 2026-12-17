import 'navegacao.dart';
import 'package:flutter/material.dart';

import 'api.dart';

/// Compra e venda na hora, ao preço atual (servidor: `POST /carteira/ordem`). Mesmas regras do jogo.
class CompraTela extends StatefulWidget {
  const CompraTela({super.key, required this.api, this.ladoInicial = 'C', this.ativoInicial});
  final Api api;
  final String? ativoInicial; // vem preenchido quando a compra é aberta pela Análise de Ativos
  final String ladoInicial;

  @override
  State<CompraTela> createState() => _CompraTelaState();
}

class _CompraTelaState extends State<CompraTela> {
  final _ativo = TextEditingController();
  final _qtd = TextEditingController();
  late String _lado = widget.ladoInicial;
  Map<String, dynamic>? _preco;
  String? _aviso;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    if (widget.ativoInicial != null) {
      _ativo.text = widget.ativoInicial!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _verPreco());
    }
  }

  @override
  void dispose() {
    _ativo.dispose();
    _qtd.dispose();
    super.dispose();
  }

  Future<void> _verPreco() async {
    final tk = _ativo.text.trim().toUpperCase();
    if (tk.isEmpty) {
      setState(() => _aviso = 'Digite o ativo, por exemplo PETR4.');
      return;
    }
    setState(() {
      _ocupado = true;
      _aviso = null;
      _preco = null;
    });
    try {
      final r = await widget.api.get('/carteira/preco?ativo=${Uri.encodeQueryComponent(tk)}');
      if (mounted) setState(() => _preco = r);
    } catch (e) {
      if (mounted) setState(() => _aviso = e.toString());
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _enviar() async {
    final tk = _ativo.text.trim().toUpperCase();
    final qtd = double.tryParse(_qtd.text.trim().replaceAll(',', '.'));
    if (tk.isEmpty) {
      setState(() => _aviso = 'Digite o ativo, por exemplo PETR4.');
      return;
    }
    if (qtd == null || qtd <= 0) {
      setState(() => _aviso = 'Digite a quantidade.');
      return;
    }
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    try {
      final r = await widget.api.post('/carteira/ordem', {'ativo': tk, 'qtd': qtd, 'lado': _lado});
      saldoMudou.value++; // patrimônio da Carteira novo na Home e no topo
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r['msg']?.toString() ?? 'Ordem executada.')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _aviso = e.toString());
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// 12.5 vira "R$ 12,50" (cotação em reais).
  String _rs(num v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  static const _azul = Color(0xFF3FA2FF), _lila = Color(0xFF9FB4E8);

  ShapeDecoration _neon({Color borda = _azul, List<Color>? cores}) => ShapeDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores ?? const [Color(0xF0132A5E), Color(0xF00A1838)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borda, width: 1.6)),
        shadows: [BoxShadow(color: borda.withValues(alpha: 0.35), blurRadius: 12)],
      );

  void _somar(double d) {
    final q = double.tryParse(_qtd.text.trim().replaceAll(',', '.')) ?? 0;
    final n = (q + d).clamp(0, 1e12);
    setState(() => _qtd.text = n == n.roundToDouble() ? n.toInt().toString() : n.toString());
  }

  Widget _botaoQtd(IconData ic, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(width: 52, height: 48, decoration: _neon(), child: Icon(ic, color: Colors.white, size: 26)),
      );

  Widget _lado2(String id, String rot) {
    final on = _lado == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _lado = id),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? const Color(0xFF8FD0FF) : const Color(0xFF5A4FD0), width: 1.6),
            gradient: on ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3FA2FF), Color(0xFF1453D6)]) : null,
            color: on ? null : const Color(0xCC0A1838),
            boxShadow: on ? const [BoxShadow(color: Color(0x883FA2FF), blurRadius: 14)] : null,
          ),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (on) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.check_rounded, color: Colors.white, size: 24)),
            Text(rot, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compra = _lado == 'C';
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
          children: [
            Row(children: [
              InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                child: Container(width: 64, height: 48, decoration: _neon(), child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 28)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 52,
                  decoration: _neon(),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(children: [
                    const Icon(Icons.trending_up_rounded, color: _azul, size: 30),
                    const SizedBox(width: 10),
                    Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(compra ? 'Comprar ativo' : 'Vender ativo', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)))),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _neon(),
              child: Column(children: [
                Row(children: [
                  Container(
                    width: 76,
                    height: 64,
                    decoration: _neon(cores: const [Color(0xFF0E2A66), Color(0xFF081638)]),
                    child: const Icon(Icons.bar_chart_rounded, color: _azul, size: 46),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Ativo (ex.: PETR4)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _lila)),
                      const SizedBox(height: 4),
                      TextField(
                        controller: _ativo,
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white),
                        onSubmitted: (_) => _verPreco(),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xCC081638),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6BE0), width: 1.4)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF5CE1FF), width: 1.8)),
                        ),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),
                Row(children: [_lado2('C', 'Comprar'), const SizedBox(width: 10), _lado2('V', 'Vender')]),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: _neon(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.view_in_ar_rounded, color: Color(0xFF5CC8FF), size: 26),
                  SizedBox(width: 10),
                  Text('Quantidade', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  _botaoQtd(Icons.remove_rounded, () => _somar(-1)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _qtd,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: const TextStyle(color: _lila),
                        filled: true,
                        fillColor: const Color(0xCC081638),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2E6BE0), width: 1.4)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF5CE1FF), width: 1.8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _botaoQtd(Icons.add_rounded, () => _somar(1)),
                ]),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _ocupado ? null : _verPreco,
                    icon: const Icon(Icons.search_rounded, color: _azul),
                    label: const Text('Ver preço atual', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFB7CCFF))),
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFF2E6BE0)), padding: const EdgeInsets.symmetric(vertical: 12)),
                  ),
                ),
              ]),
            ),
            if (_preco != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: _neon(),
                child: Row(children: [
                  const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFC93C), size: 34),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${_preco!['rotulo'] ?? _preco!['ativo']} · cotação agora:', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFFD4E2F7)))),
                  const SizedBox(width: 6),
                  Text(_rs((_preco!['px'] as num?) ?? 0), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF3DDC84))),
                ]),
              ),
            ],
            if (_aviso != null) ...[
              const SizedBox(height: 12),
              Text(_aviso!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF6B87), fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 16),
            GestureDetector(
              onTap: _ocupado ? null : _enviar,
              child: Opacity(
                opacity: _ocupado ? 0.6 : 1,
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFFFF1A8), width: 2),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD84D), Color(0xFFF2A71B)]),
                    boxShadow: const [BoxShadow(color: Color(0x88F2B84B), blurRadius: 16)],
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    Icon(compra ? Icons.shopping_cart_rounded : Icons.sell_rounded, color: const Color(0xFF1A1030), size: 30),
                    Expanded(child: Text(compra ? 'Confirmar compra' : 'Confirmar venda', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1A1030)))),
                    const Icon(Icons.keyboard_double_arrow_right_rounded, color: Color(0xFFFFF6D0), size: 32),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, color: _azul, size: 22),
              SizedBox(width: 8),
              Expanded(child: Text('A ordem é executada na hora, pela cotação do momento, como no jogo.', style: TextStyle(fontSize: 12.5, color: Color(0xFFD4E2F7)))),
            ]),
          ],
        ),
      ),
    );
  }
}
