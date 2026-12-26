import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cofre_chances.dart';
import 'package:tickerhunters/cofres.dart';
import 'package:tickerhunters/idioma/idioma.dart';
import 'package:tickerhunters/som.dart';

const _chances = {
            'vitoria': {'comum': 65, 'raro': 25, 'epico': 9, 'lendario': 1},
            'premios': {
              'comum': [{'tipo': 'fragmentos', 'valor': 5, 'pct': 72}, {'tipo': 'ts', 'valor': 300, 'pct': 25}, {'tipo': 'avatar', 'raridade': 'raro', 'pct': 3}],
              'raro': [{'tipo': 'fragmentos', 'valor': 10, 'pct': 62}, {'tipo': 'ts', 'valor': 600, 'pct': 26}, {'tipo': 'avatar', 'raridade': 'raro', 'pct': 12}],
              'epico': [{'tipo': 'fragmentos', 'valor': 15, 'pct': 50}, {'tipo': 'ts', 'valor': 1200, 'pct': 20}, {'tipo': 'avatar', 'raridade': 'epico', 'pct': 30}],
              'lendario': [{'tipo': 'fragmentos', 'valor': 30, 'pct': 38}, {'tipo': 'avatar', 'raridade': 'lendario', 'pct': 50}, {'tipo': 'golpe', 'valor': 'golpe_sino', 'pct': 12}],
  },
};

class _Api extends Api {
  _Api(this.chances) : super(tokenAtual: () => null);
  final Map<String, dynamic>? chances;
  @override
  Future<Map<String, dynamic>> get(String c) async => {
        'baus': [
          {'indice': 0, 'rotulo': 'Cofre da Vitória', 'raridade': 'raro'},
          {'indice': 1, 'rotulo': 'Cofre da Vitória', 'raridade': 'lendario'},
        ],
        if (chances != null) 'chances': chances,
      };
}

Future<void> _abrir(WidgetTester t, {Map<String, dynamic>? chances = _chances, Size tela = const Size(393, 852)}) async {
  t.view.physicalSize = tela * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final api = _Api(chances);
  await t.pumpWidget(RepaintBoundary(
    key: const Key('foto'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark),
      home: Builder(builder: (c) => Scaffold(backgroundColor: const Color(0xFF1B3F8F), body: Center(child: TextButton(onPressed: () => abrirMeusCofres(c, api), child: const Text('abrir'))))),
    ),
  ));
  await t.tap(find.text('abrir'));
  await _passar(t);
}

Future<void> _passar(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _foto(WidgetTester t, String nome) async {
  final pasta = Platform.environment['RES_FOTO'];
  if (pasta == null) return;
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await _passar(t);
  final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
  await t.runAsync(() async {
    final d = await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
    File('$pasta/$nome.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    Som.ligado.value = false;
    for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.endsWith('.ttf'))) {
      final n = f.path.split('/').last.split('-').first;
      await (FontLoader(n)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
    }
  });

  testWidgets('VER CHANCES mostra as chances que o servidor mandou, cofre por cofre', (t) async {
    await _abrir(t);
    await _foto(t, 'cofres_meus');
    await t.tap(find.byKey(const Key('cofres_chances')));
    await _passar(t);
    for (final x in ['72%', '25%', '3%', '5 cópias de um setup', r'T$ 300', 'Peça de avatar rara']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.text('Quando uma vitória dá cofre, a chance de vir este é 65%.'), findsOneWidget);
    await _foto(t, 'chances_comum');
    await t.tap(find.byKey(const Key('chances_lendario')));
    await _passar(t);
    for (final x in ['38%', '50%', '12%', '30 cópias de um setup', 'Setup especial Sino da Bolsa', 'Peça de avatar lendária']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(find.text('Quando uma vitória dá cofre, a chance de vir este é 1%.'), findsOneWidget);
    expect(find.textContaining('já tem o Sino da Bolsa'), findsOneWidget);
    await _foto(t, 'chances_lendario');
    await t.tap(find.byKey(const Key('chances_fechar')));
    await _passar(t);
    expect(find.text('CHANCES DOS COFRES'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('servidor que ainda não manda as chances: sem o botão', (t) async {
    await _abrir(t, chances: null);
    expect(find.byKey(const Key('cofres_chances')), findsNothing);
    expect(find.text('FECHAR'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  test('porcentagem quebrada usa vírgula', () {
    expect(pctCofre(72), '72%');
    expect(pctCofre(6.5), '6,5%');
  });

  for (final (l, tela) in const [('en', Size(320, 568)), ('es', Size(393, 852)), ('pt-PT', Size(320, 640))]) {
    testWidgets('cabe em $l', (t) async {
      definirTraducoes((jsonDecode(File('assets/idiomas/$l.json').readAsStringSync()) as Map).cast<String, String>());
      idiomaAtual.value = Idioma.doCodigo(l)!;
      addTearDown(() => idiomaAtual.value = Idioma.ptBR);
      await _abrir(t, tela: tela);
      await t.tap(find.byKey(const Key('cofres_chances')));
      await _passar(t);
      await t.tap(find.byKey(const Key('chances_lendario')));
      await _passar(t);
      expect(t.takeException(), isNull);
      await _foto(t, 'chances_$l');
      await t.pumpWidget(const SizedBox());
    });
  }
}
