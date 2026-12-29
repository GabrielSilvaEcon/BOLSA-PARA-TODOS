import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'comprar_tela.dart' show confirmarCompra;
import 'confirmacao.dart';
import 'item_palco.dart' show ItemPalco, daParaTestar;
import 'previa_item.dart';
import 'navegacao.dart' show abrirAba, saldoMudou;
import 'perfil_pecas.dart';
import 'personagem/aro_vip.dart';
import 'personagem/cenario.dart';
import 'personagem/editor_pecas.dart' show FundoPalco, SeloTestar, TituloEditor;
import 'personagem/personagem.dart';
import 'sem_conexao.dart';
import 'comemoracao.dart' show ComemoracaoCapa, verComemoracao;
import 'mesa/golpe_arte.dart' show GolpeCapa;
import 'mesa/golpe_especial.dart' show verGolpe;
import 'som.dart';
import 'visual_batalha.dart' show carregarVisualBatalha, focoDoFundo;
import 'toque.dart';

/// Usa um item visual (ou tira) e avisa as telas que mostram o visual da batalha.
Future<void> usarItemColecao(Api api, String id, {bool tirar = false}) async {
  await api.post('/colecao/usar', {'id': id, if (tirar) 'tirar': true});
  carregarVisualBatalha(api);
}

const _icones = {'avatar': 'rosto', 'cenario': 'paisagem', 'fundo_batalha': 'espadas'};

/// Minha Coleção: tudo o que é visual, em abas e grupos, com o que a pessoa tem, o que está usando e o que falta.
/// Medidas da arte aprovada, em 923 de largura. O servidor (`GET /colecao`) manda a lista pronta, já na ordem.
class ColecaoTela extends StatefulWidget {
  const ColecaoTela({super.key, required this.api, this.aba});
  final Api api;

  /// A aba que abre primeiro: avatar, cenario, velas, fundo_batalha ou golpe.
  final String? aba;

  @override
  State<ColecaoTela> createState() => _ColecaoTelaState();
}

