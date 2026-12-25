import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel, Respira;
import 'anuncio_cartao.dart';
import 'api.dart';
import 'cena_arte.dart' show LetraRelevo;
import 'cla/cla_tema.dart' show aviso;
import 'colecao.dart' show ColecaoTela;
import 'comprar_tela.dart' show confirmarCompra;
import 'confirmacao.dart';
import 'efeitos_home.dart' show Efeitos;
import 'item_palco.dart';
import 'comemoracao.dart' show verComemoracao;
import 'mesa/golpe_especial.dart' show verGolpe;
import 'loja_extrato.dart';
import 'navegacao.dart' show saldoMudou;
import 'passe_tela.dart' show PasseTela;
import 'pecas_ouro.dart' show barlow;
import 'perfil_figuras.dart' show milhar;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'sem_conexao.dart';
import 'som.dart';
import 'visual_batalha.dart';

/// A Loja: o item escolhido no palco, a estante com os outros, a faixa do Passe e o balcão de TickerCoins.
/// Dados do servidor (`GET /loja`); quem cobra e entrega é sempre o servidor. Medidas em pontos da tela aprovada (1189 de largura).
class LojaTela extends StatefulWidget {
  const LojaTela({super.key, required this.api});
  final Api api;

  @override
  State<LojaTela> createState() => _LojaTelaState();
}

const List<(String, String, String?)> _categorias = [('combo', 'Combos', 'i_combos'), ('fundo_batalha', 'Fundos', 'i_fundos'), ('golpe', 'Setups', null), ('comemoracao', 'Vitória', null), ('velas', 'Gráficos', 'i_graficos'), ('avatar', 'Avatar', 'i_avatar'), ('cenario', 'Cenários', 'i_cenarios')];

/// A ordem das peças do avatar na estante.
const _pecasAvatar = ['chapeu', 'oculos', 'cabelo', 'barba', 'detalhe', 'brinco', 'piercing', 'cor_cabelo'];

class _LojaTelaState extends State<LojaTela> with SingleTickerProviderStateMixin {
  static const _fim = 2418.0; // onde a arte acaba: dali para baixo é o menu do jogo
  Map<String, dynamic>? _d;
  bool _caiu = false, _ocupado = false, _naFrente = true, _velha = false;
  String? _motivo;
  String _cat = 'combo';
  int _sel = 0, _sentido = 1, _chama = 0;
  final _estante = ScrollController();

