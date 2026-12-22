import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart' show ApiErro;
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_guerra_viva.dart';
import 'package:tickerhunters/cla/cla_inicio.dart' show resumoDaGuerraViva;

import 'cla_test.dart' show ApiFalsa, montar;

Map<String, dynamic> regras() => {
      'banca': 1000000, 'premio': 500000, 'max_operacoes': 30, 'max_abertas': 6, 'min_ordem': 10000, 'custo_pct': 0.1, 'melhores': 10, 'min_jogadores': 3,
      'moedas': [{'simbolo': 'BTC', 'nome': 'Bitcoin'}, {'simbolo': 'ETH', 'nome': 'Ethereum'}],
    };

Map<String, dynamic> aoVivo({List<Map<String, dynamic>> posicoes = const []}) => {
      'guerra': {'id': 'gv1', 'estado': 'ao_vivo', 'inicio': '2026-03-07T03:00:00.000Z', 'fim': '2026-03-09T03:00:00.000Z', 'agora': '2026-03-08T03:00:00.000Z', 'proxima': '2026-03-14T03:00:00.000Z'},
      'regras': regras(), 'ativa': true, 'precos': {'BTC': 100000.0, 'ETH': 4000.5},
      'eu': {'caixa': 900000, 'patrimonio': 1012000, 'retorno_pct': 1.2, 'ops': 1, 'jogando': true, 'posicoes': posicoes, 'fechadas': []},
      'ranking': [
        {'posicao': 1, 'clan_id': 'c1', 'nome': 'Lobos', 'sigla': 'LBM', 'pontuacao': 3.5, 'jogadores': 4, 'qualificado': true},
        {'posicao': 2, 'clan_id': 'c2', 'nome': 'Ursos', 'sigla': 'URS', 'pontuacao': -1.0, 'jogadores': 1, 'qualificado': false},
      ],
      'meu_cla': {'clan_id': 'c1', 'membros': [{'nome': 'ana', 'retorno_pct': 4.0, 'ops': 3}]},
      'resultado': null,
    };

void main() {
  testWidgets('guerra ao vivo: contagem, prêmio, placar dos clãs e posição aberta', (t) async {
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(posicoes: [{'id': 'p1', 'moeda': 'BTC', 'lado': 'compra', 'valor': 100000, 'pnl': 12000, 'pnl_pct': 12.0}]),
      'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': [{'f': 1.0}, {'f': 2.0}]},
    });
    await montar(t, ClaGuerraViva(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2400));
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
    final txt = (t.widget(find.byKey(const Key('gv_contagem'))) as Text).data;
    expect(['24:00:00', '23:59:59'], contains(txt));                         // 24 h para o fim, contadas do relógio do servidor
    expect(find.byKey(const Key('gv_premio')), findsOneWidget);
    expect(find.textContaining('T\$ 5.000,00'), findsWidgets);
    expect(find.text('Lobos [LBM]'), findsOneWidget);
    expect(find.textContaining('precisa de 3 para valer'), findsOneWidget);
    expect(find.text('+1.20%'), findsOneWidget);
    expect(find.textContaining('Compra BTC'), findsOneWidget);
    await t.pumpWidget(const SizedBox());                                    // desmonta: cancela os temporizadores
  });

  testWidgets('comprar manda moeda, lado e valor em centavos com a mesma chave se repetir; erro do servidor aparece', (t) async {
    var n = 0;
    final api = ApiFalsa({
      'GET /clas/c1/guerra-viva': (_) => aoVivo(),
      'GET /clas/c1/guerra-viva/grafico/BTC': (_) => {'velas': []},
      'POST /clas/c1/guerra-viva/abrir': (c) => n++ == 0 ? throw ApiErro('Banca da guerra insuficiente para essa ordem.') : {'ok': true},
    });
    await montar(t, ClaGuerraViva(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2400));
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
    await montar(t, ClaGuerraViva(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2400));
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
    await montar(t, ClaGuerraViva(api: ClaApi(enc), clanId: 'c1'), tela: const Size(390, 2400));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('SEU CLÃ VENCEU!'), findsOneWidget);
    expect(find.byKey(const Key('gv_comprar')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  test('resumo do botão do hub', () {
    expect(resumoDaGuerraViva(aoVivo()), 'Ao vivo · 24h');
    expect(resumoDaGuerraViva({'guerra': {'estado': 'encerrada'}}), 'Próxima: sábado');
    expect(resumoDaGuerraViva(null), 'Ver guerra');
  });
}
