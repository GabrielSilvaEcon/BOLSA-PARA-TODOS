import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;

import '../idioma/pecas.dart';

import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_guerra_dados.dart';
import 'cla_guerra_placar.dart';
import 'cla_inicio.dart' show paraCentavos;
import 'cla_pecas.dart';
import 'cla_tema.dart';

/// Operar na guerra, em tela cheia: o relógio, a disputa, o gráfico do ativo sorteado, as posições abertas e COMPRAR / VENDER.
/// O app só pede a ordem; preço, lucro e limites são do servidor. Quando a guerra acaba, a tela fecha sozinha.
class ClaGuerraJogar extends StatefulWidget {
  const ClaGuerraJogar({super.key, required this.api, required this.clanId, this.eu = '', this.pessoas = const {}, this.inicial});
  final ClaApi api;
  final String clanId, eu;
  final Map<String, Map> pessoas;
  final DadosGuerra? inicial;
  @override
  State<ClaGuerraJogar> createState() => _ClaGuerraJogarState();
}

class _ClaGuerraJogarState extends State<ClaGuerraJogar> {
  late final _d = DadosGuerra(widget.api, widget.clanId, comGrafico: true)..e = widget.inicial?.e;
  String? _ocupado; // 'compra', 'venda' ou o id da posição que está fechando
  final _valor = TextEditingController();
  String _chave = chaveOp();
  Timer? _some;
  (String, bool)? _aviso; // texto e se é erro: aparece logo acima dos botões, sem cobrir COMPRAR e VENDER
  bool _saindo = false;

  @override
  void initState() {
    super.initState();
    _d.addListener(_acabou);
    _d.ligar();
  }

  void _acabou() {
    if (_saindo || !mounted || _d.e == null || _d.aoVivo) return;
    _saindo = true;
    final rota = ModalRoute.of(context), nav = Navigator.of(context);
    if (rota == null) return;
    nav.popUntil((r) => r == rota); // fecha antes o que estiver por cima (o placar)
    nav.pop();
  }

  @override
  void dispose() {
    _d.dispose();
    _some?.cancel();
    _valor.dispose();
    super.dispose();
  }

  Future<void> _pedir(String quem, Future<String?> Function() acao) async {
    if (_ocupado != null) return;
    setState(() => _ocupado = quem);
    try {
      final msg = await acao();
      await _d.carregar(silencioso: true);
      if (msg != null) _dizer(msg);
    } catch (e) {
      _dizer(e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  void _dizer(String t, {bool erro = false}) {
    if (!mounted) return;
    _some?.cancel();
    _some = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _aviso = null);
    });
    setState(() => _aviso = (t, erro));
  }

  void _ordem(String lado) {
    final v = paraCentavos(_valor.text);
    if (v == null || v <= 0) {
      _dizer('Informe quanto da banca usar.', erro: true);
      return;
    }
    FocusScope.of(context).unfocus();
    _pedir(lado, () async {
      await widget.api.abrirOrdem(widget.clanId, _d.moeda, lado, v, _chave);
      _chave = chaveOp();
      _valor.clear();
      return lado == 'compra' ? 'Compra aberta.' : 'Venda aberta.';
    });
  }

  void _fechar(String id) => _pedir(id, () async {
        final r = await widget.api.fecharPosicao(widget.clanId, id);
        return r['pnl'] == null ? null : 'Posição fechada: ${tcentavos(r['pnl'] as num, sinal: true)}';
      });

