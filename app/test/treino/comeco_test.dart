import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart' show MaozinhaLinha;
import 'package:tickerhunters/personagem/editor_personagem.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/som.dart';
import 'package:tickerhunters/treino/alvos.dart';
import 'package:tickerhunters/treino/comeco.dart';
import 'package:tickerhunters/treino/partida_treino.dart';
import 'package:tickerhunters/treino/treino_tela.dart';

/// Servidor de mentira com as respostas de verdade gravadas em fixtures/comeco.json.
class _Servidor extends Api {
  _Servidor([this.etapa = 'partida1']) : super(tokenAtual: null);
  static const ordem = ['partida1', 'cofre', 'avatar', 'mesa', 'partida2', 'fim'];
  final d = (jsonDecode(File('test/fixtures/comeco.json').readAsStringSync()) as Map).cast<String, dynamic>();
  String etapa;
  String mesa = 'setups';
  Map? personagem;
  int cairRede = 0;
  Map<String, dynamic> idade = const {'idade': 'ok'};
  Map<String, dynamic>? nascimento;
  final feitos = <String>[];

  Map<String, dynamic> _c(String k) => (jsonDecode(jsonEncode(d[k])) as Map).cast<String, dynamic>();

  @override
  Future<Map<String, dynamic>> get(String caminho) async => switch (caminho) {
        '/comeco' => {..._c('comeco'), 'etapa': etapa, ...idade},
        '/perfil/personagem' => {..._c('personagem'), 'personagem': personagem},
        '/setups' => _c(mesa),
        _ => const {},
      };

  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    switch (caminho) {
      case '/idade':
        nascimento = corpo;
        return idade = (corpo!['ano'] as int) < 2000 ? {'idade': 'ok'} : {'idade': 'menor', 'volta': '2030-06-01'};
      case '/comeco':
        if (cairRede > 0) {
          cairRede--;
          throw const SocketException('sem rede');
        }
        expect(corpo!['feito'], etapa);
        feitos.add(etapa);
        etapa = ordem[ordem.indexOf(etapa) + 1];
        return get('/comeco');
      case '/perfil/personagem':
        personagem = corpo!['personagem'] as Map;
        return {'ok': true};
      case '/setups/equipar' || '/setups/montar':
        mesa = caminho.split('/').last;
        return _c(mesa);
    }
    return const {};
  }
}

final _dir = Platform.environment['RES_FOTO'];
final _raiz = GlobalKey();

Future<void> _foto(WidgetTester t, String nome) async {
  if (_dir == null) return;
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e, onError: (_, __) {});
    }
  });
  await t.pump(const Duration(milliseconds: 50));
  await t.runAsync(() async {
    final img = await (_raiz.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    File('$_dir/$nome.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

/// O relógio do treino é o do aparelho: anda um pouco de verdade e um pouco de tela.
Future<void> _passa(WidgetTester t, [int n = 6, int ms = 25]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _ate(WidgetTester t, String oQue, bool Function() ok) async {
  for (var i = 0; i < 160 && !ok(); i++) {
    await _passa(t, 1);
  }
  expect(ok(), isTrue, reason: 'não chegou em: $oQue (na tela: "${_titulo(t)}")');
  await _passa(t, 2);
}

String _titulo(WidgetTester t) => find.byKey(const Key('mentor_titulo')).evaluate().isEmpty ? '' : t.widget<Text>(find.byKey(const Key('mentor_titulo'))).data!;
Future<void> _fala(WidgetTester t, String titulo) => _ate(t, titulo, () => _titulo(t) == titulo);

/// Toca de verdade na tela, onde o Mentor acendeu: se a camada travasse o lugar certo, o teste não andaria.
Future<void> _toca(WidgetTester t, String alvo, [Alignment onde = Alignment.center]) async {
  await t.tapAt(onde.withinRect(Alvos.retangulo(alvo)!));
  await _passa(t, 2);
}

Future<void> _entendi(WidgetTester t) async {
  await t.tap(find.byKey(const Key('mentor_botao')));
  await _passa(t, 2);
}

Future<void> _monta(WidgetTester t, _Servidor s, {Size tela = const Size(390, 845)}) async {
  t.view.physicalSize = tela * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
    key: _raiz,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'),
      home: PortaoComeco(api: s, segPorVela: .1, child: const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: Alvo(id: 'home_trade', child: SizedBox(width: 90, height: 90, child: Text('JOGO')))))),
    ),
  ));
  await _passa(t);
}

