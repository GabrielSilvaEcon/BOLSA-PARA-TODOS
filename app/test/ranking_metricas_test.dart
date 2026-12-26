import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_busca.dart' show FichaCla;
import 'package:tickerhunters/escudo.dart';
import 'package:tickerhunters/ranking.dart';

/// Ranking: seletor (Trade, Aprender, Carteira), métricas do Trade (Troféus, Retorno, Melhor e Pior trade) e o cartão "Sua posição".
void main() {
  testWidgets('seletor, métricas do Trade, sua posição e Carteira só com a temporada', (t) async {
    final pedidos = <String>[];
    final linha = {'pos': 1, 'nome': 'bia_t', 'usuario': 'bia_t', 'valor': 1500.5, 'eu': false, 'divisao': {'nome': 'Sardinha'}, 'ativo': ''};
    final cli = MockClient((r) async {
      pedidos.add(r.url.toString());
      final corpo = r.url.path.startsWith('/ranking/')
          ? {'nome': 'Trade Battle', 'total': 1, 'linhas': [linha], 'eu': {'pos': 42, 'nome': 'leo', 'valor': 1500.5, 'eu': true, 'divisao': {'nome': 'Ouro'}, 'hoje': 12, 'ativo': 'BTC', 'bonus': 12.0, 'dd': -3.1, 'dias': 14}, 'hora': '10:00',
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
      expect(find.byKey(const Key('rk_seletor')), findsOneWidget);
      expect(find.byKey(const Key('rk_titulo')), findsOneWidget);
      for (final k in ['rk_avatar', 'rk_ts', 'rk_tc']) {
        expect(find.byKey(Key(k)), findsNothing, reason: 'o topo de jogador é só da tela inicial');
      }
      expect(pedidos.any((u) => u.contains('/trade/saldo')), isFalse);
      expect(find.text('Trade'), findsOneWidget);
      for (final m in ['trofeus', 'retorno', 'melhor', 'pior']) {
        expect(find.byKey(Key('rk_metrica_$m')), findsOneWidget);
      }
      expect(find.byKey(const Key('rk_sua_posicao')), findsOneWidget);
      expect(find.text('Seu Desempenho no Trade'), findsNothing);
      expect(find.text('+12 hoje'), findsOneWidget);                                  // saldo de troféus do dia
      await t.tap(find.byKey(const Key('rk_metrica_melhor')));
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(pedidos.any((u) => u.contains('metrica=melhor')), isTrue);
      expect(find.textContaining('Bônus de linhas +12%'), findsOneWidget);
      await t.tap(find.byKey(const Key('rk_seletor')));
      await t.pumpAndSettle();
      expect(find.text('Aprender'), findsOneWidget);
      await t.tap(find.text('Carteira'));
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(find.text('+12,0% hoje'), findsWidgets);                                // retorno do dia na Carteira (mesmo mock: hoje=12)
      expect(find.byKey(const Key('rk_temporada')), findsOneWidget);                 // etiqueta da temporada só na Carteira
      expect(find.text('Amigos'), findsNothing);                                      // e sem filtro de amigos
      expect(find.byKey(const Key('rk_metrica_melhor')), findsNothing);
      expect(t.takeException(), isNull);
    }, () => cli);
  });

  testWidgets('mostra o top 10, e VER TODOS abre o resto', (t) async {
    final cli = MockClient((r) async {
      final linhas = [for (var i = 1; i <= 17; i++) {'pos': i, 'nome': 'pessoa$i', 'valor': 3000 - i, 'eu': i == 2, 'divisao': {'id': 'bronze', 'nome': 'Sardinha'}, 'ativo': ''}];
      return http.Response(jsonEncode(r.url.path.startsWith('/ranking/') ? {'nome': 'Trade', 'total': 17, 'linhas': linhas, 'eu': linhas[1]} : <String, dynamic>{}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    });
    t.view.physicalSize = const Size(320, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(home: RankingTela(api: Api())));
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(find.text('TOP 10'), findsOneWidget);
      expect(find.text('Sardinha'), findsNothing); // só o brasão
      expect(find.byType(Escudo), findsWidgets);
      expect(find.text('pessoa10'), findsOneWidget);
      expect(find.text('pessoa11'), findsNothing);
      await t.tap(find.text('VER TODOS (17)'));
      await t.pump();
      expect(find.text('pessoa17'), findsOneWidget);
      await t.tap(find.text('VER SÓ O TOP 10'));
      await t.pump();
      expect(find.text('pessoa11'), findsNothing);
      expect(t.takeException(), isNull);
    }, () => cli);
  });

  testWidgets('Clãs: o lucro somado nas guerras, o seu clã em destaque e a ficha ao tocar', (t) async {
    Map<String, dynamic> cla(String id, int? pos, num valor, int g, int w, bool eu) =>
        {'id': id, 'nome': 'Clã $id', 'sigla': id.toUpperCase(), 'brasao': '', 'nivel': 2, 'membros': 5, 'max_membros': 20, 'pontos_guerra': 40, 'pos': pos, 'valor': valor, 'guerras': g, 'vitorias': w, 'eu': eu};
    final linhas = [cla('aa', 1, 12594.4, 3, 2, false), cla('bb', 2, -505, 1, 0, true)];
    final cli = MockClient((r) async => http.Response(
        jsonEncode(r.url.path == '/ranking/clas/tela' ? {'nome': 'Clãs', 'total': 2, 'linhas': linhas, 'eu': linhas[1]} : <String, dynamic>{}), 200,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    t.view.physicalSize = const Size(320 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      Future<void> assentar() => t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      await t.pumpWidget(MaterialApp(home: RankingTela(api: Api())));
      await assentar();
      await t.tap(find.byKey(const Key('rk_seletor')));
      await assentar();
      await t.tap(find.text('Clãs'));
      await assentar();
      expect(find.text('SEU CLÃ'), findsOneWidget);
      expect(find.text('+ T\$ 12.594'), findsOneWidget);
      expect(find.text('- T\$ 505'), findsNWidgets(2));
      expect(find.text('3 guerras · 2 vitórias'), findsOneWidget);
      expect(find.text('1 guerra'), findsNWidgets(2));
      expect(find.text('2 clãs'), findsOneWidget);
      await t.tap(find.byKey(const Key('rk_cla_aa')));
      await assentar();
      expect(find.byType(FichaCla), findsOneWidget);
      expect(find.byKey(const Key('fc_entrar')), findsNothing, reason: 'quem já tem clã só vê a ficha');
      expect(t.takeException(), isNull);
    }, () => cli);
  });
}
