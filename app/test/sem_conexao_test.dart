import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/sem_conexao.dart';

String _conta(WidgetTester t) => t.widget<Text>(find.byKey(const Key('sem_conexao_conta'))).data!;

Future<void> _passa(WidgetTester t, int s) async {
  for (var i = 0; i < s * 2; i++) {
    await t.pump(const Duration(milliseconds: 500));
  }
}

void main() {
  testWidgets('tenta sozinha em 8 s, depois em 15 s, e pelo botão na hora', (t) async {
    var n = 0;
    await t.pumpWidget(MaterialApp(home: SemConexao(aoTentar: () async => n++)));
    await t.pump(const Duration(milliseconds: 100));
    expect(_conta(t), 'Tentando sozinho em 8 s');
    expect(find.bySemanticsLabel('Sem conexão'), findsOneWidget);
    await _passa(t, 7);
    expect(n, 0);
    await _passa(t, 2);
    expect(n, 1);
    expect(_conta(t), anyOf('Tentando sozinho em 15 s', 'Tentando sozinho em 14 s'));
    await t.tap(find.byKey(const Key('sem_conexao_tentar')));
    await t.pump();
    expect(n, 2);
    expect(find.textContaining('O servidor pode estar acordando'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('escondida em outra aba, não fica chamando o servidor', (t) async {
    var n = 0;
    Widget tela(bool visivel) => MaterialApp(home: TickerMode(enabled: visivel, child: SemConexao(aoTentar: () async => n++)));
    await t.pumpWidget(tela(false));
    await _passa(t, 40);
    expect(n, 0);
    await t.pumpWidget(tela(true));
    await _passa(t, 3);
    expect(n, 0); // voltar para a aba não desconta o tempo escondido
    await _passa(t, 7);
    expect(n, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('quando o servidor respondeu e recusou, mostra o motivo no lugar da queda', (t) async {
    expect(motivoDoServidor(ApiErro('Entre de novo.')), 'Entre de novo.');
    expect(motivoDoServidor(ApiErro('Erro 503', queda: true)), isNull);
    expect(motivoDoServidor(const SocketException('sem rede')), isNull);
    await t.pumpWidget(MaterialApp(home: SemConexao(aoTentar: () async {}, motivo: 'Entre de novo.')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Entre de novo.'), findsOneWidget);
    expect(find.bySemanticsLabel('Algo deu errado'), findsOneWidget);
    expect(find.bySemanticsLabel('Sem conexão'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cabe em qualquer espaço: tela cheia, dentro das abas e no tablet', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    for (final z in const [Size(320, 400), Size(320, 568), Size(390, 640), Size(390, 845), Size(800, 1280)]) {
      t.view.physicalSize = z;
      await t.pumpWidget(MaterialApp(home: SemConexao(key: UniqueKey(), aoTentar: () async {}, aoSair: () {})));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull, reason: '$z');
      expect(find.bySemanticsLabel('Sem conexão'), findsOneWidget, reason: '$z');
    }
    await t.pumpWidget(const SizedBox());
  });

  // RES_FOTO=pasta: fotos para comparar com a arte
  final dir = Platform.environment['RES_FOTO'];
  if (dir != null) {
    setUpAll(() async {
      final l = FontLoader('Barlow');
      for (final a in (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets().where((a) => a.toLowerCase().contains('barlow'))) {
        l.addFont(rootBundle.load(a));
      }
      await l.load();
    });
    for (final (n, z, sair) in const [('n', Size(390, 845), false), ('aba', Size(390, 650), true), ('320', Size(320, 440), true), ('800', Size(800, 1100), true)]) {
      testWidgets('foto $n', (t) async {
        t.view.physicalSize = z * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final k = GlobalKey();
        await t.runAsync(() async {
          await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: SemConexao(aoTentar: () async {}, aoSair: sair ? () {} : null))));
          for (var i = 0; i < 9; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 60));
            await t.pump(const Duration(milliseconds: 45));
          }
          final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 2.0);
          File('$dir/sc_$n.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
        });
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
