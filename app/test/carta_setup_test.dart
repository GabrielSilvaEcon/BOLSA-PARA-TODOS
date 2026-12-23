import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/carta_setup.dart';

Map<String, dynamic> _setup(String id, {String rar = 'rara', String tipo = 'candle', String dir = 'compra', bool equipado = false}) => {
      'id': id, 'nome': 'Engolfo de Alta', 'subtitulo': 'Possível reversão de alta', 'raridade': rar, 'tipo': tipo, 'direcao': dir, 'equipado': equipado,
      'cores': {'principal': '#FF4D6D', 'brilho': '#FFC2CC'}, 'indicadores': ['Corpos dos dois últimos candles', 'Região de suporte marcada por você'], 'resumo': 'Resumo do padrão.',
      'estatisticas': {'ativacoes': 6, 'entradas': 4, 'recusadas': 1, 'expiradas': 1, 'com_resultado': 3, 'vitorias': 2, 'taxa': 67, 'retorno_medio': 1.25, 'lucro_total': 1409.75, 'melhor_entrada': -310.5},
      'carta': {
        'gatilho': 'Candle de alta que engole o de baixa, em um suporte marcado por você.', 'stop': 'Abaixo da menor mínima dos dois candles', 'alvo': '2 vezes o risco (2:1)', 'alvo_curto': 'Alvo 2:1',
        'melhor': 'Funciona melhor em suportes com confirmação de volume ou tendência.', 'autor': 'Padrão de candle clássico', 'regiao': 'Suporte', 'saida': 'Stop ou alvo',
      },
    };

/// Todo o texto que aparece na árvore de widgets (inclui Text.rich).
String _tudo(WidgetTester t) {
  final b = StringBuffer();
  for (final w in t.widgetList<Text>(find.byType(Text))) {
    b.writeln(w.data ?? w.textSpan?.toPlainText() ?? '');
  }
  return b.toString();
}

Future<void> _mostra(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(900, 1400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());                                   // desmonta tudo (inclusive pop-ups abertos) antes de montar a próxima
  await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: w))));
  await t.pump(const Duration(milliseconds: 300));
}

