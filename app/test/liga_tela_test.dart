import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/ranking.dart' show DivisoesTela;

Map<String, dynamic> _t({int trofeus = 160, List<int> ultimos = const [30, 32, -20, 28], int restante = 4 * 86400 + 21 * 3600, bool lenda = false}) => {
      'temporada': {'restante_s': restante},
      'divisoes': [
        for (final (n, c, p, m) in const [('Bronze', '#E0803A', 10, 0), ('Prata', '#C0C7D4', 25, 400), ('Ouro', '#F2B84B', 50, 1000), ('Platina', '#9FC3E6', 80, 1800), ('Diamante', '#3D8BFF', 120, 2800), ('Lenda', '#FFC93C', 200, 4000)])
          {'nome': n, 'cor': c, 'premio': p, 'min': m},
      ],
      'jogos': {
        'trade': {
          't': trofeus,
          'divisao': lenda
              ? {'id': 'lenda', 'nome': 'Lenda', 'cor': '#FFC93C', 'premio': 200, 'nivel': 5, 'min': 4000, 'pct': 0.3, 'falta': 0, 'prox': null}
              : {'id': 'bronze', 'nome': 'Bronze', 'cor': '#E0803A', 'premio': 10, 'nivel': 0, 'min': 0, 'pct': trofeus / 400, 'falta': 400 - trofeus, 'prox': {'id': 'prata', 'nome': 'Prata', 'min': 400}},
          'ultimos': ultimos,
        },
      },
    };

Future<void> _mostra(WidgetTester t, Map<String, dynamic> dados, {VoidCallback? jogar}) async {
  t.view.physicalSize = const Size(390 * 2, 844 * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: DivisoesTela(t: dados, jogo: 'trade', aoJogar: jogar)));
  await t.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('liga: troféus, quanto falta, últimas partidas com o saldo, caminho e botão de jogar', (t) async {
    var jogou = false;
    await _mostra(t, _t(), jogar: () => jogou = true);
    expect(find.text('Bronze'), findsWidgets);
    expect(find.text('🏆 160'), findsOneWidget);
    expect(find.text('Faltam 240 🏆 para Prata'), findsOneWidget);
    expect(find.textContaining('umas 8 vitórias'), findsOneWidget);
    expect(find.textContaining('3 vitórias, 1 derrota · saldo +70 🏆'), findsOneWidget);
    expect(find.text('+32'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('trilha_voce')), 200);
    expect(find.text('VOCÊ · 160 🏆'), findsOneWidget);                         // o degrau atual (Bronze) marca você e a barra até a Prata
    expect(find.text('Lenda'), findsOneWidget);
    expect(find.text('200 TC'), findsOneWidget);
    expect(t.getTopLeft(find.byKey(const Key('trilha_5'))).dy < t.getTopLeft(find.byKey(const Key('trilha_0'))).dy, isTrue);   // em pé: a Lenda no alto
    await t.scrollUntilVisible(find.text('⚔️ Jogar online e subir'), 200);
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('⚔️ Jogar online e subir'));
    expect(jogou, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('liga: sem partidas, a 1 vitória da próxima e na Lenda', (t) async {
    await _mostra(t, _t(ultimos: const []));
    expect(find.textContaining('Nenhuma ainda'), findsOneWidget);
    expect(find.text('⚔️ Jogar online e subir'), findsNothing);
    await _mostra(t, _t(trofeus: 380, restante: 3600));
    expect(find.textContaining('sobe para a Prata'), findsOneWidget);
    await _mostra(t, _t(trofeus: 4350, lenda: true));
    expect(find.text('🏆 4.350'), findsOneWidget);
    expect(find.text('Lenda: sem teto!'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
