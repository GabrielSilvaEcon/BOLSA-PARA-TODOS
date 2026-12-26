import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;

import 'aviso.dart';
import 'idioma/pecas.dart';
import 'package:flutter/rendering.dart' hide TextPainter;

import 'animacoes.dart' show Conta, Entrada;
import 'api.dart';
import 'batalhas.dart';
import 'compartilhar.dart';
import 'convite.dart';
import 'pecas_ouro.dart';
import 'recordes.dart';
import 'sem_conexao.dart';

/// Abre o Relatório do Trader por cima de tudo.
Future<void> abrirRelatorioTrader(BuildContext context, Api api) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => RelatorioTraderTela(api: api)));

/// Relatório do Trader (GET /trade/relatorio): resultado, desempenho e a avaliação do Mentor em Hoje, Semana e Temporada.
/// O que o servidor não calculou aparece como um traço, nunca como zero.
class RelatorioTraderTela extends StatefulWidget {
  const RelatorioTraderTela({super.key, required this.api});
  final Api api;

  @override
  State<RelatorioTraderTela> createState() => _RelatorioTraderTelaState();
}

class _RelatorioTraderTelaState extends State<RelatorioTraderTela> {
  static const _periodos = ['hoje', 'semana', 'temporada'];
  final _foto = GlobalKey();
  Map<String, dynamic>? _d;
  bool _caiu = false;
  String? _motivo;
  int _aba = 1;
  Map<String, double> _rec = const {};

  @override
  void initState() {
    super.initState();
    _carregar();
    Recordes.todos().then((r) {
      if (mounted) setState(() => _rec = r);
    });
  }