/// Abre o pop-up "Ver meu desempenho" do verso.
Future<void> _abreDesempenho(WidgetTester t) async {
  await t.tap(find.byKey(const Key('ver_desempenho')));
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  const ids = ['engolfo_alta', 'estrela_cadente', 'martelo', 'larry_williams', 'mark_minervini', 'setup_classico', 'turtle_trading'];

  testWidgets('frente (300 px): nome, tipo e descrição vêm do cadastro', (t) async {
    await _mostra(t, CartaSetup(setup: _setup('engolfo_alta'), largura: 300));
    final txt = _tudo(t);
    for (final s in ['Engolfo de Alta', 'CANDLE', 'Candle de alta que engole o de baixa, em um suporte marcado por você.']) {
      expect(txt, contains(s), reason: s);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('direção e tipo mudam o rótulo: venda, ambos e estratégia', (t) async {
    await _mostra(t, CartaSetup(setup: _setup('turtle_trading', tipo: 'estrategia', dir: 'ambos'), largura: 150));
    expect(_tudo(t), allOf(contains('ESTRATÉGIA'), contains('Ambos')));
    await _mostra(t, CartaSetup(setup: _setup('estrela_cadente', dir: 'venda'), largura: 150));
    expect(_tudo(t), contains('Venda'));
  });

  testWidgets('verso (300 px): como usar, entrada, stop, uso e os 6 números do jogador no pop-up (lucro em T\$)', (t) async {
    await _mostra(t, CartaSetup(setup: _setup('engolfo_alta'), largura: 300, verso: true));
    final txt = _tudo(t);
    for (final s in ['Engolfo de Alta', 'Como usar', 'Compra: Candle de alta que engole o de baixa, em um suporte marcado por você.', 'Stop: Abaixo da menor mínima dos dois candles', 'Funciona melhor em suportes com confirmação de volume ou tendência.', '4 entradas · 67% de acerto', 'Setup ainda bloqueado']) {
      expect(txt, contains(s), reason: s);
    }
    expect(txt, contains('Ver meu'));
    expect(find.byKey(const Key('barra_acerto')), findsNothing, reason: 'os números completos ficam no pop-up');
    await _abreDesempenho(t);
    expect(_tudo(t), contains('SEU DESEMPENHO'));
    expect(find.text('6', findRichText: true), findsOneWidget);                      // ativações
    expect(find.text('67%', findRichText: true), findsOneWidget);                    // acerto
    expect(find.text('+T\$ 1.409,75', findRichText: true), findsOneWidget);           // lucro total, com milhar e vírgula
    expect(find.text('+1,3%', findRichText: true), findsOneWidget);                  // retorno médio com uma casa, vírgula e sinal
    expect(find.text('−T\$ 310,50', findRichText: true), findsOneWidget);            // melhor entrada (aqui negativa: sinal de menos de verdade)
    expect(find.byKey(const Key('barra_acerto')), findsOneWidget);
    await t.tap(find.text('Fechar'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('SEU DESEMPENHO'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('verso: nível no losango com o bônus; sem acerto, sem barra no pop-up', (t) async {
    await _mostra(t, CartaSetup(setup: {..._setup('engolfo_alta'), 'nivel': 4}, largura: 300, verso: true));
    expect(find.text('4', findRichText: true), findsOneWidget);                     // nível no losango
    expect(_tudo(t), contains('Nível 4 · +4% de bônus'));
    final sem = _setup('martelo')..['estatisticas'] = {'ativacoes': 0, 'entradas': 0, 'taxa': null};
    await _mostra(t, CartaSetup(setup: sem, largura: 300, verso: true));
    expect(_tudo(t), contains('Sem entradas ainda'));
    await _abreDesempenho(t);
    expect(find.byKey(const Key('barra_acerto')), findsNothing);                     // sem acerto, sem barra
    expect(t.takeException(), isNull);
  });

  testWidgets('sem ativações ainda: zeros e traço, sem inventar acerto', (t) async {
    final s = _setup('martelo')..['estatisticas'] = {'ativacoes': 0, 'entradas': 0, 'taxa': null, 'retorno_medio': null, 'lucro_total': null, 'melhor_entrada': null};
    await _mostra(t, CartaSetup(setup: s, largura: 300, verso: true));
    await _abreDesempenho(t);
    expect(find.text('0', findRichText: true), findsNWidgets(2));
    expect(find.text('—', findRichText: true), findsNWidgets(4));                    // acerto, lucro, retorno médio e melhor entrada
    final sem = _setup('martelo')..remove('estatisticas');                          // servidor antigo: sem o campo
    await _mostra(t, CartaSetup(setup: sem, largura: 300, verso: true));
    await _abreDesempenho(t);
    expect(find.text('—', findRichText: true), findsNWidgets(4));
    final antigo = _setup('martelo')..['estatisticas'] = {'ativacoes': 3, 'entradas': 2, 'taxa': 50, 'retorno_medio': 0.5};      // partidas de antes do lucro ser guardado
    await _mostra(t, CartaSetup(setup: antigo, largura: 300, verso: true));
    await _abreDesempenho(t);
    expect(find.text('50%', findRichText: true), findsOneWidget);
    expect(find.text('—', findRichText: true), findsNWidgets(2));                    // lucro total e melhor entrada: sem dado, sem inventar zero
    expect(t.takeException(), isNull);
  });

  testWidgets('carta pequena (150 px) mostra o desenho, o nome, o tipo e o sentido (sem a descrição)', (t) async {
    await _mostra(t, CartaSetup(setup: _setup('engolfo_alta'), largura: 150));
    final txt = _tudo(t);
    expect(txt, allOf(contains('Engolfo de Alta'), contains('CANDLE'), contains('Compra')));
    expect(txt, isNot(contains('Candle de alta que engole')));
    await _mostra(t, CartaSetup(setup: _setup('engolfo_alta'), largura: 150, verso: true));
    expect(_tudo(t), isNot(contains('GATILHO')));
  });

  testWidgets('sem os textos curtos do servidor a carta não quebra (usa o resumo como gatilho)', (t) async {
    final s = _setup('martelo')..remove('carta');
    await _mostra(t, CartaSetup(setup: s, largura: 300, verso: true));
    expect(_tudo(t), contains('Resumo do padrão.'));
    expect(t.takeException(), isNull);
  });

  testWidgets('os 7 setups em 4 raridades, frente e verso, em 3 larguras, sem estourar', (t) async {
    for (final id in ids) {
      for (final rar in ['comum', 'rara', 'epica', 'lendaria']) {
        for (final w in [150.0, 230.0, 340.0]) {
          await _mostra(t, Column(mainAxisSize: MainAxisSize.min, children: [CartaSetup(setup: _setup(id, rar: rar), largura: w), CartaSetup(setup: _setup(id, rar: rar), largura: w, verso: true)]));
        }
      }
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('segurar a carta por 2 segundos vira para o verso; um toque no verso volta; tocar ou segurar pouco não vira', (t) async {
    await _mostra(t, CartaGirando(setup: _setup('engolfo_alta'), largura: 300));
    expect(_tudo(t), isNot(contains('Como usar')));
    expect(_tudo(t), contains('Segure o setup por 2 segundos'));
    await t.tap(find.byType(CartaSetup));                                      // um toque na frente não faz nada
    await t.pump(const Duration(milliseconds: 700));
    expect(_tudo(t), isNot(contains('Como usar')));
    var g = await t.startGesture(t.getCenter(find.byType(CartaSetup)));         // segura só 1 s e solta: não vira
    await t.pump(const Duration(milliseconds: 1000));
    await g.up();
    await t.pump(const Duration(milliseconds: 700));
    expect(_tudo(t), isNot(contains('Como usar')));
    g = await t.startGesture(t.getCenter(find.byType(CartaSetup)));             // segura 2 s: vira (com animação)
    await t.pump(const Duration(milliseconds: 50));                             // o relógio da animação só começa no primeiro quadro depois do toque
    await t.pump(const Duration(milliseconds: 1000));
    await t.pump(const Duration(milliseconds: 1100));
    await g.up();
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 700));
    expect(_tudo(t), contains('Como usar'));
    expect(_tudo(t), contains('Toque no setup para voltar'));
    await t.tap(find.byType(CartaSetup));                                      // um toque no verso volta para a frente
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 700));
    expect(_tudo(t), isNot(contains('Como usar')));
    expect(t.takeException(), isNull);
  });

  group('desempenho', () {
    Future<void> grade(WidgetTester t, {bool verso = false}) => _mostra(
        t,
        SingleChildScrollView(child: Wrap(children: [for (final id in ids) CartaSetup(setup: _setup(id), largura: 168, verso: verso), for (final id in ids) CartaSetup(setup: _setup(id, rar: 'epica'), largura: 168, verso: verso)])));

    testWidgets('reconstruir as mesmas cartas não mede o texto de novo (tamanho de letra em memória)', (t) async {
      await grade(t);
      final depoisDaPrimeira = TextoAjustado.calculos;
      await grade(t);                                   // outra árvore com as mesmas cartas
      await t.pumpWidget(const SizedBox());
      await grade(t);
      expect(TextoAjustado.calculos, depoisDaPrimeira, reason: 'a segunda montagem deveria usar a memória');
    });

    testWidgets('a virada não remonta nem mede nada a cada quadro: só a rotação muda', (t) async {
      await _mostra(t, CartaGirando(setup: _setup('engolfo_alta'), largura: 300));
      await t.tap(find.byType(CartaSetup));
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 700));               // verso montado pela primeira vez
      final aposPrimeira = TextoAjustado.calculos;
      for (var i = 0; i < 4; i++) {
        await t.tap(find.byType(CartaSetup));
        await t.pump(const Duration(milliseconds: 50));
        for (var q = 0; q < 12; q++) {
          await t.pump(const Duration(milliseconds: 50));          // 12 quadros de animação por virada
        }
      }
      expect(TextoAjustado.calculos, aposPrimeira, reason: 'quadros da animação não devem refazer medições de texto');
    });

    testWidgets('medida (só informativa, no teste e não no aparelho): montar 14 cartas', (t) async {
      final sw = Stopwatch()..start();
      await grade(t);
      final primeira = sw.elapsedMilliseconds;
      sw.reset();
      await t.pumpWidget(const SizedBox());
      await grade(t);
      final segunda = sw.elapsedMilliseconds;
      // ignore: avoid_print
      print('MEDIDA 14 cartas: 1ª montagem ${primeira} ms, 2ª montagem ${segunda} ms');
      expect(segunda, lessThanOrEqualTo(primeira + 50));
    });
  });

  testWidgets('carta nova: começa virada para baixo (dorso com o logo), vira e vira a carta de sempre', (t) async {
    await _mostra(t, CartaRevelando(setup: _setup('engolfo_alta'), largura: 230));
    expect(find.byKey(const Key('carta_dorso')), findsOneWidget);                  // entra mostrando só o dorso
    expect(_tudo(t), isNot(contains('Engolfo de Alta')));                          // a frente ainda não apareceu
    await t.pump(const Duration(milliseconds: 700));                               // passou o atraso: a virada começa, ainda de costas
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('carta_dorso')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1200));                              // virou
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('carta_dorso')), findsNothing);
    expect(_tudo(t), contains('Engolfo de Alta'));
    expect(_tudo(t), contains('Segure o setup por 2 segundos'));                   // agora é a CartaGirando normal
    expect(t.takeException(), isNull);
  });

  testWidgets('carta nova com efeitos reduzidos já entra de frente, sem virada', (t) async {
    t.view.physicalSize = const Size(900, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: MediaQuery(data: const MediaQueryData(disableAnimations: true, size: Size(900, 1400)), child: Scaffold(body: Center(child: CartaRevelando(setup: _setup('engolfo_alta'), largura: 230))))));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('carta_dorso')), findsNothing);
    expect(_tudo(t), contains('Engolfo de Alta'));
    expect(t.takeException(), isNull);
  });
}
