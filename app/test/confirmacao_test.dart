import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_membros.dart' show mostrarCargos;
import 'package:tickerhunters/confirmacao.dart';
import 'package:tickerhunters/partida.dart';
import 'package:tickerhunters/partida_cancelada.dart';
import 'package:tickerhunters/sem_conexao.dart';
import 'package:tickerhunters/ultimas_partidas.dart';

/// Com RES_FOTO=pasta, cada tela vira uma foto.
final _pasta = Platform.environment['RES_FOTO'];

class _Api extends Api {
  _Api(this.responde) : super(tokenAtual: () => null);
  final Map<String, dynamic> Function() responde;
  int pedidos = 0;
  @override
  Future<Map<String, dynamic>> get(String c) async => _r();
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? b]) async => _r();
  Map<String, dynamic> _r() {
    pedidos++;
    return responde();
  }
}

final _k = GlobalKey();

Future<void> _tela(WidgetTester t, Widget w, {Size tam = const Size(390, 845)}) async {
  t.view.physicalSize = tam * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(RepaintBoundary(key: _k, child: MaterialApp(debugShowCheckedModeBanner: false, home: w)));
}

Future<void> _espera(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> _foto(WidgetTester t, String nome) async {
  if (_pasta == null) {
    await _espera(t);
    await t.pump(const Duration(seconds: 2));
    return;
  }
  await t.runAsync(() async {
    debugDisableShadows = false; // com a sombra de verdade
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await t.pump(const Duration(milliseconds: 200));
    }
    final img = await (_k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 3.0);
    File('$_pasta/$nome.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
  });
  debugDisableShadows = true;
}

void main() {
  setUpAll(() async {
    if (_pasta == null) return;
    final canais = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    for (final c in ['', '.global', '.global/events']) {
      canais.setMockMethodCallHandler(MethodChannel('xyz.luan/audioplayers$c'), (_) async => null); // o som não existe no teste
    }
    final m = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final f in ['Rubik', 'Barlow']) {
      final l = FontLoader(f);
      for (final a in m.listAssets().where((a) => a.contains(f))) {
        l.addFont(rootBundle.load(a));
      }
      await l.load();
    }
  });

  Widget fundo(void Function(BuildContext) abrir) => Scaffold(
        backgroundColor: const Color(0xFF1B3550),
        body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => abrir(c), child: const Text('abrir')))),
      );

  testWidgets('perguntar: cada botão devolve a sua resposta; tocar fora é não', (t) async {
    final respostas = <bool>[];
    Future<void> abre([Size tam = const Size(390, 845)]) async {
      await _tela(t, fundo((c) async => respostas.add(await perguntar(c, titulo: 'Sair do clã?', texto: 'Você pode entrar em outro clã quando quiser.', sim: 'SAIR', nao: 'FICAR', sinal: SinalConfirma.porta))), tam: tam);
      await t.tap(find.text('abrir'));
    }

    await abre();
    await _foto(t, 'cf_sair');
    await t.tap(find.text('SAIR'));
    await _espera(t);
    await abre(const Size(320, 568));
    await _foto(t, 'cf_pequena');
    expect(t.takeException(), isNull);
    await t.tap(find.text('FICAR'));
    await _espera(t);
    await abre();
    await _espera(t);
    await t.tapAt(const Offset(10, 10));
    await _espera(t);
    expect(respostas, [true, false, false]);
  });

  testWidgets('os outros sinais, nomes compridos e recado longo cabem na tela', (t) async {
    for (final (s, titulo, texto, sim) in [
      (SinalConfirma.expulsar, 'Expulsar Maximiliano Albuquerque?', 'Maximiliano sai do clã na hora e só volta com um convite ou se você aceitar um novo pedido.', 'EXPULSAR'),
      (SinalConfirma.coroa, 'Passar a liderança?', 'Bia vira líder do clã e você deixa de ser. Só Bia poderá devolver.', 'PASSAR'),
      (SinalConfirma.amizade, 'Desfazer amizade?', 'Bia sai da sua lista de amigos.', 'DESFAZER'),
      (SinalConfirma.bloquear, 'Bloquear Bia?', 'Vocês deixam de ver um ao outro.', 'BLOQUEAR'),
    ]) {
      await _tela(t, fundo((c) => perguntar(c, titulo: titulo, texto: texto, sim: sim, sinal: s)));
      await t.tap(find.text('abrir'));
      await _foto(t, 'cf_${s.name}');
      expect(t.takeException(), isNull);
    }
    for (final (n, s, preso, texto) in [('recado', SinalConfirma.recado, false, List.filled(40, 'Guerra nova no sábado, às 10 da manhã.').join(' ')), ('nuvem', SinalConfirma.nuvem, true, 'Confira a sua internet. O que você já fez não se perde.')]) {
      await _tela(t, fundo((c) => mostrarRecado(c, titulo: preso ? 'Não consegui salvar' : 'Aviso · 12:30', texto: texto, sinal: s, preso: preso, botao: preso ? 'TENTAR DE NOVO' : 'FECHAR')));
      await t.tap(find.text('abrir'));
      await _foto(t, 'cf_$n');
      expect(t.takeException(), isNull);
      await t.tapAt(const Offset(10, 10));
      await _espera(t);
      expect(find.byType(JanelaConfirma), preso ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('cargos do clã: os quatro, com o que cada um faz', (t) async {
    await _tela(t, fundo(mostrarCargos));
    await t.tap(find.text('abrir'));
    await _foto(t, 'cf_cargos');
    expect([for (final c in ['LÍDER', 'GESTOR', 'OLHEIRO', 'Membro']) find.text(c).evaluate().length], everyElement(1));
    expect(t.takeException(), isNull);
    await t.tap(find.text('ENTENDI'));
    await _espera(t);
    expect(find.byType(JanelaConfirma), findsNothing);
  });

  testWidgets('últimas partidas: soma, fichas da mais nova para a mais antiga e JOGAR', (t) async {
    var jogou = 0;
    Future<void> abre(List<int> u, int trofeus, {bool pode = true, Size tam = const Size(390, 845)}) async {
      await _tela(t, fundo((c) => abrirUltimasPartidas(c, ultimos: u, trofeus: trofeus, liga: 'Liga Sardinha', aoJogar: pode ? () => jogou++ : null)), tam: tam);
      await t.tap(find.text('abrir'));
    }

    await abre(const [30, 28, -25, 31, 29, -27, 33, 30, -26, 50], 320);
    await _foto(t, 'up_dez');
    expect([for (final x in ['320', '7', '3', '+153', 'Vitórias', 'Derrotas']) find.text(x).evaluate().length], everyElement(1));
    expect(t.getTopLeft(find.text('+50')).dx, lessThan(t.getTopLeft(find.text('-26')).dx));
    expect(t.getTopLeft(find.text('+28')).dy, greaterThan(t.getTopLeft(find.text('+50')).dy));
    await t.tap(find.byKey(const Key('up_jogar')));
    await _espera(t);
    expect((jogou, find.byType(UltimasPartidas).evaluate().length), (1, 0));
    for (final (n, u, tr) in [('um', const [30], 30), ('tres', const [30, -20, 0], 1510), ('perde', const [-20, -21, -22, -20, -25, -24], 4210), ('zero', const <int>[], 0)]) {
      for (final tam in const [Size(320, 568), Size(390, 845)]) {
        await abre(u, tr, pode: false, tam: tam);
        await _foto(t, 'up_$n');
        expect(t.takeException(), isNull, reason: n);
      }
    }
    await t.tap(find.byKey(const Key('up_jogar')));
    await _espera(t);
    expect(jogou, 1, reason: 'sem ação, o botão não faz nada');
    await t.tap(find.byKey(const Key('up_fechar')));
    await _espera(t);
    expect(find.byType(UltimasPartidas), findsNothing);
  });

  testWidgets('partida que não começa: cancelada, recusada pelo servidor e sem conexão', (t) async {
    final cancelada = _Api(() => {'id': 's1', 'estado': 'cancelada'});
    await _tela(t, PartidaTela(api: cancelada, salaId: 's1'));
    await _foto(t, 'pc_cancelada');
    expect(find.text('PROCURAR OUTRA PARTIDA'), findsOneWidget);
    expect(find.text('A partida não chegou a começar'), findsOneWidget);
    final antes = cancelada.pedidos;
    await t.pump(const Duration(seconds: 5));
    expect(cancelada.pedidos, antes, reason: 'cancelada: para de consultar');

    final recusa = _Api(() => throw ApiErro('Você já tem uma partida aberta. Termine ela primeiro.'));
    await _tela(t, PartidaTela(api: recusa));
    await _foto(t, 'pc_recusada');
    expect(find.textContaining('Você já tem uma partida aberta'), findsOneWidget);
    await t.tap(find.text('TENTAR DE NOVO'));
    await t.pump(const Duration(milliseconds: 300));
    expect(recusa.pedidos, 2);

    await _tela(t, PartidaTela(api: _Api(() => throw ApiErro('Sem internet', queda: true)), salaId: 's1'));
    await _foto(t, 'pc_caiu');
    expect(find.byType(SemConexao), findsOneWidget);
    expect(find.text('Voltar ao início'), findsOneWidget);
    expect(find.byType(PartidaCancelada), findsNothing);
    await _tela(t, PartidaCancelada(rotulo: 'PROCURAR OUTRA PARTIDA', aoSeguir: () {}, aoVoltar: () {}), tam: const Size(360, 640));
    await _foto(t, 'pc_baixa');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
