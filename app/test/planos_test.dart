import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/planos.dart';

class _Api extends Api {
  _Api({this.pagamento = false}) : super(tokenAtual: () => null);
  final bool pagamento;
  @override
  Future<Map<String, dynamic>> get(String rota) async => {
        'meu': 'gratuito',
        'pagamento': pagamento,
        'dias': null,
        'planos': [
          for (final (id, r, v) in [('gratuito', 'Gratuito', 0), ('plus', 'Investidor Plus', 3), ('premium', 'Investidor Premium', 10)])
            {'id': id, 'rotulo': r, 'preco': id == 'plus' ? 9.9 : null, 'periodos': {'mensal': 9.9, 'anual': 99.0}, 'recursos': [{'rotulo': 'Ligas privadas que pode criar', 'valor': v}]},
        ],
      };
}

void main() {
  testWidgets('mostra os planos e o atual', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: PlanosTela(api: _Api())));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Seu plano'), findsOneWidget);
    expect(find.text('Investidor Premium'), findsOneWidget);
    expect(find.textContaining('9,90', findRichText: true), findsOneWidget);
    expect(find.text('Assinatura em breve'), findsNWidgets(2));
  });

  testWidgets('versão da Play não mostra compra por fora da loja', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: PlanosTela(api: _Api(pagamento: true))));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Mensal'), versaoPlay ? findsNothing : findsWidgets);
    expect(find.text('Assinatura em breve'), versaoPlay ? findsNWidgets(2) : findsNothing);
  });
}