class _ColecaoTelaState extends State<ColecaoTela> {
  Map<String, dynamic>? _d;
  bool _caiu = false;
  String? _motivo;
  late String _aba = widget.aba ?? 'cenario';
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    PecasPersonagem.carregar();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/colecao');
      if (mounted) {
        setState(() {
          _d = r;
          _caiu = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  void _aviso(String t, {TomAviso tom = TomAviso.bom, String? titulo}) => avisar(context, t, tom: tom, titulo: titulo);

  Future<void> _fazer(Future<void> Function() acao, String feito, String som) async {
    if (_ocupado) return;
    _ocupado = true;
    try {
      await acao();
      Som.tocar(som);
      await _carregar();
      if (mounted) _aviso(feito);
    } catch (e) {
      Som.tocar('erro');
      if (mounted) _aviso('$e'.replaceFirst('Exception: ', ''), tom: TomAviso.erro);
    } finally {
      _ocupado = false;
    }
  }

  /// Como a pessoa fica com o item. Se já é dela, dá para usar dali; se não, para comprar (ou diz como se ganha).
  Future<void> _testar(Map<String, dynamic> it) async {
    final soGanha = it['tem'] != true && (it['so_liga'] != null || it['so_em'] is Map);
    Widget corpo(double e) => SizedBox(width: 620 * e, height: 574 * e, child: ItemPalco(item: it, personagem: _d?['personagem'] as Map?, vestido: true));
    if (soGanha || it['em_uso'] == true) await mostrarRecado(context, titulo: '${it['nome']}', corpo: corpo, botao: 'FECHAR');
    if (it['em_uso'] == true || !mounted) return;
    if (soGanha) return _tocar(it);
    if (await perguntar(context, titulo: '${it['nome']}', corpo: corpo, sim: it['tem'] == true ? 'USAR' : 'COMPRAR', nao: 'AGORA NÃO', sinal: SinalConfirma.recado, perigo: false) && mounted) await _tocar(it, vestido: true);
  }

  Future<void> _tocar(Map<String, dynamic> it, {bool vestido = false}) async {
    final id = '${it['id']}', nome = '${it['nome']}';
    if (it['em_uso'] == true) {
      if (it['tira'] != true) return _aviso('Para trocar, use outro item desta coleção.', tom: TomAviso.recado);
      return _fazer(() => usarItemColecao(widget.api, id, tirar: true), '$nome foi guardado.', 'tique');
    }
    if (it['tem'] == true) return _fazer(() => usarItemColecao(widget.api, id), '$nome em uso.', 'ativar');
    if (it['so_em'] is Map) return _aviso('Não se vende sozinho: ${(it['so_em'] as Map)['como']}.', tom: TomAviso.trancado, titulo: nome);
    if (it['so_liga'] != null) return _aviso(comoGanhaLiga(it['so_liga']), tom: TomAviso.trancado, titulo: nome);
    if (_ocupado || !await confirmarCompra(context, it, ((_d?['saldo'] as num?) ?? 0).toInt(), personagem: _d?['personagem'] as Map?, vestido: vestido)) return;
    final req = '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
    await _fazer(() async {
      await widget.api.post('/loja/comprar', {'pid': id, 'req': req});
      saldoMudou.value++;
    }, '$nome agora é seu! Toque em USAR.', 'moeda');
  }

  void _irLoja() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    abrirAba(4);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF122D69),
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .14, .5, 1], colors: [Color(0xFF132B60), Color(0xFF113072), Color(0xFF133983), Color(0xFF112D6C)])),
          child: CustomPaint(
            painter: _Grade(),
            child: SafeArea(
              bottom: false,
              child: MediaQuery.withNoTextScaling(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: LayoutBuilder(builder: (_, c) {
                      final u = c.maxWidth / 923;
                      return Column(children: [
                        _topo(u),
                        Expanded(child: _d == null ? _espera() : _lista(_d!, u)),
                      ]);
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _espera() => _caiu ? SemConexao(aoTentar: _carregar, motivo: _motivo) : const Center(child: CircularProgressIndicator(color: ouroMedio));

  Widget _topo(double u) => Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(49 * u, 20 * u, 49 * u, 34 * u),
          child: Row(children: [
            BotaoRedondo(key: const Key('colecao_voltar'), u: u, icone: Icons.chevron_left_rounded, rotulo: 'Voltar', aoTocar: () => Navigator.of(context).maybePop()),
            Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: TituloEditor('MINHA COLEÇÃO', u: u * 1.03)))),
            BotaoRedondo(key: const Key('colecao_loja'), u: u, icone: Icons.shopping_bag_rounded, rotulo: 'Ir para a Loja', aoTocar: _irLoja, desenho: CustomPaint(size: Size(48 * u, 56 * u), painter: _Sacola())),
          ]),
        ),
        Container(
          height: 3 * u,
          margin: EdgeInsets.symmetric(horizontal: 50 * u),
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x00E6B749), Color(0xFFDCA93E), Color(0xFFF8DB79), Color(0xFFDCA93E), Color(0x00E6B749)])),
        ),
      ]);

  Widget _lista(Map<String, dynamic> d, double u) {
    final abas = ((d['abas'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final aba = abas.firstWhere((a) => a['id'] == _aba, orElse: () => abas.first);
    final cfg = personagemDe(d['personagem']);
    Widget lado(Widget w, double topo) => SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(49 * u, topo * u, 49 * u, 0), child: w));
    return CustomScrollView(
      key: ValueKey('colecao_${aba['id']}'),
      slivers: [
        lado(_resumo(d, cfg, u), 38),
        lado(_abas(abas, '${aba['id']}', u), 36),
        for (final (i, g) in ((aba['grupos'] as List?) ?? const []).cast<Map<String, dynamic>>().indexed) ...[
          lado(_tituloGrupo(g, u), i == 0 ? 35 : 44),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(49 * u, 29 * u, 49 * u, 0),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 28.5 * u, crossAxisSpacing: 28 * u, mainAxisExtent: 317 * u),
              delegate: SliverChildListDelegate([
                for (final it in ((g['itens'] as List?) ?? const []).cast<Map<String, dynamic>>())
                  _Cartao(key: Key('colecao_${it['id']}'), it: it, cfg: cfg, u: u, aoTocar: () => _tocar(it), aoTestar: daParaTestar(it) ? () => _testar(it) : null),
              ]),
            ),
          ),
        ],
        SliverToBoxAdapter(child: SizedBox(height: 60 * u + MediaQuery.paddingOf(context).bottom)),
      ],
    );
  }

  Widget _resumo(Map d, Map<String, String> cfg, double u) {
    final tem = ((d['tem'] as num?) ?? 0).toInt(), total = ((d['total'] as num?) ?? 0).toInt(), pct = total == 0 ? 0.0 : tem / total;
    return Container(
      height: 241 * u,
      padding: EdgeInsets.all(4.5 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30 * u),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1C24D), Color(0xFFD29531)]),
        boxShadow: [BoxShadow(color: const Color(0x73050B16), blurRadius: 14 * u, offset: Offset(0, 6 * u))],
      ),
      child: Container(
        padding: EdgeInsets.all(5 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(26 * u), color: const Color(0xFF193E80)),
        child: Container(
          padding: EdgeInsets.only(left: 30 * u, right: 27 * u),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21 * u),
            border: Border.all(color: const Color(0xFF2B60A1), width: 2.5 * u),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1D5093), Color(0xFF1B468B), Color(0xFF1B3C7F)]),
          ),
          child: Row(children: [
            _Moeda(cfg: cfg, u: u),
            SizedBox(width: 36 * u),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text('$tem de $total itens', key: const Key('colecao_total'), style: rubik(54 * u, p: FontWeight.w600, sombra: [Shadow(color: const Color(0x80050B16), blurRadius: 4 * u, offset: Offset(0, 3 * u))]))),
                SizedBox(height: 12 * u),
                _Barra(pct, u: u),
                SizedBox(height: 12 * u),
                Text('${(pct * 100).round()}% completa', style: rubik(33 * u, cor: const Color(0xFF74A9DC))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _abas(List<Map<String, dynamic>> abas, String atual, double u) => SizedBox(
        height: 113 * u,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20 * u),
                border: Border.all(color: const Color(0xFF2C579E), width: 3.5 * u),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A428A), Color(0xFF183D83)]),
              ),
            ),
          ),
          Row(children: [
            for (final (i, a) in abas.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: a['id'] == atual,
                  child: Toque(
                    key: Key('colecao_aba_${a['id']}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Som.tocar('tique');
                      setState(() => _aba = '${a['id']}');
                    },
                    child: Container(
                      decoration: a['id'] == atual
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(18 * u),
                              border: Border.all(color: const Color(0xFFEFC14C), width: 4 * u),
                              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2761A1), Color(0xFF1E519A)]),
                              boxShadow: [BoxShadow(color: const Color(0x80EFC14C), blurRadius: 16 * u)],
                            )
                          : BoxDecoration(border: Border(right: BorderSide(color: i < abas.length - 1 && abas[i + 1]['id'] != atual ? const Color(0xFF2C579E) : Colors.transparent, width: 3 * u))),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(
                          height: 47 * u,
                          child: a['id'] == 'golpe'
                              ? Icon(Icons.bolt_rounded, size: 54 * u, color: const Color(0xFFF7C549))
                              : _icones[a['id']] == null
                              ? CustomPaint(size: Size(53 * u, 46 * u), painter: _Barrinhas())
                              : Image.asset('assets/perfil/col_${_icones[a['id']]}.webp', height: 46 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                        ),
                        SizedBox(height: 4 * u),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('${a['nome']}'.toUpperCase(), maxLines: 1, style: rubik(29 * u, p: FontWeight.w500, cor: a['id'] == atual ? Colors.white : const Color(0xFFB0BFD1))),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      );

  Widget _tituloGrupo(Map g, double u) {
    final tem = ((g['tem'] as num?) ?? 0).toInt(), total = ((g['total'] as num?) ?? 0).toInt();
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TextoOuro('${g['nome']}'.toUpperCase(), tam: 40 * u)))),
        SizedBox(width: 12 * u),
        Text('$tem de $total', style: rubik(33 * u, cor: const Color(0xFFC2CDDC))),
      ]),
      SizedBox(height: 9 * u),
      _Barra(total == 0 ? 0 : tem / total, u: u),
    ]);
  }
}

