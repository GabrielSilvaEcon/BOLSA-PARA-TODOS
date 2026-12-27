import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart' show ApiErro;
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_guerra_dados.dart';
import 'package:tickerhunters/cla/cla_guerra_jogar.dart';
import 'package:tickerhunters/cla/cla_guerra_viva.dart';
import 'package:tickerhunters/perfil_pecas.dart' show TextoOuro;

import 'cla_test.dart' show ApiFalsa, montar;

Map<String, dynamic> regras([String moeda = 'NVRM', String nome = 'Nuvorim']) => {
      'banca': 1000000, 'premio': 500000, 'max_abertas': 6, 'min_ordem': 10000, 'custo_pct': 0.1, 'min_jogadores': 1,
      'moedas': [{'simbolo': moeda, 'nome': nome}],
    };

Map<String, dynamic> aoVivo({List<Map<String, dynamic>> posicoes = const []}) => {
      'guerra': {'id': 'gv1', 'estado': 'ao_vivo', 'inicio': '2026-03-07T03:00:00.000Z', 'fim': '2026-03-09T03:00:00.000Z', 'agora': '2026-03-08T03:00:00.000Z', 'proxima': '2026-03-14T03:00:00.000Z'},
      'regras': regras(), 'ativa': true, 'precos': {'NVRM': 100000.0, 'TRVU': 4000.5},
      'eu': {'caixa': 900000, 'patrimonio': 1012000, 'retorno_pct': 1.2, 'ops': 1, 'jogando': true, 'posicoes': posicoes, 'fechadas': []},
      'ranking': [
        {'posicao': 1, 'clan_id': 'c1', 'nome': 'Lobos', 'sigla': 'LBM', 'lucro': 300000, 'jogadores': 4, 'qualificado': true},
        {'posicao': 2, 'clan_id': 'c2', 'nome': 'Ursos', 'sigla': 'URS', 'lucro': -10000, 'jogadores': 1, 'qualificado': false},
      ],
      'meu_cla': {'clan_id': 'c1', 'posicao': 1, 'membros': [{'email': 'ana@x', 'nome': 'ana', 'retorno_pct': 4.0, 'lucro': 40000, 'ops': 3}, {'email': 'bia@x', 'nome': 'bia', 'retorno_pct': -1.0, 'lucro': -10000, 'ops': 1}]},
      'resultado': null,
    };

Map<String, dynamic> encerrada() => {
      ...aoVivo(), 'precos': null,
      'guerra': {'id': 'gv1', 'estado': 'encerrada', 'fim': '2026-03-09T03:00:00.000Z', 'agora': '2026-03-10T03:00:00.000Z', 'proxima': '2026-03-14T03:00:00.000Z'},
      'eu': {'caixa': 1040000, 'patrimonio': 1040000, 'retorno_pct': 4.0, 'ops': 3, 'jogando': true, 'posicoes': [], 'premio': 250000},
      'meu_cla': {...aoVivo()['meu_cla'] as Map, 'pontos': 30},
      'resultado': {'vencedor': 'c1', 'clas': [{...(aoVivo()['ranking'] as List)[0] as Map}, {...(aoVivo()['ranking'] as List)[1] as Map, 'qualificado': true}]},
    };