  Future<void> _carregar() async {
    try {
      final d = await widget.api.get('/trade/relatorio');
      if (mounted) setState(() => (_d = d, _caiu = false));
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  Future<void> _compartilhar() async {
    try {
      final img = await (_foto.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2.5);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final texto = textoDoRelatorio(_aba, _d![_periodos[_aba]] as Map);
      if (mounted) await enviarComTexto(context, texto, () => compartilharPng(bytes, texto));
    } catch (e) {
      if (mounted) avisar(context, 'Não consegui compartilhar agora. Tente de novo.', tom: TomAviso.erro);
    }
  }

  static String _br(num v, int casas) {
    final p = v.abs().toStringAsFixed(casas).split('.');
    final i = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return p.length > 1 ? '$i,${p[1]}' : i;
  }

  static String _sinal(num v) => v > 0 ? '+' : (v < 0 ? '-' : '');
  static String _ts(num v) => '${_sinal(v)}T\$ ${_br(v, 2)}';
  static String _pct(num v) => '${_sinal(v)}${_br(v, 1)}%';
  static Color _cor(num v) => v > 0 ? verdeNum : (v < 0 ? vermelhoNum : Colors.white);

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    final d = _d?[_periodos[_aba]];
    return Scaffold(
      backgroundColor: fundoNoite,
      body: RepaintBoundary(
        key: _foto,
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF091524), Color(0xFF0B1A2B), Color(0xFF091626)])),
          child: Column(children: [
            TopoOuro(u: u, alt: 402, filhos: [
              Positioned(left: 65 * u, top: 67 * u, child: VoltarOuro(u: u, tam: 136)),
              Positioned(left: 244 * u, top: 65 * u, width: 962 * u, height: 130 * u, child: Semantics(label: 'Relatório do Trader', header: true, child: Image.asset('assets/relatorio/titulo.webp', filterQuality: FilterQuality.medium))),
              Positioned(
                left: 1248 * u,
                top: 67 * u,
                child: Semantics(
                  button: true,
                  label: 'Compartilhar relatório',
                  child: GestureDetector(key: const Key('rel_compartilhar'), behavior: HitTestBehavior.opaque, onTap: d == null ? null : _compartilhar, child: DiscoOuro(u: u, tam: 136, child: CustomPaint(painter: PintorCompartilhar(u)))),
                ),
              ),
              Positioned(left: 66 * u, right: 66 * u, top: 254 * u, child: AbasOuro(u: u, nomes: const ['HOJE', 'SEMANA', 'TEMPORADA'], atual: _aba, chave: 'rel_aba', aoTocar: (i) => setState(() => _aba = i))),
            ]),
            Expanded(child: d is Map ? _corpo(d, u) : _espera()),
            if (d is Map) ...[
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24 * u),
                child: BotaoOuro('HISTÓRICO DE BATALHAS', key: const Key('rel_batalhas'), u: u, larg: 1336, alt: 140, tam: 58, aoTocar: () => abrirBatalhas(context, widget.api)),
              ),
              _rodape(d, u),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _espera() => _caiu ? SemConexao(aoTentar: _carregar, motivo: _motivo) : const Center(child: CircularProgressIndicator(color: ouroLetra));

  Widget _corpo(Map d, double u) => LayoutBuilder(
        builder: (_, cs) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: cs.maxHeight),
            child: Center(
              child: SizedBox(
                width: 1336 * u,
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  SizedBox(height: 20 * u),
                  Entrada(ordem: 0, child: _resultado(d, u)),
                  SizedBox(height: 50 * u),
                  Entrada(ordem: 1, child: _desempenho(d, u)),
                  SizedBox(height: 50 * u),
                  Entrada(ordem: 2, child: _mentor(d, u)),
                  if (_linhasRecorde.isNotEmpty) ...[SizedBox(height: 50 * u), Entrada(ordem: 3, child: _recordes(u))],
                  SizedBox(height: 20 * u),
                ]),
              ),
            ),
          ),
        ),
      );

  // Medidas dentro de cada painel: x = arte - 57; y = arte - topo do painel.
  Widget _resultado(Map d, double u) {
    final total = (d['total'] as num?) ?? 0, n = (d['partidas'] as num?)?.toInt() ?? 0, pct = d['pct'] as num?, ant = d['anterior'] as num?;
    final barras = [for (final b in (d['barras'] as List?) ?? const []) (rotulo: '${(b as List)[0]}', valor: b[1] as num?)];
    final dif = ant == null ? null : total - ant;
    final quando = const ['ontem', 'na semana passada', 'na temporada passada'][_aba];
    return PainelOuro(
      u: u,
      alt: 787 * u,
      child: Stack(children: [
        textoArte(u, 'Resultado ${const ['de hoje', 'da semana', 'da temporada'][_aba]}', 49.5, cy: 88, l: 61, r: 500, cor: cinzaLetra),
        Positioned.fill(child: Conta(total, builder: (v) => Stack(children: [textoArte(u, _ts(v), 96, cy: 171, l: 62, r: 420, forte: true, cor: _cor(total), key: const Key('rel_total'))]))),
        if (pct != null)
          Positioned(
            right: 62 * u,
            top: 63 * u,
            height: 80 * u,
            child: DecoratedBox(
              decoration: BoxDecoration(color: pct < 0 ? const Color(0xFFB23A3A) : const Color(0xFF37A463), borderRadius: BorderRadius.circular(17 * u)),
              child: Padding(padding: EdgeInsets.symmetric(horizontal: 25 * u), child: Center(child: Text(_pct(pct), style: barlow(51.5 * u, forte: true)))),
            ),
          ),
        textoArte(u, n == 1 ? '1 partida' : '$n partidas', 48.7, cy: 190, l: 900, r: 62, al: Alignment.centerRight, cor: cinzaLetra),
        Positioned(
          left: 60 * u,
          right: 62 * u,
          top: 262 * u,
          height: 362 * u,
          child: barras.isEmpty || n == 0
              ? Center(child: Text('Nenhuma partida ${const ['hoje', 'nesta semana', 'nesta temporada'][_aba]} ainda.\nJogue uma e o seu relatório aparece aqui.', textAlign: TextAlign.center, style: barlow(46 * u, cor: cinzaLetra)))
              : Semantics(
                  label: [for (final b in barras) if (b.valor != null) '${b.rotulo}: ${_ts(b.valor!)}'].join(', '),
                  child: Conta(1, key: ValueKey(_aba), builder: (t) => CustomPaint(key: const Key('rel_barras'), size: Size.infinite, painter: BarrasResultado(barras, u, t))),
                ),
        ),
        if (dif != null)
          Positioned(
            left: 60 * u,
            right: 60 * u,
            top: 674 * u,
            height: 66 * u,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(key: const Key('rel_comparacao'), children: [
                if (dif != 0) ...[CustomPaint(size: Size(39 * u, 33 * u), painter: PontaValor(sobe: dif > 0)), SizedBox(width: 22 * u)],
                if (dif == 0)
                  Text(_aba == 0 ? 'Igual a ontem' : 'Igual ${_aba == 1 ? 'à semana passada' : 'à temporada passada'}', style: barlow(51 * u, cor: cinzaLetra))
                else ...[
                  Text('T\$ ${_br(dif, 2)}', style: barlow(51 * u, forte: true, cor: _cor(dif))),
                  Text(' a ${dif > 0 ? 'mais' : 'menos'} que $quando', style: barlow(51 * u, cor: _cor(dif))),
                ],
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _desempenho(Map d, double u) {
    String s(num? v, String Function(num) f) => v == null ? '—' : f(v);
    final ac = d['acerto'] as num?, ft = d['fator'] as num?, gm = d['ganho_medio'] as num?, pm = d['perda_media'] as num?, me = d['melhor'] as num?;
    Color c(num? v, Color cor) => v == null ? cinzaLetra : cor;
    final itens = [
      (s(ac, (v) => '${v.round()}%'), 'Acerto', c(ac, Colors.white)),
      (s(ft, (v) => _br(v, 2)), 'Fator de lucro', c(ft, ouroLetra)),
      ('${(d['operacoes'] as num?)?.toInt() ?? 0}', 'Operações', Colors.white),
      (s(gm, _ts), 'Ganho médio', c(gm, verdeNum)),
      (s(pm, (v) => _ts(-v)), 'Perda média', c(pm, vermelhoNum)),
      (s(me, _ts), 'Melhor operação', c(me, me == null ? cinzaLetra : _cor(me))),
    ];
    return PainelOuro(
      u: u,
      alt: 522 * u,
      child: Stack(children: [
        textoArte(u, 'DESEMPENHO', 57, cy: 78, al: Alignment.center, forte: true, cor: ouroLetra),
        for (final (i, (v, nome, cor)) in itens.indexed) ...[
          textoArte(u, v, 65, cy: i < 3 ? 186 : 384, l: 48 + (i % 3) * 424, larg: 390, al: Alignment.center, forte: true, cor: cor, key: Key('rel_$nome')),
          textoArte(u, nome, 43, cy: i < 3 ? 250 : 447, l: 48 + (i % 3) * 424, larg: 390, al: Alignment.center, cor: cinzaLetra),
        ],
        for (final x in const [454.0, 878.0]) ...[fioArte(u, l: x, t: 155, larg: 4, alt: 120), fioArte(u, l: x, t: 352, larg: 4, alt: 120)],
        fioArte(u, l: 60, r: 62, t: 309),
      ]),
    );
  }

  Widget _mentor(Map d, double u) {
    final forte = d['forte'], melhorar = d['melhorar'];
    Widget linha(Map x, double cy, bool bom) {
      final v = (x['valor'] as num).toDouble(), cor = v >= 70 ? verdeNum : (v >= 40 ? amareloNum : vermelhoNum);
      return Positioned(
        left: 0,
        right: 0,
        top: (cy - 45) * u,
        height: 90 * u,
        child: Stack(children: [
          bom
              ? Positioned(left: 60 * u, top: 15 * u, child: Icon(Icons.check_rounded, size: 60 * u, color: verdeNum))
              : Positioned(left: 51 * u, top: 9 * u, child: Image.asset('assets/relatorio/alerta.webp', width: 78 * u, filterQuality: FilterQuality.medium)),
          textoArte(u, '${bom ? 'Ponto forte' : 'A melhorar'}: ${x['nome']}', 48.5, cy: 45, l: 145, larg: 530),
          Positioned(
            left: 699 * u,
            top: 28 * u,
            width: 490 * u,
            height: 33 * u,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17 * u),
              child: ColoredBox(
                color: const Color(0xFF2A4663),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('$_aba${x['id']}'),
                  tween: Tween(begin: 0, end: (v / 100).clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, k, __) => FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: k, child: DecoratedBox(decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(17 * u)))),
                ),
              ),
            ),
          ),
          textoArte(u, '${v.round()}', 50, cy: 45, l: 1200, r: 62, al: Alignment.centerRight, forte: true),
        ]),
      );
    }

    return PainelOuro(
      u: u,
      alt: 356 * u,
      child: Stack(children: [
        textoArte(u, 'AVALIAÇÃO DO MENTOR', 57, cy: 82, al: Alignment.center, forte: true, cor: ouroLetra),
        if (forte is Map) linha(forte, 184, true),
        if (melhorar is Map) linha(melhorar, 274, false),
        if (forte is! Map)
          Positioned(left: 60 * u, right: 60 * u, top: 130 * u, bottom: 40 * u, child: Center(child: Text('O Mentor avalia as suas decisões depois de cada partida.', textAlign: TextAlign.center, style: barlow(46 * u, cor: cinzaLetra)))),
      ]),
    );
  }

  /// Os recordes de sempre (não mudam com o período escolhido em cima).
  List<(String, String, String)> get _linhasRecorde => [
        if (_rec[Recordes.lucroPartida] case final v?) ('saco', 'Maior lucro numa partida', 'T\$ ${_br(v, 0)}'),
        if (_rec[Recordes.seqMesa] case final v?) ('chama', 'Maior sequência na mesa', '${v.round()} seguidas'),
        if (_rec[Recordes.seqAprender] case final v?) ('livro', 'Maior sequência no Aprender', '${v.round()} seguidas'),
      ];

  Widget _recordes(double u) {
    final linhas = _linhasRecorde;
    return PainelOuro(
      key: const Key('rel_recordes'),
      u: u,
      alt: (150 + 116 * linhas.length) * u,
      child: Stack(children: [
        textoArte(u, 'MEUS RECORDES', 57, cy: 78, al: Alignment.center, forte: true, cor: ouroLetra),
        for (final (i, (arte, nome, v)) in linhas.indexed) ...[
          if (i > 0) fioArte(u, l: 60, r: 62, t: 134 + 116.0 * i),
          Positioned(left: 56 * u, top: (154 + 116 * i) * u, width: 78 * u, height: 78 * u, child: Image.asset('assets/perfil/$arte.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
          textoArte(u, nome, 48.5, cy: 193 + 116.0 * i, l: 160, larg: 780),
          textoArte(u, v, 50, cy: 193 + 116.0 * i, l: 940, r: 62, al: Alignment.centerRight, forte: true, cor: ouroLetra),
        ],
      ]),
    );
  }

  Widget _rodape(Map d, double u) {
    final tr = d['trofeus'] as num?, ca = d['carteira'] as num?, ap = d['aprender'] as num?;
    Widget item(String ic, double w, double x, String v, String n) => Stack(children: [
          Positioned(left: (x - w / 2) * u, top: 44 * u, width: w * u, height: 120 * u, child: Image.asset('assets/relatorio/$ic.webp', filterQuality: FilterQuality.medium)),
          textoArte(u, v, 60, cy: 76, l: x + 82, larg: 215, forte: true, key: Key('rel_pe_$ic')),
          textoArte(u, n, 41, cy: 137, l: x + 80, larg: 215, cor: cinzaLetra),
        ]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      LinhaLuz(u: u, alt: 13),
      Container(height: 4 * u, color: const Color(0xFF335672)),
      Container(
        width: double.infinity,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A3B59), Color(0xFF13243D)])),
        child: Center(
          child: SizedBox(
            width: 1449 * u,
            height: 214 * u,
            child: Stack(children: [
              for (final w in [
                item('trofeu', 120, 196, tr == null ? '—' : (tr == 0 ? '0' : '${_sinal(tr)}${tr.abs()}'), 'Troféus'),
                item('carteira', 120, 622, ca == null ? '—' : _pct(ca), 'Carteira'),
                item('livro', 110, 1067, ap == null ? '—' : _br(ap, 0), 'Aprender'),
              ])
                Positioned.fill(child: w),
              for (final x in const [500.0, 946.0]) fioArte(u, l: x, t: 42, larg: 4, alt: 118),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Uma barra por dia (ou partida, ou bloco da temporada), saindo da linha do zero: ganho sobe, perda desce. A melhor brilha.
class BarrasResultado extends CustomPainter {
  BarrasResultado(this.barras, this.u, [this.t = 1]);

  /// Quanto as barras já cresceram (0 a 1): uma depois da outra.
  final double t;
  final List<({String rotulo, num? valor})> barras;
  final double u;

  @override
  void paint(Canvas c, Size s) {
    final vs = [for (final b in barras) (b.valor ?? 0).toDouble()];
    final alto = max(0.0, vs.reduce(max)), baixo = max(0.0, -vs.reduce(min));
    // área das barras: sobra lugar para o valor em cima da maior e embaixo da menor
    final topo = 82 * u, base = s.height - 66 * u - (baixo > 0 ? 48 * u : 0), k = (base - topo) / max(alto + baixo, 1e-9);
    final zero = base - baixo * k, fio = Paint()..color = const Color(0xFF244561);
    for (final y in [0.0, 98 * u, 197 * u]) {
      if ((y - zero).abs() > 30 * u) c.drawRect(Rect.fromLTWH(0, y, s.width, 3.5 * u), fio);
    }
    c.drawRect(Rect.fromLTWH(0, zero, s.width, 4.5 * u), Paint()..color = const Color(0xFF2C5078));
    final passo = s.width / max(barras.length, 5), x0 = (s.width - passo * barras.length) / 2, larg = min(104 * u, passo * .62);
    final melhor = alto > 0 ? vs.indexOf(alto) : -1;
    void escreve(String t, double x, double cy, TextStyle e) {
      final p = TextPainter(text: TextSpan(text: t, style: e), textDirection: TextDirection.ltr, maxLines: 1)..layout();
      final z = min(1.0, (passo - 8 * u) / p.width);
      c.save();
      c.translate(x, cy);
      c.scale(z);
      p.paint(c, Offset(-p.width / 2, -p.height * .54));
      c.restore();
      p.dispose();
    }

    for (final (i, b) in barras.indexed) {
      final x = x0 + passo * (i + .5), v = vs[i];
      escreve(b.rotulo, x, s.height - 24 * u, barlow(41 * u, cor: b.valor == null ? const Color(0xFF6F839A) : cinzaLetra));
      if (b.valor == null) continue;
      final h = max(v.abs() * k * ((this.t * 1.6 - .6 * i / barras.length).clamp(0.0, 1.0)), 4 * u), sobe = v >= 0;
      final a = Rect.fromLTWH(x - larg / 2, sobe ? zero - h : zero + 4 * u, larg, h), raio = Radius.circular(min(12 * u, h / 2));
      final r = RRect.fromRectAndCorners(a, topLeft: sobe ? raio : Radius.zero, topRight: sobe ? raio : Radius.zero, bottomLeft: sobe ? Radius.zero : raio, bottomRight: sobe ? Radius.zero : raio);
      if (i == melhor) c.drawRRect(r, Paint()..color = const Color(0xAA45D07F)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
      c.drawRRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sobe ? const [Color(0xFF46B677), Color(0xFF349260)] : const [Color(0xFFC23F3C), Color(0xFFDC4A46)]).createShader(a));
      if (i == melhor) {
        c.drawRRect(r.deflate(2.5 * u), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * u
          ..color = const Color(0xFF62DE95));
      }
      final n = v.abs().round(), t = '${v > 0 ? '+' : (v < 0 ? '-' : '')}${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
      if (this.t > .75) escreve(t, x, sobe ? zero - h - 36 * u : zero + h + 34 * u, barlow(45 * u, forte: true, cor: v > 0 ? verdeNum : (v < 0 ? vermelhoNum : cinzaLetra)));
    }
  }

  @override
  bool shouldRepaint(BarrasResultado o) => o.barras != barras || o.u != u || o.t != t;
}
