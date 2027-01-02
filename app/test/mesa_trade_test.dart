import 'dart:math';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/grafico_carta.dart';
import 'package:tickerhunters/mesa_pecas.dart';
import 'package:tickerhunters/cena_arte.dart';
import 'package:tickerhunters/evoluiu.dart';
import 'package:tickerhunters/mesa_trade.dart';
import 'package:tickerhunters/monitor_setup.dart';
import 'package:tickerhunters/procurar.dart';
import 'package:tickerhunters/som.dart';

Map<String, dynamic> _c(String id, String nome, String direcao, {int nv = 1, int frag = 0, int custo = 4, num? taxa}) => {
      'id': id, 'nome': nome, 'direcao': direcao, 'tipo': 'candle', 'nivel': nv, 'nivel_max': 5, 'frag': frag, 'custo': custo,
      'estatisticas': {'taxa': taxa, 'ativacoes': taxa == null ? 0 : 7},
      'carta': {'gatilho': 'Martelo (sombra inferior longa) formado em qualquer ponto do gráfico.', 'stop': 'Abaixo da mínima do padrão', 'alvo': '2 vezes o risco (2:1)'},
    };

/// Um servidor de mentira com as mesmas regras da mesa.
class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final chamadas = <String>[];
  bool cair = false;
  int? ts; // preço em T$ (nulo = servidor antigo, que não cobra)
  final cartas = [
    _c('martelo', 'Martelo', 'compra', nv: 3, frag: 12, custo: 12, taxa: 62),
    _c('engolfo_alta', 'Engolfo de Alta', 'compra', nv: 2, frag: 5, custo: 8, taxa: 55),
    _c('harami_alta', 'Harami de Alta', 'compra', taxa: 40),
    _c('estrela_cadente', 'Estrela Cadente', 'venda', nv: 2, taxa: 51),
    _c('ind_ifr', 'IFR', 'ambos', nv: 5, custo: 0),
  ];
  List<List<String>> decks = [['martelo', 'engolfo_alta', 'harami_alta'], ['ind_ifr'], []];
  int ativo = 0;

  Map<String, dynamic> _tudo() => jsonDecode(jsonEncode({
        'limite': 3,
        if (ts != null) 'saldo_ts': 4000,
        'total': 7,
        'itens': [for (final c in cartas) {...c, if (ts != null) 'ts': ts, 'equipado': decks[ativo].contains(c['id'])}],
        'bloqueados': [
          {'id': 'ind_macd', 'nome': 'MACD', 'direcao': 'ambos', 'frag': 0, 'custo': 1, 'liga_nome': 'Tubarão', 'trofeus': 2400, 'aberto': false},
          {'id': 'tres_corvos', 'nome': 'Três Corvos', 'direcao': 'venda', 'frag': 0, 'custo': 1, 'liga_nome': 'Sardinha', 'aberto': true},
        ],
        'equipados': decks[ativo], 'decks': decks, 'deck_ativo': ativo,
      }));

  @override
  Future<Map<String, dynamic>> get(String caminho) async => cair ? throw ApiErro('fora do ar', queda: true) : _tudo();

  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    chamadas.add('$caminho ${corpo ?? ''}');
    if (cair) throw ApiErro('Ainda faltam cartas para evoluir.');
    final d = decks[ativo];
    if (caminho == '/setups/deck') ativo = corpo!['n'];
    if (caminho == '/setups/montar') decks[ativo] = ['ind_ifr', 'martelo', 'engolfo_alta'];
    if (caminho == '/setups/equipar') corpo!['lugar'] < d.length ? d[corpo['lugar']] = corpo['id'] : d.add(corpo['id']);
    if (caminho == '/setups/evoluir') {
      final c = cartas.firstWhere((c) => c['id'] == corpo!['id']);
      c['frag'] -= c['custo'];
      c['nivel']++;
      c['custo'] = 16;
    }
    return _tudo();
  }
}

Future<void> _abre(WidgetTester t, Widget w, {Size tela = const Size(390, 760)}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: Scaffold(body: w)));
  await _passa(t);
}

