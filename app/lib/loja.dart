import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel, Respira;
import 'anuncio_cartao.dart';
import 'api.dart';
import 'cena_arte.dart' show LetraRelevo;
import 'cla/cla_tema.dart' show aviso;
import 'colecao.dart' show ColecaoTela;
import 'compras.dart';
import 'comprar_tela.dart' show confirmarCompra;
import 'confirmacao.dart';
import 'protecao.dart' show Protecao;
import 'responsavel_tela.dart' show abrirResponsavel;
import 'efeitos_home.dart' show Efeitos;
import 'item_palco.dart';
import 'comemoracao.dart' show verComemoracao;
import 'mesa/golpe_especial.dart' show verGolpe;
import 'loja_extrato.dart';
import 'navegacao.dart' show saldoMudou;
import 'passe_tela.dart' show PasseTela;
import 'pecas_ouro.dart' show FecharOuro, PainelOuro, barlow;
import 'perfil_figuras.dart' show milhar;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'sem_conexao.dart';
import 'som.dart';
import 'visual_batalha.dart';
import 'toque.dart';

/// A Loja: uma lista de seções (Passe, combos, TickerCoins e os itens por tipo), cada uma com poucos cartões. Tocar num item abre o palco com ele
/// grande, o preço e os outros do mesmo tipo. Dados do servidor (`GET /loja`); quem cobra e entrega é sempre o servidor. Medidas em pontos (1189 de largura).
class LojaTela extends StatefulWidget {
  const LojaTela({super.key, required this.api, this.comprar});
  final Api api;

  /// Compra em dinheiro (só os testes trocam; no app é a Google Play).
  final Future<Map<String, dynamic>?> Function(Api, String)? comprar;

  @override
  State<LojaTela> createState() => _LojaTelaState();
}

/// As seções dos itens, na ordem da tela.
const List<(String, String)> _secoes = [('golpe', 'SETUPS ANIMADOS'), ('comemoracao', 'COMEMORAÇÕES'), ('fundo_batalha', 'FUNDOS DE BATALHA'), ('velas', 'CORES DO GRÁFICO'), ('avatar', 'AVATAR'), ('cenario', 'CENÁRIOS DO PERFIL')];

/// A ordem das peças do avatar na estante.
const _pecasAvatar = ['chapeu', 'oculos', 'cabelo', 'barba', 'detalhe', 'brinco', 'piercing', 'cor_cabelo', 'olhos', 'boca', 'sobrancelhas', 'fundo', 'jaqueta', 'calca', 'tenis'];