/// A moeda dourada com o rosto do jogador (172 de diâmetro na arte).
class _Moeda extends StatelessWidget {
  const _Moeda({required this.cfg, required this.u});
  final Map<String, String> cfg;
  final double u;
  @override
  Widget build(BuildContext context) {
    BoxDecoration disco(List<Color> c) => BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c));
    return AroVip(
      de: cfg,
      child: Container(
        width: 172 * u,
        height: 172 * u,
        padding: EdgeInsets.all(7 * u),
        decoration: disco(const [Color(0xFFFAD560), Color(0xFFD18E2A)]).copyWith(boxShadow: [BoxShadow(color: const Color(0x80050B16), blurRadius: 10 * u, offset: Offset(0, 5 * u))]),
        child: ClipOval(child: ColoredBox(color: const Color(0xFFE9AE39), child: PersonagemFigura(cfg: cfg, tamanho: 158 * u, busto: true))),
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra(this.pct, {required this.u});
  final double pct, u;
  @override
  Widget build(BuildContext context) => Container(
        height: 21 * u,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(11 * u), color: const Color(0x66091A33), border: Border.all(color: const Color(0xFFC7993D), width: 2 * u)),
        child: LayoutBuilder(
          builder: (_, c) => Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: pct <= 0 ? 0 : max(c.maxWidth * pct.clamp(0.0, 1.0), 17 * u),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(9 * u), gradient: const LinearGradient(colors: [Color(0xFFD29430), Color(0xFFECBB46), Color(0xFFFCE187)])),
            ),
          ),
        ),
      );
}

