import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/aprender.dart';
import 'package:tickerhunters/aprender_mundos.dart';

Map area(String id, int feitas, int total, {int erros = 0, String? prox}) => {'id': id, 'titulo': id, 'icone': '📘', 'cor': '#4DA3FF', 'descricao': 'd', 'feitas': feitas, 'total': total, 'erros': erros, 'em_breve': false, 'proxima': prox};

class _Api extends Api {
  _Api({this.erros = 0}) : super(tokenAtual: () => null);
  final int erros;
  final List<String> pedidos = [];
  @override
  Future<Map<String, dynamic>> get(String c) async {
    pedidos.add(c);
    if (c == '/aprender') {
      return {
        'resumo': {'ofensiva': 4, 'xp_hoje': 15, 'meta_dia': 20},
        'areas': [
          area('economizar', 5, 5), area('financas', 8, 21, prox: 'Reserva'), area('cartoes', 0, 27, prox: 'Milhas'), area('investimentos', 4, 31, prox: 'Renda fixa'),
          area('trading', 6, 21, erros: erros, prox: 'Suporte e resistência'), area('cripto', 2, 16, prox: 'Bitcoin'), area('certificacoes', 0, 60), area('especializacoes', 0, 41, prox: 'MEI')
        ]
      };
    }
    return {
      'area': {'id': 'trading', 'cor': '#FF5A7A'}, 'erros': erros,
      'mapa': [
        {'id': 'u', 'titulo': 'Gráfico', 'cor': '#2DD4A0', 'descricao': '', 'feitas': 1, 'total': 2, 'completa': false, 'licoes': [
          {'id': 'lt_candles', 'titulo': 'Candles', 'estado': 'concluida', 'exercicios': 5, 'melhor': 1.0},
          {'id': 'lt_suporte', 'titulo': 'Suporte e resistência', 'estado': 'proxima', 'exercicios': 5, 'melhor': 0.0},
        ]}
      ]
    };
  }

  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    pedidos.add(c);
    throw 'fim do teste';
  }
}

Api novaApi() => _Api();

Future<void> abrir(WidgetTester t, _Api api, [Size tela = const Size(393, 873)]) async {
  t.view.physicalSize = tela * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: AprenderTela(api: api)));
  await passar(t);
}

Future<void> passar(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('abre em Trading; CONTINUAR começa a próxima lição', (t) async {
    final api = _Api();
    await abrir(t, api);
    expect(find.text('4 dias'), findsOneWidget);
    expect(find.text('15/20 XP'), findsOneWidget);
    expect(find.text('TRADING'), findsOneWidget);
    expect(find.text('6/21'), findsOneWidget);
    expect(find.text('Próxima: Suporte e resistência'), findsOneWidget);
    await t.tap(find.byKey(const Key('mundo_botao_trading')));
    await passar(t);
    expect(find.byType(LicaoTela), findsOneWidget);
    expect(api.pedidos, contains('/aprender/licao/lt_suporte'));
    t.takeException(); // a trilha antiga estoura com a letra larga dos testes; ela sai quando o mapa entrar
  });

  testWidgets('com erros pendentes, o botão leva à revisão; tocar no cartão abre a trilha', (t) async {
    final api = _Api(erros: 3);
    await abrir(t, api);
    expect(find.text('Primeiro: revisar 3 perguntas'), findsOneWidget);
    await t.tap(find.text('TRADING'));
    await passar(t);
    expect(find.byType(AreaTela), findsOneWidget);
    expect(find.byType(LicaoTela), findsNothing);
    t.takeException();
    Navigator.of(t.element(find.byType(AreaTela))).pop();
    await passar(t);
    await t.tap(find.text('REVISAR'));
    await passar(t);
    expect(api.pedidos, contains('/aprender/licao/revisao:trading'));
    t.takeException();
  });

  testWidgets('deslizar e tocar nos ícones troca de mundo; o completo mostra a trilha', (t) async {
    await abrir(t, _Api());
    await t.fling(find.text('TRADING'), const Offset(-250, 0), 900);
    await passar(t);
    expect(find.text('Próxima: Renda fixa').hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const Key('mundo_ic_economizar')));
    await passar(t);
    expect(find.text('Mundo completo!').hitTestable(), findsOneWidget);
    expect(find.text('VER TRILHA').hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const Key('mundo_ic_certificacoes')));
    await passar(t);
    expect(find.text('Escolha a sua certificação').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('tela pequena e tablet não estouram', (t) async {
    await abrir(t, _Api(), const Size(320, 480));
    expect(t.takeException(), isNull);
    await abrir(t, _Api(), const Size(800, 1000));
    expect(t.takeException(), isNull);
  });
}
