import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart' show ApiErro;
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_guerra_viva.dart';
import 'package:tickerhunters/perfil_pecas.dart' show TextoOuro;

import 'cla_test.dart' show ApiFalsa, montar;

Map<String, dynamic> regras([String moeda = 'BTC', String nome = 'Bitcoin']) => {
      'banca': 1000000, 'premio': 500000, 'max_abertas': 6, 'min_ordem': 10000, 'custo_pct': 0.1, 'melhores': 10, 'min_jogadores': 1,
      'moedas': [{'simbolo': moeda, 'nome': nome}],
    };

Map<String, dynamic> aoVivo({List<Map<String, dynamic>> posicoes = const []}) => {
      'guerra': {'id': 'gv1', 'estado': 'ao_vivo', 'inicio': '2026-03-07T03:00:00.000Z', 'fim': '2026-03-09T03:00:00.000Z', 'agora': '2026-03-08T03:00:00.000Z', 'proxima': '2026-03-14T03:00:00.000Z'},
      'regras': regras(), 'ativa': true, 'precos': {'BTC': 100000.0, 'ETH': 4000.5},
      'eu': {'caixa': 900000, 'patrimonio': 1012000, 'retorno_pct': 1.2, 'ops': 1, 'jogando': true, 'posicoes': posicoes, 'fechadas': []},
      'ranking': [
        {'posicao': 1, 'clan_id': 'c1', 'nome': 'Lobos', 'sigla': 'LBM', 'pontuacao': 3.5, 'jogadores': 4, 'qualificado': true},
        {'posicao': 2, 'clan_id': 'c2', 'nome': 'Ursos', 'sigla': 'URS', 'pontuacao': -1.0, 'jogadores': 1, 'qualificado': false},
      ],
      'meu_cla': {'clan_id': 'c1', 'membros': [{'email': 'ana@x', 'nome': 'ana', 'retorno_pct': 4.0, 'ops': 3}, {'email': 'bia@x', 'nome': 'bia', 'retorno_pct': -1.0, 'ops': 1}]},
      'resultado': null,
    };

Future<void> abrir(WidgetTester t, ApiFalsa api, {Size tela = const Size(390, 844), double fonte = 1}) async {
  await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(fonte)), child: Scaffold(body: ClaGuerraViva(api: ClaApi(api), clanId: 'c1', eu: 'ana@x')))), tela: tela);
}

List<Map<String, dynamic>> barras([int n = 96]) => [for (var i = 0; i < n; i++) {'t': i, 'a': 99000.0 + i * 10, 'max': 99040.0 + i * 10, 'min': 98980.0 + i * 10, 'f': 99010.0 + i * 10}];

