import 'dart:math';

import 'package:flutter/material.dart' hide TextPainter;

import 'idioma/pecas.dart';

import 'desenho_setup.dart' show DesenhoSetup;

/// Os gráficos das cartas dentro dos monitores da mesa: velas até o sinal, com o círculo dourado em volta dele.
/// Martelo e Estrela Cadente (e as miniaturas de mais algumas) seguem as artes aprovadas; as outras usam os desenhos de [DesenhoSetup].
enum TelaGrafico { monitor, mini, detalhe }

const verdeVela = Color(0xFF3FB574), vermelhoVela = Color(0xFFE25450), roxoCurva = Color(0xFFA06EE8);

/// Medidas nas artes: [centro x, máxima, topo do corpo, base do corpo, mínima, alta?].
const _tracadas = <String, List<List<double>>>{
  'martelo': [[24, 126, 133, 150, 157, 1], [40.7, 112, 120, 134, 140, 1], [57.4, 113, 120, 135, 143, 0], [74.1, 129, 136, 153, 159, 0], [90.8, 145, 152, 163, 171, 0], [107.5, 135, 142, 163, 169, 1], [124.2, 122, 129, 145, 152, 1], [140.9, 100, 112, 131, 138, 1], [157.6, 105, 112, 131, 139, 0], [174.3, 125, 132, 147, 160, 0], [191, 112, 119, 146, 152, 1], [207.7, 94, 101, 120, 128, 1], [224.4, 73, 86, 103, 110, 1], [241.1, 82, 88, 93, 107, 0], [257.8, 61, 68, 92, 98, 1], [274.5, 32, 44, 69, 79, 1], [291.2, 35, 43, 68, 77, 0], [307.9, 56, 67, 93, 101, 0], [324.6, 78, 85, 103, 111, 0], [341, 87, 95, 112, 133, 1]],
  'estrela_cadente': [[21, 147.7, 154.4, 162.2, 165.1, 1], [39, 136.3, 144.1, 155.8, 161.6, 1], [57, 125.8, 132.7, 145.4, 152.2, 1], [75, 111.3, 118.2, 132.9, 140.8, 1], [92, 108.5, 118.3, 129.2, 136.1, 0], [110, 122.5, 129.4, 154.3, 163.2, 0], [128, 138.7, 145.7, 154.6, 164.6, 1], [145, 119.9, 126.9, 146, 153, 1], [163, 118.1, 127.1, 136.2, 143.3, 0], [180, 130.4, 137.5, 149.6, 156.7, 0], [197, 140.8, 147.9, 158.1, 172.4, 0], [214, 124.7, 131.9, 157.5, 165.7, 1], [231, 119.8, 127, 133.2, 141.4, 1], [249, 111.7, 123.1, 131.4, 138.6, 1], [266, 98.3, 104.6, 125.4, 131.6, 1], [283, 79.6, 89, 106.8, 120.4, 1], [302, 51.2, 76.4, 91.2, 97.5, 0]],
  'martelo_det': [[11.9, 155, 169.8, 197.7, 208.6, 1], [29, 135.6, 147.2, 170.5, 186.8, 1], [46.9, 105.3, 123.9, 148, 161.2, 1], [63.9, 115.4, 123.9, 149.6, 161.2, 0], [81.8, 139.5, 149.6, 173.6, 183, 0], [98.9, 161.2, 172.9, 210.1, 218.7, 0], [116.7, 186.1, 198.5, 211.7, 235, 1], [133.8, 172.1, 183.7, 200, 208.6, 1], [150.9, 152.7, 169.8, 184.5, 192.3, 1], [168.8, 157.3, 171.3, 187.6, 199.3, 0], [186.6, 177.5, 187.6, 201.6, 217.1, 0], [203.7, 155, 165.9, 201.6, 209.3, 1], [221.2, 120.8, 138.7, 165.9, 173.6, 1], [238.6, 123.9, 137.9, 151.9, 158.1, 0], [256.5, 143.4, 152.7, 164.3, 180.6, 0], [274.4, 133.3, 141.8, 163.5, 169, 1], [291.4, 102.2, 113.9, 142.6, 151.1, 1], [308.9, 55.6, 75, 112.3, 121.6, 1], [326.4, 66.5, 75, 106.9, 121.6, 0], [343.8, 96.8, 107.6, 131.7, 143.4, 0], [361.3, 120.1, 131.7, 151.9, 165.1, 0], [378.4, 143.4, 152.7, 196.1, 211.7, 0], [396.2, 183, 196.1, 217.9, 234.2, 0], [414.1, 205.5, 218.7, 257.5, 269.9, 0], [430.4, 237.3, 255.9, 282.3, 294, 0], [451.5, 263.7, 272.2, 297.1, 332.8, 1]],
  'estrela_cadente_mini': [[22.2, 71.2, 75.1, 84.4, 88.3, 1], [34.3, 61.1, 62.7, 74.3, 79, 1], [44.8, 46.4, 50.3, 61.9, 65.8, 1], [56, 41.7, 49.5, 58, 60.3, 0], [66.9, 52.6, 56.5, 69.7, 73.5, 0], [78.1, 62.7, 68.1, 78.2, 82.9, 0], [89.4, 72, 75.1, 82.1, 84.4, 1], [100.3, 54.1, 58.8, 77.4, 81.3, 1], [111.9, 47.1, 52.6, 58, 60.3, 1], [122.4, 38.6, 40.9, 50.3, 51.8, 1], [132.5, 18, 34, 44, 46.4, 0]],
  'larry_williams_mini': [[21.5, 67.4, 72.1, 84.5, 89.2, 1], [33.2, 55.8, 59.7, 72.1, 77.5, 1], [45.2, 44.9, 50.4, 59.7, 65.1, 1], [56.1, 38.7, 46.5, 51.9, 55.8, 0], [66.9, 45.7, 51.1, 69.8, 73.7, 0], [78.2, 65.1, 69.8, 79.9, 86.9, 0], [89.5, 72.9, 76, 80.6, 89.2, 1], [100.7, 46.5, 50.4, 75.2, 79.1, 1], [112.4, 28.6, 33.3, 48.8, 53.5, 1], [123.6, 24, 32.5, 37.9, 45.7, 0], [134.9, 31, 34.8, 37.9, 46.5, 1], [146.5, 12.3, 17.8, 35.6, 40.3, 1]],
  'engolfo_baixa_mini': [[21.5, 13.9, 20.1, 31, 36.4, 0], [33.2, 24.7, 31, 46.5, 51.1, 0], [44.4, 38.7, 44.9, 54.2, 60.5, 0], [56.1, 48, 52.7, 59.7, 63.6, 0], [66.9, 52.7, 55.8, 60.5, 62.8, 1], [78.2, 53.5, 59.7, 69.8, 72.9, 0], [89.1, 65.1, 67.4, 73.7, 81.4, 0], [101.5, 23.2, 31.7, 72.1, 81.4, 1], [117.8, 20.1, 30.2, 55, 63.6, 0], [134.1, 46.5, 54.2, 73.7, 76.8, 0], [146.9, 68.2, 71.3, 85.3, 93.1, 0]],
  'setup_classico_mini': [[21.5, 73.7, 76, 86.1, 90, 1], [32.8, 62, 65.9, 76, 79.1, 1], [44.4, 53.5, 56.6, 65.1, 70.5, 1], [55.7, 41.8, 48, 56.6, 58.9, 1], [66.9, 44.1, 49.6, 55, 59.7, 0], [78.2, 51.9, 55, 61.2, 65.1, 0], [89.1, 57.3, 61.2, 72.9, 76, 0], [100.7, 62.8, 66.7, 72.9, 79.1, 1], [112, 42.6, 46.5, 65.9, 69.8, 1], [123.6, 36.4, 40.3, 46.5, 49.6, 1], [134.9, 20.1, 27.1, 40.3, 44.1, 1], [146.9, 10.8, 15.4, 27.8, 32.5, 1]],
  'enforcado_mini': [[21.5, 68.2, 72.9, 85.3, 88.4, 1], [32.8, 58.9, 61.2, 73.7, 78.3, 1], [44.4, 44.9, 51.9, 62.8, 66.7, 1], [55.7, 41, 51.1, 56.6, 59.7, 0], [66.9, 51.9, 56.6, 69.8, 76.8, 0], [77.8, 58.9, 63.6, 69.8, 72.9, 1], [89.5, 37.2, 42.6, 62, 65.9, 1], [101.1, 26.3, 31, 41.8, 49.6, 1], [113.1, 29, 32.5, 37.9, 64, 0], [124.4, 31, 37.2, 42.6, 48.8, 0], [135.3, 37.9, 42.6, 59.7, 65.1, 0], [146.9, 52.7, 57.3, 76.8, 86.1, 0]],
};
const _curvaIfr = <Offset>[Offset(0.003, 0.315), Offset(0.028, 0.374), Offset(0.065, 0.144), Offset(0.111, 0.625), Offset(0.142, 0.653), Offset(0.183, 0.963), Offset(0.235, 0.703), Offset(0.274, 0.728), Offset(0.349, 0.220), Offset(0.393, 0.364), Offset(0.452, -0.018), Offset(0.506, 0.515), Offset(0.540, 0.412), Offset(0.597, 0.909), Offset(0.636, 0.719), Offset(0.672, 0.800), Offset(0.726, 0.258), Offset(0.757, 0.256), Offset(0.798, 0.114), Offset(0.829, 0.266), Offset(0.863, 0.139)];

