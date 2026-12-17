import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/replay.dart';
import 'package:tickerhunters/som.dart';

Map<String, dynamic> _tela() {
  final velas = <Map<String, dynamic>>[];
  var p = 30.0;
  for (var i = 0; i < 40; i++) {
    final o = p;
    p += sin(i * 1.7) * .12 + (i > 14 ? .06 : -.03);
    velas.add({'o': o, 'c': p, 'h': max(o, p) + .1, 'l': min(o, p) - .1});
  }
  return {
    'candles': velas,
    'revelados': 30,
    'mesa': {
      'operacoes': [
        {'direcao': 'alta', 'preco_entrada': 30.1, 'indice_entrada': 15, 'preco_saida': 31.2, 'indice_saida': 30, 'pct': 3.65},
      ],
    },
    'adversarios': [
      {'rotulo': 'Bia', 'ops': [
        {'direcao': 'baixa', 'preco_entrada': 30.0, 'indice_entrada': 12, 'preco_saida': 30.6, 'indice_saida': 22},
      ]},
    ],
  };
}


Future<void> _fontes() async {
  const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
  for (final fam in ['FlutterTest', 'Roboto']) {
    final l = FontLoader(fam);
    for (final f in ['Roboto-Regular', 'Roboto-Bold', 'Roboto-Black']) {
      l.addFont(Future.value(ByteData.sublistView(File('$dir/$f.ttf').readAsBytesSync())));
    }
    await l.load();
  }
  final b = FontLoader('Baloo2')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Baloo2-ExtraBold.ttf').readAsBytesSync())));
  await b.load();
  final m = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync())));
  await m.load();
}

void main() {
  setUpAll(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
  });
  setUp(() async {
    if (Platform.environment['FOTO'] != null) await _fontes();
  });

  test('eventos: os seus e os do adversário em ordem, com o retorno calculado quando o servidor ainda não mandou', () {
    final ev = eventosDoReplay(_tela());
    expect(ev.map((e) => e.indice), [12, 15, 22, 30]);
    expect(ev[0].texto, 'Bia vendeu a 30,00');
    expect(ev[2].pct, closeTo(-2.0, 1e-9));                                    // vendeu a 30 e saiu a 30,60: −2%
    expect(ev[3].texto, 'Você saiu a 31,20 (+3,65%)');
  });

  testWidgets('replay anda, mostra cada evento na hora, pausa, muda a velocidade e volta pela barra', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(builder: (c, w) => RepaintBoundary(key: const Key('foto'), child: w!), home: ReplayTela(tela: _tela(), titulo: 'PETR4')));
    await t.pump();
    expect(find.text('+0,00%'), findsNWidgets(2));
    await t.pump(const Duration(seconds: 2));                                   // ~ vela 17: Bia vendeu e você comprou
    expect(find.text('Você comprou a 30,10'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));                                   // ~ vela 25: Bia saiu com −2%
    expect(find.descendant(of: find.byKey(const Key('replay_adv_Bia')), matching: find.text('-2,00%')), findsOneWidget);
    await t.tap(find.byKey(const Key('replay_play')));                           // pausa
    await t.pump(const Duration(seconds: 3));
    expect(find.descendant(of: find.byKey(const Key('replay_eu')), matching: find.text('+0,00%')), findsOneWidget);
    await t.tap(find.byKey(const Key('replay_vel')));
    await t.pump();
    expect(find.text('2x'), findsOneWidget);
    await t.tap(find.byKey(const Key('replay_play')));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.descendant(of: find.byKey(const Key('replay_eu')), matching: find.text('+3,65%')), findsOneWidget);
    final dir = Platform.environment['FOTO'];
    if (dir != null) {
      await t.runAsync(() async {
        final img = await t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto'))).toImage(pixelRatio: 2);
        File('$dir/replay.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
    await t.drag(find.byKey(const Key('replay_barra')), const Offset(-400, 0));  // volta para o começo
    await t.pump();
    expect(find.descendant(of: find.byKey(const Key('replay_eu')), matching: find.text('+0,00%')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
