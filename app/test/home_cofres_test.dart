import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/barra.dart';
import 'package:tickerhunters/cabecalho.dart' show CenarioTopo;
import 'package:tickerhunters/personagem/cenario.dart' show MiniCenario;
import 'package:tickerhunters/cofres.dart';
import 'package:tickerhunters/corpo_inteiro.dart' show CorpoDanca;
import 'package:tickerhunters/conta.dart';
import 'package:tickerhunters/home.dart';
import 'package:tickerhunters/som.dart';

final _foto = Platform.environment['HOME_FOTO'];

class _Api extends Api {
  _Api({this.nome}) : super(tokenAtual: () => null);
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
          'cofres_hoje': 2,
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

  test('espaços: cofres do servidor e vazios até 4; o aviso conta os que faltam hoje', () {
    final e = espacosCofres({
      'baus': [
        {'indice': 3, 'rotulo': 'Baú X', 'raridade': 'epico'},
      ],
    });
    expect(e.length, 4);
    expect((e[0].indice, e[0].nome, e[0].pronto), (3, 'Cofre X', true));
    expect(e[1].raridade, isNull);
    expect(avisoCofreVazio({'cofres_hoje': 3}), contains('ganhar 3 cofres hoje'));
    expect(avisoCofreVazio({'cofres_hoje': 1}), contains('Falta 1 cofre'));
    expect(avisoCofreVazio({'cofres_hoje': 0}), contains('Amanhã tem mais'));
    expect(avisoCofreVazio(null), 'Vença batalhas para ganhar cofres.');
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
    expect(find.text('LIGA ATUM'), findsNothing); // a arena já diz a liga
    expect(find.text('420'), findsOneWidget);
    expect(find.text('Faltam 580 para Peixe-Espada'), findsOneWidget);
    expect(find.byKey(const Key('home_prox_misterio')), findsOneWidget); // a próxima liga fica desfocada até a pessoa chegar nela
    expect(find.descendant(of: find.byKey(const Key('home_nivel')), matching: find.text('10')), findsOneWidget);
    expect(find.text('Touros'), findsOneWidget);
    expect(find.text('3 setups ativos'), findsOneWidget);
    expect(find.text('10.169'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('home_cofres')), matching: find.text('2/4')), findsOneWidget); // o diário e os dois de prêmio
    // o avatar aparece com os ombros (e não só a cabeça), sem passar por cima do nome
    final busto = find.descendant(of: find.byKey(const Key('home_avatar')), matching: find.byType(CorpoDanca));
    expect(busto, findsOneWidget);
    expect(t.getRect(busto).right, lessThan(t.getRect(find.byKey(const Key('home_ts'))).left + 12));
    expect(t.getRect(busto).bottom, greaterThan(t.getRect(find.byKey(const Key('home_cenario'))).bottom)); // o corpo passa da prateleira, que o corta
    // de cima para baixo: jogador, Pass, arena, progresso da liga, os três botões e os três quadros
    Rect r(String k) => t.getRect(find.byKey(Key(k)));
    expect(r('home_passe').top, greaterThan(r('home_avatar').bottom));
    expect(r('home_arena').top, greaterThan(r('home_passe').bottom));
    expect(r('home_trofeus').top, greaterThan(r('home_arena').bottom));
    expect(r('home_treino').top, greaterThan(r('home_liga_falta').bottom));
    expect(r('home_mesa').top, greaterThan(r('home_treino').bottom));
    expect(find.byKey(const Key('home_conquistas')), findsNothing); // fica na mesma tela da Missão, em outra aba
    for (final linha in [['home_treino', 'home_amigos', 'home_relatorio'], ['home_mesa', 'home_cofres', 'home_missao']]) {
      for (var i = 1; i < 3; i++) {
        expect(r(linha[i]).top, closeTo(r(linha[0]).top, 3)); // o quadro com prêmio respira um pouco
        expect(r(linha[i]).left, greaterThan(r(linha[i - 1]).right));
      }
    }
    await _fotografar(t, 'home');
    // a engrenagem abre as configurações direto
    await t.tap(find.byKey(const Key('home_config')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ContaTela), findsOneWidget);
    await _limpar(t);
  });

  testWidgets('menu de baixo: Loja, Aprender, BATALHAR, Clã e Ranking; fora da tela inicial o meio volta para o Início', (t) async {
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
    await t.tap(find.byKey(const Key('cofre_0')));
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

  testWidgets('espaço vazio explica quantos cofres ainda dá para ganhar hoje e não abre nada', (t) async {
    final api = _Api();
    await _montar(t, Scaffold(body: HomeTela(api: api)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    await t.tap(find.byKey(const Key('home_cofres')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.byKey(const Key('cofre_2')));
    await t.pump();
    expect(api.posts, isEmpty);
    expect(find.textContaining('ganhar 2 cofres hoje'), findsOneWidget);
    await _limpar(t);
  });

  testWidgets('topo: o cenário do perfil da pessoa, e nada enquanto o perfil não chega', (t) async {
    Future<void> com(Map eu) => t.pumpWidget(MaterialApp(home: SizedBox(width: 390, height: 100, child: CenarioTopo(eu: eu, v: .35))));
    await com({});
    expect(find.byType(MiniCenario), findsNothing);
    await com({'perfil': {'personagem': {'cenario': 'brasil'}}});
    expect(t.widget<MiniCenario>(find.byType(MiniCenario)).id, 'brasil');
    await com({'perfil': {'personagem': null}});
    expect(t.widget<MiniCenario>(find.byType(MiniCenario)).id, 'alta');
  });
}
