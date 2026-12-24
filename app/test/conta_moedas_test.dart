import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/cabecalho.dart';
import 'package:tickerhunters/escudo.dart';

void main() {
  testWidgets('saldo do topo sobe: moedas voam até ele e depois o número conta', (t) async {
    Widget app(num v) => MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topCenter, child: SaldoAnimado(valor: v, estilo: const TextStyle(fontSize: 17)))));
    await t.pumpWidget(app(1000));
    await t.pump();
    expect(find.byKey(const Key('moedas_voando')), findsNothing);
    await t.pumpWidget(app(1500));
    await t.pump(); // quadro do post-frame: as moedas entram
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('moedas_voando')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('+T\$ 500,00'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('moedas_voando')), findsNothing);
    expect(find.textContaining('1.500'), findsOneWidget);
  });

  testWidgets('troféus: o +N conta do zero até o valor', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: ContaTrofeus(d: 29)))));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('+0'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    final meio = int.parse((t.widget<Text>(find.byKey(const Key('conta_trofeus'))).data ?? '').replaceAll('+', ''));
    expect(meio, inInclusiveRange(1, 28));
    await t.pumpAndSettle();
    expect(find.text('+29'), findsOneWidget);
  });
}
