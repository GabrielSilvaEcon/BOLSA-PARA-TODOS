import 'package:flutter/material.dart' hide Text, TextPainter;

import 'idioma/pecas.dart';

/// Gráfico didático do Aprender: candles (ou uma linha) de EXEMPLO, com linhas horizontais (suporte, resistência) e pontos rotulados.
/// Os dados vêm do servidor no campo `grafico` da pergunta ou da aula; nunca são preço real.
///
/// tipo: "velas" (dados = [[abertura, máxima, mínima, fechamento], ...]) ou "linha" (dados = [preço, ...])
/// linhas: [{y, rotulo?, cor: suporte | resistencia | neutra}]
/// pontos: [{i, y, rotulo, lado: esq | dir | acima | abaixo}]
/// dados2 e nomes: a segunda linha (só no tipo "linha") e o nome das duas
///
/// Com [aoTocar] ou [certo], os pontos viram botões com letra: a pergunta é respondida tocando no gráfico.
class GraficoDidatico extends StatelessWidget {
  const GraficoDidatico({super.key, required this.spec, this.altura = 210, this.u = 0.36, this.tocar = false, this.aoTocar, this.escolhido, this.certo});
  final Map<String, dynamic> spec;
  final double altura;
  final double u; // tamanho de 1 ponto da arte (1125 de largura)
  final bool tocar;
  final ValueChanged<int>? aoTocar;
  final int? escolhido, certo; // certo: só depois da correção

  static const _fundo = Color(0xFF1B2F57);
  static const _borda = Color(0xFF2A4682);

  @override
  Widget build(BuildContext context) {
    final legenda = '${spec['legenda'] ?? ''}', nomes = (spec['nomes'] as List?) ?? const [];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32 * u),
        color: _fundo,
        border: Border.all(color: _borda, width: 5 * u),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0x33FFCD49)),
            child: const Text('EXEMPLO DIDÁTICO · NÃO É PREÇO REAL', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.4, color: Color(0xFFFFCD49))),
          ),
        ),
        SizedBox(height: altura, width: double.infinity, child: tocar ? _botoes(context) : CustomPaint(painter: _PintorGrafico(spec, DefaultTextStyle.of(context).style))),
        if (nomes.length == 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Wrap(spacing: 16, children: [
              for (final (i, n) in nomes.indexed)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 18, height: 4, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: i == 0 ? _PintorGrafico._azul : _PintorGrafico._amarelo)),
                  const SizedBox(width: 6),
                  Text('$n', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
                ]),
            ]),
          ),
        if (legenda.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Text(legenda, style: const TextStyle(fontSize: 13, height: 1.3, color: Color(0xFFCFE0FF))),
          ),
      ]),
    );
  }

  /// O gráfico com um botão em cada ponto. O alvo do dedo tem 48 pontos; o desenho, 30.
  Widget _botoes(BuildContext context) => LayoutBuilder(builder: (ctx, c) {
        final pintor = _PintorGrafico(spec, DefaultTextStyle.of(context).style, semPontos: true);
        final pontos = ((spec['pontos'] as List?) ?? const []).cast<Map>();
        final onde = pintor.posicoes(c.biggest);
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: CustomPaint(painter: pintor)),
          for (final (i, p) in pontos.indexed)
            Positioned(
              left: onde[i].dx - 24,
              top: onde[i].dy - 24,
              width: 48,
              height: 48,
              child: GestureDetector(
                key: Key('ponto_${p['rotulo']}'),
                behavior: HitTestBehavior.opaque,
                onTap: aoTocar == null ? null : () => aoTocar!(i),
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: escolhido == i ? 34 : 30,
                    height: escolhido == i ? 34 : 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: certo == i ? _PintorGrafico._verde : (escolhido == i ? (certo != null ? _PintorGrafico._vermelho : _PintorGrafico._amarelo) : const Color(0xFF0E2362)),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 2))],
                    ),
                    child: Text('${p['rotulo']}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: escolhido == i && certo == null ? const Color(0xFF3B2606) : Colors.white)),
                  ),
                ),
              ),
            ),
        ]);
      });
}

class _PintorGrafico extends CustomPainter {
  _PintorGrafico(this.spec, this.base, {this.semPontos = false});
  final bool semPontos; // os pontos viram botões por cima
  final Map<String, dynamic> spec;
  final TextStyle base;

  static const _verde = Color(0xFF2BA873);
  static const _vermelho = Color(0xFFE2484A);
  static const _amarelo = Color(0xFFFFCD49);
  static const _azul = Color(0xFF5BE0FF);

