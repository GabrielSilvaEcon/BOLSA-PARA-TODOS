import 'dart:io';

import 'package:flutter/material.dart';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/colecao.dart';
import 'package:tickerhunters/som.dart';

Map<String, dynamic> _c(String id, String nome, String rar, String tipo, {bool eq = false, int nv = 1, int frag = 0, int custo = 20}) => {
      'id': id, 'nome': nome, 'raridade': rar, 'tipo': tipo, 'equipado': eq, 'nivel': nv, 'nivel_max': 5, 'frag': frag, 'custo': custo,
      'cores': {'principal': '#2EE59D', 'brilho': '#FFD76A'}, 'assets': {'carta': null}, 'caracteristicas': <String>[], 'indicadores': <String>[],
      'regra': {'compra': '', 'venda': ''}, 'carta': <String, String>{},
    };

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final chamadas = <String>[];
  var eq = {'martelo', 'setup_classico', 'ind_mm_cruzamento'};
  var deck = 0;

  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    chamadas.add('$caminho ${corpo ?? ''}');
    final id = corpo?['id'];
    if (caminho == '/setups/equipar' && !eq.contains('$id')) eq = {...(eq.length >= 3 ? eq.skip(1) : eq), '$id'};   // deck cheio: sai a mais antiga
    if (caminho == '/setups/desequipar') eq = {...eq}..remove(id);
    if (caminho == '/setups/deck') (deck = corpo!['n'] as int, eq = deck == 0 ? {'martelo', 'setup_classico', 'ind_mm_cruzamento'} : <String>{});
    return get('/setups');
  }

  @override
  Future<Map<String, dynamic>> get(String caminho) async => {
        'limite': 3,
        'total': 28,
        'liga': 1,
        'deck_ativo': deck,
        'decks': [[], [], []],
        'equipados': eq.toList(),
        'itens': [
          {..._c('martelo', 'Martelo', 'comum', 'candle', eq: eq.contains('martelo'), nv: 3, frag: 12, custo: 60), 'estatisticas': {'vitorias': 3, 'com_resultado': 4}},
          _c('setup_classico', 'Setup Clássico', 'comum', 'estrategia', eq: eq.contains('setup_classico')),
          {..._c('ind_mm_cruzamento', 'Cruzamento de Médias', 'comum', 'indicador', eq: eq.contains('ind_mm_cruzamento'), nv: 2, frag: 40, custo: 40),
            'estatisticas': {'vitorias': 0, 'com_resultado': 1}},
          _c('ind_ifr', 'IFR', 'comum', 'indicador', eq: eq.contains('ind_ifr'), nv: 5, custo: 0),
        ],
        'bloqueados': [
          {..._c('ind_vwap', 'VWAP', 'rara', 'indicador', frag: 12, custo: 50), 'aberto': true, 'liga_nome': 'Prata'},
          {..._c('ind_poc', 'Volume Profile', 'lendaria', 'indicador', custo: 250), 'aberto': false, 'liga_nome': 'Lenda'},
        ],
      };
}

Future<void> _foto(WidgetTester t, String nome) async {
  final dir = Platform.environment['COLECAO_FOTO'];
  if (dir == null) return;
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  await t.runAsync(() async {
    final ro = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
    final img = await ro.toImage();
    final b = await img.toByteData(format: ImageByteFormat.png);
    File('$dir/$nome.png').writeAsBytesSync(b!.buffer.asUint8List());
  });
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
  final n = FontLoader('Nunito');
  for (final f in ['Nunito-SemiBold', 'Nunito-Black']) {
    n.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
  }
  await n.load();
  final b = FontLoader('Baloo2')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Baloo2-ExtraBold.ttf').readAsBytesSync())));
  await b.load();
  final m = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync())));
  await m.load();
}

