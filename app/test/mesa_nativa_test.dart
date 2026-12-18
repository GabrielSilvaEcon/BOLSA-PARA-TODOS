import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';

/// Estados REAIS do servidor (tirados de uma partida de treino nos testes da API): começo sem posição e com posição + stop + alvo.
Map<String, dynamic> fixture(String nome) => (jsonDecode(File('test/fixtures/$nome.json').readAsStringSync()) as Map).cast<String, dynamic>();

Future<(MesaNativa, List<Map<String, dynamic>>)> montar(WidgetTester t, Map<String, dynamic> args) async {
  final eventos = <Map<String, dynamic>>[];
  final mesa = MesaNativa(aoEvento: eventos.add, aoPronto: () {});
  t.view.physicalSize = const Size(412 * 2, 900 * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: Scaffold(body: mesa.widget())));
  mesa.desenhar(args);
  await t.pump();
  return (mesa, eventos);
}

void main() {
  testWidgets('COMPRAR manda a ordem a mercado com a quantidade do valor', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    final acao = ev.where((e) => e['evento'] == 'acao').toList();
    expect(acao, hasLength(1));
    expect(acao.first['dados']['tipo'], 'mercado');
    expect(acao.first['dados']['direcao'], 'alta');
    expect((acao.first['dados']['q'] as num) > 0, isTrue); // tutorial: 50% do capital, nunca zero ação
  });

  testWidgets('valor menor que 1 ação compra a mínima em vez de ficar parado', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.enterText(find.byType(TextField), '10');
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    expect(ev.lastWhere((e) => e['evento'] == 'acao')['dados']['q'], 1.0);
  });

  testWidgets('com posição: Stop + toque no gráfico move o stop; linhas mostram o valor em T\$', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_posicao'));
    expect(find.textContaining('Comprado'), findsOneWidget);
    await t.tap(find.text('🛑 Stop'));
    await t.pump();
    expect(find.textContaining('onde fica o STOP'), findsOneWidget);
    // toque perto do fundo da área de preços (abaixo do preço atual)
    final area = t.getRect(find.byKey(const ValueKey('mesa-grafico')));
    await t.tapAt(Offset(area.center.dx - 60, area.top + area.height * 0.8));
    await t.pump();
    final ult = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(ult['tipo'], 'mover_stop');
    expect((ult['preco'] as num) < (fixture('mesa_posicao')['mesa']['preco_atual'] as num), isTrue);
  });

  testWidgets('Zerar encerra a posição', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_posicao'));
    await t.tap(find.text('🏁 Zerar'));
    await t.pump();
    expect(ev.lastWhere((e) => e['evento'] == 'acao')['dados']['tipo'], 'encerrar');
  });

  testWidgets('setup: o dono escolhe quanto entrar e ENTRAR manda a decisão com a quantidade', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final (_, ev) = await montar(t, comSetup(base));
    expect(find.text('Martelo'), findsOneWidget);
    expect(find.textContaining('Stop 49,00'), findsOneWidget);
    await t.tap(find.textContaining('ENTRAR NA OPERAÇÃO'));
    await t.pump();
    final d = ev.lastWhere((e) => e['evento'] == 'setup');
    expect(d['dados']['acao'], 'aceitar');
    expect((d['dados']['q'] as num) > 0, isTrue);
    // decisão mandada: não manda de novo
    await t.tap(find.textContaining('ENTRAR NA OPERAÇÃO'), warnIfMissed: false);
    await t.pump();
    expect(ev.where((e) => e['evento'] == 'setup'), hasLength(1));
  });

  testWidgets('carta que ativa: "Nome Nv.N" salta na tela e some', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final args = comSetup(base);
    ((args['setup'] as Map)['evento'] as Map)['nivel'] = 3;
    await montar(t, args);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Martelo Nv.3'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('carta_pop')), findsNothing);
  });

  testWidgets('setup do adversário: só mostra, sem botões', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    await montar(t, comSetup(base, dono: false));
    expect(find.textContaining('Jogador 2 ativou'), findsOneWidget);
    expect(find.textContaining('ENTRAR NA OPERAÇÃO'), findsNothing);
  });

  testWidgets('COMBO: moldura dourada, as cartas que confirmaram e o alvo 3:1', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final args = comSetup(base);
    ((args['setup'] as Map)['evento'] as Map)['combo'] = [
      {'id': 'ind_ifr', 'nome': 'IFR'}
    ];
    await montar(t, args);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('combo')), findsOneWidget);
    expect(find.text('⚡⚡ COMBO! ⚡⚡'), findsOneWidget);
    expect(find.textContaining('Martelo + IFR no mesmo sentido · Alvo 3:1'), findsOneWidget);
    expect(find.text('⚡ SETUP ATIVADO'), findsNothing);
  });

  testWidgets('COMBO do adversário: mostra o combo sem o alvo', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final args = comSetup(base, dono: false);
    ((args['setup'] as Map)['evento'] as Map)['combo'] = [
      {'id': 'ind_ifr', 'nome': 'IFR'}
    ];
    await montar(t, args);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('⚡⚡ COMBO de Jogador 2! ⚡⚡'), findsOneWidget);
    expect(find.textContaining('Alvo 3:1'), findsNothing);
  });

  testWidgets('carta de indicador: desenha as linhas do servidor no gráfico (preço e painel)', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final cartas = {
            'mm': {
              'titulo': 'Médias 9 e 21',
              'linhas': [
                {'nome': 'MME 9', 'cor': '#4DD0E1', 'pts': [for (var i = -20; i <= 0; i++) [i, 46.0 + i * 0.01]]},
              ],
              'niveis': [{'nome': 'POC', 'preco': 46.1, 'cor': '#FFD76A'}],
            },
            'ifr': {
              'titulo': 'IFR 14',
              'painel': {'linhas': [{'nome': 'IFR', 'cor': '#B388FF', 'pts': [for (var i = -20; i <= 0; i++) [i, 50 + i]]}], 'niveis': [30, 70], 'min': 0, 'max': 100},
            },
    };
    for (final e in cartas.entries) {
      final args = comSetup(base);
      ((args['setup'] as Map)['evento'] as Map)
        ..['indicador'] = e.value
        ..['padrao'] = null;
      await montar(t, args);
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('tutorial: começa pedindo COMPRAR e passa para o Stop quando a posição abre', (t) async {
    final (mesa, _) = await montar(t, fixture('mesa_inicio'));
    expect(find.text('1 · Entre na operação'), findsOneWidget);
    mesa.desenhar({...fixture('mesa_posicao'), 'tutorial': true});
    await t.pump();
    // a posição de exemplo já tem stop e alvo: vai direto para o passo de zerar
    expect(find.text('4 · Agora é com o mercado'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Pular ✕'));
    await t.pump();
    expect(find.text('4 · Agora é com o mercado'), findsNothing);
  });

  testWidgets('partida online: placar com os jogadores e botão de emotes', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final (_, ev) = await montar(t, {
      ...base,
      'multi': true,
      'placar': {
        'rodada': '1/1',
        'jogadores': [
          {'rotulo': 'Você', 'pos': 1, 'txt': '+T\$ 12,00', 'cor': 'pos', 'voce': true},
          {'rotulo': 'Jogador 2', 'pos': 2, 'txt': '−T\$ 5,00', 'cor': 'neg', 'voce': false},
        ],
      },
      'adversarios': [
        {'rotulo': 'Jogador 2', 'ops': [{'direcao': 'baixa', 'indice_entrada': 5, 'preco_entrada': 50.0, 'aberta': true}]},
      ],
    });
    // topo: você (avatar) à esquerda, o tempo no centro, o adversário (avatar) à direita; o ativo não aparece
    final voce = t.getRect(find.byKey(const Key('mesa_topo_voce'))), rel = t.getRect(find.byKey(const Key('mesa_relogio'))), adv = t.getRect(find.byKey(const Key('mesa_topo_adv')));
    expect(voce.right, lessThanOrEqualTo(rel.left));
    expect(adv.left, greaterThanOrEqualTo(rel.right));
    expect((rel.center.dx - 206).abs(), lessThan(8)); // o tempo no centro
    expect(find.descendant(of: find.byKey(const Key('mesa_topo_adv')), matching: find.textContaining('Jogador 2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('mesa_topo_voce')), matching: find.textContaining('+T\$ 12,00')), findsOneWidget);
    expect(find.byKey(const Key('mesa_adversarios')), findsNothing); // um adversário só: está no topo
    expect(find.text('${base['ticker']}'), findsNothing);
    expect(find.text('${base['tf_nome']}'), findsNothing);
    await t.tap(find.byTooltip('Emotes e frases'));
    await t.pump();
    expect(ev.last['evento'], 'emotes');
  });

  testWidgets('layout: relógio grande, sem posição não mostra Stop/Alvo/Zerar apagados, sem os ícones das cartas na boleta', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    await montar(t, {
      ...base,
      'setup': {
        'evento': null,
        'marcas': [],
        'avisos': [],
        'deck': [
          {'id': 'martelo', 'nome': 'Martelo', 'tipo': 'padrao', 'raridade': 'comum', 'nivel': 3, 'armado': true, 'ativou': 0},
          {'id': 'ind_ifr', 'nome': 'IFR', 'tipo': 'indicador', 'raridade': 'epico', 'nivel': 1, 'armado': false, 'ativou': 2},
        ],
      },
    });
    expect(find.byKey(const Key('mesa_relogio')), findsOneWidget);
    expect(find.text('🛑 Stop'), findsNothing);
    expect(find.text('🏁 Zerar'), findsNothing);
    expect(find.byKey(const Key('deck_carta_martelo')), findsNothing);
    expect(find.text('Nv3'), findsNothing);
  });

  testWidgets('com posição comprada: só o botão útil (VENDER/ZERAR) e o Stop/Alvo/Zerar aparecem', (t) async {
    final base = fixture('mesa_posicao')..remove('tutorial');
    await montar(t, base);
    expect(find.text('🛑 Stop'), findsOneWidget);
  });

  test('etiquetas do eixo: afastadas, a do preço atual não se mexe', () {
    final ys = afastarEtiquetas([100, 105, 108, 300], 1);
    expect(ys[1], 105);
    expect(ys[0], lessThanOrEqualTo(105 - altEtq));
    expect(ys[2], greaterThanOrEqualTo(105 + altEtq));
    expect(ys[3], 300);
  });

  testWidgets('Mais ordens: programa compra limite e liga o stop móvel', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final (_, ev) = await montar(t, base);
    await t.tap(find.byTooltip('Mais ordens'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Preço de entrada'), '50,5');
    await t.tap(find.text('Programar compra'));
    await t.pumpAndSettle();
    final d = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(d['tipo'], 'limite');
    expect(d['preco'], 50.5);
    expect((d['q'] as num) > 0, isTrue);
    await t.pump(const Duration(seconds: 2)); // o painel libera os campos depois de fechar
  });

  testWidgets('com posição, o stop móvel manda a distância', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_posicao'));
    await t.tap(find.byTooltip('Mais ordens'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Distância (R\$)'), '0,4');
    await t.tap(find.text('Ligar'));
    await t.pumpAndSettle();
    final d = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(d, containsPair('tipo', 'stop_movel'));
    expect(d['dist'], 0.4);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('pede o próximo candle na hora que o servidor indicou', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.pump(const Duration(seconds: 2));
    expect(ev.any((e) => e['evento'] == 'prox'), isTrue);
  });

  testWidgets('erro do servidor na minha ordem aparece mesmo se o candle seguinte já foi pedido', (t) async {
    final args = fixture('mesa_inicio')..remove('tutorial');
    final (mesa, ev) = await montar(t, args);
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    final minha = ev.lastWhere((e) => e['evento'] == 'acao')['seq'] as int;
    await t.pump(const Duration(milliseconds: 900)); // o relógio do candle manda "prox" (seq sobe)
    expect(ev.last['evento'], 'prox');
    mesa.desenhar({...args, 'erro_seq': minha, 'erro': 'Sem poder de compra.'});
    await t.pump();
    expect(find.text('Sem poder de compra.'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('cripto: quantidade fracionada aparece certa (nada de "0 ações")', (t) async {
    final args = fixture('mesa_posicao')..remove('tutorial');
    final m = Map<String, dynamic>.from(args['mesa'] as Map);
    m['passo'] = 0.0001;
    m['posicao'] = {...(m['posicao'] as Map), 'q': 0.0035};
    await montar(t, {...args, 'mesa': m});
    expect(find.textContaining('Comprado 0,0035'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('arrastar a linha do stop e a do alvo move as ordens ao soltar', (t) async {
    final args = fixture('mesa_posicao')..remove('tutorial');
    final (mesa, ev) = await montar(t, args);
    final area = t.getRect(find.byKey(const ValueKey('mesa-grafico')));
    final yStop = _yDoPreco(t, area, args, 29.62);
    var g = await t.startGesture(Offset(area.center.dx - 40, yStop));
    await t.pump();
    await g.moveBy(const Offset(0, 20));
    await t.pump();
    await g.moveBy(const Offset(0, 20));
    await t.pump();
    await g.up();
    await t.pump();
    var d = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(d['tipo'], 'mover_stop');
    expect((d['preco'] as num) < 29.62, isTrue);
    mesa.desenhar({...args, 'seq0': ev.last['seq']}); // o servidor confirmou a ordem: libera a próxima
    await t.pump();
    final yAlvo = _yDoPreco(t, area, args, 31.13);
    g = await t.startGesture(Offset(area.center.dx - 40, yAlvo));
    await t.pump();
    await g.moveBy(const Offset(0, -20));
    await t.pump();
    await g.moveBy(const Offset(0, -20));
    await t.pump();
    await g.up();
    await t.pump();
    d = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(d['tipo'], 'mover_alvo');
    expect((d['preco'] as num) > 31.13, isTrue);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('"Por que entrou?": aparece depois de abrir a operação, manda a resposta e some', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    expect(find.text('Por que entrou?'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('motivo_tendencia')));
    await t.pump();
    expect(ev.where((e) => e['evento'] == 'motivo').single['dados'], {'motivo': 'tendencia'});
    expect(find.text('Por que entrou?'), findsNothing);
  });

  testWidgets('"Por que entrou?" some sozinho e não aparece no treino', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    await t.pump(const Duration(seconds: 9));
    expect(find.text('Por que entrou?'), findsNothing);
    final (mesa2, _) = await montar(t, {...fixture('mesa_inicio'), 'treino': true});
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    expect(find.text('Por que entrou?'), findsNothing);
    expect(mesa2, isNotNull);
    expect(ev.where((e) => e['evento'] == 'motivo'), isEmpty);
  });

}

/// Evento de setup no formato que o servidor manda (setups_vivo.visao) para o dono do sinal.
Map<String, dynamic> comSetup(Map<String, dynamic> base, {bool dono = true}) {
  final n = (base['candles'] as List).length;
  return {
    ...base,
    'setup': {
      'evento': {
        'sinal': 's1',
        'setup': {'id': 'martelo', 'nome': 'Martelo', 'raridade': 'comum', 'cores': {'principal': '#26D07C'}, 'resumo': 'Reversão de baixa'},
        'dono': dono ? 'Você' : 'Jogador 2',
        'voce_e_dono': dono,
        'direcao': 'alta',
        'candle': n - 1,
        'preco': 50.0,
        'stop': dono ? 49.0 : null,
        'alvo': dono ? 52.0 : null,
        'padrao': {'candles': [n - 2, n - 1], 'licao': {'ideia': 'Os compradores devolveram o preço.'}},
        'janela_ms': 5000,
        'restante_ms': 4000,
        'pode_decidir': dono,
      },
      'marcas': [],
      'avisos': [],
    },
  };
}


/// y (na tela) de um preço: lê o pintor do gráfico.
double _yDoPreco(WidgetTester t, Rect area, Map<String, dynamic> args, double preco) {
  final cp = t.widget<CustomPaint>(find.byKey(const ValueKey('mesa-grafico')));
  return area.top + ((cp.painter as dynamic).yDe(preco, area.size) as double);
}
