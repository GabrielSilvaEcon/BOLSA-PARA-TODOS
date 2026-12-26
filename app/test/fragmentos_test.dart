import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/efeitos_home.dart' show Efeitos;
import 'package:tickerhunters/revelacao.dart';
import 'package:tickerhunters/subida_liga.dart';

/// A revelação dos prêmios (cofre, liga, Passe e medalhas) e a festa de subir de liga.
void main() {
  setUp(() => Efeitos.reduzidos.value = false);
  Future<BuildContext> tela(WidgetTester t) async {
    late BuildContext c;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (ctx) {
      c = ctx;
      return const SizedBox();
    }))));
    return c;
  }

  Future<void> passa(WidgetTester t, [int ms = 3400]) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(Duration(milliseconds: ms));
    await t.pump(const Duration(milliseconds: 600));
  }

  test('lê o prêmio de cada tipo da resposta do servidor', () {
    List<TipoPremio> tipos(Map r) => Premio.da(r).map((p) => p.tipo).toList();
    expect(tipos({'valor': 10, 'tc': 10}), [TipoPremio.tc]); // já tem todas as peças de avatar
    expect(tipos({'tipo': 'cofre', 'valor': 10, 'tc': 10}), [TipoPremio.tc]); // o mesmo, no cofre da liga
    expect(tipos({'tipo': 'ts', 'valor': 300}), [TipoPremio.ts]);
    expect(tipos({'tipo': 'tc', 'valor': 50}), [TipoPremio.tc]);
    expect(tipos({'tipo': 'avatar', 'nome': 'Coroa'}), [TipoPremio.avatar]);
    expect(tipos({'tipo': 'item', 'nome': 'Fundo'}), [TipoPremio.item]);
    expect(tipos({'tipo': 'fragmentos', 'valor': 5, 'nome': 'Martelo'}), [TipoPremio.cartas]);     // servidor antigo: só nome e quantidade
    expect(tipos({'ts': 400, 'valor': 0, 'avatar': {'nome': 'Boné'}, 'fragmentos': {'id': 'martelo', 'n': 5}}), [TipoPremio.ts, TipoPremio.cartas, TipoPremio.avatar]);
    expect(tipos({'ts': 400, 'avatar': {'nome': 'Boné'}, 'fragmentos': {'id': 'martelo', 'n': 1, 'liberou': true}}).last, TipoPremio.cartas);   // carta nova fecha a festa
    expect(tipos({'pts': 20}), isEmpty);
  });

  testWidgets('cartas: mostra quantas vieram, a barra e quando dá para evoluir; nunca fala em fragmentos', (t) async {
    final c = await tela(t);
    revelarPremios(c, Premio.da({'fragmentos': {'id': 'estrela_cadente', 'nome': 'Estrela Cadente', 'n': 5, 'frag': 11, 'custo': 20, 'nivel': 2, 'dono': true}}));
    await passa(t);
    expect(find.text('+5'), findsOneWidget);
    expect(find.text('11/20 SETUPS'), findsOneWidget);
    expect(find.text('Faltam 9 para o nível 3'), findsOneWidget);
    expect(find.textContaining('ragmento'), findsNothing);
    await t.tap(find.byKey(const Key('revelacao_ok')));
    await passa(t, 100);
    expect(find.byKey(const Key('revelacao')), findsNothing);

    var mesa = 0;
    revelarPremios(c, Premio.da({'fragmentos': {'id': 'martelo', 'nome': 'Martelo', 'n': 5, 'frag': 42, 'custo': 40, 'nivel': 3, 'dono': true, 'pronta': true}}), abrirMesa: () => mesa++);
    await passa(t);
    expect(find.text('PRONTO PARA EVOLUIR!'), findsOneWidget);
    expect(find.text('Evolua em Minha Mesa para o nível 4'), findsOneWidget);
    await t.tap(find.byKey(const Key('revelacao_mesa')));
    await passa(t, 100);
    expect(mesa, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('vários prêmios: um de cada vez, o toque adianta, e no fim o resumo', (t) async {
    final c = await tela(t);
    revelarPremios(c, Premio.da({'ts': 1200, 'avatar': {'nome': 'Boné', 'raridade': 'raro'}}));
    await passa(t, 400);
    await t.tap(find.byKey(const Key('revelacao')));                         // no meio: pula para o fim da animação
    await t.pump();
    expect(find.text('+1.200 T\$'), findsOneWidget);
    expect(find.byKey(const Key('revelacao_ok')), findsNothing);
    await t.tap(find.byKey(const Key('revelacao')));
    await passa(t);
    expect(find.text('BONÉ'), findsOneWidget);
    await t.tap(find.byKey(const Key('revelacao')));
    await passa(t, 1200);
    expect(find.text('VOCÊ GANHOU'), findsOneWidget);
    expect(find.text('Boné'), findsOneWidget);
    await t.tap(find.byKey(const Key('revelacao_ok')));
    await passa(t, 100);
    expect(find.byKey(const Key('revelacao')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('efeitos desligados: o prêmio aparece pronto, sem animação', (t) async {
    Efeitos.reduzidos.value = true;
    final c = await tela(t);
    revelarPremios(c, Premio.da({'tipo': 'tc', 'valor': 50}));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('+50'), findsOneWidget);
    await t.tap(find.byKey(const Key('revelacao_ok')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('revelacao')), findsNothing);
  });

  testWidgets('subir de liga: a festa só aparece quando subiu', (t) async {
    final c = await tela(t);
    await celebrarSubida(c, {'subiu': false, 't': 390, 'dv': {'id': 'bronze', 'nome': 'Sardinha'}});
    await t.pump();
    expect(find.byKey(const Key('subida_liga')), findsNothing);
    celebrarSubida(c, {'subiu': true, 't': 1412, 'dv': {'id': 'prata', 'nome': 'Liga Atum'}});
    await passa(t, 5400);
    expect(find.byKey(const Key('subida_titulo')), findsOneWidget);
    expect(find.text('ATUM'), findsOneWidget);
    expect(find.text('1.412 TROFÉUS'), findsOneWidget);
    await t.tap(find.byKey(const Key('subida_ok')));
    await passa(t, 100);
    expect(find.byKey(const Key('subida_liga')), findsNothing);
    expect(t.takeException(), isNull);
  });
}
