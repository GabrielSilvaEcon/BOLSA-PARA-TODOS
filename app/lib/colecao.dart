import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart' show Entrada, Pressionavel;
import 'api.dart';
import 'carta_setup.dart' show CartaGirando, proporcaoCartaSetup;
import 'emotes.dart' show emotesPartida, emoteGif;
import 'setups.dart' show SetupCarta, BarraFragmentos, tipoCarta;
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

class _ColecaoTelaState extends State<ColecaoTela> with TickerProviderStateMixin {
  late int _aba = widget.abaInicial;
  Map<String, dynamic>? _d;
  String? _erro;
  String _filtro = 'todas';
  String _ordem = 'nivel';
  String? _sel;                                                   // carta tocada na aba Deck (mostra Usar/Detalhes/Remover)
  final _slot = {for (var i = 0; i < 3; i++) 's$i': GlobalKey()};
  final _chaveCarta = <String, GlobalKey>{};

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
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 6, 40, 4),
            child: Image.asset('assets/cartas/titulo_colecao.webp', key: const Key('titulo_colecao'), height: 54, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(height: 8)),
          ),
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
                  setState(() => (_aba = i, _sel = null));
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
              FittedBox(fit: BoxFit.scaleDown, child: Text(titulo, maxLines: 1, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1))),
              FittedBox(fit: BoxFit.scaleDown, child: Text(sub, maxLines: 1, style: const TextStyle(color: Color(0xFFFF8AE2), fontWeight: FontWeight.w800))),
            ]),
          ),
          if (acao != null) acao,
        ]),
      );

  Widget _secao(String t, {Color cor = Colors.white, String? extra}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(children: [
          const Expanded(child: Divider(color: Color(0x334FA8FF), thickness: 2)),
          Flexible(
              flex: 4,
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: TextStyle(fontFamily: 'Baloo2', fontSize: 20, fontWeight: FontWeight.w800, color: cor))))),
          if (extra != null)
            Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              decoration: BoxDecoration(color: cor.withValues(alpha: .18), borderRadius: BorderRadius.circular(10)),
              child: Text(extra, style: TextStyle(color: cor, fontWeight: FontWeight.w900, fontSize: 13)),
            ),
          const Expanded(child: Divider(color: Color(0x334FA8FF), thickness: 2)),
        ]),
      );

  /// As cartas do deck em espaços 's0'..'s2', na ordem em que foram equipadas (qualquer tipo).
  Map<String, Map<String, dynamic>> _equipadas() {
    final eqs = _itens.where((x) => x['equipado'] == true).toList();
    final ordem = ((_d?['equipados'] as List?) ?? const []).map((e) => '$e').toList();
    eqs.sort((a, b) => (ordem.indexOf('${a['id']}') < 0 ? 99 : ordem.indexOf('${a['id']}')).compareTo(ordem.indexOf('${b['id']}') < 0 ? 99 : ordem.indexOf('${b['id']}')));
    return {for (final (i, s) in eqs.take(3).indexed) 's$i': s};
  }

  /// Onde a carta nova entra: no primeiro espaço vazio; com o deck cheio, no lugar da mais antiga (o servidor faz o mesmo).
  String _destino(Map<String, Map<String, dynamic>> eq) => [for (var i = 0; i < 3; i++) 's$i'].firstWhere((k) => eq[k] == null, orElse: () => 's0');

  // ---- DECK: as 3 cartas que vão para a partida (de qualquer tipo), como no Clash: decks 1/2/3, resumo e a coleção logo embaixo para trocar
  Widget _deck() {
    final eq = _equipadas();
    final fora = _itens.where((x) => x['equipado'] != true).toList()..sort((a, b) => _nv(b).compareTo(_nv(a)));
    final ativo = ((_d?['deck_ativo'] as num?) ?? 0).toInt();
    final nDecks = ((_d?['decks'] as List?)?.length ?? 1).clamp(1, 3);
    final selFora = _sel != null && fora.any((x) => x['id'] == _sel);
    return LayoutBuilder(builder: (ctx, c) {
      // deck fixo no alto (como no Clash): as 3 cartas ficam paradas e só a coleção rola embaixo. Em tela baixa, rola tudo junto.
      final fixo = c.maxHeight >= 600;
      final w = fixo ? min(104.0, (c.maxWidth - 48) / 3) : min(140.0, (c.maxWidth - 48) / 3);
      final col = c.maxWidth >= 560 ? 6 : 4;
      final wc = (c.maxWidth - 24 - (col - 1) * 8) / col;
      final topo = <Widget>[
        _cabecalho('Seu deck', '${eq.length} de 3 cartas equipadas',
            acao: Row(mainAxisSize: MainAxisSize.min, children: [
              _botaoSugestao(eq),
              if (nDecks >= 2)
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Pressionavel(
                      aoTocar: i == ativo ? null : () => _trocarDeck(i),
                      child: AnimatedContainer(
                        key: Key('deck_n_$i'),
                        duration: const Duration(milliseconds: 180),
                        width: 30,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: i == ativo ? const [Color(0xFFFFB347), Color(0xFFE0751E)] : const [Color(0xFF3A2D6B), Color(0xFF261C4D)]),
                          border: Border.all(color: i == ativo ? _ouro : const Color(0xFF4A3D85), width: 2),
                        ),
                        child: Text('${i + 1}',
                            style: TextStyle(fontFamily: 'Baloo2', fontSize: 18, fontWeight: FontWeight.w800, color: i == ativo ? Colors.white : const Color(0xFFB9AEE8))),
                      ),
                    ),
                  ),
            ])),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < 3; i++)
            for (final slot in ['s$i'])
            for (final (nome, icone) in [_rotuloSlot(eq[slot])])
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
                  const SizedBox(height: 4),
                  KeyedSubtree(
                    key: _slot[slot],
                    child: _AlvoPulsando(
                      ativo: selFora && _destino(eq) == slot,
                      child: eq[slot] == null ? _vazio(w, key: Key('deck_vazio_$i')) : _cartaTroca(eq[slot]!, w, noDeck: true, key: Key('deck_$i')),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
        _resumo(eq.values.toList()),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
                selFora
                    ? (eq.length >= 3 ? 'Toque em USAR: ela entra no lugar da carta que pisca.' : 'Toque em USAR: ela entra no espaço vazio.')
                    : 'Leve 3 cartas, de qualquer tipo. Toque numa carta para ver, trocar ou remover.',
                key: ValueKey(selFora),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: selFora ? _ouro : const Color(0xFFCFE3FF), height: 1.25, fontWeight: selFora ? FontWeight.w800 : FontWeight.w600)),
          ),
        ),
      ];
      final colecao = <Widget>[
        if (fora.isNotEmpty) ...[
          _secao('Coleção'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 8, runSpacing: 12, children: [for (final (i, s) in fora.indexed) Entrada(ordem: i, child: _cartaTroca(s, wc))]),
          ),
        ],
      ];
      if (!fixo) return ListView(padding: const EdgeInsets.only(bottom: 24), children: [...topo, ...colecao]);
      return Column(children: [
        Container(
          key: const Key('deck_fixo'),
          padding: const EdgeInsets.only(bottom: 6),
          decoration: const BoxDecoration(
            color: _fundo,
            boxShadow: [BoxShadow(color: Color(0xAA000000), blurRadius: 10, offset: Offset(0, 4))],
          ),
          child: Column(children: topo),
        ),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: colecao)),
      ]);
    });
  }

  /// Rótulo em cima de cada espaço do deck: o tipo da carta que está nele.
  (String, IconData) _rotuloSlot(Map<String, dynamic>? s) {
    if (s == null) return ('Vazio', Icons.add_rounded);
    final t = _tipos.firstWhere((x) => x.$1 == tipoCarta(s), orElse: () => _tipos.first);
    return (t.$2, t.$3);
  }

  /// As 3 melhores cartas, de qualquer tipo: maior nível e, no empate, a de mais acertos.
  Map<String, Map<String, dynamic>> _sugestao() {
    double acerto(Map s) {
      final e = (s['estatisticas'] as Map?) ?? const {};
      final c = ((e['com_resultado'] as num?) ?? 0).toDouble();
      return c == 0 ? 0 : ((e['vitorias'] as num?) ?? 0) / c;
    }
    int cmp(Map a, Map b) {
      var r = _nv(b).compareTo(_nv(a));
      if (r == 0) r = acerto(b).compareTo(acerto(a));
      return r != 0 ? r : '${a['nome']}'.compareTo('${b['nome']}');
    }
    final todas = [..._itens]..sort(cmp);
    return {for (final (i, s) in todas.take(3).indexed) 's$i': s};
  }

  bool _sugerindo = false;

  /// Botão SUGESTÃO: monta o deck sozinho com as melhores cartas (cada uma voa para o seu lugar).
  Widget _botaoSugestao(Map<String, Map<String, dynamic>> eq) {
    final sug = _sugestao();
    final pronto = sug.values.every((x) => eq.values.any((e) => e['id'] == x['id']));
    return Pressionavel(
      aoTocar: pronto || _sugerindo ? null : () => _aplicarSugestao(sug, eq),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: pronto ? .45 : 1,
        child: Container(
          key: const Key('sugestao'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3DDC84), Color(0xFF15924E)]),
            border: Border.all(color: const Color(0xFFB4FFD3)),
            boxShadow: pronto ? null : const [BoxShadow(color: Color(0x663DDC84), blurRadius: 10)],
          ),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 16),
            SizedBox(width: 4),
            Text('Sugestão', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  Future<void> _aplicarSugestao(Map<String, Map<String, dynamic>> sug, Map<String, Map<String, dynamic>> eq) async {
    setState(() => (_sugerindo = true, _sel = null));
    Som.tocar('ativar');
    try {
      // tira primeiro as que não estão na sugestão, para as novas caírem nos espaços livres
      for (final e in eq.values.where((e) => !sug.values.any((x) => x['id'] == e['id'])).toList()) {
        final r = await widget.api.post('/setups/desequipar', {'id': '${e['id']}'});
        if (mounted && r.containsKey('itens')) setState(() => _d = r);
      }
      for (final s in sug.values) {
        final agora = _equipadas();
        if (agora.values.any((e) => e['id'] == s['id'])) continue;
        final envio = widget.api.post('/setups/equipar', {'id': '${s['id']}'});
        await _voar(_chaveCarta['${s['id']}'], _slot[_destino(agora)], s);
        final r = await envio;
        if (mounted && r.containsKey('itens')) setState(() => _d = r);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível montar o deck agora.')));
    } finally {
      if (mounted) setState(() => _sugerindo = false);
    }
  }

  static int _nv(Map s) => ((s['nivel'] as num?) ?? 1).toInt();

  /// Resumo do deck (como o elixir médio do Clash): bônus total dos níveis e acerto médio das cartas equipadas.
  Widget _resumo(List<Map<String, dynamic>> eq) {
    final bonus = eq.fold<int>(0, (a, s) => a + _nv(s));
    var vit = 0, com = 0;
    for (final s in eq) {
      final e = (s['estatisticas'] as Map?) ?? const {};
      vit += ((e['vitorias'] as num?) ?? 0).toInt();
      com += ((e['com_resultado'] as num?) ?? 0).toInt();
    }
    Widget chip(Key k, IconData ic, String rotulo, String valor, Color cor) => Expanded(
          child: Container(
            key: k,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFF14284F), borderRadius: BorderRadius.circular(14), border: Border.all(color: cor.withValues(alpha: .6), width: 1.5)),
            child: Row(children: [
              Icon(ic, color: cor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(rotulo, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  Text(valor, style: TextStyle(fontFamily: 'Nunito', color: cor, fontSize: 18, fontWeight: FontWeight.w900, height: 1.1)),
                ]),
              ),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(children: [
        chip(const Key('resumo_bonus'), Icons.bolt_rounded, 'Bônus total', '+$bonus%', _ouro),
        chip(const Key('resumo_acerto'), Icons.gps_fixed_rounded, 'Acerto médio', com == 0 ? '—' : '${(100 * vit / com).round()}%',
            com == 0 ? Colors.white54 : (vit * 2 >= com ? const Color(0xFF3DDC84) : const Color(0xFFFF6B6B))),
      ]),
    );
  }

  /// Carta da aba Deck: toque seleciona e mostra os botões (no deck: Detalhes/Remover; na coleção: Usar/Detalhes).
  Widget _cartaTroca(Map<String, dynamic> s, double w, {bool noDeck = false, Key? key}) {
    final id = '${s['id']}';
    final sel = _sel == id;
    final chave = _chaveCarta.putIfAbsent(id, GlobalKey.new);
    Widget botao(String k, String t, List<Color> cores, VoidCallback f) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Pressionavel(
            aoTocar: f,
            child: Container(
              key: Key(k),
              width: w,
              padding: const EdgeInsets.symmetric(vertical: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores),
                  border: Border.all(color: Colors.white.withValues(alpha: .5))),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: const TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w800, color: Colors.white, fontSize: 15, height: 1.1))),
            ),
          ),
        );
    const verde = [Color(0xFF3DDC84), Color(0xFF15924E)], azul = [Color(0xFF4FA8FF), Color(0xFF2560C8)], vermelho = [Color(0xFFFF6B6B), Color(0xFFC0392B)];
    return SizedBox(
      key: key ?? Key('troca_$id'),
      width: w,
      child: Column(children: [
        Pressionavel(
          aoTocar: () {
            Som.tocar('toque');
            setState(() => _sel = sel ? null : id);
          },
          child: AnimatedScale(
            scale: sel ? 1.06 : 1,
            duration: const Duration(milliseconds: 160),
            child: Container(
              key: chave,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [if (sel) BoxShadow(color: _ouro.withValues(alpha: .8), blurRadius: 16, spreadRadius: 1)],
              ),
              child: SetupCarta(setup: s, largura: w),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 160),
          child: !sel
              ? (noDeck ? const SizedBox(width: double.infinity) : _barraNivel(s, w))
              : Column(children: [
                  if (noDeck) ...[
                    botao('det_$id', 'Detalhes', azul, () => _abrir(s)),
                    botao('rem_$id', 'Remover', vermelho, () => _remover(s)),
                  ] else ...[
                    botao('usar_$id', 'Usar', verde, () => _usar(s)),
                    botao('det_$id', 'Detalhes', azul, () => _abrir(s)),
                  ],
                ]),
        ),
      ]),
    );
  }

  Future<void> _usar(Map<String, dynamic> s) async {
    final id = '${s['id']}';
    setState(() => _sel = null);
    Som.tocar('ativar');
    final envio = widget.api.post('/setups/equipar', {'id': id});
    await _voar(_chaveCarta[id], _slot[_destino(_equipadas())], s);
    try {
      final r = await envio;
      if (mounted && r.containsKey('itens')) setState(() => _d = r);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível colocar no deck agora.')));
    }
  }

  Future<void> _remover(Map<String, dynamic> s) async {
    setState(() => _sel = null);
    try {
      final r = await widget.api.post('/setups/desequipar', {'id': '${s['id']}'});
      if (mounted && r.containsKey('itens')) setState(() => _d = r);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível remover agora.')));
    }
  }

  Future<void> _trocarDeck(int n) async {
    Som.tocar('toque');
    setState(() => _sel = null);
    try {
      final r = await widget.api.post('/setups/deck', {'n': n});
      if (mounted && r.containsKey('itens')) setState(() => _d = r);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível trocar de deck agora.')));
    }
  }

  /// A carta voa da coleção até o espaço do deck (por cima de tudo, no Overlay).
  Future<void> _voar(GlobalKey? de, GlobalKey? para, Map<String, dynamic> s) async {
    final ov = Overlay.maybeOf(context);
    final a = de?.currentContext?.findRenderObject(), b = para?.currentContext?.findRenderObject(), base = ov?.context.findRenderObject();
    if (ov == null || a is! RenderBox || b is! RenderBox || base is! RenderBox || !a.attached || !b.attached) return;
    final ra = base.globalToLocal(a.localToGlobal(Offset.zero)) & a.size;
    final rb = base.globalToLocal(b.localToGlobal(Offset.zero)) & Size(b.size.width, b.size.width * proporcaoCartaSetup);
    final ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 480));
    final entrada = OverlayEntry(
      builder: (_) => AnimatedBuilder(
        animation: ctrl,
        builder: (_, __) {
          final t = Curves.easeInOutCubic.transform(ctrl.value);
          final r = Rect.lerp(ra, rb, t)!.translate(0, -60 * sin(t * pi));
          return Positioned.fromRect(
            rect: r,
            child: IgnorePointer(child: Transform.rotate(angle: .25 * sin(t * pi), child: FittedBox(child: SetupCarta(setup: s, largura: ra.width)))),
          );
        },
      ),
    );
    ov.insert(entrada);
    try {
      await ctrl.forward();
    } finally {
      entrada.remove();
      ctrl.dispose();
    }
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
    final tem = _itens.where(passa).toList()..sort(_comparar);
    final quase = tem.where((x) => _progresso(x) >= .7).toList()..sort((a, b) => _progresso(b).compareTo(_progresso(a)));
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
        _cabecalho('Coleção de cartas', 'Na coleção: ${_itens.length}/$total', acao: _botaoOrdem()),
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
        if (quase.isNotEmpty) ...[
          KeyedSubtree(key: const Key('secao_quase'), child: _secao('Quase subindo', cor: const Color(0xFF3DDC84))),
          grade(quase, (s, w) => _carta(s, w, key: Key('quase_${s['id']}'))),
        ],
        if (tem.isNotEmpty) ...[_secao('Encontradas', extra: '${tem.length}'), grade(tem, (s, w) => _carta(s, w))],
        if (faltam.isNotEmpty) ...[
          _secao('Não encontradas', extra: '${faltam.length}', cor: const Color(0xFFFF8AE2)),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text('Abra cofres e suba de liga para encontrar estas cartas.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFCFE3FF), fontSize: 12.5)),
          ),
          grade(faltam, _bloqueada),
        ],
      ]);
    });
  }

  static const _ordens = [('nivel', 'Por nível'), ('perto', 'Perto de subir'), ('nome', 'Por nome')];
  static const _pesoRaridade = {'lendaria': 3, 'epica': 2, 'rara': 1, 'comum': 0};

  /// Quanto falta para o próximo nível (0..1+; −1 no nível máximo).
  static double _progresso(Map s) {
    final nv = _nv(s), mx = ((s['nivel_max'] as num?) ?? 5).toInt(), custo = ((s['custo'] as num?) ?? 0).toInt();
    if (nv >= mx || custo <= 0) return -1;
    return ((s['frag'] as num?) ?? 0) / custo;
  }

  int _comparar(Map a, Map b) {
    final porNome = '${a['nome']}'.compareTo('${b['nome']}');
    final r = switch (_ordem) {
      'raridade' => (_pesoRaridade[b['raridade']] ?? 0).compareTo(_pesoRaridade[a['raridade']] ?? 0),
      'perto' => _progresso(b).compareTo(_progresso(a)),
      'nome' => porNome,
      _ => _nv(b).compareTo(_nv(a)),
    };
    return r != 0 ? r : porNome;
  }

  /// Botão de ordenar: cada toque passa para a próxima ordem (nível → raridade → perto de subir → nome).
  Widget _botaoOrdem() => Pressionavel(
        aoTocar: () {
          Som.tocar('toque');
          final i = _ordens.indexWhere((o) => o.$1 == _ordem);
          setState(() => _ordem = _ordens[(i + 1) % _ordens.length].$1);
        },
        child: Container(
          key: const Key('ordenar'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4FA8FF), Color(0xFF2560C8)]),
            border: Border.all(color: const Color(0xFFB4DAFF)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.sort_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 4),
            Text(_ordens.firstWhere((o) => o.$1 == _ordem).$2,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          ]),
        ),
      );

  /// Uma carta da coleção: selo hexagonal com o nível, a carta e, embaixo, a barra de fragmentos para o próximo nível (ou "Máx.").
  Widget _carta(Map<String, dynamic> s, double w, {Key? key}) {
    return Pressionavel(
      aoTocar: () => _abrir(s),
      child: SizedBox(
        key: key ?? Key('carta_${s['id']}'),
        width: w,
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              decoration: s['equipado'] == true
                  ? BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: const Color(0xFF2EE59D).withValues(alpha: .55), blurRadius: 14)])
                  : null,
              child: SetupCarta(setup: s, largura: w),
            ),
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
          _barraNivel(s, w),
        ]),
      ),
    );
  }

  /// Faixa roxa embaixo da carta: a barra de fragmentos para o próximo nível (seta verde se já dá para subir) ou "Máx.".
  Widget _barraNivel(Map<String, dynamic> s, double w) {
    final nv = _nv(s), mx = ((s['nivel_max'] as num?) ?? 5).toInt();
    final frag = ((s['frag'] as num?) ?? 0).toInt(), custo = ((s['custo'] as num?) ?? 0).toInt();
    final pronto = nv < mx && custo > 0 && frag >= custo;
    return Container(
      width: w,
      margin: const EdgeInsets.only(top: 4),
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
    );
  }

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
            child: SetupCarta(setup: b, largura: w),
          ),
          if (!aberto) const Icon(Icons.lock_rounded, color: Colors.white, size: 34),
        ]),
        const SizedBox(height: 4),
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

/// O espaço do deck que vai receber a carta escolhida pulsa em dourado (como o Clash mostrando onde ela entra).
class _AlvoPulsando extends StatefulWidget {
  const _AlvoPulsando({required this.ativo, required this.child});
  final bool ativo;
  final Widget child;

  @override
  State<_AlvoPulsando> createState() => _AlvoPulsandoState();
}

class _AlvoPulsandoState extends State<_AlvoPulsando> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    _ligar();
  }

  @override
  void didUpdateWidget(_AlvoPulsando old) {
    super.didUpdateWidget(old);
    _ligar();
  }

  void _ligar() {
    final parado = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (widget.ativo && !parado) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
      _c.value = widget.ativo ? 1 : 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, filho) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: widget.ativo ? [BoxShadow(color: _ouro.withValues(alpha: .35 + .45 * _c.value), blurRadius: 10 + 10 * _c.value, spreadRadius: 1 + 2 * _c.value)] : null,
          ),
          child: filho,
        ),
      );
}
