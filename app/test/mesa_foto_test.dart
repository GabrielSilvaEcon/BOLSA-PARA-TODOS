import 'dart:io';
import 'dart:ui' show ImageByteFormat;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';
import 'mesa_nativa_test.dart' show fixture;

void main() {
  final dir = Platform.environment['MESA_FOTO'];
  testWidgets('foto da mesa', (t) async {
    if (dir == null) return;
    for (final f in ['Baloo2-ExtraBold', 'Baloo2-Bold']) {
      final l = FontLoader('Baloo2')..addFont(rootBundle.load('assets/fonts/$f.ttf'));
      await l.load();
    }
    final r = FontLoader('Roboto')..addFont(rootBundle.load('assets/fonts/Nunito-SemiBold.ttf'));
    await r.load();
    t.view.physicalSize = const Size(1125, 2436);
    t.view.devicePixelRatio = 3;
    final k = GlobalKey();
    final mesa = MesaNativa(aoEvento: (_) {}, aoPronto: () {});
    await t.runAsync(() async {
      await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: Scaffold(body: mesa.widget()))));
      mesa.desenhar(fixture('mesa_posicao')..remove('tutorial'));
      for (var i = 0; i < 10; i++) { await Future.delayed(const Duration(milliseconds: 50)); await t.pump(); }
      for (final e in find.byType(Image).evaluate()) { await precacheImage((e.widget as Image).image, e); }
      for (final e in find.byType(DecoratedBox).evaluate()) {
        final d = (e.widget as DecoratedBox).decoration;
        if (d is BoxDecoration && d.image != null) await precacheImage(d.image!.image, e);
      }
      await t.pump();
      final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 2.0);
      final png = await img.toByteData(format: ImageByteFormat.png);
      File('$dir/mesa.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
