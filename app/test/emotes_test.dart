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

void main() {
  testWidgets('emote do adversário aparece; os antigos (de antes de entrar) não; o meu é enviado', (t) async {
    final api = F();
    final k = GlobalKey<EmotesPartidaState>();
    await t.pumpWidget(MaterialApp(home: Scaffold(backgroundColor: Colors.black, body: EmotesPartida(key: k, api: api, base: '/trade/salas/x'))));
    k.currentState!.receber([{'seq': 1, 'e': 'gg', 'voce': false}]); // já existia ao entrar
    await t.pump();
    expect(find.bySemanticsLabel('GG'), findsNothing);
    k.currentState!.receber([{'seq': 1, 'e': 'gg', 'voce': false}, {'seq': 2, 'e': 'kkk', 'voce': false}]);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('KKK'), findsOneWidget);
    k.currentState!.alternar(); // o botão fica na barra da mesa
    await t.pump();
    await t.pump();
    await t.tap(find.bySemanticsLabel('Lucro!'));
    await t.pump(const Duration(milliseconds: 600));
    expect(api.enviados.single, {'c': '/trade/salas/x/emote', 'emote': 'lucro'});
    expect(find.bySemanticsLabel('Lucro!'), findsNWidgets(1)); // a lista fechou; sobrou o meu balão
    await t.pump(const Duration(seconds: 4));
    expect(find.bySemanticsLabel('KKK'), findsNothing);
  });
}
