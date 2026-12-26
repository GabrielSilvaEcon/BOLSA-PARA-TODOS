import 'dart:io';
import 'dart:ui' show ImageByteFormat;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/passe_tela.dart';
import 'package:tickerhunters/personagem/personagem.dart';

class _A extends Api {
  _A() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String c) async => {
        'temp': '2026-12', 'nivel': 9, 'pontos_nivel': 30, 'no_nivel': 18, 'premium': false, 'preco_reais': '19,90',
        'pontos': {'vitoria': 10, 'empate': 6, 'derrota': 4},
        'linhas': [
          for (var n = 5; n <= 20; n++)
            {
              'nivel': n,
              'g': n.isOdd ? {'tipo': 'nada', 'pego': false, 'pode': false} : {'tipo': n % 4 == 0 ? 'fragmentos' : 'ts', 'valor': n % 4 == 0 ? 5 : 200, 'pego': n == 6, 'pode': n == 8},
              'p': n == 8 || n == 9 || n == 10 ? {'tipo': 'avatar', 'raridade': const {8: 'raro', 9: 'epico', 10: 'lendario'}[n], 'pego': n == 10, 'previa': {'tipo': 'avatar', 'campo': const {8: 'oculos', 9: 'cabelo', 10: 'chapeu'}[n], 'peca': const {8: 'oc_aviador', 9: 'long05', 10: 'coroa'}[n]}} : n % 3 == 0 ? {'tipo': 'item', 'id': 'velas_neon'} : {'tipo': 'tc', 'valor': 50},
            }
        ],
      };
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PecasPersonagem.carregar();
  });
  final dir = Platform.environment['PASSE_FOTO'];
  testWidgets('foto do passe', (t) async {
    if (dir == null) return;
    for (final f in ['Medium', 'Bold']) { await (FontLoader('Barlow')..addFont(rootBundle.load('assets/fonts/Barlow-$f.ttf'))).load(); }
    for (final f in ['Baloo2-ExtraBold', 'Baloo2-Bold']) {
      final l = FontLoader('Baloo2')..addFont(rootBundle.load('assets/fonts/$f.ttf'));
      await l.load();
    }
    t.view.physicalSize = const Size(1125, 2436);
    t.view.devicePixelRatio = 3;
    final k = GlobalKey();
    await t.runAsync(() async {
      await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: PasseTela(api: _A()))));
      for (var i = 0; i < 20; i++) { await Future.delayed(const Duration(milliseconds: 50)); await t.pump(); }
      for (final e in find.byType(Image).evaluate()) { await precacheImage((e.widget as Image).image, e); }
      await t.pump();
      final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 1.0);
      final png = await img.toByteData(format: ImageByteFormat.png);
      File('$dir/passe.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
