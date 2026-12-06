import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart';

/// Gráfico de corretora do Mercado: velas reais do ativo (ou linha) com volume, períodos de 1 dia a 5 anos e o toque que
/// mostra abertura, máxima, mínima e fechamento de cada vela. Os dados vêm do servidor (Yahoo), sempre do ticker aberto:
/// `carregar(periodo)` devolve `{serie: [{t, o, h, l, c, v}], variacao}`.
class GraficoVelas extends StatefulWidget {
  const GraficoVelas({super.key, required this.carregar, this.inicial, this.periodoInicial = '1a', this.moeda = 'R\$'});
  final Future<Map> Function(String periodo) carregar;
  final List<Map>? inicial; // série já recebida com a tela (do período inicial)
  final String periodoInicial;
  final String moeda;

  static const periodos = [('1d', '1D'), ('1s', '1S'), ('1m', '1M'), ('3m', '3M'), ('6m', '6M'), ('1a', '1A'), ('5a', '5A')];

  @override
  State<GraficoVelas> createState() => _GraficoVelasState();
}

const _verde = Color(0xFF26D07C);
const _vermelho = Color(0xFFFF5A7A);
const _ouro = Color(0xFFF2B84B);
const _lilas = Color(0xFFD9CCF5);

String numBr(num v, int casas) {
  final s = v.abs().toStringAsFixed(casas);
  final p = s.split('.');
  final b = StringBuffer();
  for (var i = 0; i < p[0].length; i++) {
    if (i > 0 && (p[0].length - i) % 3 == 0) b.write('.');
    b.write(p[0][i]);
  }
  return '${v < 0 ? '-' : ''}$b${casas > 0 ? ',${p[1]}' : ''}';
}

String _vol(num v) {
  for (final (lim, suf) in const [(1e9, ' bi'), (1e6, ' mi'), (1e3, ' mil')]) {
    if (v >= lim) return '${numBr(v / lim, 1)}$suf';
  }
  return numBr(v, 0);
}

/// 'AAAA-MM-DD' -> 'DD/MM/AA'; 'AAAA-MM-DDTHH:MM' -> 'DD/MM HH:MM'.
String dataVela(String t, {bool curta = false}) {
  if (t.length >= 16) return curta ? t.substring(11, 16) : '${t.substring(8, 10)}/${t.substring(5, 7)} ${t.substring(11, 16)}';
  if (t.length >= 10) return curta ? '${t.substring(8, 10)}/${t.substring(5, 7)}' : '${t.substring(8, 10)}/${t.substring(5, 7)}/${t.substring(2, 4)}';
  return t;
}

class _GraficoVelasState extends State<GraficoVelas> {
  late String _p = widget.periodoInicial;
  final Map<String, Map> _dados = {};
  final Set<String> _falhou = {};
  bool _velas = true;
  int? _toque;

  @override
  void initState() {
    super.initState();
    if (widget.inicial != null && widget.inicial!.isNotEmpty) {
      _dados[_p] = {'serie': widget.inicial};
    } else {
      _buscar(_p);
    }
  }

  Future<void> _buscar(String p) async {
    _falhou.remove(p);
    try {
      final r = await widget.carregar(p);
      if (mounted) setState(() => _dados[p] = r);
    } catch (_) {
      if (mounted) setState(() => _falhou.add(p));
    }
  }

  void _trocar(String p) {
    setState(() {
      _p = p;
      _toque = null;
    });
    if (!_dados.containsKey(p)) _buscar(p);
  }

