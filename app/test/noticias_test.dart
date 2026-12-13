import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/noticias.dart';

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final pedidos = <String>[];
  @override
  Future<Map<String, dynamic>> get(String rota) async {
    pedidos.add(rota);
    return {
      'temas': [{'id': 'juros', 'rotulo': 'Juros'}, {'id': 'cripto', 'rotulo': 'Cripto'}],
      'itens': [
        {'titulo': rota.contains('cripto') ? 'Bitcoin sobe' : 'Copom mantém Selic', 'fonte': 'G1', 'url': 'https://g1.globo.com/x', 'sentimento': 'positivo', 'publicada_em': DateTime.now().toIso8601String(), 'n_fontes': 2, 'ativos': ['PETR4']},
      ],
    };
  }
}

void main() {
  testWidgets('lista as notícias e filtra por tema', (t) async {
    final api = _Api();
    await t.pumpWidget(MaterialApp(home: NoticiasTela(api: api)));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Copom mantém Selic'), findsOneWidget);
    expect(find.text('Positiva'), findsOneWidget);
    await t.tap(find.text('Cripto'));
    await t.pump(const Duration(milliseconds: 100));
    expect(api.pedidos.last, '/noticias?tema=cripto');
    expect(find.text('Bitcoin sobe'), findsOneWidget);
  });
}
