import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/semana_resumo.dart';

void main() {
  test('comparação com a semana passada', () {
    expect(ResumoSemana.comparacao(100, null), isNull);
    expect(ResumoSemana.comparacao(100, 100), 'Igual à semana passada');
    expect(ResumoSemana.comparacao(150, 100)!.startsWith('▲'), isTrue);
    expect(ResumoSemana.comparacao(50, 100)!.startsWith('▼'), isTrue);
  });

  testWidgets('mostra partidas e convite quando não jogou', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ResumoSemana(semana: {'total': 0, 'partidas': 0}))));
    expect(find.textContaining('Nenhuma partida'), findsOneWidget);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ResumoSemana(semana: {'total': 120.5, 'partidas': 3, 'melhor': 90, 'anterior': 40}))));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('a mais que na semana passada'), findsOneWidget);
  });
}