  void _placar() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaGuerraPlacar(api: widget.api, clanId: widget.clanId, eu: widget.eu, pessoas: widget.pessoas, inicial: _d)));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0F1B2C),
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(
            builder: (context, z) => ListenableBuilder(listenable: _d, builder: (context, _) => _tela(context, z)),
          ),
        ),
      );

  Widget _tela(BuildContext context, BoxConstraints z) {
    final u = escalaCla(z.maxWidth), lado = (z.maxWidth - 1189 * u) / 2 + 46 * u;
    final apertado = z.maxHeight < 420; // teclado aberto ou celular deitado: o topo sai para caber a ordem
    return Column(children: [
      if (!apertado)
        TopoCla(
          u: u,
          titulo: 'GUERRA',
          etiqueta: _d.aoVivo ? const EtiquetaAoVivo() : null,
          sob: Text(_d.contagem(), key: const Key('gv_contagem'), style: rubik(56 * u, p: FontWeight.w500, cor: claroGuerra)),
          direita: RedondoCla(key: const Key('gv_trofeu'), u: u, icone: Icons.emoji_events_rounded, tam: 62, rotulo: 'Placar', aoTocar: _placar),
        )
      else
        SizedBox(height: MediaQuery.paddingOf(context).top),
      if (_d.e == null)
        Expanded(child: ClaEstado(carregando: _d.erro == null, erro: _d.erro, aoTentar: _d.carregar))
      else ...[
        Expanded(
          child: Stack(children: [
            LayoutBuilder(
              builder: (_, c) => RefreshIndicator(
                onRefresh: _d.carregar,
                child: ListView(padding: EdgeInsets.fromLTRB(lado, 47 * u, lado, 34 * u), children: _corpo(u, c.maxHeight)),
              ),
            ),
              if (_aviso != null)
                Positioned(
                  left: lado,
                  right: lado,
                  bottom: 16 * u,
                  child: IgnorePointer(
                    child: Semantics(
                      liveRegion: true,
                      child: Container(
                        key: const Key('gv_aviso'),
                        padding: EdgeInsets.symmetric(horizontal: 34 * u, vertical: 26 * u),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24 * u),
                          color: _aviso!.$2 ? const Color(0xFF5A1F26) : const Color(0xFF1C5A38),
                          border: Border.all(color: _aviso!.$2 ? vermelhoGuerra : verdeGuerra, width: 3.5 * u),
                          boxShadow: [BoxShadow(color: const Color(0x99050B16), blurRadius: 20 * u, offset: Offset(0, 6 * u))],
                        ),
                        child: Text(_aviso!.$1, textAlign: TextAlign.center, style: rubik(36 * u, p: FontWeight.w500, cor: claroGuerra)),
                      ),
                    ),
                  ),
                ),
          ]),
        ),
        _rodape(u),
      ],
    ]);
  }

  List<Widget> _corpo(double u, double altura) {
    final pos = _d.lista(_d.eu['posicoes']);
    // o gráfico fica com o que sobra da tela; em tela baixa a parte de cima rola
    final grafico = (altura / u - (47 + 200 + 47 + 120 + 34) - math.max(1, pos.length) * 141 + 22).clamp(720.0, 1098.0) * u;
    return [
      _disputa(u),
      SizedBox(height: 47 * u),
      _painelGrafico(u, grafico, pos),
      SizedBox(height: 47 * u),
      Align(alignment: Alignment.centerLeft, child: TextoOuro('ABERTAS ${pos.length}/${_d.regras['max_abertas'] ?? 6}', key: const Key('gv_abertas'), tam: 43 * u)),
      SizedBox(height: 22 * u),
      if (pos.isEmpty)
        PainelGuerra(
          u: u,
          alt: 119 * u,
          padding: EdgeInsets.symmetric(horizontal: 36 * u),
          child: Center(child: Text('Nenhuma posição aberta. No fim da guerra elas fecham sozinhas.', key: const Key('gv_sem_posicoes'), textAlign: TextAlign.center, style: rubik(30 * u, cor: apagadoGuerra))),
        ),
      for (final (i, p) in pos.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 22 * u), child: _posicao(p, u)),
    ];
  }

  /// A colocação do clã, o meu retorno e o meu patrimônio na guerra.
  Widget _disputa(double u) {
    final lugar = _d.meuCla['posicao'] as num?, ret = _d.eu['retorno_pct'] as num?;
    Widget dado(String t, Widget v, {CrossAxisAlignment lado = CrossAxisAlignment.center}) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: lado, children: [Text(t, style: rubik(34 * u, cor: apagadoGuerra)), SizedBox(height: 11 * u), v]),
        );
    final risco = Container(width: 3 * u, height: 105 * u, color: const Color(0xFF2D5670));
    return PainelGuerra(
      u: u,
      ouro: true,
      alt: 200 * u,
      child: Row(children: [
        SizedBox(
          width: 387 * u,
          child: Padding(
            padding: EdgeInsets.only(left: 42 * u, right: 12 * u),
            child: Row(children: [
              SizedBox(width: 91 * u, height: 112 * u, child: FittedBox(child: BrasaoClan(brasao: _d.meuCla['brasao'] as String?, tamanho: 91 * u))),
              SizedBox(width: 26 * u),
              Expanded(child: Align(alignment: Alignment.centerLeft, child: dado('SEU CLÃ', TextoOuro(lugar == null ? 'sem nota' : '$lugarº lugar', key: const Key('gv_lugar'), tam: 50 * u), lado: CrossAxisAlignment.start))),
            ]),
          ),
        ),
        risco,
        SizedBox(width: 306 * u, child: Padding(padding: EdgeInsets.symmetric(horizontal: 12 * u), child: dado('VOCÊ', Text(pctGuerra(ret), key: const Key('gv_retorno'), style: rubik(50 * u, p: FontWeight.w500, cor: corGuerra(ret)))))),
        risco,
        Expanded(child: Padding(padding: EdgeInsets.symmetric(horizontal: 16 * u), child: dado('PATRIMÔNIO', Text(tcentavos(_d.eu['patrimonio'] as num?), key: const Key('gv_patrimonio'), style: rubik(48 * u, p: FontWeight.w500, cor: claroGuerra))))),
      ]),
    );
  }

  Widget _painelGrafico(double u, double altura, List<Map> pos) {
    final preco = _d.preco, todas = _d.barras;
    final barras = todas.length > PintorBarras.maximo ? todas.sublist(todas.length - PintorBarras.maximo) : todas;
    final ultimo = preco?.toDouble() ?? barras.lastOrNull?.f;
    final varia = barras.isEmpty || barras.first.a <= 0 || ultimo == null ? null : (ultimo / barras.first.a - 1) * 100;
    Widget cabe(Widget w, Alignment a) => FittedBox(fit: BoxFit.scaleDown, alignment: a, child: w);
    return PainelGuerra(
      u: u,
      ouro: true,
      alt: altura,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(42 * u, 47 * u, 43 * u, 0),
          child: SizedBox(
            height: 134 * u,
            child: Row(children: [
              MoedaGuerra(_d.moeda, key: const Key('gv_ativo'), tam: 130 * u),
              SizedBox(width: 30 * u),
              Expanded(
                flex: 41,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  cabe(SizedBox(width: 274 * u, child: EtiquetaOuro('ATIVO SORTEADO', u: u, alt: 51, tam: 30, borda: 18)), Alignment.centerLeft),
                  SizedBox(height: 9 * u),
                  Expanded(child: cabe(Text(_d.nomeAtivo, key: const Key('gv_ativo_nome'), style: rubik(59 * u, p: FontWeight.w500, cor: claroGuerra)), Alignment.centerLeft)),
                ]),
              ),
              SizedBox(width: 20 * u),
              Expanded(
                flex: 59,
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: cabe(Text(preco == null ? 'Preço indisponível' : 'US\$ ${precoGuerra(preco)}', key: const Key('gv_preco'), style: rubik(60 * u, p: FontWeight.w500, cor: claroGuerra)), Alignment.centerRight)),
                  if (varia != null) Semantics(label: 'Variação no gráfico', child: Text(pctGuerra(varia), key: const Key('gv_variacao'), style: rubik(44 * u, p: FontWeight.w500, cor: corGuerra(varia)))),
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(42 * u, 50 * u, 42 * u, 45 * u),
          child: Row(children: [
            for (final (i, t) in const ['1m', '5m', '15m', '1h'].indexed) ...[if (i > 0) SizedBox(width: 24 * u), Expanded(child: _tempo(t, u))],
          ]),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(36 * u, 0, 25 * u, 39 * u),
            child: CustomPaint(
              key: const Key('gv_grafico'),
              painter: PintorBarras(barras, ultimo, u, [for (final p in pos) if (p['preco'] is num) (compra: p['lado'] == 'compra', preco: (p['preco'] as num).toDouble())]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _tempo(String t, double u) {
    final aceso = _d.intervalo == t;
    if (aceso) return BotaoGuerra(t, key: Key('gv_tempo_$t'), alt: 87 * u, cor: CorBotao.ouro, tam: 38 * u, aceso: true, aoTocar: () {});
    return Semantics(
      button: true,
      child: GestureDetector(
        key: Key('gv_tempo_$t'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _d.trocarIntervalo(t),
        child: Container(
          height: 87 * u,
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20 * u), color: const Color(0xFF143449), border: Border.all(color: const Color(0xFF2A546C), width: 3.5 * u)),
          child: Text(t, style: rubik(38 * u, cor: const Color(0xFFB4C6D2))),
        ),
      ),
    );
  }

  Widget _posicao(Map p, double u) {
    final compra = p['lado'] == 'compra', pnl = p['pnl'] as num?, id = '${p['id']}';
    return PainelGuerra(
      u: u,
      alt: 119 * u,
      padding: EdgeInsets.only(left: 35 * u, right: 30 * u),
      child: Row(children: [
        CustomPaint(size: Size(31 * u, 24 * u), painter: SetaCla(compra, compra ? verdeGuerra : vermelhoGuerra)),
        SizedBox(width: 23 * u),
        Expanded(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(flex: 3, child: FittedBox(fit: BoxFit.scaleDown, child: Text('${compra ? 'COMPRA' : 'VENDA'} · ${tcentavos(p['valor'] as num?)}', style: rubik(37 * u, cor: claroGuerra)))),
            SizedBox(width: 20 * u),
            Flexible(flex: 2, child: FittedBox(fit: BoxFit.scaleDown, child: Text(tcentavos(pnl, sinal: true), style: rubik(37 * u, cor: corGuerra(pnl))))),
          ]),
        ),
        SizedBox(width: 37 * u),
        SizedBox(width: 159 * u, child: BotaoGuerra('FECHAR', key: ValueKey('gv_fechar_$id'), alt: 67 * u, cor: CorBotao.ceu, tam: 28.5 * u, ocupado: _ocupado == id, aoTocar: _ocupado != null ? null : () => _fechar(id))),
      ]),
    );
  }

  Widget _rodape(double u) {
    final caixa = (_d.eu['caixa'] as num?)?.toInt() ?? 0, custo = (_d.regras['custo_pct'] as num?) ?? 0;
    OutlineInputBorder borda(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(16 * u), borderSide: BorderSide(color: c, width: 3 * u));
    Widget pct(int p, double larg) => Semantics(
          button: true,
          child: GestureDetector(
            key: ValueKey('gv_pct_$p'),
            behavior: HitTestBehavior.opaque,
            // 100% deixa uma folga para o custo de abertura
            onTap: () => setState(() => _valor.text = tcentavos((caixa * p / 100 * (p == 100 ? 1 - custo * 2 / 100 : 1)).floor()).replaceAll('T\$ ', '')),
            child: Container(
              width: larg * u,
              height: 78 * u,
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * u), border: Border.all(color: const Color(0xFF35596F), width: 3 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF264C63), Color(0xFF1B3A50)])),
              child: Text('$p%', style: rubik(34.5 * u, cor: claroGuerra)),
            ),
          ),
        );
    return RodapeCla(
      u: u,
      padding: const EdgeInsets.fromLTRB(46, 32, 46, 46),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  SizedBox(width: 271 * u, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Livre ${tcentavos(caixa)}', key: const Key('gv_livre'), style: rubik(35.5 * u, cor: const Color(0xFF9FB9CC))))),
                  SizedBox(width: 35 * u),
                  Expanded(
                    child: SizedBox(
                      height: 78 * u,
                      child: TextField(
                        key: const Key('gv_valor'),
                        controller: _valor,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        expands: true,
                        maxLines: null,
                        textAlignVertical: TextAlignVertical.center,
                        cursorColor: ClaCores.ouro,
                        style: rubik(37.5 * u, cor: claroGuerra),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xFF122131),
                          hintText: '0,00',
                          hintStyle: rubik(37.5 * u, cor: const Color(0xFF5F7588)),
                          prefixIcon: Padding(padding: EdgeInsets.only(left: 24 * u, right: 8 * u), child: Text('T\$', style: rubik(37.5 * u, cor: claroGuerra))),
                          prefixIconConstraints: const BoxConstraints(),
                          contentPadding: EdgeInsets.only(right: 14 * u),
                          enabledBorder: borda(const Color(0xFF2B4A61)),
                          focusedBorder: borda(const Color(0xFFB08B4E)),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 25 * u),
                  pct(25, 122),
                  SizedBox(width: 25 * u),
                  pct(50, 122),
                  SizedBox(width: 25 * u),
                  pct(100, 135),
                ]),
                SizedBox(height: 32 * u),
                Row(children: [
                  for (final (i, lado, t, k) in const [(0, 'compra', 'COMPRAR', 'gv_comprar'), (1, 'venda', 'VENDER', 'gv_vender')]) ...[
                    if (i == 1) SizedBox(width: 35 * u),
                    Expanded(child: BotaoGuerra(t, key: Key(k), alt: 113 * u, cor: i == 0 ? CorBotao.verde : CorBotao.vermelho, tam: 43.5 * u, seta: i == 0, ocupado: _ocupado == lado, aoTocar: _ocupado != null ? null : () => _ordem(lado))),
                  ],
                ]),
      ]),
    );
  }
}

