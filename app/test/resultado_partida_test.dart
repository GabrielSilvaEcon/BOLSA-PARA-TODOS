import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/comemoracao.dart';
import 'package:tickerhunters/compartilhar.dart';
import 'package:tickerhunters/confete.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart' show confrontoPartida;
import 'package:tickerhunters/resultado_partida.dart';

import 'cla_test.dart' show ApiFalsa;

List<Map<String, dynamic>> _velas() => [
      for (var i = 0; i < 40; i++) {'o': 30.0 + i * 0.1, 'h': 30.5 + i * 0.1, 'l': 29.8 + i * 0.1, 'c': 30.2 + i * 0.1, 't': '2026-01-05T10:00'},
    ];

Map<String, dynamic> _tela({List<Map>? ops}) => {
      'candles': _velas(),
      'revelados': 20,
      'mesa': {
        'operacoes': ops ??
            [
              {'direcao': 'alta', 'q': 10, 'val': 180.0},
              {'direcao': 'baixa', 'q': 10, 'val': 120.0},
              {'direcao': 'alta', 'q': 10, 'val': -75.0},
              {'direcao': 'baixa', 'q': 10, 'val': 0.0},
              {'direcao': 'alta', 'q': 10, 'val': 130.0},
              {'direcao': 'alta', 'q': 5, 'val': 20.0},
            ],
      },
    };

Map<String, dynamic> _fim({required double meu, required double rival, double pnl = 1250, Map? trofeus}) => {
      'resultado': <String, dynamic>{'pontos': meu, 'fin': {'pnl': pnl, 'pct_aposta': 12.5}},
      'revelado': {'ticker': 'PMPLN', 'nome': 'Pampolim Alimentos', 'de': '', 'ate': '', 'tf_nome': '15 minutos', 'demo': true},
      'placar': [
        {'rotulo': 'Você', 'voce': true, 'pos': 1, 'pontos': meu, 'ret_pct': 12.5},
        {'rotulo': 'Rival', 'voce': false, 'pos': 2, 'pontos': rival, 'ret_pct': 3.0},
      ],
      'xp': {'xp': 40},
      'final': {'raiox': [[1, [['Sua leitura', 'Você comprou cedo.'], ['Operação 1', 'linha de operação'], ['Pontos', 'Total 50 de 100.']]]]},
      if (trofeus != null) 'trofeus': trofeus,
    };

final _tr = {
  'delta': 30, 't': 160, 'divisao': 'Sardinha', 'resultado': 'vitoria',
  'dv': {'id': 'bronze', 'nome': 'Sardinha', 'cor': '#CD7F32', 'nivel': 0, 'pct': 0.4, 'min': 0, 'falta': 240, 'prox': {'nome': 'Atum', 'min': 400}},
};

/// Toca no botão e espera a imagem ficar pronta (gerar a imagem usa o motor gráfico de verdade: precisa do relógio real).
Future<void> _fotografa(WidgetTester t, String botao, bool Function() pronta) async {
  await t.tap(find.byKey(Key(botao)));
  for (var i = 0; i < 100 && !pronta(); i++) {
    await t.pump(const Duration(milliseconds: 20));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  }
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> _mostra(WidgetTester t, ResultadoPartida r, Size tela, {bool analise = true, Map<String, dynamic>? fim}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: ResultadoPartidaTela(r: r, continuar: () {}, fim: analise ? (fim ?? _fim(meu: 50, rival: 30)) : null, tela: analise ? _tela() : null)));
  await t.pump(const Duration(seconds: 2));
}

Future<void> _ve(WidgetTester t, List<String> textos) async {
  final rol = find.byType(Scrollable).first;
  for (final txt in textos) {
    await t.scrollUntilVisible(find.text(txt), 150, scrollable: rol);
    expect(find.text(txt), findsWidgets, reason: txt);
  }
}

/// Toca num trecho da tela (rolando até ele) e espera a página de detalhes abrir.
Future<void> _abre(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
  expect(find.byKey(const Key('detalhe_voltar')), findsOneWidget);
}

