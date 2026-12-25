import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/comprar_tela.dart';
import 'package:tickerhunters/personagem/personagem.dart';

const _epico = {'rotulo': 'Épico', 'cor': '#B06BFF'}, _raro = {'rotulo': 'Raro', 'cor': '#4DA3FF'}, _lendario = {'rotulo': 'Lendário', 'cor': '#FFB938'};
const _itens = <String, Map<String, dynamic>>{
  'vulcao': {'nome': 'Fundo Vulcão', 'kind': 'fundo_batalha', 'preco': 340, 'raridade': _epico, 'previa': {'tipo': 'fundo', 'img': 'fbat_vulcao'}},
  'arena': {'nome': 'Fundo Arena Touro vs Urso', 'kind': 'fundo_batalha', 'preco': 600, 'raridade': _lendario, 'previa': {'tipo': 'fundo', 'img': 'fbat_arena'}},
  'cidade': {'nome': 'Fundo Cidade à Noite', 'kind': 'fundo_batalha', 'preco': 140, 'raridade': _raro, 'previa': {'tipo': 'fundo', 'img': 'fbat_cidade'}},
  'espaco': {'nome': 'Fundo Espaço', 'kind': 'fundo_batalha', 'preco': 160, 'raridade': _raro, 'previa': {'tipo': 'fundo', 'img': 'fbat_espaco'}},
  'wall': {'nome': 'Fundo Wall Street', 'kind': 'fundo_batalha', 'preco': 300, 'raridade': _epico, 'previa': {'tipo': 'fundo', 'img': 'fbat_wallstreet'}},
  'neon': {'nome': 'Candles Neon', 'kind': 'velas', 'preco': 120, 'raridade': _raro, 'previa': {'tipo': 'velas', 'alta': '#00E5FF', 'baixa': '#FF3DCB'}},
  'mexico': {'nome': 'México', 'kind': 'avatar', 'preco': 250, 'raridade': _epico, 'previa': {'tipo': 'avatar', 'campo': 'cenario', 'peca': 'mexico'}},
  'combo': {
    'nome': 'Magnata', 'kind': 'combo', 'preco': 565, 'raridade': {'rotulo': 'Combo -30%', 'cor': '#D98E1F'},
    'itens': [
      {'nome': 'Cartola', 'kind': 'avatar', 'previa': {'tipo': 'avatar', 'campo': 'chapeu', 'peca': 'cartola'}},
      {'nome': 'Monóculo', 'kind': 'avatar', 'previa': {'tipo': 'avatar', 'campo': 'oculos', 'peca': 'oc_monoculo'}},
      {'nome': 'Fundo Wall Street', 'kind': 'fundo_batalha', 'previa': {'tipo': 'fundo', 'img': 'fbat_wallstreet'}},
      {'nome': 'Candles Ouro e Roxo', 'kind': 'velas', 'previa': {'tipo': 'velas', 'alta': '#FFC93C', 'baixa': '#9B5DE5'}},
    ],
  },
  'peca': {'nome': 'Cartola', 'kind': 'avatar', 'preco': 5000, 'raridade': _epico, 'previa': {'tipo': 'avatar', 'campo': 'chapeu', 'peca': 'cartola'}},
};

void main() {
  bool? resposta;
  Future<void> abre(WidgetTester t, Map<String, dynamic> it, {int saldo = 1250, Size z = const Size(390, 845)}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = z;
    addTearDown(t.view.reset);
    resposta = null;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () async => resposta = await confirmarCompra(c, it, saldo), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
  }

  Future<void> toca(WidgetTester t, String k) async {
    await t.tap(find.byKey(Key(k)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  testWidgets('mostra o item e as contas, e só confirma no botão verde', (t) async {
    await abre(t, _itens['vulcao']!);
    expect(find.text('VULCÃO'), findsWidgets);
    expect(find.text('ÉPICO'), findsOneWidget);
    expect(find.text('Fundo de batalha'), findsOneWidget);
    expect(find.text('1.250'), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('comprar_resto'))).data, '910');
    await toca(t, 'comprar_sim');
    expect(resposta, isTrue);
    expect(find.byType(ComprarTela), findsNothing);
  });

  testWidgets('"Agora não" e o X não compram', (t) async {
    for (final k in const ['comprar_nao', 'comprar_fechar']) {
      await abre(t, _itens['vulcao']!);
      await toca(t, k);
      expect(resposta, isFalse, reason: k);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('sem saldo: diz quanto falta e o botão não compra; saldo exato compra', (t) async {
    await abre(t, _itens['vulcao']!, saldo: 250);
    expect(find.text('Faltam'), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('comprar_resto'))).data, '90');
    await toca(t, 'comprar_sim');
    expect(resposta, isNull);
    expect(find.byType(ComprarTela), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await abre(t, _itens['vulcao']!, saldo: 340);
    expect(t.widget<Text>(find.byKey(const Key('comprar_resto'))).data, '0');
    await toca(t, 'comprar_sim');
    expect(resposta, isTrue);
  });

  testWidgets('todo tipo de item cabe em qualquer tela', (t) async {
    await t.runAsync(PecasPersonagem.carregar);
    for (final z in const [Size(320, 568), Size(390, 845), Size(800, 1280), Size(845, 390)]) {
      for (final it in [..._itens.values, <String, dynamic>{'nome': 'Sem nada'}]) {
        await abre(t, it, z: z);
        expect(t.takeException(), isNull, reason: '$z $it');
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  // RES_FOTO=pasta: fotos para comparar com a arte
  final dir = Platform.environment['RES_FOTO'];
  if (dir != null) {
    setUpAll(() async {
      final l = FontLoader('Barlow');
      for (final a in (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets().where((a) => a.toLowerCase().contains('barlow'))) {
        l.addFont(rootBundle.load(a));
      }
      await l.load();
    });
    for (final (n, z) in [for (final n in _itens.keys) (n, const Size(390, 845)), ('vulcao', const Size(390, 693)), ('vulcao', const Size(800, 1100))]) {
      testWidgets('foto $n $z', (t) async {
        t.view.physicalSize = z * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final k = GlobalKey();
        await t.runAsync(() async {
          await PecasPersonagem.carregar();
          await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: ComprarTela(item: _itens[n]!, saldo: 1250, personagem: const {'cabelo': 'short04', 'corCabelo': '6a4e35'}))));
          for (var i = 0; i < 12; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            await t.pump(const Duration(milliseconds: 90));
          }
          final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 2.0);
          File('$dir/cp_${n}_${z.width.toInt()}x${z.height.toInt()}.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
        });
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
