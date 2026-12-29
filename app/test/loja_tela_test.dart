import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/comemoracao.dart';
import 'package:tickerhunters/comprar_tela.dart';
import 'package:tickerhunters/item_palco.dart';
import 'package:tickerhunters/loja.dart';
import 'package:tickerhunters/loja_extrato.dart';
import 'package:tickerhunters/mesa/golpe_especial.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/som.dart';

import 'cla_test.dart' show ApiFalsa;

const _epico = {'rotulo': 'Épico', 'cor': '#B06BFF'}, _raro = {'rotulo': 'Raro', 'cor': '#4DA3FF'};
Map<String, dynamic> _item(String id, String nome, String kind, int preco, Map previa, {bool tem = false, bool uso = false, Map r = _raro}) =>
    {'id': id, 'nome': nome, 'kind': kind, 'preco': preco, 'raridade': r, 'previa': previa, 'status': {'tem': tem}, 'equipavel': true, 'em_uso': uso};

const _neon = {'tipo': 'velas', 'alta': '#00E5FF', 'baixa': '#FF3DCB'}, _cartola = {'tipo': 'avatar', 'campo': 'chapeu', 'peca': 'cartola'}, _touro = {'tipo': 'avatar', 'campo': 'cenario', 'peca': 'touro'}, _vulcao = {'tipo': 'fundo', 'img': 'fbat_vulcao'};

Map<String, dynamic> _loja({int saldo = 1250, bool combos = true, bool comprou = false}) => {
      'saldo': saldo,
      'itens': [
        _item('fbat_cidade', 'Fundo Aurora', 'fundo_batalha', 140, const {'tipo': 'fundo', 'img': 'fbat_cidade'}, tem: true, uso: true),
        _item('fbat_vulcao', 'Fundo Vulcão', 'fundo_batalha', 340, _vulcao, r: _epico, tem: comprou),
        _item('velas_neon', 'Candles Neon', 'velas', 120, _neon),
        _item('av_cor_cabelo_azul', 'Azul', 'avatar', 100, const {'tipo': 'avatar', 'campo': 'cor_cabelo', 'peca': 'azul'}),
        _item('av_chapeu_cartola', 'Cartola', 'avatar', 250, _cartola),
        _item('av_cenario_touro', 'Touro dourado', 'avatar', 250, _touro),
      ],
      if (combos)
        'combos': [
          {
            'id': 'combo_touro',
            'nome': 'Touro em Fúria',
            'kind': 'combo',
            'preco': 590,
            'de': 840,
            'raridade': {'rotulo': 'Combo -30%', 'cor': '#D98E1F'},
            'itens': [
              {'id': 'av_cenario_touro', 'nome': 'Touro dourado', 'kind': 'avatar', 'previa': _touro, 'tem': false},
              {'id': 'av_chapeu_cartola', 'nome': 'Cartola', 'kind': 'avatar', 'previa': _cartola, 'tem': false},
              {'id': 'fbat_vulcao', 'nome': 'Fundo Vulcão', 'kind': 'fundo_batalha', 'previa': _vulcao, 'tem': false},
            ],
          },
        ],
      'passe': {'premium': false, 'reais': '19,90'},
      'pacotes': [
        {'tc': 120, 'reais': '4,90'},
        {'tc': 600, 'reais': '19,90'},
        {'tc': 1300, 'reais': '39,90'},
      ],
      'totais': {'recebido': 1610, 'usado': 360},
      'compras': [],
      'historico': [
        {'descricao': 'Vídeo assistido', 'delta': 3, 'quando': '24/12 15:10', 'estado': 'Confirmada', 'saldo_apos': 1250},
      ],
    };

void main() {
  setUpAll(PecasPersonagem.carregar);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Som.ligado.value = false;
  });

  Future<void> abre(WidgetTester t, ApiFalsa api, {Size z = const Size(390, 780), double topo = 0}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = z;
    t.view.padding = FakeViewPadding(top: topo);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: LojaTela(api: api))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  Future<void> toca(WidgetTester t, String k) async {
    await t.tap(find.byKey(Key(k)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
  }

  /// Rola a loja até a peça e toca nela.
  Future<void> abreItem(WidgetTester t, String k) async {
    if (find.byKey(Key(k)).evaluate().isEmpty) await t.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: find.descendant(of: find.byKey(const Key('loja_lista')), matching: find.byType(Scrollable)).first);
    await t.ensureVisible(find.byKey(Key(k)));
    await t.pump(const Duration(milliseconds: 300));
    await toca(t, k);
  }

  String tipoNoPalco(WidgetTester t) => '${t.widget<ItemPalco>(find.descendant(of: find.byKey(const Key('loja_palco')), matching: find.byType(ItemPalco))).item['id']}';
  Future<void> fim(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('a loja é uma lista de seções; tocar abre a peça no palco, e as setas passam pelas outras', (t) async {
    await abre(t, ApiFalsa({'GET /loja': (_) => _loja()}));
    expect(find.text('1.250'), findsOneWidget);
    expect(find.text('COMBOS'), findsOneWidget);
    expect(find.text('-30%'), findsOneWidget);
    expect(find.text('840'), findsOneWidget);
    expect(find.byKey(const Key('loja_palco')), findsNothing);
    await toca(t, 'loja_combos');
    expect(tipoNoPalco(t), 'combo_touro');
    expect(find.text('COMBO · 3 ITENS'), findsOneWidget);
    expect(find.text('leve tudo com 30% de desconto'), findsOneWidget);
    await toca(t, 'loja_placa');
    expect(find.text('Cenário do perfil'), findsOneWidget);
    expect(find.text('Chapéu do avatar'), findsOneWidget);
    await t.tap(find.text('ENTENDI').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    await toca(t, 'loja_fechar');
    expect(find.byKey(const Key('loja_palco')), findsNothing);
    await abreItem(t, 'loja_item_fbat_cidade');
    expect(tipoNoPalco(t), 'fbat_cidade');
    expect(find.text('TIRAR'), findsOneWidget);
    await toca(t, 'loja_depois');
    expect(tipoNoPalco(t), 'fbat_vulcao');
    expect(find.text('COMPRAR'), findsOneWidget);
    await toca(t, 'loja_antes');
    expect(tipoNoPalco(t), 'fbat_cidade');
    await toca(t, 'palco_item_fbat_vulcao');
    expect(tipoNoPalco(t), 'fbat_vulcao');
    await toca(t, 'loja_fechar');
    await abreItem(t, 'loja_item_av_chapeu_cartola');
    expect(tipoNoPalco(t), 'av_chapeu_cartola');
    bool vestido() => t.widgetList<ItemPalco>(find.descendant(of: find.byKey(const Key('loja_palco')), matching: find.byType(ItemPalco))).last.vestido;
    expect(vestido(), isFalse); // o item aparece sozinho; TESTAR mostra no avatar
    await toca(t, 'loja_testar');
    expect(vestido(), isTrue);
    await toca(t, 'loja_fechar');
    await abreItem(t, 'loja_item_av_cenario_touro');
    expect(tipoNoPalco(t), 'av_cenario_touro');
    await fim(t);
  });

  testWidgets('cada seção mostra 3 peças; VER TODOS abre a estante com o resto', (t) async {
    final d = _loja();
    d['itens'] = [...d['itens'] as List, for (var i = 0; i < 3; i++) _item('velas_x$i', 'Cor $i', 'velas', 300 + i, _neon)];
    await abre(t, ApiFalsa({'GET /loja': (_) => d}));
    await t.scrollUntilVisible(find.byKey(const Key('loja_todos_velas')), 200, scrollable: find.descendant(of: find.byKey(const Key('loja_lista')), matching: find.byType(Scrollable)).first);
    expect(find.text('VER TODOS (4)'), findsOneWidget);
    expect(find.byKey(const Key('loja_item_velas_x2')), findsNothing);
    expect(find.byKey(const Key('loja_todos_fundo_batalha')), findsNothing); // só 2: já estão todos à vista
    await abreItem(t, 'loja_todos_velas');
    expect(find.byKey(const Key('palco_item_velas_x2')), findsOneWidget);
    await fim(t);
  });

  testWidgets('comprar um item: confirma, cobra uma vez e o item fica no palco para usar', (t) async {
    final api = ApiFalsa({});
    var comprou = false;
    api.rotas.addAll({
      'GET /loja': (_) => _loja(saldo: comprou ? 910 : 1250, comprou: comprou),
      'POST /loja/comprar': (c) {
        comprou = true;
        return {'ok': true};
      },
      'POST /loja/equipar': (_) => {'ok': true},
    });
    await abre(t, api);
    await abreItem(t, 'loja_item_fbat_vulcao');
    await toca(t, 'loja_botao');
    expect(find.byType(ComprarTela), findsOneWidget);
    await toca(t, 'comprar_nao');
    expect(comprou, isFalse);
    await toca(t, 'loja_botao');
    await toca(t, 'comprar_sim');
    expect(comprou, isTrue);
    expect(api.chamadas.where((c) => c == 'POST /loja/comprar').length, 1);
    expect(find.text('910'), findsWidgets); // no palco e no topo da loja
    expect(tipoNoPalco(t), 'fbat_vulcao');
    expect(find.text('USAR'), findsOneWidget);
    await toca(t, 'loja_botao');
    expect(api.chamadas, contains('POST /loja/equipar'));
    await fim(t);
  });

  testWidgets('comprar um combo e usar tudo de uma vez', (t) async {
    final api = ApiFalsa({});
    var comprou = false;
    api.rotas.addAll({
      'GET /loja': (_) => _loja(combos: !comprou),
      'POST /loja/combo': (_) {
        comprou = true;
        return {'ok': true};
      },
      'POST /loja/equipar': (_) => {'ok': true},
    });
    await abre(t, api);
    await toca(t, 'loja_combos');
    await toca(t, 'loja_botao');
    await toca(t, 'comprar_sim');
    expect(comprou, isTrue);
    expect(find.text('USAR TUDO'), findsWidgets);
    await t.tap(find.text('USAR TUDO').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    expect(api.chamadas.where((c) => c == 'POST /loja/equipar').length, 3);
    expect(find.text('COMBOS'), findsNothing); // sem combo para completar, a seção some
    await fim(t);
  });

  testWidgets('sem saldo não compra; pacotes em dinheiro só avisam', (t) async {
    final api = ApiFalsa({'GET /loja': (_) => _loja(saldo: 500)});
    await abre(t, api);
    await toca(t, 'loja_combos');
    expect(find.descendant(of: find.byKey(const Key('loja_botao')), matching: find.text('590')), findsOneWidget); // o preço continua à vista
    expect(find.text('faltam 90 TC'), findsOneWidget);
    await toca(t, 'loja_botao');
    expect(find.byType(ComprarTela), findsNothing);
    expect(find.text('Faltam 90 TC para este item.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(seconds: 1)); // o aviso sai da frente
    await toca(t, 'loja_fechar');
    await abreItem(t, 'loja_pacote_0');
    expect(find.text('Os pacotes de TC chegam em breve.'), findsWidgets);
    expect(api.chamadas.where((c) => c.startsWith('POST')), isEmpty);
    await fim(t);
  });

  testWidgets('golpe: mostra no palco e toca em tela cheia com o avatar da pessoa', (t) async {
    final d = _loja();
    (d['itens'] as List).add(_item('golpe_touro', 'Investida do Touro', 'golpe', 450, const {'tipo': 'golpe', 'golpe': 'touro'}, r: _epico));
    await abre(t, ApiFalsa({'GET /loja': (_) => d}));
    await abreItem(t, 'loja_item_golpe_touro');
    expect(tipoNoPalco(t), 'golpe_touro');
    expect(find.text('Animação ao ativar um setup'), findsOneWidget);
    await toca(t, 'loja_ver_animacao');
    expect(t.widget<GolpeEspecial>(find.byType(GolpeEspecial)).golpe, 'touro');
    expect(find.text('É isto que o adversário vê'), findsOneWidget);
    for (var i = 0; i < 9; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.byType(GolpeEspecial), findsNothing); // fecha sozinho
    await toca(t, 'loja_ver_animacao');
    await toca(t, 'previa_fechar');
    expect(find.byType(GolpeEspecial), findsNothing);
    await fim(t);
  });

  testWidgets('comemoração: se mexe no pedestal, fica parada na estante e abre em tela cheia', (t) async {
    final d = _loja();
    (d['itens'] as List).add(_item('com_estatua', 'Estátua de Ouro', 'comemoracao', 600, const {'tipo': 'comemoracao', 'comemoracao': 'estatua'}, r: _epico));
    await abre(t, ApiFalsa({'GET /loja': (_) => d}));
    await abreItem(t, 'loja_item_com_estatua');
    expect(tipoNoPalco(t), 'com_estatua');
    expect(find.text('Comemoração ao vencer'), findsOneWidget);
    expect([for (final c in t.widgetList<ComemoracaoCapa>(find.byType(ComemoracaoCapa))) c.viva].where((v) => v), [true]); // só a do pedestal se mexe
    await toca(t, 'loja_ver_animacao');
    expect(t.widget<PreviaComemoracao>(find.byType(PreviaComemoracao)).tipo, 'estatua');
    expect(t.takeException(), isNull);
    await toca(t, 'previa_fechar');
    expect(find.byType(PreviaComemoracao), findsNothing);
    await fim(t);
  });

  testWidgets('extrato mostra os movimentos', (t) async {
    await abre(t, ApiFalsa({'GET /loja': (_) => _loja()}));
    await abreItem(t, 'loja_extrato');
    expect(find.byType(LojaExtratoTela), findsOneWidget);
    expect(find.text('Vídeo assistido'), findsOneWidget);
    await toca(t, 'extrato_fechar');
    expect(find.byType(LojaExtratoTela), findsNothing);
    await fim(t);
  });

  test('extrato: o dia de cada movimento', () {
    final agora = DateTime.utc(2027, 1, 1, 9);
    expect([for (final q in ['01/01 08:12', '31/12 21:10', '22/12 19:42', '', null, '9/99 x']) diaDoExtrato(q, agora)], ['HOJE', 'ONTEM', '22 DE DEZEMBRO', 'ANTES', 'ANTES', 'ANTES']);
  });

  testWidgets('extrato: separa por dia, filtra ganhos e compras e mostra a figura do item', (t) async {
    Map h(String d, String q, int v, [Map? item]) => {'descricao': d, 'quando': q, 'delta': v, 'saldo_apos': 1250, 'estado': 'Confirmada', 'item': item};
    final dados = {
      'saldo': 1250,
      'totais': {'recebido': 1610, 'usado': 360},
      'historico': [
        h('Vídeo premiado', '25/12 08:12', 3),
        h('Compra: Cartola', '24/12 21:10', -150, {'kind': 'avatar', 'previa': _cartola}),
        h('Compra: Fundo Vulcão', '24/12 20:00', -340, {'kind': 'fundo_batalha', 'previa': _vulcao}),
        h('Baú de troféus: T\$ 500', '24/12 19:00', 0),
      ],
    };
    for (final z in const [Size(390, 844), Size(320, 520), Size(800, 1180), Size(845, 330)]) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = z;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: LojaExtratoTela(dados: dados, agora: DateTime.utc(2026, 12, 25, 9))));
      await t.pump();
      expect(t.takeException(), isNull, reason: '$z');
      expect(find.text('HOJE'), findsOneWidget);
    }
    t.view.physicalSize = const Size(390, 844);
    await t.pump();
    expect(find.text('ONTEM'), findsOneWidget);
    expect(find.text('Vídeo assistido'), findsOneWidget);
    expect(find.text('Cartola'), findsOneWidget); // sem o "Compra:"
    expect(find.textContaining('T\$'), findsNothing); // o que não mexeu no TC não é do extrato
    expect(find.byType(PecaSozinha), findsOneWidget);
    await toca(t, 'extrato_filtro_1');
    expect(find.text('Cartola'), findsNothing);
    expect(find.text('Vídeo assistido'), findsOneWidget);
    await toca(t, 'extrato_filtro_2');
    expect(find.text('Cartola'), findsOneWidget);
    expect(find.text('Vídeo assistido'), findsNothing);
    await t.pumpWidget(const MaterialApp(key: Key('v'), home: LojaExtratoTela(dados: {'saldo': 0})));
    expect(find.byKey(const Key('extrato_vazio')), findsOneWidget);
  });

  testWidgets('servidor antigo (sem combos) e qualquer tamanho de tela', (t) async {
    for (final (z, topo) in const [(Size(320, 520), 0.0), (Size(390, 760), 47.0), (Size(360, 820), 30.0), (Size(800, 1180), 24.0), (Size(845, 330), 0.0)]) {
      for (final d in [_loja(), _loja(combos: false), <String, dynamic>{'saldo': 0}]) {
        await abre(t, ApiFalsa({'GET /loja': (_) => d}), z: z, topo: topo);
        expect(t.takeException(), isNull, reason: '$z');
        await fim(t);
      }
    }
  });

  // RES_FOTO=pasta LOJA_JSON=arquivo: fotos para comparar com a arte
  final dir = Platform.environment['RES_FOTO'];
  if (dir != null) {
    setUpAll(() async {
      final l = FontLoader('Barlow');
      for (final a in (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets().where((a) => a.toLowerCase().contains('barlow'))) {
        l.addFont(rootBundle.load(a));
      }
      await l.load();
      final icones = File('/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (icones.existsSync()) await (FontLoader('MaterialIcons')..addFont(icones.readAsBytes().then((b) => b.buffer.asByteData()))).load();
    });
    final json = Platform.environment['LOJA_JSON'];
    final d = json == null ? _loja() : jsonDecode(File(json).readAsStringSync()) as Map<String, dynamic>;
    for (final (nome, toques, z, topo) in const [
      ('loja', <String>[], Size(390, 793), 47.0),
      ('combo', ['loja_combos'], Size(390, 793), 0.0),
      ('tablet', <String>[], Size(800, 1180), 24.0),
      ('extrato', ['loja_extrato'], Size(390, 844), 47.0),
    ]) {
      testWidgets('foto $nome', (t) async {
        t.view.physicalSize = z * 2;
        t.view.devicePixelRatio = 2;
        t.view.padding = FakeViewPadding(top: topo * 2);
        addTearDown(t.view.reset);
        final k = GlobalKey();
        await t.runAsync(() async {
          await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: Scaffold(body: LojaTela(api: ApiFalsa({'GET /loja': (_) => d}))))));
          Future<void> roda(int n) async {
            for (var i = 0; i < n; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 40));
              await t.pump(const Duration(milliseconds: 90));
            }
          }

          await roda(8);
          for (final q in toques) {
            await t.tap(find.byKey(Key(q)));
            await roda(5);
          }
          await roda(8);
          final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 2.0);
          File('$dir/lj_$nome.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
        });
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }
  }
}
