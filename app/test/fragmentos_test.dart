import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/setups.dart';

void main() {
  testWidgets('fragmentos do baú: +5 e a barra enche; completar mostra liberado', (t) async {
    late BuildContext c;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (ctx) {
      c = ctx;
      return const SizedBox();
    })));
    revelarFragmentos(c, {'id': 'estrela_cadente', 'nome': 'Estrela Cadente', 'n': 5, 'frag': 11, 'custo': 20, 'liberou': false});
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('+5 CARTAS!'), findsOneWidget);
    expect(find.text('11 / 20'), findsOneWidget);
    expect(find.text('Faltam 9 para liberar!'), findsOneWidget);
    await t.tap(find.text('Continuar'));
    await t.pump(const Duration(seconds: 1));
    revelarFragmentos(c, {'id': 'estrela_cadente', 'nome': 'Estrela Cadente', 'n': 5, 'frag': 1, 'custo': 20, 'liberou': true});
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('🔓 CARTA LIBERADA!'), findsOneWidget);
    await t.tap(find.text('Continuar'));
    await t.pump(const Duration(seconds: 1));
    revelarFragmentos(c, {'id': 'martelo', 'nome': 'Martelo', 'n': 5, 'frag': 12, 'custo': 12, 'nivel': 3, 'dono': true, 'pronta': true, 'liberou': false});
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('⭐ PRONTA PARA EVOLUIR!'), findsOneWidget);           // quem sobe o nível é o jogador
    expect(find.text('Toque em EVOLUIR em Minha Mesa: nível 4!'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
