import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/grafico_tela.dart';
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

void main() => testWidgets('ao abrir o app, o aviso da linha aparece e VER abre o gráfico; em partida não confere', (t) async {
      SharedPreferences.setMockInitialValues({'tour_visto': true});
      t.view.physicalSize = const Size(393 * 3, 873 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final api = _Api();
      await t.pumpWidget(MaterialApp(home: Principal(api: api)));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('🔔 PETR4 chegou na sua resistência'), findsOneWidget);
      await t.tap(find.text('VER'));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
      expect(find.byType(GraficoTela), findsOneWidget);
      expect(find.text('PETR4'), findsWidgets);
      expect(api.conferidas, 1);
      modoJogo.value = 1;
      await t.pump(const Duration(minutes: 5, seconds: 1));
      expect(api.conferidas, 1);
      modoJogo.value = 0;
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });
