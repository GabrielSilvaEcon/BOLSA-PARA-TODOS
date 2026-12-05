import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/grafico_didatico.dart';

Widget _app(Map<String, dynamic> spec) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GraficoDidatico(spec: spec))));

void main() {
  testWidgets('desenha candles com linha de suporte e ponto rotulado, sempre marcado como exemplo', (t) async {
    await t.pumpWidget(_app({
      'tipo': 'velas',
      'dados': [[10, 12, 9.5, 11.5], [11.5, 12.5, 10.8, 11.0], [11.0, 13.0, 10.9, 12.8]],
      'linhas': [{'y': 10.0, 'rotulo': 'Suporte', 'cor': 'suporte'}],
      'pontos': [{'i': 1, 'y': 12.5, 'rotulo': 'Topo', 'lado': 'acima'}],
      'legenda': 'Exemplo de legenda.',
    }));
    expect(find.text('Exemplo de legenda.'), findsOneWidget);
    expect(find.textContaining('NÃO É PREÇO REAL'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('desenha um gráfico de linha e um candle sozinho sem erro', (t) async {
    await t.pumpWidget(_app({'tipo': 'linha', 'dados': [10, 11.5, 11, 12.4], 'legenda': 'linha'}));
    expect(t.takeException(), isNull);
    await t.pumpWidget(_app({
      'tipo': 'velas',
      'dados': [[10, 13, 9, 12]],
      'pontos': [{'i': 0, 'y': 10, 'rotulo': 'Abertura', 'lado': 'esq'}, {'i': 0, 'y': 12, 'rotulo': 'Fechamento', 'lado': 'dir'}],
      'legenda': 'um candle',
    }));
    expect(t.takeException(), isNull);
  });

  testWidgets('sem dados não desenha nada e não quebra', (t) async {
    await t.pumpWidget(_app({'tipo': 'velas', 'dados': [], 'legenda': ''}));
    expect(t.takeException(), isNull);
  });
}
