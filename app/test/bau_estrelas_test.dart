import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/efeitos.dart';

void main() {
  testWidgets('baú épico: as estrelas acendem uma a uma, o baú sobe de raridade, o prêmio vem com "?" e depois o valor', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: BauAnimado(raridade: 'epico', valor: 440)))));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('bau_estrela_0')), findsOneWidget);
    expect(find.byKey(const Key('bau_estrela_1')), findsNothing);
    expect(find.byKey(const ValueKey('bau_img_comum')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 650));
    expect(find.byKey(const Key('bau_estrela_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('bau_img_raro')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 650));
    expect(find.byKey(const Key('bau_estrela_2')), findsOneWidget);
    expect(find.byKey(const ValueKey('bau_img_epico')), findsOneWidget);
    expect(find.byKey(const Key('bau_estrela_3')), findsNothing); // épico: para na 3ª estrela
    await t.pump(const Duration(milliseconds: 750)); // fim das estrelas (2,3 s): começa a abertura
    await t.pump(const Duration(milliseconds: 2400)); // t ≈ 0.67: o prêmio entrou, ainda escondido
    expect(find.text('?'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(find.text('+440'), findsOneWidget);
    expect(find.text('Baú Épico aberto!'), findsOneWidget);
  });

  testWidgets('baú já aberto (sem animar): estado final direto', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: BauAnimado(raridade: 'raro', valor: 50, animar: false)))));
    await t.pump();
    expect(find.text('+50'), findsOneWidget);
    expect(find.byKey(const ValueKey('bau_img_raro')), findsOneWidget);
  });
}
