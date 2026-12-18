import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';
import 'package:tickerhunters/som.dart';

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

  test('Aprender: sons de certo, errado, fim e lição perfeita existem e são diferentes', () {
    const sons = ['resp_certa', 'resp_errada', 'licao_fim', 'licao_perfeita'];
    final bytes = <String>{};
    for (final s in sons) {
      final f = File('assets/som/$s.wav');
      expect(f.existsSync(), isTrue, reason: s);
      bytes.add(f.lengthSync().toString() + f.readAsBytesSync().skip(200).take(64).join(','));
    }
    expect(bytes.length, sons.length);
  });

  test('fechar a operação: som positivo no ganho e negativo na perda', () {
    expect(somDoFechamento(12.5), 'saida_ganho');
    expect(somDoFechamento(-3), 'saida_perda');
    expect(somDoFechamento(0), 'saida_perda');
  });
}
