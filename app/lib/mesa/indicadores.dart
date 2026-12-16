import 'dart:math';

import '../grafico/modelo.dart';

/// Indicadores da mesa nativa, com as MESMAS contas da mesa web (trader_front/index.html), para os dois lados mostrarem o mesmo número.
/// Cada função devolve uma lista do tamanho das velas, com null onde ainda não há candles suficientes.

List<double?> mediaSimples(List<Vela> v, int n) {
  final o = <double?>[];
  var s = 0.0;
  for (var i = 0; i < v.length; i++) {
    s += v[i].c;
    if (i >= n) s -= v[i - n].c;
    o.add(i >= n - 1 ? s / n : null);
  }
  return o;
}

/// Média exponencial sobre uma série qualquer (pula os null do começo; começa pela média simples dos n primeiros).
List<double?> mediaExpSerie(List<double?> x, int n) {
  final o = <double?>[];
  final k = 2 / (n + 1);
  double? e;
  var cnt = 0;
  var s = 0.0;
  for (final v in x) {
    if (v == null) {
      o.add(null);
      continue;
    }
    if (e == null) {
      s += v;
      cnt++;
      if (cnt < n) {
        o.add(null);
        continue;
      }
      e = s / n;
    } else {
      e = v * k + e * (1 - k);
    }
    o.add(e);
  }
  return o;
}

List<double?> mediaExp(List<Vela> v, int n) => mediaExpSerie([for (final x in v) x.c], n);

List<double?> rsi(List<Vela> v, int n) {
  final o = List<double?>.filled(v.length, null);
  if (v.length <= n) return o;
  var g = 0.0, l = 0.0;
  for (var i = 1; i <= n; i++) {
    final d = v[i].c - v[i - 1].c;
    if (d >= 0) {
      g += d;
    } else {
      l -= d;
    }
  }
  g /= n;
  l /= n;
  o[n] = l == 0 ? 100 : 100 - 100 / (1 + g / l);
  for (var i = n + 1; i < v.length; i++) {
    final d = v[i].c - v[i - 1].c;
    g = (g * (n - 1) + (d > 0 ? d : 0)) / n;
    l = (l * (n - 1) + (d < 0 ? -d : 0)) / n;
    o[i] = l == 0 ? 100 : 100 - 100 / (1 + g / l);
  }
  return o;
}

class Bandas {
  const Bandas(this.media, this.sup, this.inf);
  final List<double?> media, sup, inf;
}

Bandas bollinger(List<Vela> v, {int n = 20, double k = 2}) {
  final m = mediaSimples(v, n);
  final u = <double?>[], d = <double?>[];
  for (var i = 0; i < v.length; i++) {
    final mi = m[i];
    if (mi == null) {
      u.add(null);
      d.add(null);
      continue;
    }
    var q = 0.0;
    for (var j = i - n + 1; j <= i; j++) {
      q += pow(v[j].c - mi, 2);
    }
    final dv = k * sqrt(q / n);
    u.add(mi + dv);
    d.add(mi - dv);
  }
  return Bandas(m, u, d);
}

class Macd {
  const Macd(this.linha, this.sinal, this.hist);
  final List<double?> linha, sinal, hist;
}

Macd macd(List<Vela> v) {
  final a = mediaExp(v, 12), b = mediaExp(v, 26);
  final m = [for (var i = 0; i < v.length; i++) (a[i] != null && b[i] != null) ? a[i]! - b[i]! : null];
  final s = mediaExpSerie(m, 9);
  return Macd(m, s, [for (var i = 0; i < v.length; i++) (m[i] != null && s[i] != null) ? m[i]! - s[i]! : null]);
}

/// ATR de Wilder: o tamanho médio do movimento de cada candle (usado para sugerir a distância do stop).
List<double?> atr(List<Vela> v, {int n = 14}) {
  final o = List<double?>.filled(v.length, null);
  double? a;
  for (var i = 1; i < v.length; i++) {
    final tr = [v[i].h - v[i].l, (v[i].h - v[i - 1].c).abs(), (v[i].l - v[i - 1].c).abs()].reduce(max);
    if (i < n) {
      a = (a ?? 0) + tr;
      continue;
    }
    a = i == n ? (a! + tr) / n : (a! * (n - 1) + tr) / n;
    o[i] = a;
  }
  return o;
}
