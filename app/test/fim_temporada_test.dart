import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/abertura.dart' show aberturaNoAr;
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/confirmacao.dart';
import 'package:tickerhunters/fim_temporada.dart';
import 'package:tickerhunters/navegacao.dart' show modoJogo;
import 'package:tickerhunters/som.dart';

/// Com RES_FOTO=pasta, cada tela vira uma foto.
final _pasta = Platform.environment['RES_FOTO'];

class _Api extends Api {
  _Api({this.falha = false}) : super(tokenAtual: () => null);
  bool falha;
  final posts = <(String, Map?)>[];
  @override
  Future<Map<String, dynamic>> get(String c) async => {};
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? b]) async {
    posts.add((c, b));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (falha) throw ApiErro('Sem internet');
    return {'tipo': 'cofre', 'raridade': 'epico', 'ts': 900};
  }
}

Map<String, dynamic> _fim(String temp, String id, int max, String premio, [int? t]) => {
      'temp': temp,
      'premio': premio,
      'jogos': {'trade': {'t': t ?? max, 'max': max, 'id': id, 'divisao': 'x'}},
    };

final _k = GlobalKey();

Future<void> _tela(WidgetTester t, Widget w, {Size tam = const Size(390, 845)}) async {
  t.view.physicalSize = tam * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(RepaintBoundary(key: _k, child: MaterialApp(debugShowCheckedModeBanner: false, home: w)));
}

Future<void> _espera(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> _foto(WidgetTester t, String nome, {int passos = 20}) async {
  if (_pasta == null) {
    await _espera(t);
    await t.pump(const Duration(seconds: 3));
    return;
  }
  await t.runAsync(() async {
    debugDisableShadows = false; // com a sombra de verdade
    for (var i = 0; i < passos; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await t.pump(const Duration(milliseconds: 200));
    }
    final img = await (_k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 3.0);
    File('$_pasta/$nome.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
  });
  debugDisableShadows = true;
}

void main() {
  setUpAll(() async {
    Som.ligado.value = false; // o som não existe no teste
    if (_pasta == null) return;
    final m = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final f in ['Rubik', 'Barlow']) {
      final l = FontLoader(f);
      for (final a in m.listAssets().where((a) => a.contains(f))) {
        l.addFont(rootBundle.load(a));
      }
      await l.load();
    }
  });

  testWidgets('mostra o mês, a maior liga, o recorde, o cofre e que a nova começa em zero', (t) async {
    await _tela(t, FimTemporadaTela(api: _Api(), fim: _fim('2026-12', 'platina', 2140, 'epico', 2090)));
    await _foto(t, 'ft_meio', passos: 9);
    await _foto(t, 'ft');
    expect(find.text('DEZEMBRO'), findsOneWidget);
    expect(find.text('Recorde: 2.140'), findsOneWidget);
    expect(find.text('COFRE ÉPICO'), findsOneWidget);
    expect(find.text('2.090'), findsOneWidget);
    expect((t.widget(find.byKey(const Key('ft_novo'))) as Text).data, '0');
    expect(t.takeException(), isNull);
  });

  testWidgets('cabe em outras telas e nas ligas de nome comprido', (t) async {
    await _tela(t, FimTemporadaTela(api: _Api(), fim: _fim('2026-02', 'ouro', 1040, 'raro')), tam: const Size(320, 568));
    await _foto(t, 'ft_pequena');
    expect(t.takeException(), isNull);
    await _tela(t, FimTemporadaTela(api: _Api(), fim: _fim('2026-09', 'lenda', 12040, 'lendario')), tam: const Size(820, 1180));
    await _foto(t, 'ft_tablet');
    expect(t.takeException(), isNull);
  });

  testWidgets('só aparece depois da abertura, fora de partida e uma vez; as antigas (em moedas) não aparecem', (t) async {
    late BuildContext c;
    final api = _Api();
    await _tela(t, Builder(builder: (x) {
      c = x;
      return const Scaffold();
    }));
    mostrarFimTemporada(c, api, null);
    mostrarFimTemporada(c, api, _fim('2026-01', 'ouro', 1500, '80'));
    modoJogo.value = 1;
    mostrarFimTemporada(c, api, _fim('2026-03', 'ouro', 1500, 'raro'));
    await _espera(t);
    expect(find.byType(FimTemporadaTela), findsNothing);
    modoJogo.value = 0;
    aberturaNoAr.value = true;
    mostrarFimTemporada(c, api, _fim('2026-03', 'ouro', 1500, 'raro'));
    mostrarFimTemporada(c, api, _fim('2026-03', 'ouro', 1500, 'raro'));
    await _espera(t);
    expect(find.byType(FimTemporadaTela), findsNothing);
    aberturaNoAr.value = false;
    await _espera(t);
    expect(find.byType(FimTemporadaTela), findsOneWidget);
    expect(api.posts, isEmpty); // ver não gasta o prêmio
  });

  testWidgets('sem internet: avisa, deixa tentar de novo e fechar', (t) async {
    final api = _Api(falha: true);
    await _tela(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => FimTemporadaTela(api: api, fim: _fim('2026-12', 'platina', 2140, 'epico')))), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await _espera(t);
    await t.pump(const Duration(seconds: 4));
    expect(find.byKey(const Key('ft_fechar')), findsNothing);
    await t.tap(find.byKey(const Key('ft_abrir')));
    await _espera(t);
    expect(api.posts.single.$1, '/trofeus/temporada');
    expect(api.posts.single.$2, {'temp': '2026-12'});
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('cofre_erro')), findsOneWidget);
    await t.tap(find.byKey(const Key('cofre_fechar')));
    await _espera(t);
    expect(find.text('TENTAR DE NOVO'), findsOneWidget);
    await t.tap(find.byKey(const Key('ft_fechar')));
    await _espera(t);
    expect(find.byType(FimTemporadaTela), findsNothing); // o cofre continua guardado no servidor
  });

  testWidgets('anotação: devolve o texto; cancelar devolve nulo; cabe com o teclado aberto', (t) async {
    final r = <String?>[];
    Future<void> abre() async {
      await _tela(t, Scaffold(backgroundColor: const Color(0xFF1B3550), body: Builder(builder: (c) => Center(child: TextButton(onPressed: () async => r.add(await pedirTexto(c, titulo: 'Anotação', dica: 'Ex.: fundo duplo', sim: 'ANOTAR')), child: const Text('abrir'))))));
      await t.tap(find.text('abrir'));
      await _espera(t);
    }

    await abre();
    t.view.viewInsets = const FakeViewPadding(bottom: 900);
    await _foto(t, 'an');
    expect(t.takeException(), isNull);
    await t.enterText(find.byKey(const Key('cf_campo')), 'fundo duplo');
    await t.tap(find.text('ANOTAR'));
    await _espera(t);
    await abre();
    await t.tap(find.text('CANCELAR'));
    await _espera(t);
    await t.pump(const Duration(seconds: 1));
    expect(r, ['fundo duplo', null]);
    expect(t.takeException(), isNull);
  });
}
