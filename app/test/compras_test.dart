import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/loja.dart';
import 'package:tickerhunters/navegacao.dart';
import 'package:tickerhunters/protecao.dart';

import 'cla_test.dart' show ApiFalsa;

Map<String, dynamic> _loja(bool venda) => {
      'saldo': 100,
      'venda': venda,
      'itens': const [],
      'passe': {'premium': false, 'reais': '19,90'},
      'pacotes': [
        {'tc': 120, 'reais': '4,90'},
        {'tc': 600, 'reais': '19,90'},
        {'tc': 1300, 'reais': '39,90'},
      ],
      'totais': {'recebido': 100, 'usado': 0},
      'compras': const [],
      'historico': const [],
    };

Future<void> _abre(WidgetTester t, {bool venda = true, required Future<Map<String, dynamic>?> Function(Api, String) comprar}) async {
  t.view.physicalSize = const Size(1189, 2600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({'efeitos_reduzidos': true});
  await t.pumpWidget(MaterialApp(home: Scaffold(body: LojaTela(api: ApiFalsa({'GET /loja': (_) => _loja(venda), 'GET /responsavel': (_) => {}}), comprar: comprar))));
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
  await t.scrollUntilVisible(find.byKey(const Key('loja_pacote_1')), 300, scrollable: find.byType(Scrollable).first);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> _toca(WidgetTester t) async {
  await t.tap(find.byKey(const Key('loja_pacote_1')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
}

void main() {
  tearDown(() => Protecao.estado.value = const {});

  testWidgets('com a venda aberta o pacote é comprado e o saldo é relido', (t) async {
    final pedidos = <String>[];
    final antes = saldoMudou.value;
    await _abre(t, comprar: (_, p) async {
      pedidos.add(p);
      return {'produto': p, 'tc': 600, 'saldo': 700};
    });
    expect(find.text('em breve'), findsNothing);
    expect(find.text('R\$ 19,90'), findsWidgets);
    await _toca(t);
    expect(pedidos, ['tc_600']);
    expect(saldoMudou.value, antes + 1);
    expect(find.text('Você recebeu 600 TC!'), findsOneWidget);
  });

  testWidgets('pagamento demorado avisa que está em análise e não mexe no saldo', (t) async {
    final antes = saldoMudou.value;
    await _abre(t, comprar: (_, __) async => {'pendente': true, 'msg': 'Pagamento em análise.'});
    await _toca(t);
    expect(find.text('COMPRA EM ANÁLISE'), findsOneWidget);
    expect(saldoMudou.value, antes);
  });

  testWidgets('erro na compra aparece com o motivo; desistir não mostra nada', (t) async {
    await _abre(t, comprar: (_, __) async => null);
    await _toca(t);
    expect(find.textContaining('COMPRA'), findsNothing);
    await _abre(t, comprar: (_, __) async => throw ApiErro('Não deu.'));
    await _toca(t);
    expect(find.text('COMPRA NÃO CONCLUÍDA'), findsOneWidget);
    expect(find.text('Não deu.'), findsOneWidget);
  });

  testWidgets('conta de menor sem liberação: não abre a compra', (t) async {
    Protecao.estado.value = const {'protegido': true, 'lib': {'compras': false}};
    var abriu = false;
    await _abre(t, comprar: (_, __) async {
      abriu = true;
      return null;
    });
    await _toca(t);
    expect(abriu, isFalse);
    expect(find.byKey(const Key('loja_pacote_1')), findsNothing); // foi para a Área do Responsável
  });

  testWidgets('sem a venda aberta no servidor: só a vitrine', (t) async {
    var abriu = false;
    await _abre(t, venda: false, comprar: (_, __) async {
      abriu = true;
      return null;
    });
    expect(find.text('em breve'), findsWidgets);
    await _toca(t);
    expect(abriu, isFalse);
  });
}
