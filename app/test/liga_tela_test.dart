import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/ranking.dart' show DivisoesTela;

Map<String, dynamic> _t({int degrau = 3, List<int> ultimos = const [1, 1, -1, 1], int restante = 4 * 86400 + 21 * 3600}) => {
      'temporada': {'restante_s': restante},
      'divisoes': [
        for (final (n, c, p) in const [('Bronze', '#E0803A', 10), ('Prata', '#C0C7D4', 25), ('Ouro', '#F2B84B', 50), ('Platina', '#9FC3E6', 80), ('Diamante', '#3D8BFF', 120), ('Lenda', '#FFC93C', 200)])
          {'nome': n, 'cor': c, 'premio': p, 'degraus': 10},
      ],
      'jogos': {
        'trade': {
          'divisao': {'id': 'bronze', 'nome': 'Bronze', 'cor': '#E0803A', 'premio': 10, 'nivel': 0, 'degrau': degrau, 'degraus': 10},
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
  testWidgets('liga: degrau, quanto falta até o ouro, últimas partidas, caminho e botão de jogar', (t) async {
    var jogou = false;
    await _mostra(t, _t(), jogar: () => jogou = true);
    expect(find.text('Bronze'), findsWidgets);
    expect(find.textContaining('Mais 2 vitórias online'), findsOneWidget);
    expect(find.textContaining('3 vitórias, 1 derrota'), findsOneWidget);
    expect(find.text('Lenda'), findsOneWidget);
    expect(find.text('200 TC'), findsOneWidget);
    await t.tap(find.text('⚔️ Jogar online e subir'));
    expect(jogou, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('liga: sem partidas, no degrau de ouro e no último degrau', (t) async {
    await _mostra(t, _t(degrau: 5, ultimos: const []));
    expect(find.textContaining('Nenhuma ainda'), findsOneWidget);
    expect(find.textContaining('daqui não cai mais de liga'), findsOneWidget);
    expect(find.text('⚔️ Jogar online e subir'), findsNothing);
    await _mostra(t, _t(degrau: 10, restante: 3600));
    expect(find.textContaining('sobe para a Prata'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
