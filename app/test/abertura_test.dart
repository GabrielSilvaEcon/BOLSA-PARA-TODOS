import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/abertura.dart';

/// A abertura: a logo em cima do duelo e a barra embaixo, sem se cobrirem, em celular curto, comprido e tablet.
void main() {
  setUpAll(() async {
    final l = FontLoader('Nunito');
    for (final f in ['SemiBold', 'ExtraBold', 'Black']) {
      final a = File('assets/fonts/Nunito-$f.ttf');
      if (a.existsSync()) l.addFont(Future.value(ByteData.sublistView(a.readAsBytesSync())));
    }
    await l.load();
  });
  for (final (nome, tela) in const [('curto', Size(360, 640)), ('comprido', Size(393, 873)), ('tablet', Size(800, 1280))]) {
    testWidgets('logo em cima e barra embaixo: $nome', (t) async {
      t.view.physicalSize = tela * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(key: const Key('foto'), child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'), home: const AberturaTela(depois: SizedBox()))));
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      for (var k = 0; k < 6; k++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      final logo = t.getRect(find.byKey(const Key('abertura_logo'))), etapa = t.getRect(find.byType(LayoutBuilder).last);
      expect(logo.top, greaterThan(0));
      expect(logo.bottom, lessThan(tela.height * 0.32));                    // não cobre os rostos
      expect(etapa.top, greaterThan(tela.height * 0.66));                   // a barra fica na área limpa
      expect(t.takeException(), isNull);
      final pasta = Platform.environment['RES_FOTO'];
      if (pasta != null) {
        final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
        await t.runAsync(() async {
          final d = await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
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
