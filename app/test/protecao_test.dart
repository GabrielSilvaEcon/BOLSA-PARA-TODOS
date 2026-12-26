// Conta de 16 e 17 anos: Área do Responsável, limite de tempo, avisos e conversas desligadas. Fotos: PROT_FOTO=/pasta.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/busca_cena.dart';
import 'package:tickerhunters/idioma/idioma.dart';
import 'package:tickerhunters/navegacao.dart' show modoJogo;
import 'package:tickerhunters/protecao.dart';
import 'package:tickerhunters/responsavel_tela.dart';

import 'cla_test.dart' show ApiFalsa, montar;

final _pasta = Platform.environment['PROT_FOTO'];
final _chave = GlobalKey();

Map<String, dynamic> _estado({bool supervisao = false, bool cla = false, int limite = 0, int hoje = 20, bool acabou = false}) =>
    {'protegido': true, 'supervisao': supervisao, 'lib': {'amigos': false, 'conversas': false, 'cla': cla}, 'limite_min': limite, 'hoje_min': hoje, 'acabou': acabou};

Map<String, dynamic> _painel({bool cla = false, int limite = 0}) => {
      ..._estado(supervisao: true, cla: cla, limite: limite),
      'limites': [0, 30, 60, 90, 120, 180],
      'contatos': [{'h': 'a', 'nome': 'Marina', 'adulto': true, 'ultima': '2026-12-20'}, {'h': 'b', 'nome': 'Teo', 'adulto': false, 'ultima': ''}],
      'uso': [for (final (i, m) in const [35, 0, 62, 90, 15, 48, 20].indexed) {'dia': '2026-12-${20 + i}', 'min': m}],
    };

