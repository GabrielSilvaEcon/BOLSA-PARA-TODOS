import 'navegacao.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'main.dart' show FundoApp;

/// Versão para a Google Play (`--dart-define=VERSAO_PLAY=true`): sem compra por fora da loja (regra de pagamentos da Play).
const bool versaoPlay = bool.fromEnvironment('VERSAO_PLAY');

/// Planos: o plano da pessoa e o que cada um libera no jogo. Ainda não há compra pelo app.
class PlanosTela extends StatefulWidget {
  const PlanosTela({super.key, required this.api});
  final Api api;

  @override
  State<PlanosTela> createState() => _PlanosTelaState();
}

class _PlanosTelaState extends State<PlanosTela> with WidgetsBindingObserver {
  Map? _d;
  String? _erro;
  bool _pagando = false;       // abriu a página do Mercado Pago: ao voltar para o app, confere o pagamento
  bool _ocupado = false;

  static const _azul = Color(0xFF3FA2FF);
  static const _lila = Color(0xFFB7CCFF);
  static const _cor = {'gratuito': Color(0xFF3FA2FF), 'plus': Color(0xFFB46BFF), 'premium': Color(0xFFF2B84B)};
  static const _icone = {'gratuito': Icons.person_rounded, 'plus': Icons.star_rounded, 'premium': Icons.workspace_premium_rounded};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _carregar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _pagando) _verificar();
  }

  /// Cria a cobrança no servidor e abre a página segura do Mercado Pago (Pix ou cartão).
  Future<void> _assinar(String plano, String periodo) async {
    if (_ocupado || versaoPlay) return;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post('/planos/assinar', {'plano': plano, 'periodo': periodo});
      final link = Uri.tryParse('${r['link'] ?? ''}');
      if (link == null || !link.isScheme('https')) throw Exception('link');
      _pagando = true;
      await launchUrl(link, mode: LaunchMode.externalApplication);
    } catch (e) {
      _aviso('Não consegui abrir o pagamento agora. Tente de novo.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Voltou do pagamento (ou tocou em "Já paguei"): pergunta ao servidor, que confere no Mercado Pago e libera o plano.
  Future<void> _verificar() async {
    try {
      final r = await widget.api.post('/planos/verificar', const {});
      final lib = (r['liberadas'] as List?) ?? const [];
      if (lib.isNotEmpty) {
        _pagando = false;
        saldoMudou.value++; // TC e plano novos no topo
        _aviso('Pagamento aprovado! Seu plano já está ativo.');
        await _carregar();
      } else {
        _aviso('Ainda não vi o pagamento. Se você pagou com Pix, ele pode levar alguns minutos.');
      }
    } catch (_) {
      _aviso('Não consegui conferir o pagamento agora. Tente de novo em instantes.');
    }
  }

  void _aviso(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  String _brl(num v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  Widget _botaoCompra(String rot, VoidCallback? f, Color cor) => Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: cor, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 10)),
          onPressed: f,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(rot, style: const TextStyle(fontWeight: FontWeight.w900))),
        ),
      );

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/planos');
      if (mounted) setState(() => _d = r);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não consegui carregar os planos agora.');
    }
  }

  static const _ilus = {'gratuito': 'assets/planos/gratuito.webp', 'plus': 'assets/planos/plus.webp', 'premium': 'assets/planos/premium.webp'};

  /// Faixa do nome do plano (ícone + nome em itálico), na cor do plano.
  Widget _faixa(String id, String nome, Color cor) => Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 18, 6),
        decoration: ShapeDecoration(
          gradient: LinearGradient(colors: [Color.lerp(cor, Colors.black, .25)!, Color.lerp(cor, const Color(0xFF0A1838), .75)!]),
          shape: BeveledRectangleBorder(borderRadius: const BorderRadius.only(topRight: Radius.circular(14), bottomLeft: Radius.circular(6)), side: BorderSide(color: cor, width: 1.4)),
          shadows: [BoxShadow(color: cor.withValues(alpha: .45), blurRadius: 10)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(_icone[id] ?? Icons.star_rounded, color: id == 'premium' ? const Color(0xFFFFD76A) : Colors.white, size: 24),
          const SizedBox(width: 8),
          Text(nome, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white, shadows: [Shadow(blurRadius: 4)])),
        ]),
      );

  Widget _pilula(Widget filho, Color cor) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: ShapeDecoration(
          color: const Color(0xCC0A1838),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: cor, width: 1.4)),
          shadows: [BoxShadow(color: cor.withValues(alpha: .35), blurRadius: 8)],
        ),
        child: filho,
      );

  Widget _plano(Map p, String meu) {
    final id = '${p['id']}';
    final cor = _cor[id] ?? _azul;
    final atual = id == meu;
    final rec = ((p['recursos'] as List?) ?? const []).cast<Map>();
    final preco = p['preco'] is num ? (p['preco'] as num).toStringAsFixed(2).replaceAll('.', ',') : '';
    final ilus = _ilus[id];
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: ShapeDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, const Color(0xFF0A1838), .82)!, const Color(0xF0081430)]),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cor, width: 2)),
        shadows: [BoxShadow(color: cor.withValues(alpha: atual ? .6 : .35), blurRadius: 16)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _faixa(id, '${p['rotulo']}', cor))),
          const SizedBox(width: 8),
          if (atual)
            _pilula(const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF3FA2FF)),
              SizedBox(width: 5),
              Text('Seu plano', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white)),
            ]), _azul)
          else if (preco.isNotEmpty)
            _pilula(Text.rich(TextSpan(children: [
              const TextSpan(text: 'R\$ ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              TextSpan(text: preco, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFD76A))),
              const TextSpan(text: '/mês', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
            ]), style: const TextStyle(color: Colors.white, fontStyle: FontStyle.italic)), cor),
        ]),
        if (id == 'gratuito')
          const Padding(padding: EdgeInsets.only(top: 6, left: 6), child: Text('Grátis para sempre', style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: _lila))),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (ilus != null) Expanded(flex: 4, child: Image.asset(ilus, fit: BoxFit.contain, height: 120)),
          if (ilus != null) Container(width: 1, height: 120, margin: const EdgeInsets.symmetric(horizontal: 8), color: cor.withValues(alpha: .35)),
          Expanded(
            flex: 7,
            child: Column(children: [
              for (final (i, r) in rec.indexed)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: i < rec.length - 1 ? const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x223FA2FF)))) : null,
                  child: Row(children: [
                    Icon((r['valor'] as num? ?? 0) > 0 ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        size: 18, color: (r['valor'] as num? ?? 0) > 0 ? const Color(0xFF2BE36A) : const Color(0xFF6B7BA8)),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${r['rotulo']}', style: const TextStyle(fontSize: 12, color: Colors.white))),
                    Text((r['valor'] as num? ?? 0) > 0 ? '${r['valor']}' : '—', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                  ]),
                ),
            ]),
          ),
        ]),
        if (!atual && id != 'gratuito' && !versaoPlay && _d?['pagamento'] == true && p['periodos'] is Map && ((p['periodos'] as Map)['mensal'] as num? ?? 0) > 0) ...[
          const SizedBox(height: 10),
          Row(children: [
            _botaoCompra('Mensal · ${_brl((p['periodos'] as Map)['mensal'] as num)}', _ocupado ? null : () => _assinar(id, 'mensal'), cor),
            const SizedBox(width: 8),
            _botaoCompra('Anual · ${_brl((p['periodos'] as Map)['anual'] as num? ?? 0)}', _ocupado ? null : () => _assinar(id, 'anual'), cor),
          ]),
          if (_pagando)
            TextButton(onPressed: _verificar, child: const Text('Já paguei: conferir pagamento', style: TextStyle(fontWeight: FontWeight.w900))),
        ] else if (!atual && id != 'gratuito') ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A5878), Color(0xFF2A3550)]),
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0x88B7CCFF))),
            ),
            child: const Text('Assinatura em breve', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: _lila)),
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
        const Row(children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFFF2B84B), size: 20),
          SizedBox(width: 8),
          Expanded(child: Text('Duelos, clãs, trilhas e a loja continuam iguais para todos os planos.', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Color(0xFF8FA6D8)))),
        ]),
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
          centerTitle: true,
          title: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/planos/coroa.webp', height: 40),
            const SizedBox(width: 10),
            const Text('Planos', style: TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, fontSize: 32, color: Color(0xFFFFD76A), shadows: [Shadow(color: Color(0xFF7A4A00), offset: Offset(0, 2), blurRadius: 2)])),
          ]),
        ),
        body: _corpo(),
      ),
    );
  }
}
