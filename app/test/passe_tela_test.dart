import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/previa_item.dart';
import 'package:tickerhunters/comemoracao.dart';
import 'package:tickerhunters/monitor_setup.dart';
import 'package:tickerhunters/passe_tela.dart';

Map<String, dynamic> _passe({bool premium = false, bool pego = false, int nivel = 2, bool todosPegos = false}) => {
      'temp': '2026-12', 'pts': nivel * 30 + 10, 'nivel': nivel, 'niveis': 20, 'pontos_nivel': 30, 'no_nivel': 10, 'premium': premium, 'preco_reais': '19,90',
      'pontos': {'vitoria': 10, 'empate': 6, 'derrota': 4},
      'linhas': [
        for (var n = 1; n <= 20; n++)
          {
            'nivel': n,
            'g': {'tipo': 'ts', 'valor': 200, 'pego': todosPegos && n <= nivel || pego && n == 1, 'pode': !todosPegos && n <= nivel && !(pego && n == 1)},
            'p': {'tipo': 'item', 'id': 'velas_retro', 'pego': false, 'pode': premium && n <= nivel},
          }
      ],
    };

class _ApiFalsa extends Api {
  _ApiFalsa() : super(tokenAtual: () => null);
  final pedidos = <String>[];
  Map<String, dynamic> tela = _passe();
  @override
  Future<Map<String, dynamic>> get(String caminho) async => tela;
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    pedidos.add(caminho);
    return {'tipo': 'ts', 'valor': 200, 'passe': _passe(pego: true)};
  }
}