void main() {
  testWidgets('Deck estilo Clash: Usar faz a carta voar para o deck, Remover tira, decks 1/2/3', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api();
    await t.pumpWidget(MaterialApp(home: ColecaoTela(api: api)));
    await t.pump(const Duration(seconds: 2));
    await t.ensureVisible(find.byKey(const Key('troca_ind_ifr')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('troca_ind_ifr')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Toque em USAR: ela entra no lugar da carta que pisca.'), findsOneWidget);
    await t.tap(find.byKey(const Key('usar_ind_ifr')));
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 1));
    expect(api.chamadas, contains('/setups/equipar {id: ind_ifr}'));
    expect(find.byKey(const Key('troca_martelo')), findsOneWidget);   // a que saiu voltou para a coleção
    expect(t.takeException(), isNull);

    await t.ensureVisible(find.byKey(const Key('deck_0')));
    await t.tap(find.byKey(const Key('deck_0')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('det_setup_classico')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('rem_setup_classico')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('rem_setup_classico')));
    await t.pump(const Duration(seconds: 1));
    expect(api.chamadas.last, '/setups/desequipar {id: setup_classico}');
    expect(find.byKey(const Key('deck_vazio_2')), findsOneWidget);   // as outras sobem, o espaço vazio fica no fim

    await t.ensureVisible(find.byKey(const Key('deck_n_1')));
    await t.tap(find.byKey(const Key('deck_n_1')));
    await t.pump(const Duration(seconds: 1));
    expect(api.chamadas.last, '/setups/deck {n: 1}');
    expect(find.text('0 de 3 cartas equipadas'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);                                      // sem cartas, sem acerto médio
    expect(t.takeException(), isNull);
  });

  testWidgets('deck fixo no alto, Sugestão monta o deck com as melhores e Encontradas/Não encontradas', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api();
    await t.pumpWidget(MaterialApp(home: ColecaoTela(api: api)));
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('deck_fixo')), findsOneWidget);
    final y0 = t.getTopLeft(find.byKey(const Key('deck_0'))).dy;
    await t.drag(find.byKey(const Key('troca_ind_ifr')), const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 500));
    expect(t.getTopLeft(find.byKey(const Key('deck_0'))).dy, y0);          // a coleção rolou, o deck ficou parado
    await t.tap(find.byKey(const Key('sugestao')));                              // IFR (nível 5) é melhor que Cruzamento de Médias (nível 2)
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(api.chamadas, ['/setups/desequipar {id: setup_classico}', '/setups/equipar {id: ind_ifr}']);   // as 3 melhores, de qualquer tipo
    expect(find.byKey(const Key('deck_2')), findsOneWidget);
    await t.tap(find.byKey(const Key('sugestao')));                              // já está montado: não chama de novo
    await t.pump(const Duration(seconds: 1));
    expect(api.chamadas.length, 2);

    await t.tap(find.byKey(const Key('aba_colecao_1')));
    await t.pump(const Duration(seconds: 2));
    await t.scrollUntilVisible(find.text('Não encontradas'), 200, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    expect(find.text('Não encontradas'), findsOneWidget);
    expect(find.text('Para liberar'), findsNothing);
    expect(t.takeException(), isNull);
  });

  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    m.setMockStreamHandler(const EventChannel('xyz.luan/audioplayers.global/events'), MockStreamHandler.inline(onListen: (_, __) {}));
    Som.ligado.value = false;
    if (Platform.environment['COLECAO_FOTO'] != null) await _fontes();
  });

  testWidgets('Coleção: Deck com as 3 cartas, Cartas com nível e fragmentos, Emotes', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: RepaintBoundary(key: const Key('foto'), child: ColecaoTela(api: _Api()))));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Deck'), findsOneWidget);
    expect(find.byKey(const Key('deck_0')), findsOneWidget);
    expect(find.byKey(const Key('deck_1')), findsOneWidget);
    expect(find.byKey(const Key('deck_2')), findsOneWidget);
    expect(find.text('3 de 3 cartas equipadas'), findsOneWidget);
    expect(find.text('+6%'), findsOneWidget);                                   // bônus total: níveis 3 + 1 + 2
    expect(find.text('60%'), findsOneWidget);                                   // acerto médio: 3 de 5
    expect(find.byKey(const Key('troca_ind_ifr')), findsOneWidget);              // a coleção aparece embaixo do deck
    expect(t.takeException(), isNull);
    await _foto(t, 'deck');

    await t.tap(find.byKey(const Key('aba_colecao_1')));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Na coleção: 4/28'), findsOneWidget);
    expect(find.byKey(const Key('secao_quase')), findsOneWidget);               // Cruzamento de Médias: 40/40, pronta para subir
    expect(find.byKey(const Key('quase_ind_mm_cruzamento')), findsOneWidget);
    expect(find.text('Encontradas'), findsOneWidget);
    expect(find.text('Máx.'), findsOneWidget);
    expect(find.text('12 / 60'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _foto(t, 'cartas');
    expect(find.text('Por nível'), findsOneWidget);
    for (final o in ['Perto de subir', 'Por nome']) {
      await t.tap(find.byKey(const Key('ordenar')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(o), findsOneWidget);
    }

    await t.ensureVisible(find.byKey(const Key('filtro_indicador')));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('filtro_indicador')));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Martelo'), findsNothing);
    expect(find.text('IFR'), findsWidgets);
    await t.tap(find.text('IFR').last);                                       // abre a carta: mostra o bônus de nível
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Nível 5 · +5% nos ganhos · −5% nas perdas'), findsOneWidget);
    await t.tap(find.text('Fechar'));
    await t.pump(const Duration(seconds: 1));

    await t.tap(find.byKey(const Key('aba_colecao_2')));
    await t.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('emote_gg')), findsOneWidget);
    expect(t.takeException(), isNull);
    await _foto(t, 'emotes');
  });
}
