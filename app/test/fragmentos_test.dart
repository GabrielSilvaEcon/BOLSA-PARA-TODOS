import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/setups.dart';

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String caminho) async => {
        'limite': 2,
        'todos_liberados': false,
        'total': 4,
        'liga': 0,
        'equipados': <String>[],
        'itens': <Map>[],
        'bloqueados': [
          {'id': 'estrela_cadente', 'nome': 'Estrela Cadente', 'raridade': 'comum', 'frag': 6, 'custo': 20, 'liga': 0, 'liga_nome': 'Bronze', 'aberto': true},
          {'id': 'turtle_trading', 'nome': 'Turtle Trading', 'raridade': 'lendaria', 'frag': 0, 'custo': 250, 'liga': 3, 'liga_nome': 'Platina', 'aberto': false},
        ],
      };
}

void main() {
  testWidgets('Meus Setups mostra a barra de fragmentos do que já cai e o cadeado da liga do que ainda não cai', (t) async {
    t.view.physicalSize = const Size(900, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: SetupsTela(api: _Api())));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('PARA LIBERAR'), findsOneWidget);
    expect(find.text('6 / 20'), findsOneWidget);
    expect(find.textContaining('Chegue à liga Platina'), findsOneWidget);
    expect(find.textContaining('Junte fragmentos'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('fragmentos do baú: +5 e a barra enche; completar mostra liberado', (t) async {
    late BuildContext c;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (ctx) {
      c = ctx;
      return const SizedBox();
    })));
    revelarFragmentos(c, {'id': 'estrela_cadente', 'nome': 'Estrela Cadente', 'n': 5, 'frag': 11, 'custo': 20, 'liberou': false});
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('+5 FRAGMENTOS!'), findsOneWidget);
    expect(find.text('11 / 20'), findsOneWidget);
    expect(find.text('Faltam 9 para liberar!'), findsOneWidget);
    await t.tap(find.text('Continuar'));
    await t.pump(const Duration(seconds: 1));
    revelarFragmentos(c, {'id': 'estrela_cadente', 'nome': 'Estrela Cadente', 'n': 5, 'frag': 1, 'custo': 20, 'liberou': true});
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('🔓 SETUP LIBERADO!'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
