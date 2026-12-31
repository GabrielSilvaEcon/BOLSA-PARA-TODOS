import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/aprender.dart';
import 'package:tickerhunters/aprender_mapa.dart';
import 'package:tickerhunters/aprender_mundos.dart';

Map area(String id, int feitas, int total, {int erros = 0, String? prox}) => {'id': id, 'titulo': id, 'icone': '📘', 'cor': '#4DA3FF', 'descricao': 'd', 'feitas': feitas, 'total': total, 'erros': erros, 'em_breve': false, 'proxima': prox};

class _Api extends Api {
  _Api({this.erros = 0, this.avatar, this.trilhas}) : super(tokenAtual: () => null);
  final int erros;
  final String? avatar;
  final List<Map>? trilhas;
  final List<String> pedidos = [];
  @override
  Future<Map<String, dynamic>> get(String c) async {
    pedidos.add(c);
    if (c == '/eu') return {'avatar_img': avatar};
    if (c == '/aprender') {
      return {
        'resumo': {'ofensiva': 4, 'xp_hoje': 15, 'meta_dia': 20},
        'areas': [
          area('economizar', 5, 5), area('financas', 8, 21, prox: 'Reserva'), area('cartoes', 0, 27, prox: 'Milhas'), area('investimentos', 4, 31, prox: 'Renda fixa'),
          area('trading', 6, 21, erros: erros, prox: 'Suporte e resistência'), area('tecnica', 0, 10, prox: 'Candles'), area('cripto', 2, 16, prox: 'Bitcoin'), area('certificacoes', 0, 60), area('especializacoes', 0, 41, prox: 'MEI'), area('economia', 0, 60, prox: 'Inflação')
        ]
      };
    }
    return {
      'area': {'id': 'trading', 'cor': '#FF5A7A'}, 'erros': erros,
      'resumo': {'ofensiva': 4, 'xp_hoje': 15, 'meta_dia': 20},
      'mapa': trilhas ?? [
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

Map trilha(String id, String nome, int n, int feitas, {bool proxima = false}) => {
      'id': id, 'titulo': nome, 'cor': '#2DD4A0', 'feitas': feitas, 'total': n, 'completa': n == feitas,
      'licoes': [for (var i = 0; i < n; i++) {'id': '$id$i', 'titulo': ['Candlesticks', 'Tendências', 'Suporte e resistência', 'Volume', 'Price action', 'Stop loss', 'Plano operacional', 'Rompimento'][i % 8], 'estado': i < feitas ? 'concluida' : (proxima && i == feitas ? 'proxima' : 'livre'), 'exercicios': 5, 'melhor': 0.0}]
    };

const rosto = 'pg:{"genero":"m","pele":2}';
Api novaApi({List<Map>? trilhas}) => _Api(avatar: rosto, trilhas: trilhas);

Future<void> abrirMapa(WidgetTester t, _Api api, [Size tela = const Size(393, 800)]) async {
  t.view.physicalSize = tela * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(key: UniqueKey(), home: AreaTela(api: api, area: 'trading', titulo: 'Trading')));
  await passar(t);
}

/// Abre a entrada do Aprender e, com [assunto], os mundos dele.
Future<void> abrir(WidgetTester t, _Api api, {Size tela = const Size(393, 873), String? assunto = 'TRADE'}) async {
  t.view.physicalSize = tela * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(key: UniqueKey(), home: AprenderTela(api: api)));
  await passar(t);
  if (assunto != null) await entrar(t, assunto);
}

Future<void> entrar(WidgetTester t, String assunto) async {
  await t.ensureVisible(find.byKey(Key('assunto_$assunto')));
  await t.pump();
  await t.tap(find.byKey(Key('assunto_$assunto')));
  await passar(t);
}

Future<void> voltar(WidgetTester t) async {
  await t.tap(find.byTooltip('Voltar'));
  await passar(t);
}

Future<void> passar(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('TRADE abre em Trading; CONTINUAR começa a próxima lição', (t) async {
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
    expect(t.takeException(), isNull);
  });

  testWidgets('com erros pendentes, o botão leva à revisão; tocar no cartão abre a trilha', (t) async {
    final api = _Api(erros: 3);
    await abrir(t, api);
    expect(find.text('Primeiro: revisar 3 perguntas'), findsOneWidget);
    await t.tap(find.text('TRADING'));
    await passar(t);
    expect(find.byType(AreaTela), findsOneWidget);
    expect(find.byType(LicaoTela), findsNothing);
    Navigator.of(t.element(find.byType(AreaTela))).pop();
    await passar(t);
    await t.tap(find.text('REVISAR'));
    await passar(t);
    expect(api.pedidos, contains('/aprender/licao/revisao:trading'));
  });

  testWidgets('a entrada pergunta o que estudar: um cartão por assunto, com progresso e aviso de revisão', (t) async {
    await abrir(t, _Api(erros: 2), assunto: null);
    expect(find.text('O que você quer estudar?'), findsOneWidget);
    for (final g in gruposAprender.keys) {
      expect(find.byKey(Key('assunto_$g')).hitTestable(), findsOneWidget); // todos cabem na tela, sem rolar
    }
    expect(find.text('6/31'), findsOneWidget); // TRADE: 6/21 + 0/10
    expect(find.text('6/107'), findsOneWidget); // MERCADO FINANCEIRO: 4/31 + 2/16 + 0/60
    expect(find.text('2 para revisar'), findsOneWidget);
    expect(find.text('TRADING'), findsNothing);
    await entrar(t, 'MERCADO\nFINANCEIRO');
    expect(find.byKey(const Key('nome_assunto')), findsOneWidget);
    expect(find.text('INVESTIMENTOS').hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('mundo_ic_cripto')), findsOneWidget);
    expect(find.byKey(const Key('mundo_ic_trading')), findsNothing); // só os mundos do assunto escolhido
    await voltar(t);
    expect(find.text('O que você quer estudar?'), findsOneWidget);
  });

  test('cada mundo no assunto certo', () {
    expect({for (final e in gruposAprender.entries) e.key.replaceAll('\n', ' '): e.value.$1}, {
      'TRADE': ['trading', 'tecnica', 'risco', 'psicologia'],
      'MERCADO FINANCEIRO': ['investimentos', 'cripto', 'certificacoes'],
      'MEU DINHEIRO': ['financas', 'economizar', 'cartoes', 'especializacoes'],
      'ECONOMIA': ['economia'],
    });
    expect(mundosAprender['especializacoes']!.$1, 'VIDA PRÁTICA');
  });

  test('todo mundo do Aprender está em um assunto, e só em um', () {
    final l = [for (final g in gruposAprender.values) ...g.$1];
    expect(l.toSet(), mundosAprender.keys.toSet());
    expect(l.length, l.toSet().length);
  });

  testWidgets('deslizar e tocar nos ícones troca de mundo; o completo mostra a trilha', (t) async {
    await abrir(t, _Api(), assunto: 'MERCADO\nFINANCEIRO');
    await t.fling(find.text('INVESTIMENTOS'), const Offset(-250, 0), 900);
    await passar(t);
    expect(find.text('Próxima: Bitcoin').hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const Key('mundo_ic_investimentos')));
    await passar(t);
    expect(find.text('Próxima: Renda fixa').hitTestable(), findsOneWidget);
    await voltar(t);
    await entrar(t, 'MEU\nDINHEIRO');
    expect(find.text('MEU DINHEIRO'), findsOneWidget);
    await t.tap(find.byKey(const Key('mundo_ic_economizar')));
    await passar(t);
    expect(find.text('Mundo completo!').hitTestable(), findsOneWidget);
    expect(find.text('VER TRILHA').hitTestable(), findsOneWidget);
    await voltar(t);
    // com um mundo só, o assunto abre direto a trilha
    await entrar(t, 'ECONOMIA');
    expect(find.byType(MundosTela), findsNothing);
    expect(find.byType(AreaTela), findsOneWidget);
    Navigator.of(t.element(find.byType(AreaTela))).pop();
    await passar(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('tela pequena e tablet não estouram', (t) async {
    for (final tela in const [Size(320, 480), Size(393, 873), Size(800, 1000)]) {
      for (final g in [null, ...gruposAprender.keys]) {
        await abrir(t, _Api(erros: 12), tela: tela, assunto: g);
        expect(t.takeException(), isNull);
      }
    }
  });

  test('trilha grande se divide em mapas de tamanho parecido; os botões se espalham pela estrada', () {
    List<int> t(int n) => [for (final p in partesDaTrilha([for (var i = 0; i < n; i++) {'id': i}])) p.length];
    expect(t(7), [7]);
    expect(t(8), [4, 4]);
    expect(t(11), [6, 5]);
    expect(lugaresNoMapa(7), [0, 1, 2, 3, 4, 5, 6]);
    for (var n = 1; n <= 7; n++) {
      expect(lugaresNoMapa(n).toSet().length, n);
    }
  });

  testWidgets('mapa: JOGAR começa a próxima; tocar no botão mostra as opções; o rosto do jogador marca a lição', (t) async {
    final api = _Api(avatar: rosto, trilhas: [trilha('a', 'Leitura do gráfico', 7, 2, proxima: true)]);
    await abrirMapa(t, api);
    expect(find.text('LEITURA DO GRÁFICO'), findsOneWidget);
    expect(find.text('2 de 7 lições'), findsOneWidget);
    expect(find.byKey(const Key('mapa_avatar')), findsOneWidget);
    expect(find.byKey(const Key('mapa_depois')), findsNothing); // uma trilha só
    await t.tap(find.byKey(const Key('licao_a4')));
    await passar(t);
    expect(find.text('COMEÇAR LIÇÃO'), findsOneWidget);
    await t.tapAt(const Offset(20, 60));
    await passar(t);
    await t.tap(find.byKey(const Key('mapa_jogar')));
    await passar(t);
    expect(api.pedidos, contains('/aprender/licao/a2'));
    expect(t.takeException(), isNull);
  });

  testWidgets('mapa: abre na trilha da próxima lição e as setas trocam; sem avatar escolhido não há marcador', (t) async {
    await abrirMapa(t, _Api(trilhas: [trilha('a', 'Comece por aqui: lendo gráficos', 8, 8), trilha('b', 'A bolsa por dentro', 3, 1, proxima: true)]));
    expect(find.text('A BOLSA POR DENTRO'), findsOneWidget);
    expect(find.byKey(const Key('mapa_avatar')), findsNothing);
    await t.tap(find.byKey(const Key('mapa_antes')));
    await passar(t);
    expect(find.text('LENDO GRÁFICOS'), findsOneWidget);
    expect(find.text('8 de 8 lições · mapa 2 de 2'), findsOneWidget);
    await t.fling(find.byKey(const Key('mapa_cofre')), const Offset(200, 0), 900);
    await passar(t);
    expect(find.text('8 de 8 lições · mapa 1 de 2'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('mapa: erros pendentes pedem revisão; mundo completo leva à prática', (t) async {
    final api = _Api(erros: 2, trilhas: [trilha('a', 'Trilha', 3, 1, proxima: true)]);
    await abrirMapa(t, api);
    expect(find.text('2 perguntas para acertar'), findsOneWidget);
    await t.tap(find.text('REVISAR'));
    await passar(t);
    expect(api.pedidos, contains('/aprender/licao/revisao:trading'));
    await abrirMapa(t, _Api(trilhas: [trilha('a', 'Trilha', 3, 3)]));
    expect(find.text('Pratique no Trade Battle'), findsOneWidget);
  });

  testWidgets('mapa não estoura em tela pequena nem em tablet', (t) async {
    for (final tela in const [Size(320, 480), Size(393, 873), Size(800, 1000)]) {
      await abrirMapa(t, _Api(avatar: rosto, trilhas: [trilha('a', 'Comece por aqui: negócio próprio (MEI)', 7, 2, proxima: true), trilha('b', 'B', 1, 0)]), tela);
      expect(t.takeException(), isNull);
    }
  });
}