/// Um item: a arte, o nome e a faixa do que dá para fazer com ele.
class _Cartao extends StatelessWidget {
  const _Cartao({super.key, required this.it, required this.cfg, required this.u, required this.aoTocar, this.aoTestar});
  final Map<String, dynamic> it;
  final VoidCallback? aoTestar;
  final Map<String, String> cfg;
  final double u;
  final VoidCallback aoTocar;

  Widget _arte() {
    final p = (it['previa'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    if (p['campo'] == 'cenario') return CenarioPerfil('${p['peca']}', desenho: (calmo) => FundoPalco(368 * u / 1125, calmo: calmo));
    if (p['tipo'] == 'avatar') return Align(alignment: const Alignment(.2, 0), child: SizedBox.square(dimension: 156 * u, child: PecaSozinha('${p['campo']}', '${p['peca']}', cfg: cfg, disco: true)));
    if (p['tipo'] == 'comemoracao') return Padding(padding: EdgeInsets.all(5 * u), child: ComemoracaoCapa('${p['comemoracao']}', cfg: cfg));
    if (p['tipo'] == 'golpe') return Padding(padding: EdgeInsets.all(5 * u), child: GolpeCapa('${p['golpe']}', cfg: cfg));
    if (p['img'] is String) return Image.asset('assets/batalha/${p['img']}.webp', fit: BoxFit.cover, alignment: focoDoFundo(p['img']), filterQuality: FilterQuality.medium);
    return Center(child: PreviaItem(p, tamanho: 140 * u));
  }

  @override
  Widget build(BuildContext context) {
    final uso = it['em_uso'] == true, tem = it['tem'] == true;
    final previa = (it['previa'] as Map?) ?? const {};
    final miudo = previa['tipo'] == 'velas' || previa['tipo'] == 'golpe' || previa['tipo'] == 'comemoracao' || (previa['tipo'] == 'avatar' && previa['campo'] != 'cenario'); // no meio, o cadeado taparia o rosto e as cores
    final arte = ClipRRect(
      borderRadius: BorderRadius.circular(13 * u),
      child: SizedBox(
        width: 368 * u,
        height: 159 * u,
        child: Stack(fit: StackFit.expand, children: [
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3677A8), Color(0xFF1E4B98)]))),
          _arte(),
          if (!tem) ColoredBox(color: Color(miudo ? 0x40183D83 : 0x7A183D83)),
          if (!tem)
            Align(
              alignment: miudo ? const Alignment(.94, .86) : Alignment.center,
              child: Image.asset('assets/perfil/col_cadeado.webp', height: (miudo ? 56 : 82) * u, filterQuality: FilterQuality.medium),
            ),
        ]),
      ),
    );
    return Semantics(
      button: true,
      label: '${it['nome']}, ${uso ? 'em uso' : tem ? 'usar' : it['so_em'] is Map ? '${(it['so_em'] as Map)['como']}' : it['so_liga'] != null ? 'ganhe na Liga ${it['so_liga']}' : '${it['preco']} TC'}',
      excludeSemantics: true,
      child: Pressionavel(
        aoTocar: aoTocar,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24 * u),
                border: Border.all(color: uso ? const Color(0xFFE6B544) : tem ? const Color(0xFF2B5B9E) : const Color(0xFF2A519B), width: 4 * u),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: tem ? const [Color(0xFF1D4D90), Color(0xFF1E4587)] : const [Color(0xFF1D478D), Color(0xFF1C3C80)]),
                boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 10 * u, offset: Offset(0, 5 * u))],
              ),
            ),
          ),
          Positioned(left: 15 * u, right: 15 * u, top: 15 * u, height: 159 * u, child: FittedBox(fit: BoxFit.fill, child: arte)),
          Positioned(
            left: 16 * u,
            right: 16 * u,
            top: 182 * u,
            height: 46 * u,
            child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('${it['nome']}', maxLines: 1, style: rubik(36 * u, p: FontWeight.w500, sombra: [Shadow(color: const Color(0x80050B16), blurRadius: 3 * u, offset: Offset(0, 2 * u))])))),
          ),
          Positioned(left: (uso ? 4 : 23) * u, right: (uso ? 4 : 23) * u, top: 237.5 * u, height: 60 * u, child: _faixa(uso, tem)),
          if (previa['tipo'] == 'golpe' || previa['tipo'] == 'comemoracao')
            Positioned(
              left: 8 * u,
              top: 8 * u,
              child: IconButton(
                key: Key('ver_${it['id']}'),
                tooltip: tr('Ver ${it['nome']}'),
                padding: EdgeInsets.all(6 * u),
                constraints: const BoxConstraints(),
                onPressed: () => previa['tipo'] == 'golpe'
                    ? verGolpe(context, golpe: '${previa['golpe']}', nome: '${it['nome']}', personagem: cfg)
                    : verComemoracao(context, tipo: '${previa['comemoracao']}', nome: '${it['nome']}', personagem: cfg),
                icon: Icon(Icons.play_circle_fill_rounded, size: 70 * u, color: const Color(0xFFFFD569), shadows: const [Shadow(color: Colors.black, blurRadius: 8)]),
              ),
            ),
          if (aoTestar != null)
            Positioned(
              left: 0,
              top: 0,
              child: Toque(
                key: Key('testar_${it['id']}'),
                behavior: HitTestBehavior.opaque,
                onTap: aoTestar,
                child: Padding(padding: EdgeInsets.fromLTRB(22 * u, 22 * u, 22 * u, 40 * u), child: SeloTestar(u: u * .95)),
              ),
            ),
          if (uso) Positioned(right: 20 * u, top: 21 * u, child: Image.asset('assets/perfil/col_selo.webp', width: 64 * u, filterQuality: FilterQuality.medium)),
          if (it['novo'] == true)
            Positioned(
              right: -1 * u,
              top: 0,
              width: 127 * u,
              height: 63 * u,
              child: CustomPaint(
                painter: _Fita(u),
                child: Padding(padding: EdgeInsets.only(left: 22 * u, bottom: 14 * u), child: Center(child: Text('NOVO', style: rubik(28 * u, p: FontWeight.w600)))),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _faixa(bool uso, bool tem) {
    if (uso) {
      return Container(
        alignment: Alignment.center,
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFE9B744), Color(0xFFD39630), Color(0xFFF6D05B), Color(0xFFF1C650), Color(0xFFD39630), Color(0xFFE9B744)], stops: [0, .16, .45, .62, .87, 1])),
        child: Text('EM USO', style: rubik(32 * u, p: FontWeight.w600, cor: const Color(0xFF654716))),
      );
    }
    if (tem) {
      return Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12 * u),
          border: Border.all(color: const Color(0xFF55BC6C), width: 2.5 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4CB462), Color(0xFF38994E), Color(0xFF2B8644)]),
          boxShadow: [BoxShadow(color: const Color(0xFF1B5E34), offset: Offset(0, 4 * u))],
        ),
        child: Text('USAR', style: rubik(32 * u, p: FontWeight.w600, sombra: [Shadow(color: const Color(0x99103A1E), blurRadius: 3 * u, offset: Offset(0, 2 * u))])),
      );
    }
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(13 * u), color: const Color(0x33101F3C), border: Border.all(color: const Color(0xFF2D54A0), width: 3 * u)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (it['so_em'] is! Map) Image.asset(it['so_liga'] != null ? 'assets/inicio/trofeu.webp' : 'assets/moedas/tc.webp', width: 37 * u, filterQuality: FilterQuality.medium),
          if (it['so_em'] is! Map) SizedBox(width: 11 * u),
          if (it['so_em'] case final Map onde)
            Text('${onde['texto']}', style: rubik(29 * u, p: FontWeight.w500, cor: const Color(0xFFF5C451)))
          else if (it['so_liga'] != null) // só se ganha entrando na liga
            Text('Liga ${it['so_liga']}', style: rubik(30 * u, p: FontWeight.w500, cor: const Color(0xFFF5C451)))
          else
            Text('${it['preco']} TC', style: rubik(32 * u, p: FontWeight.w500, cor: const Color(0xFFB184F2))),
        ]),
      ),
    );
  }
}

