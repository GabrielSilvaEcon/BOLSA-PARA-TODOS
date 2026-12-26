import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/navegacao.dart';

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  int conferidas = 0;
  @override
  Future<Map<String, dynamic>> get(String c) async => c.startsWith('/mercado/acao')
      ? {
          'nome': 'Petrobras', 'preco': 42.1, 'var_dia': 1.0, 'fonte': 'Yahoo Finance',
          'serie': [for (var i = 1; i < 28; i++) {'t': '2026-11-${'$i'.padLeft(2, '0')}', 'o': 40, 'h': 43, 'l': 39, 'c': 42, 'v': 5}]
        }
      : throw 'sem rede';
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    if (c != '/mercado/linhas/conferir') throw 'sem rede';
    conferidas++;
    return {'novos': [{'titulo': 'PETR4 chegou na sua resistência', 'grafico': {'caminho': '/mercado/acao/PETR4', 'codigo': 'PETR4', 'moeda': 'R\$'}}]};
  }
}

void main() => testWidgets('Carteira desligada: o app não confere linhas de ativos de mercado', (t) async {
      SharedPreferences.setMockInitialValues({'tour_visto': true});
      t.view.physicalSize = const Size(393 * 3, 873 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final api = _Api();
      await t.pumpWidget(MaterialApp(home: Principal(api: api)));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(minutes: 5, seconds: 1));
      expect(api.conferidas, 0);
      expect(find.text('PETR4 chegou na sua resistência'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });
