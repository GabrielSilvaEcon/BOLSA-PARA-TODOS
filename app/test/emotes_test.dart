import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/emotes.dart';

class F extends Api {
  F() : super(tokenAtual: () => null);
  final enviados = <Map>[];
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    enviados.add({'c': c, ...?corpo});
    return {'ok': true};
  }
}

/// Como na partida: os balões por cima e, embaixo, o espaço da boleta (168 de altura) onde a lista abre.
Widget _tela(GlobalKey<EmotesPartidaState> k, Api api, ValueNotifier<Widget?> lugar) => Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(key: const Key('boleta'), height: 168, width: double.infinity, child: ValueListenableBuilder<Widget?>(valueListenable: lugar, builder: (_, p, __) => p ?? const SizedBox())),
        ),
        Positioned.fill(child: EmotesPartida(key: k, api: api, base: '/trade/salas/x', lugar: lugar)),
      ]),
    );

void main() {
  test('todo emote do app tem a figurinha e é aceito pelo servidor', () {
    final servidor = File('../trader_online_dados.py').readAsStringSync(), lista = servidor.substring(servidor.indexOf('EMOTES = ('), servidor.indexOf('EMOTE_INTERVALO_S'));
    for (final e in [...emotesPartida.keys, ...frasesPartida.keys]) {
      expect(lista, contains('"$e"'));
      if (emotesPartida.containsKey(e)) expect(File('assets/emotes/$e.webp').existsSync(), isTrue, reason: e);
    }
    expect(emotesPartida.length, 36);
  });

  testWidgets('emote do adversário aparece; os antigos (de antes de entrar) não; o meu é enviado', (t) async {
    final api = F();
    final k = GlobalKey<EmotesPartidaState>(), lugar = ValueNotifier<Widget?>(null);
    await t.pumpWidget(MaterialApp(home: _tela(k, api, lugar)));
    k.currentState!.receber([{'seq': 1, 'e': 'gg', 'voce': false}]); // já existia ao entrar
    await t.pump();
    expect(find.bySemanticsLabel('GG'), findsNothing);
    k.currentState!.receber([{'seq': 1, 'e': 'gg', 'voce': false}, {'seq': 2, 'e': 'kkkkk', 'voce': false}]);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('Kkkkk'), findsOneWidget);
    k.currentState!.alternar(); // o botão fica na boleta
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(t.getRect(find.byKey(const Key('emotes_painel'))), t.getRect(find.byKey(const Key('boleta')))); // ocupa o mesmo espaço da boleta
    await t.scrollUntilVisible(find.byKey(const Key('emote_no_bolso')), 60, scrollable: find.descendant(of: find.byKey(const Key('emotes_painel')), matching: find.byType(Scrollable)).first);
    await t.pump();
    await t.tap(find.bySemanticsLabel('Lucro no bolso'));
    await t.pump(const Duration(milliseconds: 600));
    expect(api.enviados.single, {'c': '/trade/salas/x/emote', 'emote': 'no_bolso'});
    expect(find.bySemanticsLabel('Lucro no bolso'), findsNWidgets(1)); // a lista fechou; sobrou o meu balão
    await t.pump(const Duration(seconds: 4));
    expect(find.bySemanticsLabel('Kkkkk'), findsNothing);
  });

  testWidgets('frase rápida: vai como emote e aparece em balão de texto', (t) async {
    final api = F();
    final k = GlobalKey<EmotesPartidaState>(), lugar = ValueNotifier<Widget?>(null);
    await t.pumpWidget(MaterialApp(home: _tela(k, api, lugar)));
    k.currentState!.receber(const []);
    k.currentState!.alternar();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('emotes_aba_frases')));
    await t.pump();
    expect(find.text('Boa sorte!'), findsOneWidget);
    await t.tap(find.byKey(const Key('frase_f_trade')));
    await t.pump(const Duration(milliseconds: 600));
    expect(api.enviados.single, {'c': '/trade/salas/x/emote', 'emote': 'f_trade'});
    expect(find.byKey(const Key('balao_frase')), findsOneWidget);
    k.currentState!.receber([{'seq': 1, 'e': 'f_stop', 'voce': false}]);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Stop!'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('o balão sai do avatar de quem mandou: o meu à esquerda, o do adversário à direita; o X devolve a boleta', (t) async {
    final api = F();
    final k = GlobalKey<EmotesPartidaState>(), lugar = ValueNotifier<Widget?>(null);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: _tela(k, api, lugar)));
    k.currentState!.receber(const []);
    k.currentState!.alternar();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    final linha = [for (final e in emotesPartida.keys.take(6)) t.getRect(find.byKey(Key('emote_$e')))];
    expect(linha.where((r) => r.top == linha.first.top), hasLength(5)); // cinco por linha
    await t.tap(find.byKey(const Key('emote_cai_sobe')));
    k.currentState!.receber([{'seq': 1, 'e': 'kkkkk', 'voce': false}]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    final meu = t.getRect(find.bySemanticsLabel('Tudo que cai sobe')), dele = t.getRect(find.bySemanticsLabel('Kkkkk'));
    expect(meu.right, lessThan(195));
    expect(dele.left, greaterThan(195));
    expect(meu.top, inInclusiveRange(60, 110)); // logo abaixo do avatar, no topo
    expect(meu.top, dele.top);
    k.currentState!.alternar();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('emotes_fechar')));
    await t.pump();
    expect(find.byKey(const Key('emotes_painel')), findsNothing);
    await t.pump(const Duration(seconds: 4));
  });
}
