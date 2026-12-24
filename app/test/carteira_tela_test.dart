import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/carteira.dart';

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String caminho) async => caminho == '/eu' ? {'nivel': {'nivel': 14, 'pct': 0.42}, 'avatar_img': ''} : {
        'comecou': true, 'patrimonio': 11240.5, 'disponivel': 3200.0, 'investido': 8040.5, 'var_dia': 1.2, 'var_semana': 3.4,
        'retorno_total': 12.4, 'queda_maxima': -4.1, 'saldo_trade': 12480.0, 'ranking': 40, 'temporada': {'pos': 12, 'ret': 5.6},
        'serie': [for (var i = 0; i < 12; i++) {'d': '2026-12-${10 + i}', 'v': 10000.0 + i * 100}],
        'posicoes': [
          {'id': 'BTC', 'nome': 'Bitcoin · BTC', 'classe': 'cripto', 'qtd': 0.14, 'valor': 4250.3, 'pct': 0.024, 'pm': 1, 'preco': 1},
          {'id': 'AAPL', 'nome': 'Apple · AAPL', 'classe': 'acao', 'qtd': 15, 'valor': 1150.0, 'pct': -0.008, 'pm': 1, 'preco': 1},
        ],
      };
}

void main() {
  testWidgets('Carteira: patrimônio, hoje, métricas, caixa, posições, posição na temporada e botões', (t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: CarteiraTela(api: _Api(), cabecalho: true))));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 2)); // os valores contam até o saldo
    expect(find.byKey(const Key('cart_titulo')), findsOneWidget);
    expect(find.text('T\$ 12.480,00', findRichText: true), findsOneWidget);
    expect(find.text('T\$ 11.240,50'), findsOneWidget);
    expect(find.text('▲ +1,2% hoje'), findsOneWidget);
    expect(find.text('+3,4%'), findsOneWidget);
    expect(find.text('+12,4%'), findsWidgets);
    expect(find.text('−4,1%'), findsOneWidget);
    expect(find.text('T\$ 3.200,00'), findsOneWidget);
    expect(find.text('T\$ 8.040,50'), findsOneWidget);
    expect(find.text('2 ativos'), findsOneWidget);
    expect(find.text('+2,4%'), findsOneWidget);
    expect(find.text('−0,8%'), findsOneWidget);
    expect(find.text('#12'), findsOneWidget); // posição do mês, não a geral (#40)
    expect(find.text('+5,6%'), findsOneWidget);
    expect(find.text('Nv 14'), findsOneWidget);
    expect(find.text('0,14 BTC'), findsOneWidget);
    for (final k in ['cart_btn_comprar', 'cart_btn_vender', 'cart_btn_extrato', 'cart_ver_ranking']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    expect(tester(t), isNull);
  });
}

Object? tester(WidgetTester t) => t.takeException();
