import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/resultado_x1.dart';

void main() {
  testWidgets('Resultado X1: arena e saldo real separados, ativo revelado, sem estourar em tela pequena', (t) async {
    t.view.physicalSize = const Size(320 * 3, 568 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: ResultadoX1(aoFechar: () {}, dados: const {
            'arena': {'resultado': 'vitoria', 'trofeus': 28},
            'pnl': {'meu': 152.4, 'meuPct': 1.52, 'adversario': -80.0, 'adversarioPct': -0.8},
            'revelado': {'ticker': 'PETR4', 'data': '14/08/2024', 'resumo': 'PETR4 subiu 1,10% nesses 37 candles de 15 min.'},
          }),
        ),
      ),
    ));
    expect(find.text('VITÓRIA!'), findsOneWidget);
    expect(find.text('+28 troféus'), findsOneWidget);
    expect(find.text('+T\$ 152,40'), findsOneWidget);
    expect(find.text('−T\$ 80,00'), findsOneWidget);
    expect(find.textContaining('PETR4 · 14/08/2024'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    expect(t.takeException(), isNull);
  });
}
