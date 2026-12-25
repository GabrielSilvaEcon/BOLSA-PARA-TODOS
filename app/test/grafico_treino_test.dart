import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/grafico/modelo.dart' show Vela;
import 'package:tickerhunters/grafico_analise.dart';
import 'package:tickerhunters/grafico_tela.dart';
import 'package:tickerhunters/treino_grafico.dart';

List<Map> serie(int n) {
  final r = Random(3), d0 = DateTime.utc(2025, 12, 22);
  var p = 30.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final o = p, c = p + r.nextDouble() - 0.45;
        p = c;
        return {'t': d0.add(Duration(days: i)).toIso8601String().substring(0, 10), 'o': o, 'h': max(o, c) + .3, 'l': min(o, c) - .3, 'c': c, 'v': 1000 + r.nextInt(900)};
      }()
  ];
}

/// Zigue-zague entre 100 e 110 e depois sobe. [sobe] muda um pouco a primeira vela, para cada trecho ser um.
Map exercicio({double sobe = 0}) {
  final c = [for (var i = 0; i < 34; i++) const [101.0, 103.0, 105.0, 107.0, 109.0, 107.0, 105.0, 103.0][i % 8] + (i == 0 ? sobe : 0), for (var i = 0; i < 14; i++) 108.0 + i];
  return {
    'velas': [for (var i = 0; i < 48; i++) {'o': i == 0 ? 101.0 : c[i - 1], 'c': c[i], 'h': max(i == 0 ? 101.0 : c[i - 1], c[i]) + 1, 'l': min(i == 0 ? 101.0 : c[i - 1], c[i]) - 1, 'v': 10}],
    'corte': 34, 'tol': 1.0, 'resistencia': {'nivel': 110.0, 'toques': [4, 12, 20, 28]}, 'suporte': {'nivel': 100.0, 'toques': [8, 16, 24]},
    'desfecho': 'cima', 'rompeu_em': 38, 'volume_alto': true, 'porque': 'O preço tocou o teto 4 vezes.'
  };
}

class _Api extends Api {
  _Api(this.pedidos) : super(tokenAtual: () => null);
  final List<String> pedidos;
  final List<Object?> enviados = [];
  int lote = 0;
  bool cair = false;
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    pedidos.add(c);
    enviados.add(corpo?['linhas']);
    return {'ok': true, 'vigiando': (corpo?['linhas'] as List?)?.length ?? 0};
  }

  @override
  Future<Map<String, dynamic>> get(String c) async {
    pedidos.add(c);
    if (c == '/carteira') return {'patrimonio': 84847.0};
    if (c.startsWith('/treino/grafico')) {
      if (cair) throw ApiErro('sem gráficos');
      return {'graficos': [for (var i = 0; i < 2; i++) {...exercicio(sobe: (lote++).toDouble() / 100), if (c.contains('ativo=')) 'quando': '2021-03-15'}]};
    }
    if (c.startsWith('/mercado/busca')) {
      return {'itens': [if (c.contains(RegExp('petr', caseSensitive: false))) {'ticker': 'PETR4', 'nome': 'Petrobras', 'tipo': 'acao'}, if (c.contains('BTC')) {'ticker': 'BTC', 'nome': 'Bitcoin', 'tipo': 'cripto', 'id': 'bitcoin'}]};
    }
    if (c.contains('historico')) return {'serie': serie(60)};
    return {'nome': 'Petrobras', 'setor': 'Petróleo e Gás', 'preco': 40.63, 'var_dia': -2.26, 'serie': serie(250), 'fonte': 'Yahoo Finance', 'lido_em': '2026-12-22T14:01'};
  }
}

Future<void> abrir(WidgetTester t, Widget w, {Size tela = const Size(393, 873)}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = tela * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: w));
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

QuadroLinhas quadro(WidgetTester t) => t.widget<GraficoAnalise>(find.byType(GraficoAnalise)).quadro;

