import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/relatorio_completo.dart';

void main() {
  testWidgets('relatório completo no app: resumo, operações e raio-x sem página web', (t) async {
    final dados = {
      'revelado': {'ticker': 'PETR4', 'periodo': '15 minutos · 02/12 a 05/12', 'demo': false},
      'lucro': 43.44, 'retorno': 8.7, 'pontos': 12.5, 'qualidade': 72, 'xp': 30,
      'stats': {'n_ops': 2, 'taxa_acerto': 50, 'ganho_medio': 60.0, 'perda_media': -16.6, 'payoff': 3.6, 'maior_queda': 16.6, 'maior_queda_pct': 3.2, 'com_stop': 1, 'taxas': 0.4},
      'sem_stop': false,
      'operacoes': [
        {'n': 1, 'lado': 'Compra', 'q': 25, 'entrada': 20.3, 'saida': 22.7, 'motivo': 'alvo', 'pnl': 60.0},
        {'n': 2, 'lado': 'Venda', 'q': 10, 'entrada': 22.0, 'saida': 23.66, 'motivo': 'stop', 'pnl': -16.6},
      ],
      'raiox': [{'t': 'O mercado', 'v': 'O preço foi de 20,00 para 22,00 (+10,0%): alta.'}],
    };
    t.view.physicalSize = const Size(600, 900); // a fonte dos testes é mais larga que a real
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(backgroundColor: Colors.indigo, body: RelatorioCompleto(dados: dados))));
    expect(find.text('PETR4'), findsOneWidget);
    expect(find.text('+T\$ 43,44'), findsOneWidget);
    expect(find.text('⭐ +30 XP nesta partida'), findsOneWidget);
    await t.tap(find.widgetWithText(Tab, 'Operações'));
    await t.pumpAndSettle();
    expect(find.text('−T\$ 16,60'), findsOneWidget);
    await t.tap(find.widgetWithText(Tab, 'Raio-X'));
    await t.pumpAndSettle();
    expect(find.text('O mercado'), findsOneWidget);
  });
}