class _LojaTelaState extends State<LojaTela> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _d;
  Map<String, String> _precos = const {}; // como a Google Play cobra, na moeda da pessoa
  bool _comprando = false;
  bool get _venda => _d?['venda'] == true && (comprasNoAparelho || widget.comprar != null);
  bool _caiu = false, _ocupado = false, _naFrente = true, _velha = false;
  String? _motivo;
  String _cat = 'combo';
  int _sel = 0, _sentido = 1, _chama = 0, _combo = 0;
  bool _testa = false; // o item aberto aparece no avatar do jogador
  final _estante = ScrollController(), _lista = ScrollController();

  /// O palco aberto por cima da lista: refaz junto com ela, e os avisos aparecem nele.
  final _mudou = ValueNotifier(0);
  BuildContext? _palco;
  BuildContext get _ctx => _palco?.mounted == true ? _palco! : context;

  /// A posição de cada item na estante, guardada na primeira leitura: comprar não muda nada de lugar.
  final _pos = <String, int>{};
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void initState() {
    super.initState();
    saldoMudou.addListener(_outroSaldo);
    final antes = widget.api.lembrar('/loja');
    if (antes != null) _receber(antes);
    _carregar();
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _mudou.value++;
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
    _lista.dispose();
    _mudou.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- dados
  /// Pacote de TC em dinheiro, pela janela da Google Play.
  Future<void> _comprarPacote(Map p) async {
    if (_comprando) return;
    if (!Protecao.pode('compras')) return abrirResponsavel(_ctx, widget.api);
    _comprando = true;
    try {
      final r = await (widget.comprar ?? comprarNaPlay)(widget.api, 'tc_${p['tc']}');
      if (r == null || !mounted) return;
      if (r['pendente'] == true) return await mostrarRecado(_ctx, titulo: 'COMPRA EM ANÁLISE', texto: '${r['msg']}');
      Som.tocar('moeda');
      saldoMudou.value++;
      await mostrarRecado(_ctx, titulo: 'COMPRA CONFIRMADA', texto: 'Você recebeu ${r['tc']} TC!');
    } catch (e) {
      if (mounted) await mostrarRecado(_ctx, titulo: 'COMPRA NÃO CONCLUÍDA', texto: '$e');
    } finally {
      _comprando = false;
    }
  }

  Future<void> _verPrecos() async {
    if (!_venda || _precos.isNotEmpty) return;
    final r = await precosDaLoja([for (final p in (_d?['pacotes'] as List?) ?? const []) 'tc_${(p as Map)['tc']}']);
    if (mounted && r.isNotEmpty) setState(() => _precos = r);
  }

  void _receber(Map<String, dynamic> r) {
    final marcado = _escolhido?['id'];
    _d = r;
    _caiu = false;
    for (final c in ['combo', for (final s in _secoes) s.$1]) {
      for (final it in _novos(r, c)) {
        _pos.putIfAbsent('${it['id']}', () => _pos.length);
      }
    }
    final i = _itens(_cat).indexWhere((it) => it['id'] == marcado);
    _sel = i >= 0 ? i : _sel.clamp(0, max(0, _itens(_cat).length - 1));
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/loja');
      carregarVisualBatalha(widget.api);
      if (!mounted) return;
      setState(() => _receber(r));
      _verPrecos();
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  static String _catDe(Map it) => (it['previa'] as Map?)?['campo'] == 'cenario' ? 'cenario' : '${it['kind']}';
  static bool _tem(Map it) => (it['status'] as Map?)?['tem'] == true;

  static List<Map<String, dynamic>> _novos(Map d, String cat) {
    final l = [for (final it in ((d[cat == 'combo' ? 'combos' : 'itens'] as List?) ?? const []).whereType<Map>()) if (_catDe(it) == cat) it.cast<String, dynamic>()];
    // o que a pessoa ainda não tem vem primeiro; no avatar, por tipo de peça
    int grupo(Map it) => (_tem(it) ? 100 : 0) + (cat == 'avatar' ? _pecasAvatar.indexOf('${(it['previa'] as Map?)?['campo']}') % 50 : 0);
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
      if (mounted) aviso(_ctx, pronto);
      saldoMudou.value++;
    } catch (e) {
      Som.tocar('erro');
      if (mounted) aviso(_ctx, '$e', erro: true);
    }
    await _carregar(); // também depois de um erro: o servidor pode ter cobrado e a resposta se perdido
    if (mounted) setState(() => _ocupado = false);
    return deu;
  }

  Future<void> _verAnimacao(Map it) {
    Som.tocar('toque');
    if (it['kind'] == 'comemoracao') return verComemoracao(_ctx, tipo: '${(it['previa'] as Map?)?['comemoracao']}', nome: '${it['nome']}', personagem: _d?['personagem'] as Map?);
    return verGolpe(_ctx, golpe: '${(it['previa'] as Map?)?['golpe']}', nome: '${it['nome']}', personagem: _d?['personagem'] as Map?);
  }

  Future<void> _usar(Map it, {bool tirar = false}) => _acao(() => widget.api.post('/loja/equipar', {'pid': tirar ? null : it['id'], 'tipo': it['kind']}), tirar ? 'Item guardado.' : 'Pronto! Já está em uso.');

  Future<void> _comprar(Map<String, dynamic> it) async {
    if (_ocupado || !await confirmarCompra(_ctx, it, _saldo, personagem: _d?['personagem'] as Map?, vestido: _testa) || !mounted) return;
    final combo = it['kind'] == 'combo', req = _pedido();
    final deu = await _acao(() => widget.api.post(combo ? '/loja/combo' : '/loja/comprar', {'pid': it['id'], 'req': req}), 'Compra feita: ${it['nome']}!');
    if (!deu || !combo || !mounted) return;
    if (_palco?.mounted == true) Navigator.of(_palco!).pop(); // o combo comprado sai da vitrine
    _palco = null;
    if (!await perguntar(context, titulo: 'USAR AGORA?', texto: 'Quer usar tudo do combo ${it['nome']} agora? Se preferir, está tudo guardado na sua Coleção.', sim: 'USAR TUDO', nao: 'DEPOIS', sinal: SinalConfirma.recado)) return;
    await _acao(() async {
      for (final i in itensDoCombo(it)) {
        await widget.api.post('/loja/equipar', {'pid': i['id'], 'tipo': i['kind']});
      }
    }, 'Pronto! O combo já está em uso.');
  }

  /// Tudo o que vem num combo, com o que a pessoa já tem marcado.
  Future<void> _verCombo(Map it) => mostrarRecado(
        _ctx,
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
                    Text(tipoDoItem(i), style: barlow(37 * e, cor: const Color(0xFFB6C0D0))),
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
    aviso(_ctx, 'Faltam ${milhar(preco - _saldo)} TC para este item.', erro: true);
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
      _testa = false;
    });
    if (u == null || !_estante.hasClients) return;
    _estante.animateTo(((novo - 2) * _passo * u) // de cartão em cartão, para eles pararem embaixo das lâmpadas
        .clamp(0.0, _estante.position.maxScrollExtent), duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  /// Abre o palco com o item; os outros do mesmo tipo ficam na estante de baixo.
  Future<void> _abrirItem(String cat, int i) async {
    Som.tocar('toque');
    setState(() {
      _cat = cat;
      _sel = i;
      _sentido = 1;
      _testa = false;
    });
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: const Color(0xCC060B16),
      transitionDuration: const Duration(milliseconds: 260),
      transitionsBuilder: (_, a, __, f) => SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)).animate(a), child: f),
      pageBuilder: (_, __, ___) => ScaffoldMessenger(
        child: Builder(builder: (rota) => Scaffold(
          backgroundColor: Colors.transparent,
          body: Builder(builder: (c) {
            _palco = c;
            return ListenableBuilder(listenable: _mudou, builder: (_, __) => _popup(c));
          }),
        )),
      ),
    ));
    _palco = null;
  }

  // ---------------------------------------------------------------- tela
  @override
  Widget build(BuildContext context) {
    if (_d == null && _caiu) return SemConexao(aoTentar: _carregar, motivo: _motivo);
    return ColoredBox(
      color: const Color(0xFF162C5E),
      child: MediaQuery.withNoTextScaling(
        child: LayoutBuilder(builder: (context, bc) {
          final u = min(bc.maxWidth, 620.0) / 1189;
          return Column(children: [
            _topo(u),
            Expanded(
              child: Stack(children: [
                const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Losangos()))),
                Positioned.fill(
                  child: _d == null
                      ? Center(child: SizedBox.square(dimension: 90 * u, child: const CircularProgressIndicator(color: Color(0xFFF7C549))))
                      : RefreshIndicator(
                          onRefresh: _carregar,
                          child: ListView(
                            key: const Key('loja_lista'),
                            controller: _lista,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB((bc.maxWidth - _largura * u) / 2, 34 * u, (bc.maxWidth - _largura * u) / 2, 60 * u),
                            children: [
                              SizedBox(height: 124 * u, child: Center(child: SizedBox(width: 1065 * u, height: 120 * u, child: _faixaPasse(u)))),
                              SizedBox(height: _vao * u),
                              if (_itens('combo').isNotEmpty) ..._combos(u),
                              ..._moedas(u),
                              for (final (cat, nome) in _secoes)
                                if (_itens(cat).isNotEmpty) ..._secao(u, cat, nome),
                            ],
                          ),
                        ),
                ),
              ]),
            ),
          ]);
        }),
      ),
    );
  }

  static const _largura = 1097.0, _vao = 58.0;
  Widget _arte(String a) => Image.asset('assets/loja/$a.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium);
  Widget _moeda(double t) => Image.asset('assets/moedas/tc.webp', width: t, height: t, filterQuality: FilterQuality.medium);

  Widget _topo(double u) => Container(
        width: double.infinity,
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF193876), Color(0xFF21478B)]),
          border: Border(bottom: BorderSide(color: const Color(0xFFE9AD43), width: 5 * u)),
        ),
        child: Center(
          child: SizedBox(
            width: _largura * u,
            height: 156 * u,
            child: Row(children: [
              SizedBox(width: 270 * u, height: 120 * u, child: Semantics(header: true, label: 'Loja', child: Align(alignment: Alignment.centerLeft, child: LetraRelevo('LOJA', tam: 108, u: u)))),
              const Spacer(),
              Pressionavel(
                key: const Key('loja_meus_itens'),
                aoTocar: () => _abrir(ColecaoTela(api: widget.api)),
                child: Semantics(
                  button: true,
                  child: Container(
                    height: 82 * u,
                    padding: EdgeInsets.symmetric(horizontal: 26 * u),
                    decoration: BoxDecoration(color: const Color(0xFF19326F), borderRadius: BorderRadius.circular(41 * u), border: Border.all(color: const Color(0xFF4666A1), width: 4 * u)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.inventory_2_rounded, size: 46 * u, color: const Color(0xFFF2BF56)), SizedBox(width: 12 * u), Text('Coleção', style: barlow(42 * u, forte: true))]),
                  ),
                ),
              ),
              SizedBox(width: 26 * u),
              SizedBox(width: 322 * u, height: 100 * u, child: _capsula(u)),
            ]),
          ),
        ),
      );

  List<Widget> _titulo(double u, String t) => [
        SizedBox(height: 110 * u, child: CustomPaint(painter: const _Fita(), child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 110 * u), child: Semantics(header: true, child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: barlow(62 * u, forte: true)))))))),
        SizedBox(height: 26 * u),
      ];

  /// Os combos, um por vez: arraste para ver o próximo.
  List<Widget> _combos(double u) {
    final l = _itens('combo');
    return [
      ..._titulo(u, 'COMBOS'),
      SizedBox(
        height: 930 * u,
        child: PageView.builder(
          key: const Key('loja_combos'),
          itemCount: l.length,
          onPageChanged: (i) => setState(() => _combo = i),
          itemBuilder: (_, i) => _cartaoCombo(u, l[i], i),
        ),
      ),
      SizedBox(
        height: 60 * u,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (l.length > 1)
            for (var i = 0; i < l.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: EdgeInsets.symmetric(horizontal: 8 * u),
                width: (i == _combo ? 46 : 18) * u,
                height: 18 * u,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9 * u), color: i == _combo ? const Color(0xFFF7C549) : const Color(0xFF43629F)),
              ),
        ]),
      ),
      SizedBox(height: _vao * u),
    ];
  }

  Widget _cartaoCombo(double u, Map<String, dynamic> it, int i) {
    final de = ((it['de'] as num?) ?? 0).toInt(), preco = ((it['preco'] as num?) ?? 0).toInt(), falta = _saldo < preco;
    return Toque(
      key: Key('loja_item_${it['id']}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _abrirItem('combo', i),
      child: Semantics(
        button: true,
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: 4 * u),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(40 * u), color: const Color(0xFF172F69), border: Border.all(color: const Color(0xFFF5BF47), width: 7 * u)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(33 * u),
            child: Column(children: [
              Expanded(
                child: Stack(children: [
                  const Positioned.fill(child: CustomPaint(painter: _Raios(Color(0xFF7B3FD0), Color(0xFF281B8C)))),
                  Positioned(left: 0, right: 0, top: 88 * u, bottom: 34 * u, child: IgnorePointer(child: ItemPalco(item: it, personagem: _d?['personagem'] as Map?, animado: true))),
                  if (de > preco)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 8 * u),
                        decoration: BoxDecoration(color: const Color(0xFFD8343F), borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30 * u))),
                        child: Text('-${((1 - preco / de) * 100).round()}%', style: barlow(62 * u, forte: true).copyWith(height: 1.1)),
                      ),
                    ),
                ]),
              ),
              Container(
                height: 150 * u,
                color: const Color(0xFF172F69),
                padding: EdgeInsets.symmetric(horizontal: 34 * u),
                child: Row(children: [
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(nomeDoItem(it), style: barlow(64 * u, forte: true)))),
                  SizedBox(width: 24 * u),
                  if (de > preco) Text(milhar(de), style: barlow(46 * u, forte: true, cor: const Color(0xFFADBCD0)).copyWith(decoration: TextDecoration.lineThrough, decorationColor: const Color(0xFFFF6B6B), decorationThickness: 2.4)),
                  SizedBox(width: 20 * u),
                  _moeda(64 * u),
                  SizedBox(width: 12 * u),
                  Text(milhar(preco), style: barlow(72 * u, forte: true, cor: falta ? const Color(0xFFFFB3A6) : const Color(0xFFFFD883))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// Uma seção de itens: três cartões e o botão que abre todos.
  List<Widget> _secao(double u, String cat, String nome) {
    final l = _itens(cat);
    return [
      ..._titulo(u, nome),
      SizedBox(
        height: 400 * u,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, it) in l.take(3).indexed) ...[
            if (i > 0) SizedBox(width: 25 * u),
            SizedBox(width: 349 * u, child: _cartao(u, it, false, () => _abrirItem(cat, i))),
          ],
        ]),
      ),
      if (l.length > 3) ...[
        SizedBox(height: 24 * u),
        Center(
          child: Pressionavel(
            key: Key('loja_todos_$cat'),
            aoTocar: () => _abrirItem(cat, 0),
            child: Semantics(
              button: true,
              child: Container(
                height: 92 * u,
                padding: EdgeInsets.symmetric(horizontal: 48 * u),
                decoration: BoxDecoration(color: const Color(0xFF1B3E83), borderRadius: BorderRadius.circular(46 * u), border: Border.all(color: const Color(0xFFE9AD43), width: 4 * u)),
                child: Center(widthFactor: 1, child: Text('VER TODOS (${l.length})', style: barlow(44 * u, forte: true, cor: const Color(0xFFFFD883)))),
              ),
            ),
          ),
        ),
      ],
      SizedBox(height: _vao * u),
    ];
  }

  // ---------------------------------------------------------------- palco (o item aberto)
  Widget _popup(BuildContext c) => LayoutBuilder(builder: (_, z) {
        const alto = 1692.0;
        final u = min(min(z.maxWidth, 620.0) / 1189, (z.maxHeight - MediaQuery.paddingOf(c).top) / alto);
        return Stack(children: [
          Positioned.fill(child: GestureDetector(key: const Key('loja_fora'), behavior: HitTestBehavior.opaque, onTap: () => Navigator.of(c).pop())),
          Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 1189 * u,
              height: alto * u,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(56 * u)),
                child: MediaQuery.withNoTextScaling(child: Stack(clipBehavior: Clip.none, children: _pecas(c, u))),
              ),
            ),
          ),
        ]);
      });

  List<Widget> _pecas(BuildContext c, double u) {
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: (y - 150) * u, width: w * u, height: h * u, child: f);
    final itens = _itens(_cat), it = _escolhido;
    final vulcao = (it?['previa'] as Map?)?['img'] == 'fbat_vulcao', luz = vulcao ? const Color(0xFFFF9A3C) : const Color(0xFFFFCC63);
    return [
      em(0, 0, 1189, 1488, _arte('salao')),
      em(0, 1434, 1189, 408, _arte('estante')),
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
                ? Center(key: const ValueKey('vazio'), child: _d == null ? SizedBox.square(dimension: 90 * u, child: const CircularProgressIndicator(color: Color(0xFFF7C549))) : Text('Nada à venda agora.', style: barlow(48 * u)))
                : ItemPalco(animado: true, key: ValueKey('${it['id']} $_testa'), item: it, vestido: _testa, personagem: _d?['personagem'] as Map?),
          ),
        ),
      ),
      em(110, 280, 975, 697, IgnorePointer(child: AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: FachoPalco(u * .82, _vivo.value * 60, luz, atras: false))))),
      em(46, 176, 322, 100, _capsula(u, mais: false)),
      Positioned(right: 36 * u, top: 24 * u, child: FecharOuro(key: const Key('loja_fechar'), u: u, tam: 110, aoTocar: () => Navigator.of(c).pop())),
      if (it != null && animacaoDoItem(it) != null) em(981, 604, 180, 152, Respira(ate: 1.06, child: _verPlay(u, animacaoDoItem(it)!)))
      else if (it != null && daParaTestar(it)) em(981, 604, 180, 152, _redondo(u, 'loja_testar', _testa ? Icons.visibility_off_rounded : Icons.face_rounded, _testa ? 'Só a peça' : 'Testar', () => setState(() => _testa = !_testa))),
      // setas, placa e botão
      if (itens.length > 1) ...[
        em(20, 1062, 122, 136, _seta(u, 'loja_antes', false, () => _escolher(_sel - 1, u: u))),
        em(1047, 1062, 122, 136, _seta(u, 'loja_depois', true, () => _escolher(_sel + 1, u: u))),
      ],
      if (it != null) ...[
        em(337, 1062, 516, 198, Toque(key: const Key('loja_placa'), onTap: it['kind'] == 'combo' ? () => _verCombo(it) : null, child: Image.asset('assets/comprar/placa.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium))),
        em(385, 1074, 420, 78, IgnorePointer(child: LetraRelevo(nomeDoItem(it), key: const Key('loja_nome'), tam: 62, u: u))),
        ..._raridade(u, em, it),
        em(378, 1200, 433, 44, IgnorePointer(child: FittedBox(fit: BoxFit.scaleDown, child: Text(it['kind'] == 'combo' ? _resumoDoCombo(it) : tipoDoItem(it), style: barlow(35 * u, cor: const Color(0xFFB6C0D0)))))),
        em(350, 1288, 492, 109, _botao(u, it)),
        if (it['kind'] == 'combo') em(858, 1306, 190, 72, _semDesconto(u, it)),
      ],
      ..._prateleira(u, em, itens),
    ];
  }

  Widget _capsula(double u, {bool mais = true}) => Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 40 * u,
          right: 0,
          top: 9 * u,
          height: 82 * u,
          child: Toque(
            key: Key(mais ? 'loja_saldo' : 'loja_saldo_palco'),
            onTap: _d == null || !mais ? null : () => abrirExtratoTC(context, _d!),
            child: Container(
              padding: EdgeInsets.only(left: 66 * u, right: (mais ? 82 : 34) * u),
              decoration: BoxDecoration(color: const Color(0xFF19326F), borderRadius: BorderRadius.circular(41 * u), border: Border.all(color: const Color(0xFFE9AD43), width: 5 * u), boxShadow: [BoxShadow(color: const Color(0x80000000), offset: Offset(0, 5 * u), blurRadius: 10 * u)]),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(_d == null ? '...' : milhar(_saldo), key: Key(mais ? 'loja_saldo_valor' : 'loja_saldo_palco_valor'), style: barlow(54 * u, forte: true))),
            ),
          ),
        ),
        Positioned(left: -4 * u, top: 0, width: 100 * u, height: 100 * u, child: IgnorePointer(child: _moeda(100 * u))),
        if (mais) Positioned(
          right: 10 * u,
          top: 18 * u,
          child: Pressionavel(
            key: const Key('loja_mais'),
            aoTocar: _irParaMoedas,
            child: Container(
              width: 64 * u,
              height: 64 * u,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF9D272), Color(0xFFE29E32)])),
              child: Icon(Icons.add_rounded, size: 56 * u, color: const Color(0xFF754C18), semanticLabel: 'Ganhar mais TC'),
            ),
          ),
        ),
      ]);

  /// O "+" do saldo: desce até as TickerCoins.
  void _irParaMoedas() {
    setState(() => _chama++);
    final u = min(MediaQuery.sizeOf(context).width, 620.0) / 1189;
    if (_lista.hasClients) _lista.animateTo(min(_lista.position.maxScrollExtent, (124 + _vao + (_itens('combo').isEmpty ? 0 : 1126 + _vao)) * u), duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  Widget _verPlay(double u, Map anim) => _redondo(u, 'loja_ver_animacao', Icons.play_arrow_rounded, anim['kind'] == 'golpe' ? 'Ver setup' : 'Ver festa', () => _verAnimacao(anim));

  /// O botão dourado ao lado do pedestal.
  Widget _redondo(double u, String chave, IconData icone, String nome, VoidCallback aoTocar) => Pressionavel(
        key: Key(chave),
        aoTocar: aoTocar,
        child: Semantics(
          button: true,
          child: Column(children: [
            Container(
              width: 104 * u,
              height: 104 * u,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF9D272), Color(0xFFE29E32)]), boxShadow: [BoxShadow(color: const Color(0xB3FFC348), blurRadius: 24 * u)]),
              child: Icon(icone, size: 78 * u, color: const Color(0xFF935D16)),
            ),
            SizedBox(height: 44 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, style: barlow(38 * u, forte: true).copyWith(shadows: [Shadow(color: Colors.black, blurRadius: 6 * u)])))),
          ]),
        ),
      );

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
            itemBuilder: (_, i) => Padding(padding: EdgeInsets.fromLTRB(16 * u, 13 * u, 16 * u, 9 * u), child: _cartao(u, itens[i], i == _sel, () => _escolher(i, u: u), key: 'palco')),
          ),
        ),
        em(54, 1478, 1081, 240, const IgnorePointer(child: CustomPaint(painter: _Lampadas()))),
      ];

  Widget _cartao(double u, Map<String, dynamic> it, bool sel, VoidCallback aoTocar, {String key = 'loja'}) {
    final marca = it['em_uso'] == true || _tem(it);
    return Semantics(
      button: true,
      selected: sel,
      child: Toque(
        key: Key('${key}_item_${it['id']}'),
        onTap: aoTocar,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20 * u),
            border: Border.all(color: sel ? const Color(0xFFFFD569) : const Color(0xFF4666A1), width: (sel ? 5 : 4) * u),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sel ? const [Color(0xFF372A76), Color(0xFF453083), Color(0xFF28206D)] : const [Color(0xFF1A3675), Color(0xFF224283), Color(0xFF223C76)]),
            boxShadow: [if (sel) BoxShadow(color: const Color(0x99FFC348), blurRadius: 22 * u)],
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
                          child: Row(mainAxisSize: MainAxisSize.min, children: [_moeda(38 * u), SizedBox(width: 8 * u), Text(milhar((it['preco'] as num?) ?? 0), style: barlow(38 * u, forte: true, cor: const Color(0xFFFFD883)))]),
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

  /// O vídeo grátis e os pacotes.
  List<Widget> _moedas(double u) {
    final pacotes = ((_d?['pacotes'] as List?) ?? const []).whereType<Map>().toList();
    const artes = [('moedas', 320.0, 40.0, 184.0, 134.0), ('saco', 594.0, 18.0, 184.0, 170.0), ('cofre', 850.0, 20.0, 220.0, 170.0)];
    const botoes = [299.0, 573.0, 847.0];
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: (y + 14) * u, width: w * u, height: h * u, child: f);
    Widget pula(Widget f) => TweenAnimationBuilder<double>(
          key: ValueKey('chama$_chama'),
          tween: Tween(begin: _chama == 0 ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 700),
          builder: (_, v, filho) => Transform.translate(offset: Offset(0, -26 * u * sin(v * pi * 2).abs() * (1 - v)), child: filho),
          child: f,
        );
    return [
      ..._titulo(u, 'TICKERCOINS'),
      PainelOuro(
        u: u,
        alt: 430 * u,
        cores: const [Color(0xFF3A2993), Color(0xFF1D1A70)],
        child: Stack(children: [
      em(
        6,
        14,
        264,
        400,
        TvAnuncio(
          key: const Key('loja_anuncio'),
          u: u,
          api: widget.api,
          dados: _d?['anuncio'],
          aoGanhar: (n) {
            Som.tocar('moeda');
            aviso(_ctx, 'Você ganhou $n TC!');
            saldoMudou.value++;
          },
        ),
      ),
      // sem a venda aberta no servidor (ou fora do Android) os pacotes são só a vitrine
      for (final (i, p) in pacotes.take(3).indexed) ...[
        em(artes[i].$2, artes[i].$3, artes[i].$4, artes[i].$5, pula(Image.asset('assets/loja/${artes[i].$1}.webp', alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium))),
        em(botoes[i], 186, 226, 60, LetraRelevo(milhar((p['tc'] as num?) ?? 0), tam: 50, u: u, cores: letraBalcao, contorno: const Color(0xFF36466C), grossura: .2)),
        if (_venda)
          em(
            botoes[i],
            262,
            226,
            116,
            BotaoArte(key: Key('loja_pacote_$i'), arte: 'botao_p', aoTocar: () => _comprarPacote(p), child: FittedBox(fit: BoxFit.scaleDown, child: TextoLivre(_precos['tc_${p['tc']}'] ?? 'R\$ ${p['reais']}', style: barlow(52 * u, forte: true)))),
          )
        else ...[
        em(
          botoes[i],
          257,
          226,
          82,
          ColorFiltered(
            colorFilter: const ColorFilter.matrix([.30, .45, .1, 0, 8, .24, .52, .1, 0, 14, .22, .45, .22, 0, 28, 0, 0, 0, 1, 0]),
            child: BotaoArte(key: Key('loja_pacote_$i'), arte: 'botao_p', aoTocar: () => aviso(_ctx, 'Os pacotes de TC chegam em breve.'), child: Text('R\$ ${p['reais']}', style: barlow(48 * u, forte: true))),
          ),
        ),
        em(botoes[i], 340, 226, 48, FittedBox(fit: BoxFit.scaleDown, child: Text('em breve', style: barlow(34 * u, cor: const Color(0xFFC9BDB2))))),
        ],
      ],
        ]),
      ),
      SizedBox(height: 16 * u),
      Center(
        child: Pressionavel(
          key: const Key('loja_extrato'),
          aoTocar: _d == null ? null : () => abrirExtratoTC(context, _d!),
          child: Semantics(button: true, child: Padding(padding: EdgeInsets.symmetric(horizontal: 40 * u, vertical: 14 * u), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.receipt_long_rounded, size: 46 * u, color: const Color(0xFFF2BF56)), SizedBox(width: 12 * u), Text('Ver extrato', style: barlow(44 * u, forte: true, cor: const Color(0xFFF2BF56)))]))),
        ),
      ),
      SizedBox(height: _vao * u),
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
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x66FFE09E), Color(0x1FFFE09E), Color(0x00FFE09E)], stops: [0, .55, 1]).createShader(Offset.zero & z));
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

