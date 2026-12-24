import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/aprender.dart';
import 'package:tickerhunters/mentor_tela.dart';
import 'package:tickerhunters/treino_grafico.dart';

import 'cla_test.dart' show ApiFalsa;

void main() {
  final dados = {
    'diagnostico': 'Prejuízo com falhas de execução.',
    'notas': [
      {'id': 'tendencia', 'nome': 'Leitura de tendência', 'valor': 15, 'motivo': 'x'},
      {'id': 'momento', 'nome': 'Momento da entrada', 'valor': null, 'motivo': 'Poucas velas.'},
      {'id': 'risco', 'nome': 'Gestão de risco', 'valor': 72, 'motivo': 'x'},
    ],
    'atencao': {'id': 'contra_tendencia', 'titulo': 'Operação contra a tendência', 'como': 'COMO-Y'},
    'licao': 'LIÇÃO', 'desafio': 'DESAFIO',
  };

  Future<void> abre(WidgetTester t, Map d, {ApiFalsa? api, Size z = const Size(390, 844)}) async {
    t.view.physicalSize = z;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: MentorTela(dados: d, api: api)));
    await t.pump(const Duration(seconds: 2)); // os anéis e as notas contam até o valor
  }

  testWidgets('mostra a frase, as notas (com traço onde não há nota), o ponto de atenção, a lição e o desafio', (t) async {
    await abre(t, dados);
    for (final x in ['Prejuízo com falhas de execução.', 'Tendência', '15', 'Entrada', '—', 'Risco', '72', 'Operação contra a tendência', 'COMO-Y', 'LIÇÃO', 'DESAFIO']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.byKey(const Key('mentor_aula')), findsNothing); // sem conexão com o servidor: sem os botões
  });

  testWidgets('AULA COMPLETA abre o Aprender em Trading e TREINAR ISSO abre o Treino Gráfico', (t) async {
    final api = ApiFalsa({});
    await abre(t, dados, api: api);
    await t.ensureVisible(find.byKey(const Key('mentor_aula')));
    await t.tap(find.byKey(const Key('mentor_aula')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(t.widget<AreaTela>(find.byType(AreaTela)).area, 'trading');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('mentor_treinar')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(TreinoGraficoTela), findsOneWidget);
  });

  testWidgets('partida sem operação: sem notas nem ponto de atenção, e sem estouro em tela pequena ou deitada', (t) async {
    for (final z in const [Size(320, 568), Size(844, 390), Size(390, 844)]) {
      await abre(t, {'diagnostico': 'Você lucrou, mas a execução teve falhas. Ganhar desta vez não quer dizer que a decisão foi boa: o mesmo comportamento pode custar caro na próxima.', 'notas': [], 'atencao': null, 'licao': 'L', 'desafio': 'D'}, z: z);
      expect(find.text('SUAS NOTAS'), findsNothing);
      expect(t.takeException(), isNull);
    }
  });
}
