import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/ponte_trade.dart';

class _ApiFalsa extends Api {
  _ApiFalsa() : super(tokenAtual: () => null);
  double saldo = 2000;
  final posts = <String>[];
  @override
  Future<Map<String, dynamic>> get(String caminho) async => {
        'saldo_trade': saldo,
        'caixa_livre': 8000.0,
        'resgate': {'limite': 3000, 'alvo': 10000, 'usado': posts.contains('/trade/resgate'), 'valor': 8000.0, 'pode': !posts.contains('/trade/resgate')},
        'dividendos': {'valor': 0.0, 'usado': false, 'pode': false},
      };
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    posts.add(caminho);
    saldo = 10000;
    return {'transferido': 8000.0, 'saldo_trade': saldo};
  }
}

void main() {
  testWidgets('resgate traz o dinheiro e trava até a semana que vem', (t) async {
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PonteTrade(api: api))));
    await t.pumpAndSettle();
    expect(find.textContaining('Traga'), findsOneWidget);
    expect(find.textContaining('Sem dividendos'), findsOneWidget);
    await t.tap(find.textContaining('RESGATAR'));
    await t.pumpAndSettle();
    expect(api.posts, ['/trade/resgate']);
    expect(find.textContaining('no Trade!'), findsOneWidget);
    expect(find.textContaining('já usou'), findsOneWidget);
  });
}