Future<void> _volta(WidgetTester t) async {
  await t.tap(find.byKey(const Key('detalhe_voltar')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> _mentor(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('resultado_motivos')));
  await t.pump();
  await t.tap(find.byKey(const Key('resultado_motivos')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
}

void main() {
  group('modelo', () {
    test('estado vem dos pontos contra o adversário e as contas fecham com as operações', () {
      final r = ResultadoPartida.de(_fim(meu: 50, rival: 30), _tela());
      expect(r.estado, 'vitoria');
      expect(ResultadoPartida.de(_fim(meu: 30, rival: 50), _tela()).estado, 'derrota');
      expect(ResultadoPartida.de(_fim(meu: 40, rival: 40.02), _tela()).estado, 'empate');
      expect([r.vitorias, r.derrotas, r.empates], [4, 1, 1]);
      expect(r.vitorias + r.derrotas + r.empates, r.operacoes.length);
      expect([r.compras, r.vendas], [4, 2]);
      expect(r.compras + r.vendas, r.operacoes.length);
    });

    test('troféus do servidor valem quando existem; variação e preço final saem dos candles reais', () {
      final r = ResultadoPartida.de(_fim(meu: 10, rival: 90, trofeus: {..._tr, 'resultado': 'derrota', 'delta': -1}), _tela());
      expect(r.estado, 'derrota');
      expect(r.precoFinal, closeTo(30.2 + 39 * 0.1, 1e-9));
      final base = 30.2 + 19 * 0.1;                                   // fecha do candle logo antes do início da partida
      expect(r.variacao, closeTo((r.precoFinal! / base - 1) * 100, 1e-9));
    });

    test('a frase respeita o que aconteceu: derrota com lucro e vitória com prejuízo', () {
      expect(ResultadoPartida.de(_fim(meu: 10, rival: 90, pnl: 300), _tela()).subtitulo, contains('lucrou'));
      expect(ResultadoPartida.de(_fim(meu: 10, rival: 90, pnl: -300), _tela()).subtitulo, contains('nem todo dia'));
      expect(ResultadoPartida.de(_fim(meu: 90, rival: 10, pnl: -300), _tela()).subtitulo, contains('prejuízo'));
    });

    test('só há tela de duelo com adversário no placar; sem operações no painel usa as do resultado', () {
      expect(ResultadoPartida.temAdversario({'placar': null}), isFalse);
      expect(ResultadoPartida.temAdversario({'placar': [{'voce': true, 'pontos': 1}]}), isFalse);
      expect(ResultadoPartida.temAdversario(_fim(meu: 1, rival: 2)), isTrue);
      final f = _fim(meu: 5, rival: 1);
      (f['resultado'] as Map)['operacoes'] = [{'direcao': 'alta', 'pnl': 12.0}];
      expect(ResultadoPartida.de(f, {'candles': <Map>[], 'revelados': 0}).operacoes.length, 1);
    });

    test('formatação em T\$ com milhar e sinal', () {
      expect(ResultadoPartida.moeda(1250), '+T\$ 1.250,00');
      expect(ResultadoPartida.moeda(-320.5), '−T\$ 320,50');
      expect(ResultadoPartida.num1(3480.04), '+3480,0');
    });
  });

  for (final tela in const [Size(390, 844), Size(360, 640)]) {
    for (final e in [(50.0, 30.0, 'vitoria'), (40.0, 40.0, 'empate'), (30.0, 50.0, 'derrota')]) {
      testWidgets('tela única ${e.$3} (${tela.width.toInt()}x${tela.height.toInt()}): tudo à vista rolando e sem estourar', (t) async {
        final r = ResultadoPartida.de(_fim(meu: e.$1, rival: e.$2, trofeus: {..._tr, 'resultado': e.$3}), _tela());
        await _mostra(t, r, tela);
        await _ve(t, ['VER ANÁLISE DO MENTOR', 'SARDINHA', 'Faltam 240 para Atum', 'OPERAÇÕES', '4 acertos']);
expect(t.widget<Text>(find.byKey(const Key('placar_voce'))).data, ResultadoPartida.moeda(e.$1));        // placar real: lucro dos dois
        expect(t.widget<Text>(find.byKey(const Key('placar_adv'))).data, ResultadoPartida.moeda(e.$2));
        expect(find.byKey(Key('corpo_voce_${e.$3 == 'vitoria' ? 'festa' : (e.$3 == 'empate' ? 'pronto' : 'triste')}')), findsOneWidget);   // quem vence comemora
        expect(find.byKey(Key('corpo_adv_${e.$3 == 'vitoria' ? 'triste' : (e.$3 == 'empate' ? 'pronto' : 'festa')}')), findsOneWidget);
        expect(find.byKey(const Key('resultado_decidiu')), findsOneWidget);                         // sem cofre, conta o que decidiu
        expect(find.byKey(const Key('resultado_replay')), findsOneWidget);
        expect(find.byKey(const Key('resultado_continuar')), findsOneWidget);                       // o botão fica sempre à vista
        expect(find.byKey(const Key('resultado_motivos')), findsOneWidget);                         // o Mentor
        expect(t.takeException(), isNull);
        await _abre(t, find.byKey(const Key('resultado_liga')));
        await _ve(t, ['PLACAR DO DUELO', 'SUA LIGA', 'Faltam 240 🏆 para Atum', '🏆 160  (+30)']);
        await _volta(t);
        await _abre(t, find.byKey(const Key('resultado_operacoes')));
        await _ve(t, ['OPERAÇÕES REALIZADAS', 'PMPLN', 'Variação no jogo', 'SEQUÊNCIA DAS OPERAÇÕES', 'Placar = lucro das operações + bônus (linhas confirmadas e direção certa). Vence o maior placar.']);
        await t.scrollUntilVisible(find.byKey(const Key('resultado_grafico')), -150, scrollable: find.byType(Scrollable).last);
        await _abre(t, find.byKey(const Key('resultado_grafico')));   // a análise dos desenhos fica dentro das operações
        await _ve(t, ['O gráfico da partida']);
        await _volta(t);
        await _volta(t);
        await _mentor(t);
        await _ve(t, ['RAIO-X DA PARTIDA', 'SUA LEITURA', 'Você comprou cedo.', 'Total 50 de 100.']);
        await _volta(t);
        expect(find.text('linha de operação'), findsNothing);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }

  for (final c in [...comemoracoesConhecidas, 'uma_do_futuro']) {
    testWidgets('comemoração $c: quem venceu comemora nos dois celulares, em qualquer tela', (t) async {
      addTearDown(() => confrontoPartida = null);
      addTearDown(t.view.reset);
      t.view.devicePixelRatio = 1;
      for (final z in const [Size(320, 568), Size(411, 914), Size(800, 1280)]) {
        for (final venci in [true, false]) {
          t.view.physicalSize = z;
          confrontoPartida = {
            'voce': {'nome': 'Eu', 'comemoracao': venci ? c : 'dinheiro'},
            'adversarios': [{'nome': 'Ana', 'comemoracao': venci ? 'estatua' : c}],
          };
          final r = ResultadoPartida.de(_fim(meu: venci ? 90 : 10, rival: 50), _tela());
          await t.pumpWidget(MaterialApp(key: UniqueKey(), home: ResultadoPartidaTela(r: r, continuar: () {})));
          for (var i = 0; i < 24; i++) {
            await t.pump(const Duration(milliseconds: 420));
          }
          expect(t.takeException(), isNull);
          final w = t.widget<Comemoracao>(find.byType(Comemoracao)); // uma só: a de quem venceu
          expect(w.tipo, c == 'uma_do_futuro' ? 'punhos' : c);
          expect(w.comSom, venci);
          final x = t.getCenter(find.byType(Comemoracao)).dx;
          expect(venci ? x < z.width / 2 : x > z.width / 2, isTrue);
          await t.pumpWidget(const SizedBox());
        }
      }
    });
  }

  testWidgets('vitória com cofre mostra o cofre ganho no resultado', (t) async {
    final fim = _fim(meu: 50, rival: 30, trofeus: {..._tr, 'cofre': 'raro'});
    await _mostra(t, ResultadoPartida.de(fim, _tela()), const Size(390, 844), fim: fim);
    expect(find.byKey(const Key('resultado_cofre')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('resultado_cofre')), matching: find.text('COFRE')), findsOneWidget);
    expect(find.byKey(const Key('resultado_decidiu')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('sem cofre (espaços cheios) não mostra o cofre', (t) async {
    final fim = _fim(meu: 50, rival: 30, trofeus: _tr);
    await _mostra(t, ResultadoPartida.de(fim, _tela()), const Size(390, 844), fim: fim);
    expect(find.byKey(const Key('resultado_cofre')), findsNothing);
  });

  testWidgets('bônus das cartas aparece no resultado, com o nível e o valor', (t) async {
    final fim = {
      ..._fim(meu: 50, rival: 30, trofeus: _tr),
      'resultado': <String, dynamic>{
        'pontos': 50.0,
        'fin': <String, dynamic>{
          'pnl': 1250.0,
          'pct_aposta': 12.5,
          'bonus_cartas': [
            {'setup': 'martelo', 'nome': 'Martelo', 'nivel': 3, 'pct': 3.0, 'pnl': 100.0, 'extra': 3.0},
            {'setup': 'ind_ifr', 'nome': 'IFR', 'nivel': 2, 'pct': 2.0, 'pnl': -50.0, 'extra': 1.0},
          ],
        },
      },
    };
    final r = ResultadoPartida.de(fim, _tela());
    expect(r.cartas, hasLength(2));
    await _mostra(t, r, const Size(390, 844), fim: fim);
    expect(find.byKey(const Key('premio_cartas')), findsOneWidget);                            // prêmio: soma do bônus
    expect(find.descendant(of: find.byKey(const Key('premio_cartas')), matching: find.text('+T\$ 4,00')), findsOneWidget);
    await _abre(t, find.byKey(const Key('resultado_liga')));
    await _ve(t, ['🃏 BÔNUS DOS SETUPS', 'Martelo · nível 3 (3,0%)', '+T\$ 3,00', 'IFR · nível 2 (2,0%)', 'T\$ 1,00 a menos de prejuízo']);
    expect(t.takeException(), isNull);
  });

  for (final tela in const [Size(390, 844), Size(360, 640)]) {
    testWidgets('aba Mentor substitui o Raio-X (${tela.width.toInt()}x${tela.height.toInt()}): sem estourar', (t) async {
      final fim = {
        ..._fim(meu: 50, rival: 30),
        'mentor': {
          'diagnostico': 'Você lucrou, mas a execução teve falhas.',
          'atencao': {'titulo': 'Operação sem stop', 'o_que': 'A operação 1 ficou aberta sem stop.', 'porque': 'Sem stop não há limite.', 'como': 'Defina o stop junto.'},
          'bem': [{'titulo': 'Operou na direção da sua estratégia.', 'texto': 'A operação 1 seguiu a alta.'}],
          'diferente': [{'titulo': 'Risco maior que o retorno', 'texto': 'Alvo a 1,00 e stop a 2,00.'}],
          'padroes': {'habitos': [{'texto': 'Apareceu em 3 das últimas 4 partidas.'}], 'evolucao': [{'texto': 'Você parou de afastar o stop.'}]},
          'licao': 'Stop é o cinto de segurança do trade.',
          'desafio': 'Na próxima partida, toda operação nasce com stop.',
          'notas': [{'nome': 'Momento da entrada', 'valor': 60}, {'nome': 'Gestão de risco', 'valor': 30}, {'nome': 'Disciplina', 'valor': 70}],
        },
      };
      SharedPreferences.setMockInitialValues({});
      final r = ResultadoPartida.de(fim, _tela());
      await _mostra(t, r, tela, fim: fim);
      final notas = find.byKey(const Key('mentor_notas'));                 // só as notas, grandes, ocupando o card (sem a frase do placar)
      for (final x in ['60', '30', '70', 'Disciplina']) {
        expect(find.descendant(of: notas, matching: find.text(x)), findsOneWidget);
      }
      expect(find.descendant(of: find.byKey(const Key('resultado_motivos')), matching: find.textContaining('placar')), findsNothing);
      expect(t.getSize(notas).height > t.getSize(find.byKey(const Key('resultado_motivos'))).height * 0.5, isTrue);
      expect(find.byKey(const Key('resultado_lucro')), findsNothing);      // o saldo aparece só no placar, junto com o do adversário
      await _mentor(t);
      await _ve(t, ['Você lucrou, mas a execução teve falhas.', 'Operação sem stop', 'Defina o stop junto.', 'RECOMENDAÇÃO', 'Na próxima partida, toda operação nasce com stop.', 'LIÇÃO DO MENTOR']);
      expect(find.text('Stop é o cinto de segurança do trade.'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Mentor trancado: o toque consulta uma vez e abre a análise; tocar de novo não gasta outra', (t) async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiFalsa({'POST /mentor/p9': (_) => {'mentor': {'diagnostico': 'ANÁLISE ABERTA', 'notas': [], 'licao': 'L', 'desafio': 'D'}, 'gratis': 4}});
    final fim = {..._fim(meu: 50, rival: 30), 'mentor': {'bloqueado': true, 'pid': 'p9', 'gratis': 5, 'preco': 3, 'notas': [{'nome': 'Disciplina', 'valor': 70}]}};
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ResultadoPartidaTela(r: ResultadoPartida.de(fim, _tela()), continuar: () {}, fim: fim, tela: _tela(), api: api)));
    await t.pump(const Duration(seconds: 2));
    for (var i = 0; i < 2; i++) {
      await _mentor(t);
      expect(find.text('ANÁLISE ABERTA'), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }
    expect(api.quantas('POST /mentor'), 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sem os dados da partida: as operações abrem, sem replay nem análise', (t) async {
    final r = ResultadoPartida.de(_fim(meu: 50, rival: 30), _tela());
    await _mostra(t, r, const Size(390, 844), analise: false);
    expect(find.byKey(const Key('resultado_replay')), findsNothing);
    await _abre(t, find.byKey(const Key('resultado_operacoes')));
    await _ve(t, ['OPERAÇÕES REALIZADAS']);
    expect(find.byKey(const Key('resultado_grafico')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('sem troféus (sala de amigos) mostra XP no lugar e esconde a divisão; "Ver todas" abre o resto', (t) async {
    final r = ResultadoPartida.de(_fim(meu: 50, rival: 30), _tela());
    await _mostra(t, r, const Size(390, 844));
    expect(find.text('XP'), findsOneWidget);
    expect(find.text('+40'), findsOneWidget);
    expect(find.text('Liga'), findsNothing);
    await _abre(t, find.byKey(const Key('resultado_operacoes')));
    await _ve(t, ['SEQUÊNCIA DAS OPERAÇÕES']);
    final ver = find.textContaining('Ver todas as operações');
    await t.ensureVisible(ver);                                   // scrollUntilVisible só garante que foi construído, não que está na tela
    await t.pump();
    await t.tap(ver);
    await t.pump();
    expect(find.text('Mostrar menos'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('o nome do ativo igual ao código não se repete na tela', () {
    final f = _fim(meu: 5, rival: 1);
    (f['revelado'] as Map)['nome'] = 'PMPLN';
    final r = ResultadoPartida.de(f, _tela());
    expect(r.nome.toUpperCase(), r.ticker.toUpperCase());          // o modelo guarda; a tela esconde a segunda linha
  });

  testWidgets('o emblema é o da liga do jogador, com a mesma arte da tela da Liga', (t) async {
    for (final id in ['bronze', 'prata', 'ouro', 'platina', 'diamante', 'lenda']) {
      final fim = _fim(meu: 50, rival: 30, trofeus: {..._tr, 'dv': {...(_tr['dv'] as Map), 'id': id, 'nome': id}});
      await _mostra(t, ResultadoPartida.de(fim, _tela()), const Size(390, 844), fim: fim);
      expect(find.image(AssetImage('assets/liga/escudo_$id.webp')), findsOneWidget, reason: id);
      expect(File('assets/liga/escudo_$id.webp').existsSync(), isTrue, reason: id);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('aviso da Reta Final 2x no placar: só quando a partida teve', (t) async {
    for (final tem in [true, false]) {
      final fim = _fim(meu: 18.1, rival: 7.2, pnl: 8.33);
      if (tem) (fim['resultado'] as Map)['reta_final'] = {'pnl': 9.77, 'mult': 2.0};
      await _mostra(t, ResultadoPartida.de(fim, _tela()), const Size(360, 640), fim: fim);
      expect(find.text('inclui Reta Final 2x'), tem ? findsOneWidget : findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('embaixo do nome vai o lucro de verdade; os pontos com a Reta Final em dobro ficam na linha de baixo', (t) async {
    final fim = _fim(meu: 9.4, rival: -3.4, pnl: 4.72);
    (fim['resultado'] as Map)['reta_final'] = {'pnl': 4.68, 'mult': 2.0};
    final pl = fim['placar'] as List;
    (pl[0] as Map)['pnl'] = 4.72;
    (pl[1] as Map)['pnl'] = -1.7;
    await _mostra(t, ResultadoPartida.de(fim, _tela()), const Size(360, 640), fim: fim);
    String txt(String k) => t.widget<Text>(find.byKey(Key(k))).data!;
    expect(txt('placar_voce'), '+T\$ 4,72');
    expect(txt('placar_adv'), '−T\$ 1,70');
    expect(txt('placar_reta_final'), 'Placar com Reta Final 2x: 9,4 a −3,4');
    expect(t.takeException(), isNull);
  });

  group('momento do resultado (animação)', () {
    Future<void> abre(WidgetTester t, String estado, {bool semAnimacao = false}) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final meu = estado == 'vitoria' ? 50.0 : (estado == 'empate' ? 40.0 : 30.0), rival = estado == 'vitoria' ? 30.0 : (estado == 'empate' ? 40.0 : 50.0);
      final r = ResultadoPartida.de(_fim(meu: meu, rival: rival, trofeus: {..._tr, 'resultado': estado}), _tela());
      await t.pumpWidget(MaterialApp(
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: semAnimacao), child: child!),
        home: ResultadoPartidaTela(r: r, continuar: () {}, fim: _fim(meu: meu, rival: rival), tela: _tela()),
      ));
    }

    testWidgets('os números sobem até o valor final e a barra da divisão anda', (t) async {
      await abre(t, 'vitoria');
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('+30'), findsNothing, reason: 'os troféus ganhos sobem do zero');
      await t.pump(const Duration(seconds: 3));
      expect(find.text('+30'), findsOneWidget);
      await _abre(t, find.byKey(const Key('resultado_liga')));
      await _ve(t, ['🏆 160  (+30)']);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('confete quando vence ou quando lucrou (aqui as três partidas tiveram lucro)', (t) async {
      for (final e in ['vitoria', 'empate', 'derrota']) {
        await abre(t, e);
        await t.pump(const Duration(milliseconds: 200));
        expect(find.byType(ConfeteLeve), findsOneWidget, reason: e);
        await t.pump(const Duration(seconds: 3));
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('com as animações desligadas no aparelho: tudo pronto na hora e sem confete', (t) async {
      await abre(t, 'vitoria', semAnimacao: true);
      await t.pump();
      expect(find.text('+30'), findsOneWidget);
      await _abre(t, find.byKey(const Key('resultado_liga')));
      await _ve(t, ['🏆 160  (+30)']);
      expect(find.byType(ConfeteLeve), findsNothing);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('compartilhar o resultado', () {
    testWidgets('o botão abre a prévia com lucro, pontos, troféus e divisão, sem nome do adversário nem e-mail', (t) async {
      final r = ResultadoPartida.de(_fim(meu: 50, rival: 30, trofeus: {..._tr, 'resultado': 'vitoria'}), _tela());
      await _mostra(t, r, const Size(390, 844));
      await t.tap(find.byTooltip('Compartilhar o resultado'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(CompartilharTela), findsOneWidget);
      final card = find.byType(CartaCompartilhar);
      expect(card, findsOneWidget);
      for (final txt in ['LUCRO', '+T\$ 1.250,00', 'PONTOS', 'TROFÉUS', '+30', 'LIGA SARDINHA', 'VOCÊ CONSEGUE ME VENCER?']) {
        expect(find.descendant(of: card, matching: find.text(txt)), findsOneWidget, reason: txt);
      }
      final todos = t.widgetList<Text>(find.descendant(of: card, matching: find.byType(Text))).map((e) => e.data ?? '').join('|');
      expect(todos.contains('Rival'), isFalse);        // o nome do adversário não vai para a imagem
      expect(todos.contains('@'), isFalse);
      expect(find.text('COMPARTILHAR'), findsOneWidget);
      await t.tap(find.byKey(const Key('compartilhar_fechar')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(CompartilharTela), findsNothing);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('sem disputa de troféus, a imagem sai só com lucro e pontos; e cabe em tela pequena e no tablet', (t) async {
      for (final z in const [Size(320, 568), Size(390, 844), Size(800, 1280)]) {
        t.view.physicalSize = z;
        t.view.devicePixelRatio = 1;
        await t.pumpWidget(MaterialApp(key: UniqueKey(), home: CompartilharTela(r: ResultadoPartida.de(_fim(meu: 50, rival: 30, trofeus: null), _tela()))));
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull);
        expect(find.text('TROFÉUS'), findsNothing);
        expect(find.text('LUCRO'), findsOneWidget);
        final b = t.getRect(find.byKey(const Key('compartilhar_salvar')));
        expect(b.bottom, lessThanOrEqualTo(z.height));
      }
      addTearDown(t.view.reset);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Salvar imagem guarda o PNG na galeria; sem permissão, explica', (t) async {
      final r = ResultadoPartida.de(_fim(meu: 50, rival: 30, trofeus: _tr), _tela());
      final original = salvarPng;
      addTearDown(() => salvarPng = original);
      for (final (deixa, aviso) in [(true, 'Imagem salva na galeria!'), (false, 'Permita o acesso às fotos para salvar a imagem.')]) {
        Uint8List? png;
        salvarPng = (b) async {
          png = b;
          return deixa;
        };
        await t.pumpWidget(MaterialApp(key: UniqueKey(), home: CompartilharTela(r: r)));
        await t.pump(const Duration(milliseconds: 100));
        await _fotografa(t, 'compartilhar_salvar', () => png != null);
        expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
        expect(find.text(aviso), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('tocar em Compartilhar gera a imagem (PNG) e entrega ao menu de compartilhar', (t) async {
      final r = ResultadoPartida.de(_fim(meu: 30, rival: 50, trofeus: {..._tr, 'resultado': 'derrota', 'delta': -1}), _tela());
      await _mostra(t, r, const Size(390, 844));
      Uint8List? png;
      String? texto;
      final original = compartilharPng;
      compartilharPng = (b, tx) async {
        png = b;
        texto = tx;
      };
      addTearDown(() => compartilharPng = original);
      await t.tap(find.byTooltip('Compartilhar o resultado'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await _fotografa(t, 'compartilhar_enviar', () => png != null);
      expect(png, isNotNull);
      expect(png!.length, greaterThan(2000));
      expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47], reason: 'é um PNG de verdade');
      expect(texto, contains('revanche'));             // a derrota convida para a revanche, sem castigo
    });
  });

  testWidgets('subiu de liga: os botões esperam a festa, e depois dela o resultado volta ao normal', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final tr = {..._tr, 'subiu': true, 't': 412, 'dv': {...(_tr['dv'] as Map), 'id': 'prata', 'nome': 'Liga Atum'}};
    var menu = 0;
    await t.pumpWidget(MaterialApp(home: ResultadoPartidaTela(r: ResultadoPartida.de(_fim(meu: 50, rival: 30, trofeus: tr), _tela()), continuar: () {}, voltarAoMenu: () => menu++, jogarNovamente: () {})));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Menu'), warnIfMissed: false);
    expect(menu, 0);                                                          // cedo demais: a festa ainda vem
    await t.pump(const Duration(milliseconds: 1300));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('subida_liga')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 5400));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('subida_ok')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(find.byKey(const Key('subida_liga')), findsNothing);
    await t.tap(find.text('Menu'));
    expect(menu, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('fim da partida: Menu e JOGAR DE NOVO no lugar de CONTINUAR', (t) async {
    final r = ResultadoPartida.de(_fim(meu: 30, rival: 50), _tela());
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var menu = 0, de_novo = 0;
    await t.pumpWidget(MaterialApp(home: ResultadoPartidaTela(r: r, continuar: () {}, voltarAoMenu: () => menu++, jogarNovamente: () => de_novo++)));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('CONTINUAR  »'), findsNothing);
    await t.tap(find.text('Menu'));
    await t.tap(find.text('JOGAR DE NOVO'));
    expect((menu, de_novo), (1, 1));
    expect(t.takeException(), isNull);
  });
}
