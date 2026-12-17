import 'dart:math';

import 'package:flutter/material.dart';

import '../animacoes.dart' show Pressionavel;
import '../api.dart';
import '../setups.dart' show SetupCarta, BarraFragmentos;
import '../som.dart';
import 'cla_tema.dart';

/// Doação de fragmentos no clã (como os pedidos de cartas do Clash): cada membro pede fragmentos de uma carta que tem (1 pedido a cada 8 h)
/// e os outros doam, de 1 em 1, dos fragmentos que têm guardados. Os limites são do servidor (GET /clas/{id}/pedidos).
class ClaDoacoes extends StatefulWidget {
  const ClaDoacoes({super.key, required this.api, required this.clanId, this.nomes = const {}});
  final Api api;
  final String clanId;
  final Map<String, String> nomes;

  @override
  State<ClaDoacoes> createState() => _ClaDoacoesState();
}

class _ClaDoacoesState extends State<ClaDoacoes> {
  Map<String, dynamic>? _d;
  String? _erro;
  final _doando = <String>{};
  final _maisUm = <String, int>{};                         // "+1" que sobe no pedido depois de cada doação

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/clas/${widget.clanId}/pedidos');
      if (mounted) setState(() => (_d = r, _erro = null));
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  String _nome(String e) => widget.nomes[e] ?? e.split('@').first;
  List<Map<String, dynamic>> get _pedidos => ((_d?['pedidos'] as List?) ?? const []).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();

  Future<void> _doar(Map<String, dynamic> p) async {
    final id = p['id'] as String;
    if (_doando.contains(id)) return;
    setState(() => _doando.add(id));
    try {
      final r = await widget.api.post('/clas/${widget.clanId}/doar', {'para': p['de'], 'pedido': id});
      Som.tocar('moeda');
      if (mounted) setState(() => (_d = r, _maisUm[id] = (_maisUm[id] ?? 0) + 1));
    } catch (e) {
      Som.tocar('erro');
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _doando.remove(id));
    }
  }

  Future<void> _pedir() async {
    Map<String, dynamic> col;
    try {
      col = await widget.api.get('/setups');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
      return;
    }
    if (!mounted) return;
    final cartas = ((col['itens'] as List?) ?? const []).cast<Map>().map((m) => m.cast<String, dynamic>())
        .where((s) => ((s['nivel'] as num?) ?? 1) < ((s['nivel_max'] as num?) ?? 5)).toList()
      ..sort((a, b) => ((b['frag'] as num? ?? 0) / max(1, (b['custo'] as num? ?? 1))).compareTo((a['frag'] as num? ?? 0) / max(1, (a['custo'] as num? ?? 1))));
    final limites = ((_d?['limites'] as Map?) ?? const {}).cast<String, dynamic>();
    final escolhida = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: ClaCores.painel,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * .7,
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Qual carta você quer subir?', style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            const Text('O clã doa fragmentos dela para você.', style: TextStyle(color: ClaCores.texto2)),
            const SizedBox(height: 8),
            Expanded(
              child: cartas.isEmpty
                  ? const Center(child: Text('Todas as suas cartas já estão no nível máximo!', style: TextStyle(color: ClaCores.texto2)))
                  : LayoutBuilder(builder: (ctx, c) {
                      final w = (c.maxWidth - 24 - 3 * 8) / 4;
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: Wrap(spacing: 8, runSpacing: 12, children: [
                          for (final s in cartas)
                            Pressionavel(
                              aoTocar: () => Navigator.of(ctx).pop('${s['id']}'),
                              child: SizedBox(
                                key: Key('pedir_${s['id']}'),
                                width: w,
                                child: Column(children: [
                                  SetupCarta(setup: s, largura: w),
                                  const SizedBox(height: 3),
                                  Text('até ${limites[s['raridade']] ?? 1}', style: const TextStyle(color: ClaCores.ouroClaro, fontWeight: FontWeight.w800, fontSize: 11.5)),
                                ]),
                              ),
                            ),
                        ]),
                      );
                    }),
            ),
          ]),
        ),
      ),
    );
    if (escolhida == null || !mounted) return;
    try {
      final r = await widget.api.post('/clas/${widget.clanId}/pedidos', {'setup': escolhida});
      Som.tocar('ativar');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Doação de cartas',
        child: ClaEstado(
          carregando: _d == null && _erro == null,
          erro: _d == null ? _erro : null,
          aoTentar: _carregar,
          child: RefreshIndicator(onRefresh: _carregar, child: _corpo()),
        ),
      );

  Widget _corpo() {
    final d = _d ?? const {};
    final hoje = (d['doados_hoje'] as num?)?.toInt() ?? 0, maxDia = (d['doar_max_dia'] as num?)?.toInt() ?? 0;
    final espera = (d['pedir_em_h'] as num?)?.toDouble() ?? 0;
    final outros = _pedidos.where((p) => p['meu'] != true).toList();
    final meu = _pedidos.where((p) => p['meu'] == true).firstOrNull;
    return ListView(padding: const EdgeInsets.all(14), children: [
      ClaPainel(
        destaque: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.volunteer_activism_rounded, color: ClaCores.ouro, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Doados hoje: $hoje/$maxDia', key: const Key('doados_hoje'), style: const TextStyle(color: ClaCores.texto, fontWeight: FontWeight.w900, fontSize: 16)),
                Text('Você já doou ${d['doados'] ?? 0} · recebeu ${d['recebidos'] ?? 0}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12.5)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          ClaBotao(espera > 0 ? 'Novo pedido em ${max(1, espera.round())} h' : 'PEDIR FRAGMENTOS',
              key: const Key('pedir_frag'), icone: const Icon(Icons.back_hand_rounded, size: 20), aoPressionar: espera > 0 ? null : _pedir),
        ]),
      ),
      if (meu != null) ...[const ClaTitulo('Seu pedido'), _pedido(meu)],
      const ClaTitulo('Pedidos do clã'),
      if (outros.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('Ninguém pediu fragmentos agora. Peça os seus e chame o clã!', textAlign: TextAlign.center, style: TextStyle(color: ClaCores.texto2)),
        ),
      for (final p in outros) Padding(padding: const EdgeInsets.only(bottom: 10), child: _pedido(p)),
    ]);
  }

  Widget _pedido(Map<String, dynamic> p) => CartaoPedido(
        p: p,
        nome: _nome(p['de'] as String),
        doando: _doando.contains(p['id']),
        maisUm: _maisUm[p['id']],
        aoDoar: () => _doar(p),
      );
}

