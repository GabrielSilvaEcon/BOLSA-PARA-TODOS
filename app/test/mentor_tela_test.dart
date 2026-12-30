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
    for (final x in ['Prejuízo com falhas de execução.', 'Leitura', '15', 'Entrada', '—', 'Risco', '72', 'Operação contra a tendência', 'COMO-Y', 'LIÇÃO', 'DESAFIO']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.byKey(const Key('mentor_aula')), findsNothing); // sem conexão com o servidor: sem os botões
  });

  testWidgets('AULA COMPLETA abre o Aprender em Análise técnica e TREINAR ISSO abre o Treino Gráfico', (t) async {
    final api = ApiFalsa({});
    await abre(t, dados, api: api);
    await t.ensureVisible(find.byKey(const Key('mentor_aula')));
    await t.tap(find.byKey(const Key('mentor_aula')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(t.widget<AreaTela>(find.byType(AreaTela)).area, 'tecnica');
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

  Map op(int n, {num? nota = 85, String qualidade = 'boa'}) => {
        'n': n, 'qualidade': qualidade, 'veredito': 'VEREDITO $n', 'depois': 'DEPOIS $n', 'cenario': ['Tendência de alta', 'RSI 75'],
        'med': {'direcao': 'alta', 'pct': 1.5, 'entrada': 34.0, 'saida': 35.35, 'stop_ini': 32.8, 'alvo_ini': 36.4, 'rr_plano': 2.0, 'r_real': -1.1, 'risco': .024, 'favor_pct': 4.26, 'contra_pct': .29, 'queda': 26.0, 'duracao_s': 80.0, 'motivo': 'manual'},
        'mini': {'velas': [[1, 2, .5, 1.5], [1.5, 3, 1, 2]], 'entrada': 2, 'stop': 1, 'alvo': 300, 'media': null},
        'dims': [
          {'id': 'leitura', 'nome': 'Leitura de mercado', 'nota': null, 'fatos': [{'id': 'info', 's': 'i', 'texto': 'SEM BASE $n', 'vela': null}]},
          {'id': 'entrada', 'nome': 'Qualidade da entrada', 'nota': nota, 'fatos': [{'id': 'x', 's': '+', 'texto': 'FATO $n', 'vela': 7}]},
        ],
      };
  Map novo(List<Map> ops) => {
        ...dados, 'ops': ops, 'acerto': {'id': 'a', 'op': 1, 'titulo': 'ACERTO-T', 'texto': 'ACERTO-X'}, 'erro': {'id': 'b', 'op': 2},
        'atencao': {'id': 'b', 'titulo': 'ERRO-T', 'o_que': 'PROVA', 'porque': 'PORQUE', 'como': 'COMO-Y'},
        'evolucao': {'dim': 'risco', 'titulo': 'Gestão de risco', 'nota': 40, 'texto': 'TREINE-X'},
        'padroes': {'faltam': 0, 'habitos': [{'texto': 'HABITO'}], 'evolucao': [], 'perfil': null, 'foco': {'texto': 'DESAFIO'}, 'numeros': {'notas': []}},
      };

  testWidgets('análise nova: acerto, erro com a prova, evolução, recomendação, histórico e cada operação com os fatos', (t) async {
    await abre(t, novo([op(1), op(2, nota: 20, qualidade: 'ruim')]), z: const Size(390, 4000));
    for (final x in ['PRINCIPAL ACERTO', 'ACERTO-T', 'ACERTO-X', 'PRINCIPAL ERRO', 'ERRO-T', 'PROVA', 'PORQUE', 'COMO-Y', 'PONTO DE EVOLUÇÃO', 'TREINE-X', 'RECOMENDAÇÃO', 'SEU HISTÓRICO', 'HABITO', 'VEREDITO 1', 'BOA DECISÃO', 'DECISÃO RUIM']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.text('DESAFIO'), findsOneWidget); // o foco igual à recomendação não se repete no histórico
    expect(find.text('FATO 1'), findsNothing); // duas operações: fechadas
    await t.tap(find.byKey(const Key('mentor_op_1')));
    await t.pumpAndSettle();
    for (final x in ['FATO 1', 'Confira no candle 7', 'SEM BASE 1', 'DEPOIS 1', '34,00', '32,80 / 36,40', '−1,1', '2,4%', '+4,26%', '−0,29%', '1 min 20 s', 'Você encerrou', 'Tendência de alta · RSI 75']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.text('FATO 2'), findsNothing);
    await t.tap(find.byKey(const Key('mentor_op_1')));
    await t.pumpAndSettle();
    expect(find.text('FATO 1'), findsNothing);
  });

  testWidgets('uma operação só já vem aberta, e com poucas partidas o Mentor diz quantas faltam', (t) async {
    for (final z in const [Size(320, 568), Size(844, 390)]) {
      await abre(t, {...novo([op(1)]), 'padroes': {'faltam': 3}}, z: z);
      expect(find.text('FATO 1'), findsOneWidget);
      expect(find.text('Faltam 3 partidas analisadas para o Mentor apontar os seus hábitos.'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });
}