/// Os brilhos do Pass não param: espera um tempo em vez de esperar tudo parar.
Future<void> passa(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('mostra o nível, pega prêmio grátis e ativa o premium', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: PasseTela(api: api, comprar: () async => _passe(premium: true))));
    await passa(t);
    expect(find.descendant(of: find.byKey(const Key('passe_nivel')), matching: find.text('2')), findsWidgets);
    await t.tap(find.byKey(const Key('passe_g_1')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 3200));
    await t.pump(const Duration(milliseconds: 100));
    expect(api.pedidos, ['/passe/resgatar']);
    expect(find.text('+200 T\$'), findsOneWidget);
    await t.tap(find.byKey(const Key('revelacao_ok')));
    await passa(t);
    await t.tap(find.byKey(const Key('passe_premium')));
    await passa(t);
    expect(find.byKey(const Key('passe_jaqueta')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('passe_confirmar')));            // deitado, a janela rola até o botão
    await passa(t);
    await t.tap(find.byKey(const Key('passe_confirmar')));
    await passa(t);
    expect(find.text('PREMIUM ATIVADO!'), findsWidgets);
    expect(find.textContaining('2 prêmios premium já estão esperando você.'), findsOneWidget);
    await t.tap(find.byKey(const Key('passe_festa_ok')));
    await passa(t);
    expect(find.text('PASSE PREMIUM ATIVO'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('o Pass é vendido em reais, não em TC; enquanto a venda não abre, só avisa', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: PasseTela(api: api)));
    await passa(t);
    expect(find.text('R\$ 19,90'), findsWidgets);
    await t.tap(find.byKey(const Key('passe_premium')));
    await passa(t);
    expect(find.byKey(const Key('passe_em_breve')), findsOneWidget);
    expect(find.byKey(const Key('passe_confirmar')), findsNothing);
    await t.tap(find.byKey(const Key('passe_ver_trono'))); // o Trono de Ouro, que só vem com o Premium, abre em tela cheia
    await passa(t);
    expect(t.widget<PreviaComemoracao>(find.byType(PreviaComemoracao)).tipo, 'trono');
    await t.tap(find.byKey(const Key('previa_fechar')));
    await passa(t);
    expect(find.byType(PreviaComemoracao), findsNothing);
    await t.tap(find.byKey(const Key('passe_agora_nao')));
    await passa(t);
    expect(find.byKey(const Key('passe_em_breve')), findsNothing);
    expect(api.pedidos, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('abre no nível do jogador, avisa o que falta e mostra o prêmio do último nível', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final api = _ApiFalsa()..tela = _passe(nivel: 9, todosPegos: true);
    await t.pumpWidget(MaterialApp(home: PasseTela(api: api)));
    await passa(t);
    expect(find.byKey(const Key('passe_g_8')), findsOneWidget);
    expect(find.byKey(const Key('passe_g_1')), findsNothing);
    await t.tap(find.byKey(const Key('passe_g_10')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.descendant(of: find.byType(SnackBar), matching: find.text('T\$ 200')), findsOneWidget);
    expect(find.text('Chegue ao nível 10 do passe para ganhar.'), findsOneWidget);
    expect(api.pedidos, isEmpty);
    await t.tap(find.byKey(const Key('passe_premios_finais')));
    await passa(t);
    expect(find.byKey(const Key('passe_g_20')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cada prêmio aparece como é, com o nome, antes da compra', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final d = _passe();
    (d['linhas'] as List)[1]['p'] = {'tipo': 'fragmentos', 'valor': 10, 'nome': 'Martelo', 'setup': {'id': 'martelo', 'nome': 'Martelo'}, 'pego': false, 'pode': false};
    (d['linhas'] as List)[2]['g'] = {'tipo': 'fragmentos', 'valor': 5, 'pego': false, 'pode': false}; // servidor antigo: sem dizer qual
    await t.pumpWidget(MaterialApp(home: PasseTela(api: _ApiFalsa()..tela = d)));
    await passa(t);
    final peca = find.byKey(const Key('passe_p_2'));
    expect(t.widget<MonitorSetup>(find.descendant(of: peca, matching: find.byType(MonitorSetup))).s['id'], 'martelo');
    expect(find.descendant(of: peca, matching: find.text('Martelo')), findsWidgets);
    expect(find.descendant(of: peca, matching: find.text('x10')), findsWidgets);
    await t.tap(find.byKey(const Key('passe_premium')));
    await passa(t);
    await t.ensureVisible(find.byKey(const Key('passe_ver_premios')));
    await passa(t);
    await t.tap(find.byKey(const Key('passe_ver_premios')));
    await passa(t);
    expect(find.byKey(const Key('passe_todos')), findsOneWidget);
    expect(find.text('10x Martelo'), findsOneWidget);
    expect(find.text('Gráfico Retrô'), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cabe em tela baixa e em tela larga', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    for (final z in const [Size(320, 568), Size(360, 640), Size(800, 1200), Size(412, 915)]) {
      t.view.physicalSize = z;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: PasseTela(api: _ApiFalsa())));
      await passa(t);
      expect(t.takeException(), isNull, reason: '$z');
      expect(find.byKey(const Key('passe_premium')), findsOneWidget);
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('avatar aparece como ele é, com o nome, e apagado só depois de pego', (t) async {
    t.view.physicalSize = const Size(430, 1700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final a = _ApiFalsa();
    final linhas = a.tela['linhas'] as List;
    for (final (i, pego) in [(1, false), (2, true)]) {
      linhas[i]['p'] = {'tipo': 'avatar', 'nome': 'Corte $i', 'raridade': 'raro', 'pego': pego, 'pode': false, 'previa': {'tipo': 'avatar', 'campo': 'cabelo', 'peca': i == 1 ? 'short03' : 'long05'}};
    }
    await t.pumpWidget(MaterialApp(home: PasseTela(api: a)));
    await passa(t);
    Finder peca(String id) => find.byWidgetPredicate((w) => w is PreviaItem && w.p['peca'] == id);
    const apagado = ColorFilter.mode(Color(0x8C0A1626), BlendMode.srcATop);
    List<ColorFilter> filtros(String id) => [for (final w in t.widgetList<ColorFiltered>(find.ancestor(of: peca(id), matching: find.byType(ColorFiltered)))) w.colorFilter];
    expect(peca('short03'), findsOneWidget);
    expect(peca('long05'), findsOneWidget);
    expect(find.text('Corte 1'), findsWidgets);
    expect(filtros('short03'), isEmpty);
    expect(filtros('long05'), [apagado]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cenário aparece como paisagem, sem rosto na frente, no andar e no quadro do último nível', (t) async {
    t.view.physicalSize = const Size(430, 1700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final a = _ApiFalsa();
    final linhas = a.tela['linhas'] as List;
    for (final i in [1, linhas.length - 1]) {
      linhas[i]['p'] = {'tipo': 'avatar', 'nome': 'Mar calmo', 'raridade': 'lendario', 'pego': false, 'pode': false, 'previa': {'tipo': 'avatar', 'campo': 'cenario', 'peca': 'calmo'}};
    }
    await t.pumpWidget(MaterialApp(home: PasseTela(api: a)));
    await passa(t);
    final c = find.byKey(const Key('passe_cenario'));
    expect(c, findsAtLeastNWidgets(2));
    expect(find.descendant(of: c, matching: find.byType(PersonagemFigura)), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('passe_premios_finais')), matching: c), findsOneWidget);
    expect(find.text('Mar calmo'), findsAtLeastNWidgets(2));
    await t.pumpWidget(const SizedBox());
  });
}
