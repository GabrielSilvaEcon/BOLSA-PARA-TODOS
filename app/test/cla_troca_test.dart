import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_troca.dart';
import 'package:tickerhunters/som.dart';

Map<String, dynamic> _s(String id, String nome, int tenho, {bool dono = true}) => {'id': id, 'nome': nome, 'nivel': 1, 'nivel_max': 5, 'tenho': tenho, 'dono': dono, 'custo': 4};

class _Api extends Api {
  _Api({this.aberta}) : super(tokenAtual: () => null);
  final Map<String, dynamic>? aberta;
  final chamadas = <String>[];
  bool falha = false;

  @override
  Future<Map<String, dynamic>> get(String caminho) async => {
        'dar': [_s('engolfo_alta', 'Engolfo de Alta', 2), _s('martelo', 'Martelo', 8)],
        'querer': [_s('martelo', 'Martelo', 8), _s('enforcado', 'Enforcado', 2), _s('nuvem_negra', 'Nuvem Negra', 0, dono: false)],
        'aberta': aberta,
        'horas': 24,
      };

  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    chamadas.add('$caminho ${corpo ?? ''}'.trim());
    if (falha) throw ApiErro('Você já tem uma proposta aberta.');
    return {'trocas': [], 'horas': 24};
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

  Future<List<Map<String, dynamic>?>> abre(WidgetTester t, _Api api, {Size tela = const Size(390, 844)}) async {
    t.view.physicalSize = tela;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final voltou = <Map<String, dynamic>?>[];
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () async => voltou.add(await abrirTroca(c, api, 'c1')), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    return voltou;
  }

  Future<void> toca(WidgetTester t, String k) async {
    await t.tap(find.byKey(Key(k)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  testWidgets('Trocar setup: escolhe o que dá e o que quer, e propõe', (t) async {
    final api = _Api();
    final voltou = await abre(t, api);
    expect(find.text('Martelo'), findsOneWidget);                                   // já vem com o que mais repete
    expect(find.text('x8'), findsOneWidget);
    await toca(t, 'troca_propor');
    expect(api.chamadas, isEmpty);                                                  // falta escolher o que quer
    await toca(t, 'troca_mudar_quer');
    expect(find.byKey(const Key('troca_opcao_martelo')), findsNothing);             // o que você dá não aparece no que você quer
    expect(find.text('novo'), findsOneWidget);
    await toca(t, 'troca_opcao_enforcado');
    expect(find.text('Enforcado'), findsOneWidget);
    await toca(t, 'troca_mudar_da');
    await toca(t, 'troca_opcao_engolfo_alta');
    await toca(t, 'troca_propor');
    expect(api.chamadas, ['/clas/c1/trocas {da: engolfo_alta, quer: enforcado}']);
    expect(find.byKey(const Key('troca_popup')), findsNothing);
    expect(voltou.single, isNotNull);
    expect(t.takeException(), isNull);
  });

  testWidgets('Trocar setup: o erro do servidor aparece no pop-up, que continua aberto', (t) async {
    final api = _Api()..falha = true;
    await abre(t, api);
    await toca(t, 'troca_mudar_quer');
    await toca(t, 'troca_opcao_enforcado');
    await toca(t, 'troca_propor');
    expect(find.text('Você já tem uma proposta aberta.'), findsOneWidget);
    expect(find.byKey(const Key('troca_popup')), findsOneWidget);
  });

  testWidgets('Trocar setup: com proposta aberta, só dá para cancelar', (t) async {
    final api = _Api(aberta: {'id': 't1', 'da': 'martelo', 'quer': 'enforcado'});
    await abre(t, api);
    expect(find.byKey(const Key('troca_propor')), findsNothing);
    await toca(t, 'troca_cancelar');
    expect(api.chamadas, ['/clas/c1/trocas/cancelar']);
    expect(find.byKey(const Key('troca_popup')), findsNothing);
  });

  for (final z in const [Size(320, 568), Size(844, 390), Size(1024, 768)]) {
    testWidgets('Trocar setup cabe em ${z.width.toInt()} x ${z.height.toInt()}', (t) async {
      await abre(t, _Api(), tela: z);
      final r = t.getRect(find.byKey(const Key('troca_popup')));
      expect(r.left >= 0 && r.right <= z.width && r.top >= 0 && r.bottom <= z.height, isTrue);
      await toca(t, 'troca_mudar_quer');
      expect(t.takeException(), isNull);
    });
  }
}
