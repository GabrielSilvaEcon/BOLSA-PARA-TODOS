import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';

/// Estados REAIS do servidor (tirados de uma partida de treino nos testes da API): começo sem posição e com posição + stop + alvo.
Map<String, dynamic> fixture(String nome) => (jsonDecode(File('test/fixtures/$nome.json').readAsStringSync()) as Map).cast<String, dynamic>();

Future<(MesaNativa, List<Map<String, dynamic>>)> montar(WidgetTester t, Map<String, dynamic> args) async {
  final eventos = <Map<String, dynamic>>[];
  final mesa = MesaNativa(aoEvento: eventos.add, aoPronto: () {});
  t.view.physicalSize = const Size(412 * 2, 900 * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: Scaffold(body: mesa.widget())));
  mesa.desenhar(args);
  await t.pump();
  return (mesa, eventos);
}

void main() {
  testWidgets('COMPRAR manda a ordem a mercado com a quantidade do valor', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    final acao = ev.where((e) => e['evento'] == 'acao').toList();
    expect(acao, hasLength(1));
    expect(acao.first['dados']['tipo'], 'mercado');
    expect(acao.first['dados']['direcao'], 'alta');
    expect((acao.first['dados']['q'] as num) > 0, isTrue); // tutorial: 50% do capital, nunca zero ação
  });

  testWidgets('valor menor que 1 ação compra a mínima em vez de ficar parado', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.enterText(find.byType(TextField), '10');
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    expect(ev.lastWhere((e) => e['evento'] == 'acao')['dados']['q'], 1.0);
  });

  testWidgets('com posição: Stop + toque no gráfico move o stop; linhas mostram o valor em T\$', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_posicao'));
    expect(find.textContaining('Comprado'), findsOneWidget);
    await t.tap(find.text('🛑 Stop'));
    await t.pump();
    expect(find.textContaining('onde fica o STOP'), findsOneWidget);
    // toque perto do fundo da área de preços (abaixo do preço atual)
    final area = t.getRect(find.byKey(const ValueKey('mesa-grafico')));
    await t.tapAt(Offset(area.center.dx - 60, area.top + area.height * 0.8));
    await t.pump();
    final ult = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(ult['tipo'], 'mover_stop');
    expect((ult['preco'] as num) < (fixture('mesa_posicao')['mesa']['preco_atual'] as num), isTrue);
  });

  testWidgets('Zerar encerra a posição', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_posicao'));
    await t.tap(find.text('🏁 Zerar'));
    await t.pump();
    expect(ev.lastWhere((e) => e['evento'] == 'acao')['dados']['tipo'], 'encerrar');
  });

  testWidgets('pede o próximo candle na hora que o servidor indicou', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.pump(const Duration(seconds: 2));
    expect(ev.any((e) => e['evento'] == 'prox'), isTrue);
  });
}