void main() {
  test('números no jeito brasileiro', () {
    expect(pctGuerra(1.2), '+1,20%');
    expect(pctGuerra(-.8), '−0,80%');
    expect(pctGuerra(0), '0,00%');
    expect(precoGuerra(100250), '100.250,00');
    expect(precoGuerra(2.5), '2,500');
    expect(precoGuerra(.12345), '0,12345');
  });

  testWidgets('guerra ao vivo: contagem, prêmio, placar dos clãs e posição aberta', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(posicoes: [{'id': 'p1', 'moeda': 'BTC', 'lado': 'compra', 'valor': 100000, 'pnl': 12000, 'pnl_pct': 12.0}]),
      'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': [{'f': 1.0}, {'f': 2.0}]},
    });
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
    final txt = (t.widget(find.byKey(const Key('gv_contagem'))) as TextoOuro).t;
    expect(['24:00:00', '23:59:59'], contains(txt));                         // 24 h para o fim, contadas do relógio do servidor
    expect(find.byKey(const Key('gv_premio')), findsOneWidget);
    expect(find.textContaining('T\$ 5.000,00'), findsWidgets);
    expect(find.text('+1,20%'), findsOneWidget);
    expect(find.text('Compra BTC · T\$ 1.000,00'), findsOneWidget);
    expect(find.text('+T\$ 120,00 (+12,00%)'), findsOneWidget);
    expect(find.text('US\$ 100.000,00'), findsOneWidget);
    await t.tap(find.byKey(const Key('gv_placar')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('gv_comprar')), findsNothing);
    expect(find.text('LOBOS'), findsOneWidget);
    expect(find.text('SEU CLÃ'), findsOneWidget);
    expect(find.textContaining('precisa de'), findsOneWidget);
    expect(find.text('Você'), findsOneWidget);
    expect(find.text('1 operação'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('gv_regras')), 120, scrollable: find.byType(Scrollable).first);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byKey(const Key('gv_regras')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('vender ganha se cair'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());                                    // desmonta: cancela os temporizadores
  });

  testWidgets('comprar manda moeda, lado e valor em centavos com a mesma chave se repetir; erro do servidor aparece', (t) async {
    var n = 0;
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(),
      'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': []},
      'POST /clas/c1/guerra-viva/abrir': (c) => n++ == 0 ? throw ApiErro('Banca da guerra insuficiente para essa ordem.') : {'ok': true},
    });
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    await t.enterText(find.byKey(const Key('gv_valor')), '250,00');
    await t.ensureVisible(find.byKey(const Key('gv_comprar')));
    await t.tap(find.byKey(const Key('gv_comprar')));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Banca da guerra insuficiente'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.byKey(const Key('gv_vender')));
    await t.pump(const Duration(milliseconds: 200));
    final posts = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/guerra-viva/abrir') api.corpos[i]!];
    expect(posts.length, 2);
    expect(posts[0]['valor'], 25000);
    expect(posts[0]['moeda'], 'BTC');
    expect(posts[0]['lado'], 'compra');
    expect(posts[1]['lado'], 'venda');
    expect(posts[0].containsKey('preco'), isFalse);                          // o app nunca manda preço
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('fechar posição pede ao servidor; encerrada mostra o vencedor e não mostra ordens', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(posicoes: [{'id': 'p1', 'moeda': 'ETH', 'lado': 'venda', 'valor': 50000, 'pnl': -100, 'pnl_pct': -0.2}]),
      'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': []},
      'POST /clas/c1/guerra-viva/fechar': (_) => {'ok': true, 'pnl': -100},
    });
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    await t.ensureVisible(find.byKey(const ValueKey('gv_fechar_p1')));
    await t.tap(find.byKey(const ValueKey('gv_fechar_p1')));
    await t.pump(const Duration(milliseconds: 200));
    expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/guerra-viva/fechar')], {'posicao_id': 'p1'});
    await t.pumpWidget(const SizedBox());

    final enc = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => {
            ...aoVivo(),
            'guerra': {'id': 'gv1', 'estado': 'encerrada', 'fim': '2026-03-09T03:00:00.000Z', 'agora': '2026-03-10T03:00:00.000Z'},
            'resultado': {'vencedor': 'c1', 'clas': [{'clan_id': 'c1', 'nome': 'Lobos'}]},
          },
    });
    await abrir(t, enc);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('SEU CLÃ VENCEU!'), findsOneWidget);
    expect(find.byKey(const Key('gv_comprar')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('os botões 25%, 50% e 100% preenchem o valor; 100% deixa folga para o custo', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(),
      'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': barras()},
      'POST /clas/c1/guerra-viva/abrir': (_) => {'ok': true},
    });
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    String valor() => (t.widget(find.byKey(const Key('gv_valor'))) as TextField).controller!.text;
    await t.tap(find.byKey(const ValueKey('gv_pct_25')));
    expect(valor(), '2.250,00');
    await t.tap(find.byKey(const ValueKey('gv_pct_100')));
    expect(valor(), '8.982,00');
    await t.tap(find.byKey(const Key('gv_comprar')));
    await t.pump(const Duration(milliseconds: 200));
    expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/guerra-viva/abrir')]!['valor'], 898200);
    expect(valor(), '');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('o ativo é o sorteado pelo servidor: aparece com nome e preço, a ordem sai nele e não há outro para escolher', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => {...aoVivo(), 'regras': regras('ETH', 'Ethereum'), 'precos': {'ETH': 4000.5}},
      'GET /clas/c1/guerra-viva/grafico/ETH': (_) => {'velas': [{'a': 5000.0, 'max': 5000.0, 'min': 4000.0, 'f': 4000.5}]},
      'POST /clas/c1/guerra-viva/abrir': (_) => {'ok': true},
    });
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(find.text('ATIVO SORTEADO'), findsOneWidget);
    expect(find.text('Ethereum'), findsOneWidget);
    expect(find.text('US\$ 4.000,50'), findsOneWidget);
    expect(find.text('−19,99%'), findsOneWidget);                              // do começo do gráfico até agora
    expect(find.text('BTC'), findsNothing);
    await t.tap(find.byKey(const ValueKey('gv_pct_25')));
    await t.tap(find.byKey(const Key('gv_comprar')));
    await t.pump(const Duration(milliseconds: 200));
    expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/guerra-viva/abrir')]!['moeda'], 'ETH');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a variação conta só as barras à vista', (t) async {
    final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => aoVivo(), 'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': barras()}});
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(find.text(pctGuerra((100000 / (99000 + 58 * 10) - 1) * 100)), findsOneWidget);    // só as 38 barras à vista
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sem estouro em celular pequeno, deitado, tablet e com o teclado aberto; COMPRAR sempre à vista', (t) async {
    final seis = [for (var i = 0; i < 6; i++) {'id': 'p$i', 'moeda': 'BTC', 'lado': i.isEven ? 'compra' : 'venda', 'valor': 100000000, 'pnl': -12000000, 'pnl_pct': -12.0}];
    for (final (tela, fonte, teclado) in [(const Size(320, 568), 1.3, 0.0), (const Size(844, 390), 1.0, 0.0), (const Size(1280, 900), 1.0, 0.0), (const Size(390, 600), 1.0, 280.0)]) {
      for (final pos in [<Map<String, dynamic>>[], seis]) {
        final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => aoVivo(posicoes: pos), 'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': barras()}});
        t.view.viewInsets = FakeViewPadding(bottom: teclado);
        await abrir(t, api, tela: tela, fonte: fonte);
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull, reason: '$tela');
        expect(t.getBottomLeft(find.byKey(const Key('gv_comprar'))).dy, lessThanOrEqualTo(tela.height - teclado), reason: '$tela');
        if (pos.isNotEmpty) await t.scrollUntilVisible(find.byKey(const ValueKey('gv_fechar_p5')), 80, scrollable: find.byType(Scrollable).first);
        await t.pumpWidget(const SizedBox());
      }
    }
    t.view.resetViewInsets();
  });
}
