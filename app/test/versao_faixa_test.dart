import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/versao.dart';

void main() {
  testWidgets('a faixa de versão nova fica abaixo da barra do celular e some no X', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 40);
    addTearDown(t.view.reset);
    addTearDown(() => versaoNova.value = null);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [AvisoVersao()]))));
    expect(find.text('Atualizar'), findsNothing);
    versaoNova.value = 9;
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(t.getTopLeft(find.byType(FilledButton)).dy, greaterThanOrEqualTo(40));
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Atualizar'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