  /// A posição de cada item na estante, guardada na primeira leitura: comprar não muda nada de lugar.
  final _pos = <String, int>{};
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void initState() {
    super.initState();
    saldoMudou.addListener(_outroSaldo);
    _carregar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Efeitos.ligados(context) && !_vivo.isAnimating) _vivo.repeat();
    _naFrente = TickerMode.valuesOf(context).enabled;
    if (_naFrente && _velha) _outroSaldo();
  }

  /// O saldo mudou (aqui ou em outra tela): relê já, ou quando a Loja voltar para a frente.
  void _outroSaldo() {
    if (_ocupado) return; // a própria compra relê no fim
    _velha = !_naFrente;
    if (_naFrente) _carregar();
  }

  @override
  void dispose() {
    saldoMudou.removeListener(_outroSaldo);
    _vivo.dispose();
    _estante.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- dados
  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/loja');
      carregarVisualBatalha(widget.api);
      if (!mounted) return;
      final marcado = _escolhido?['id'];
      setState(() {
        _d = r;
        _caiu = false;
        for (final c in _categorias) {
          for (final it in _novos(r, c.$1)) {
            _pos.putIfAbsent('${it['id']}', () => _pos.length);
          }
        }
        if (_itens(_cat).isEmpty) _cat = _categorias.map((c) => c.$1).firstWhere((c) => _itens(c).isNotEmpty, orElse: () => 'fundo_batalha');
        final i = _itens(_cat).indexWhere((it) => it['id'] == marcado);
        _sel = i >= 0 ? i : _sel.clamp(0, max(0, _itens(_cat).length - 1));
      });
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  static String _catDe(Map it) => (it['previa'] as Map?)?['campo'] == 'cenario' ? 'cenario' : '${it['kind']}';
  static bool _tem(Map it) => (it['status'] as Map?)?['tem'] == true;

  static List<Map<String, dynamic>> _novos(Map d, String cat) {
    final l = [for (final it in ((d[cat == 'combo' ? 'combos' : 'itens'] as List?) ?? const []).whereType<Map>()) if (_catDe(it) == cat) it.cast<String, dynamic>()];
    if (cat != 'avatar') return l;
    int grupo(Map it) => (_tem(it) ? 100 : 0) + _pecasAvatar.indexOf('${(it['previa'] as Map?)?['campo']}') % 50;
    final ordem = l.indexed.toList()..sort((a, b) => grupo(a.$2) != grupo(b.$2) ? grupo(a.$2) - grupo(b.$2) : a.$1 - b.$1);
    return [for (final (_, it) in ordem) it];
  }

  List<Map<String, dynamic>> _itens(String cat) => _d == null ? const [] : (_novos(_d!, cat)..sort((a, b) => (_pos['${a['id']}'] ?? 0) - (_pos['${b['id']}'] ?? 0)));

  Map<String, dynamic>? get _escolhido {
    final l = _itens(_cat);
    return l.isEmpty ? null : l[min(_sel, l.length - 1)];
  }

  int get _saldo => ((_d?['saldo'] as num?) ?? 0).toInt();
  String _pedido() => '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';

  // ---------------------------------------------------------------- ações
  Future<bool> _acao(Future<void> Function() chamada, String pronto) async {
    if (_ocupado) return false;
    setState(() => _ocupado = true);
    var deu = false;
    try {
      await chamada();
      deu = true;
      Som.tocar('moeda');
      if (mounted) aviso(context, pronto);
      saldoMudou.value++;
    } catch (e) {
      Som.tocar('erro');
      if (mounted) aviso(context, '$e', erro: true);
    }
    await _carregar(); // também depois de um erro: o servidor pode ter cobrado e a resposta se perdido
    if (mounted) setState(() => _ocupado = false);
    return deu;
  }

  Future<void> _verAnimacao(Map it) {
    Som.tocar('toque');
    if (it['kind'] == 'comemoracao') return verComemoracao(context, tipo: '${(it['previa'] as Map?)?['comemoracao']}', nome: '${it['nome']}', personagem: _d?['personagem'] as Map?);
    return verGolpe(context, golpe: '${(it['previa'] as Map?)?['golpe']}', nome: '${it['nome']}', personagem: _d?['personagem'] as Map?);
  }

  Future<void> _usar(Map it, {bool tirar = false}) => _acao(() => widget.api.post('/loja/equipar', {'pid': tirar ? null : it['id'], 'tipo': it['kind']}), tirar ? 'Item guardado.' : 'Pronto! Já está em uso.');

  Future<void> _comprar(Map<String, dynamic> it) async {
    if (_ocupado || !await confirmarCompra(context, it, _saldo, personagem: _d?['personagem'] as Map?) || !mounted) return;
    final combo = it['kind'] == 'combo', req = _pedido();
    final deu = await _acao(() => widget.api.post(combo ? '/loja/combo' : '/loja/comprar', {'pid': it['id'], 'req': req}), 'Compra feita: ${it['nome']}!');
    if (!deu || !combo || !mounted) return;
    if (!await perguntar(context, titulo: 'USAR AGORA?', texto: 'Quer usar tudo do combo ${it['nome']} agora? Se preferir, está tudo guardado na sua Coleção.', sim: 'USAR TUDO', nao: 'DEPOIS', sinal: SinalConfirma.recado)) return;
    await _acao(() async {
      for (final i in itensDoCombo(it)) {
        await widget.api.post('/loja/equipar', {'pid': i['id'], 'tipo': i['kind']});
      }
    }, 'Pronto! O combo já está em uso.');
  }

  /// Tudo o que vem num combo, com o que a pessoa já tem marcado.
  Future<void> _verCombo(Map it) => mostrarRecado(
        context,
        titulo: nomeDoItem(it),
        corpo: (e) => Column(mainAxisSize: MainAxisSize.min, children: [
          for (final i in itensDoCombo(it))
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8 * e),
              child: Row(children: [
                SizedBox.square(dimension: 130 * e, child: ItemPalco(item: i, personagem: _d?['personagem'] as Map?)),
                SizedBox(width: 24 * e),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${i['nome']}', style: barlow(46 * e, forte: true)),
                    Text(tipoDoItem(i), style: barlow(37 * e, cor: const Color(0xFFA9B4C6))),
                  ]),
                ),
                if (i['tem'] == true) Icon(Icons.verified_rounded, size: 56 * e, color: const Color(0xFF4CD964), semanticLabel: 'Já é seu'),
              ]),
            ),
        ]),
      );

  void _falta(int preco) {
    Som.tocar('erro');
    setState(() => _chama++);
    aviso(context, 'Faltam ${milhar(preco - _saldo)} TC para este item.', erro: true);
  }

  Future<void> _abrir(Widget tela) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => tela));
    if (mounted) _carregar();
  }

  void _escolher(int i, {double? u}) {
    final n = _itens(_cat).length;
    if (n == 0) return;
    final novo = (i + n) % n;
    if (novo == _sel) return;
    Som.tocar('tique');
    setState(() {
      _sentido = i > _sel ? 1 : -1;
      _sel = novo;
    });
    if (u == null || !_estante.hasClients) return;
    _estante.animateTo(((novo - 2) * _passo * u) // de cartão em cartão, para eles pararem embaixo das lâmpadas
        .clamp(0.0, _estante.position.maxScrollExtent), duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  void _trocarCategoria(String c) {
    if (c == _cat) return;
    Som.tocar('toque');
    setState(() {
      _cat = c;
      _sel = 0;
      _sentido = 1;
    });
    if (_estante.hasClients) _estante.jumpTo(0);
  }

  // ---------------------------------------------------------------- tela
  @override
  Widget build(BuildContext context) {
    if (_d == null && _caiu) return SemConexao(aoTentar: _carregar, motivo: _motivo);
    return ColoredBox(
      color: const Color(0xFF0B1424),
      child: MediaQuery.withNoTextScaling(
        child: LayoutBuilder(builder: (context, bc) {
          final w = bc.maxWidth, h = bc.maxHeight, pad = MediaQuery.paddingOf(context).top;
          // cabe inteira quando a sobra dos lados é pequena; em telas largas e baixas, rola
          final u = min(w / 1189, max(min(h / _fim, (h - pad) / (_fim - 100)), w / 1189 * .62));
          final topo = max(pad - 100 * u, h - _fim * u).clamp(0.0, double.infinity), alto = _fim * u + topo, x0 = (w - 1189 * u) / 2;
          final f = max(w / 1189, u + topo / 960); // o salão cobre tudo e o pedestal não sai do lugar
          Widget larga(double y, double alt, Widget a) => Positioned(left: 0, top: topo + y * u, width: w, height: alt * u, child: a);
          return RefreshIndicator(
            onRefresh: _carregar,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
              child: SizedBox(
                height: alto,
                child: ClipRect(
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned(left: (w - 1189 * f) / 2, top: topo + 960 * (u - f), width: 1189 * f, height: 1488 * f, child: _arte('salao')),
                    larga(1434, 408, _arte('estante')),
                    larga(1842, 576, _arte('balcao')),
                    Positioned(left: x0, top: topo, width: 1189 * u, height: _fim * u, child: Stack(clipBehavior: Clip.none, children: _pecas(u))),
                  ]),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _arte(String a) => Image.asset('assets/loja/$a.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium);
  Widget _moeda(double t) => Image.asset('assets/moedas/tc.webp', width: t, height: t, filterQuality: FilterQuality.medium);

  List<Widget> _pecas(double u) {
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
    final itens = _itens(_cat), it = _escolhido, abas = [for (final c in _categorias) if (c.$1 != 'combo' || _itens('combo').isNotEmpty) c];
    final vulcao = (it?['previa'] as Map?)?['img'] == 'fbat_vulcao', luz = vulcao ? const Color(0xFFFF9A3C) : const Color(0xFFFFD98A);
    return [
      // o palco
      em(110, 150, 975, 697, IgnorePointer(child: AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: FachoPalco(u * .82, _vivo.value * 60, luz, atras: true, facho: false))))),
      em(
        236,
        397,
        717,
        663,
        GestureDetector(
          key: const Key('loja_palco'),
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() > 120) _escolher(_sel + (v < 0 ? 1 : -1), u: u);
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            layoutBuilder: (atual, antigos) => Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [...antigos, if (atual != null) atual]),
            transitionBuilder: (f, a) => FadeTransition(
              opacity: CurvedAnimation(parent: a, curve: const Interval(0, .6)),
              child: SlideTransition(position: Tween(begin: Offset(.16 * _sentido, 0), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)).animate(a), child: ScaleTransition(scale: Tween(begin: .86, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack)).animate(a), alignment: const Alignment(0, .7), child: f)),
            ),
            child: it == null
                ? Center(key: const ValueKey('vazio'), child: _d == null ? SizedBox.square(dimension: 90 * u, child: const CircularProgressIndicator(color: Color(0xFFF3CB69))) : Text('Nada à venda agora.', style: barlow(48 * u)))
                : ItemPalco(animado: true, key: ValueKey(it['id']), item: it, personagem: _d?['personagem'] as Map?),
          ),
        ),
      ),
      em(110, 280, 975, 697, IgnorePointer(child: AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: FachoPalco(u * .82, _vivo.value * 60, luz, atras: false))))),
      // título e saldo
      em(60, 88, 300, 136, Semantics(header: true, label: 'Loja', child: Align(alignment: Alignment.centerLeft, child: LetraRelevo('LOJA', tam: 128, u: u)))),
      em(808, 106, 322, 100, _capsula(u)),
      // categorias, à esquerda; coleção e extrato, à direita
      for (final (i, c) in abas.indexed) em(28, 222 + 120.0 * i + (7 - abas.length) * 30, 180, 120, FittedBox(child: SizedBox(width: 200 * u, height: 161 * u, child: _aba(u, c.$2, c.$3, letra: 45, _cat == c.$1, () => _trocarCategoria(c.$1), icone: switch (c.$1) { 'golpe' => Icons.bolt_rounded, 'comemoracao' => Icons.emoji_events_rounded, _ => null }, chave: 'loja_aba_${c.$1}')))),
      em(981, 300, 180, 152, _aba(u, 'Coleção', null, false, () => _abrir(ColecaoTela(api: widget.api)), icone: Icons.inventory_2_rounded, chave: 'loja_meus_itens')),
      em(981, 452, 180, 152, _aba(u, 'Extrato', null, false, _d == null ? null : () => abrirExtratoTC(context, _d!), icone: Icons.receipt_long_rounded, chave: 'loja_extrato')),
      if (it != null && animacaoDoItem(it) != null) em(981, 604, 180, 152, Respira(ate: 1.06, child: _aba(u, animacaoDoItem(it)!['kind'] == 'golpe' ? 'Ver setup' : 'Ver festa', null, true, () => _verAnimacao(animacaoDoItem(it)!), icone: Icons.play_arrow_rounded, chave: 'loja_ver_animacao'))),
      // setas, placa e botão
      if (itens.length > 1) ...[
        em(20, 1062, 122, 136, _seta(u, 'loja_antes', false, () => _escolher(_sel - 1, u: u))),
        em(1047, 1062, 122, 136, _seta(u, 'loja_depois', true, () => _escolher(_sel + 1, u: u))),
      ],
      if (it != null) ...[
        em(337, 1062, 516, 198, GestureDetector(key: const Key('loja_placa'), onTap: it['kind'] == 'combo' ? () => _verCombo(it) : null, child: Image.asset('assets/comprar/placa.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium))),
        em(385, 1074, 420, 78, IgnorePointer(child: LetraRelevo(nomeDoItem(it), key: const Key('loja_nome'), tam: 62, u: u))),
        ..._raridade(u, em, it),
        em(378, 1200, 433, 44, IgnorePointer(child: FittedBox(fit: BoxFit.scaleDown, child: Text(it['kind'] == 'combo' ? _resumoDoCombo(it) : tipoDoItem(it), style: barlow(35 * u, cor: const Color(0xFFA9B4C6)))))),
        em(350, 1288, 492, 109, _botao(u, it)),
        if (it['kind'] == 'combo') em(858, 1306, 190, 72, _semDesconto(u, it)),
      ],
      ..._prateleira(u, em, itens),
      em(63, 1875, 1065, 120, _faixaPasse(u)),
      ..._balcao(u, em),
    ];
  }

  Widget _capsula(double u) => Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 40 * u,
          right: 0,
          top: 9 * u,
          height: 82 * u,
          child: GestureDetector(
            key: const Key('loja_saldo'),
            onTap: _d == null ? null : () => abrirExtratoTC(context, _d!),
            child: Container(
              padding: EdgeInsets.only(left: 66 * u, right: 82 * u),
              decoration: BoxDecoration(color: const Color(0xFF101D36), borderRadius: BorderRadius.circular(41 * u), border: Border.all(color: const Color(0xFFDDAF5E), width: 5 * u), boxShadow: [BoxShadow(color: const Color(0x80000000), offset: Offset(0, 5 * u), blurRadius: 10 * u)]),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(_d == null ? '...' : milhar(_saldo), key: const Key('loja_saldo_valor'), style: barlow(54 * u, forte: true))),
            ),
          ),
        ),
        Positioned(left: -4 * u, top: 0, width: 100 * u, height: 100 * u, child: IgnorePointer(child: _moeda(100 * u))),
        Positioned(
          right: 10 * u,
          top: 18 * u,
          child: Pressionavel(
            key: const Key('loja_mais'),
            aoTocar: () => setState(() => _chama++),
            child: Container(
              width: 64 * u,
              height: 64 * u,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF7D98F), Color(0xFFD39C44)])),
              child: Icon(Icons.add_rounded, size: 56 * u, color: const Color(0xFF6A4517), semanticLabel: 'Ganhar mais TC'),
            ),
          ),
        ),
      ]);

  Widget _aba(double u, String nome, String? arte, bool ligada, VoidCallback? aoTocar, {IconData? icone, double letra = 35, required String chave}) {
    final cor = ligada ? const Color(0xFF7A4F16) : const Color(0xFFEBC67A), r = (ligada ? 114 : 106) * u;
    return Semantics(
      button: true,
      selected: ligada,
      child: Pressionavel(
        key: Key(chave),
        aoTocar: aoTocar,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned(
            top: (ligada ? 0 : 4) * u,
            width: r,
            height: r,
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: ligada ? const Color(0xB3FFCE6A) : const Color(0x80000000), blurRadius: (ligada ? 26 : 10) * u, offset: Offset(0, ligada ? 0 : 5 * u))]),
              child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
                _arte(ligada ? 'aba_on' : 'aba'),
                Center(child: icone != null ? Icon(icone, size: 58 * u, color: cor) : Image.asset('assets/loja/$arte.webp', width: 72 * u, height: 72 * u, color: cor, filterQuality: FilterQuality.medium)),
              ]),
            ),
          ),
          Positioned(top: 111 * u, left: 0, right: 0, height: (letra + 5) * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, style: barlow(letra * u, forte: true).copyWith(shadows: [Shadow(color: Colors.black, blurRadius: 6 * u), Shadow(color: Colors.black, offset: Offset(0, 2 * u), blurRadius: 3 * u)])))),
        ]),
      ),
    );
  }

  Widget _seta(double u, String chave, bool direita, VoidCallback aoTocar) => Pressionavel(
        key: Key(chave),
        aoTocar: aoTocar,
        child: Center(
          child: Semantics(
            button: true,
            label: direita ? 'Próximo' : 'Anterior',
            child: Transform.flip(flipX: direita, child: SizedBox(width: 62 * u, height: 105 * u, child: Respira(ate: 1.08, child: _arte('seta')))),
          ),
        ),
      );

  List<Widget> _raridade(double u, Widget Function(double, double, double, double, Widget) em, Map it) {
    final r = (it['raridade'] as Map?) ?? const {}, rotulo = it['kind'] == 'combo' ? 'COMBO · ${itensDoCombo(it).length} ITENS' : '${r['rotulo'] ?? ''}'.toUpperCase();
    if (rotulo.isEmpty) return const [];
    final cor = Color.lerp(corDoServidor(r['cor']), Colors.black, .22)!;
    return [
      em(415, 1173, 360, 3, IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [cor.withValues(alpha: 0), cor, cor, cor.withValues(alpha: 0)]))))),
      em(
        455,
        1152,
        280,
        45,
        IgnorePointer(
          child: Center(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 24 * u),
            height: 45 * u,
            decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(23 * u)),
            child: Center(widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, maxLines: 1, style: barlow(31 * u, forte: true).copyWith(height: 1)))),
          ),
          ),
        ),
      ),
    ];
  }

  Widget _botao(double u, Map<String, dynamic> it) {
    final st = (it['status'] as Map?) ?? const {}, preco = ((it['preco'] as num?) ?? 0).toInt(), uso = it['em_uso'] == true, avatar = it['kind'] == 'avatar';
    Widget verde(String t, VoidCallback f, [List<Widget> mais = const []]) =>
        BotaoArte(key: const Key('loja_botao'), arte: 'botao', aoTocar: _ocupado ? null : f, child: Row(mainAxisSize: MainAxisSize.min, children: [Text(t, style: barlow(56 * u, forte: true)), ...mais]));
    Widget noite(String t, VoidCallback? f, [List<Widget> mais = const []]) => BotaoResultado(
        key: const Key('loja_botao'), u: u, alt: 109, cor: CorResultado.noite, aoTocar: _ocupado ? null : f, child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [Text(t, style: barlow(52 * u, forte: true)), ...mais])));
    final valor = [SizedBox(width: 22 * u), _moeda(64 * u), SizedBox(width: 14 * u)];
    if (_tem(it)) {
      if (it['equipavel'] != true) return noite('ATIVO', null);
      return !uso ? verde('USAR', () => _usar(it)) : avatar ? noite('EM USO', null) : noite('TIRAR', () => _usar(it, tirar: true));
    }
    if (st['cls'] == 'fora') return noite('FORA DE TEMPORADA', null);
    // sem saldo, o preço continua à vista, com quanto falta embaixo
    if (_saldo < preco) {
      return BotaoResultado(
        key: const Key('loja_botao'),
        u: u,
        alt: 109,
        cor: CorResultado.noite,
        aoTocar: _ocupado ? null : () => _falta(preco),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [_moeda(54 * u), SizedBox(width: 12 * u), Text(milhar(preco), style: barlow(54 * u, forte: true).copyWith(height: 1))]),
            Text('faltam ${milhar(preco - _saldo)} TC', style: barlow(30 * u, cor: const Color(0xFFFFB3A6)).copyWith(height: 1.1)),
          ]),
        ),
      );
    }
    return verde('COMPRAR', () => _comprar(it), [...valor, Text(milhar(preco), style: barlow(56 * u, forte: true))]);
  }

  /// Quanto se economiza; ou, para quem já tem parte do combo, que só paga o resto.
  String _resumoDoCombo(Map it) {
    final itens = itensDoCombo(it), tenho = itens.where((i) => i['tem'] == true).length, resto = itens.length - tenho;
    if (resto == 0) return 'você já tem tudo';
    if (tenho > 0) return 'você já tem $tenho: paga só ${resto == 1 ? 'o que falta' : 'os outros $resto'}';
    final de = (it['de'] as num?) ?? 0, preco = (it['preco'] as num?) ?? 0;
    return de > preco ? 'leve tudo com ${((1 - preco / de) * 100).round()}% de desconto' : 'leve tudo junto';
  }

  /// Quanto o combo custaria comprando um por um.
  Widget _semDesconto(double u, Map it) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('de ', style: barlow(38 * u, cor: const Color(0xFFC3CCDA))),
          Text(milhar((it['de'] as num?) ?? 0), key: const Key('loja_de'), style: barlow(46 * u, forte: true, cor: const Color(0xFFC3CCDA)).copyWith(decoration: TextDecoration.lineThrough, decorationColor: const Color(0xFFFF6B6B), decorationThickness: 2.4)),
        ]),
      );

  // ---------------------------------------------------------------- estante
  static const _passo = 269.0;

  List<Widget> _prateleira(double u, Widget Function(double, double, double, double, Widget) em, List<Map<String, dynamic>> itens) => [
        em(
          54,
          1474,
          1081,
          340,
          ListView.builder(
            key: const Key('loja_estante'),
            controller: _estante,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 3 * u),
            itemExtent: _passo * u,
            itemCount: itens.length,
            itemBuilder: (_, i) => Padding(padding: EdgeInsets.fromLTRB(16 * u, 13 * u, 16 * u, 9 * u), child: _cartao(u, itens[i], i)),
          ),
        ),
        em(54, 1478, 1081, 240, const IgnorePointer(child: CustomPaint(painter: _Lampadas()))),
      ];

  Widget _cartao(double u, Map<String, dynamic> it, int i) {
    final sel = i == _sel;
    final marca = it['em_uso'] == true || _tem(it);
    return Semantics(
      button: true,
      selected: sel,
      child: GestureDetector(
        key: Key('loja_item_${it['id']}'),
        onTap: () => _escolher(i, u: u),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20 * u),
            border: Border.all(color: sel ? const Color(0xFFFFDF8E) : const Color(0xFF45678F), width: (sel ? 5 : 4) * u),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sel ? const [Color(0xFF3A2560), Color(0xFF4B2E78), Color(0xFF2B1A4E)] : const [Color(0xFF12233E), Color(0xFF1A3150), Color(0xFF16263F)]),
            boxShadow: [if (sel) BoxShadow(color: const Color(0x99FFCE6A), blurRadius: 22 * u)],
          ),
          child: Column(children: [
            Expanded(child: Padding(padding: EdgeInsets.fromLTRB(6 * u, 14 * u, 6 * u, 0), child: ItemPalco(item: it, personagem: _d?['personagem'] as Map?))),
            Container(
              height: 96 * u,
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 10 * u),
              decoration: BoxDecoration(color: const Color(0x59060C18), borderRadius: BorderRadius.vertical(bottom: Radius.circular(16 * u))),
              child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                SizedBox(height: 46 * u, child: Center(child: _curto(it).length > 15 ? Text(_curto(it), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: barlow(25 * u, forte: true).copyWith(height: .9)) : FittedBox(fit: BoxFit.scaleDown, child: Text(_curto(it), style: barlow(34 * u, forte: true))))),
                SizedBox(
                  height: 42 * u,
                  child: marca
                      ? Icon(Icons.verified_rounded, size: 42 * u, color: const Color(0xFF4CD964), semanticLabel: it['em_uso'] == true ? 'Em uso' : 'Já é seu')
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [_moeda(38 * u), SizedBox(width: 8 * u), Text(milhar((it['preco'] as num?) ?? 0), style: barlow(38 * u, forte: true, cor: const Color(0xFFFFDF9A)))]),
                        ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  /// O nome do cartão, sem o tipo na frente ("Fundo Vulcão" vira "Vulcão").
  static String _curto(Map it) {
    final n = '${it['nome']}', c = nomeDoItem(it).length;
    return n.substring(n.length - min(c, n.length));
  }

  // ---------------------------------------------------------------- passe e balcão
  Widget _faixaPasse(double u) {
    final p = (_d?['passe'] as Map?) ?? const {}, premium = p['premium'] == true, reais = p['reais'];
    return Pressionavel(
      key: const Key('loja_passe'),
      aoTocar: () => _abrir(PasseTela(api: widget.api)),
      child: Semantics(
        button: true,
        label: 'Ticker Pass Premium',
        child: Stack(children: [
          Positioned.fill(child: _arte('passe')),
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20 * u),
              child: AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: _Reflexo((_vivo.value * 60 / 4.5) % 1))),
            ),
          ),
          Positioned(
            left: 870 * u,
            top: 28 * u,
            width: 146 * u,
            height: 60 * u,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: premium || reais == null
                  ? Text(premium ? 'ATIVO' : 'VER', style: barlow(48 * u, forte: true))
                  : Text('R\$ $reais', style: barlow(48 * u, forte: true).copyWith(shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, 2 * u), blurRadius: 4 * u)])),
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _balcao(double u, Widget Function(double, double, double, double, Widget) em) {
    final pacotes = ((_d?['pacotes'] as List?) ?? const []).whereType<Map>().toList();
    const artes = [('moedas', 366.0, 2050.0, 184.0, 134.0), ('saco', 640.0, 2028.0, 184.0, 170.0), ('cofre', 896.0, 2030.0, 220.0, 170.0)];
    const botoes = [345.0, 619.0, 893.0];
    Widget pula(Widget f) => TweenAnimationBuilder<double>(
          key: ValueKey('chama$_chama'),
          tween: Tween(begin: _chama == 0 ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 700),
          builder: (_, v, filho) => Transform.translate(offset: Offset(0, -26 * u * sin(v * pi * 2).abs() * (1 - v)), child: filho),
          child: f,
        );
    return [
      em(
        52,
        2024,
        264,
        400,
        TvAnuncio(
          key: const Key('loja_anuncio'),
          u: u,
          api: widget.api,
          dados: _d?['anuncio'],
          aoGanhar: (n) {
            Som.tocar('moeda');
            aviso(context, 'Você ganhou $n TC!');
            saldoMudou.value++;
          },
        ),
      ),
      // os pacotes em dinheiro ainda não estão à venda: só a vitrine, sem compra
      for (final (i, p) in pacotes.take(3).indexed) ...[
        em(artes[i].$2, artes[i].$3, artes[i].$4, artes[i].$5, pula(Image.asset('assets/loja/${artes[i].$1}.webp', alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium))),
        em(botoes[i], 2196, 226, 60, LetraRelevo(milhar((p['tc'] as num?) ?? 0), tam: 50, u: u, cores: letraBalcao, contorno: const Color(0xFF1C2433), grossura: .2)),
        em(
          botoes[i],
          2267,
          226,
          82,
          ColorFiltered(
            colorFilter: const ColorFilter.matrix([.30, .45, .1, 0, 8, .24, .52, .1, 0, 14, .22, .45, .22, 0, 28, 0, 0, 0, 1, 0]),
            child: BotaoArte(key: Key('loja_pacote_$i'), arte: 'botao_p', aoTocar: () => aviso(context, 'Os pacotes de TC chegam em breve.'), child: Text('R\$ ${p['reais']}', style: barlow(48 * u, forte: true))),
          ),
        ),
        em(botoes[i], 2350, 226, 48, FittedBox(fit: BoxFit.scaleDown, child: Text('em breve', style: barlow(34 * u, cor: const Color(0xFFC9BDB2))))),
      ],
    ];
  }
}

