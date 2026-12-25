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
        {
          'id': 'sequencia', 'emblema': '🔥', 'nome': 'Imparável', 'valor': 2, 'alcancado': 0,
          'niveis': [
            {'nivel': 'bronze', 'meta': 3, 'desc': 'Vença 3 batalhas seguidas', 'ok': false, 'pego': false, 'premio': {'tipo': 'ts', 'valor': 300}},
            {'nivel': 'prata', 'meta': 5, 'desc': 'Vença 5 batalhas seguidas', 'ok': false, 'pego': false, 'premio': {'tipo': 'fragmentos', 'valor': 10}},
            {'nivel': 'ouro', 'meta': 10, 'desc': 'Vença 10 batalhas seguidas', 'ok': false, 'pego': false, 'premio': {'tipo': 'ts', 'valor': 1500}},
          ],
        },
      ],
    };

class _Api extends Api {
  _Api([this.vitrine = const []]) : super(tokenAtual: () => null);
  final List vitrine;
  final pedidos = <String>[];
  @override
  Future<Map<String, dynamic>> get(String caminho) async => _dados(vitrine: vitrine);
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    pedidos.add(caminho);
    if (caminho.contains('missoes')) return {'pts': 15, 'conquistas': _dados(pegoMissao: true)};
    if (caminho.contains('vitrine')) return {'vitrine': corpo!['ids']};
    return {'tipo': 'ts', 'valor': 300, 'conquistas': _dados()};
  }
}

void main() {
  Future<_Api> abre(WidgetTester t, {Size tam = const Size(360, 780), List vitrine = const [], bool missoes = false}) async {
    t.view.physicalSize = tam;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api(vitrine);
    await t.pumpWidget(MaterialApp(home: ConquistasBatalhaTela(api: api, missoes: missoes)));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    return api;
  }

  Future<void> fecharRevelacao(WidgetTester t) async {
    if (find.byKey(const Key('revelacao')).evaluate().isEmpty) return;
    await t.pump(const Duration(milliseconds: 3400));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('revelacao_ok')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('missões e medalhas: pegar a missão, o prêmio do nível e ver quanto falta', (t) async {
    final api = await abre(t, missoes: true);
    expect(find.text('Jogue 3 batalhas'), findsOneWidget);
    expect(find.text('+20 pts do Passe'), findsOneWidget);
    expect(find.text('1 de 2'), findsOneWidget);
    expect(find.text('Imparável'), findsNothing);                                 // as medalhas ficam na outra aba
    expect(find.byKey(const Key('missao_pegar_vencer2')), findsNothing);
    await t.tap(find.byKey(const Key('missao_pegar_jogar3')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(api.pedidos, contains('/batalha/missoes/resgatar'));
    expect(find.byKey(const Key('missao_ok_jogar3')), findsOneWidget);
    await t.pump(const Duration(seconds: 5));                                    // o aviso da missão sai da frente
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('mc_aba_1')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Jogue 3 batalhas'), findsNothing);
    await t.drag(find.byType(ListView), const Offset(0, -300));
    await t.pump();
    expect(find.text('1 de 6'), findsOneWidget);
    expect(find.text('Vença 50 batalhas'), findsOneWidget);                      // o próximo nível
    expect(find.textContaining('12 / 50', findRichText: true), findsOneWidget);
    expect(find.textContaining('2 / 3', findRichText: true), findsOneWidget);
    await t.tap(find.byKey(const Key('medalha_pegar_vitorias_bronze')));
    await t.pump();
    expect(api.pedidos, contains('/batalha/conquistas/resgatar'));
    await fecharRevelacao(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('vitrine: o "+" escolhe uma medalha ganha, e tocar nela deixa tirar', (t) async {
    final api = await abre(t);
    await t.tap(find.byKey(const Key('vitrine_mais_0')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('escolher_sequencia')), findsNothing);           // ainda não ganhou essa
    await t.tap(find.byKey(const Key('escolher_vitorias')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(api.pedidos, contains('/batalha/vitrine'));
    expect(find.byKey(const Key('na_vitrine_vitorias')), findsOneWidget);
    await t.tap(find.byKey(const Key('na_vitrine_vitorias')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('TIRAR DA VITRINE'), findsOneWidget);
    await t.tap(find.byKey(const Key('vitrine_vitorias')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('na_vitrine_vitorias')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('medalha trancada explica o que falta e não vai para a vitrine', (t) async {
    await abre(t);
    await t.drag(find.byType(ListView), const Offset(0, -400));
    await t.pump();
    await t.tap(find.byKey(const Key('medalha_sequencia')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Vença 10 batalhas seguidas'), findsOneWidget);
    expect(find.text('Ganhe o bronze para colocar na vitrine.'), findsOneWidget);
    expect(find.byKey(const Key('vitrine_sequencia')), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final tam in const [Size(320, 568), Size(844, 390), Size(900, 1200)]) {
    testWidgets('cabe em ${tam.width.toInt()}x${tam.height.toInt()}', (t) async {
      await abre(t, tam: tam, vitrine: ['vitorias']);
      await t.drag(find.byType(ListView), const Offset(0, -2000));
      await t.pump();
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a tela de confronto mostra as medalhas escolhidas', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: VitrineMedalhas(itens: [{'id': 'sequencia', 'nome': 'Imparável', 'nivel': 'ouro'}, {'id': 'dias', 'nome': 'Assíduo', 'nivel': 'bronze'}]))));
    expect(find.byType(MedalhaEstrela), findsNWidgets(2));
    expect(find.bySemanticsLabel('Imparável, Ouro'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('as missões voltam à meia-noite de Brasília', () {
    expect(faltaParaVirarODia(DateTime.utc(2026, 12, 25, 23, 30)), '3h 30min'); // 20:30 em Brasília
    expect(faltaParaVirarODia(DateTime.utc(2026, 12, 26, 2, 45)), '15min');
    expect(faltaParaVirarODia(DateTime.utc(2026, 12, 26, 3)), '24h 0min');
  });
}