  @override
  Widget build(BuildContext context) {
    final d = _dados[_p];
    final s = ((d?['serie'] as List?) ?? const []).cast<Map>();
    final ok = s.length >= 2 && s.every((x) => x['c'] is num);
    final temOhlc = ok && s.every((x) => x['o'] is num && x['h'] is num && x['l'] is num);
    final ini = ok ? ((s.first['o'] ?? s.first['c']) as num).toDouble() : 0.0;
    final fim = ok ? (s.last['c'] as num).toDouble() : 0.0;
    final varPer = (d?['variacao'] as num?)?.toDouble() ?? (ok && ini > 0 ? (fim / ini - 1) * 100 : null);
    final cor = (varPer ?? 0) >= 0 ? _verde : _vermelho;
    final sel = _toque != null && _toque! < s.length ? s[_toque!] : null;
    final nomeP = const {'1d': 'hoje', '1s': 'na semana', '1m': 'no mês', '3m': 'em 3 meses', '6m': 'em 6 meses', '1a': 'em 1 ano', '5a': 'em 5 anos'}[_p];

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: const Color(0xFF0D0726),
        border: Border.all(color: _ouro.withValues(alpha: 0.75), width: 1.6),
        boxShadow: const [BoxShadow(color: Color(0x55F2B84B), blurRadius: 12)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // período + tipo de gráfico
        Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final (id, rot) in GraficoVelas.periodos)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Pressionavel(
                      aoTocar: () => _trocar(id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          gradient: _p == id ? const LinearGradient(colors: [Color(0xFFFFD36B), Color(0xFFE09A1E)]) : null,
                          color: _p == id ? null : const Color(0xFF221447),
                          border: Border.all(color: _p == id ? const Color(0xFFFFE7A3) : const Color(0xFF4A3384)),
                        ),
                        child: Text(rot, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _p == id ? const Color(0xFF2A1600) : Colors.white)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          Semantics(
            button: true,
            label: _velas ? 'Ver em linha' : 'Ver em velas',
            child: Pressionavel(
              aoTocar: () => setState(() => _velas = !_velas),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: const Color(0xFF221447), border: Border.all(color: const Color(0xFF4A3384))),
                child: Icon(_velas ? Icons.show_chart_rounded : Icons.candlestick_chart_rounded, size: 18, color: Colors.white),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        // leitura: vela tocada ou resumo do período
        SizedBox(
          height: 34,
          child: sel != null
              ? FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12, color: _lilas), children: [
                    TextSpan(text: '${dataVela('${sel['t']}')}   ', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                    if (sel['o'] is num) TextSpan(text: 'Abr ${numBr(sel['o'] as num, 2)}  '),
                    if (sel['h'] is num) TextSpan(text: 'Máx ${numBr(sel['h'] as num, 2)}  '),
                    if (sel['l'] is num) TextSpan(text: 'Mín ${numBr(sel['l'] as num, 2)}  '),
                    TextSpan(text: 'Fech ${numBr(sel['c'] as num, 2)}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                    if ((sel['v'] as num? ?? 0) > 0) TextSpan(text: '  Vol ${_vol(sel['v'] as num)}'),
                  ])),
                )
              : FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    if (ok) Text('${widget.moeda} ${numBr(fim, 2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                    const SizedBox(width: 8),
                    if (varPer != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.18), border: Border.all(color: cor)),
                        child: Text('${varPer >= 0 ? '+' : ''}${numBr(varPer, 2)}% $nomeP', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: cor)),
                      ),
                  ]),
                ),
        ),
        SizedBox(
          height: 220,
          child: d == null && !_falhou.contains(_p)
              ? const Center(child: CircularProgressIndicator(color: _ouro))
              : !ok
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_p == '1d' ? 'Sem negócios hoje ainda (pregão fechado?).' : 'Gráfico indisponível agora.', style: const TextStyle(color: _lilas)),
                        TextButton(onPressed: () => _buscar(_p), child: const Text('Tentar de novo', style: TextStyle(color: _ouro))),
                      ]),
                    )
                  : LayoutBuilder(builder: (ctx, c) {
                      void marcar(Offset o) {
                        final i = (o.dx / c.maxWidth * s.length).floor().clamp(0, s.length - 1);
                        if (i != _toque) setState(() => _toque = i);
                      }

                      return GestureDetector(
                        onTapDown: (e) => marcar(e.localPosition),
                        onHorizontalDragStart: (e) => marcar(e.localPosition),
                        onHorizontalDragUpdate: (e) => marcar(e.localPosition),
                        onHorizontalDragEnd: (_) => setState(() => _toque = null),
                        onTapUp: (_) => Future.delayed(const Duration(seconds: 3), () {
                          if (mounted) setState(() => _toque = null);
                        }),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey('$_p$_velas'),
                          tween: Tween(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (ctx, t, _) => CustomPaint(size: Size.infinite, painter: PintorVelas(s, velas: _velas && temOhlc, t: t, toque: _toque)),
                        ),
                      );
                    }),
        ),
        if (ok)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Text(dataVela('${s.first['t']}'), style: const TextStyle(fontSize: 10.5, color: _lilas)),
              const Expanded(
                child:
                    Text('toque e arraste para ver cada vela', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: Color(0xFF8E7FB8))),
              ),
              Text(dataVela('${s.last['t']}'), style: const TextStyle(fontSize: 10.5, color: _lilas)),
            ]),
          ),
      ]),
    );
  }
}

/// Desenha velas (ou linha) na parte de cima e as barras de volume embaixo, com a escala de preço à direita.
class PintorVelas extends CustomPainter {
  PintorVelas(this.s, {this.velas = true, this.t = 1, this.toque});
  final List<Map> s;
  final bool velas;
  final double t;
  final int? toque;

  double _n(Map x, String k) => ((x[k] ?? x['c']) as num).toDouble();

