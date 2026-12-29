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

Map<String, dynamic> _colecao() => {
      'abas': [
        {'id': 'cenario', 'grupos': [{'nome': 'Mercado', 'itens': [
          {'id': 'av_cenario_touro', 'nome': 'Touro dourado', 'kind': 'avatar', 'preco': 250, 'tem': false, 'raridade': {'rotulo': 'Épico', 'cor': '#B184F2'}, 'previa': {'tipo': 'avatar', 'campo': 'cenario', 'peca': 'touro'}},
        ]}]},
        {'id': 'avatar', 'grupos': [{'nome': 'Rosto', 'itens': [
          {'id': 'av_oculos_visor_neon', 'nome': 'Visor neon', 'kind': 'avatar', 'preco': 150, 'tem': false, 'raridade': {'rotulo': 'Raro', 'cor': '#4DA3FF'}, 'previa': {'tipo': 'avatar', 'campo': 'oculos', 'peca': 'visor_neon'}},
        ]}]},
      ],
      'saldo': 300,
    };

Future<void> passar(WidgetTester t) async {
  for (var i = 0; i < 9; i++) {
    await t.pump(const Duration(milliseconds: 100)); // a janela de compra tem luzes que não param: nada de pumpAndSettle
  }
}

void main() {
  setUpAll(() {
    final j = jsonDecode(File('assets/personagem/adventurer.json').readAsStringSync()) as Map<String, dynamic>;
    PecasPersonagem.definir({for (final e in j.entries) e.key: (e.value as Map).cast<String, String>()});
  });

  testWidgets('editor: escolhe peças em tempo real, desfaz e confirma salvando só a configuração', (t) async {
    final api = ApiFalsa({
      'GET /perfil/personagem': (_) => {'catalogo': catalogo(), 'personagem': null, 'obrigatorio': true},
      'GET /colecao': (_) => _colecao(),
      'POST /loja/comprar': (_) => {'ok': true},
      'POST /perfil/personagem': (c) => {'personagem': c!['personagem'], 'obrigatorio': false},
    });
    var concluiu = false;
    await montar(t, EditorPersonagem(api: api, obrigatorio: true, aoConcluir: () => concluiu = true));
    expect(find.text('CRIE SEU AVATAR'), findsWidgets);
    expect(find.byKey(const Key('editor_voltar')), findsNothing);              // primeiro acesso: não sai sem confirmar
    await t.tap(find.byKey(const ValueKey('aba_pele')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('opcao_pele_pele8')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const ValueKey('aba_cabelo')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('opcao_cabelo_long16')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('editor_desfazer')));                             // desfaz o cabelo
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const ValueKey('opcao_cabelo_long16')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const ValueKey('aba_oculos')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('opcao_oculos_visor_neon')));      // da Loja: compra ali mesmo e já veste
    await passar(t);
    await t.tap(find.byKey(const Key('comprar_sim')));
    await passar(t);
    expect(api.corpos[api.chamadas.indexOf('POST /loja/comprar')]!['pid'], 'av_oculos_visor_neon');
    await t.tap(find.byKey(const Key('editor_salvar')));
    await t.pump(const Duration(milliseconds: 300));
    final corpo = api.corpos[api.chamadas.indexOf('POST /perfil/personagem')]!['personagem'] as Map;
    expect(corpo['pele'], 'pele8');
    expect(corpo['cabelo'], 'long16');
    expect(corpo['oculos'], 'visor_neon');
    expect(concluiu, isTrue);
  });

  testWidgets('editor: sortear usa só peças liberadas e dá para desfazer', (t) async {
    final api = ApiFalsa({
      'GET /perfil/personagem': (_) => {'catalogo': catalogo(), 'personagem': {...personagemPadrao, 'boca': 'variant05'}},
      'POST /perfil/personagem': (c) => {'personagem': c!['personagem']},
    });
    await montar(t, Builder(builder: (_) => EditorPersonagem(api: api, aoConcluir: () {})));
    for (var i = 0; i < 25; i++) {
      await t.tap(find.byKey(const Key('editor_sortear')));
      await t.pump(const Duration(milliseconds: 700));
      await t.tap(find.byKey(const Key('editor_salvar')));
      await t.pump(const Duration(milliseconds: 300));
      final c = api.corpos.last!['personagem'] as Map;
      expect(c['oculos'], 'nenhum'); // o visor é pago
      expect(c['boca'], 'variant05'); // campo que o servidor não mandou fica como está
      expect(['pele3', 'pele8'], contains(c['pele']));
    }
    for (var i = 0; i < 25; i++) {
      await t.tap(find.byKey(const Key('editor_desfazer')));
      await t.pump(const Duration(milliseconds: 250));
    }
    await t.tap(find.byKey(const Key('editor_salvar')));
    await t.pump(const Duration(milliseconds: 300));
    expect(api.corpos.last!['personagem'], {...personagemPadrao, 'boca': 'variant05'});
  });

  test('fundo do círculo: automático clareia nas peles escuras e a escolha da pessoa vale', () {
    expect(fundoDe(personagemPadrao), isNull);
    expect(fundoDe(personagemDe({'pele': 'pele8'}))![1], const Color(0xFF7CC8F5));
    expect(fundoDe(personagemDe({'pele': 'pele8', 'fundo': 'noite'}))![1], const Color(0xFF1C3A66));
  });

  test('barba, óculos e brincos desenhados para o jogo entram no rosto', () {
    final p = PecasPersonagem.prontas!;
    final svg = svgPersonagem(personagemDe({'barba': 'barba_fino', 'oculos': 'oc_pixel', 'brinco': 'br_raio', 'detalhe': 'det_suor'}), p);
    for (final id in ['oc_pixel', 'br_raio', 'det_suor']) {
      expect(svg, contains(p['loja']![id]!));
    }
    expect(svg.indexOf(p['loja']!['barba_fino']!.split('{{').first), inInclusiveRange(1, svg.indexOf(p['loja']!['oc_pixel']!)));
  });

  testWidgets('peça de liga: a arte vai atrás e na frente da cabeça, o cabelo não vaza e o círculo mostra a peça inteira', (t) async {
    final p = PecasPersonagem.prontas!;
    const ids = {'liga_sardinha', 'liga_atum', 'liga_espada', 'liga_tubarao', 'liga_orca', 'liga_baleia'};
    expect(p['liga_lugar']!.keys.toSet(), ids);
    expect(p['liga_busto']!.keys.toSet(), ids);
    for (final id in ids) {
      final cfg = personagemDe({'chapeu': id, 'cabelo': 'long05', 'brinco': 'variant01'});
      expect(svgPersonagem(cfg, p).contains('clip-path'), id != 'liga_baleia');
      for (final busto in [true, false]) {
        await t.pumpWidget(MaterialApp(home: Center(child: PersonagemFigura(cfg: cfg, tamanho: 100, busto: busto, cabe: !busto))));
        final artes = [for (final i in t.widgetList<Image>(find.byType(Image))) (i.image as AssetImage).assetName];
        expect(artes, [if (p['liga_fundo']!.containsKey(id)) 'assets/personagem/${id}_fundo.webp', 'assets/personagem/$id.webp']);
        for (final a in artes) {
          expect(File(a).existsSync(), isTrue);
        }
        final caixa = t.getRect(find.byType(PersonagemFigura)), arte = t.getRect(find.byType(Image).last);
        expect(arte.top, greaterThanOrEqualTo(caixa.top - .5), reason: id);
        expect(t.takeException(), isNull);
      }
    }
    expect(svgPersonagem(personagemDe({'chapeu': 'cartola'}), p), isNot(contains('clip-path')));
  });

  testWidgets('lápis: troca o cenário do perfil, desiste de comprar e desfaz', (t) async {
    final cat = catalogo();
    (cat['abas'] as List).add({'id': 'cenario', 'nome': 'Cenário', 'tipo': 'peca', 'itens': [
      {'id': 'alta', 'nome': 'Mercado em alta', 'preco_tc': 0, 'liberado': true},
      {'id': 'calmo', 'nome': 'Mercado calmo', 'preco_tc': 0, 'liberado': true},
      {'id': 'touro', 'nome': 'Touro dourado', 'preco_tc': 250, 'liberado': false},
    ]});
    final api = ApiFalsa({
      'GET /perfil/personagem': (_) => {'catalogo': cat, 'personagem': personagemPadrao},
      'GET /colecao': (_) => _colecao(),
      'POST /perfil/personagem': (c) => {'personagem': c!['personagem']},
    });
    await montar(t, EditorPersonagem(api: api, aoConcluir: () {}));
    await t.tap(find.byKey(const Key('editor_cenario')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('opcao_cenario_calmo')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('opcao_cenario_touro')));
    await passar(t);
    await t.tap(find.byKey(const Key('comprar_nao')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('cenario_fechar')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('editor_salvar')));
    await t.pump(const Duration(milliseconds: 300));
    expect((api.corpos.last!['personagem'] as Map)['cenario'], 'calmo');
    await t.tap(find.byKey(const Key('editor_desfazer')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('editor_salvar')));
    await t.pump(const Duration(milliseconds: 300));
    expect((api.corpos.last!['personagem'] as Map)['cenario'], 'alta');
  });

  testWidgets('portão: conta nova vai ao editor; conta antiga segue direto', (t) async {
    final nova = ApiFalsa({'GET /perfil/personagem': (_) => {'catalogo': catalogo(), 'personagem': null, 'obrigatorio': true}});
    await montar(t, PortaoPersonagem(api: nova, child: const Text('JOGO')));
    expect(find.text('CRIE SEU AVATAR'), findsWidgets);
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
