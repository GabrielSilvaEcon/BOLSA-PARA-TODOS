import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/partida.dart';
import 'package:tickerhunters/personagem/aro_vip.dart' show ArteVip;
import 'package:tickerhunters/portal.dart' show confrontoAtual;

/// Servidor que demora: a partida fica no carregamento.
class Lento extends Api {
  Lento() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) => Completer<Map<String, dynamic>>().future;
}

void main() {
  testWidgets('carregando a partida: porcentagem subindo e dicas que trocam', (t) async {
    await t.pumpWidget(MaterialApp(home: PartidaTela(api: Lento())));
    await t.pump(const Duration(milliseconds: 500));
    final p1 = int.parse(t.widget<Text>(find.byKey(const Key('carregando_pct'))).data!.replaceAll('%', ''));
    final d1 = t.widget<Text>(find.byKey(const Key('portal_dica'))).data;
    await t.pump(const Duration(seconds: 4));
    await t.pump(const Duration(milliseconds: 400));
    final p2 = int.parse(t.widget<Text>(find.byKey(const Key('carregando_pct'))).data!.replaceAll('%', ''));
    expect(p2, greaterThan(p1));
    expect(p2, lessThanOrEqualTo(95));
    expect(t.widget<Text>(find.byKey(const Key('portal_dica')).last).data, isNot(d1));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('vindo do portal: o VS (você x adversário) continua enquanto o gráfico carrega, uma vez só', (t) async {
    confrontoAtual = {
      'voce': {'nome': 'Hunter', 'avatar_img': 'pg:{"vip":"2026-12"}'},
      'adversarios': [
        {'nome': 'luana.swing'},
      ],
    };
    await t.pumpWidget(MaterialApp(home: PartidaTela(api: Lento())));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('carregando_vs')), findsOneWidget);
    expect(find.text('luana.swing'), findsOneWidget);
    expect(find.byType(ArteVip), findsOneWidget);                                  // só quem tem o Premium leva a borda
    expect(find.text('PREPARANDO\nA PARTIDA'), findsOneWidget);
    expect(confrontoAtual, isNull);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: PartidaTela(api: Lento())));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('carregando_vs')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
