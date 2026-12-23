import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/abertura.dart';

/// A abertura: arte inteira, com a barra e a porcentagem do app dentro da tela, em celular curto, comprido e tablet.
void main() {
  setUpAll(() async {
    await (FontLoader('Lilita')..addFont(rootBundle.load('assets/fonts/LilitaOne-Regular.ttf'))).load();
  });
  for (final (nome, tela) in const [('curto', Size(360, 640)), ('comprido', Size(393, 873)), ('tablet', Size(800, 1280)), ('arte', Size(396, 858))]) {
    testWidgets('barra e porcentagem dentro da tela: $nome', (t) async {
      t.view.physicalSize = tela * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(key: const Key('foto'), child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'), home: const AberturaTela(depois: SizedBox()))));
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          final img = (e.widget as Image).image;
          if (img is AssetImage && img.assetName.contains('movimento')) continue; // a animada só carrega com quadros correndo (abaixo)
          await precacheImage(img, e);
        }
      });
      for (var k = 0; k < 6; k++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
        await t.pump(const Duration(milliseconds: 200));
      }
      for (final k in ['abertura_barra', 'abertura_pct']) {
        final r = t.getRect(find.byKey(Key(k)));
        expect(r.left, greaterThan(0));
        expect(r.right, lessThan(tela.width));
        expect(r.top, greaterThan(tela.height * 0.8));                       // no piso, abaixo das mesas
        expect(r.bottom, lessThan(tela.height * 0.97));
      }
      expect(t.widget<AnimatedOpacity>(find.descendant(of: find.byKey(const Key('abertura_movimento')), matching: find.byType(AnimatedOpacity))).opacity, 1); // o miolo animado carregou
      expect(t.takeException(), isNull);
      final pasta = Platform.environment['RES_FOTO'];
      if (pasta != null) {
        final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
        await t.runAsync(() async {
          final d = await (await b.toImage(pixelRatio: 3)).toByteData(format: ui.ImageByteFormat.png);
          File('$pasta/abertura_$nome.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
      }
      await t.pump(const Duration(seconds: 50));                            // termina de carregar e sai
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 2));
      await t.pumpWidget(const SizedBox());
    });
  }
}
