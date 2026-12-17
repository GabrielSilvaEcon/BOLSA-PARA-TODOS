import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/patrimonio_animado.dart';

Widget _app(num trade, num? cart) => MaterialApp(home: Scaffold(body: Center(child: PatrimonioAnimado(trade: trade, carteira: cart, som: false))));

void main() {
  testWidgets('saldo que sobe: conta até o valor novo e mostra o ganho', (t) async {
    await t.pumpWidget(_app(1000, 500));
    expect(find.textContaining('+'), findsNothing); // primeira leitura: sem festa
    await t.pumpWidget(_app(1250, 500));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('+'), findsOneWidget); // "+T$ 250" subindo
    await t.pumpAndSettle();
    expect(find.textContaining('+'), findsNothing);
    expect(find.textContaining('1.750'), findsOneWidget);
  });

  testWidgets('saldo que desce: troca o número sem festa', (t) async {
    await t.pumpWidget(_app(1000, null));
    await t.pumpWidget(_app(900, null));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('+'), findsNothing);
    expect(find.textContaining('900'), findsOneWidget);
  });
}
