import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/cla/guerra_pregao.dart';
import 'package:tickerhunters/som.dart';

Future<void> _fontes() async {
  const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
  for (final fam in ['FlutterTest', 'Roboto']) {
    final l = FontLoader(fam);
    for (final f in ['Roboto-Regular', 'Roboto-Bold', 'Roboto-Black']) {
      l.addFont(Future.value(ByteData.sublistView(File('$dir/$f.ttf').readAsBytesSync())));
    }
    await l.load();
  }
  final n = FontLoader('Nunito');
  for (final f in ['Nunito-SemiBold', 'Nunito-Black']) {
    n.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
  }
  await n.load();
  await (FontLoader('Baloo2')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Baloo2-ExtraBold.ttf').readAsBytesSync())))).load();
  await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync())))).load();
}

Future<void> _foto(WidgetTester t, String nome) async {
  final dir = Platform.environment['GUERRA_FOTO'];
  if (dir == null) return;
  await t.runAsync(() async {
    final img = await t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto'))).toImage();
    final b = await img.toByteData(format: ImageByteFormat.png);
    File('$dir/$nome.png').writeAsBytesSync(b!.buffer.asUint8List());
  });
}

const _serie = {
  'c1': [['2026-12-19T12:00:00Z', 40], ['2026-12-19T15:00:00Z', 95.5], ['2026-12-19T19:00:00Z', 180], ['2026-12-20T10:00:00Z', 260]],
  'c2': [['2026-12-19T13:00:00Z', 70], ['2026-12-19T17:00:00Z', 60], ['2026-12-20T09:00:00Z', 150]],
};

void main() {
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
  });

  testWidgets('sino do pregão: aparece uma vez por dia de guerra, com o letreiro dos clãs', (t) async {
    if (Platform.environment['GUERRA_FOTO'] != null) await t.runAsync(_fontes);
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
        builder: (_, filho) => RepaintBoundary(key: const Key('foto'), child: filho),
        home: Scaffold(backgroundColor: const Color(0xFF071433), body: Builder(builder: (c2) {
          ctx = c2;
          return const SizedBox.expand();
        }))));
    sinoSeNovo(ctx, guerraId: 'g1', dia: 'sabado', meu: 'LBM', adv: 'HOL', placarMeu: 120, placarAdv: 80);
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
    expect(find.byKey(const Key('sino_pregao')), findsOneWidget);
    expect(find.text('PREGÃO DA GUERRA\nABERTO!'), findsOneWidget);
    expect(find.text('DIA 1 · todos os escalados jogam'), findsOneWidget);
    expect(find.text('[LBM]'), findsWidgets);
    await _foto(t, 'sino');
    await t.tap(find.byKey(const Key('sino_pregao')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('sino_pregao')), findsNothing);
    sinoSeNovo(ctx, guerraId: 'g1', dia: 'sabado', meu: 'LBM', adv: 'HOL');                 // mesmo dia: não repete
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('sino_pregao')), findsNothing);
    sinoSeNovo(ctx, guerraId: 'g1', dia: 'domingo', meu: 'LBM', adv: 'HOL');                // Dia 2: toca de novo
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('DIA 2 · os classificados decidem'), findsOneWidget);
    await t.tap(find.byKey(const Key('sino_pregao')));
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('gráfico da guerra: duas linhas, legenda e aviso sem partidas', (t) async {
    if (Platform.environment['GUERRA_FOTO'] != null) await t.runAsync(_fontes);
    t.view.physicalSize = const Size(390, 320);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            backgroundColor: Color(0xFF071433),
            body: RepaintBoundary(
                key: Key('foto'),
                child: Padding(
                    padding: EdgeInsets.all(14),
                    child: GraficoGuerra(serie: _serie, meu: 'c1', adv: 'c2', siglaMeu: 'LBM', siglaAdv: 'HOL', inicio: '2026-12-19T11:00:00Z'))))));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('PREGÃO DA GUERRA'), findsOneWidget);
    expect(find.text('LBM'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _foto(t, 'grafico_guerra');
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: GraficoGuerra(serie: {}, meu: 'c1', adv: 'c2', siglaMeu: 'A', siglaAdv: 'B'))));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('As linhas começam a andar no primeiro gráfico jogado.'), findsOneWidget);
  });
}
