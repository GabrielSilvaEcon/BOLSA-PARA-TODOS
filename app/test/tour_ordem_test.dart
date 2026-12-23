import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/tour.dart';

void main() {
  test('tour começa pela Escola (Treino) e pela Batalha; Carteira fica por último', () {
    final secoes = [for (final p in passosTour) if (p.secao) p.titulo];
    expect(secoes.take(5).toList(), ['Bem-vindo, caçador!', '1 · Treino', '2 · Batalha', '3 · Aprender', '4 · Carteira']);
    final treino = passosTour.firstWhere((p) => p.titulo == '1 · Treino');
    expect(treino.alvo, 'home_treino');
    expect(treino.evento, 'partida'); // a Escola avisa ao terminar ou pular
    expect(treino.marco, 'jogar');
    // eventos que nenhuma tela dispara mais (travavam o tour)
    expect(passosTour.where((p) => p.evento == 'tela_trade' || p.alvo == 'trade_solo'), isEmpty);
    // os mesmos marcos (prêmios) de antes, uma vez cada
    final marcos = [for (final p in passosTour) if (p.marco != null) p.marco];
    expect(marcos..sort(), ['analisar', 'aprender', 'comprar', 'fim', 'jogar']);
  });
}
