import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/historico_carteira.dart';
import 'package:tickerhunters/relatorio_trader.dart';

import 'cla_test.dart' show ApiFalsa;

const _telas = [Size(320, 568), Size(390, 844), Size(844, 390)];

Future<void> _abre(WidgetTester t, Widget w, Size z) async {
  t.view.physicalSize = z;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(home: w));
  await t.pump();
  await t.pump(const Duration(seconds: 1));
}

void main() {
  const vazio = {'total': 0, 'partidas': 0, 'pct': null, 'anterior': null, 'barras': [], 'operacoes': 0, 'acerto': null, 'fator': null, 'ganho_medio': null, 'perda_media': null, 'melhor': null, 'forte': null, 'melhorar': null, 'trofeus': null, 'carteira': null, 'aprender': 0};
  const cheio = {
    'total': 1240.5, 'partidas': 14, 'pct': 12.4, 'anterior': 890.2, 'barras': [['SEG', 320], ['TER', -150], ['QUA', null]], 'operacoes': 31, 'acerto': 61, 'fator': 2.3, 'ganho_medio': 115.5, 'perda_media': 79.5, 'melhor': 310,
    'forte': {'id': 'tendencia', 'nome': 'Tendência', 'valor': 85}, 'melhorar': {'id': 'risco', 'nome': 'Risco', 'valor': 48}, 'trofeus': -12, 'carteira': 8.4, 'aprender': 340,
  };

  testWidgets('Relatório do Trader: abre na semana, troca de período e nunca mostra zero no que não foi calculado', (t) async {
    final api = ApiFalsa({'GET /trade/relatorio': (_) => <String, dynamic>{'hoje': vazio, 'semana': cheio, 'temporada': {...cheio, 'total': -500.0, 'anterior': 100.0}}});
    for (final z in _telas) {
      await _abre(t, RelatorioTraderTela(api: api), z);
      for (final x in ['+T\$ 1.240,50', '+12,4%', '14 partidas', 'T\$ 350,30', ' a mais que na semana passada', '61%', '2,30', '-T\$ 79,50', 'Ponto forte: Tendência', '-12', '+8,4%']) {
        expect(find.text(x), findsOneWidget, reason: '$x em $z');
      }
      await t.tap(find.byKey(const Key('rel_aba_0')));
      await t.pump();
      expect(find.textContaining('Nenhuma partida hoje ainda'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(7)); // acerto, fator, ganho, perda, melhor, troféus e carteira
      expect(find.byKey(const Key('rel_comparacao')), findsNothing);
      await t.tap(find.byKey(const Key('rel_aba_2')));
      await t.pump();
      expect(find.text(' a menos que na temporada passada'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Relatório do Trader: sem resposta do servidor, oferece tentar de novo', (t) async {
    var falha = true;
    final api = ApiFalsa({'GET /trade/relatorio': (_) => falha ? throw Exception('x') : <String, dynamic>{'hoje': vazio, 'semana': vazio, 'temporada': vazio}});
    await _abre(t, RelatorioTraderTela(api: api), const Size(390, 844));
    falha = false;
    await t.tap(find.text('TENTAR DE NOVO'));
    await t.pump();
    await t.pump();
    expect(find.byKey(const Key('rel_total')), findsOneWidget);
  });

  testWidgets('Histórico: agrupa por mês e mostra o resultado só das vendas', (t) async {
    final ano = DateTime.now().year;
    final api = ApiFalsa({
      'GET /carteira/historico': (_) => <String, dynamic>{
            'resumo': {'compras': 1, 'vendas': 1, 'resultado_vendas': -120.0, 'proventos': 0},
            'itens': [
              {'tipo': 'compra', 'd': '$ano-03-22', 'rotulo': 'Petrobras · PETR4', 'q': 10, 'p': 38.42, 'v': 384.2},
              {'tipo': 'venda', 'd': '$ano-03-20', 'rotulo': 'Bitcoin · BTC', 'q': .01, 'v': 3420.0, 'r': -120.0},
              {'tipo': 'recusada', 'd': '${ano - 1}-11-25', 'rotulo': 'Itaú · ITUB4', 'm': 'caixa insuficiente'},
              {'tipo': 'bonus', 'd': '${ano - 1}-11-20', 'm': 'Prêmio', 'v': 500.0},
              {'tipo': 'desdobramento', 'd': '${ano - 1}-11-02', 't': 'VALE3', 'm': '1 para 2'},
            ],
          },
    });
    for (final z in _telas) {
      await _abre(t, HistoricoCarteiraTela(api: api), z);
      expect(find.text('-T\$ 120,00', skipOffstage: false), findsNWidgets(2)); // no resumo e na venda
      for (final x in ['MARÇO', 'NOVEMBRO DE ${ano - 1}', 'Compra · PETR4', '22/03 · 10 un. a T\$ 38,42', '20/03 · 0,01 un.', '25/11 · caixa insuficiente', 'Bônus', 'Desdobramento · VALE3']) {
        expect(find.text(x, skipOffstage: false), findsOneWidget, reason: '$x em $z');
      }
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Histórico vazio convida a comprar', (t) async {
    await _abre(t, HistoricoCarteiraTela(api: ApiFalsa({'GET /carteira/historico': (_) => <String, dynamic>{'resumo': {}, 'itens': []}})), const Size(390, 844));
    expect(find.textContaining('Nenhuma operação ainda'), findsOneWidget);
  });
}
