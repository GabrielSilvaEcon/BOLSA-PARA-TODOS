import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart' show Entrada, Pressionavel;
import 'api.dart';
import 'carta_setup.dart' show CartaGirando;
import 'emotes.dart' show emotesPartida, emoteGif;
import 'setups.dart' show SetupCarta, BarraFragmentos, escolherSetups, tipoCarta;
import 'som.dart';

/// Aba COLEÇÃO (menu de baixo): Deck (as 3 cartas equipadas), Cartas (todas, com nível e fragmentos, e as que faltam liberar) e Emotes.
class ColecaoTela extends StatefulWidget {
  const ColecaoTela({super.key, required this.api, this.abaInicial = 0});
  final Api api;
  final int abaInicial;

  @override
  State<ColecaoTela> createState() => _ColecaoTelaState();
}

const _fundo = Color(0xFF0B1B3E);
const _ouro = Color(0xFFFFC93C);
const _tipos = [('candle', 'Padrão de candle', Icons.candlestick_chart), ('estrategia', 'Estratégia', Icons.psychology_alt), ('indicador', 'Indicador', Icons.ssid_chart)];

class _ColecaoTelaState extends State<ColecaoTela> {
  late int _aba = widget.abaInicial;
  Map<String, dynamic>? _d;
  String? _erro;
  String _filtro = 'todas';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/setups');
      if (mounted) setState(() => (_d = r, _erro = null));
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não foi possível carregar sua coleção agora.');
    }
  }

  List<Map<String, dynamic>> get _itens => ((_d?['itens'] as List?) ?? const []).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();
  List<Map<String, dynamic>> get _bloq => ((_d?['bloqueados'] as List?) ?? const []).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fundo,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const SizedBox(height: 8),
          _abas(),
          Expanded(
            child: _d == null
                ? Center(child: _erro == null ? const CircularProgressIndicator() : _falha())
                : RefreshIndicator(onRefresh: _carregar, child: [_deck, _cartas, _emotes][_aba]()),
          ),
        ]),
      ),
    );
  }

  Widget _falha() => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_erro!, style: const TextStyle(color: Colors.white)),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
      ]);

  // ---- abas do topo, como as do Clash: a aberta em laranja/dourado, as outras em roxo escuro
  Widget _abas() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          for (final (i, nome) in const ['Deck', 'Cartas', 'Emotes'].indexed)
            Expanded(
              child: GestureDetector(
                key: Key('aba_colecao_$i'),
                onTap: () {
                  Som.tocar('toque');
                  setState(() => _aba = i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(18), bottom: Radius.circular(8)),
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: _aba == i ? const [Color(0xFFFFB347), Color(0xFFE0751E)] : const [Color(0xFF3A2D6B), Color(0xFF261C4D)]),
                    border: Border.all(color: _aba == i ? _ouro : const Color(0xFF4A3D85), width: 2),
                    boxShadow: _aba == i ? const [BoxShadow(color: Color(0x66FFB347), blurRadius: 12)] : null,
                  ),
                  child: Text(nome,
                      style: TextStyle(
                          fontFamily: 'Baloo2',
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _aba == i ? Colors.white : const Color(0xFFB9AEE8),
                          shadows: const [Shadow(color: Color(0xAA000000), offset: Offset(0, 2), blurRadius: 2)])),
                ),
              ),
            ),
        ]),
      );

  Widget _cabecalho(String titulo, String sub, {Widget? acao}) => Container(
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(color: const Color(0xFF14284F), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF2B4C8A))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
              Text(sub, style: const TextStyle(color: Color(0xFFFF8AE2), fontWeight: FontWeight.w800)),
            ]),
          ),
          if (acao != null) acao,
        ]),
      );

  Widget _secao(String t, {Color cor = Colors.white}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(children: [
          const Expanded(child: Divider(color: Color(0x334FA8FF), thickness: 2)),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(t, style: TextStyle(fontFamily: 'Baloo2', fontSize: 20, fontWeight: FontWeight.w800, color: cor))),
          const Expanded(child: Divider(color: Color(0x334FA8FF), thickness: 2)),
        ]),
      );

  // ---- DECK: as 3 cartas que vão para a partida (1 de cada tipo)
  Widget _deck() {
    final eq = {for (final s in _itens.where((x) => x['equipado'] == true)) tipoCarta(s): s};
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      _cabecalho('Seu deck', '${eq.length} de 3 cartas equipadas'),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Text('Leve 1 padrão de candle, 1 estratégia e 1 indicador. Eles avisam sozinhos na partida quando dão sinal.',
            textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFCFE3FF), height: 1.3)),
      ),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (ctx, c) {
        final w = min(140.0, (c.maxWidth - 48) / 3);
        return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, (tipo, nome, icone)) in _tipos.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Entrada(
                ordem: i,
                child: Column(children: [
                  SizedBox(
                    width: w,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(icone, size: 16, color: _ouro),
                        const SizedBox(width: 4),
                        Text(nome.split(' ').first, style: const TextStyle(color: _ouro, fontWeight: FontWeight.w900)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 6),
                  eq[tipo] == null ? _vazio(w, key: Key('deck_vazio_$tipo')) : _carta(eq[tipo]!, w, key: Key('deck_$tipo')),
                ]),
              ),
            ),
        ]);
      }),
      const SizedBox(height: 18),
      Center(
        child: Pressionavel(
          aoTocar: () => escolherSetups(context, widget.api, inicial: _d, aoMudar: (r) => setState(() => _d = r)),
          child: Container(
            key: const Key('trocar_deck'),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3DDC84), Color(0xFF15924E)]),
              border: Border.all(color: const Color(0xFFB4FFD3), width: 2),
              boxShadow: const [BoxShadow(color: Color(0x553DDC84), blurRadius: 14)],
            ),
            child: const Text('TROCAR CARTAS', style: TextStyle(fontFamily: 'Baloo2', fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ),
    ]);
  }

  Widget _vazio(double w, {Key? key}) => Container(
        key: key,
        width: w,
        height: w * 1.45,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: const Color(0x2214284F), border: Border.all(color: const Color(0xFF2B4C8A), width: 2)),
        child: const Icon(Icons.add_rounded, color: Color(0xFF4FA8FF), size: 40),
      );

  // ---- CARTAS: a coleção inteira, com o nível e a barra para o próximo
  Widget _cartas() {
    bool passa(Map s) => _filtro == 'todas' || tipoCarta(s) == _filtro;
    final tem = _itens.where(passa).toList()..sort((a, b) => ((b['nivel'] as num?) ?? 1).compareTo((a['nivel'] as num?) ?? 1));
    final faltam = _bloq.where(passa).toList();
    final total = ((_d?['total'] as num?) ?? (_itens.length + _bloq.length)).toInt();
    return LayoutBuilder(builder: (ctx, c) {
      final col = c.maxWidth >= 560 ? 4 : 3;
      final w = (c.maxWidth - 24 - (col - 1) * 10) / col;
      Widget grade(List<Map<String, dynamic>> l, Widget Function(Map<String, dynamic>, double) f) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 10, runSpacing: 14, children: [for (final (i, s) in l.indexed) Entrada(ordem: i, child: f(s, w))]),
          );
      return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _cabecalho('Coleção de cartas', 'Na coleção: ${_itens.length}/$total'),
        SizedBox(
          height: 44,
          child: SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: Row(children: [
            for (final (id, nome) in const [('todas', 'Todas'), ('candle', 'Candles'), ('estrategia', 'Estratégias'), ('indicador', 'Indicadores')])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: Key('filtro_$id'),
                  label: Text(nome),
                  selected: _filtro == id,
                  onSelected: (_) => setState(() => _filtro = id),
                  selectedColor: _ouro,
                  labelStyle: TextStyle(fontWeight: FontWeight.w800, color: _filtro == id ? const Color(0xFF2A1A00) : Colors.white),
                  backgroundColor: const Color(0xFF14284F),
                  showCheckmark: false,
                ),
              ),
          ])),
        ),
        if (tem.isNotEmpty) ...[_secao('Encontradas'), grade(tem, (s, w) => _carta(s, w))],
        if (faltam.isNotEmpty) ...[_secao('Para liberar', cor: const Color(0xFFFF8AE2)), grade(faltam, _bloqueada)],
      ]);
    });
  }

  /// Uma carta da coleção: selo hexagonal com o nível, a carta e, embaixo, a barra de fragmentos para o próximo nível (ou "Máx.").
  Widget _carta(Map<String, dynamic> s, double w, {Key? key}) {
    final nv = ((s['nivel'] as num?) ?? 1).toInt(), mx = ((s['nivel_max'] as num?) ?? 5).toInt();
    final frag = ((s['frag'] as num?) ?? 0).toInt(), custo = ((s['custo'] as num?) ?? 0).toInt();
    final pronto = nv < mx && custo > 0 && frag >= custo;
    return Pressionavel(
      aoTocar: () => _abrir(s),
      child: SizedBox(
        key: key ?? Key('carta_${s['id']}'),
        width: w,
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: s['equipado'] == true ? const Color(0xFF2EE59D) : _ouro, width: 2.5),
                boxShadow: [BoxShadow(color: (s['equipado'] == true ? const Color(0xFF2EE59D) : _ouro).withValues(alpha: .35), blurRadius: 10)],
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(10), child: SetupCarta(setup: s, largura: w - 5)),
            ),
            Positioned(left: -6, top: -6, child: _selo(nv)),
            if (s['equipado'] == true)
              Positioned(
                right: 4,
                top: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFF2EE59D), borderRadius: BorderRadius.circular(8)),
                  child: const Text('DECK', style: TextStyle(color: Color(0xFF04281A), fontWeight: FontWeight.w900, fontSize: 10)),
                ),
              ),
          ]),
          const SizedBox(height: 4),
          Text('${s['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
          const SizedBox(height: 3),
          Container(
            width: w,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8E6BFF), Color(0xFF5A3FC8)]),
            ),
            child: nv >= mx || custo <= 0
                ? const Text('Máx.', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w800, color: Colors.white, fontSize: 16, height: 1.1))
                : Row(children: [
                    if (pronto) const Icon(Icons.arrow_upward_rounded, color: Color(0xFF3DDC84), size: 16),
                    Expanded(child: BarraFragmentos(frag: frag, custo: custo, de: frag, altura: 14)),
                  ]),
          ),
        ]),
      ),
    );
  }

  Widget _selo(int nv) => Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: const ShapeDecoration(
          shape: StarBorder.polygon(sides: 6, pointRounding: .3),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFC07BFF), Color(0xFF6A2FC8)]),
          shadows: [BoxShadow(color: Color(0x99000000), blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Text('$nv', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
      );

  Widget _bloqueada(Map<String, dynamic> b, double w) {
    final aberto = b['aberto'] == true;
    final frag = ((b['frag'] as num?) ?? 0).toInt(), custo = ((b['custo'] as num?) ?? 1).toInt();
    return SizedBox(
      key: Key('bloq_col_${b['id']}'),
      width: w,
      child: Column(children: [
        Stack(alignment: Alignment.center, children: [
          ColorFiltered(
            colorFilter: const ColorFilter.matrix([.3, .3, .3, 0, 0, .3, .3, .3, 0, 0, .3, .3, .3, 0, 0, 0, 0, 0, .8, 0]),
            child: ClipRRect(borderRadius: BorderRadius.circular(10), child: SetupCarta(setup: b, largura: w)),
          ),
          if (!aberto) const Icon(Icons.lock_rounded, color: Colors.white, size: 34),
        ]),
        const SizedBox(height: 4),
        Text('${b['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w900, fontSize: 13)),
        const SizedBox(height: 3),
        aberto
            ? BarraFragmentos(frag: frag, custo: custo, de: frag, altura: 14)
            : Text('Liga ${b['liga_nome'] ?? ''}', style: const TextStyle(color: Color(0xFFFF8AE2), fontWeight: FontWeight.w800, fontSize: 12)),
      ]),
    );
  }

  /// Bônus de nível: as operações abertas pelo sinal desta carta ganham nível × 1% a mais (ou perdem nível × 1% a menos).
  Widget _bonusNivel(int nv, int mx) => Container(
        key: const Key('bonus_nivel'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x33FFD76A), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFFD76A))),
        child: Column(children: [
          Text('Nível $nv · +$nv% nos ganhos · −$nv% nas perdas',
              textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, fontSize: 13)),
          Text(nv < mx ? 'Vale nas operações que entram pelo sinal desta carta. No nível ${nv + 1}: ${nv + 1}%.' : 'Vale nas operações que entram pelo sinal desta carta. Nível máximo!',
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
        ]),
      );

  /// Toque numa carta: ela gira (frente e verso) e dá para colocar no deck.
  Future<void> _abrir(Map<String, dynamic> s) async {
    await showDialog<void>(
      context: context,
      barrierColor: const Color(0xE6030A1C),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CartaGirando(setup: s, largura: min(320.0, MediaQuery.of(ctx).size.width - 64)),
          const SizedBox(height: 8),
          if (s['nivel'] != null) _bonusNivel(((s['nivel'] as num?) ?? 1).toInt(), ((s['nivel_max'] as num?) ?? 5).toInt()),
          const SizedBox(height: 6),
          const Text('Toque na carta para ver o verso', style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 8),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (s['equipado'] != true)
              FilledButton(
                key: const Key('usar_carta'),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  try {
                    final r = await widget.api.post('/setups/equipar', {'id': '${s['id']}'});
                    if (mounted) setState(() => _d = r.containsKey('itens') ? r : _d);
                    await _carregar();
                  } catch (_) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível colocar no deck agora.')));
                  }
                },
                child: const Text('COLOCAR NO DECK'),
              ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Fechar')),
          ]),
        ]),
      ),
    );
  }

  // ---- EMOTES: os do duelo online
  Widget _emotes() => LayoutBuilder(builder: (ctx, c) {
        final col = c.maxWidth >= 560 ? 6 : 4;
        final w = (c.maxWidth - 24 - (col - 1) * 10) / col;
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          _cabecalho('Emotes', 'Na coleção: ${emotesPartida.length}/${emotesPartida.length}'),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Text('Mande no duelo online pelo botão de emotes da mesa.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFCFE3FF))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(spacing: 10, runSpacing: 12, children: [
              for (final (i, e) in emotesPartida.entries.indexed)
                Entrada(
                  ordem: i,
                  child: Container(
                    key: Key('emote_${e.key}'),
                    width: w,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: const Color(0xFF14284F), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF2B4C8A), width: 2)),
                    child: Column(children: [
                      AspectRatio(aspectRatio: 1, child: Image.asset(emoteGif(e.key), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.emoji_emotions, color: _ouro))),
                      Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]);
      });
}
