import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_doacoes.dart';
import 'package:tickerhunters/som.dart';

Map<String, dynamic> _carta(String id, String nome) => {
      'id': id, 'nome': nome, 'raridade': 'comum', 'tipo': 'candle', 'nivel': 2, 'nivel_max': 5, 'frag': 3, 'custo': 40,
      'cores': {'principal': '#2EE59D', 'brilho': '#FFD76A'}, 'assets': {'carta': null}, 'caracteristicas': <String>[], 'indicadores': <String>[],
      'regra': {'compra': '', 'venda': ''}, 'carta': <String, String>{},
    };

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final chamadas = <String>[];
  var rec = 2, tenho = 3, meuPedido = false, hoje = 0;

  Map<String, dynamic> get _estado => {
        'doados_hoje': hoje, 'doar_max_dia': 20, 'pedir_em_h': meuPedido ? 8 : 0, 'doados': hoje, 'recebidos': 0, 'limites': {'comum': 10},
        'pedidos': [
          if (meuPedido) {'id': 'p2', 'de': 'eu@x', 'meu': true, 'sid': 'martelo', 'nome': 'Martelo', 'rec': 0, 'max': 10, 'tenho': 0, 'carta': _carta('martelo', 'Martelo')},
          {'id': 'p1', 'de': 'ana@x', 'meu': false, 'sid': 'engolfo_alta', 'nome': 'Engolfo de Alta', 'rec': rec, 'max': 10, 'tenho': tenho, 'carta': _carta('engolfo_alta', 'Engolfo de Alta')},
        ],
      };

  @override
  Future<Map<String, dynamic>> get(String caminho) async => caminho == '/setups' ? {'itens': [_carta('martelo', 'Martelo')]} : _estado;

  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    chamadas.add('$caminho $corpo');
    if (caminho.endsWith('/doar')) (rec++, tenho--, hoje++);
    if (caminho.endsWith('/pedidos')) meuPedido = true;
    return _estado;
  }
}

void main() {
  setUpAll(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
  });

  testWidgets('Doação no clã: doar 1 fragmento e pedir os seus', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api();
    await t.pumpWidget(MaterialApp(home: ClaDoacoes(api: api, clanId: 'c1', nomes: const {'ana@x': 'Ana'})));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Ana pede'), findsOneWidget);
    expect(find.text('Você tem 3 fragmentos desta carta'), findsOneWidget);
    await t.tap(find.byKey(const Key('doar_p1')));
    await t.pump(const Duration(seconds: 1));
    expect(api.chamadas.single, '/clas/c1/doar {para: ana@x, pedido: p1}');
    expect(find.text('Doados hoje: 1/20'), findsOneWidget);
    expect(find.text('Você tem 2 fragmentos desta carta'), findsOneWidget);

    await t.tap(find.byKey(const Key('pedir_frag')));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));                                      // a folha sobe depois de carregar as cartas
    expect(find.text('Qual carta você quer subir?'), findsOneWidget);
    await t.tap(find.byKey(const Key('pedir_martelo')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(api.chamadas.last, '/clas/c1/pedidos {setup: martelo}');
    expect(find.text('SEU PEDIDO'), findsOneWidget);
    expect(find.text('Novo pedido em 8 h'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
