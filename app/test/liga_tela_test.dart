import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/liga_tela.dart';
import 'package:tickerhunters/mesa/golpe_arte.dart' show GolpeCapa;
import 'package:tickerhunters/pecas_ouro.dart' show escalaArte;
import 'package:tickerhunters/personagem/personagem.dart' show PecaDaLiga;
import 'package:tickerhunters/revelacao.dart' show Premio;
import 'package:tickerhunters/som.dart';

const _divs = [('bronze', 'Sardinha', 0), ('prata', 'Atum', 400), ('ouro', 'Peixe-Espada', 1000), ('platina', 'Tubarão', 1800), ('diamante', 'Orca', 2800), ('lenda', 'Baleia', 4000)];
int _liga(int m) => _divs.lastIndexWhere((d) => m >= d.$3);

Map<String, dynamic> _caminho(int recorde, Set<int> pegos) => {
      'recorde': recorde,
      'passos': [
        for (var m = 100; m <= 6000; m += m >= 4000 ? 200 : 100)
          {
            'm': m,
            'liga': _liga(m),
            'portal': _divs.any((d) => d.$3 == m),
            'premio': _divs.any((d) => d.$3 == m)
                ? {'tipo': 'avatar', 'raridade': 'raro', 'cenario': const {400: 'liga_atum', 1000: 'liga_espada', 1800: 'liga_tubarao', 2800: 'liga_orca', 4000: 'liga_baleia'}[m], if (m >= 1000) 'cabeca': const {1000: 'liga_espada', 1800: 'liga_tubarao', 2800: 'liga_orca', 4000: 'liga_baleia'}[m], if (m == 4000) 'setup': 'golpe_baleia'}
                : m % 300 == 0
                    ? {'tipo': 'cofre', 'raridade': 'comum'}
                    : m % 300 == 200
                        ? {'tipo': 'fragmentos', 'valor': 3}
                        : {'tipo': 'ts', 'valor': 1500, if (m == 100) 'cabeca': 'liga_sardinha'},
            'pego': pegos.contains(m),
            'pode': m <= recorde && !pegos.contains(m),
          },
      ],
    };

Map<String, dynamic> _t(int trofeus, {Set<int> pegos = const {}, int? recorde, List<int> ultimos = const [30, 32, -20], bool antigo = false}) => {
      'temporada': {'restante_s': 9 * 86400 + 4 * 3600},
      'jogos': {
        'trade': {'t': trofeus, 'divisao': {'id': _divs[_liga(trofeus)].$1, 'nome': _divs[_liga(trofeus)].$2, 'nivel': _liga(trofeus)}, 'ultimos': ultimos},
      },
      if (!antigo) 'caminho': _caminho(recorde ?? trofeus, pegos),
    };

class _Api extends Api {
  _Api(this.resposta) : super(tokenAtual: () => null);
  final Map<String, dynamic>? resposta;
  final pedidos = <Object?>[];
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? b]) async {
    pedidos.add((c, b?['marco']));
    return resposta ?? (throw Exception('Você já pegou este prêmio.'));
  }
}

Future<_Api> _mostra(WidgetTester t, Map<String, dynamic> dados, {Map<String, dynamic>? resposta, VoidCallback? jogar, Size tela = const Size(390, 844)}) async {
  t.view.physicalSize = tela * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final api = _Api(resposta);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(home: LigaTela(api: api, t: dados, rosto: const SizedBox.square(key: Key('rosto'), dimension: 65), aoJogar: jogar)));
  await t.pump(const Duration(milliseconds: 300));
  expect(t.takeException(), isNull);
  return api;
}

