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

  testWidgets('marcando o stop: faixas do lado certo e do errado; botões não escurecem com a ordem indo', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_posicao'));
    await t.tap(find.text('🛑 Stop'));
    await t.pump();
    expect(find.byKey(const Key('mesa_zonas')), findsOneWidget);
    final area = t.getRect(find.byKey(const ValueKey('mesa-grafico')));
    await t.tapAt(Offset(area.center.dx - 60, area.top + area.height * 0.8));
    await t.pump();
    expect(find.byKey(const Key('mesa_zonas')), findsNothing);
    expect(ev.where((e) => e['evento'] == 'acao'), isNotEmpty);
    // a ordem ainda não voltou do servidor: o botão Zerar continua aceso (com onPressed)
    final zerar = t.widget<OutlinedButton>(find.ancestor(of: find.text('🏁 Zerar'), matching: find.byType(OutlinedButton)));
    expect(zerar.onPressed, isNotNull);
    expect(find.textContaining('Ordem enviada'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });
}
