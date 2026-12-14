import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/personagem/editor_personagem.dart';
import 'package:tickerhunters/personagem/personagem.dart';

import 'cla_test.dart' show ApiFalsa;

Map<String, dynamic> catalogo() => {
      'abas': [
        {'id': 'pele', 'nome': 'Pele', 'tipo': 'cor', 'itens': [
          {'id': 'pele3', 'nome': 'Média', 'cor': '#D9A27E', 'preco_tc': 0, 'disponivel': true, 'liberado': true},
          {'id': 'pele8', 'nome': 'Retinta', 'cor': '#4A2A18', 'preco_tc': 0, 'disponivel': true, 'liberado': true},
        ]},
        {'id': 'cabelo', 'nome': 'Cabelo', 'tipo': 'peca', 'itens': [
          {'id': 'short04', 'nome': 'Curto 4', 'preco_tc': 0, 'disponivel': true, 'liberado': true},
          {'id': 'long16', 'nome': 'Longo 16', 'preco_tc': 0, 'disponivel': true, 'liberado': true},
        ]},
        {'id': 'oculos', 'nome': 'Óculos', 'tipo': 'peca', 'itens': [
          {'id': 'nenhum', 'nome': 'Sem óculos', 'preco_tc': 0, 'disponivel': true, 'liberado': true},
          {'id': 'visor_neon', 'nome': 'Visor neon', 'preco_tc': 150, 'disponivel': true, 'liberado': false},
        ]},
      ],
    };

Future<void> montar(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(1080, 1920);
  t.view.devicePixelRatio = 2.6;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: w));
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(() {
    final j = jsonDecode(File('assets/personagem/adventurer.json').readAsStringSync()) as Map<String, dynamic>;
    PecasPersonagem.definir({for (final e in j.entries) e.key: (e.value as Map).cast<String, String>()});
  });

  testWidgets('editor: escolhe peças em tempo real, desfaz e confirma salvando só a configuração', (t) async {
    final api = ApiFalsa({
      'GET /perfil/personagem': (_) => {'catalogo': catalogo(), 'personagem': null, 'obrigatorio': true},
      'POST /perfil/personagem': (c) => {'personagem': c!['personagem'], 'obrigatorio': false},
    });
    var concluiu = false;
    await montar(t, EditorPersonagem(api: api, obrigatorio: true, aoConcluir: () => concluiu = true));
    expect(find.text('Crie seu personagem'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);              // primeiro acesso: não sai sem confirmar
    await t.tap(find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == const Color(0xFF4A2A18)));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Cabelo'));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('opcao_cabelo_long16')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byIcon(Icons.undo_rounded));                             // desfaz o cabelo
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const ValueKey('opcao_cabelo_long16')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Óculos'));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('opcao_oculos_visor_neon')));      // da Loja: bloqueada
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Confirmar meu avatar'));
    await t.pump(const Duration(milliseconds: 300));
    final corpo = api.corpos[api.chamadas.indexOf('POST /perfil/personagem')]!['personagem'] as Map;
    expect(corpo['pele'], 'pele8');
    expect(corpo['cabelo'], 'long16');
    expect(corpo['oculos'], 'nenhum');
    expect(concluiu, isTrue);
  });

  testWidgets('portão: conta nova vai ao editor; conta antiga segue direto', (t) async {
    final nova = ApiFalsa({'GET /perfil/personagem': (_) => {'catalogo': catalogo(), 'personagem': null, 'obrigatorio': true}});
    await montar(t, PortaoPersonagem(api: nova, child: const Text('JOGO')));
    expect(find.text('Crie seu personagem'), findsOneWidget);
    expect(find.text('JOGO'), findsNothing);
    final antiga = ApiFalsa({'GET /perfil/personagem': (_) => {'catalogo': catalogo(), 'personagem': null, 'obrigatorio': false}});
    await montar(t, PortaoPersonagem(key: const ValueKey('antiga'), api: antiga, child: const Text('JOGO')));
    expect(find.text('JOGO'), findsOneWidget);
  });

  testWidgets('prévias do personagem', (t) async {
    final dir = Directory('build/personagem')..createSync(recursive: true);
    final cfgs = [
      personagemPadrao,
      personagemDe({'pele': 'pele7', 'cabelo': 'long16', 'cor_cabelo': 'preto', 'oculos': 'variant01', 'detalhe': 'mustache', 'brinco': 'variant03'}),
      personagemDe({'pele': 'pele1', 'cabelo': 'short15', 'cor_cabelo': 'vermelho', 'boca': 'variant16', 'brinco': 'variant01'}),
      personagemDe({'pele': 'pele5', 'cabelo': 'long21', 'cor_cabelo': 'roxo', 'boca': 'variant05', 'olhos': 'variant24', 'chapeu': 'bandana', 'piercing': 'piercing'}),
      personagemDe({'cabelo': 'short03', 'chapeu': 'headset'}),
      personagemDe({'cabelo': 'short07', 'chapeu': 'coroa'}),
    ];
    final chave = GlobalKey();
    t.view.physicalSize = const Size(1600, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: chave,
        child: Container(
          color: const Color(0xFF071433),
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [for (final c in cfgs) PersonagemFigura(cfg: c, tamanho: 220)]),
          ]),
        ),
      ),
    ));
    await t.runAsync(() async {
      final img = await (chave.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('${dir.path}/previas.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
