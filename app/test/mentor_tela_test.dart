import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/mentor_tela.dart';

void main() {
  final dados = {
    'nivel': 'iniciante',
    'diagnostico': 'Prejuízo com falhas de execução.',
    'notas': [
      {'id': 'tendencia', 'nome': 'Leitura de tendência', 'valor': 15, 'motivo': '0 de 1 operação a favor da tendência.'},
      {'id': 'momento', 'nome': 'Momento da entrada', 'valor': null, 'motivo': 'Poucas velas.'},
    ],
    'atencao': {'id': 'contra_tendencia', 'titulo': 'Operação contra a tendência', 'o_que': 'PROVA-X', 'porque': 'POR-QUE', 'como': 'COMO-Y'},
    'leitura': [
      {'op': 1, 'suficiente': true, 'texto': 'Operação 1: gráfico de alta.', 'mini': {'velas': [[1, 2, 0.5, 1.5], [1.5, 2.5, 1, 2]], 'entrada': 2.0, 'direcao': 'baixa', 'media': 1.6}},
    ],
    'bem': [], 'diferente': [], 'licao': 'LIÇÃO', 'desafio': 'DESAFIO',
    'escola': {'modulo': 'grafico', 'passo': 'g_media'},
  };

  testWidgets('mentor: resumo curto, aula completa no botão e atalho para a Escola', (t) async {
    t.view.physicalSize = const Size(900, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Map? aberto;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: MentorPartida(dados: dados, aoTreinar: (e) => aberto = e)))));
    await t.pumpAndSettle();
    expect(find.text('SUAS NOTAS'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('COMO-Y'), findsOneWidget);
    expect(find.text('PROVA-X'), findsNothing);
    expect(find.byType(MiniGraficoEntrada), findsNothing);
    await t.tap(find.text('Treinar isso na Escola'));
    expect(aberto, {'modulo': 'grafico', 'passo': 'g_media'});
    await t.tap(find.text('Ver aula completa'));
    await t.pumpAndSettle();
    expect(find.text('PROVA-X'), findsOneWidget);
    expect(find.byType(MiniGraficoEntrada), findsOneWidget);
    expect(find.text('QUANDO VOCÊ ENTROU'), findsOneWidget);
  });
}