/// A fita vermelha "NOVO" dobrada no canto do cartão.
class _Fita extends CustomPainter {
  _Fita(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(w - 24 * u, 0)
      ..quadraticBezierTo(w, 0, w, 24 * u)
      ..lineTo(w, h)
      ..quadraticBezierTo(w - 3 * u, 49 * u, w - 18 * u, 49 * u)
      ..lineTo(36 * u, 49 * u)
      ..quadraticBezierTo(23 * u, 49 * u, 19 * u, 32 * u)
      ..quadraticBezierTo(14 * u, 6 * u, 0, 0)
      ..close();
    c.drawShadow(p, const Color(0xFF0D214F), 3 * u, true);
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEE5A50), Color(0xFFC93A36)]).createShader(Offset.zero & s));
  }

  @override
  bool shouldRepaint(_Fita o) => o.u != u;
}

/// As quatro barras do gráfico da aba (53 x 46 na arte).
class _Barrinhas extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 53;
    for (final (x, t0, c0, c1, t1, alta) in const [(5.0, 14.0, 20.0, 38.0, 45.0, false), (19.0, 4.0, 10.0, 31.0, 38.0, true), (33.0, 12.0, 18.0, 38.0, 45.0, false), (47.0, 0.0, 6.0, 28.0, 35.0, true)]) {
      final cor = alta ? const Color(0xFF35B45C) : const Color(0xFFE2605E);
      c.drawLine(Offset(x * k, t0 * k), Offset(x * k, t1 * k), Paint()..color = cor..strokeWidth = 2 * k);
      final r = RRect.fromRectAndRadius(Rect.fromLTRB((x - 4.8) * k, c0 * k, (x + 4.8) * k, c1 * k), Radius.circular(1.5 * k));
      c.drawRRect(r, Paint()..shader = LinearGradient(colors: [Color.lerp(cor, Colors.white, .22)!, cor, Color.lerp(cor, Colors.black, .22)!]).createShader(r.outerRect));
    }
  }

  @override
  bool shouldRepaint(_Barrinhas o) => false;
}

