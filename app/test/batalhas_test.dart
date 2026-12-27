import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/batalhas.dart';
import 'package:tickerhunters/relatorio_trader.dart';
import 'package:tickerhunters/replay.dart';
import 'package:tickerhunters/replay_video.dart';

import 'cla_test.dart' show ApiFalsa;
import 'replay_test.dart' as rt;

Map<String, dynamic> _dados() {
  final agora = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  Map lado(num p, String s) => {'placar': p, 'setups': [{'id': s, 'nivel': 2, 'nome': s}]};
  return {
    'avatar_img': '',
    'resumo': {'vitoria': 2, 'empate': 0, 'derrota': 1},
    'itens': [
      {'id': 'a', 'ts': agora - 1500, 'resultado': 'vitoria', 'ativo': 'PETR4', 'trofeus': 30, 'eu': lado(24.1, 'martelo'), 'adv': {...lado(-15.6, 'engolfo_alta'), 'nome': 'aline_bull'}},
      {'id': 'b', 'ts': agora - 9000, 'resultado': 'derrota', 'ativo': 'VALE3', 'trofeus': -18, 'eu': lado(-8.2, 'martelo'), 'adv': {...lado(31.5, 'ind_macd'), 'nome': 'lu.invest'}},
      {'id': 'c', 'em': '2026-12-20 10:00', 'resultado': 'vitoria', 'ativo': ''}, // partida de antes do histórico novo
    ],
  };
}

Future<void> _abre(WidgetTester t, Widget w, [Size z = const Size(390, 1400)]) async {
  t.view.physicalSize = z;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: w));
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'recorde_lucro_partida': 1240.0, 'recorde_seq_mesa': 6.0, 'recorde_seq_aprender': 14.0}));

  testWidgets('histórico: quanto ganhou e perdeu, cada duelo e o replay', (t) async {
    final api = ApiFalsa({'POST /trade/batalhas/a/cla': (_) => {'ok': true}, 'GET /trade/batalhas': (_) => _dados(), 'GET /trade/batalhas/a': (_) => {'tela': rt.tela()}, 'GET /trade/batalhas/b': (_) => throw ApiErro('O replay desta batalha não está mais disponível.')});
    await _abre(t, BatalhasTela(api: api));
    expect(t.widget<Text>(find.byKey(const Key('bat_vitoria'))).data, '2');
    expect(t.widget<Text>(find.byKey(const Key('bat_derrota'))).data, '1');
    for (final x in ['aline_bull', 'lu.invest']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.byKey(const Key('bat_c')), findsOneWidget);
    await t.tap(find.byKey(const Key('bat_replay_b')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('O replay desta batalha não está mais disponível.'), findsOneWidget);
    await t.tap(find.byKey(const Key('bat_replay_a')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(ReplayTela), findsOneWidget);
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('bat_video_a')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(VideoReplayTela), findsOneWidget);
    expect(find.text('OUTROS APPS'), findsOneWidget);
    await t.pump(const Duration(seconds: 4)); // o aviso da outra batalha sai da frente dos botões
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('video_cla'))); // manda no chat do clã, uma vez só
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Replay enviado no chat do clã!'), findsOneWidget);
    await t.tap(find.byKey(const Key('video_cla')));
    await t.pump();
    expect(api.chamadas.where((c) => c.contains('/trade/batalhas/a/cla')), hasLength(1));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('sem batalhas ainda e em qualquer tamanho de tela: sem erro', (t) async {
    for (final z in const [Size(320, 568), Size(844, 390), Size(900, 1200)]) {
      for (final d in [_dados(), <String, dynamic>{'itens': [], 'resumo': {}}]) {
        await _abre(t, BatalhasTela(key: UniqueKey(), api: ApiFalsa({'GET /trade/batalhas': (_) => d})), z);
        expect(t.takeException(), isNull, reason: '$z');
      }
    }
  });

  testWidgets('o Relatório do Trader leva ao histórico e guarda os recordes', (t) async {
    const p = {'total': 0, 'partidas': 0, 'barras': [], 'operacoes': 0};
    await _abre(t, RelatorioTraderTela(api: ApiFalsa({'GET /trade/relatorio': (_) => <String, dynamic>{'hoje': p, 'semana': p, 'temporada': p}, 'GET /trade/batalhas': (_) => _dados()})));
    for (final x in ['MEUS RECORDES', 'T\$ 1.240', '6 seguidas', '14 seguidas']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    await t.tap(find.byKey(const Key('rel_batalhas')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(BatalhasTela), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
