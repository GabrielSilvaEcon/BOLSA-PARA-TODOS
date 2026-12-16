import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/grafico/modelo.dart';
import 'package:tickerhunters/mesa/indicadores.dart';

List<Vela> serie(List<double> cs) => [
      for (var i = 0; i < cs.length; i++) Vela(o: i == 0 ? cs[0] : cs[i - 1], h: cs[i] + 0.5, l: cs[i] - 0.5, c: cs[i]),
    ];

void main() {
  final v = serie([for (var i = 0; i < 60; i++) 10 + (i % 7) * 0.3 + i * 0.05]);

  test('média simples e exponencial começam no candle certo', () {
    final s = mediaSimples(v, 20), e = mediaExp(v, 9);
    expect(s[18], isNull);
    expect(s[19], closeTo(v.take(20).map((x) => x.c).reduce((a, b) => a + b) / 20, 1e-9));
    expect(e[7], isNull);
    expect(e[8], isNotNull);
  });

  test('RSI fica entre 0 e 100; só alta dá 100', () {
    expect(rsi(v, 14).whereType<double>().every((x) => x >= 0 && x <= 100), isTrue);
    expect(rsi(serie([for (var i = 0; i < 30; i++) 10.0 + i]), 14).last, 100);
  });

  test('Bollinger: a média fica entre as bandas, que são simétricas', () {
    final b = bollinger(v);
    for (var i = 19; i < v.length; i++) {
      expect(b.sup[i]! >= b.media[i]! && b.media[i]! >= b.inf[i]!, isTrue);
      expect(b.sup[i]! - b.media[i]!, closeTo(b.media[i]! - b.inf[i]!, 1e-9));
    }
  });

  test('MACD: histograma = linha - sinal; preço constante dá zero', () {
    final m = macd(v);
    final i = v.length - 1;
    expect(m.hist[i], closeTo(m.linha[i]! - m.sinal[i]!, 1e-12));
    final c = macd(serie(List.filled(60, 20.0)));
    expect(c.linha.last, closeTo(0, 1e-12));
  });

  test('ATR: candles de amplitude fixa dão ATR igual à amplitude', () {
    final a = atr(serie(List.filled(40, 20.0)));
    expect(a[13], isNull);
    expect(a.last, closeTo(1.0, 1e-9));
  });
}
