import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/replay.dart';
import 'package:tickerhunters/som.dart';
import 'package:tickerhunters/visual_batalha.dart';

Map<String, dynamic> tela() {
  final velas = <Map<String, dynamic>>[];
  var p = 30.0;
  for (var i = 0; i < 40; i++) {
    final o = p;
    p += sin(i * 1.7) * .12 + (i > 14 ? .06 : -.03);
    velas.add({'o': o, 'c': p, 'h': max(o, p) + .1, 'l': min(o, p) - .1});
  }
  return {
    'candles': velas,
    'revelados': 30,
    'mesa': {
      'operacoes': [
        {'direcao': 'alta', 'preco_entrada': 30.1, 'indice_entrada': 15, 'preco_saida': 31.2, 'indice_saida': 30, 'pct': 3.65},
      ],
    },
    'adversarios': [
      {'rotulo': 'Bia', 'ops': [
        {'direcao': 'baixa', 'preco_entrada': 30.0, 'indice_entrada': 12, 'preco_saida': 30.6, 'indice_saida': 22},
      ]},
    ],
  };
}

void main() {
  setUpAll(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
  });

  test('eventos: os seus e os do adversário em ordem, com o retorno calculado quando o servidor ainda não mandou', () {
    final ev = eventosDoReplay(tela());
    expect(ev.map((e) => e.indice), [12, 15, 22, 30]);
    expect(ev[0].texto, 'Bia vendeu a 30,00');
    expect(ev[2].pct, closeTo(-2.0, 1e-9));                                    // vendeu a 30 e saiu a 30,60: −2%
    expect(ev[3].texto, 'Você saiu a 31,20 (+3,65%)');
  });

  Finder no(String chave, String texto) => find.descendant(of: find.byKey(Key(chave)), matching: find.text(texto));
  Finder marca(String quem, String oque) => find.byWidgetPredicate((w) => '${w.key}'.contains('replay_marca_${quem}_$oque'));

  Future<void> abre(WidgetTester t, Map tela, {Size tam = const Size(390, 844), List<Map> pessoas = const []}) async {
    t.view.physicalSize = tam;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ReplayTela(tela: tela, titulo: 'PETR4', pessoas: pessoas)));
    await t.pump();
  }

  testWidgets('replay anda, mostra cada entrada e saída na hora, pausa, muda a velocidade e volta pela barra', (t) async {
    final sem = t.ensureSemantics();
    await abre(t, tela(), pessoas: const [{'nome': 'Marina', 'avatar_img': null}]);
    expect(find.text('Marina'), findsOneWidget);                                // o nome do confronto vale mais que o da mesa
    expect(find.text('+0,00%'), findsNWidgets(2));
    expect(marca('eu', 'entrou'), findsNothing);
    await t.pump(const Duration(seconds: 6));                                   // ~ vela 17: Bia vendeu e você comprou
    expect(marca('eu', 'entrou'), findsOneWidget);
    expect(find.descendant(of: marca('eu', 'entrou'), matching: find.text('COMPROU', findRichText: true)), findsOneWidget);   // diz o que foi feito, não só que entrou
    expect(find.descendant(of: marca('Bia', 'entrou'), matching: find.text('VENDEU', findRichText: true)), findsOneWidget);
    expect(marca('Bia', 'saiu'), findsNothing);
    await t.pump(const Duration(seconds: 6));                                   // ~ vela 25: Bia saiu com −2%
    expect(no('replay_adv_Bia', '-2,00%'), findsOneWidget);
    expect(marca('Bia', 'saiu'), findsOneWidget);
    await t.tap(find.byKey(const Key('replay_play')));                           // pausa
    await t.pump(const Duration(seconds: 3));
    expect(no('replay_eu', '+0,00%'), findsOneWidget);
    await t.tap(find.byKey(const Key('replay_vel')));
    await t.pump();
    expect(find.text('2x'), findsOneWidget);
    await t.tap(find.byKey(const Key('replay_play')));
    await t.pump();
    await t.pump(const Duration(seconds: 7));
    expect(no('replay_eu', '+3,65%'), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
    await t.pump();
    expect(find.bySemanticsLabel('Ver de novo'), findsOneWidget);                // acabou
    await t.drag(find.byKey(const Key('replay_barra')), const Offset(-400, 0));  // volta para o começo
    await t.pump();
    expect(no('replay_eu', '+0,00%'), findsOneWidget);
    expect(marca('eu', 'saiu'), findsNothing);
    expect(t.takeException(), isNull);
    sem.dispose();
  });

  testWidgets('no fim o replay mostra a mesma % do resultado, e o gráfico ocupa a maior parte da tela', (t) async {
    await abre(t, {...tela(), 'finais': [{'voce': true, 'pct_total': 1.78}, {'voce': false, 'pct_total': 1.49}]});
    expect(t.getSize(find.byKey(const Key('replay_grafico'))).height, greaterThan(844 * .64));
    await t.pump(const Duration(seconds: 22));
    expect(no('replay_eu', '+1,78%'), findsNothing);                             // antes da última vela: o que já foi encerrado
    await t.pump(const Duration(seconds: 5));
    expect(no('replay_eu', '+1,78%'), findsOneWidget);
    expect(no('replay_adv_Bia', '+1,49%'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a sua saída nunca some atrás de uma operação do adversário no mesmo lugar', (t) async {
    final m = tela(), saiu = ((m['mesa'] as Map)['operacoes'] as List)[0] as Map;
    // o adversário entra na mesma vela e no mesmo preço em que você sai, e entra de novo logo depois
    ((m['adversarios'] as List)[0] as Map)['ops'] = [
      {'direcao': 'baixa', 'preco_entrada': saiu['preco_saida'], 'indice_entrada': 30, 'preco_saida': 31.3, 'indice_saida': 33, 'pct': -.3},
      {'direcao': 'baixa', 'preco_entrada': 31.3, 'indice_entrada': 35, 'preco_saida': 31.0, 'indice_saida': 39, 'pct': 1},
    ];
    await abre(t, m);
    await t.pump(const Duration(seconds: 60));
    expect(marca('eu', 'entrou'), findsOneWidget);
    expect(marca('eu', 'saiu'), findsOneWidget);
  });

  testWidgets('o replay sai com o fundo de batalha que o jogador usa', (t) async {
    addTearDown(() => visualBatalha.value = const VisualBatalha());
    await abre(t, tela());
    expect(find.byKey(const Key('replay_fundo')), findsNothing);                 // sem fundo comprado: o azul da tela
    visualBatalha.value = VisualBatalha.de({'velas': {'alta': '#D4AF37', 'baixa': '#FFFFFF'}, 'fundo': {'de': '#3D0A05', 'para': '#0D0202', 'img': 'fbat_vulcao'}});
    await t.pump();
    final d = t.widget<DecoratedBox>(find.byKey(const Key('replay_fundo'))).decoration as BoxDecoration;
    expect((d.image!.image as AssetImage).assetName, 'assets/batalha/fbat_vulcao.webp');
    expect(t.takeException(), isNull);
  });

  testWidgets('sala com 4 jogadores, sem adversário, sem gráfico e telas de todo tamanho', (t) async {
    final quatro = {...tela(), 'adversarios': [...(tela()['adversarios'] as List), {'rotulo': 'Jogador 3', 'ops': []}, {'rotulo': 'Jogador 4', 'ops': []}]};
    for (final tam in const [Size(390, 844), Size(320, 568), Size(844, 390), Size(900, 1200)]) {
      for (final tela in [quatro, {...tela(), 'adversarios': []}, <String, dynamic>{'candles': []}]) {
        await t.pumpWidget(const SizedBox());
        await abre(t, tela, tam: tam);
        await t.pump(const Duration(seconds: 3));
        expect(t.takeException(), isNull, reason: '$tam');
      }
    }
  });
}
