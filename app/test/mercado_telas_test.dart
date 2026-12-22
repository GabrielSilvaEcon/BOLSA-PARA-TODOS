import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/mercado.dart';

final mercado = {
  'hoje': [
    {'rotulo': 'Ibovespa', 'valor': '130.512', 'var': 0.8},
    {'rotulo': 'Dólar', 'valor': 'R\$ 5,42', 'var': -0.3},
    {'rotulo': 'Bitcoin', 'valor': 'US\$ 97.000', 'var': 1.9},
    {'rotulo': 'Índice do medo', 'valor': '62', 'nota': 'ganância'},
  ],
  'tipos': [
    {'id': 'acoes', 'titulo': 'Ações', 'descricao': 'Gráfico para você analisar', 'pronto': true},
    {'id': 'fii', 'titulo': 'FIIs', 'descricao': 'Fundos imobiliários: aluguel que cai todo mês', 'pronto': true},
  ],
  'populares': [
    {'ticker': 'PETR4', 'nome': 'Petrobras', 'setor': 'Petróleo'},
    {'ticker': 'VALE3', 'nome': 'Vale', 'setor': 'Mineração'},
  ],
  'criptos': [
    {'tipo': 'cripto', 'id': 'bitcoin', 'ticker': 'BTC', 'nome': 'Bitcoin', 'setor': 'Criptomoeda'},
  ],
  'fiis': [
    {'tipo': 'fii', 'ticker': 'MXRF11', 'nome': 'Maxi Renda', 'setor': 'Papel (recebíveis)'},
  ],
  'etfs': [
    {'tipo': 'etf', 'ticker': 'BOVA11', 'nome': 'iShares Ibovespa', 'setor': 'Ibovespa'},
  ],
  'aviso': 'Leitura educativa. Não é recomendação de compra ou venda.',
};

MockClient servidor(List<String> pedidos) => MockClient((r) async {
      pedidos.add(r.url.toString());
      final p = r.url.path;
      final Object corpo = switch (p) {
        '/mercado' => mercado,
        _ => <String, dynamic>{},
      };
      return http.Response(jsonEncode(corpo), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    });

Future<void> assentar(WidgetTester t) => t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));

void main() {
  testWidgets('Pesquisar ativos: abas por tipo e herói', (t) async {
    final pedidos = <String>[];
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(home: MercadoTela(api: Api())));
      await assentar(t);
      expect(find.text('MERCADO'), findsOneWidget);
      expect(find.text('MERCADO HOJE'), findsOneWidget);
      expect(find.text('PETR4'), findsOneWidget);
      await t.tap(find.text('FIIS'));
      await assentar(t);
      await t.scrollUntilVisible(find.text('MXRF11'), 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
      expect(find.text('MXRF11'), findsOneWidget);
      expect(find.text('TESOURO'), findsNothing);
      expect(t.takeException(), isNull);
    }, () => servidor(pedidos));
  });
}
