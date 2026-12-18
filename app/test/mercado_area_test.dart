import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/carteira.dart';
import 'package:tickerhunters/mercado.dart';
import 'package:tickerhunters/mercado_area.dart';

class _ApiFalsa extends Api {
  _ApiFalsa() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String caminho) async => {};
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async => {'ok': true};
}

void main() {
  testWidgets('área Mercado: abre na Carteira, troca para Análise e atende pedido de fora', (t) async {
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: MercadoArea(api: _ApiFalsa()))));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Carteira'), findsWidgets);
    expect(find.text('Análise'), findsOneWidget);
    expect(find.byType(CarteiraTela), findsOneWidget);
    expect(find.byType(MercadoTela), findsNothing); // só monta quando abre
    await t.tap(find.byKey(const Key('mercado_sub_1')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(MercadoTela), findsOneWidget);
    mercadoSubAba.value = 0;
    await t.pump(const Duration(milliseconds: 300));
    expect(mercadoSubAba.value, isNull);
    final pilha = t.widget<IndexedStack>(find.byType(IndexedStack).first);
    expect(pilha.index, 0);
  });
}