Future<void> _passa(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> _toca(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _passa(t);
}

void main() {
  setUpAll(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
  });

  testWidgets('a mesa mostra as 3 cartas, a leitura e quantas podem evoluir', (t) async {
    await _abre(t, MesaTradeTela(api: _Api()));
    expect(find.descendant(of: find.byKey(const Key('mesa_biblioteca')), matching: find.text('5/7')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('mesa_prontas'))).data, '1');
    for (final n in ['MARTELO', 'ENGOLFO DE ALTA', 'HARAMI DE ALTA', 'PLANO A VAI PARA A PARTIDA', 'AVISA ALTA', 'AVISA QUEDA', 'Sua mesa não avisa quedas.']) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    for (final (k, n) in [('leitura_alta', '3 SETUPS'), ('leitura_queda', '0 SETUPS')]) {
      expect(find.descendant(of: find.byKey(Key(k)), matching: find.text(n)), findsOneWidget, reason: k);
    }
    expect(find.byKey(const Key('evoluir_martelo')), findsOneWidget);
    expect(find.byKey(const Key('evoluir_engolfo_alta')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('em tela alta os monitores crescem, sem sair da tela', (t) async {
    double alto() => t.getSize(find.byType(TelaMonitor).first).height;
    await _abre(t, MesaTradeTela(api: _Api()), tela: const Size(390, 600));
    final baixa = alto();
    await t.pumpWidget(const SizedBox());
    await _abre(t, MesaTradeTela(api: _Api()), tela: const Size(390, 740));
    expect(alto(), greaterThan(baixa * 1.15));
    final lados = [for (final e in find.byType(TelaMonitor).evaluate()) t.getRect(find.byWidget(e.widget))];
    expect(lados.map((r) => r.right).reduce(max) - lados.map((r) => r.left).reduce(min), greaterThan(390 * .92)); // os de baixo quase encostam nos lados
    for (final e in find.byType(TelaMonitor).evaluate()) {
      final r = t.getRect(find.byWidget(e.widget));
      expect(r.left >= 0 && r.right <= 390, isTrue, reason: '$r');
    }
    expect(t.getRect(find.byKey(const Key('mesa_montar'))).bottom, lessThan(740));
    expect(t.takeException(), isNull);
  });

  testWidgets('cada nível tem a sua moldura: na mesa, no detalhe e na troca', (t) async {
    final api = _Api();
    await _abre(t, MesaTradeTela(api: api));
    List<int> niveis() => [for (final m in t.widgetList<MolduraNivel>(find.byType(MolduraNivel))) m.nivel]..sort();
    expect(niveis(), [1, 2, 3]); // harami, engolfo e martelo
    await _toca(t, find.byKey(const Key('evoluir_martelo')));
    expect(api.cartas.first['nivel'], 4);
    await t.pumpWidget(const SizedBox());
    await _abre(t, MesaTradeTela(api: api));
    expect(niveis(), [1, 2, 4]); // evoluiu: a moldura muda
    await _toca(t, find.byKey(const Key('trocar_martelo')));
    expect(niveis(), contains(4));
    expect(t.takeException(), isNull);
  });

  testWidgets('evoluir custa T\$ de prêmios: mostra o preço, e só cobra depois de confirmar', (t) async {
    final api = _Api()..ts = 3000;
    await _abre(t, MesaTradeTela(api: api));
    await _toca(t, find.byKey(const Key('evoluir_martelo')));
    expect(find.byKey(const Key('evoluir_preco')), findsOneWidget);
    expect(find.text('3.000'), findsOneWidget);
    expect(find.text('Você tem T\$ 4.000 de prêmios'), findsOneWidget);
    await _toca(t, find.text('AGORA NÃO'));
    expect(api.chamadas, isEmpty);
    await _toca(t, find.byKey(const Key('evoluir_martelo')));
    await t.tap(find.byKey(const Key('evoluir_ok')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(api.chamadas, ['/setups/evoluir {id: martelo, ts: 3000}']);
    await t.tapAt(const Offset(20, 20));                                          // tocar adianta a cena
    await t.pump();
    await _toca(t, find.byKey(const Key('evoluiu_ok')));
  });

  testWidgets('sem T\$ suficiente: diz quanto falta e onde ganhar, sem chamar o servidor', (t) async {
    final api = _Api()..ts = 20000;
    await _abre(t, MesaTradeTela(api: api));
    await _toca(t, find.byKey(const Key('evoluir_martelo')));
    expect(find.text('Você tem T\$ 4.000 de prêmios. Faltam 16.000.'), findsOneWidget);
    expect(find.text('Ganhe T\$ nos cofres, na liga e no Passe.'), findsOneWidget);
    await _toca(t, find.byKey(const Key('evoluir_ok')));
    expect(find.byKey(const Key('evoluir_preco')), findsNothing);
    expect(api.chamadas, isEmpty);
  });

  testWidgets('trocar de plano e montar para mim', (t) async {
    final api = _Api();
    await _abre(t, MesaTradeTela(api: api));
    await _toca(t, find.byKey(const Key('plano_1')));
    expect(api.chamadas, ['/setups/deck {n: 1}']);
    expect(find.text('FALTAM 2 SETUPS NO PLANO B'), findsOneWidget);
    expect(find.text('ESCOLHER SETUP'), findsNWidgets(2));
    await _toca(t, find.byKey(const Key('plano_1')));                            // já está nele: não chama de novo
    expect(api.chamadas.length, 1);
    await _toca(t, find.byKey(const Key('mesa_montar')));
    expect(api.chamadas.last, startsWith('/setups/montar'));
    expect(find.text('Mesa equilibrada: cobre alta e queda.'), findsOneWidget);
  });

  testWidgets('trocar carta: entra exatamente no monitor tocado, mesmo no monitor torto', (t) async {
    final api = _Api();
    await _abre(t, MesaTradeTela(api: api));
    await _toca(t, find.byKey(const Key('trocar_engolfo_alta')));
    expect(find.text('SAI DA MESA'), findsOneWidget);
    expect(find.byKey(const Key('troca_harami_alta')), findsNothing);             // só aparece quem está fora da mesa
    await _toca(t, find.byKey(const Key('filtro_compra')));
    expect(find.text('Nenhum setup deste tipo fora da mesa.'), findsOneWidget);
    await _toca(t, find.byKey(const Key('filtro_venda')));
    await _toca(t, find.byKey(const Key('troca_estrela_cadente')));
    expect(find.text('AVISA ALTA: 3'), findsOneWidget);
    expect(find.text('AVISA QUEDA: 0'), findsOneWidget);
    await _toca(t, find.byKey(const Key('troca_colocar')));
    expect(api.chamadas, ['/setups/equipar {id: estrela_cadente, lugar: 1}']);
    expect(api.decks[0], ['martelo', 'estrela_cadente', 'harami_alta']);
    expect(find.text('MINHA MESA'), findsOneWidget);                              // voltou
    expect(find.text('ESTRELA CADENTE'), findsOneWidget);
  });

  testWidgets('evoluir: só com o toque, mostra o nível novo e o bônus', (t) async {
    final api = _Api();
    await _abre(t, MesaTradeTela(api: api));
    await t.tap(find.byKey(const Key('evoluir_martelo')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('moldura_nv3')), findsWidgets);
    await t.pump(const Duration(milliseconds: 1400));                             // a moldura antiga se quebra e a nova aparece
    expect(find.descendant(of: find.byType(EvoluiuTela), matching: find.byKey(const Key('moldura_nv4'))), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2400));
    expect(t.widget<LetraRelevo>(find.byKey(const Key('evoluiu_nivel'))).t, 'NÍVEL 4');
    expect(t.widget<LetraRelevo>(find.byKey(const Key('evoluiu_bonus'))).t, '+4%');
    expect(find.byKey(const Key('evoluiu_maximo')), findsNothing);
    await _toca(t, find.byKey(const Key('evoluiu_ok')));
    expect(api.chamadas, ['/setups/evoluir {id: martelo}']);
    expect(find.descendant(of: find.byKey(const Key('mesa_nivel_martelo')), matching: find.text('4')), findsOneWidget);
    expect(find.byKey(const Key('evoluir_martelo')), findsNothing);
    expect(find.byKey(const Key('mesa_prontas')), findsNothing);
  });

  testWidgets('se o servidor recusa a evolução, aparece o motivo e nada muda', (t) async {
    final api = _Api();
    await _abre(t, MesaTradeTela(api: api));
    api.cair = true;
    await _toca(t, find.byKey(const Key('evoluir_martelo')));
    expect(find.text('Ainda faltam cartas para evoluir.'), findsOneWidget);
    expect(find.byKey(const Key('evoluiu_nivel')), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('mesa_nivel_martelo')), matching: find.text('3')), findsOneWidget);
  });

  testWidgets('biblioteca: prontas na frente, filtro e cartas para descobrir', (t) async {
    await _abre(t, MesaTradeTela(api: _Api()), tela: const Size(390, 1400));
    await _toca(t, find.byKey(const Key('mesa_biblioteca')));
    for (final n in ['PRONTO PARA EVOLUIR', 'MEUS SETUPS', 'PARA DESCOBRIR', 'LIBERA COM 2.400 TROFÉUS', 'SAI NOS COFRES E NAS VITÓRIAS', 'MÁX']) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    expect(find.text('NA MESA'), findsNWidgets(2));                               // o Martelo mostra EVOLUIR no lugar
    expect(t.getTopLeft(find.byKey(const Key('bib_martelo'))).dy, lessThan(t.getTopLeft(find.byKey(const Key('bib_engolfo_alta'))).dy));
    await _toca(t, find.byKey(const Key('filtro_venda')));
    expect(find.byKey(const Key('bib_martelo')), findsNothing);
    expect(find.byKey(const Key('bib_estrela_cadente')), findsOneWidget);
    await _toca(t, find.byKey(const Key('bib_tres_corvos')));
    expect(find.text('COMO LIBERAR'), findsOneWidget);
    expect(find.byKey(const Key('det_colocar')), findsNothing);
  });

  testWidgets('detalhe: textos curtos, em que plano está e escolher quem sai', (t) async {
    final api = _Api();
    final m = MesaDados(api);
    await m.carregar();
    await _abre(t, CartaDetalheTela(m: m, id: 'martelo'), tela: const Size(390, 844));
    for (final n in ['62%', 'PLANO A', 'Avisa: candle com sombra longa embaixo', 'Stop: abaixo da mínima', 'Alvo: 2 vezes o risco', '+3% no lucro', '+4% no lucro', '12/12 SETUPS']) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    await _abre(t, CartaDetalheTela(key: UniqueKey(), m: m, id: 'ind_ifr'), tela: const Size(390, 844));
    expect(find.text('NÍVEL MÁXIMO'), findsOneWidget);
    await _toca(t, find.byKey(const Key('det_colocar')));
    expect(find.text('QUAL SETUP SAI DA MESA?'), findsOneWidget);
    await _toca(t, find.byKey(const Key('sai_2')));
    expect(api.chamadas, ['/setups/equipar {id: ind_ifr, lugar: 2}']);
    expect(find.text('A, B'), findsOneWidget);
  });

  testWidgets('sem internet: aviso e tentar de novo', (t) async {
    final api = _Api()..cair = true;
    await _abre(t, MesaTradeTela(api: api));
    expect(find.bySemanticsLabel('Sem conexão'), findsOneWidget);
    api.cair = false;
    await _toca(t, find.text('TENTAR DE NOVO'));
    expect(find.text('MINHA MESA'), findsOneWidget);
  });

  testWidgets('antes da batalha: mesa incompleta oferece montar na hora', (t) async {
    final api = _Api()..ativo = 2;
    bool? pode;
    await _abre(t, Builder(builder: (c) => TextButton(onPressed: () async => pode = await setupsProntos(c, api), child: const Text('ir'))));
    await _toca(t, find.text('ir'));
    expect(find.textContaining('Faltam 3 setups'), findsOneWidget);
    api.cair = true;
    await _toca(t, find.text('MONTAR PARA MIM'));
    expect(find.textContaining('Não foi possível montar agora'), findsOneWidget);
    expect(pode, isNull);                                          // continua no aviso, para tentar de novo
    api.cair = false;
    await _toca(t, find.text('MONTAR PARA MIM'));
    expect(find.text('Boa batalha!'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await _passa(t);
    expect(pode, isTrue);
    expect(api.decks[2].length, 3);
  });

  testWidgets('mesa incompleta: fechar não entra na partida, e cabe em tela pequena e no tablet', (t) async {
    for (final z in const [Size(320, 568), Size(390, 844), Size(800, 1280)]) {
      final api = _Api()..ativo = 2;
      api.decks[2] = ['martelo', 'ind_ifr'];
      bool? pode;
      await _abre(t, Builder(key: UniqueKey(), builder: (c) => TextButton(onPressed: () async => pode = await setupsProntos(c, api), child: const Text('ir'))), tela: z);
      await _toca(t, find.text('ir'));
      expect(t.takeException(), isNull);
      expect(find.text('Falta 1 setup para batalhar'), findsOneWidget);
      expect(find.byKey(const Key('mesa_falta_2')), findsOneWidget);
      expect(find.byKey(const Key('mesa_falta_1')), findsNothing);
      await _toca(t, find.byKey(const Key('mesa_fechar')));
      expect(pode, isFalse);
    }
  });

  for (final tela in const [Size(320, 480), Size(360, 560), Size(430, 860), Size(820, 1050)]) {
    testWidgets('as 4 telas cabem em ${tela.width.toInt()}x${tela.height.toInt()}', (t) async {
      final api = _Api(), m = MesaDados(api);
      await m.carregar();
      for (final w in [MesaTradeTela(api: api), TrocarCartaTela(m: m, lugar: 1), BibliotecaTela(m: m), CartaDetalheTela(m: m, id: 'martelo'), CartaDetalheTela(m: m, id: 'ind_macd')]) {
        await _abre(t, w, tela: tela);
        expect(t.takeException(), isNull, reason: '${w.runtimeType}');
      }
    });
  }

  test('a perspectiva leva os cantos do retângulo para os cantos do monitor', () {
    const q = [Offset(125, 732), Offset(542, 742), Offset(542, 979), Offset(125, 1000)];
    final m = perspectiva(417, 258, q);
    for (final (i, o) in const [Offset.zero, Offset(417, 0), Offset(417, 258), Offset(0, 258)].indexed) {
      expect((MatrixUtils.transformPoint(m, o) - q[i]).distance, lessThan(0.01));
    }
  });

  testWidgets('o gráfico de toda carta desenha nos 3 tamanhos', (t) async {
    const ids = ['martelo', 'estrela_cadente', 'enforcado', 'martelo_invertido', 'engolfo_alta', 'engolfo_baixa', 'penetracao', 'nuvem_negra', 'harami_alta', 'estrela_manha', 'estrela_noite', 'tres_soldados', 'tres_corvos', 'larry_williams', 'turtle_trading', 'mark_minervini', 'setup_classico', 'ind_mm_cruzamento', 'ind_ifr', 'ind_tendencia', 'ind_vwap', 'ind_volume', 'ind_adx', 'ind_macd', 'ind_obv', 'ind_ichimoku', 'ind_fibonacci', 'ind_poc', 'ind_gap', 'carta_nova_sem_desenho'];
    expect(ids.length, 30);
    await t.pumpWidget(MaterialApp(home: SingleChildScrollView(child: Wrap(children: [for (final i in ids) for (final k in TelaGrafico.values) CustomPaint(size: const Size(120, 70), painter: GraficoCarta(i, tela: k))]))));
    expect(t.takeException(), isNull);
  });
}
