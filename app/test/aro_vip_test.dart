import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/cla/cla_casa.dart' show FotoMembro;
import 'package:tickerhunters/perfil.dart' show imagemAvatar;
import 'package:tickerhunters/perfil_figuras.dart';
import 'package:tickerhunters/personagem/aro_vip.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/portal.dart' show Medalhao;

const _vip = 'pg:{"pele":"pele3","cabelo":"short16","vip":"2026-12"}', _comum = 'pg:{"pele":"pele3","cabelo":"short16"}';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PecasPersonagem.carregar();
  });
  test('a marca vem do servidor, na imagem ou no personagem', () {
    expect([temVip(_vip), temVip(personagemDe({'vip': '2026-12'}))], [true, true]);
    expect([temVip(_comum), temVip(null), temVip(''), temVip(personagemDe({'pele': 'pele2'})), temVip('data:"vip"')], everyElement(isFalse));
  });

  testWidgets('quem tem o Premium ganha a borda; os outros continuam iguais', (t) async {
    t.view.physicalSize = const Size(800, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Widget linha(String img) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          FotoMembro(img, tam: 60, online: true),
          SizedBox.square(dimension: 170, child: RostoMedalhao(personagem: img == _vip ? personagemDe({'vip': '2026-12', 'cabelo': 'short16'}) : personagemDe({'cabelo': 'short16'}), pct: .6, u: 170 / 480)),
          Medalhao(largura: 180, azul: true, foto: imagemAvatar(img), vip: temVip(img)),
          Medalhao(largura: 180, azul: false, foto: imagemAvatar(img), vip: temVip(img)),
        ]);
    await t.pumpWidget(RepaintBoundary(key: const Key('f'), child: MaterialApp(home: Scaffold(backgroundColor: const Color(0xFF0F1F35), body: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [KeyedSubtree(key: const Key('vip'), child: linha(_vip)), KeyedSubtree(key: const Key('comum'), child: linha(_comum))])))));
    await t.pump(const Duration(milliseconds: 1500));
    expect(t.takeException(), isNull);
    expect(find.descendant(of: find.byKey(const Key('vip')), matching: find.byType(ArteVip)), findsNWidgets(4));
    expect(find.descendant(of: find.byKey(const Key('comum')), matching: find.byType(ArteVip)), findsNothing);
    final pasta = Platform.environment['RES_FOTO'];
    if (pasta != null) {
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
        await Future.delayed(const Duration(milliseconds: 500));
      });
      await t.pump(const Duration(milliseconds: 500));
      await t.runAsync(() async {
        final d = await (await t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('f'))).toImage(pixelRatio: 1.6)).toByteData(format: ui.ImageByteFormat.png);
        File('$pasta/cl_aro.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }
    await t.pumpWidget(const SizedBox());
  });
}