/// Um pedido de fragmentos (na tela de doações e dentro do chat do clã): a carta, a barra do que já chegou e o botão DOAR.
class CartaoPedido extends StatelessWidget {
  const CartaoPedido({super.key, required this.p, required this.nome, this.doando = false, this.maisUm, this.aoDoar, this.compacto = false});
  final Map<String, dynamic> p;
  final String nome;
  final bool doando;
  final int? maisUm;
  final VoidCallback? aoDoar;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final id = p['id'] as String;
    final rec = (p['rec'] as num?)?.toInt() ?? 0, mx = (p['max'] as num?)?.toInt() ?? 1, tenho = (p['tenho'] as num?)?.toInt() ?? 0;
    final cheio = rec >= mx, meu = p['meu'] == true;
    final carta = ((p['carta'] as Map?) ?? {'id': p['sid'], 'nome': p['nome'], 'raridade': p['raridade'], 'tipo': p['tipo']}).cast<String, dynamic>();
    final larg = compacto ? 54.0 : 74.0;
    return ClaPainel(
      key: Key('pedido_$id'),
      padding: EdgeInsets.all(compacto ? 8 : 10),
      child: Row(children: [
        SizedBox(width: larg, child: SetupCarta(setup: carta, largura: larg)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(meu ? 'Você pediu' : '$nome pede', style: const TextStyle(color: ClaCores.texto2, fontSize: 12.5, fontWeight: FontWeight.w700)),
            Text('${p['nome'] ?? p['sid']}', style: TextStyle(color: ClaCores.texto, fontWeight: FontWeight.w900, fontSize: compacto ? 14.5 : 16)),
            const SizedBox(height: 6),
            Stack(clipBehavior: Clip.none, children: [
              BarraFragmentos(frag: rec, custo: mx, de: max(0, rec - 1), altura: compacto ? 14 : 16),
              if (maisUm != null) Positioned(right: 0, top: -6, child: _MaisUm(key: ValueKey('${id}_$maisUm'))),
            ]),
            const SizedBox(height: 4),
            Text(cheio ? 'Pedido completo! 🎉' : (meu ? 'Esperando o clã doar…' : 'Você tem $tenho fragmento${tenho == 1 ? '' : 's'} desta carta'),
                style: TextStyle(color: cheio ? ClaCores.verde : ClaCores.texto2, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ),
        if (!meu && !cheio) ...[
          const SizedBox(width: 8),
          Pressionavel(
            aoTocar: tenho > 0 && !doando ? aoDoar : null,
            child: Container(
              key: Key('doar_$id'),
              width: compacto ? 66 : 76,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: tenho > 0 ? const [Color(0xFF3DDC84), Color(0xFF15924E)] : const [Color(0xFF4A5570), Color(0xFF2E3650)]),
                border: Border.all(color: tenho > 0 ? const Color(0xFFB4FFD3) : Colors.white24, width: 1.5),
                boxShadow: tenho > 0 ? const [BoxShadow(color: Color(0x553DDC84), blurRadius: 10)] : null,
              ),
              child: doando
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : const Text('DOAR', style: TextStyle(fontFamily: 'Baloo2', fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
          ),
        ],
      ]),
    );
  }
}

/// "+1" verde que sobe e some depois de cada doação.
class _MaisUm extends StatelessWidget {
  const _MaisUm({super.key});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (_, t, __) => Opacity(
          opacity: (1 - t).clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, -24 * t),
            child: const Text('+1', style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w800, color: ClaCores.verde, shadows: [Shadow(blurRadius: 4)])),
          ),
        ),
      );
}