  double _n(Object? v) => (v as num).toDouble();
  List<dynamic> _l(Object? v) => (v as List?) ?? const [];

  Color _cor(Object? c) => switch ('$c') { 'suporte' => _verde, 'resistencia' => _vermelho, _ => _amarelo };

  /// Onde cada ponto cai na tela (só sem etiquetas nas linhas, que empurram os dados para a direita).
  List<Offset> posicoes(Size size) {
    final dados = _l(spec['dados']), pontos = _l(spec['pontos']).cast<Map>();
    if (dados.isEmpty) return [for (final _ in pontos) Offset.zero];
    final (minY, maxY) = _faixa();
    final w = size.width - 28, h = size.height - 28;
    return [for (final p in pontos) Offset(14 + w / dados.length * (_n(p['i']) + 0.5), 14 + h * (1 - (_n(p['y']) - minY) / (maxY - minY)))];
  }

  /// Escala vertical: cobre todos os preços, as linhas e os pontos, com uma folga.
  (double, double) _faixa() {
    final velas = '${spec['tipo']}' == 'velas';
    final v = <double>[
      for (final d in _l(spec['dados'])) ...(velas ? [_n((d as List)[1]), _n(d[2])] : [_n(d)]),
      for (final d in _l(spec['dados2'])) _n(d),
      for (final l in [..._l(spec['linhas']), ..._l(spec['pontos'])]) _n((l as Map)['y']),
    ];
    final a = v.reduce((x, y) => x < y ? x : y), b = v.reduce((x, y) => x > y ? x : y), folga = (b - a) * 0.12 + 0.01;
    return (a - folga, b + folga);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final velas = '${spec['tipo']}' == 'velas';
    final dados = _l(spec['dados']);
    if (dados.isEmpty) return;
    final linhas = _l(spec['linhas']).cast<Map>();
    final pontos = _l(spec['pontos']).cast<Map>();

    final (minY, maxY) = _faixa();

    const ml = 14.0, mr = 14.0, mt = 14.0, mb = 14.0;
    // com etiqueta nas linhas, os candles começam depois dela só quando ela taparia algum
    var recuo = 0.0;
    final h = size.height - mt - mb, livre = size.width - ml - mr;
    for (final ln in linhas.where((l) => l['rotulo'] != null)) {
      final tp = TextPainter(text: TextSpan(text: '${ln['rotulo']}', style: base.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
      final larg = tp.width + 14, folgaY = (maxY - minY) * 13 / h, ly = _n(ln['y']);
      for (final (i, d) in dados.indexed) {
        if (livre / dados.length * i > larg) break;
        final (hi, lo) = velas ? (_n((d as List)[1]), _n(d[2])) : (_n(d), _n(d));
        if (lo < ly + folgaY && hi > ly - folgaY && larg > recuo) recuo = larg;
      }
    }
    recuo = recuo.clamp(0.0, size.width * 0.34);
    final w = size.width - ml - mr - recuo;
    double y(double v) => mt + h * (1 - (v - minY) / (maxY - minY));
    final slot = w / dados.length;
    double x(num i) => ml + recuo + slot * (i + 0.5);

    // grade leve
    final grade = Paint()..color = const Color(0x1AFFFFFF)..strokeWidth = 1;
    for (var k = 0; k <= 3; k++) {
      final gy = mt + h * k / 3;
      canvas.drawLine(Offset(ml, gy), Offset(size.width - mr, gy), grade);
    }

    // linhas horizontais (suporte, resistência, neutras) por baixo dos candles
    for (final ln in linhas) {
      final cor = _cor(ln['cor']);
      final yy = y(_n(ln['y']));
      final pt = Paint()..color = cor..strokeWidth = 2.2;
      for (double xx = ml; xx < size.width - mr; xx += 12) {
        canvas.drawLine(Offset(xx, yy), Offset((xx + 7).clamp(ml, size.width - mr), yy), pt);
      }
    }

    final corpoW = (slot * 0.62).clamp(4.0, 44.0);
    if (velas) {
      for (final (i, d) in dados.indexed) {
        final o = _n((d as List)[0]), hi = _n(d[1]), lo = _n(d[2]), c = _n(d[3]);
        final cor = c >= o ? _verde : _vermelho;
        final cx = x(i);
        canvas.drawLine(Offset(cx, y(hi)), Offset(cx, y(lo)), Paint()..color = cor..strokeWidth = (corpoW * 0.22).clamp(1.3, 2.2));
        final topo = y(o > c ? o : c), base = y(o > c ? c : o);
        final corpo = RRect.fromRectAndRadius(Rect.fromLTRB(cx - corpoW / 2, topo, cx + corpoW / 2, (base - topo) < 3 ? topo + 3 : base), Radius.circular((corpoW * 0.12).clamp(0.6, 3)));
        canvas.drawRRect(corpo, Paint()..color = cor);
      }
    } else {
      final outra = _l(spec['dados2']);
      for (final (serie, cor) in [(dados, _azul), if (outra.isNotEmpty) (outra, _amarelo)]) {
        final caminho = Path();
        for (final (i, d) in serie.indexed) {
          final p = Offset(x(i), y(_n(d)));
          i == 0 ? caminho.moveTo(p.dx, p.dy) : caminho.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(caminho, Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = 3.4..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round);
        if (outra.isNotEmpty) continue; // duas linhas: sem as bolinhas, para os cruzamentos ficarem limpos
        for (final (i, d) in serie.indexed) {
          canvas.drawCircle(Offset(x(i), y(_n(d))), 3.6, Paint()..color = Colors.white);
        }
      }
    }

    // etiqueta colorida na ponta esquerda de cada linha
    for (final ln in linhas) {
      final r = ln['rotulo'];
      if (r == null) continue;
      final tp = TextPainter(text: TextSpan(text: '$r', style: base.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)), textDirection: TextDirection.ltr)..layout();
      final cx = Rect.fromLTWH(ml - 4, y(_n(ln['y'])) - tp.height / 2 - 3, tp.width + 12, tp.height + 6);
      canvas.drawRRect(RRect.fromRectAndRadius(cx, const Radius.circular(4)), Paint()..color = '${ln['cor']}' == 'suporte' || '${ln['cor']}' == 'resistencia' ? _cor(ln['cor']) : const Color(0xFFBD8820));
      tp.paint(canvas, cx.topLeft + const Offset(6, 3));
    }

    // pontos rotulados por cima de tudo
    for (final p in semPontos ? const <Map>[] : pontos) {
      final c = Offset(x(_n(p['i'])), y(_n(p['y'])));
      canvas.drawCircle(c, 5, Paint()..color = Colors.white);
      canvas.drawCircle(c, 5, Paint()..color = const Color(0xFF1B2F57)..style = PaintingStyle.stroke..strokeWidth = 1.6);
      final r = '${p['rotulo']}';
      final folga = velas ? corpoW / 2 + 9 : 9.0; // nos candles, o rótulo lateral sai do corpo
      switch ('${p['lado']}') {
        case 'esq':
          _texto(canvas, r, Offset(c.dx - folga, c.dy), Colors.white, ancora: _Ancora.fimCentro, fundo: true);
        case 'dir':
          _texto(canvas, r, Offset(c.dx + folga, c.dy), Colors.white, ancora: _Ancora.inicioCentro, fundo: true);
        case 'abaixo':
          _texto(canvas, r, Offset(c.dx, c.dy + 8), Colors.white, ancora: _Ancora.centroAbaixo, fundo: true);
        default:
          _texto(canvas, r, Offset(c.dx, c.dy - 8), Colors.white, ancora: _Ancora.centroAcima, fundo: true);
      }
    }
  }

  void _texto(Canvas canvas, String t, Offset o, Color cor, {required _Ancora ancora, bool negrito = false, bool fundo = false}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: base.copyWith(fontSize: 12, fontWeight: negrito ? FontWeight.w900 : FontWeight.w700, color: cor)),
      textDirection: TextDirection.ltr,
    )..layout();
    final pos = switch (ancora) {
      _Ancora.fimCentro => Offset(o.dx - tp.width, o.dy - tp.height / 2),
      _Ancora.inicioCentro => Offset(o.dx, o.dy - tp.height / 2),
      _Ancora.centroAbaixo => Offset(o.dx - tp.width / 2, o.dy),
      _Ancora.centroAcima => Offset(o.dx - tp.width / 2, o.dy - tp.height),
    };
    if (fundo) {
      // etiqueta com fundo escuro: continua legível quando passa por cima de um candle
      canvas.drawRRect(RRect.fromRectAndRadius((pos & tp.size).inflate(2.5), const Radius.circular(5)), Paint()..color = const Color(0xE60E2362));
    }
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant _PintorGrafico old) => old.spec != spec || old.base != base;
}

enum _Ancora { fimCentro, inicioCentro, centroAbaixo, centroAcima }
