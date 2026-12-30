import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/corpo_inteiro.dart';
import 'package:tickerhunters/desafio_espera.dart';

import 'cla_test.dart' show ApiFalsa;

void main() {
  Map<String, dynamic> estado = {};
  var cancelou = 0;
  ApiFalsa api({bool falha = false}) => ApiFalsa({
        'POST /social/desafiar': (_) => falha ? throw Exception('Marina já está em uma partida.') : <String, dynamic>{},
        'POST /social/desafio/cancelar': (_) {
          cancelou++;
          return <String, dynamic>{};
        },
        'GET /social/desafio': (_) => estado,
      });

  /// Abre a espera por cima de uma tela e devolve o que ela respondeu ao fechar.
  Future<List<Map?>> abre(WidgetTester t, ApiFalsa a, {Size tela = const Size(390, 844), String nome = 'Marina', String corrida = 'rapida'}) async {
    t.view.physicalSize = tela;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    cancelou = 0;
    final saida = <Map?>[];
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(
        home: Builder(
            builder: (c) => TextButton(
                onPressed: () async => saida.add(await Navigator.of(c).push<Map>(MaterialPageRoute(builder: (_) => DesafioEsperaTela(api: a, amigo: {'h': 'm', 'nome': nome}, corrida: corrida)))),
                child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    return saida;
  }

  Future<void> segundos(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    await t.pump(const Duration(milliseconds: 500));
  }

  String tempo(WidgetTester t) => t.widget<Text>(find.byKey(const Key('x1_tempo'))).data!;

  testWidgets('mostra os dois, o modo e o tempo andando, em qualquer tela', (t) async {
    for (final z in const [Size(320, 568), Size(390, 844), Size(844, 390)]) {
      estado = {'estado': 'pendente'};
      final saida = await abre(t, api(), tela: z, nome: 'Maximiliano das Neves', corrida: 'vivo');
      for (final x in ['Você', 'Maximiliano', 'Ao Vivo', 'Aguardando Maximiliano das Neves aceitar...', 'CANCELAR DESAFIO']) {
        expect(find.text(x), findsOneWidget, reason: '$x em $z');
      }
      expect(find.byType(CorpoInteiro), findsNWidgets(2), reason: 'os dois de corpo inteiro no ringue');
      await segundos(t, 5);
      expect(['2:55', '2:54'], contains(tempo(t)));
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('x1_cancelar')));
      await segundos(t, 1);
      expect(cancelou, 1);
      expect(saida.single!['estado'], 'cancelado');
    }
  });

  testWidgets('aceito devolve a sala; recusado e expirado explicam', (t) async {
    estado = {'estado': 'aceito', 'id': 's1'};
    var saida = await abre(t, api());
    await segundos(t, 3);
    expect(saida.single, {'estado': 'aceito', 'id': 's1'});
    expect(cancelou, 0);

    estado = {'estado': 'recusado'};
    saida = await abre(t, api());
    await segundos(t, 3);
    expect(saida.single!['msg'], 'Marina recusou o desafio.');

    estado = {'estado': 'expirado'};
    saida = await abre(t, api());
    await segundos(t, 3);
    expect(saida.single!['msg'], contains('não respondeu a tempo'));
  });

  testWidgets('se o desafio não pôde ser criado, mostra o motivo e volta sem cancelar nada', (t) async {
    final saida = await abre(t, api(falha: true));
    expect(find.textContaining('já está em uma partida'), findsOneWidget);
    await t.tap(find.text('VOLTAR'));
    await segundos(t, 1);
    expect(saida, [null]);
    expect(cancelou, 0);
  });
}
