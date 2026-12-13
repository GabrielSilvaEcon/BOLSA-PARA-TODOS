import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/gestao.dart';

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String rota) async => {
        'total': 1000,
        'por': {
          'classe': [{'nome': 'Ações', 'valor': 900, 'pct': 90.0}, {'nome': 'Caixa', 'valor': 100, 'pct': 10.0}],
          'setor': [{'nome': 'Petróleo', 'valor': 800, 'pct': 80.0}],
        },
        'concentracao': {'n': 2, 'n_efetivo': 1.4, 'top1': 80.0, 'top3': 100.0},
        'alertas': [{'texto': 'PETR4 é 80% do patrimônio', 'tipo': 'ativo'}],
      };
}

void main() {
  testWidgets('mostra distribuição, concentração e alertas', (t) async {
    await t.pumpWidget(MaterialApp(home: GestaoTela(api: _Api())));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Ações'), findsOneWidget);
    expect(find.text('PETR4 é 80% do patrimônio'), findsOneWidget);
    await t.tap(find.text('Setor'));
    await t.pump();
    expect(find.text('Petróleo'), findsOneWidget);
  });
}