Future<void> abrir(WidgetTester t, ApiFalsa api, {Size tela = const Size(390, 844), double fonte = 1, bool jogar = false}) async {
  await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(fonte)), child: jogar ? ClaGuerraJogar(api: ClaApi(api), clanId: 'c1', eu: 'ana@x') : Scaffold(body: ClaGuerraViva(api: ClaApi(api), clanId: 'c1', eu: 'ana@x')))), tela: tela);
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

  testWidgets('aba com a guerra no ar: contagem, prêmio, ativo sorteado, placar dos clãs e a entrada para operar', (t) async {
    final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => aoVivo(), 'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': barras()}});
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    expect(['24:00:00', '23:59:59'], contains((t.widget(find.byKey(const Key('gv_contagem'))) as TextoOuro).t));       // 24 h para o fim, contadas do relógio do servidor
    expect((t.widget(find.byKey(const Key('gv_premio'))) as TextoOuro).t, 'T\$ 5.000,00');
    expect(find.text('ATIVO SIMULADO'), findsOneWidget);
    expect(find.text('T\$ 100.000,00'), findsOneWidget);
    expect(find.text('LOBOS'), findsOneWidget);
    expect(find.text('SEU CLÃ'), findsOneWidget);
    expect(find.textContaining('precisa de'), findsOneWidget);
    expect(find.byKey(const Key('gv_comprar')), findsNothing);               // operar é em tela cheia
    expect(api.quantas('GET /clas/c1/guerra-viva/grafico'), 0);
    await t.scrollUntilVisible(find.byKey(const Key('gv_regras')), 120, scrollable: find.byType(Scrollable).first);
    expect(find.text('Você'), findsOneWidget);
    expect(find.text('1 operação'), findsOneWidget);
    await t.tap(find.byKey(const Key('gv_regras')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('vender ganha se cair'), findsOneWidget);
    await t.tap(find.text('ENTENDI'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('gv_entrar')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('gv_comprar')), findsOneWidget);
    final antes = api.quantas('GET /clas/c1/guerra-viva');
    await t.pump(const Duration(seconds: 1));
    expect(api.quantas('GET /clas/c1/guerra-viva') - antes, lessThanOrEqualTo(2));                                    // a aba parou de consultar por baixo
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());                                    // desmonta: cancela os temporizadores
  });

  testWidgets('operar: colocação, retorno, posições abertas e o placar pelo troféu', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(posicoes: [{'id': 'p1', 'moeda': 'NVRM', 'lado': 'compra', 'valor': 100000, 'preco': 99000.0, 'pnl': 12000, 'pnl_pct': 12.0}]),
      'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': barras()},
    });
    await abrir(t, api, jogar: true);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect((t.widget(find.byKey(const Key('gv_lugar'))) as TextoOuro).t, '1º lugar');
    expect(find.text('+1,20%'), findsOneWidget);
    expect(find.text('T\$ 10.120,00'), findsOneWidget);
    expect((t.widget(find.byKey(const Key('gv_abertas'))) as TextoOuro).t, 'ABERTAS 1/6');
    expect(find.text('COMPRA · T\$ 1.000,00'), findsOneWidget);
    expect(find.text('+T\$ 120,00'), findsOneWidget);
    final p = (t.widget(find.byKey(const Key('gv_grafico'))) as CustomPaint).painter! as PintorBarras;
    expect(p.entradas, [(compra: true, preco: 99000.0)]);
    await t.tap(find.byKey(const Key('gv_trofeu')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('LOBOS'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('1m, 5m, 15m e 1h pedem o gráfico daquele tempo', (t) async {
    final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => aoVivo(), 'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': barras()}});
    await abrir(t, api, jogar: true);
    await t.pump(const Duration(milliseconds: 200));
    expect(api.chamadas.last, endsWith('intervalo=15m'));
    for (final i in ['1m', '5m', '1h', '15m']) {
      await t.tap(find.byKey(Key('gv_tempo_$i')));
      await t.pump(const Duration(milliseconds: 100));
      expect(api.chamadas.last, endsWith('grafico/NVRM?intervalo=$i'));
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a guerra acaba com o jogador operando: a tela fecha (com o placar aberto por cima) e a aba mostra o pódio', (t) async {
    var fim = false;
    final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => fim ? encerrada() : aoVivo(), 'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': barras()}});
    await abrir(t, api);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byKey(const Key('gv_entrar')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('gv_trofeu')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    fim = true;
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('gv_comprar')), findsNothing);
    expect(find.byKey(const Key('gv_encerrada')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('encerrada: pódio, o que ganhei, meu resultado, destaques, próxima guerra e o placar completo', (t) async {
    String ouro(String k) => (t.widget(find.byKey(Key(k))) as TextoOuro).t;
    final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => encerrada()});
    await abrir(t, api, tela: const Size(390, 1000));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Ativo sorteado: Nuvorim'), findsOneWidget);
    for (final (i, nome) in ['LOBOS', 'URSOS'].indexed) {
      expect(find.descendant(of: find.byKey(ValueKey('gv_podio_${i + 1}')), matching: find.text(nome)), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('gv_podio_3')), findsNothing);          // lugar vazio
    expect(ouro('gv_resultado'), 'SEU CLÃ VENCEU!');
    expect(find.text('+T\$ 2.500,00'), findsOneWidget);
    expect(ouro('gv_pontos'), '+30 pontos');
    expect(ouro('gv_no_cla'), '1º de 2');
    expect(find.descendant(of: find.byKey(const ValueKey('gv_destaque_0')), matching: find.text('Você')), findsOneWidget);
    expect(ouro('gv_proxima'), anyOf('4 dias 00:00:00', '3 dias 23:59:59'));
    expect(find.byKey(const Key('gv_entrar')), findsNothing);
    await t.tap(find.byKey(const Key('gv_ver_placar')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('SEU CLÃ'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('encerrada sem ter jogado, sem vencedor ou ainda apurando: nada inventado', (t) async {
    for (final (res, texto) in [(null, 'APURANDO…'), ({'vencedor': null, 'clas': []}, 'SEU CLÃ NÃO JOGOU')]) {
      final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => {...encerrada(), 'resultado': res, 'ranking': [], 'eu': {'ops': 0, 'retorno_pct': 0.0, 'premio': 0}, 'meu_cla': {'membros': []}}});
      await abrir(t, api);
      await t.pump(const Duration(milliseconds: 200));
      expect((t.widget(find.byKey(const Key('gv_resultado'))) as TextoOuro).t, texto);
      expect(find.byKey(const Key('gv_minha_parte')), findsNothing);
      expect(find.byKey(const Key('gv_pontos')), findsNothing);
      expect(find.text('—'), findsNWidgets(2));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('comprar manda moeda, lado e valor em centavos com a mesma chave se repetir; erro do servidor aparece', (t) async {
    var n = 0;
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(),
      'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': []},
      'POST /clas/c1/guerra-viva/abrir': (c) => n++ == 0 ? throw ApiErro('Banca da guerra insuficiente para essa ordem.') : {'ok': true},
    });
    await abrir(t, api, jogar: true);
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
    expect(posts[0]['moeda'], 'NVRM');
    expect(posts[0]['lado'], 'compra');
    expect(posts[1]['lado'], 'venda');
    expect(posts[0].containsKey('preco'), isFalse);                          // o app nunca manda preço
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('fechar posição pede ao servidor', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(posicoes: [{'id': 'p1', 'moeda': 'TRVU', 'lado': 'venda', 'valor': 50000, 'pnl': -100, 'pnl_pct': -0.2}]),
      'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': []},
      'POST /clas/c1/guerra-viva/fechar': (_) => {'ok': true, 'pnl': -100},
    });
    await abrir(t, api, jogar: true);
    await t.pump(const Duration(milliseconds: 200));
    await t.ensureVisible(find.byKey(const ValueKey('gv_fechar_p1')));
    await t.tap(find.byKey(const ValueKey('gv_fechar_p1')));
    await t.pump(const Duration(milliseconds: 200));
    expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/guerra-viva/fechar')], {'posicao_id': 'p1'});
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('os botões 25%, 50% e 100% preenchem o valor; 100% deixa folga para o custo', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(),
      'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': barras()},
      'POST /clas/c1/guerra-viva/abrir': (_) => {'ok': true},
    });
    await abrir(t, api, jogar: true);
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
      'GET /clas/c1/guerra-viva': (_) => {...aoVivo(), 'regras': regras('TRVU', 'Ethereum'), 'precos': {'TRVU': 4000.5}},
      'GET /clas/c1/guerra-viva/grafico/TRVU': (_) => {'velas': [{'a': 5000.0, 'max': 5000.0, 'min': 4000.0, 'f': 4000.5}]},
      'POST /clas/c1/guerra-viva/abrir': (_) => {'ok': true},
    });
    await abrir(t, api, jogar: true);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(find.text('ATIVO SIMULADO'), findsOneWidget);
    expect(find.text('Ethereum'), findsOneWidget);
    expect(find.text('T\$ 4.000,50'), findsOneWidget);
    expect(find.text('−19,99%'), findsOneWidget);                              // do começo do gráfico até agora
    expect(find.text('NVRM'), findsNothing);
    await t.tap(find.byKey(const ValueKey('gv_pct_25')));
    await t.tap(find.byKey(const Key('gv_comprar')));
    await t.pump(const Duration(milliseconds: 200));
    expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/guerra-viva/abrir')]!['moeda'], 'TRVU');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a variação conta só as barras à vista', (t) async {
    final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => aoVivo(), 'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': barras()}});
    await abrir(t, api, jogar: true);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(find.text(pctGuerra((100000 / (99000 + 58 * 10) - 1) * 100)), findsOneWidget);    // só as 38 barras à vista
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sem estouro em celular pequeno, deitado, tablet e com o teclado aberto; COMPRAR sempre à vista', (t) async {
    final seis = [for (var i = 0; i < 6; i++) {'id': 'p$i', 'moeda': 'NVRM', 'lado': i.isEven ? 'compra' : 'venda', 'valor': 100000000, 'pnl': -12000000, 'pnl_pct': -12.0}];
    for (final (tela, fonte, teclado) in [(const Size(320, 568), 1.3, 0.0), (const Size(844, 390), 1.0, 0.0), (const Size(1280, 900), 1.0, 0.0), (const Size(390, 600), 1.0, 280.0)]) {
      for (final pos in [<Map<String, dynamic>>[], seis]) {
        final api = ApiFalsa({'GET /clas/c1/guerra-viva': (_) => aoVivo(posicoes: pos), 'GET /clas/c1/guerra-viva/grafico/NVRM': (_) => {'velas': barras()}});
        t.view.viewInsets = FakeViewPadding(bottom: teclado);
        await abrir(t, api, tela: tela, fonte: fonte, jogar: true);
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull, reason: '$tela');
        expect(t.getBottomLeft(find.byKey(const Key('gv_comprar'))).dy, lessThanOrEqualTo(tela.height - teclado), reason: '$tela');
        if (pos.isNotEmpty) await t.scrollUntilVisible(find.byKey(const ValueKey('gv_fechar_p5')), 80, scrollable: find.byType(Scrollable).first);
        await t.pumpWidget(const SizedBox());
      }
    }
    t.view.resetViewInsets();
  });

  testWidgets('aba no ar e encerrada sem estouro em celular pequeno, deitado e tablet', (t) async {
    for (final (tela, fonte) in [(const Size(320, 568), 1.3), (const Size(844, 390), 1.0), (const Size(1280, 900), 1.0)]) {
      for (final e in [aoVivo(), encerrada()]) {
        await abrir(t, ApiFalsa({'GET /clas/c1/guerra-viva': (_) => e}), tela: tela, fonte: fonte);
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull, reason: '$tela ${e['guerra']}');
        await t.pumpWidget(const SizedBox());
      }
    }
  });
}