/// Uma vela já na posição de desenho (y para baixo).
class _Vela {
  const _Vela(this.x, this.hi, this.topo, this.base, this.lo, this.alta);
  final double x, hi, topo, base, lo;
  final bool alta;
}

class GraficoCarta extends CustomPainter {
  const GraficoCarta(this.id, {this.tela = TelaGrafico.monitor, this.larg = 471});
  final String id;
  final TelaGrafico tela;
  final double larg; // largura do monitor, em pontos da arte (471 em cima, 417 embaixo)

  static const larguraDetalhe = 691.0, larguraMini = 168.0;

  /// Lado do sinal, primeira e última vela dele e linhas próprias de cada estratégia.
  static const _proprios = <String, (int, int, bool)>{
    'martelo': (6, 6, true),
    'estrela_cadente': (6, 6, false),
    'engolfo_alta': (5, 6, true),
    'larry_williams': (5, 5, true),
    'mark_minervini': (8, 8, true),
    'setup_classico': (8, 8, true),
    'turtle_trading': (8, 8, true),
  };
  static const _linhasProprias = <String, List<(String, List<double>)>>{
    'larry_williams': [('MME 9', [66, 60, 54, 48, 45, 47, 53, 62, 72])],
    'turtle_trading': [('Canal', [62, 62, 64, 66, 68, 70, 70, 71, 71])],
  };
  static const _nivelProprio = <String, (double, String)>{'mark_minervini': (80, 'Pivô'), 'setup_classico': (79, 'Pivô')};