/// A luz das quatro lâmpadas da estante, por cima dos cartões.
class _Lampadas extends CustomPainter {
  const _Lampadas();

  @override
  void paint(Canvas c, Size z) {
    final u = z.width / 1081;
    for (final x in const [136.0, 406.0, 675.0, 946.0]) {
      final p = Path()
        ..moveTo((x - 24) * u, 0)
        ..lineTo((x + 24) * u, 0)
        ..lineTo((x + 92) * u, z.height)
        ..lineTo((x - 92) * u, z.height)
        ..close();
      c.drawPath(p, Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * u)
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x66FFE3A6), Color(0x1FFFE3A6), Color(0x00FFE3A6)], stops: [0, .55, 1]).createShader(Offset.zero & z));
    }
  }

  @override
  bool shouldRepaint(_Lampadas o) => false;
}

/// O brilho que passa pela faixa do Passe de tempos em tempos.
class _Reflexo extends CustomPainter {
  const _Reflexo(this.t);
  final double t;

  @override
  void paint(Canvas c, Size z) {
    if (t > .35) return;
    final x = z.width * (t / .35 * 1.3 - .15), l = z.height * .5;
    final p = Path()
      ..moveTo(x, 0)
      ..lineTo(x + l, 0)
      ..lineTo(x + l - z.height * .5, z.height)
      ..lineTo(x - z.height * .5, z.height)
      ..close();
    c.drawPath(p, Paint()
      ..color = const Color(0x40FFFFFF)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, z.height * .12));
  }

  @override
  bool shouldRepaint(_Reflexo o) => o.t != t;
}