  @override
  void paint(Canvas c, Size z) {
    const escala = 46.0;
    final w = z.width - escala;
    final temVol = s.any((x) => (x['v'] as num? ?? 0) > 0);
    final hVol = temVol ? z.height * 0.2 : 0.0;
    final hPreco = z.height - hVol - 6;
    var lo = double.infinity, hi = -double.infinity, vmax = 0.0;
    for (final x in s) {
      lo = min(lo, velas ? _n(x, 'l') : _n(x, 'c'));
      hi = max(hi, velas ? _n(x, 'h') : _n(x, 'c'));
      vmax = max(vmax, ((x['v'] as num?) ?? 0).toDouble());
    }
    final pad = (hi - lo) * 0.06;
    lo -= pad;
    hi += pad;
    final faixa = hi - lo == 0 ? 1.0 : hi - lo;
    double y(double v) => hPreco - (v - lo) / faixa * hPreco;
    final passo = w / s.length;
    double xc(int i) => passo * (i + 0.5);

    final grade = Paint()..color = const Color(0x22FFFFFF);
    final txt = TextPainter(textDirection: TextDirection.ltr);
    for (var k = 0; k <= 4; k++) {
      final v = lo + faixa * k / 4;
      final yy = y(v);
      c.drawLine(Offset(0, yy), Offset(w, yy), grade);
      txt.text = TextSpan(text: numBr(v, v >= 1000 ? 0 : 2), style: const TextStyle(fontSize: 9.5, color: Color(0xFFA899D4)));
      txt.layout();
      txt.paint(c, Offset(w + 4, (yy - txt.height / 2).clamp(0, hPreco - txt.height)));
    }

    final n = max(1, (s.length * t).ceil());
    if (velas) {
      final corpo = max(1.0, passo * 0.62);
      for (var i = 0; i < n; i++) {
        final x = s[i];
        final o = _n(x, 'o'), h = _n(x, 'h'), l = _n(x, 'l'), cl = _n(x, 'c');
        final cor = cl >= o ? _verde : _vermelho;
        final p = Paint()..color = cor;
        c.drawLine(Offset(xc(i), y(h)), Offset(xc(i), y(l)), p..strokeWidth = max(1, passo * 0.12));
        final top = y(max(o, cl)), bot = y(min(o, cl));
        c.drawRect(Rect.fromLTRB(xc(i) - corpo / 2, top, xc(i) + corpo / 2, max(bot, top + 1)), Paint()..color = cor);
      }
    } else {
      final cor = _n(s.last, 'c') >= _n(s.first, 'o') ? _verde : _vermelho;
      final linha = Path()..moveTo(xc(0), y(_n(s[0], 'c')));
      for (var i = 1; i < n; i++) {
        linha.lineTo(xc(i), y(_n(s[i], 'c')));
      }
      final area = Path.from(linha)
        ..lineTo(xc(n - 1), hPreco)
        ..lineTo(xc(0), hPreco)
        ..close();
      c.drawPath(
          area,
          Paint()
            ..shader =
                LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: 0.35), cor.withValues(alpha: 0)]).createShader(Offset.zero & Size(w, hPreco)));
      c.drawPath(
          linha,
          Paint()
            ..color = cor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeJoin = StrokeJoin.round);
    }

    if (temVol && vmax > 0) {
      for (var i = 0; i < n; i++) {
        final x = s[i];
        final v = ((x['v'] as num?) ?? 0).toDouble();
        final cor = _n(x, 'c') >= _n(x, 'o') ? _verde : _vermelho;
        final hh = v / vmax * (hVol - 2);
        c.drawRect(Rect.fromLTRB(xc(i) - max(0.5, passo * 0.31), z.height - hh, xc(i) + max(0.5, passo * 0.31), z.height), Paint()..color = cor.withValues(alpha: 0.45));
      }
    }

    // último preço: linha tracejada e etiqueta dourada na escala
    final ult = _n(s.last, 'c');
    final yu = y(ult);
    for (var x = 0.0; x < w; x += 7) {
      c.drawLine(Offset(x, yu), Offset(min(w, x + 4), yu), Paint()..color = _ouro.withValues(alpha: 0.8));
    }
    txt.text = TextSpan(text: numBr(ult, ult >= 1000 ? 0 : 2), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF2A1600)));
    txt.layout();
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(w + 1, (yu - 8).clamp(0, hPreco - 16), escala - 1, 16), const Radius.circular(4));
    c.drawRRect(r, Paint()..color = _ouro);
    txt.paint(c, Offset(w + 4, r.top + (16 - txt.height) / 2));

    final k = toque;
    if (k != null && k < s.length) {
      final mira = Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..strokeWidth = 1;
      c.drawLine(Offset(xc(k), 0), Offset(xc(k), z.height), mira);
      c.drawLine(Offset(0, y(_n(s[k], 'c'))), Offset(w, y(_n(s[k], 'c'))), mira);
      c.drawCircle(Offset(xc(k), y(_n(s[k], 'c'))), 4, Paint()..color = _ouro);
    }
  }

  @override
  bool shouldRepaint(PintorVelas o) => o.t != t || o.s != s || o.velas != velas || o.toque != toque;
}
