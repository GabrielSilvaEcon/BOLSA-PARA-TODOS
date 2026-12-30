import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/portal.dart';
import 'package:tickerhunters/vs.dart';

class _Api extends Api {
  _Api({this.achaEm = 1, this.comConfronto = true, this.cai = false}) : super(tokenAtual: () => null);
  final int achaEm;
  final bool comConfronto, cai;
  int consultas = 0;
  final posts = <String>[];
  @override
  Future<Map<String, dynamic>> get(String c) async {
    if (c == '/trade/fila') return ++consultas >= achaEm ? {'estado': 'partida', 'id': 's1'} : {'estado': 'fila'};
    if (c.endsWith('/confronto')) {
      if (!comConfronto) throw ApiErro('sem confronto');
      return {'voce': {'nome': 'ANA_H', 'cla': 'Touros'}, 'adversarios': [{'nome': 'Rafa', 'cla': 'Lobos', 'avatar_img': 'pg:{"cenario":"neon"}'}]};
    }
    return {};
  }

  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? b]) async {
    posts.add(c);
    if (cai && c == '/trade/fila') throw ApiErro('Sem internet');
    return {'estado': 'fila'};
  }
}

Future<void> _abre(WidgetTester t, _Api api) async {
  t.view.physicalSize = const Size(393, 760);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: Builder(
      builder: (ctx) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => abrirPortal(ctx, api: api, rota: '/trade/fila', entrar: () => api.post('/trade/fila'), confronto: (id) => '/trade/salas/$id/confronto', abrir: (id) => MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('PARTIDA')))),
            child: const Text('BATALHAR'),
          ),
        ),
      ),
    ),
  ));
}

Future<void> _avanca(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('busca: sombra e lupa; achou: aparecem o nome, o clã e o VS, e a partida abre', (t) async {
    final api = _Api(achaEm: 2);
    await _abre(t, api);
    await t.tap(find.text('BATALHAR'));
    await _avanca(t, 1000);
    expect(find.text('PROCURANDO...'), findsOneWidget);
    expect(find.byKey(const Key('busca_lupa')), findsOneWidget);
    expect(find.textContaining('PLANO'), findsNothing); // o plano se escolhe em Minha Mesa
    expect(find.byKey(const Key('busca_adv')), findsNothing);
    expect(t.getCenter(find.byKey(const Key('busca_voce'))).dx, closeTo(393 / 2, 12), reason: 'no meio do cenário');
    expect(find.text('Rafa'), findsNothing, reason: 'nenhum adversário antes da confirmação');
    await _avanca(t, 4000); // 2ª consulta acha a partida
    await _avanca(t, 2600);
    expect(find.text('ADVERSÁRIO ENCONTRADO'), findsOneWidget);
    expect(find.text('ANA_H'), findsOneWidget);
    expect(find.text('Rafa'), findsOneWidget);
    expect(find.byKey(const Key('busca_lupa')), findsNothing);
    expect(find.text('Touros'), findsOneWidget);
    expect(find.text('Lobos'), findsOneWidget);
    expect(find.byType(SimboloVs), findsOneWidget);
    for (final (corpo, nome) in [('busca_adv', 'Rafa'), ('busca_voce', 'ANA_H')]) {
      final c = t.getRect(find.byKey(Key(corpo))), n = t.getRect(find.text(nome));
      expect(c.center.dx, closeTo(393 / 2, 12));
      expect(n.center.dx, closeTo(393 / 2, 2), reason: 'o nome fica aos pés, no meio');
      expect(n.center.dy, greaterThan(c.bottom - 20));
    }
    await _avanca(t, 3000);
    expect(find.text('PARTIDA'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('sem os dados do confronto: a partida abre do mesmo jeito (sem jogadores inventados)', (t) async {
    final api = _Api(comConfronto: false);
    await _abre(t, api);
    await t.tap(find.text('BATALHAR'));
    await _avanca(t, 4000);
    expect(find.byType(SimboloVs), findsNothing);
    await _avanca(t, 4000);
    expect(find.text('PARTIDA'), findsOneWidget);
  });

  testWidgets('sem conexão ao entrar na fila: explica o motivo e VOLTAR fecha a busca', (t) async {
    final api = _Api(cai: true);
    await _abre(t, api);
    await t.tap(find.text('BATALHAR'));
    await _avanca(t, 1000);
    expect(find.text('BUSCA ENCERRADA'), findsOneWidget);
    expect(find.textContaining('Sem internet'), findsOneWidget);
    expect(find.text('Rafa'), findsNothing);
    await t.tap(find.text('VOLTAR'));
    await _avanca(t, 600);
    expect(find.byType(PortalBatalhaTela), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('cancelar tira da fila; tocar duas vezes em BATALHAR abre uma busca só', (t) async {
    final api = _Api(achaEm: 99);
    await _abre(t, api);
    await t.tap(find.text('BATALHAR'));
    await t.tap(find.text('BATALHAR'), warnIfMissed: false);
    await _avanca(t, 1000);
    expect(find.byType(PortalBatalhaTela), findsOneWidget);
    expect(api.posts.where((p) => p == '/trade/fila').length, 1);
    await t.tap(find.text('CANCELAR'));
    await _avanca(t, 600);
    expect(find.byType(PortalBatalhaTela), findsNothing);
    expect(api.posts, contains('/trade/fila/sair'));
  });
}
