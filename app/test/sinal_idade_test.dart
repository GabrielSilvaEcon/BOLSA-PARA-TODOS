import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/idade_tela.dart';
import 'package:tickerhunters/sinal_idade.dart';

import 'cla_test.dart' show ApiFalsa;

void main() {
  const canal = MethodChannel('tickerhunters/avisos');
  Future<List<Object?>> manda(WidgetTester t, Object? Function() loja, {bool ligado = true}) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => loja());
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    final api = ApiFalsa({'POST /idade/loja': (_) => {'idade': 'ok'}});
    await mandarSinalDeIdade(api, ligado: ligado);
    return api.corpos;
  }

  testWidgets('manda ao servidor só o que a loja compartilhou', (t) async {
    expect(await manda(t, () => {'ate': 15}), [{'ate': 15}]);
    expect(await manda(t, () => {'ate': null}), [{'ate': null}]); // 18 ou mais
    expect(await manda(t, () => null), isEmpty); // não compartilhada
    expect(await manda(t, () => throw PlatformException(code: 'x')), isEmpty);
    expect(await manda(t, () => {'ate': 15}, ligado: false), isEmpty); // app fora da loja
  });

  testWidgets('barrado pela faixa da loja: explica de onde veio e como corrigir', (t) async {
    t.view.physicalSize = const Size(720, 1500);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: IdadeTela(api: ApiFalsa(const {}), aoResponder: (_) {}, volta: '')));
    await t.pump();
    expect(find.textContaining('A Google Play informou uma idade menor'), findsOneWidget);
    expect(find.byKey(const Key('idade_conta')), findsOneWidget);
  });
}
