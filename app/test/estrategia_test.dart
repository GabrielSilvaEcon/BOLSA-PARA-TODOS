import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/estrategia.dart';
import 'package:tickerhunters/grafico/grafico.dart';
import 'package:tickerhunters/pecas_ouro.dart';

class _ApiFalsa extends Api {
  _ApiFalsa() : super(tokenAtual: () => null);
  final posts = <(String, Map<String, dynamic>?)>[];
  bool recusa = false;
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    posts.add((caminho, corpo));
    if (recusa) throw ApiErro('Sem conexão.');
    return {'fase': 'operacao'};
  }
}

void main() {
  final velas = [for (var i = 0; i < 90; i++) {'o': 30.0 + i % 9 * .2, 'h': 31.0 + i % 9 * .2, 'l': 29.5 + i % 9 * .2, 'c': 30.4 + i % 7 * .15, 'v': 1000, 't': '10:00'}];

  Future<(_ApiFalsa, List<Map>)> abre(WidgetTester t, {Size tela = const Size(390, 844), Map<String, dynamic> mais = const {}}) async {
    t.view.physicalSize = tela;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    final respostas = <Map>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: EstrategiaView(api: api, base: '/trade/p1', args: {'ticker': 'Ativo oculto', 'tf_nome': '5 minutos', 'candles': velas, 'seg': 28, ...mais}, aoResponder: respostas.add, aoVoltar: () {})),
    ));
    await t.pump(const Duration(milliseconds: 1300));
    return (api, respostas);
  }

  Future<void> toca(WidgetTester t, String k) async {
    await t.tap(find.byKey(Key(k)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> marca(WidgetTester t, double y) async {
    final g = t.getRect(find.byType(GraficoNativo));
    await t.tapAt(Offset(g.left + g.width * .3, g.top + g.height * y));
    await t.pump();
    await t.pump(const Duration(milliseconds: 800));
  }

  for (final tela in const [Size(390, 844), Size(360, 640), Size(844, 390), Size(820, 1180), Size(1180, 820)]) {
    testWidgets('estratégia sem estourar em ${tela.width.toInt()}x${tela.height.toInt()}, escolhendo, avisando e esperando', (t) async {
      await abre(t, tela: tela);
      expect(find.text('Ativo oculto · 5 minutos · simulado'), findsOneWidget);
      expect(find.text('Para onde o preço vai?'), findsOneWidget);
      expect(t.getSize(find.byType(GraficoNativo)).height, greaterThan(150));
      await toca(t, 'ferr_resistencia');
      await marca(t, .04);
      expect(find.textContaining('Se acertar: +'), findsOneWidget, reason: 'o peso da linha aparece na dica');
      expect(t.takeException(), isNull);
      await abre(t, tela: tela, mais: {'confirmados': {'eu': true, 'n': 1, 'total': 2}});
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Estratégia enviada!'), findsOneWidget);
      expect(find.textContaining('(1/2)'), findsOneWidget);
      expect(find.byKey(const Key('confirmar_estrategia')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('só confirma depois de escolher a direção; manda a direção e as linhas marcadas', (t) async {
    final (api, respostas) = await abre(t);
    expect(find.text('ESCOLHA SUBIR OU CAIR'), findsOneWidget);
    await toca(t, 'confirmar_estrategia');
    expect(api.posts, isEmpty);
    await toca(t, 'ferr_suporte');
    expect(find.text('Toque onde o preço vai cair e VOLTAR A SUBIR.'), findsOneWidget);
    await marca(t, .93);
    await toca(t, 'leitura_baixa');
    await toca(t, 'leitura_alta');
    await toca(t, 'confirmar_estrategia');
    final (rota, corpo) = api.posts.single;
    expect(rota, '/trade/p1/estrategia');
    expect(corpo!['direcao'], 'alta');
    expect(corpo['tipo'], 'continuacao');
    expect(corpo['marcas'], isNotEmpty);
    expect(corpo['n_candles'], 90);
    expect(respostas, hasLength(1));
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('o rompimento avisa que desconta se o preço não passar da linha; suporte e resistência, não', (t) async {
    await abre(t);
    await toca(t, 'ferr_rompimento');
    expect(find.textContaining('PASSAR DIRETO'), findsOneWidget);
    await marca(t, .04);
    expect(find.textContaining('Se não passar até o fim: −'), findsOneWidget);
    expect(find.textContaining('não conta'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 5));
    await toca(t, 'ferr_suporte');
    await marca(t, .93);
    expect(find.textContaining('nem chegar lá, não conta'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('se o envio falhar, o motivo aparece e dá para tentar de novo', (t) async {
    final (api, respostas) = await abre(t);
    api.recusa = true;
    await toca(t, 'leitura_baixa');
    await toca(t, 'confirmar_estrategia');
    expect(find.text('Sem conexão.'), findsOneWidget);
    api.recusa = false;
    await toca(t, 'confirmar_estrategia');
    expect(api.posts, hasLength(2));
    expect(api.posts.last.$2!['direcao'], 'baixa');
    expect(respostas, hasLength(1));
  });

  testWidgets('indicadores começam desligados e ligam pela janela', (t) async {
    await abre(t);
    Set<String> ligados() => t.widget<GraficoNativo>(find.byType(GraficoNativo)).indicadores;
    expect(ligados(), isEmpty);
    await toca(t, 'ferr_indicadores');
    await toca(t, 'ind_mm20');
    expect(t.widget<ChaveOuro>(find.byKey(const Key('ind_mm20'))).ligada, isTrue);
    expect(ligados(), {'mm20'});
    expect(t.takeException(), isNull);
  });
}
