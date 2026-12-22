import 'package:flutter/material.dart';

import 'api.dart';
import 'carteira.dart';
import 'mercado.dart';

/// Sub-aba pedida de fora (ex.: botão Mercado da Home abre direto na Análise): 0 Carteira, 1 Análise.
final mercadoSubAba = ValueNotifier<int?>(null);

/// true com a sub-aba Carteira aberta: ela tem cabeçalho próprio, então o geral do app some.
final mercadoNaCarteira = ValueNotifier<bool>(true);

/// Área MERCADO (menu de baixo): o "modo investidor" num lugar só, com duas abas no topo:
/// Carteira (a corretora simulada) e Análise (ações, FIIs, Tesouro e cripto). As telas são as mesmas de antes;
/// cada uma só é montada na primeira vez que é aberta e depois fica guardada (não recarrega ao trocar).
class MercadoArea extends StatefulWidget {
  const MercadoArea({super.key, required this.api, this.inicial = 0});
  final Api api;
  final int inicial;

  @override
  State<MercadoArea> createState() => _MercadoAreaState();
}

class _MercadoAreaState extends State<MercadoArea> {
  late int _sub = widget.inicial;
  late final Set<int> _abertas = {_sub};

  @override
  void initState() {
    super.initState();
    mercadoSubAba.addListener(_pedido);
    _pedido();
  }

  @override
  void dispose() {
    mercadoSubAba.removeListener(_pedido);
    super.dispose();
  }

  void _pedido() {
    final i = mercadoSubAba.value;
    if (i == null) return;
    mercadoSubAba.value = null;
    _trocar(i);
  }

  void _trocar(int i) {
    if (!mounted) return;
    setState(() {
      _sub = i;
      _abertas.add(i);
    });
    // depois do quadro: este aviso pode chegar no meio da montagem da tela
    WidgetsBinding.instance.addPostFrameCallback((_) => mercadoNaCarteira.value = i == 0);
  }

  Widget _chip(int i, String rotulo, IconData icone) {
    final ativo = _sub == i;
    const ouro = Color(0xFFFFC233);
    return Expanded(
      child: GestureDetector(
        key: Key('mercado_sub_$i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _trocar(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: ativo ? const LinearGradient(colors: [Color(0xFF2E8BFF), Color(0xFF1356D8)]) : null,
            border: Border.all(color: ativo ? const Color(0xFF6CC8FF) : const Color(0x553FA2FF), width: 1.4),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icone, size: 18, color: ativo ? ouro : const Color(0xFF8FC4FF)),
            const SizedBox(width: 6),
            Text(rotulo, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: ativo ? Colors.white : const Color(0xFF8FC4FF))),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF0A1430),
      child: SafeArea(bottom: false, child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(children: [
            _chip(0, 'Carteira', Icons.account_balance_wallet_rounded),
            const SizedBox(width: 10),
            _chip(1, 'Análise', Icons.candlestick_chart_rounded),
          ]),
        ),
        Expanded(
          child: IndexedStack(index: _sub, children: [
            _abertas.contains(0) ? CarteiraTela(api: widget.api, cabecalho: true) : const SizedBox.shrink(),
            _abertas.contains(1) ? MercadoTela(api: widget.api) : const SizedBox.shrink(),
          ]),
        ),
      ])),
    );
  }
}
