import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/mesa/golpe_arte.dart';
import 'package:tickerhunters/mesa/golpe_especial.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/mesa/janela_setup.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';
import 'package:tickerhunters/monitor_setup.dart';
import 'package:tickerhunters/mesa/pulso_avatar.dart';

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

  testWidgets('com posição: arrastar a linha da ENTRADA para baixo marca o stop; a posição aparece no topo', (t) async {
    final args = fixture('mesa_posicao')..remove('tutorial');
    final (_, ev) = await montar(t, args);
    expect(find.byKey(const Key('mesa_posicao_topo')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('mesa_posicao_topo'))).data, startsWith('▲ −T\$'));
    final area = t.getRect(find.byKey(const ValueKey('mesa-grafico')));
    final g = await t.startGesture(Offset(area.center.dx - 40, _yDoPreco(t, area, args, 30.28)));
    await t.pump();
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(0, 20));
      await t.pump();
    }
    expect(find.byKey(const Key('mesa_zonas')), findsOneWidget);
    await g.up();
    await t.pump();
    final ult = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(ult['tipo'], 'mover_stop');
    expect((ult['preco'] as num) < 30.22, isTrue);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('topo: indicadores no meio, a minha posição de um lado, a do adversário do outro, e o avatar pisca com o resultado', (t) async {
    confrontoPartida = {'voce': {'nome': 'Ana'}, 'adversarios': [{'nome': 'Bia'}]};
    addTearDown(() => confrontoPartida = null);
    Map<String, dynamic> tela(double? eu, double? ela) {
      final a = fixture('mesa_posicao')..remove('tutorial');
      final m = (a['mesa'] as Map).cast<String, dynamic>();
      return {
        ...a,
        'mesa': {...m, 'aberto_val': eu ?? 0, if (eu == null) 'posicao': null},
        'placar': {'jogadores': [{'rotulo': 'Você', 'voce': true, 'txt': 'T\$ 0', 'cor': 'zero'}, {'rotulo': 'Jogador 2', 'voce': false, 'txt': 'T\$ 0', 'cor': 'zero'}]},
        'adversarios': [{'rotulo': 'Jogador 2', 'ops': [{'direcao': 'baixa', 'preco_entrada': 30.2, 'indice_entrada': 1, 'aberta': ela != null, 'preco_saida': ela == null ? 30.1 : null, 'indice_saida': ela == null ? 2 : null}], if (ela != null) 'aberto_val': ela}],
      };
    }

    final (mesa, _) = await montar(t, tela(-6.59, 12.4));
    final meu = find.byKey(const Key('mesa_posicao_topo')), dela = find.byKey(const Key('mesa_posicao_adv')), ind = find.text('ƒx Indicadores');
    expect(t.widget<Text>(meu).data, '▲ −T\$ 6,59');
    expect(t.widget<Text>(dela).data, '▼ +T\$ 12,40'); // a quantidade dela não aparece
    expect(t.getRect(meu).right, lessThan(t.getRect(ind).left));
    expect(t.getRect(ind).right, lessThan(t.getRect(dela).left));
    expect(t.getCenter(ind).dx, closeTo(206, 2));
    expect(t.getRect(ind).top, greaterThan(t.getRect(find.byKey(const Key('mesa_relogio'))).bottom));
    PulsoAvatar pulso(String k) => t.widget(find.descendant(of: find.byKey(Key(k)), matching: find.byType(PulsoAvatar)));
    expect(PulsoAvatar.corDe(pulso('mesa_topo_voce').resultado), PulsoAvatar.prejuizo);
    expect(PulsoAvatar.corDe(pulso('mesa_topo_adv').resultado), PulsoAvatar.lucro);
    expect(find.byKey(const Key('pulso_avatar')), findsNWidgets(2));
    await t.tap(ind);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Bandas de Bollinger'), findsOneWidget);
    await t.tapAt(const Offset(5, 850));
    await t.pump(const Duration(milliseconds: 400));
    mesa.desenhar(tela(null, null)); // as duas fecharam: some o valor e para de piscar
    await t.pump();
    expect(meu, findsNothing);
    expect(dela, findsNothing);
    expect(find.byKey(const Key('pulso_avatar')), findsNothing);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('topo da batalha mostra a % que decide a partida', (t) async {
    await montar(t, {
      ...fixture('mesa_posicao')..remove('tutorial'),
      'multi': true,
      'placar': {'jogadores': [{'rotulo': 'Jogador 2', 'pct': 0.48, 'voce': false, 'txt': '+T\$ 6', 'cor': 'up'}, {'rotulo': 'Você', 'pct': -1.5, 'voce': true, 'txt': '−T\$ 3', 'cor': 'down'}]},
    });
    expect(find.text('−1,50%'), findsOneWidget);
    expect(find.text('+0,48%'), findsOneWidget);
    expect(find.text('+T\$ 6'), findsNothing);
  });

  testWidgets('boleta: arrastar para baixo recolhe e o gráfico cresce; para cima (ou um toque na alça) ela volta', (t) async {
    await montar(t, fixture('mesa_posicao')..remove('tutorial'));
    double grafico() => t.getSize(find.byKey(const ValueKey('mesa-grafico'))).height;
    final antes = grafico(), boleta = find.byKey(const Key('mesa_boleta'));
    Future<void> arrasta(double dy) async {
      await t.dragFrom(t.getRect(boleta).topCenter + const Offset(0, 8), Offset(0, dy));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    await arrasta(150);
    expect(grafico(), greaterThan(antes + 120));
    expect(t.getSize(boleta).height, lessThan(50));
    expect(find.text('Puxe para operar'), findsOneWidget);
    expect(find.text('COMPRAR').hitTestable(), findsNothing);
    await arrasta(-150);
    expect(grafico(), closeTo(antes, 1));
    expect(find.text('COMPRAR').hitTestable(), findsOneWidget);
    await arrasta(20); // um puxão curto não fecha
    expect(grafico(), closeTo(antes, 1));
    for (final cresce in [true, false]) {
      await t.tap(find.byKey(const Key('boleta_alca')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(grafico() > antes + 120, cresce);
    }
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('arrastar a linha da ENTRADA para cima marca o alvo', (t) async {
    final args = fixture('mesa_posicao')..remove('tutorial');
    final (_, ev) = await montar(t, args);
    final area = t.getRect(find.byKey(const ValueKey('mesa-grafico')));
    final g = await t.startGesture(Offset(area.center.dx - 40, _yDoPreco(t, area, args, 30.28)));
    await t.pump();
    for (var i = 0; i < 3; i++) {
      await g.moveBy(const Offset(0, -20));
      await t.pump();
    }
    await g.up();
    await t.pump();
    final ult = ev.lastWhere((e) => e['evento'] == 'acao')['dados'];
    expect(ult['tipo'], 'mover_alvo');
    expect((ult['preco'] as num) > 30.28, isTrue);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('setup: o dono escolhe quanto entrar e ENTRAR manda a decisão com a quantidade', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final (_, ev) = await montar(t, comSetup(base));
    await t.pump(const Duration(milliseconds: 500)); // a janela sobe
    expect(find.text('MARTELO'), findsOneWidget);
    expect(find.text('RISCO'), findsOneWidget);
    expect(find.text('RETORNO'), findsOneWidget);
    double q() => double.parse(t.widgetList<Text>(find.textContaining(RegExp(r'^[\d.,]+ (ações|ação|un\.)$'))).first.data!.split(' ').first.replaceAll('.', '').replaceAll(',', '.'));
    final metade = q();
    await t.tap(find.byKey(const Key('setup_pct_100')));
    await t.pump();
    expect(q(), greaterThan(metade)); // 100% entra com mais do que 50%
    await t.tap(find.byKey(const Key('setup_entrar')));
    await t.pump();
    final d = ev.lastWhere((e) => e['evento'] == 'setup');
    expect(d['dados']['acao'], 'aceitar');
    expect((d['dados']['q'] as num) > 0, isTrue);
    // decisão mandada: não manda de novo
    await t.tap(find.byKey(const Key('setup_entrar')), warnIfMissed: false);
    await t.pump();
    expect(ev.where((e) => e['evento'] == 'setup'), hasLength(1));
  });

  testWidgets('setup que ativa: o aviso com o nome e o bônus bate na tela e some', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final args = comSetup(base);
    ((args['setup'] as Map)['evento'] as Map)['nivel'] = 3;
    await montar(t, args);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Martelo  +3%'), findsOneWidget);
    expect(find.text('+3% de bônus'), findsOneWidget);
    expect(t.widget<MonitorSetup>(find.byType(MonitorSetup)).nivel, 3); // com a moldura do nível
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('setup_pop')), findsNothing);
  });

  testWidgets('setup do adversário: só mostra, sem botões', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    await montar(t, comSetup(base, dono: false));
    expect(find.text('JOGADOR 2 ATIVOU'), findsOneWidget);
    expect(find.byKey(const Key('setup_entrar')), findsNothing);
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
    expect(find.text('COMBO!'), findsOneWidget);
    expect(find.textContaining('Martelo + IFR no mesmo sentido · Alvo 3:1'), findsOneWidget);
    expect(find.text('SETUP ATIVADO'), findsNothing);
  });

  testWidgets('COMBO do adversário: mostra o combo sem o alvo', (t) async {
    final base = fixture('mesa_inicio')..remove('tutorial');
    final args = comSetup(base, dono: false);
    ((args['setup'] as Map)['evento'] as Map)['combo'] = [
      {'id': 'ind_ifr', 'nome': 'IFR'}
    ];
    await montar(t, args);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('COMBO de Jogador 2!'), findsOneWidget);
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
    for (final k in ['mesa_topo_voce', 'mesa_topo_adv']) {
      expect(t.getSize(find.descendant(of: find.byKey(Key(k)), matching: find.byType(PulsoAvatar))).height, greaterThan(70)); // o rosto ocupa a altura do quadro
    }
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

  testWidgets('com posição comprada: VENDER/ZERAR e o botão ZERAR que sai de tudo; sem Stop/Alvo', (t) async {
    final base = fixture('mesa_posicao')..remove('tutorial');
    final (_, ev) = await montar(t, base);
    expect(find.text('🛑 Stop'), findsNothing); // stop e alvo agora se marcam arrastando a linha da entrada
    await t.tap(find.byKey(const Key('mesa_zerar')));
    await t.pump();
    expect(ev.any((e) => e['evento'] == 'acao' && (e['dados'] as Map?)?['tipo'] == 'encerrar'), isTrue);
    expect(find.byTooltip('Mais ordens'), findsNothing);
  });

  test('etiquetas do eixo: afastadas, a do preço atual não se mexe', () {
    final ys = afastarEtiquetas([100, 105, 108, 300], 1);
    expect(ys[1], 105);
    expect(ys[0], lessThanOrEqualTo(105 - altEtq));
    expect(ys[2], greaterThanOrEqualTo(105 + altEtq));
    expect(ys[3], 300);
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
    expect(rotuloDaEntrada(m['posicao'] as Map), '▲ Comprado 0,0035'); // na linha de entrada do gráfico
    expect(rotuloDaEntrada({'direcao': 'baixa', 'q': 1250.0}), '▼ Vendido 1.250');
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

  testWidgets('"Por que entrou?" não aparece mais', (t) async {
    final (_, ev) = await montar(t, fixture('mesa_inicio'));
    await t.tap(find.text('COMPRAR'));
    await t.pump();
    expect(find.text('Por que entrou?'), findsNothing);
    expect(ev.where((e) => e['evento'] == 'motivo'), isEmpty);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('golpes: cada um passa por todas as fases, entra e desiste, sem quebrar', (t) async {
    await t.runAsync(PecasPersonagem.carregar);
    for (final z in const [Size(320, 560), Size(411, 914), Size(800, 1000)]) {
      t.view.physicalSize = z;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final g in [...golpesConhecidos, golpeDe('novo')]) {
        for (final fim in [true, false]) {
          Widget w(bool? f) => MaterialApp(home: GolpeEspecial(key: ValueKey('$g$fim'), golpe: g, nome: 'Rompimento', compra: true, nivel: 5, bonus: 12, avatar: null, jogador: 'Ana', decorridoMs: 0, restanteMs: 20000, fim: f));
          await t.pumpWidget(w(null));
          for (var i = 0; i < 20; i++) {
            await t.pump(const Duration(milliseconds: 230));
          }
          final n = t.getRect(find.byKey(const Key('golpe_bonus')));
          expect(n.left >= -z.width * .06 && n.right <= z.width * 1.06, isTrue, reason: '$g $z $n'); // o número inteiro na tela
          await t.pumpWidget(w(fim));
          for (var i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 180));
          }
          expect(t.takeException(), isNull);
        }
      }
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('golpe especial: o adversário vê a cena enquanto o dono decide, e o desfecho some sozinho', (t) async {
    final base = {...fixture('mesa_posicao')..remove('tutorial'), 'pausada': true};
    Map<String, dynamic> ev(Map<String, dynamic> m, {int dec = 3000}) {
      final e = comSetup(m, dono: false);
      for (final x in {'nivel': 4, 'decorrido_ms': dec, 'restante_ms': 23000 - dec}.entries) {
        ((e['setup'] as Map)['evento'] as Map)[x.key] = x.value;
      }
      return e;
    }

    final (mesa, _) = await montar(t, base);
    for (final (estado, texto) in [('aceito', 'ENTROU NA COMPRA!'), ('recusado', 'DEIXOU PASSAR')]) {
      mesa.desenhar(ev(base));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(GolpeEspecial), findsOneWidget);
      expect(find.byType(JanelaSetup), findsNothing);
      expect(find.byKey(const Key('setup_pop')), findsNothing); // a faixa SETUP ATIVADO fica só para quem ativou
      expect(find.descendant(of: find.byKey(const Key('golpe_bonus')), matching: find.text('+4%')), findsWidgets);
      expect(find.text('MARTELO'), findsWidgets);
      expect(find.text('20'), findsOneWidget); // o relógio é o do servidor
      final fim = {...base, 'pausada': false, 'setup': {'evento': null, 'avisos': [], 'marcas': [{'id': 's1', 'candle': 1, 'preco': 50.0, 'direcao': 'alta', 'setup': 'martelo', 'estado': estado, 'meu': false}]}};
      mesa.desenhar(fim);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text(texto), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.byType(GolpeEspecial), findsNothing);
    }
    // partida ao vivo não pausa: nada cobre o gráfico, fica a janela pequena
    mesa.desenhar({...ev(base), 'pausada': false});
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(GolpeEspecial), findsNothing);
    expect(find.byType(JanelaSetup), findsOneWidget);
    mesa.desenhar(base);
    await t.pump(const Duration(seconds: 3));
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
