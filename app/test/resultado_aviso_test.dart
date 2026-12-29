import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/resultado_partida.dart';

ResultadoPartida _r({bool operei = true, bool rivalOperou = true, Map<String, dynamic>? trofeus}) => ResultadoPartida(
    estado: 'derrota', pnl: -10, pct: 0, pontos: -10,
    placar: [{'voce': true, 'pontos': -10.0}, {'voce': false, 'pontos': 5.0, 'operou': rivalOperou}],
    operacoes: [if (operei) {'direcao': 'alta', 'val': -10.0}], vitorias: 0, derrotas: 1, empates: 0, compras: 1, vendas: 0,
    ticker: 'X', nome: 'X', periodo: '', variacao: 1, precoFinal: 1, velas: const [], trofeus: trofeus, xp: null);

void main() {
  test('partida normal não tem aviso; quem ficou parado, duelo repetido e prêmio em análise são avisados', () {
    expect(_r().aviso, isNull);
    expect(_r(operei: false).aviso, contains('Você não abriu nenhuma operação'));
    expect(_r(rivalOperou: false).aviso, contains('O adversário não abriu'));
    expect(_r(trofeus: {'sem_premio': 3}).aviso, contains('sem prêmio'));
    expect(_r(trofeus: {'em_analise': true}).aviso, contains('em análise'));
  });
}