  static (int, int, bool) sinalDe(String id) {
    final p = DesenhoSetup.padraoDe(id), i = DesenhoSetup.indicadorDe(id);
    return _proprios[id] ?? (p != null ? (p.$1, p.$2, p.$5) : (i != null ? (i.$3, i.$3, i.$5) : (5, 6, true)));
  }

  @override
  void paint(Canvas c, Size z) {
    final w = switch (tela) { TelaGrafico.detalhe => larguraDetalhe, TelaGrafico.mini => larguraMini, _ => larg };
    c.save();
    c.scale(z.width / w);
    if (tela == TelaGrafico.detalhe) _grade(c);
    if (id == 'ind_ifr' && tela != TelaGrafico.detalhe) {
      _ifr(c, tela == TelaGrafico.mini ? const Rect.fromLTRB(7, 28, 162, 73) : Rect.fromLTRB(15, 86, w - 16, 156.5));
    } else {
      _velas(c, w);
    }
    c.restore();
  }

  void _grade(Canvas c) {
    final p = Paint()..color = const Color(0x2A5C8AC4)..strokeWidth = 1.2;
    for (var x = 27.0; x < 691; x += 79.8) {
      c.drawLine(Offset(x, 4), Offset(x, 388), p);
    }
    for (var y = 25.0; y < 388; y += 49) {
      c.drawLine(Offset(4, y), Offset(687, y), p);
    }
    // painéis apagados nos cantos, como num terminal de verdade
    final f = Paint()..color = const Color(0x305C8AC4);
    for (final (x, y, l) in const [(552.0, 37.0, 104.0), (600.0, 48.0, 56.0), (613.0, 58.0, 43.0), (630.0, 68.0, 26.0), (38.0, 330.0, 38.0), (38.0, 340.0, 50.0), (38.0, 350.0, 104.0)]) {
      c.drawRect(Rect.fromLTWH(x, y, l, 5), f);
    }
    final l = Paint()..color = const Color(0x305C8AC4)..style = PaintingStyle.stroke..strokeWidth = 1.6;
    c.drawPath(Path()..moveTo(520, 92)..lineTo(558, 92)..lineTo(580, 66)..lineTo(597, 66)..lineTo(610, 50), l);
    c.drawPath(Path()..moveTo(88, 342)..lineTo(100, 331)..lineTo(118, 331)..lineTo(136, 309)..lineTo(172, 309), l);
  }

