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

  test('linhas extras do resumo: troféus, estudo, carteira e retorno/bônus do Trade, com o "hoje"', () {
    final ex = ResumoSemana.extras({
      'trofeus': {'semana': 40, 'hoje': 12, 'divisao': 'Ouro'},
      'estudo': {'semana': 340, 'hoje': 40},
      'carteira': {'semana': 8.4, 'hoje': -1.2},
      'trade': {'retorno': 3.0, 'bonus': 15.0, 'hoje': null},
    });
    expect(ex.map((e) => e.$2).toList(), ['Troféus · Ouro', 'Estudo', 'Carteira', 'Retorno no Trade', 'Bônus de linhas (média)']);
    expect(ex[0].$3, '+40');
    expect(ex[0].$4, '+12 hoje');
    expect(ex[2].$3, '+8,4%');
    expect(ex[2].$4, '-1,2% hoje');
    expect(ex[3].$4, isNull);
    expect(ResumoSemana.extras({'total': 10}), isEmpty);                       // servidor antigo: nada muda
  });

  testWidgets('as linhas extras aparecem no resumo, até para quem não jogou o Trade', (t) async {
    t.view.physicalSize = const Size(900, 1800);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ResumoSemana(semana: {'total': 0, 'partidas': 0, 'carteira': {'semana': 8.4, 'hoje': 1.2}, 'estudo': {'semana': 340, 'hoje': 0}}))));
    await t.pump(const Duration(seconds: 2));
    expect(find.textContaining('Nenhuma partida'), findsOneWidget);
    expect(find.byKey(const Key('semana_extra_Carteira')), findsOneWidget);
    expect(find.text('+8,4%'), findsOneWidget);
    expect(find.text('+1,2% hoje'), findsOneWidget);
    expect(find.text('340 pontos'), findsOneWidget);
  });
}
