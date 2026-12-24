import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/barra.dart';
import 'package:tickerhunters/cofres.dart';
import 'package:tickerhunters/conta.dart';
import 'package:tickerhunters/home.dart';
import 'package:tickerhunters/som.dart';

final _foto = Platform.environment['HOME_FOTO'];

class _Api extends Api {
  _Api({this.diarioAberto = false, this.nome}) : super(tokenAtual: () => null);
  final bool diarioAberto;
  final String? nome;
  final posts = <String>[];

  @override
  Future<Map<String, dynamic>> get(String c) async {
    switch (c) {
      case '/eu':
        return {
          'perfil': {'usuario': 'Hunter', 'nome': nome},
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
          'cla': {'nome': 'Touros'},
          'setups': 3,
          'passe': {'nivel': 3, 'no_nivel': 2, 'pontos_nivel': 10, 'prontos': 2},
          'amigos': {'pedidos': 1},
          'competicao': {
            't': 420,
            'premios': 3,
            'divisao': {'id': 'prata', 'nome': 'Atum', 'cor': '#C0C8D8', 'pct': 0.42, 'falta': 580, 'premio': 25, 'prox': {'id': 'ouro', 'nome': 'Peixe-Espada', 'min': 1000}},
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
    expect(find.descendant(of: find.byKey(const Key('home_liga_premios')), matching: find.text('3')), findsOneWidget); // prêmios esperando na liga
    expect(find.byKey(const Key('home_mensagens_aviso')), findsOneWidget); // há mensagem nova
    expect(find.byKey(const Key('home_amigos_aviso')), findsOneWidget); // há pedido de amizade
    expect(find.descendant(of: find.byKey(const Key('home_passe')), matching: find.text('2/10')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('home_passe')), matching: find.text('2')), findsOneWidget); // prêmios prontos no Passe
    expect(find.text('LIGA ATUM'), findsWidgets);
    expect(find.text('420'), findsOneWidget);
    expect(find.text('Faltam 580 para Peixe-Espada'), findsOneWidget);
    expect(find.text('Nível 10'), findsOneWidget);
    expect(find.text('Touros'), findsOneWidget);
    expect(find.text('3 setups ativos'), findsOneWidget);
    expect(find.text('10.169'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('home_cofres')), matching: find.text('3/4')), findsOneWidget); // o diário e os dois de prêmio
    // de cima para baixo: jogador, arena, progresso da liga e quadros; dois botões de cada lado da arena
    Rect r(String k) => t.getRect(find.byKey(Key(k)));
    expect(r('home_arena').top, greaterThan(r('home_avatar').bottom));
    expect(r('home_trofeus').top, greaterThan(r('home_arena').bottom));
    expect(r('home_mesa').top, greaterThan(r('home_liga_falta').bottom));
    for (final k in ['home_passe', 'home_cofres', 'home_missao']) {
      expect(r(k).left, greaterThan(r('home_mesa').right));
    }
    expect(r('home_treino').left, r('home_conquistas').left);
    expect(r('home_amigos').left, r('home_relatorio').left);
    expect(r('home_amigos').left, greaterThan(r('home_arena').center.dx));
    await _fotografar(t, 'home');
    // a engrenagem abre as configurações direto
    await t.tap(find.byKey(const Key('home_config')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ContaTela), findsOneWidget);
    await _limpar(t);
  });

  testWidgets('menu de baixo: Loja, Aprender, BATALHAR, Carteira e Ranking; fora da tela inicial o meio volta para o Início', (t) async {
    final toques = <int>[];
    var batalhas = 0;
    Widget barra(int aba) => Scaffold(bottomNavigationBar: BarraPrincipal(aba: aba, naHome: aba == 0, aoTocar: toques.add, aoBatalhar: () => batalhas++));
    await _montar(t, barra(0));
    double x(String k) => t.getCenter(find.byKey(Key(k))).dx;
    final ordem = [x('nav_4'), x('nav_2'), x('home_batalhar'), x('nav_6'), x('nav_3')];
    expect(ordem, [...ordem]..sort());
    expect(find.text('2 minutos'), findsOneWidget); // a batalha é sempre a rápida: não abre escolha de modo
    await t.tap(find.byKey(const Key('home_batalhar')));
    expect(batalhas, 1);
    expect(toques, isEmpty);
    await _montar(t, barra(3));
    expect(find.byKey(const Key('home_batalhar')), findsNothing);
    await t.tap(find.byKey(const Key('nav_0')));
    await t.tap(find.byKey(const Key('nav_6')));
    expect(toques, [0, 6]);
    await _limpar(t);
  });

  testWidgets('tela inicial cabe em celular pequeno, alto e tablet, com texto grande e nome comprido', (t) async {
    for (final z in const [Size(320, 568), Size(360, 640), Size(412, 915), Size(800, 1280)]) {
      await _montar(t, MediaQuery(data: MediaQueryData(size: z, textScaler: const TextScaler.linear(2)), child: Scaffold(body: HomeTela(api: _Api(nome: 'Maximiliano Albuquerque')))));
      t.view.physicalSize = z * 2;
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      expect(t.takeException(), isNull, reason: '$z');
      await _limpar(t);
    }
  });

  testWidgets('abrir o cofre: senha, porta, prêmio e coletar', (t) async {
    final api = _Api();
    await _montar(t, Scaffold(body: HomeTela(api: api)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    await t.tap(find.byKey(const Key('home_cofres')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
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
    await t.tap(find.byKey(const Key('home_cofres')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('cofre_gratis')), findsNothing);
    await t.tap(find.byKey(const Key('cofre_0')));
    await t.pump();
    expect(api.posts, isEmpty);
    expect(find.textContaining('renova em'), findsOneWidget);
    await _limpar(t);
  });
}