/// A sacola da Loja (o dourado vem do botão).
class _Sacola extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height, k = w / 48;
    final p = Paint()..color = Colors.white;
    c.drawPath(
        Path.combine(
            PathOperation.difference,
            Path()
              ..moveTo(6 * k, 14 * k)
              ..lineTo(w - 6 * k, 14 * k)
              ..quadraticBezierTo(w - 3 * k, 14 * k, w - 2.6 * k, 17 * k)
              ..lineTo(w, h - 6 * k)
              ..quadraticBezierTo(w, h, w - 5 * k, h)
              ..lineTo(5 * k, h)
              ..quadraticBezierTo(0, h, 0, h - 6 * k)
              ..lineTo(2.6 * k, 17 * k)
              ..quadraticBezierTo(3 * k, 14 * k, 6 * k, 14 * k)
              ..close(),
            Path()
              ..addArc(Rect.fromCircle(center: Offset(w / 2, 22 * k), radius: 10 * k), 0, pi)
              ..arcTo(Rect.fromCircle(center: Offset(w / 2, 22 * k), radius: 6.5 * k), pi, -pi, false)
              ..close()),
        p);
    c.drawPath(
        Path()
          ..moveTo(14 * k, 15 * k)
          ..lineTo(14 * k, 11 * k)
          ..arcToPoint(Offset(34 * k, 11 * k), radius: Radius.circular(10 * k))
          ..lineTo(34 * k, 15 * k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6 * k
          ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Sacola o) => false;
}

/// A grade fininha do fundo.
class _Grade extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0x0F6FB6E8)..strokeWidth = 1, l = min(s.width, 520.0) / 16;
    for (var x = l; x < s.width; x += l) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), p);
    }
    for (var y = l; y < s.height; y += l) {
      c.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grade o) => false;
}
