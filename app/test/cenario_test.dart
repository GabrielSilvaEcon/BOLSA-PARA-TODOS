import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cenario.dart';

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String rota) async => {
        'geral': {'veredito': 'RUIM', 'confianca': 'Alta', 'texto': 'Condições desfavoráveis.'},
        'dados_ate': '2026-12-13',
        'principais': [
          {'id': 'selic_meta', 'rotulo': 'Juros (Selic)', 'valor': 13.75, 'ref': '13/12/2026', 'serie': [12.0, 13.0, 13.75], 'explica': 'x'},
          {'id': 'focus_selic', 'rotulo': 'Selic esperada', 'valor': null, 'serie': [], 'explica': 'x'},
        ],
        'fatores': [{'id': 'juro_real', 'nome': 'Juros reais', 'valor': 0.6, 'texto': ''}, {'id': 'atividade', 'nome': 'Atividade econômica', 'valor': -0.4, 'texto': ''}],
        'beneficiados': [{'nome': 'Petróleo e gás', 'motivo': 'petróleo caro'}],
        'pressionados': [{'nome': 'Tecnologia e software', 'motivo': 'juros altos'}, {'nome': 'Transporte e logística', 'motivo': ''}],
        'aviso': 'Educativo.',
      };
}

void main() {
  testWidgets('cenário mostra dados dinâmicos sem estourar o layout', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(MaterialApp(home: CenarioTela(api: _Api())));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Desfavorável'), findsOneWidget);
    expect(find.text('13,75%'), findsOneWidget);
    expect(find.text('alto'), findsOneWidget);
    expect(find.text('baixo'), findsOneWidget);
    expect(find.text('Transporte e logística'), findsOneWidget);
  });
}