Future<void> _fecha(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 30));
}

void main() {
  setUpAll(() async {
    final m = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    // letras de verdade: as do teste são bem mais largas e acusariam sobra de texto que não existe
    for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.endsWith('.ttf'))) {
      await (FontLoader(f.path.split('/').last.split('-').first.replaceFirst('LilitaOne', 'Lilita'))..addFont(rootBundle.load(f.path))).load();
    }
    for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
      final r = File('/opt/flutter/bin/cache/artifacts/material_fonts/Roboto-$f.ttf'); // a letra do Android
      if (r.existsSync()) await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(r.readAsBytesSync().buffer)))).load();
    }
    final icones = File('/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icones.existsSync()) await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(icones.readAsBytesSync().buffer)))).load();
    await PecasPersonagem.carregar(); // fora do relógio falso dos testes
    // sem tocador de som no teste (cada tocador abre um canal com nome próprio)
    final vazio = const StandardMethodCodec().encodeSuccessEnvelope(null);
    m.allMessagesHandler = (canal, resposta, msg) => canal.startsWith('xyz.luan/') ? Future.value(vazio) : resposta?.call(msg);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Som.ligado.value = false;
  });

  Future<void> nasceu(WidgetTester t, String d, String m, String a) async {
    for (final (k, v) in [('dia', d), ('mes', m), ('ano', a)]) {
      await t.enterText(find.descendant(of: find.byKey(Key('idade_$k')), matching: find.byType(TextField)), v);
      await t.pump();
    }
    await t.tap(find.byKey(const Key('idade_ok')));
    await _passa(t, 3);
  }

  testWidgets('idade: pergunta antes do jogo, confere a data, confirma e segue para a primeira partida', (t) async {
    final s = _Servidor()..idade = const {'idade': 'falta'};
    await _monta(t, s);
    expect(find.byType(PartidaTreinoTela), findsNothing);
    await _foto(t, 'idade_1');
    await nasceu(t, '31', '02', '1990');
    expect(find.text('Confira a data de nascimento.'), findsOneWidget);
    expect(s.nascimento, isNull);
    await nasceu(t, '05', '03', '1990');
    expect(find.textContaining('anos? Depois não dá para mudar.'), findsOneWidget);
    await _foto(t, 'idade_2');
    await t.tap(find.text('CORRIGIR'));
    await _passa(t, 3);
    expect(s.nascimento, isNull);
    await t.tap(find.byKey(const Key('idade_ok')));
    await _passa(t, 3);
    await t.tap(find.text('SIM'));
    await _passa(t, 4);
    expect(s.nascimento, {'dia': 5, 'mes': 3, 'ano': 1990});
    expect(find.byType(PartidaTreinoTela), findsOneWidget);
    await _fecha(t);
  });

  testWidgets('idade: menor de 16 não entra no jogo, nem quem já jogava', (t) async {
    final s = _Servidor('fim')..idade = const {'idade': 'falta'};
    await _monta(t, s);
    await nasceu(t, '10', '05', '2012');
    await t.tap(find.text('SIM'));
    await _passa(t, 4);
    expect(find.text('O TickerHunters é para quem tem 16 anos ou mais.'), findsOneWidget);
    expect(find.text('Sua conta poderá ser usada a partir de 06/2030.'), findsOneWidget);
    expect(find.text('JOGO'), findsNothing);
    expect(find.byKey(const Key('idade_sair')), findsOneWidget);
    await _foto(t, 'idade_3');
    await _fecha(t);
  });

  testWidgets('conta nova: joga, abre o cofre, cria o avatar, arruma a mesa, joga com setup e chega ao BATALHAR', (t) async {
    final s = _Servidor();
    await _monta(t, s);
    // partida 1: só Subir ou Cair
    expect(find.byType(PartidaTreinoTela), findsOneWidget);
    await _ate(t, 'primeira partida', () => find.byKey(const Key('primeira_partida')).evaluate().isNotEmpty);
    expect(find.text('Olhe o gráfico. Para onde você acha que o preço vai?'), findsOneWidget);
    await _passa(t, 20);
    expect(find.byKey(const Key('ferr_suporte')), findsNothing);
    expect(find.byKey(const Key('confirmar_estrategia')), findsNothing);
    expect(find.byKey(const Key('treino_sair')), findsNothing);
    await _foto(t, '01_lado');
    await _toca(t, 'esc_direcao', const Alignment(.5, 0)); // CAIR
    await _fala(t, 'Hora de entrar');
    await _foto(t, '02_entrar');
    await _toca(t, 'esc_vender');
    await _ate(t, 'lucro', () => _titulo(t) == 'Olha lá!' || _titulo(t) == 'Este é o seu lucro');
    await _foto(t, '03_olha');
    await _fala(t, 'Este é o seu lucro');
    await _foto(t, '04_lucro');
    await _entendi(t);
    // stop e alvo, puxando a linha de entrada com o dedo (apostou na queda: o stop em cima e o alvo embaixo)
    Future<void> puxa(String k) async {
      final g = Alvos.retangulo('esc_grafico')!, mao = t.widget<MaozinhaLinha>(find.byKey(Key('mesa_maozinha_$k')));
      await t.dragFrom(g.topLeft + Offset(g.width * .4, mao.de + 12), Offset(0, mao.ate - mao.de));
      await _passa(t, 2);
    }

    await _fala(t, 'Proteja a sua operação');
    await _ate(t, 'mãozinha do stop', () => find.byKey(const Key('mesa_maozinha_stop')).evaluate().isNotEmpty);
    await t.pump(const Duration(milliseconds: 900));
    await _foto(t, '05_stop');
    await _passa(t, 30);
    expect(_titulo(t), 'Proteja a sua operação', reason: 'sem o stop não segue');
    await puxa('stop');
    await _fala(t, 'Agora marque o ALVO');
    await _ate(t, 'mãozinha do alvo', () => find.byKey(const Key('mesa_maozinha_alvo')).evaluate().isNotEmpty);
    await t.pump(const Duration(milliseconds: 900));
    await _foto(t, '05_alvo');
    await puxa('alvo');
    await _fala(t, 'Você decide a hora');
    await _foto(t, '05_zerar');
    await _passa(t, 60);
    expect(find.byKey(const Key('vitoria_continuar')), findsNothing, reason: 'só acaba quando a pessoa zera');
    await _toca(t, 'esc_zerar');
    await _ate(t, 'vitória', () => find.byKey(const Key('vitoria_continuar')).evaluate().isNotEmpty);
    expect(s.feitos, ['partida1']);
    await _foto(t, '06_vitoria');
    await t.tap(find.byKey(const Key('vitoria_continuar')));
    await _passa(t);
    // o cofre, um só, com tudo
    await _foto(t, '07_cofre');
    await t.tap(find.byKey(const Key('bv_abrir')));
    await _passa(t, 3); // guarda no servidor
    for (var k = 0; k < 7; k++) {
      await t.pump(const Duration(milliseconds: 170));
      await _foto(t, '07_porta_$k');
    }
    await _ate(t, 'cofre aberto', () => find.byKey(const Key('bv_continuar')).evaluate().isNotEmpty);
    await _passa(t, 12);
    for (final x in ['T\$ 10.000', '3 SETUPS', 'KIT DE AVATAR']) {
      expect(find.text(x), findsOneWidget);
    }
    await _foto(t, '08_cofre_aberto');
    await t.tap(find.byKey(const Key('bv_continuar')));
    await _passa(t);
    // o avatar, só com o que veio no cofre
    expect(find.byType(EditorPersonagem), findsOneWidget);
    expect(find.byKey(const ValueKey('aba_barba')), findsNothing);
    expect(find.byKey(const Key('editor_cenario')), findsNothing);
    await _foto(t, '09_avatar');
    await t.tap(find.byKey(const Key('editor_salvar')));
    await _passa(t);
    expect((s.d['comeco']['kit']['cabelo'] as List).contains(s.personagem!['cabelo']), isTrue);
    // a mesa
    await _fala(t, 'Esta é a sua mesa');
    await _foto(t, '10_mesa');
    await _toca(t, 'mesa_monitor_0');
    await _fala(t, 'Seu primeiro setup');
    await _foto(t, '11_troca');
    await _toca(t, 'troca_colocar');
    await _fala(t, 'Boa!');
    await _foto(t, '12_boa');
    await _toca(t, 'mesa_montar');
    await _fala(t, 'Mesa pronta!');
    await _foto(t, '13_pronta');
    await _entendi(t);
    await _passa(t);
    // partida 2: estratégia e setup, com o próprio rosto
    expect(t.widget<PartidaTreinoTela>(find.byType(PartidaTreinoTela)).avatar, startsWith('pg:'));
    await _fala(t, 'Agora com estratégia');
    await _foto(t, '14_chao');
    await _entendi(t);
    await _toca(t, 'est_suporte');
    await _foto(t, '15_traca');
    await _toca(t, 'est_grafico', const Alignment(0, .35));
    await _fala(t, 'E agora, para onde vai?');
    await _foto(t, '16_lado');
    await t.tap(find.byKey(const Key('leitura_alta')));
    await _passa(t, 2);
    await t.tap(find.byKey(const Key('confirmar_estrategia')));
    await _fala(t, 'O Martelo apareceu!');
    await _foto(t, '17_setup');
    await t.tap(find.text('ENTRAR'));
    await _fala(t, 'Levou um susto?');
    await _foto(t, '18_susto');
    await _entendi(t);
    await _ate(t, 'vitória 2', () => find.byKey(const Key('vitoria_continuar')).evaluate().isNotEmpty);
    await _foto(t, '19_vitoria');
    await t.tap(find.byKey(const Key('vitoria_continuar')));
    await _fala(t, 'Agora é pra valer!');
    expect(s.feitos, ['partida1', 'cofre', 'avatar', 'mesa', 'partida2']);
    await _toca(t, 'home_trade');
    expect(find.byKey(const Key('mentor_texto')), findsNothing);
    expect(t.takeException(), isNull);
    await _fecha(t);
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('volta de onde parou, e conta que já terminou entra direto', (t) async {
    await _monta(t, _Servidor('cofre'));
    expect(find.byKey(const Key('bv_abrir')), findsOneWidget);
    await _fecha(t);
    await _monta(t, _Servidor('fim'));
    expect(find.text('JOGO'), findsOneWidget);
    expect(find.byKey(const Key('mentor_texto')), findsNothing);
    await _fecha(t);
  });

  testWidgets('sem internet ao guardar o cofre: avisa, tenta de novo e segue', (t) async {
    final s = _Servidor('cofre')..cairRede = 1;
    await _monta(t, s);
    await t.tap(find.byKey(const Key('bv_abrir')));
    await _passa(t);
    expect(find.text('NÃO CONSEGUI SALVAR'), findsOneWidget);
    await t.tap(find.text('TENTAR DE NOVO'));
    await _ate(t, 'cofre aberto', () => find.byKey(const Key('bv_continuar')).evaluate().isNotEmpty);
    expect(s.feitos, ['cofre']);
    await _fecha(t);
  });

  testWidgets('partida 1 e cofre cabem em telas pequenas e no tablet', (t) async {
    for (final z in const [Size(320, 568), Size(800, 1280)]) {
      for (final e in ['partida1', 'cofre', 'mesa', 'partida2']) {
        await _monta(t, _Servidor(e), tela: z);
        expect(t.takeException(), isNull, reason: '$e em $z');
        await _foto(t, 'z_${z.width.round()}_$e');
        await _fecha(t);
      }
    }
  });

  testWidgets('Treino: refazer a partida guiada, com Sair, sem prêmio', (t) async {
    t.view.physicalSize = const Size(780, 1690);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = _Servidor('fim');
    await t.pumpWidget(RepaintBoundary(key: _raiz, child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'), home: TreinoTela(api: s))));
    await _passa(t, 3);
    await _foto(t, '20_treino');
    await t.tap(find.byKey(const Key('etapa_1')));
    await _fala(t, 'Agora com estratégia');
    await t.tap(find.byKey(const Key('treino_sair')));
    await _passa(t);
    expect(find.byType(TreinoTela), findsOneWidget);
    expect(find.byType(PartidaTreinoTela), findsNothing);
    expect(s.feitos, isEmpty);
    await _fecha(t);
  });
}