  static void _tracejada(Canvas c, double x0, double x1, double y, Color cor, double e, {double traco = 9, double vao = 6}) {
    final p = Paint()..color = cor..strokeWidth = e;
    for (var x = x0; x < x1; x += traco + vao) {
      c.drawLine(Offset(x, y), Offset(min(x + traco, x1), y), p);
    }
  }

  static Path _curva(List<Offset> p) {
    final o = Path()..moveTo(p.first.dx, p.first.dy);
    for (var i = 0; i < p.length - 1; i++) {
      final a = p[max(i - 1, 0)], b = p[i], d = p[i + 1], e = p[min(i + 2, p.length - 1)];
      o.cubicTo(b.dx + (d.dx - a.dx) / 6, b.dy + (d.dy - a.dy) / 6, d.dx - (e.dx - b.dx) / 6, d.dy - (e.dy - b.dy) / 6, d.dx, d.dy);
    }
    return o;
  }

  void _faixa(Canvas c, Rect r, {bool meio = true}) {
    c.drawRect(r, Paint()..color = const Color(0x40623C8F));
    final e = tela == TelaGrafico.mini ? 1.1 : 1.6;
    final cor = tela == TelaGrafico.mini ? const Color(0x99A6B5D3) : const Color(0x88AAB6D4);
    for (final y in [r.top, if (meio) r.center.dy, r.bottom]) {
      _tracejada(c, r.left, r.right, y, cor, e, traco: tela == TelaGrafico.mini ? 5 : 8, vao: tela == TelaGrafico.mini ? 3.5 : 5);
    }
  }

  void _ifr(Canvas c, Rect r) {
    _faixa(c, r);
    c.drawPath(
        _curva([for (final o in _curvaIfr) Offset(r.left + o.dx * r.width, r.top + o.dy * r.height)]),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tela == TelaGrafico.mini ? 1.7 : 3
          ..strokeCap = StrokeCap.round
          ..color = roxoCurva);
  }

  void _desenha(Canvas c, _Vela v, double corpo, double pavio) {
    final p = Paint()..color = v.alta ? verdeVela : vermelhoVela;
    c.drawRect(Rect.fromLTRB(v.x - pavio / 2, v.hi, v.x + pavio / 2, v.lo), p);
    c.drawRect(Rect.fromLTRB(v.x - corpo / 2, v.topo, v.x + corpo / 2, max(v.base, v.topo + 1.6)), p);
  }

