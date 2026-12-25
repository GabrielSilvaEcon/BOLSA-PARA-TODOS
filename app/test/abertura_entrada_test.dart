import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/abertura.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/home.dart';
import 'package:tickerhunters/navegacao.dart';
import 'package:tickerhunters/personagem/editor_personagem.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/som.dart';

/// A abertura fica na frente até a tela inicial estar pronta: tudo buscado uma vez só, sem rodinha nem tela vazia na troca.
const _respostas = <String, Map<String, dynamic>>{
  '/perfil/personagem': {'obrigatorio': false},
  '/eu': {
    'perfil': {'usuario': 'Hunter'},
    'nivel': {'nivel': 10, 'pct': 0.76, 'xp_no_nivel': 760, 'xp_faixa': 1000},
    'moedas': 105,
  },
  '/trade/saldo': {'saldo': 10169},
  '/mensagens/contagem': {'n': 4},
  '/loja': {
    'saldo': 105,
    'bau': {'ativo': true, 'aberto': false},
    'baus': [
      {'indice': 0, 'rotulo': 'Cofre raro', 'raridade': 'raro'},
    ],
  },
  '/batalha/conquistas': {},
  '/home': {
    'competicao': {
      't': 420,
      'premios': 3,
      'divisao': {'id': 'prata', 'nome': 'Atum', 'cor': '#C0C8D8', 'pct': 0.42, 'falta': 580, 'premio': 25, 'prox': {'nome': 'Peixe-Espada'}},
    },
  },
};

Future<void> _passar(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

double _opacidade(WidgetTester t) => t
    .widget<FadeTransition>(find.descendant(of: find.byKey(const ValueKey('camada_abertura')), matching: find.byType(FadeTransition)).first)
    .opacity
    .value;

Future<void> _foto(WidgetTester t, String nome) async {
  final pasta = Platform.environment['RES_FOTO'];
  if (pasta == null) return;
  final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
  await t.runAsync(() async {
    final d = await (await b.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
    File('$pasta/entrada_$nome.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PecasPersonagem.carregar(); // fora do relógio falso dos testes
    final m = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers', 'xyz.luan/audioplayers.global/events']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
    for (final (fam, arqs) in const [('Nunito', ['Nunito-SemiBold', 'Nunito-Black']), ('Baloo2', ['Baloo2-ExtraBold']), ('Lilita', ['LilitaOne-Regular'])]) {
      final l = FontLoader(fam);
      for (final a in arqs) {
        l.addFont(rootBundle.load('assets/fonts/$a.ttf'));
      }
      await l.load();
    }
  });

  Future<void> montar(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({'tour_visto': true, 'musica_ligada': false});
    Musica.ligada.value = false;
    Api.encerrarAdiantadas(limpar: true);
    t.view.physicalSize = const Size(393 * 2, 873 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final api = Api(tokenAtual: () => 'teste');
    await t.pumpWidget(RepaintBoundary(
        key: const Key('foto'),
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'),
            home: AberturaTela(api: api, depois: PortaoPersonagem(api: api, child: Principal(api: api))))));
  }

  /// Teste com o servidor trocado por [servidor]; conta quantas vezes cada endereço foi pedido.
  void comServidor(String nome, Future<http.Response> Function(String caminho) servidor, Future<void> Function(WidgetTester t, Map<String, int> pedidos) corpo) {
    testWidgets(nome, (t) async {
      final pedidos = <String, int>{};
      await http.runWithClient(() async {
        await montar(t);
        await corpo(t, pedidos);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(minutes: 2));
      }, () => MockClient((r) {
            if (r.method == 'GET') pedidos.update(r.url.path, (n) => n + 1, ifAbsent: () => 1);
            return servidor(r.url.path);
          }));
    });
  }

  http.Response ok(String c) => http.Response(jsonEncode(_respostas[c] ?? {}), 200, headers: {'content-type': 'application/json; charset=utf-8'});

  final home = Completer<void>();
  comServidor('espera a última resposta e entrega a tela inicial pronta', (c) async {
    if (c == '/home') await home.future;
    return ok(c);
  }, (t, pedidos) async {
    await _passar(t, 200); // 20 s com a liga ainda por vir
    expect(find.byType(HomeTela), findsNothing);
    expect(_opacidade(t), 1);
    expect(find.text('100%'), findsNothing);
    home.complete();
    var voltas = 0;
    while (_opacidade(t) == 1 && voltas++ < 40) {
      await _passar(t, 1);
    }
    // no primeiro instante em que a abertura começa a sumir, a tela inicial já está completa por baixo
    expect(find.byKey(const Key('home_trofeus')), findsOneWidget);
    expect(find.descendant(of: find.byType(HomeTela), matching: find.text('LIGA ATUM')), findsNothing); // só o brasão
    expect(find.byKey(const Key('home_cofres')), findsOneWidget);
    expect(find.descendant(of: find.byType(HomeTela), matching: find.text('105')), findsOneWidget);
    expect(find.descendant(of: find.byType(HomeTela), matching: find.byType(CircularProgressIndicator)), findsNothing);
    await _foto(t, 'troca');
    await _passar(t, 12);
    expect(find.byKey(const ValueKey('camada_abertura')), findsNothing);
    await _foto(t, 'home');
    for (final c in _respostas.keys) {
      expect(pedidos[c], 1, reason: '$c buscado uma vez só');
    }
  });

  comServidor('servidor fora do ar: não prende o jogador na abertura', (c) async => http.Response('fora', 503), (t, _) async {
    await _passar(t, 230); // as novas tentativas somam 14 s
    expect(find.byKey(const ValueKey('camada_abertura')), findsNothing);
    expect(find.text('TENTAR DE NOVO'), findsOneWidget); // sem uma segunda espera
  });
}
