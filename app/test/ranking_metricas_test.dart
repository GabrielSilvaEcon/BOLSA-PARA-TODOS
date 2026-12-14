import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/ranking.dart';

/// Ranking novo: abas TRADE/CARTEIRA/TICKER BATTLE, critérios do Trade e o card "Seu desempenho no Trade" (sem o card da divisão no topo).
void main() {
  testWidgets('critério Lucro pede a métrica ao servidor e não mostra o card de desempenho', (t) async {
    final pedidos = <String>[];
    final linha = {'pos': 1, 'nome': 'bia_t', 'usuario': 'bia_t', 'valor': 1500.5, 'eu': false, 'divisao': {'nome': 'Bronze'}, 'ativo': ''};
    final cli = MockClient((r) async {
      pedidos.add(r.url.toString());
      final corpo = r.url.path == '/ranking/trade/tela'
          ? {'nome': 'Trade Battle', 'total': 1, 'linhas': [linha], 'eu': null, 'hora': '10:00',
             'desempenho': {'partidas': 2, 'lucro': 600.0, 'ret_total': 6.0, 'ret_medio': 3.0, 'melhor': {'ret': 10.0, 'ativo': 'PETR4'}, 'pior': {'ret': -4.0, 'ativo': 'VALE3'}, 'top5': {'vitorias': 1, 'partidas': 2}}}
          : <String, dynamic>{};
      return http.Response(jsonEncode(corpo), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    });
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(home: RankingTela(api: Api())));
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(find.text('Trade Game'), findsOneWidget);
      expect(find.text('Carteira'), findsOneWidget);
      expect(find.text('TICKER BATTLE'), findsNothing);
      expect(find.text('Seu Desempenho no Trade'), findsNothing); // o card foi para o perfil
      expect(find.text('🛡 Divisões'), findsNothing);
      await t.tap(find.text('Lucro').first);
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(pedidos.any((u) => u.contains('metrica=lucro')), isTrue);
      expect(find.text('T\$ 1.500,50'), findsOneWidget);
      expect(t.takeException(), isNull);
    }, () => cli);
  });
}