void main() {
  test('IFR, Bollinger e velas juntadas por semana', () {
    final sobe = [for (var i = 0; i < 30; i++) Vela(o: 1.0 + i, h: 2.0 + i, l: 1.0 + i, c: 2.0 + i)];
    expect(ifr(sobe).last, 100);
    expect(ifr(sobe)[13], isNull);
    final b = bollinger([for (var i = 0; i < 20; i++) const Vela(o: 5, h: 5, l: 5, c: 5)]).last!;
    expect((b.alta, b.baixa), (5.0, 5.0));
    // 22/12/2025 é segunda-feira: 14 dias = 2 semanas
    final s = juntarVelas([for (final m in serie(14)) Vela.de(m)], 's');
    expect(s.length, 2);
    expect(s.first.o, 30.0);
    expect(s.last.c, serie(14).last['c']);
  });

  test('correção: perto, quase e longe', () {
    final e = Exercicio(exercicio());
    LinhaAnalise l(TipoLinha t, double p) => LinhaAnalise(t, 0, p, 33, p);
    expect(e.notaNivel(l(TipoLinha.resistencia, 110.5)), Nota.bom);
    final q = QuadroLinhas(iniciais: [l(TipoLinha.resistencia, 110.5), l(TipoLinha.suporte, 102)]);
    final c = e.corrigir(q, 'lado');
    expect(c[0].texto, 'Resistência: 4 toques, bem marcada');
    expect(c[1].texto, 'Suporte: um pouco acima do ideal');
    expect(c[2].nota, Nota.ruim);
    expect(c[3].texto, 'O que veio: Rompe para cima');
    expect(e.notaNivel(l(TipoLinha.suporte, 106)), Nota.ruim);
  });

  testWidgets('Gráfico: desenha, desfaz, guarda no aparelho e não dá opinião', (t) async {
    final p = <String>[];
    Widget tela() => GraficoTela(key: UniqueKey(), api: _Api(p), caminho: '/mercado/acao/PETR4', codigo: 'PETR4');
    await abrir(t, tela());
    expect(find.text('T\$ 84.847'), findsOneWidget);
    expect(find.text('R\$ 40,63'), findsOneWidget);
    expect(find.text('-2,26% hoje'), findsOneWidget);
    for (final s in ['/100', 'Números fortes', 'justo', 'P/L', 'Conclusão', 'Comprar']) {
      expect(find.textContaining(s), findsNothing);
    }
    await t.ensureVisible(find.byKey(const Key('graf_resistencia')));
    await t.tap(find.byKey(const Key('graf_resistencia')));
    await t.pump(const Duration(milliseconds: 300));
    final a = t.getRect(find.byType(GraficoAnalise));
    await t.dragFrom(a.topLeft + const Offset(60, 40), const Offset(120, 10)); // arrasto: a linha fica horizontal, no preço onde o dedo parou
    await t.pump();
    final l = quadro(t).linhas.single;
    expect((l.tipo, l.p1 == l.p2, l.i2 > l.i1), (TipoLinha.resistencia, true, true));
    await t.tapAt(a.topLeft + Offset(80, a.height * .6)); // toque: linha de ponta a ponta
    await t.pump();
    expect(quadro(t).linhas.length, 2);
    await t.tap(find.byKey(const Key('graf_desfazer')));
    await t.pump(const Duration(milliseconds: 100));
    expect(quadro(t).linhas.length, 1);
    // sai e volta: a linha continua lá
    await t.pumpWidget(MaterialApp(home: tela()));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(quadro(t).linhas.single.p1, closeTo(l.p1, 1e-6));
    await t.tap(find.text('3M'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(p, contains('/mercado/acao/PETR4/historico?periodo=3m'));
    expect(quadro(t).linhas, isEmpty);
    for (final i in ['ifr', 'bollinger']) {
      await t.ensureVisible(find.byKey(Key('graf_ind_$i')));
      await t.tap(find.byKey(Key('graf_ind_$i')));
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(t.takeException(), isNull);
    expect(find.textContaining('Yahoo Finance · 22/12/26 às 14:01 · Pode haver atraso'), findsOneWidget);
  });

  testWidgets('Treino: só confere com tudo marcado, corrige e sempre vem outro gráfico', (t) async {
    final api = _Api([]);
    await abrir(t, TreinoGraficoTela(api: api));
    expect(find.text('Gráfico 1'), findsOneWidget);
    expect(find.text('Ativo misterioso'), findsOneWidget);
    expect(t.widget<GraficoAnalise>(find.byType(GraficoAnalise)).velas.length, 34); // o futuro não vai para o gráfico
    Future<void> toque(String k) async {
      if (find.byKey(Key(k)).evaluate().isEmpty) await t.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.byKey(Key(k)));
      await t.tap(find.byKey(Key(k)));
      await t.pump(const Duration(milliseconds: 300));
    }

    Future<void> marcar(TipoLinha tipo, double preco) async {
      await toque('treino_${tipo.name}');
      final f = find.byType(GraficoAnalise);
      final e = EscalaG(t.getSize(f), t.widget<GraficoAnalise>(f));
      await t.tapAt(t.getTopLeft(f) + Offset(60, e.y(preco)));
      await t.pump(const Duration(milliseconds: 300));
    }

    await toque('treino_conferir');
    expect(find.byKey(const Key('treino_correcao')), findsNothing);
    await marcar(TipoLinha.resistencia, 110);
    await marcar(TipoLinha.resistencia, 109.9); // a nova troca a anterior
    await marcar(TipoLinha.suporte, 100);
    expect(quadro(t).linhas.length, 2);
    await toque('treino_cima');
    await toque('treino_conferir');
    expect(find.text('Resistência: 4 toques, bem marcada'), findsOneWidget);
    expect(find.text('Suporte: 3 toques, bem marcado'), findsOneWidget);
    expect(find.text('Volume: subiu no rompimento'), findsOneWidget);
    expect(t.widget<GraficoAnalise>(find.byType(GraficoAnalise)).velas.length, 48);
    await toque('treino_proximo');
    expect(find.text('Gráfico 2'), findsOneWidget);
    expect(quadro(t).linhas, isEmpty);
    await marcar(TipoLinha.resistencia, 105);
    await marcar(TipoLinha.suporte, 100);
    await toque('treino_lado');
    await toque('treino_conferir');
    expect(find.text('O que veio: Rompe para cima'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('treino_andamento')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('3 de 4'), findsOneWidget);
    expect(find.text('1 de 2'), findsOneWidget);
    api.cair = true;
    await toque('treino_proximo');
    expect(find.text('Gráfico 2'), findsOneWidget, reason: 'sem internet fica onde está');
    expect(find.text('Não consegui o próximo gráfico agora. Tente de novo.'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pump(const Duration(seconds: 1));
    api.cair = false;
    await toque('treino_proximo');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Gráfico 3'), findsOneWidget);
    expect(quadro(t).linhas, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('Treino: a pessoa escolhe o ativo real pelo atalho ou pela busca, e volta ao misterioso', (t) async {
    final p = <String>[];
    await abrir(t, TreinoGraficoTela(api: _Api(p)));
    Future<void> toque(String k) async {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.tap(find.byKey(Key(k)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 300));
    }

    String ativo() => t.widget<Text>(find.byKey(const Key('treino_ativo'))).data!;
    await toque('treino_trocar');
    await toque('treino_ativo_BTC');
    expect(ativo(), 'BTC');
    expect(p.last, '/treino/grafico?ativo=cripto%2Fbitcoin');
    await toque('treino_trocar');
    await t.enterText(find.byKey(const Key('treino_busca')), 'petr');
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    await toque('treino_achado_PETR4');
    expect(ativo(), 'PETR4');
    expect(p.last, '/treino/grafico?ativo=acao%2FPETR4');
    await toque('treino_trocar');
    await t.enterText(find.byKey(const Key('treino_busca')), 'zzz');
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(find.text('Não achei esse ativo no jogo.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('treino_busca')), '');
    await t.pump(const Duration(milliseconds: 400));
    await toque('treino_misterioso');
    expect(ativo(), 'Ativo misterioso');
    expect(p.last, '/treino/grafico');
    expect(t.takeException(), isNull);
  });

  testWidgets('telas estreitas e baixas não estouram', (t) async {
    await abrir(t, GraficoTela(api: _Api([]), caminho: '/mercado/cripto/bitcoin', codigo: 'BTC', moeda: 'US\$'), tela: const Size(320, 568));
    expect(t.takeException(), isNull);
    await abrir(t, TreinoGraficoTela(api: _Api([])), tela: const Size(320, 568));
    expect(t.takeException(), isNull);
  });

  testWidgets('Gráfico: suporte e resistência vão para o aviso; tendência não; o sino desliga', (t) async {
    final api = _Api([]);
    await abrir(t, GraficoTela(api: api, caminho: '/mercado/acao/PETR4', codigo: 'PETR4'));
    Future<void> toque(String k) async {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.tap(find.byKey(Key(k)));
      await t.pump(const Duration(milliseconds: 300));
    }

    await toque('graf_tendencia');
    final a = t.getRect(find.byType(GraficoAnalise));
    await t.dragFrom(a.topLeft + const Offset(40, 90), const Offset(120, -40));
    await toque('graf_suporte');
    await t.tapAt(a.topLeft + Offset(80, a.height * .6));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(milliseconds: 300));
    expect(quadro(t).linhas.length, 2);
    expect(api.pedidos.where((p) => p.endsWith('/linhas')), ['/mercado/acao/PETR4/linhas']); // ajustes seguidos: um envio só
    expect((api.enviados.last as List).single['tipo'], 'suporte');
    expect(find.textContaining('o aviso aparece no sino'), findsOneWidget);
    await toque('graf_aviso');
    await t.pump(const Duration(seconds: 1));
    expect(api.enviados.last, isEmpty);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    expect(t.takeException(), isNull);
  });
}