void main() {
  setUp(() => Som.ligado.value = false);

  testWidgets('mostra a liga, os troféus, onde o jogador está, o que falta e o prêmio para resgatar', (t) async {
    var jogou = false;
    await _mostra(t, _t(1150, pegos: {for (var m = 100; m <= 1000; m += 100) m}), jogar: () => jogou = true);
    expect(t.widget<Text>(find.byKey(const Key('liga_nome'))).data, 'LIGA PEIXE-ESPADA');
    expect(find.text('9D 4H'), findsOneWidget);
    expect(find.text('1.150'), findsNWidgets(2)); // na barra e no marcador
    expect(find.text('FALTAM 50', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('rosto')), findsOneWidget);
    expect(find.byKey(const Key('liga_resgatar_1100')), findsOneWidget);
    expect(find.byKey(const Key('liga_pego_1000')), findsOneWidget);
    expect(t.getCenter(find.byKey(const Key('liga_marco_1200'))).dy < t.getCenter(find.byKey(const Key('liga_marco_1100'))).dy, isTrue); // sobe
    await t.tap(find.byKey(const Key('liga_jogar')));
    expect(jogou, isTrue);
  });

  testWidgets('cada liga começa na arena dela, muito maior que um prêmio, e o rosto não cobre nada', (t) async {
    Rect r(String k) => t.getRect(find.byKey(Key(k)));
    // antes de entrar: o cadeado, o visual que vem de prêmio e o rosto logo abaixo da placa
    await _mostra(t, _t(320, pegos: {100, 200}));
    expect(find.byKey(const Key('liga_visual_400')), findsOneWidget);
    expect(find.byKey(const Key('liga_mundo_1')), findsOneWidget);
    expect(r('liga_arena_1').width, greaterThan(r('liga_resgatar_300').width * 3));
    expect(r('liga_voce').top, greaterThan(r('liga_marco_400').bottom));
    expect(r('liga_visual_400').overlaps(r('liga_faltam')), isFalse);
    expect(r('liga_visual_400').right, lessThan(390));
    expect(r('liga_voce').bottom, lessThan(r('liga_marco_300').top));
    // acabou de entrar: o prêmio ganha o botão e o rosto fica entre a arena e o primeiro prêmio
    await _mostra(t, _t(420, pegos: {100, 200, 300}));
    expect(find.byKey(const Key('liga_visual_400')), findsOneWidget); // o cenário continua à mostra ao lado do botão
    expect(r('liga_visual_400').overlaps(r('liga_resgatar_400')), isFalse);
    expect(find.byKey(const Key('liga_resgatar_400')), findsOneWidget);
    expect(r('liga_marco_500').bottom, lessThan(r('liga_voce').top));
    // dentro da liga, entre dois prêmios
    await _mostra(t, _t(650));
    expect(r('liga_marco_700').bottom, lessThan(r('liga_voce').top));
    // prêmio seguinte à direita (800): a plaquinha FALTAM fica abaixo do cartão dele (que vai 113 pontos da arte abaixo do marco)
    await _mostra(t, _t(750));
    expect(r('liga_faltam').top - r('liga_marco_800').center.dy, greaterThan(113 * escalaArte(390)));
    expect(r('liga_voce').bottom, lessThan(r('liga_marco_700').top));
    await _mostra(t, _t(650));
    expect(r('liga_voce').bottom, lessThan(r('liga_marco_600').top));
  });

  testWidgets('resgatar T\$: pede ao servidor, mostra o prêmio na Carteira e marca como pego', (t) async {
    final api = await _mostra(t, _t(150), resposta: {'tipo': 'ts', 'valor': 200.0, 'marco': 100, 'caminho': _caminho(150, {100})});
    await t.tap(find.byKey(const Key('liga_resgatar_100')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(api.pedidos, [('/trofeus/resgatar', 100)]);
    await t.pump(const Duration(milliseconds: 3200));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('+200 T\$'), findsWidgets);
    expect(find.text('T\$ PARA EVOLUIR'), findsOneWidget);
    await t.tap(find.text('COLETAR'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('revelacao')), findsNothing);
    expect(find.byKey(const Key('liga_resgatar_100')), findsNothing);
    expect(find.byKey(const Key('liga_pego_100')), findsOneWidget);
  });

  testWidgets('se o servidor recusar, avisa e o botão volta', (t) async {
    await _mostra(t, _t(150));
    await t.tap(find.byKey(const Key('liga_resgatar_100')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Você já pegou este prêmio.'), findsOneWidget);
    expect(find.text('RESGATAR'), findsOneWidget);
  });

  testWidgets('quem caiu ainda pega o prêmio do recorde', (t) async {
    await _mostra(t, _t(180, recorde: 210, pegos: {100}));
    expect(find.byKey(const Key('liga_resgatar_200')), findsOneWidget);
    expect(find.text('FALTAM 120', findRichText: true), findsOneWidget);
  });

  testWidgets('rola da Sardinha à Baleia em telas de vários tamanhos, sem erro', (t) async {
    for (final tela in const [Size(320, 568), Size(390, 844), Size(430, 932), Size(800, 1100)]) {
      for (final n in const [0, 390, 2790, 6000, 9999]) {
        await _mostra(t, _t(n), tela: tela);
        final c = t.widget<SingleChildScrollView>(find.byKey(const Key('liga_caminho'))).controller!;
        for (final f in const [0.0, 0.2, 0.45, 0.7, 1.0]) {
          c.jumpTo(c.position.maxScrollExtent * f);
          await t.pump();
          expect(t.takeException(), isNull);
        }
        expect(find.byKey(const Key('liga_marco_0')), findsOneWidget); // embaixo de tudo, a entrada da Sardinha
      }
    }
  });

  testWidgets('toque na barra mostra as últimas partidas; sem nenhuma, convida a jogar', (t) async {
    await _mostra(t, _t(150));
    await t.tap(find.byKey(const Key('liga_nome')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('+32'), findsOneWidget);
    expect(find.byKey(const Key('up_trofeus')), findsOneWidget);
    expect([for (final x in ['Vitórias', 'Derrota', '+42', '+30', '-20', 'Última']) find.text(x).evaluate().length], everyElement(1));
    await _mostra(t, _t(0, ultimos: const []));
    await t.tap(find.byKey(const Key('liga_nome')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('primeira partida online'), findsOneWidget);
  });

  testWidgets('liga que a pessoa ainda não alcançou aparece desfocada; ao entrar (ou se já entrou e caiu), aparece de verdade', (t) async {
    List<String> artes(String k) => [
          for (final i in t.widgetList<Image>(find.descendant(of: find.byKey(Key(k)), matching: find.byType(Image)))) ((i.image as AssetImage).assetName),
        ];
    await _mostra(t, _t(320, pegos: {100, 200, 300}));
    expect(artes('liga_arena_1'), ['assets/liga/misterio/arena_prata.webp']);
    expect(artes('liga_mundo_1').toSet(), {'assets/liga/misterio/mundo_prata.webp'});
    expect(artes('liga_visual_400'), contains('assets/liga/misterio/cenario_liga_atum.webp'));
    for (final d in [_t(420), _t(320, recorde: 450)]) {
      await _mostra(t, d);
      expect(artes('liga_arena_1'), ['assets/arena/prata.webp']);
      expect(artes('liga_mundo_1').toSet(), {'assets/liga/mundo_prata.webp'});
      expect(artes('liga_visual_400'), contains('assets/perfil/cenario_liga_atum.webp'));
    }
  });

  testWidgets('todo mundo ocupa a largura inteira e a passagem entre dois deles não deixa buraco', (t) async {
    for (final tela in [const Size(320, 568), const Size(390, 844), const Size(800, 1180)]) {
      await _mostra(t, _t(320), tela: tela);
      final cima = t.getRect(find.byKey(const Key('liga_mundo_1'))), baixo = t.getRect(find.byKey(const Key('liga_mundo_0')));
      for (final e in find.descendant(of: find.byKey(const Key('liga_mundo_1')), matching: find.byType(Image)).evaluate()) {
        expect(t.getSize(find.byWidget(e.widget).first).width, tela.width);
      }
      expect(cima.bottom, greaterThan(baixo.top + 400 * escalaArte(tela.width))); // um passa por cima do outro
    }
  });

  testWidgets('servidor antigo (sem o caminho): abre sem quebrar', (t) async {
    await _mostra(t, _t(150, antigo: true));
    expect(t.widget<Text>(find.byKey(const Key('liga_nome'))).data, 'LIGA SARDINHA');
    expect(find.byKey(const Key('liga_arena_0')), findsOneWidget);
    expect(find.text('RESGATAR'), findsNothing);
  });

  testWidgets('cada liga mostra a peça de cabeça e o cenário dela; a Baleia, também o setup especial', (t) async {
    await _mostra(t, _t(3950));
    expect(find.descendant(of: find.byKey(const Key('liga_visual_4000')), matching: find.byType(GolpeCapa)), findsOneWidget);
    expect(find.textContaining('SETUP, COROA'), findsOneWidget);
    String? peca(int m) => t.widgetList<PecaDaLiga>(find.descendant(of: find.byKey(Key('liga_visual_$m')), matching: find.byType(PecaDaLiga))).firstOrNull?.id;
    expect(peca(4000), 'liga_baleia');
    await _mostra(t, _t(2750));
    expect(find.descendant(of: find.byKey(const Key('liga_visual_2800')), matching: find.byType(GolpeCapa)), findsNothing);
    expect(peca(2800), 'liga_orca');
    await _mostra(t, _t(40)); // o boné da Sardinha vem no primeiro ponto do caminho
    expect(t.widgetList<PecaDaLiga>(find.byType(PecaDaLiga)).map((p) => p.id), contains('liga_sardinha'));
    await t.pumpWidget(const SizedBox());
  });

  test('entrar na Liga Baleia revela a peça, o cenário e depois o setup, que é o que dá para usar na hora', () {
    final p = Premio.da({
      'tipo': 'avatar', 'item_id': 'av_cenario_liga_baleia', 'nome': 'Arena da Baleia', 'raridade': 'lendario', 'previa': {'tipo': 'avatar', 'campo': 'cenario'},
      'avatar': {'item_id': 'av_chapeu_liga_baleia', 'nome': 'Coroa da Baleia', 'raridade': 'lendario', 'previa': {'tipo': 'avatar', 'campo': 'chapeu', 'peca': 'liga_baleia'}},
      'golpe': {'item_id': 'golpe_baleia', 'nome': 'Salto da Baleia', 'raridade': 'lendario', 'previa': {'tipo': 'golpe', 'golpe': 'baleia'}},
    });
    expect([for (final x in p) x.itemId], ['av_chapeu_liga_baleia', 'av_cenario_liga_baleia', 'golpe_baleia']);
  });
}
