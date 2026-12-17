import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';

void main() {
  test('cada desfecho tem o seu som, todos diferentes e todos existem', () {
    final sons = {
      somDaSaida('manual', 50),
      somDaSaida('manual', -50),
      somDaSaida('alvo', 80),
      somDaSaida('stop', -30),
      somDaSaida('stop_movel', 20),
      somDaSaida('limite', -200),
      'ordem_entrada',
    };
    expect(sons.length, 7);
    expect(somDaSaida('fim', 10), 'op_lucro');
    expect(somDaSaida('fim', -10), 'op_prejuizo');
    for (final s in sons) {
      expect(File('assets/som/$s.wav').existsSync(), isTrue, reason: s);
    }
  });

  test('linha de entrada: verde no lucro, vermelha no prejuízo, azul zerada', () {
    expect(corDaEntrada(1), const Color(0xFF26D07C));
    expect(corDaEntrada(-1), const Color(0xFFFF4D6D));
    expect(corDaEntrada(0), const Color(0xFF4B8BFF));
  });

  test('sequência de acertos: aviso a partir de 2, som sobe até o nível 5 e existe', () {
    expect(avisoSequencia(0), isNull);
    expect(avisoSequencia(1), isNull);
    final sons = [for (final n in [2, 3, 4, 5, 9]) avisoSequencia(n)!.$2];
    expect(sons, ['seq_2', 'seq_3', 'seq_4', 'seq_5', 'seq_5']);
    expect(avisoSequencia(9)!.$1, contains('9'));
    for (final s in sons.toSet()) {
      expect(File('assets/som/$s.wav').existsSync(), isTrue);
    }
  });
}
