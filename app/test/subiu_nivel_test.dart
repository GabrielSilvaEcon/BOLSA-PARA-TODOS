import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/setups.dart' show revelarFragmentos;
import 'package:tickerhunters/som.dart';
import 'package:tickerhunters/subiu_nivel.dart';

Widget _app(void Function(BuildContext) aoTocar) => MaterialApp(
      builder: (c, w) => RepaintBoundary(key: const Key('foto'), child: w!),
      home: Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => aoTocar(c), child: const Text('abrir'))))),
    );

String _selo(WidgetTester t) => (t.widget<Text>(find.descendant(of: find.byKey(const Key('subiu_selo')), matching: find.byType(Text))).data)!;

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

  testWidgets('subiu de nível: selo troca do antigo para o novo, estrelas, bônus novo e Continuar no fim', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app((c) => celebrarNivel(c, {'id': 'martelo', 'nome': 'Martelo', 'raridade': 'rara', 'tipo': 'candle'}, 3)));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(_selo(t), 'Nível 2');
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    await t.pump(const Duration(milliseconds: 700));                          // passou do momento da troca
    expect(_selo(t), 'Nível 3');
    expect(find.byIcon(Icons.star_rounded), findsWidgets);
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('SUBIU DE NÍVEL!'), findsOneWidget);
    expect(find.text('+3% nos ganhos · −3% nas perdas'), findsOneWidget);
    final dir = Platform.environment['FOTO'];
    if (dir != null) {
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump(const Duration(milliseconds: 50));
      await t.runAsync(() async {
        final img = await t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto'))).toImage(pixelRatio: 2);
        File('$dir/subiu.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
    await t.tap(find.byKey(const Key('subiu_continuar')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('subiu_selo')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('fragmentos que fazem a carta subir abrem a festa grande; os outros, o aviso pequeno', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app((c) => revelarFragmentos(c, {'id': 'martelo', 'nome': 'Martelo', 'n': 5, 'frag': 2, 'custo': 40, 'nivel': 2, 'subiu_nivel': true, 'dono': true})));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.text('SUBIU DE NÍVEL!'), findsOneWidget);
    await t.tap(find.byKey(const Key('subiu_continuar')));
    await t.pump(const Duration(milliseconds: 400));

    await t.pumpWidget(_app((c) => revelarFragmentos(c, {'id': 'martelo', 'nome': 'Martelo', 'n': 5, 'frag': 12, 'custo': 40, 'nivel': 2, 'subiu_nivel': false, 'dono': true})));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('+5 FRAGMENTOS!'), findsOneWidget);
    expect(find.text('SUBIU DE NÍVEL!'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
