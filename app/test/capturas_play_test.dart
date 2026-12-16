// Gera as capturas de tela da ficha da Google Play (docs/play). Não roda no `flutter test` normal:
//   flutter test test/capturas_play_test.dart --dart-define=CAPTURAS=true
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';
import 'package:tickerhunters/ponte_trade.dart';
import 'package:tickerhunters/som.dart';

import 'mesa_nativa_test.dart' show fixture, comSetup;

const _ligado = bool.fromEnvironment('CAPTURAS');
const _fontes = '/opt/flutter/bin/cache/artifacts/material_fonts';

Future<void> _carregarFontes() async {
  for (final fam in ['FlutterTest', 'Roboto']) {
    final l = FontLoader(fam);
    for (final f in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold', 'Roboto-Black', 'Roboto-Italic']) {
      l.addFont(Future.value(ByteData.sublistView(File('$_fontes/$f.ttf').readAsBytesSync())));
    }
    await l.load();
  }
  final e = FontLoader('Emoji')..addFont(Future.value(ByteData.sublistView(File('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf').readAsBytesSync())));
  await e.load();
  final d = FontLoader('Simbolos')..addFont(Future.value(ByteData.sublistView(File('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf').readAsBytesSync())));
  await d.load();
  final m = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$_fontes/MaterialIcons-Regular.otf').readAsBytesSync())));
  await m.load();
}

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String c) async => {
        'saldo_trade': 2350.0,
        'caixa_livre': 18420.0,
        'resgate': {'limite': 3000, 'alvo': 10000, 'usado': false, 'valor': 7650.0, 'pode': true},
        'dividendos': {'valor': 186.4, 'usado': false, 'pode': true},
      };
}

final _chave = GlobalKey();

Future<void> _tela(WidgetTester t, Widget w, String nome, {Future<void> Function()? depois}) async {
  t.view.physicalSize = const Size(1080, 1920);
  t.view.devicePixelRatio = 2.6;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
    key: _chave,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Roboto', fontFamilyFallback: const ['Emoji', 'Simbolos']),
      home: w,
    ),
  ));
  if (depois != null) await depois();
  await t.pump(const Duration(milliseconds: 400));
  await t.runAsync(() async {
    final img = await (_chave.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2.6);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('../docs/play/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    m.setMockStreamHandler(const EventChannel('xyz.luan/audioplayers.global/events'), MockStreamHandler.inline(onListen: (_, __) {}));
    Som.ligado.value = false;
    if (_ligado) await _carregarFontes();
  });

  testWidgets('captura: mesa com posição', (t) async {
    final mesa = MesaNativa(aoEvento: (_) {}, aoPronto: () {});
    final args = fixture('mesa_posicao')..remove('tutorial');
    await _tela(t, Scaffold(body: mesa.widget()), '1-mesa', depois: () async {
      mesa.desenhar(args);
      await t.pump();
    });
  }, skip: !_ligado);

  testWidgets('captura: setup na partida', (t) async {
    final mesa = MesaNativa(aoEvento: (_) {}, aoPronto: () {});
    final args = comSetup(fixture('mesa_inicio')..remove('tutorial'));
    await _tela(t, Scaffold(body: mesa.widget()), '2-setup', depois: () async {
      mesa.desenhar(args);
      await t.pump();
    });
  }, skip: !_ligado);

  testWidgets('captura: tutorial', (t) async {
    final mesa = MesaNativa(aoEvento: (_) {}, aoPronto: () {});
    await _tela(t, Scaffold(body: mesa.widget()), '3-tutorial', depois: () async {
      mesa.desenhar(fixture('mesa_inicio'));
      await t.pump();
    });
  }, skip: !_ligado);

  testWidgets('captura: trazer da carteira', (t) async {
    await _tela(
        t,
        Scaffold(
          body: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/fundo_app.webp', fit: BoxFit.cover),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Material(color: const Color(0xFF0E1B3D), borderRadius: BorderRadius.circular(22), elevation: 12, child: PonteTrade(api: _Api())),
              ),
            ),
          ]),
        ),
        '4-carteira', depois: () async {
      await t.runAsync(() => precacheImage(const AssetImage('assets/fundo_app.webp'), t.element(find.byType(Scaffold))));
    });
  }, skip: !_ligado);
}
