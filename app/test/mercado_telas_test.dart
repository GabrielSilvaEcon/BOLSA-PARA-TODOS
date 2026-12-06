import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/mercado.dart';

/// Velas de mentira (sobe devagar) no formato do servidor: {t, o, h, l, c, v}.
List<Map> velas(int n, {bool intradia = false}) {
  final r = Random(3);
  var p = 30.0;
  return [
    for (var i = 0; i < n; i++)
      () {
        final o = p, c = p + (r.nextDouble() - 0.45);
        p = c;
        final t = intradia ? '2026-12-04T${(10 + i ~/ 12).toString().padLeft(2, '0')}:${(i % 12 * 5).toString().padLeft(2, '0')}' : '2026-${(1 + i ~/ 28).clamp(1, 12).toString().padLeft(2, '0')}-${(1 + i % 28).toString().padLeft(2, '0')}';
        return {'t': t, 'o': o, 'h': max(o, c) + 0.3, 'l': min(o, c) - 0.3, 'c': c, 'v': 1000000 + r.nextInt(900000)};
      }()
  ];
}

final mercado = {
  'hoje': [
    {'rotulo': 'Ibovespa', 'valor': '130.512', 'var': 0.8},
    {'rotulo': 'Dólar', 'valor': 'R\$ 5,42', 'var': -0.3},
    {'rotulo': 'Bitcoin', 'valor': 'US\$ 97.000', 'var': 1.9},
    {'rotulo': 'Índice do medo', 'valor': '62', 'nota': 'ganância'},
  ],
  'tipos': [
    {'id': 'acoes', 'titulo': 'Ações', 'descricao': 'Preço justo, valor e saúde da empresa', 'pronto': true},
    {'id': 'fii', 'titulo': 'FIIs', 'descricao': 'Fundos imobiliários: aluguel que cai todo mês', 'pronto': true},
    {'id': 'tesouro', 'titulo': 'Tesouro', 'descricao': 'Títulos do governo: taxa e vencimento', 'pronto': true},
  ],
  'populares': [
    {'ticker': 'PETR4', 'nome': 'Petrobras', 'setor': 'Petróleo'},
    {'ticker': 'VALE3', 'nome': 'Vale', 'setor': 'Mineração'},
  ],
  'criptos': [
    {'tipo': 'cripto', 'id': 'bitcoin', 'ticker': 'BTC', 'nome': 'Bitcoin', 'setor': 'Criptomoeda'},
  ],
  'fiis': [
    {'tipo': 'fii', 'ticker': 'MXRF11', 'nome': 'Maxi Renda', 'setor': 'Papel (recebíveis)'},
  ],
  'etfs': [
    {'tipo': 'etf', 'ticker': 'BOVA11', 'nome': 'iShares Ibovespa', 'setor': 'Ibovespa'},
  ],
  'aviso': 'Leitura educativa. Não é recomendação de compra ou venda.',
};

final acao = {
  'ticker': 'PETR4', 'nome': 'Petrobras', 'setor': 'Petróleo', 'preco': 38.5, 'var_dia': 1.2,
  'serie': velas(120),
  'nota': {'valor': 78, 'faixa': 'bom', 'rotulo': 'Números fortes', 'texto': 'Pontos fortes nos números: P/L, Dividendos (12m).', 'nota': 'Nota calculada só com os indicadores e o resumo desta tela. Não diz se a ação vai subir.'},
  'resumo': [
    {'id': 'preco', 'titulo': 'O preço está bom?', 'status': 'bom', 'texto': 'Mais barata que o valor estimado', 'linhas': [['Preço hoje', 38.5], ['Quanto parece valer', 52.0]], 'nota': 'Comparamos o preço…'},
    {'id': 'saude', 'titulo': 'A empresa é saudável?', 'status': 'medio', 'texto': 'Meio a meio', 'linhas': [], 'nota': 'Quanto a empresa lucra e quanto ela deve.', 'nivel_divida': 'Médio'},
    {'id': 'dividendos', 'titulo': 'Ela paga dividendos?', 'status': 'bom', 'texto': 'Paga bem', 'linhas': [['A cada R\$ 100 investidos, pagou', 8.77]], 'nota': ''},
  ],
  'preco_justo': {'margem_alvo': 20, 'graham': {'justo': 50.1, 'margem': 23.0, 'status': 'bom', 'como': 'Graham usa lucro e patrimônio.'}, 'bazin': {'justo': 54.0, 'margem': 28.7, 'status': 'bom', 'como': 'Bazin usa dividendos.'}},
  'indicadores': [
    {'id': 'pl', 'nome': 'P/L', 'valor': 4.2, 'pct': false, 'faixa': 'bom', 'explica': 'Preço sobre lucro.'},
    {'id': 'dy', 'nome': 'Dividendos (12m)', 'valor': 12.5, 'pct': true, 'faixa': 'bom', 'explica': 'Dividend yield.'},
  ],
  'alertas': ['Fonte: Fundamentus.'],
  'aviso': 'Leitura educativa com dados públicos. Não é recomendação de compra ou venda.',
};

