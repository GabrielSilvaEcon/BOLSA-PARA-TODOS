import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/resultado_partida.dart';

ResultadoPartida _r({required List<Map<String, dynamic>> ops, double? variacao, double meus = 0, double rival = 0, Map<String, dynamic>? trofeus, bool rivalOperou = true}) => ResultadoPartida(
    estado: meus > rival ? 'vitoria' : 'derrota', pnl: meus, pct: 0, pontos: meus,
    placar: [{'voce': true, 'pontos': meus}, {'voce': false, 'pontos': rival, 'operou': rivalOperou}],
    operacoes: ops, vitorias: ops.where((o) => (o['val'] as double) > 0).length, derrotas: 0, empates: 0,
    compras: ops.where((o) => o['direcao'] == 'alta').length, vendas: ops.where((o) => o['direcao'] == 'baixa').length,
    ticker: 'X', nome: 'X', periodo: '', variacao: variacao, precoFinal: 1, velas: const [], trofeus: trofeus, xp: null);

void main() {
  test('sem operações explica que não dá para vencer', () {
    expect(_r(ops: const []).motivos.single, contains('nenhuma operação'));
  });
  test('derrota: diferença para o adversário e a direção errada', () {
    final m = _r(ops: [{'direcao': 'baixa', 'val': -50.0}], variacao: 2.0, meus: -50, rival: 30).motivos;
    expect(m.length, 2);
    expect(m[0], contains('a mais que você'));
    expect(m[1], contains('subiu'));
  });
  test('vitória: placar acima e no máximo 2 frases', () {
    final m = _r(ops: [{'direcao': 'alta', 'val': 80.0}, {'direcao': 'alta', 'val': -10.0}], variacao: 1.0, meus: 70, rival: 20).motivos;
    expect(m.first, contains('acima do adversário'));
    expect(m.length, lessThanOrEqualTo(2));
  });
  test('perda grande sugere o stop', () {
    final m = _r(ops: [{'direcao': 'alta', 'val': 20.0}, {'direcao': 'alta', 'val': -90.0}], meus: -70, rival: -70).motivos;
    expect(m.last, contains('stop'));
  });
  test('duelo repetido, prêmio em análise e adversário parado são avisados', () {
    final ops = [{'direcao': 'alta', 'val': -10.0}];
    expect(_r(ops: ops, meus: -10, trofeus: {'sem_premio': 3}).motivos.first, contains('sem prêmio'));
    expect(_r(ops: ops, meus: -10, trofeus: {'em_analise': true}).motivos.first, contains('em análise'));
    expect(_r(ops: ops, meus: -10, rivalOperou: false).motivos.first, contains('O adversário não abriu'));
  });
}
