import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/desenho_setup.dart';
import 'package:tickerhunters/monitor_setup.dart';

/// O monitor do setup: uma moldura por nível e, na tela, só o que o servidor mandou.
void main() {
  Future<void> mostra(WidgetTester t, Widget w) => t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: w))));

  testWidgets('cada nível tem a sua moldura; sem nível, vale a do primeiro', (t) async {
    for (final (nv, moldura) in const [(null, 1), (1, 1), (2, 2), (3, 3), (4, 4), (5, 5), (9, 5)]) {
      await mostra(t, MonitorSetup(s: {'id': 'martelo', 'nivel': nv}, larg: 200));
      expect(find.byKey(Key('moldura_nv$moldura')), findsOneWidget, reason: 'nível $nv');
    }
  });

  testWidgets('escrito: nome, lado, nível e a barra; sem dado, a parte não aparece', (t) async {
    await mostra(t, const MonitorSetup(s: {'id': 'martelo', 'nome': 'Martelo', 'direcao': 'compra', 'nivel': 3, 'frag': 12, 'custo': 40}, larg: 340, escrito: true));
    for (final x in ['MARTELO', 'COMPRA', 'NÍVEL 3', '12/40']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    await mostra(t, const MonitorSetup(s: {'id': 'martelo', 'nome': 'Martelo'}, larg: 340, escrito: true));
    expect(find.text('COMPRA'), findsNothing);
    expect(find.textContaining('NÍVEL'), findsNothing);
    expect(find.textContaining('/'), findsNothing);
  });

  testWidgets('todos os setups cabem em qualquer largura', (t) async {
    for (final id in ['martelo', 'estrela_cadente', 'engolfo_alta', 'larry_williams', 'mark_minervini', 'setup_classico', 'turtle_trading', 'ind_ifr', 'ind_mm_cruzamento', 'tres_corvos', 'novo_sem_desenho']) {
      expect(id == 'novo_sem_desenho' || DesenhoSetup.velasDe(id) != null, isTrue, reason: id);
      for (final l in [60.0, 150.0, 340.0]) {
        await mostra(t, MonitorSetup(s: {'id': id, 'nome': 'Cruzamento de Médias Móveis', 'direcao': 'ambos', 'nivel': 5, 'frag': 100, 'custo': 80}, larg: l, escrito: l > 100));
        expect(t.takeException(), isNull, reason: '$id em $l');
      }
    }
  });
}
