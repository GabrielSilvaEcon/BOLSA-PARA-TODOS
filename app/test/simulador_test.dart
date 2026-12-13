import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/simulador.dart';

void main() {
  test('juros compostos e aporte para meta', () {
    final s = projetarSaldo(inicial: 1000, aporte: 0, meses: 12, taxaAa: .10);
    expect(s.last, closeTo(1100, .01));
    final a = aporteParaMeta(meta: 10000, inicial: 0, meses: 12, taxaAa: 0);
    expect(a, closeTo(833.33, .01));
    final v = projetarSaldo(inicial: 0, aporte: a, meses: 12, taxaAa: 0).last;
    expect(v, closeTo(10000, .01));
  });

  testWidgets('tela mostra o resultado', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: SimuladorTela()));
    expect(find.text('Simulador'), findsOneWidget);
    expect(find.text('Os juros renderam'), findsOneWidget);
    expect(find.textContaining('por mês.'), findsOneWidget);
  });
}