MockClient servidor(List<String> pedidos) => MockClient((r) async {
      pedidos.add(r.url.toString());
      final p = r.url.path;
      final Object corpo = switch (p) {
        '/mercado' => mercado,
        '/carteira' => {'patrimonio': 10250.0},
        '/mercado/acao/PETR4' => acao,
        '/mercado/acao/PETR4/historico' => {'periodo': r.url.queryParameters['periodo'], 'serie': velas(78, intradia: true), 'variacao': 0.9},
        '/mercado/fundo/MXRF11' => {
            'tipo': 'fii', 'ticker': 'MXRF11', 'nome': 'Maxi Renda', 'setor': 'Papel (recebíveis)', 'preco': 9.6, 'var_dia': 0.2, 'serie': velas(100),
            'resumo': [{'titulo': 'Quanto rende por mês?', 'status': 'bom', 'valor': 'R\$ 0,10 por cota/mês', 'texto': '12,5% do preço de hoje.'}],
            'aviso': 'Não é recomendação.'
          },
        '/mercado/tesouro' => {
            'itens': [{'tipo': 'tesouro', 'id': 'tesouro-ipca-20350515', 'nome': 'Tesouro IPCA+ 2035', 'titulo': 'Tesouro IPCA+', 'vencimento': '2035-05-15', 'taxa': 7.52, 'pu': 2448.0}]
          },
        _ => <String, dynamic>{},
      };
      return http.Response(jsonEncode(corpo), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    });

Future<void> assentar(WidgetTester t) => t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));

void main() {
  testWidgets('Pesquisar ativos: abas por tipo, saldo e Tesouro', (t) async {
    final pedidos = <String>[];
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(home: MercadoTela(api: Api())));
      await assentar(t);
      expect(find.text('Pesquisar Ativos'), findsOneWidget);
      expect(find.text('10.250'), findsOneWidget);
      expect(find.text('ÍNDICE DO MEDO'), findsOneWidget);
      expect(find.text('PETR4'), findsOneWidget);
      expect(find.text('Petróleo'), findsOneWidget);
      await t.tap(find.text('FIIs'));
      await assentar(t);
      await t.scrollUntilVisible(find.text('MXRF11'), 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
      expect(find.text('MXRF11'), findsOneWidget);
      await t.ensureVisible(find.text('Tesouro').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Tesouro').first);
      await assentar(t);
      await t.scrollUntilVisible(find.text('IPCA+ 2035'), 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
      expect(find.text('IPCA+ 2035'), findsOneWidget);
      expect(find.text('7,52% a.a.'), findsOneWidget);
      expect(t.takeException(), isNull);
    }, () => servidor(pedidos));
  });

  testWidgets('Ação: velas reais por período, nota e tudo o que a tela antiga tinha', (t) async {
    final pedidos = <String>[];
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(home: AcaoTela(api: Api(), ticker: 'PETR4')));
      await assentar(t);
      expect(find.text('1D'), findsOneWidget);
      expect(find.text('5A'), findsOneWidget);
      await t.tap(find.text('1D'));
      await assentar(t);
      expect(pedidos.any((u) => u.contains('/mercado/acao/PETR4/historico?periodo=1d')), isTrue);
      expect(find.textContaining('+0,90% hoje'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Nota nos indicadores'), 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
      expect(find.text('Números fortes'), findsOneWidget);
      expect(find.text('Análise do Sistema'), findsOneWidget);
      for (final s in ['Ela paga dividendos?', 'Nível de dívida', 'Graham', 'P/L', 'Conclusão', 'Sobre os dados', 'Comprar Ativo']) {
        for (var k = 0; k < 40 && find.textContaining(s, findRichText: true).evaluate().isEmpty; k++) {
          await t.drag(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first, const Offset(0, -200));
          await t.pump(const Duration(milliseconds: 50));
        }
        expect(find.textContaining(s, findRichText: true), findsWidgets);
      }
      expect(t.takeException(), isNull);
    }, () => servidor(pedidos));
  });

  testWidgets('FII abre com gráfico e rendimento', (t) async {
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(home: FundoTela(api: Api(), ticker: 'MXRF11')));
      await assentar(t);
      expect(find.text('Quanto rende por mês?'), findsOneWidget);
      expect(find.text('1A'), findsOneWidget);
      expect(t.takeException(), isNull);
    }, () => servidor([]));
  });
}
