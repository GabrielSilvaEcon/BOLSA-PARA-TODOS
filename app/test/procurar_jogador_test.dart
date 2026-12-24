import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/procurar_jogador.dart';

import 'cla_test.dart' show ApiFalsa;

final _foto = Platform.environment['RES_FOTO'];

List<Map<String, dynamic>> _gente() => [
      {'h': 'h1', 'nome': 'Marina', 'usuario': 'marina', 'estado': null, 'avatar_img': 'pg:{"cabelo":"long10","cor_cabelo":"castanho"}'},
      {'h': 'h2', 'nome': 'Marcos', 'usuario': 'marcos.trader', 'estado': 'recebida', 'avatar_img': 'pg:{"cabelo":"short16"}'},
      {'h': 'h3', 'nome': 'Mariana', 'usuario': 'mari', 'estado': 'enviada', 'avatar_img': 'pg:{"cabelo":"long03","cor_cabelo":"preto","pele":"pele6"}'},
      {'h': 'h4', 'nome': 'Marcelo', 'usuario': 'marcelo', 'estado': 'amigos', 'avatar_img': 'pg:{"cabelo":"short04","oculos":"variant02"}'},
    ];

void main() {
  if (_foto != null) {
    // antes de tudo: um teste comum deixaria a lista de arquivos presa no relógio de mentira
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final f in ['Rubik', 'Barlow']) {
        final l = FontLoader(f);
        for (final a in m.listAssets().where((a) => a.toLowerCase().contains(f.toLowerCase()))) {
          l.addFont(rootBundle.load(a));
        }
        await l.load();
      }
      await PecasPersonagem.carregar();
    });
  }
  final chave = GlobalKey();
  Future<void> abre(WidgetTester t, ApiFalsa api, {Size tela = const Size(390, 845)}) async {
    t.view.physicalSize = tela * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
      key: chave,
      child: MaterialApp(debugShowCheckedModeBanner: false, home: MediaQuery(data: MediaQueryData(size: tela, disableAnimations: true), child: ProcurarJogadorTela(api: api))),
    ));
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> digita(WidgetTester t, String s) async {
    await t.enterText(find.byKey(const Key('pj_campo')), s);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 50));
  }

  testWidgets('só busca com 2 letras, e o X limpa', (t) async {
    final pedidos = <String>[];
    await abre(t, ApiFalsa({'GET /social/buscar?texto=mar': (_) => {'itens': _gente()}, 'GET /social/buscar?texto=m': (_) { pedidos.add('m'); return {'itens': <Map>[]}; }}));
    await digita(t, 'm');
    expect(pedidos, isEmpty);
    expect(find.textContaining('pelo menos 2 letras'), findsOneWidget);
    await digita(t, 'mar');
    expect(find.text('Marina'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('quer ser seu amigo'), findsOneWidget);
    expect(find.text('PEDIDO ENVIADO'), findsOneWidget);
    expect(find.text('AMIGO'), findsOneWidget);
    await t.tap(find.byKey(const Key('pj_limpar')));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('Marina'), findsNothing);
  });

  testWidgets('pedir e aceitar mudam o cartão na hora', (t) async {
    await abre(t, ApiFalsa({
      'GET /social/buscar?texto=mar': (_) => {'itens': _gente()},
      'POST /social/pedir': (d) => {'ok': true, 'resultado': (d as Map)['usuario'] == 'marcos.trader' ? 'aceito' : 'enviado', 'msg': 'ok'},
    }));
    await digita(t, 'mar');
    await t.tap(find.byKey(const Key('pj_pedir_h1')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('PEDIDO ENVIADO'), findsNWidgets(2));
    await t.tap(find.byKey(const Key('pj_pedir_h2')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('AMIGO'), findsNWidgets(2));
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('ninguém encontrado e queda do servidor', (t) async {
    var cai = true;
    await abre(t, ApiFalsa({'GET /social/buscar?texto=zz': (_) => cai ? throw Exception('fora do ar') : {'itens': <Map>[]}}));
    await digita(t, 'zz');
    expect(find.byKey(const Key('pj_tentar')), findsOneWidget);
    cai = false;
    await t.tap(find.byKey(const Key('pj_tentar')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Não achei ninguém'), findsOneWidget);
  });

  if (_foto == null) return;
  for (final (nome, texto, tela) in [('lista', 'mar', const Size(390, 845)), ('vazio', 'zz', const Size(390, 845)), ('inicio', '', const Size(390, 845)), ('curta', 'mar', const Size(360, 640))]) {
    testWidgets('foto $nome', (t) async {
      await abre(t, ApiFalsa({'GET /social/buscar?texto=mar': (_) => {'itens': _gente()}, 'GET /social/buscar?texto=zz': (_) => {'itens': <Map>[]}}), tela: tela);
      if (texto.isNotEmpty) await digita(t, texto);
      await t.runAsync(() async {
        for (var i = 0; i < 12; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 60));
          await t.pump(const Duration(milliseconds: 60));
        }
        final img = await (chave.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 3.0);
        File('$_foto/pj_$nome.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
      });
    });
  }
}
