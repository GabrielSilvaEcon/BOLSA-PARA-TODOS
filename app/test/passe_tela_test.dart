import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/previa_item.dart';
import 'package:tickerhunters/comemoracao.dart';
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

  testWidgets('avatar aparece na sombra da peça que vai sair e, depois de pego, como ela é', (t) async {
    t.view.physicalSize = const Size(430, 1700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final a = _ApiFalsa();
    final linhas = a.tela['linhas'] as List;
    for (final (i, pego) in [(1, false), (2, true)]) {
      linhas[i]['p'] = {'tipo': 'avatar', 'raridade': 'raro', 'pego': pego, 'pode': false, 'previa': {'tipo': 'avatar', 'campo': 'cabelo', 'peca': i == 1 ? 'short03' : 'long05'}};
    }
    await t.pumpWidget(MaterialApp(home: PasseTela(api: a)));
    await passa(t);
    Finder peca(String id) => find.byWidgetPredicate((w) => w is PreviaItem && w.p['peca'] == id);
    // já pego fica só apagado, como todo prêmio resgatado; por pegar fica na sombra
    const apagado = ColorFilter.mode(Color(0x8C0A1626), BlendMode.srcATop);
    List<ColorFilter> filtros(String id) => [for (final w in t.widgetList<ColorFiltered>(find.ancestor(of: peca(id), matching: find.byType(ColorFiltered)))) w.colorFilter];
    expect(peca('short03'), findsOneWidget);
    expect(peca('long05'), findsOneWidget);
    expect(find.text('AVATAR'), findsWidgets);
    expect(filtros('short03'), isNot(contains(apagado)));
    expect(filtros('short03'), hasLength(1));
    expect(filtros('long05'), [apagado]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cenário aparece como paisagem escura, sem rosto na frente, no andar e no quadro do último nível', (t) async {
    t.view.physicalSize = const Size(430, 1700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final a = _ApiFalsa();
    final linhas = a.tela['linhas'] as List;
    for (final i in [1, linhas.length - 1]) {
      linhas[i]['p'] = {'tipo': 'avatar', 'raridade': 'lendario', 'pego': false, 'pode': false, 'previa': {'tipo': 'avatar', 'campo': 'cenario', 'peca': 'calmo'}};
    }
    await t.pumpWidget(MaterialApp(home: PasseTela(api: a)));
    await passa(t);
    final c = find.byKey(const Key('passe_cenario'));
    expect(c, findsAtLeastNWidgets(2));
    expect(find.descendant(of: c, matching: find.byType(PersonagemFigura)), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('passe_premios_finais')), matching: c), findsOneWidget);
    expect(find.text('CENÁRIO'), findsAtLeastNWidgets(2));
    await t.pumpWidget(const SizedBox());
  });
}
