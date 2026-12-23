import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/conquistas_batalha.dart';

Map<String, dynamic> _dados({bool pegoMissao = false, List vitrine = const []}) => {
      'missoes': [
        {'id': 'jogar3', 'nome': 'Jogue 3 batalhas', 'meta': 3, 'progresso': 3, 'pts': 15, 'pego': pegoMissao},
        {'id': 'vencer2', 'nome': 'Vença 2 batalhas', 'meta': 2, 'progresso': 1, 'pts': 20, 'pego': false},
      ],
      'recordes': {'melhor_seq': 4, 'vitorias': 12},
      'vitrine': vitrine,
      'medalhas': [
        {
          'id': 'vitorias', 'emblema': '🏆', 'nome': 'Vencedor', 'valor': 12, 'alcancado': 1,
          'niveis': [
            {'nivel': 'bronze', 'meta': 10, 'desc': 'Vença 10 batalhas', 'ok': true, 'pego': false, 'premio': {'tipo': 'ts', 'valor': 300}},
            {'nivel': 'prata', 'meta': 50, 'desc': 'Vença 50 batalhas', 'ok': false, 'pego': false, 'premio': {'tipo': 'fragmentos', 'valor': 10}},
            {'nivel': 'ouro', 'meta': 200, 'desc': 'Vença 200 batalhas', 'ok': false, 'pego': false, 'premio': {'tipo': 'ts', 'valor': 1500}},
          ],
        },
      ],
    };

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final pedidos = <String>[];
  @override
  Future<Map<String, dynamic>> get(String caminho) async => _dados();
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    pedidos.add(caminho);
    if (caminho.contains('missoes')) return {'pts': 15, 'conquistas': _dados(pegoMissao: true)};
    if (caminho.contains('vitrine')) return {'vitrine': corpo!['ids']};
    return {'tipo': 'ts', 'valor': 300, 'conquistas': _dados()};
  }
}

void main() {
  testWidgets('missões, recordes e medalhas: pegar missão, prêmio e vitrine', (t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api();
    await t.pumpWidget(MaterialApp(home: ConquistasBatalhaTela(api: api)));
    await t.pump();
    expect(find.text('Jogue 3 batalhas'), findsOneWidget);
    expect(find.text('4 vitórias'), findsOneWidget);
    await t.tap(find.byKey(const Key('missao_pegar_jogar3')));
    await t.pump();
    expect(api.pedidos, contains('/batalha/missoes/resgatar'));
    await t.scrollUntilVisible(find.byKey(const Key('medalha_pegar_vitorias_bronze')), 200);
    await t.tap(find.byKey(const Key('medalha_pegar_vitorias_bronze')));
    await t.pump();
    expect(api.pedidos, contains('/batalha/conquistas/resgatar'));
    if (find.byKey(const Key('revelacao')).evaluate().isNotEmpty) {
      await t.pump(const Duration(milliseconds: 3400));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(const Key('revelacao_ok')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }
    await t.tap(find.byKey(const Key('vitrine_vitorias')));
    await t.pump();
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('vitrine mostra as medalhas escolhidas', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: VitrineMedalhas(itens: [{'emblema': '🔥', 'nivel': 'ouro'}]))));
    expect(find.text('🔥'), findsOneWidget);
  });
}
