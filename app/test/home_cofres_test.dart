import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cofres.dart';
import 'package:tickerhunters/conta.dart';
import 'package:tickerhunters/home.dart';
import 'package:tickerhunters/som.dart';

final _foto = Platform.environment['HOME_FOTO'];

class _Api extends Api {
  _Api({this.diarioAberto = false}) : super(tokenAtual: () => null);
  final bool diarioAberto;
  final posts = <String>[];

  @override
  Future<Map<String, dynamic>> get(String c) async {
    switch (c) {
      case '/eu':
        return {
          'perfil': {'usuario': 'Hunter'},
          'nivel': {'nivel': 10, 'pct': 0.76, 'xp_no_nivel': 760, 'xp_faixa': 1000},
          'moedas': 105,
        };
      case '/trade/saldo':
        return {'saldo': 10169};
      case '/mensagens/contagem':
        return {'n': 4};
      case '/loja':
        return {
          'saldo': 105,
          'bau': {'ativo': true, 'aberto': diarioAberto},
          'baus': [
            {'indice': 0, 'rotulo': 'Baú da Temporada 9', 'raridade': 'raro'},
            {'indice': 1, 'rotulo': 'Baú do passe', 'raridade': 'epico'},
          ],
        };
      case '/home':
        return {
          'semana': {'ganho': 9.89, 'partidas': 19},
          'competicao': {
            't': 420,
            'premios': 3,
            'divisao': {'id': 'prata', 'nome': 'Prata', 'cor': '#C0C8D8', 'pct': 0.42, 'falta': 580, 'premio': 25, 'prox': {'nome': 'Ouro'}},
          },
        };
    }
    return {};
  }

  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    posts.add(c);
    return {'raridade': 'raro', 'valor': 12, 'novo': true};
  }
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
  final b = FontLoader('Baloo2')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Baloo2-ExtraBold.ttf').readAsBytesSync())));
  await b.load();
  final m = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync())));
  await m.load();
}

final _chave = GlobalKey();

Future<void> _fotografar(WidgetTester t, String nome) async {
  if (_foto == null) return;
  // as imagens só aparecem na foto depois de decodificadas de verdade
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  await t.runAsync(() async {
    final img = await (_chave.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
    final png = await img.toByteData(format: ImageByteFormat.png);
    File('$_foto/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _montar(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(780, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
    key: _chave,
    child: MaterialApp(theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Roboto'), home: w),
  ));
}

Future<void> _limpar(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 15));
}

void main() {
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
  });
  setUp(() async {
    if (_foto != null) await _fontes();
  });

  test('espaços: diário pronto, cofres do servidor e vazios até 4', () {
    final e = espacosCofres({
      'bau': {'ativo': true, 'aberto': false},
      'baus': [
        {'indice': 3, 'rotulo': 'Baú X', 'raridade': 'epico'},
      ],
    });
    expect(e.length, 4);
    expect(e[0].diario && e[0].pronto, isTrue);
    expect(e[1].indice, 3);
    expect(e[1].nome, 'Cofre X');
    expect(e[2].raridade, isNull);
    final aberto = espacosCofres({'bau': {'ativo': true, 'aberto': true}}, agora: DateTime.utc(2026, 1, 1, 20, 30)); // 17:30 em Brasília
    expect(aberto[0].pronto, isFalse);
    expect(aberto[0].texto, '6h 30m');
  });

  testWidgets('tela inicial: temporada, atalhos, cofres e botões', (t) async {
    await _montar(t, Scaffold(body: HomeTela(api: _Api())));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.byKey(const Key('home_proximo_premio')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('home_liga_premios')), matching: find.text('3')), findsOneWidget); // prêmios esperando na liga
    expect(find.byKey(const Key('home_fim_temporada')), findsOneWidget);
    expect(find.byKey(const Key('cofre_gratis')), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(Key('cofre_$i')), findsOneWidget);
    }
    expect(find.text('BATALHAR'), findsOneWidget);
    expect(find.text('Semana'), findsNothing); // o resumo da semana fica no menu Mais
    // de cima para baixo: atalhos, BATALHAR e, embaixo, os cofres
    final cofre = t.getRect(find.byKey(const Key('cofre_0')));
    final batalha = t.getRect(find.byKey(const Key('home_batalhar')));
    final deck = t.getRect(find.byKey(const Key('home_deck')));
    expect(batalha.bottom, lessThan(cofre.top));
    expect(deck.bottom, lessThan(batalha.top));
    // a engrenagem fica livre, entre o avatar e as moedas, e abre as configurações
    final eng = t.getRect(find.byKey(const Key('home_config')));
    expect(eng.left, greaterThan(t.getRect(find.byKey(const Key('home_avatar'))).right));
    expect(eng.right, lessThanOrEqualTo(t.getRect(find.byKey(const Key('home_ts'))).left));
    await _fotografar(t, 'home');
    await t.tap(find.byKey(const Key('home_config')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ContaTela), findsOneWidget);
    await _limpar(t);
  });

  testWidgets('abrir o cofre: senha, porta, prêmio e coletar', (t) async {
    final api = _Api();
    await _montar(t, Scaffold(body: HomeTela(api: api)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    await t.tap(find.byKey(const Key('cofre_1')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(api.posts, ['/loja/bau/0']);
    expect(find.byKey(const Key('cofre_grande')), findsOneWidget);
    await _fotografar(t, 'cofre_senha');
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 1700));
    await _fotografar(t, 'cofre_abrindo');
    await t.pump(const Duration(milliseconds: 1400));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 1200));          // tempo da abertura até a revelação
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('cofre_grande')), findsNothing);          // a porta abriu: entra a revelação do prêmio
    await t.pump(const Duration(milliseconds: 3200));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('+12'), findsOneWidget);
    expect(find.text('TICKER COINS'), findsOneWidget);
    await _fotografar(t, 'cofre_premio');
    await t.tap(find.byKey(const Key('revelacao_ok')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1300));
    expect(find.byKey(const Key('revelacao')), findsNothing);
    await _limpar(t);
  });

  testWidgets('cofre diário já aberto mostra a contagem e não abre', (t) async {
    final api = _Api(diarioAberto: true);
    await _montar(t, Scaffold(body: HomeTela(api: api)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.byKey(const Key('cofre_gratis')), findsNothing);
    await t.tap(find.byKey(const Key('cofre_0')));
    await t.pump();
    expect(api.posts, isEmpty);
    expect(find.textContaining('renova em'), findsOneWidget);
    await _limpar(t);
  });
}