/// O gráfico: grade em preços redondos, barras verdes e vermelhas, a linha pontilhada no preço atual e uma linha em cada entrada aberta.
class PintorBarras extends CustomPainter {
  PintorBarras(this.barras, this.atual, this.u, [this.entradas = const []]);
  static const maximo = 38;
  final List<BarraPreco> barras;
  final double? atual;
  final double u;
  final List<({bool compra, double preco})> entradas;

  static String _numero(double v, int casas) {
    final s = v.toStringAsFixed(casas).split('.');
    return s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.') + (s.length > 1 ? ',${s[1]}' : '');
  }

  TextPainter _texto(String t, double tam, Color cor, {FontWeight p = FontWeight.w400, double? max}) {
    final tp = TextPainter(text: TextSpan(text: t, style: rubik(tam * u, cor: cor, p: p)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    return max == null || tp.width <= max ? tp : _texto(t, tam * max / tp.width, cor, p: p);
  }

  @override
  void paint(Canvas c, Size s) {
    final dir = s.width - 145 * u, base = s.height - 1.5 * u; // à direita de [dir] ficam os preços
    final grade = Paint()
      ..color = const Color(0x5C3F6A82)
      ..strokeWidth = 2.4 * u;
    final eixo = Paint()
      ..color = const Color(0xFF41637A)
      ..strokeWidth = 3 * u;
    for (var x = 122 * u; x < dir - 4 * u; x += 119.7 * u) {
      c.drawLine(Offset(x, 0), Offset(x, base), grade);
    }
    c.drawLine(Offset(0, base), Offset(dir, base), eixo);
    c.drawLine(Offset(dir, 0), Offset(dir, base), eixo);
    if (barras.isEmpty) return;
    var mn = barras.map((b) => b.min).reduce(math.min), mx = barras.map((b) => b.max).reduce(math.max);
    if (atual != null) {
      mn = math.min(mn, atual!);
      mx = math.max(mx, atual!);
    }
    final faixa = mx - mn;
    // a entrada perto do que está à vista entra na escala; a muito distante não achata o gráfico
    for (final p in entradas) {
      if (p.preco > mx && p.preco - mx < faixa * .5) mx = p.preco;
      if (p.preco < mn && mn - p.preco < faixa * .5) mn = p.preco;
    }
    final folga = mx - mn < 1e-12 ? mx.abs() * .001 + 1e-9 : (mx - mn) * .06;
    mn -= folga;
    mx += folga;
    double y(double p) => base * (mx - p) / (mx - mn);

    // preços redondos (passos de 1, 2 ou 5), de 4 a 8 linhas
    final bruto = (mx - mn) / 5, pot = math.pow(10, (math.log(bruto) / math.ln10).floor()).toDouble(), f = bruto / pot;
    final passo = pot * (f < 1.5 ? 1 : (f < 3.5 ? 2 : (f < 7.5 ? 5 : 10)));
    final casas = math.max(0, -(math.log(passo) / math.ln10 + 1e-9).floor());
    for (var i = (mn / passo).ceil(); i * passo <= mx; i++) {
      final yy = y(i * passo);
      c.drawLine(Offset(0, yy), Offset(dir, yy), grade);
      if (yy < 16 * u || yy > base - 12 * u || (atual != null && (yy - y(atual!)).abs() < 36 * u)) continue; // sem encostar na etiqueta do preço atual
      final tp = _texto(_numero(i * passo, casas), 32, const Color(0xFF8AA3B4), max: 124 * u);
      tp.paint(c, Offset(dir + 21 * u, yy - tp.height / 2));
    }
    // poucas barras não ficam gordas: a largura é a de um gráfico com pelo menos 24
    final larg = dir / math.max(barras.length, 24), corpo = larg * .7;
    for (final (i, b) in barras.indexed) {
      final x = larg * (i + .5), tinta = Paint()..color = b.f >= b.a ? verdeGuerra : vermelhoGuerra;
      c.drawLine(Offset(x, y(b.max)), Offset(x, y(b.min)), tinta..strokeWidth = 3 * u);
      final topo = y(math.max(b.a, b.f)), pe = math.max(y(math.min(b.a, b.f)), topo + 3 * u);
      c.drawRect(Rect.fromLTRB(x - corpo / 2, topo, x + corpo / 2, pe), tinta);
    }
    final casasPreco = math.max(casas, mx >= 1000 ? 0 : (mx >= 100 ? 1 : (mx >= 1 ? 3 : 5)));
    // as linhas de todas as entradas e, por cima, as etiquetas; duas entradas quase no mesmo preço ficam lado a lado
    final visiveis = [for (final p in entradas) if (y(p.preco) >= 0 && y(p.preco) <= base) p], etiquetas = <Rect>[];
    Color cor(bool compra) => compra ? const Color(0xFF37A35B) : const Color(0xFFC23B39);
    for (final p in visiveis) {
      c.drawLine(Offset(0, y(p.preco)), Offset(dir, y(p.preco)), Paint()
        ..color = cor(p.compra)
        ..strokeWidth = 3 * u);
    }
    if (atual != null) {
      final yy = y(atual!), ouro = Paint()
        ..color = const Color(0xFFEFC25B)
        ..strokeWidth = 3 * u;
      for (var x = 0.0; x < dir; x += 11.5 * u) {
        c.drawLine(Offset(x, yy), Offset(math.min(x + 6.5 * u, dir), yy), ouro);
      }
    }
    for (final p in visiveis) {
      final cy = y(p.preco).clamp(24 * u, base - 24 * u), tp = _texto('${p.compra ? 'COMPRA' : 'VENDA'} ${_numero(p.preco, casasPreco)}', 31, claroGuerra, p: FontWeight.w500);
      var r = Rect.fromLTWH(0, cy - 24 * u, tp.width + 28 * u, 48 * u);
      for (final o in etiquetas) {
        if (r.overlaps(o)) r = Rect.fromLTWH(o.right + 8 * u, r.top, r.width, r.height);
      }
      if (r.right > dir) continue; // sem lugar: fica só a linha
      etiquetas.add(r);
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(10 * u)), Paint()..color = cor(p.compra));
      tp.paint(c, Offset(r.left + 14 * u, cy - tp.height / 2));
    }
    if (atual != null) {
      final yy = y(atual!);
      final tp = _texto(_numero(atual!, casasPreco), 32, const Color(0xFF3B2A0C), max: 116 * u), x0 = dir + 14 * u, x1 = s.width;
      c.drawPath(
        Path()
          ..moveTo(dir + 1 * u, yy)
          ..lineTo(x0 + 6 * u, yy - 23 * u)
          ..lineTo(x0 + 6 * u, yy + 23 * u)
          ..close()
          ..addRRect(RRect.fromLTRBR(x0, yy - 23 * u, x1, yy + 23 * u, Radius.circular(9 * u))),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF0CE86), Color(0xFFD9A853)]).createShader(Rect.fromLTRB(dir, yy - 23 * u, x1, yy + 23 * u)),
      );
      tp.paint(c, Offset((x0 + x1 - tp.width) / 2, yy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(PintorBarras o) => true; // muda junto com o preço, a cada consulta
}
