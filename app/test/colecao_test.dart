import 'dart:io';

import 'package:flutter/material.dart';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/colecao.dart';
import 'package:tickerhunters/som.dart';

Map<String, dynamic> _c(String id, String nome, String rar, String tipo, {bool eq = false, int nv = 1, int frag = 0, int custo = 20}) => {
      'id': id, 'nome': nome, 'raridade': rar, 'tipo': tipo, 'equipado': eq, 'nivel': nv, 'nivel_max': 5, 'frag': frag, 'custo': custo,
      'cores': {'principal': '#2EE59D', 'brilho': '#FFD76A'}, 'assets': {'carta': null}, 'caracteristicas': <String>[], 'indicadores': <String>[],
      'regra': {'compra': '', 'venda': ''}, 'carta': <String, String>{},
    };

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  @override
  Future<Map<String, dynamic>> get(String caminho) async => {
        'limite': 3,
        'total': 28,
        'liga': 1,
        'equipados': ['martelo', 'setup_classico', 'ind_mm_cruzamento'],
        'itens': [
          _c('martelo', 'Martelo', 'comum', 'candle', eq: true, nv: 3, frag: 12, custo: 60),
          _c('setup_classico', 'Setup Clássico', 'comum', 'estrategia', eq: true),
          _c('ind_mm_cruzamento', 'Cruzamento de Médias', 'comum', 'indicador', eq: true, nv: 2, frag: 40, custo: 40),
          _c('ind_ifr', 'IFR', 'comum', 'indicador', nv: 5, custo: 0),
        ],
        'bloqueados': [
          {..._c('ind_vwap', 'VWAP', 'rara', 'indicador', frag: 12, custo: 50), 'aberto': true, 'liga_nome': 'Prata'},
          {..._c('ind_poc', 'Volume Profile', 'lendaria', 'indicador', custo: 250), 'aberto': false, 'liga_nome': 'Lenda'},
        ],
      };
}

Future<void> _foto(WidgetTester t, String nome) async {
  final dir = Platform.environment['COLECAO_FOTO'];
  if (dir == null) return;
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  await t.runAsync(() async {
    final ro = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
    final img = await ro.toImage();
    final b = await img.toByteData(format: ImageByteFormat.png);
    File('$dir/$nome.png').writeAsBytesSync(b!.buffer.asUint8List());
  });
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
  final n = FontLoader('Nunito');
  for (final f in ['Nunito-SemiBold', 'Nunito-Black']) {
    n.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
  }
  await n.load();
  final b = FontLoader('Baloo2')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Baloo2-ExtraBold.ttf').readAsBytesSync())));
  await b.load();
  final m = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync())));
  await m.load();
}

void main() {
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    m.setMockStreamHandler(const EventChannel('xyz.luan/audioplayers.global/events'), MockStreamHandler.inline(onListen: (_, __) {}));
    Som.ligado.value = false;
    if (Platform.environment['COLECAO_FOTO'] != null) await _fontes();
  });

  testWidgets('Coleção: Deck com as 3 cartas, Cartas com nível e fragmentos, Emotes', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: RepaintBoundary(key: const Key('foto'), child: ColecaoTela(api: _Api()))));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Deck'), findsOneWidget);
    expect(find.byKey(const Key('deck_candle')), findsOneWidget);
    expect(find.byKey(const Key('deck_estrategia')), findsOneWidget);
    expect(find.byKey(const Key('deck_indicador')), findsOneWidget);
    expect(find.text('3 de 3 cartas equipadas'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _foto(t, 'deck');

    await t.tap(find.byKey(const Key('aba_colecao_1')));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Na coleção: 4/28'), findsOneWidget);
    expect(find.text('Encontradas'), findsOneWidget);
    expect(find.text('Máx.'), findsOneWidget);
    expect(find.text('12 / 60'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _foto(t, 'cartas');
    await t.ensureVisible(find.byKey(const Key('filtro_indicador')));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('filtro_indicador')));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Martelo'), findsNothing);
    expect(find.text('IFR'), findsWidgets);
    await t.tap(find.text('IFR').last);                                       // abre a carta: mostra o bônus de nível
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Nível 5 · +5% nos ganhos · −5% nas perdas'), findsOneWidget);
    await t.tap(find.text('Fechar'));
    await t.pump(const Duration(seconds: 1));

    await t.tap(find.byKey(const Key('aba_colecao_2')));
    await t.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('emote_gg')), findsOneWidget);
    expect(t.takeException(), isNull);
    await _foto(t, 'emotes');
  });
}