Future<void> _foto(WidgetTester t, String nome) async {
  if (_pasta == null) return;
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump(const Duration(milliseconds: 50));
  await t.runAsync(() async {
    final i = await (_chave.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    File('$_pasta/$nome.png').writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

Future<void> _abre(WidgetTester t, Widget w) async {
  await montar(t, w, foto: _chave);
  await _passa(t);
}

Future<void> _passa(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    if (_pasta == null) return;
    TestWidgetsFlutterBinding.ensureInitialized();
    final m = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final f in ['Rubik', 'Barlow']) {
      final l = FontLoader(f);
      for (final a in m.listAssets().where((a) => a.toLowerCase().contains(f.toLowerCase()))) {
        l.addFont(rootBundle.load(a));
      }
      await l.load();
    }
    final ic = File('/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())))).load();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Protecao.estado.value = const {};
  });
  tearDown(() => Protecao.estado.value = const {});

  testWidgets('sem PIN: o jogador vê o que está desligado e o responsável cria o PIN (repetido certo)', (t) async {
    final api = ApiFalsa({'GET /responsavel': (_) => _estado(), 'POST /responsavel/criar': (_) => _painel()});
    await _abre(t, ResponsavelTela(api: api));
    expect(find.text('CONTA PROTEGIDA'), findsOneWidget);
    expect(find.text('Desligado'), findsNWidgets(3));
    expect(find.byKey(const Key('resp_cla')), findsNothing);
    await _foto(t, '1_sem_pin');
    await t.tap(find.byKey(const Key('resp_entrar')));
    await _passa(t);
    await t.enterText(find.descendant(of: find.byKey(const Key('pin_1')), matching: find.byType(TextField)), '4821');
    await t.enterText(find.descendant(of: find.byKey(const Key('pin_2')), matching: find.byType(TextField)), '4822');
    await t.tap(find.byKey(const Key('pin_ok')));
    await _passa(t);
    expect(find.text('Os dois PINs estão diferentes.'), findsOneWidget);
    expect(api.quantas('POST'), 0);
    await _foto(t, '2_criar_pin');
    await t.enterText(find.descendant(of: find.byKey(const Key('pin_2')), matching: find.byType(TextField)), '4821');
    await t.tap(find.byKey(const Key('pin_ok')));
    await _passa(t);
    expect(api.corpos.last, {'pin': '4821'});
    expect(find.byKey(const Key('resp_cla')), findsOneWidget);
    expect(Protecao.supervisao, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('com o PIN: liga uma conversa, escolhe o limite e vê uso e amigos, sem o texto das mensagens', (t) async {
    var lib = false, limite = 0;
    final api = ApiFalsa({
      'GET /responsavel': (_) => _estado(supervisao: true),
      'POST /responsavel/entrar': (_) => _painel(),
      'POST /responsavel/salvar': (b) => _painel(cla: lib = (b!['lib'] as Map)['cla'] == true, limite: limite = b['limite_min'] as int),
    });
    await _abre(t, ResponsavelTela(api: api));
    expect(find.text('SUPERVISÃO ATIVA'), findsOneWidget);
    await t.tap(find.byKey(const Key('resp_entrar')));
    await _passa(t);
    await t.enterText(find.byType(TextField), '4821');
    await t.tap(find.byKey(const Key('pin_ok')));
    await _passa(t);
    await t.tap(find.byKey(const Key('resp_cla')));
    await _passa(t);
    expect(lib, isTrue);
    expect(Protecao.pode('cla'), isTrue);
    await _foto(t, '3_painel');
    await t.ensureVisible(find.byKey(const Key('resp_lim_60')));
    await t.tap(find.byKey(const Key('resp_lim_60')));
    await _passa(t);
    expect([limite, lib], [60, true]);
    expect(find.text('Hoje: 20 min de 1 h.'), findsOneWidget);
    expect(find.text('Última conversa: 20/12/2026'), findsOneWidget);
    expect(find.text('Nunca conversaram'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('resp_trocar')));
    await _passa(t);
    await _foto(t, '4_painel_fim');
    expect(t.takeException(), isNull);
  });

  testWidgets('PIN errado: mostra o motivo do servidor e nada abre', (t) async {
    final api = ApiFalsa({'GET /responsavel': (_) => _estado(supervisao: true)});
    await _abre(t, ResponsavelTela(api: api));
    await t.tap(find.byKey(const Key('resp_entrar')));
    await _passa(t);
    await t.enterText(find.byType(TextField), '1111');
    await t.tap(find.byKey(const Key('pin_ok')));
    await _passa(t);
    expect(find.textContaining('rota não prevista'), findsOneWidget);
    expect(find.byKey(const Key('resp_cla')), findsNothing);
  });

  testWidgets('a área cabe em celular pequeno, tablet e nos outros idiomas', (t) async {
    addTearDown(() => idiomaAtual.value = Idioma.ptBR);
    for (final tela in const [Size(320, 568), Size(800, 1280)]) {
      for (final l in const ['pt-BR', 'en', 'es']) {
        idiomaAtual.value = Idioma.doCodigo(l)!;
        await montar(t, ResponsavelTela(api: ApiFalsa({'GET /responsavel': (_) => _estado(supervisao: true)})), tela: tela);
        await _passa(t);
        expect(t.takeException(), isNull, reason: '$tela $l');
      }
    }
  });

  testWidgets('vigia: avisa uma vez que a conta é protegida, soma o uso a cada 5 min e, no limite, fecha o jogo fora da partida', (t) async {
    var acabou = false;
    final api = ApiFalsa({'POST /uso': (_) => _estado(supervisao: true, limite: 30, hoje: acabou ? 30 : 10, acabou: acabou)});
    addTearDown(() => modoJogo.value = 0);
    await _abre(t, VigiaProtecao(api: api, child: const Scaffold(body: Text('JOGO'))));
    expect(find.text('SUPERVISÃO ATIVA'), findsOneWidget);
    await _foto(t, '5_aviso');
    await t.tap(find.text('ENTENDI'));
    await _passa(t);
    expect(find.text('SUPERVISÃO ATIVA'), findsNothing);
    modoJogo.value = 1; // numa partida
    acabou = true;
    await t.pump(const Duration(minutes: 5));
    await _passa(t);
    expect(api.quantas('POST /uso'), 2);
    expect(find.byKey(const Key('tempo_acabou')), findsNothing);
    modoJogo.value = 0;
    await _passa(t);
    expect(find.byKey(const Key('tempo_acabou')), findsOneWidget);
    expect(find.text('SUPERVISÃO ATIVA'), findsNothing); // nada mudou: não avisa de novo
    await _foto(t, '6_acabou');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('vigia: conta de adulto não vê nada e não fica mandando o tempo de uso', (t) async {
    final api = ApiFalsa({'POST /uso': (_) => {'protegido': false}});
    await _abre(t, VigiaProtecao(api: api, child: const Scaffold(body: Text('JOGO'))));
    await t.pump(const Duration(minutes: 11));
    expect(api.quantas('POST /uso'), 1);
    expect(find.text('ENTENDI'), findsNothing);
    expect(Protecao.pode('cla'), isTrue);
  });

  testWidgets('conversa do clã desligada: explica e leva à Área do Responsável', (t) async {
    await _abre(t, Scaffold(backgroundColor: const Color(0xFF193162), body: ConversaDesligada(api: ApiFalsa({'GET /responsavel': (_) => _estado()}))));
    await _foto(t, '7_conversa');
    await t.tap(find.byKey(const Key('conversa_responsavel')));
    await _passa(t);
    expect(find.byType(ResponsavelTela), findsOneWidget);
  });

  testWidgets('confronto: o BOT é identificado, com o nível; gente de verdade não leva a etiqueta', (t) async {
    final relogio = ValueNotifier<double>(1);
    final entrada = AnimationController(vsync: const TestVSync(), duration: const Duration(seconds: 1), value: 1);
    Widget cena(Map adv) => Scaffold(
        body: CenaBusca(liga: 'bronze', titulo: 'ADVERSÁRIO ENCONTRADO', tempo: '', relogio: relogio, entrada: entrada, avatarVoce: null, adv: adv, voce: const {'nome': 'Ana'}, rodape: (_) => const SizedBox()));
    await _abre(t, cena({'nome': 'BOT rafa_trader', 'avatar_img': 'pg:{}', 'bot': true, 'bot_nivel': 'Difícil'}));
    expect(find.text('BOT rafa_trader'), findsOneWidget);
    expect(find.text('ADVERSÁRIO DO JOGO'), findsOneWidget);
    expect(find.text('Nível difícil'), findsOneWidget);
    await _foto(t, '8_bot');
    await _abre(t, cena({'nome': 'Rafa', 'avatar_img': 'pg:{}'}));
    expect(find.byKey(const Key('busca_bot')), findsNothing);
    relogio.dispose();
    entrada.dispose();
  });
}
