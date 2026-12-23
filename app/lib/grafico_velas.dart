/// Períodos dos gráficos de preço: o código que o servidor entende e o rótulo do botão.
const periodosGrafico = [('1d', '1D'), ('1s', '1S'), ('1m', '1M'), ('3m', '3M'), ('6m', '6M'), ('1a', '1A'), ('5a', '5A')];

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

/// 'AAAA-MM-DD' -> 'DD/MM/AA'; 'AAAA-MM-DDTHH:MM' -> 'DD/MM HH:MM'.
String dataVela(String t, {bool curta = false}) {
  if (t.length >= 16) return curta ? t.substring(11, 16) : '${t.substring(8, 10)}/${t.substring(5, 7)} ${t.substring(11, 16)}';
  if (t.length >= 10) return curta ? '${t.substring(8, 10)}/${t.substring(5, 7)}' : '${t.substring(8, 10)}/${t.substring(5, 7)}/${t.substring(2, 4)}';
  return t;
}
