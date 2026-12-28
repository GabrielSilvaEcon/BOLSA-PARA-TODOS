// Os botões do jogo: respondem na hora, não repetem a ação e perdoam o dedo que cai ao lado.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tickerhunters/animacoes.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/pecas_ouro.dart';
import 'package:tickerhunters/procurar.dart';
import 'package:tickerhunters/resultado_paineis.dart';
import 'package:tickerhunters/som.dart';
import 'package:tickerhunters/toque.dart';

import 'cla_test.dart' show ApiFalsa;

const _k = Key('x');
const _caixa = SizedBox(key: _k, width: 200, height: 50);

Future<void> _lista(WidgetTester t, Widget w) => t.pumpWidget(MaterialApp(
      builder: (_, c) => ToqueComSom(child: c!),
      home: Scaffold(body: ListView(children: [const SizedBox(height: 100), Center(child: w), const SizedBox(height: 3000)])),
    ));

void main() {
  setUp(() => Som.ligado.value = false);

  final botoes = <String, Widget Function(VoidCallback?)>{
    'Toque': (f) => Toque(onTap: f, child: const ColoredBox(color: Colors.red, child: _caixa)),
    'Pressionavel': (f) => Pressionavel(aoTocar: f, child: _caixa),
    'BotaoResultado': (f) => BotaoResultado(u: .4, aoTocar: f, child: _caixa),
    'BotaoOuro': (f) => SizedBox(key: _k, child: BotaoOuro('OI', u: .4, larg: 500, alt: 120, tam: 40, aoTocar: f)),
  };
  for (final e in botoes.entries) {
    testWidgets('${e.key}: dentro de uma lista, afunda em até 2 quadros e o toque rápido também aparece', (t) async {
      var n = 0;
      await _lista(t, e.value(() => n++));
      final afunda = find.descendant(of: find.byType(Afunda), matching: find.byType(Transform)).first;
      double escala() => t.widget<Transform>(afunda).transform.storage[0];
      final g = await t.startGesture(t.getCenter(find.byKey(_k)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      expect(escala(), lessThan(1), reason: 'o dedo encostou e o botão já desce');
      await g.up(); // toque de 16 ms
      await t.pump(const Duration(milliseconds: 54));
      expect(escala(), lessThan(.99), reason: 'desce até o fim mesmo com o dedo já fora');
      await t.pumpAndSettle();
      expect(escala(), 1);
      expect(n, 1);
    });

    testWidgets('${e.key}: ação que espera o servidor não repete, e volta a aceitar toque quando termina', (t) async {
      var n = 0;
      var c = Completer<void>();
      await _lista(t, e.value(() {
        n++;
        return c.future as dynamic;
      }));
      for (var i = 0; i < 5; i++) {
        await t.tap(find.byKey(_k));
        await t.pump(const Duration(milliseconds: 40));
      }
      expect(n, 1);
      await t.pump(const Duration(milliseconds: 500));
      expect(t.widget<AnimatedOpacity>(find.descendant(of: find.byType(Toque), matching: find.byType(AnimatedOpacity)).first).opacity, .55, reason: 'mostra que está ocupado');
      c.complete();
      await t.pumpAndSettle();
      c = Completer<void>()..complete();
      await t.tap(find.byKey(_k));
      await t.pumpAndSettle();
      expect(n, 2);
    });
  }

  testWidgets('ação que nunca termina solta o botão depois do limite', (t) async {
    var n = 0;
    await _lista(t, botoes['Toque']!(() {
      n++;
      return Completer<void>().future as dynamic;
    }));
    await t.tap(find.byKey(_k));
    await t.pump(Toque.limite);
    await t.tap(find.byKey(_k));
    expect(n, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('desligado não afunda; rolar a lista não aciona; o botão de dentro não afunda o cartão', (t) async {
    var n = 0, fora = 0;
    await _lista(t, botoes['Toque']!(null));
    final g = await t.startGesture(t.getCenter(find.byKey(_k)));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.hasRunningAnimations, isFalse);
    await g.up();
    await t.pumpAndSettle();

    await _lista(t, botoes['Toque']!(() => n++));
    await t.drag(find.byKey(_k), const Offset(0, -80));
    await t.pumpAndSettle();
    expect(n, 0);

    await _lista(t, Toque(key: const Key('cartao'), onTap: () => fora++, child: Container(width: 300, height: 120, color: Colors.blue, alignment: Alignment.center, child: Toque(key: const Key('dentro'), onTap: () => n++, child: Container(width: 60, height: 40, color: Colors.red)))));
    double de(String k) => t.widget<Transform>(find.descendant(of: find.byKey(Key(k)), matching: find.byType(Transform)).first).transform.storage[0];
    final d = await t.startGesture(t.getCenter(find.byKey(const Key('dentro'))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 70));
    expect((de('cartao'), de('dentro') < 1), (1.0, true));
    await d.up();
    await t.pumpAndSettle();
    expect((n, fora), (1, 0));
  });

  testWidgets('dedo ao lado de um botão pequeno: vale para ele, mas não rouba o vizinho nem o arrasto', (t) async {
    final foi = <String>[];
    Widget b(String n) => Toque(key: Key(n), behavior: HitTestBehavior.opaque, onTap: () => foi.add(n), child: const SizedBox(width: 60, height: 26));
    await t.pumpWidget(MaterialApp(
      builder: (_, c) => ToqueComSom(child: c!),
      home: Scaffold(
        body: Stack(children: [
          Positioned(left: 50, top: 100, child: b('a')),
          Positioned(left: 114, top: 100, child: b('b')),
          Positioned(left: 50, top: 300, child: b('c')),
          Positioned(left: 0, top: 326, width: 300, height: 200, child: GestureDetector(behavior: HitTestBehavior.opaque, onPanStart: (_) => foi.add('arrasto'))),
        ]),
      ),
    ));
    await t.tapAt(const Offset(80, 90)); // 10 acima do "a"
    await t.tapAt(const Offset(115, 110)); // dentro do "b", a 5 do "a"
    await t.tapAt(const Offset(80, 70)); // longe: nada
    await t.tapAt(const Offset(80, 330)); // no gráfico, a 4 do "c"
    await t.pump();
    expect(foi.take(2), ['a', 'b']);
    expect(foi, isNot(contains('c')));
    await t.dragFrom(const Offset(80, 330), const Offset(0, 60));
    expect(foi.last, 'arrasto');
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('BATALHAR: a tela responde antes do servidor e o segundo toque não abre outra busca', (t) async {
    var pedidos = 0, fila = 0;
    final setups = Completer<Map<String, dynamic>>();
    final api = _Lenta(setups, () => pedidos++, () => fila++);
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const Scaffold();
    })));
    procurarAdversario(ctx, api).ignore();
    procurarAdversario(ctx, api).ignore();
    await t.pump();
    expect(pedidos, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    setups.complete({'equipados': ['a', 'b', 'c'], 'limite': 3});
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(fila, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  group('rede', () {
    testWidgets('consulta que se repete desiste em 8 s e não insiste; a jogada tenta mais uma vez', (t) async {
      var n = 0;
      await http.runWithClient(() async {
        final api = Api();
        Object? erro;
        api.consultar('/x').then((_) {}, onError: (e) {
          erro = e;
        });
        await t.pump(const Duration(seconds: 8));
        await t.pump(const Duration(seconds: 30));
        expect((n, erro is TimeoutException), (1, true));
        n = 0;
        api.jogar('/x', {}).then((_) {}, onError: (_) {});
        await t.pump(const Duration(seconds: 8));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(seconds: 8));
        await t.pump(const Duration(seconds: 30));
        expect(n, 2);
      }, () => MockClient((_) {
        n++;
        return Completer<http.Response>().future;
      }));
    });

    test('um cliente só para todos os pedidos', () async {
      var criados = 0;
      await http.runWithClient(() async {
        final api = Api();
        for (var i = 0; i < 5; i++) {
          await api.get('/x');
        }
      }, () {
        criados++;
        return MockClient((_) async => http.Response('{}', 200));
      });
      expect(criados, 1);
    });
  });
}

class _Lenta extends ApiFalsa {
  _Lenta(this.setups, this.pediu, this.entrou) : super({});
  final Completer<Map<String, dynamic>> setups;
  final void Function() pediu, entrou;
  @override
  Future<Map<String, dynamic>> get(String c) {
    if (c != '/setups') return Future.value({'estado': 'esperando'});
    pediu();
    return setups.future;
  }

  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    if (c == '/trade/fila') entrou();
    return {'estado': 'esperando'};
  }
}
