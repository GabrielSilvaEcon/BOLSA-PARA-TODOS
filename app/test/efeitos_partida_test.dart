import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/partida.dart' show mensagemErroMesa;
import 'package:tickerhunters/som.dart';

import 'mesa_nativa_test.dart' show fixture, montar;

void main() {
  setUpAll(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
  });

  test('erro de mercado fechado vira aviso de jogador', () {
    expect(mensagemErroMesa(Exception('só dá para operar durante o replay')), contains('Mercado fechado'));
    expect(mensagemErroMesa('partida em pausa técnica'), contains('pausa'));
    expect(mensagemErroMesa(Exception('outra coisa')), 'outra coisa');
  });

  testWidgets('saída no lucro: "+T\$" verde sobe no gráfico e some', (t) async {
    final (mesa, _) = await montar(t, fixture('mesa_posicao'));
    final a = fixture('mesa_posicao');
    final m = (a['mesa'] as Map).cast<String, dynamic>();
    a['mesa'] = {...m, 'posicao': null, 'n_encerradas': 1, 'operacoes': [{'val': 9.66, 'motivo': 'voce'}]};
    mesa.desenhar(a);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('mesa_lucro_flutua')), findsOneWidget);
    expect(find.textContaining('9,66'), findsWidgets);
    await t.pump(const Duration(milliseconds: 1800));
    await t.pump();
    expect(find.byKey(const Key('mesa_lucro_flutua')), findsNothing);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('arrastando a entrada: faixas do lado certo e do errado; soltou, manda a ordem', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_posicao'));
    final area = t.getRect(find.byKey(const ValueKey('mesa-grafico')));
    final cp = t.widget<CustomPaint>(find.byKey(const ValueKey('mesa-grafico')));
    final y = area.top + ((cp.painter as dynamic).yDe(30.28, area.size) as double);
    final g = await t.startGesture(Offset(area.center.dx - 40, y));
    await t.pump();
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(0, 20));
      await t.pump();
    }
    expect(find.byKey(const Key('mesa_zonas')), findsOneWidget);
    await g.up();
    await t.pump();
    expect(find.byKey(const Key('mesa_zonas')), findsNothing);
    expect(ev.where((e) => e['evento'] == 'acao'), isNotEmpty);
    expect(find.textContaining('enviando'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });
}
