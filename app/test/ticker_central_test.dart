import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/ticker.dart';

/// Central nova do Ticker Battle (arte do Modo Multiplayer): DESAFIAR, treinar contra o sistema, EDITAR DECK e Como funciona, sem estourar.
void main() {
  for (final tam in const [Size(390, 844), Size(360, 640)]) {
    testWidgets('central do Ticker Battle (${tam.width.toInt()}x${tam.height.toInt()})', (t) async {
      final cli = MockClient((r) async => http.Response(
          jsonEncode(r.url.path == '/ticker/central'
              ? {'valido': false, 'msg': 'Equipe suas cartas na Coleção', 'deck': [], 'equipadas': [], 'indicadores': {}, 'rodadas': 3}
              : {'id': null}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'}));
      t.view.physicalSize = tam * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await http.runWithClient(() async {
        await t.pumpWidget(MaterialApp(home: TickerTela(api: Api())));
        for (var i = 0; i < 20; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(find.bySemanticsLabel('Desafiar'), findsOneWidget);
        expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Editar deck'), findsOneWidget);
        expect(find.text('Treinar contra o sistema'), findsOneWidget);
        expect(find.byKey(const ValueKey('botao_info')), findsOneWidget);
        expect(find.text('Equipe suas cartas na Coleção'), findsOneWidget);
        expect(t.takeException(), isNull);
      }, () => cli);
    });
  }
}