  void _circulo(Canvas c, Offset o, double r, double e) {
    c.drawCircle(o, r, Paint()..style = PaintingStyle.stroke..strokeWidth = e * 2.2..color = const Color(0x66F7BC3E)..maskFilter = MaskFilter.blur(BlurStyle.normal, e * 1.6));
    c.drawCircle(o, r, Paint()..style = PaintingStyle.stroke..strokeWidth = e
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFBD367), Color(0xFFEAA836)]).createShader(Rect.fromCircle(center: o, radius: r)));
  }

  /// A subida ou a queda que veio antes do padrão: preços inventados, mas sempre os mesmos, terminando onde o desenho da carta começa.
  static List<List<double>> _antes(List<List<double>> base, int n) {
    final ini = base.first[0], lado = base[2][3] < ini ? -1 : 1;
    double fecha(int k) => ini + lado * k * 1.9 + 7 * sin(k * 0.95) * min(1, k / 3);
    return [
      for (var k = n; k >= 1; k--)
        () {
          final a = fecha(k), f = k == 1 ? ini : fecha(k - 1);
          return [a, max(a, f) + 1.2 + (k * 37 % 5) * 0.7, min(a, f) - 1.2 - (k * 23 % 5) * 0.7, f];
        }()
    ];
  }

  void _velas(Canvas c, double w) {
    final mini = tela == TelaGrafico.mini, det = tela == TelaGrafico.detalhe;
    final chave = mini && _tracadas.containsKey('${id}_mini') ? '${id}_mini' : (det ? '${id}_det' : id);
    final corpo = mini ? 7.8 : (det ? 11.6 : 10.6), pavio = mini ? 1.5 : (det ? 1.9 : 1.7), anel = mini ? 1.6 : (det ? 5.0 : 3.6);
    final tr = _tracadas[chave];
    if (tr != null) {
      final emMini = mini && chave == id; // o gráfico do monitor reduzido para a miniatura
      final fx = emMini ? 128 / 317 : 1.0, fy = emMini ? 67 / 139 : 1.0;
      final v = [for (final t in tr) _Vela(emMini ? 13 + (t[0] - 24) * fx : t[0], (t[1] - (emMini ? 32 : 0)) * fy + (emMini ? 20 : 0), (t[2] - (emMini ? 32 : 0)) * fy + (emMini ? 20 : 0), (t[3] - (emMini ? 32 : 0)) * fy + (emMini ? 20 : 0), (t[4] - (emMini ? 32 : 0)) * fy + (emMini ? 20 : 0), t[5] == 1)];
      final comAnel = id == 'martelo' || id == 'estrela_cadente';
      if (mini && !comAnel) _linhasMini(c);
      final u = v.last;
      if (det) _planoDoTrade(c, u, entrada: id == 'martelo' ? u.topo : u.base, stop: u.lo + 5, passos: 2, alta: true);
      for (final x in v) {
        final ultima = x == u && comAnel;
        _desenha(c, x, emMini ? 5.2 : (det && ultima ? 21.7 : (!mini && ultima ? 15 : corpo)), pavio);
      }
      if (comAnel) _circulo(c, Offset(u.x, (u.hi + u.lo) / 2 + (det ? -1 : (id == 'martelo' ? -1 : 2) * (mini ? 0.5 : 1))), mini ? 19 : (det ? 52 : 34.5), anel);
      return;
    }

    final base = DesenhoSetup.velasDe(id) ?? DesenhoSetup.velasDe('engolfo_alta')!;
    final (a, b, alta) = sinalDe(id);
    final ind = DesenhoSetup.indicadorDe(id);
    final painel = ind?.$2;
    final nAntes = mini ? 3 : (det ? 14 : 11);
    final serie = [..._antes(base, nAntes), ...mini ? base : base.take(b + 1)];
    final n = serie.length;
    final r = mini
        ? Rect.fromLTRB(21.5, 14, 147, painel == null ? 90 : 58)
        : det
            ? Rect.fromLTRB(14, 58, 452, painel == null ? 346 : 268)
            : Rect.fromLTRB(24, 56, w * 0.724, painel == null ? 171 : 122);
    final passo = r.width / (n - 1);
    var lo = serie.map((v) => v[2]).reduce(min), hi = serie.map((v) => v[1]).reduce(max);
    // no detalhe: o stop e o alvo de verdade da carta também precisam caber
    final sinal = serie[nAntes + b];
    double? stop, alvo;
    if (det) {
      final padrao = serie.sublist(nAntes + a, nAntes + b + 1);
      final atr = serie.map((v) => v[1] - v[2]).reduce((x, y) => x + y) / n;
      final cedo = switch (id) { 'setup_classico' => serie.sublist(nAntes + 4, nAntes + 6), 'mark_minervini' => [serie[nAntes + 6]], _ => padrao };
      final ponta = alta ? cedo.map((v) => v[2]).reduce(min) : cedo.map((v) => v[1]).reduce(max);
      final folga = id == 'turtle_trading' ? 0.0 : (ind != null ? 1.5 * atr : 1.2);
      stop = id == 'turtle_trading' ? sinal[3] - 2 * atr : ponta + (alta ? -folga : folga);
      if ((sinal[3] - stop).abs() < 9) stop = sinal[3] + (alta ? -9 : 9); // sinal colado no fechamento: afasta só para dar para ler
      final risco = (sinal[3] - stop).abs();
      if (id != 'turtle_trading' && id != 'larry_williams') alvo = sinal[3] + (alta ? 1 : -1) * risco * (id == 'mark_minervini' ? 3 : 2);
      lo = min(lo, min(stop, alvo ?? stop));
      hi = max(hi, max(stop, alvo ?? stop));
    }
    double y(double v) => r.top + (hi - v) / (hi - lo) * r.height;
    double x(int i) => r.left + passo * i;
    final larguraCorpo = min(corpo, passo * 0.66);
    if (mini) _linhasMini(c, painel == null ? 1 : 0.62);

    // linhas sobre o preço (médias, VWAP, nuvem, canal, níveis)
    final linhas = _linhasProprias[id] ?? ind?.$1 ?? const <(String, List<double>)>[];
    final nivel = _nivelProprio[id] ?? ind?.$6 ?? DesenhoSetup.padraoDe(id)?.$4;
    if (nivel != null && nivel.$1 > lo && nivel.$1 < hi) {
      _tracejada(c, r.left - 6, det ? 480 : (mini ? r.right + 8 : w - 17), y(nivel.$1), const Color(0xAA7FA8E8), mini ? 1 : 1.8);
      if (det) _texto(c, nivel.$2, Offset(8, y(nivel.$1) - 24), 19, const Color(0xFF9DBCEB));
      if (!mini && !det) _texto(c, nivel.$2, Offset(w - 17, y(nivel.$1) - 22), 16, const Color(0xFF9DBCEB), direita: true);
    }
    c.save();
    c.clipRect(Rect.fromLTRB(0, r.top - 6, w, r.bottom + 6));
    final prontas = [
      for (final (_, vals) in linhas)
        [
          for (var i = 0; i < n; i++)
            Offset(x(i), y(i >= nAntes ? vals[i - nAntes] : _media(serie, i) + (vals[0] - _media(serie, nAntes)) * (i / nAntes)))
        ]
    ];
    if (id == 'ind_ichimoku' && prontas.length == 2) {
      c.drawPath(Path()..addPolygon([...prontas[0], ...prontas[1].reversed], true), Paint()..color = const Color(0x33A06EE8));
    }
    for (final (k, p) in prontas.indexed) {
      c.drawPath(_curva(p), Paint()..style = PaintingStyle.stroke..strokeWidth = mini ? 1.5 : 2.6..color = k == 0 ? const Color(0xFF5CC0F0) : const Color(0xFFF1B63D));
    }
    c.restore();

    if (det) _planoDoTrade(c, _Vela(x(n - 1), y(sinal[1]), 0, 0, y(sinal[2]), alta), entrada: y(sinal[3]), stop: y(stop!), alvoY: alvo == null ? null : y(alvo), alta: alta);
    for (final (i, v) in serie.indexed) {
      _desenha(c, _Vela(x(i), y(v[1]), y(max(v[0], v[3])), y(min(v[0], v[3])), y(v[2]), v[3] >= v[0]), larguraCorpo, pavio);
    }
    if (!mini) {
      final grupo = serie.sublist(nAntes + a, nAntes + b + 1);
      final gHi = y(grupo.map((v) => v[1]).reduce(max)), gLo = y(grupo.map((v) => v[2]).reduce(min));
      final raio = max(det ? 44.0 : 27.0, sqrt(pow((b - a) * passo / 2 + larguraCorpo / 2, 2) + pow((gLo - gHi) / 2, 2)) * 0.98 + 3);
      _circulo(c, Offset(x(nAntes + a) + (b - a) * passo / 2, (gHi + gLo) / 2), raio, anel);
    }

    // o painel de baixo: volume ou oscilador
    if (painel != null) {
      final q = mini ? const Rect.fromLTRB(7, 66, 162, 90) : (det ? const Rect.fromLTRB(8, 296, 683, 362) : Rect.fromLTRB(15, 130, w - 16, 168));
      final vals = [for (var i = nAntes; i > 0; i--) _meio(painel.$2) + (painel.$2[(i * 2) % 9] - _meio(painel.$2)) * 0.45, ...painel.$2.take(mini ? 9 : b + 1)];
      final l2 = [...painel.$2, ...painel.$3].reduce(min) - 4, h2 = [...painel.$2, ...painel.$3].reduce(max) + 4;
      double y2(double v) => q.bottom - (v - l2) / (h2 - l2) * q.height;
      if (painel.$4) {
        for (final (i, v) in vals.indexed) {
          c.drawRect(Rect.fromLTRB(x(i) - larguraCorpo / 2, q.bottom - v / h2 * q.height, x(i) + larguraCorpo / 2, q.bottom), Paint()..color = i == nAntes + b ? const Color(0xFFF7BC3E) : const Color(0x995C8AC4));
        }
      } else {
        _faixa(c, q, meio: painel.$3.isEmpty);
        for (final nv in painel.$3) {
          _tracejada(c, q.left, q.right, y2(nv), const Color(0xCCAAB6D4), mini ? 1 : 1.6);
        }
        c.drawPath(_curva([for (final (i, v) in vals.indexed) Offset(x(i), y2(v))]), Paint()..style = PaintingStyle.stroke..strokeWidth = mini ? 1.6 : 2.8..strokeCap = StrokeCap.round..color = roxoCurva);
      }
      if (det) _texto(c, painel.$1, Offset(q.right - 6, q.top + 4), 18, const Color(0xFFB9A3E6), direita: true);
    }
  }

  static double _meio(List<double> l) => (l.reduce(min) + l.reduce(max)) / 2;
  static double _media(List<List<double>> s, int i) {
    final p = s.sublist(max(0, i - 2), min(s.length, i + 3));
    return p.map((v) => v[3]).reduce((a, b) => a + b) / p.length;
  }

  void _linhasMini(Canvas c, [double f = 1]) {
    for (final (i, y) in const [14.0, 33.0, 52.0, 70.0, 89.0].indexed) {
      c.drawLine(Offset(7, 14 + (y - 14) * f), Offset(161, 14 + (y - 14) * f), Paint()..strokeWidth = i == 2 ? 1.4 : 0.9..color = i == 2 ? const Color(0x885C86C4) : const Color(0x445C86C4));
    }
  }

  static void _texto(Canvas c, String t, Offset o, double tam, Color cor, {bool direita = false, FontWeight peso = FontWeight.w500}) {
    final p = TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Roboto', fontSize: tam, fontWeight: peso, color: cor)), textDirection: TextDirection.ltr)..layout();
    p.paint(c, direita ? o - Offset(p.width, 0) : o);
  }

  /// Entrada (pontilhada), stop e alvo, na distância certa: o alvo fica a 2 vezes o risco (ou o que a carta manda).
  void _planoDoTrade(Canvas c, _Vela u, {required double entrada, required double stop, double? alvoY, int? passos, required bool alta}) {
    _tracejada(c, 5, 686, entrada, const Color(0xAA3FB574), 1.3, traco: 2.6, vao: 2);
    final alvo = alvoY ?? (passos == null ? null : entrada - (stop - entrada) * passos);
    for (final (y, t, cor) in [if (alvo != null) (alvo, 'ALVO', verdeVela), (stop, 'STOP', vermelhoVela)]) {
      _tracejada(c, u.x - 46, 575, y, cor, 3, traco: 12, vao: 7.5);
      _texto(c, t, Offset(585, y - 20), 33.5, cor, peso: FontWeight.w700);
    }
  }

  @override
  bool shouldRepaint(GraficoCarta o) => o.id != id || o.tela != tela || o.larg != larg;
}