/// A fita do título de cada seção, com as pontas recortadas.
class _Fita extends CustomPainter {
  const _Fita();

  @override
  void paint(Canvas c, Size z) {
    final h = z.height, d = h * .34, m = h * .05;
    final p = Path()
      ..moveTo(m * 2, m)
      ..lineTo(z.width - m * 2, m)
      ..lineTo(z.width - m * 2 - d, h / 2)
      ..lineTo(z.width - m * 2, h - m)
      ..lineTo(m * 2, h - m)
      ..lineTo(m * 2 + d, h / 2)
      ..close();
    c.drawPath(p.shift(Offset(0, h * .07)), Paint()..color = const Color(0x80050B16)..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .08));
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2C68B8), Color(0xFF18449F)]).createShader(Offset.zero & z));
    c.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .055
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFF5BF47));
  }

  @override
  bool shouldRepaint(_Fita o) => false;
}

/// O fundo da lista: azul da noite com losangos bem discretos.
class _Losangos extends CustomPainter {
  const _Losangos();

  @override
  void paint(Canvas c, Size z) {
    c.drawRect(Offset.zero & z, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A408A), Color(0xFF14306D)]).createShader(Offset.zero & z));
    c.clipRect(Offset.zero & z);
    const l = 62.0, a = 84.0;
    final cheio = Paint()..color = const Color(0x0DFFFFFF);
    for (var j = 0; j * a / 2 < z.height + a; j += 2) {
      for (var x = 0.0; x < z.width + l; x += l) {
        final y = j * a / 2;
        c.drawPath(Path()..moveTo(x, y - a / 2)..lineTo(x + l / 2, y)..lineTo(x, y + a / 2)..lineTo(x - l / 2, y)..close(), cheio);
      }
    }
  }

  @override
  bool shouldRepaint(_Losangos o) => false;
}

/// Os raios de luz atrás do combo.
class _Raios extends CustomPainter {
  const _Raios(this.claro, this.escuro);
  final Color claro, escuro;

  @override
  void paint(Canvas c, Size z) {
    final m = Offset(z.width / 2, z.height * .42), r = z.longestSide;
    c.drawRect(Offset.zero & z, Paint()..shader = RadialGradient(center: const Alignment(0, -.16), radius: .8, colors: [claro, escuro]).createShader(Offset.zero & z));
    c.clipRect(Offset.zero & z);
    final p = Paint()..color = const Color(0x12FFFFFF);
    for (var i = 0; i < 14; i++) {
      final a = i * 2 * pi / 14, b = a + pi / 14;
      c.drawPath(Path()..moveTo(m.dx, m.dy)..lineTo(m.dx + cos(a) * r, m.dy + sin(a) * r)..lineTo(m.dx + cos(b) * r, m.dy + sin(b) * r)..close(), p);
    }
  }

  @override
  bool shouldRepaint(_Raios o) => false;
}
