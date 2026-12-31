// Cada tela abre com o que já mostrou nesta sessão, enquanto a resposta nova não chega.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/conta.dart';

http.Response _ok(Object o, [int status = 200]) => http.Response(jsonEncode(o), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  var conta = 'ana';
  final api = Api(tokenAtual: () => conta);
  Future<void> com(Future<http.Response> Function(http.Request) servidor, Future<void> Function() corpo) => http.runWithClient(corpo, () => MockClient(servidor));
  setUp(() => conta = 'ana');

  test('lembra a última resposta e entrega sempre uma cópia', () => com((_) async => _ok({'itens': [1]}), () async {
        expect(api.lembrar('/loja'), isNull);
        final r = await api.get('/loja');
        (r['itens'] as List).add(2);
        (api.lembrar('/loja')!['itens'] as List).add(3);
        expect(api.lembrar('/loja'), {'itens': [1]});
      }));

  test('partida, guerra, carteira e administração nunca são lembradas', () => com((_) async => _ok({'a': 1}), () async {
        for (final c in ['/trade/solo/x', '/clas/x/guerra-viva', '/carteira', '/admin/eu', '/trade/saldo', '/eu']) {
          await api.get(c);
          expect(api.lembrar(c), isNull, reason: c);
        }
      }));

  test('uma conta não vê o que era da outra', () => com((_) async => _ok({'de': conta}), () async {
        await api.get('/perfil');
        conta = 'bia';
        expect(api.lembrar('/perfil'), isNull);
        await api.get('/social');
        conta = 'ana';
        expect(api.lembrar('/perfil'), isNull);
        expect(api.lembrar('/social'), isNull);
      }));

  test('recusa do servidor não apaga nem vira lembrança', () {
    var status = 200;
    return com((_) async => _ok({'detail': 'não'}, status), () async {
      await api.get('/passe');
      status = 403;
      await expectLater(api.get('/passe'), throwsA(isA<ApiErro>()));
      await expectLater(api.get('/setups'), throwsA(isA<ApiErro>()));
      expect(api.lembrar('/passe'), isNotNull);
      expect(api.lembrar('/setups'), isNull);
    });
  });

  test('comprar esquece as telas que a compra muda; as outras ficam', () => com((_) async => _ok({'a': 1}), () async {
        for (final c in ['/loja', '/colecao', '/perfil/personagem', '/aprender']) {
          await api.get(c);
        }
        await api.post('/loja/comprar', {});
        for (final c in ['/loja', '/colecao', '/perfil/personagem']) {
          expect(api.lembrar(c), isNull, reason: c);
        }
        expect(api.lembrar('/aprender'), isNotNull);
      }));

  test('resposta pedida antes de uma ação e recebida depois não é lembrada', () {
    final loja = Completer<http.Response>();
    return com((r) async => r.method == 'GET' ? loja.future : _ok({}), () async {
      final antiga = api.get('/loja');
      await api.post('/loja/comprar', {});
      loja.complete(_ok({'velha': true}));
      await antiga;
      expect(api.lembrar('/loja'), isNull);
    });
  });

  test('aquecer busca só o que falta e para na primeira falha', () {
    final pedidos = <String>[];
    return com((r) async {
      pedidos.add(r.url.path);
      return r.url.path == '/passe' ? _ok({'detail': 'x'}, 403) : _ok({});
    }, () async {
      await api.get('/perfil');
      pedidos.clear();
      await api.aquecer(['/perfil', '/social', '/passe', '/trofeus']);
      expect(pedidos, ['/social', '/passe']);
    });
  });

  testWidgets('Configurações pede tudo de uma vez e, na segunda visita, abre já preenchida', (t) async {
    t.view.physicalSize = const Size(1125, 2436);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final pedidos = <String>[];
    var porta = Completer<void>();
    await com((r) async {
      pedidos.add(r.url.path);
      await porta.future;
      return _ok(switch (r.url.path) { '/conta' => {'nome': 'Ana Teste', 'email': 'ana@x.com'}, '/admin/eu' => {'admin': false}, _ => {'itens': []} });
    }, () async {
      Future<void> abrir() async {
        await t.pumpWidget(MaterialApp(home: ContaTela(key: UniqueKey(), api: api)));
        await t.pump();
      }

      await abrir();
      expect(pedidos.toSet(), {'/conta', '/conta/atividades', '/perfil', '/conta/situacao', '/admin/eu'});
      expect(find.textContaining('ana@x.com'), findsNothing);
      porta.complete();
      await t.pump(const Duration(seconds: 1));
      final cheia = find.byType(Text).evaluate().length;

      porta = Completer<void>(); // o servidor demora: a tela não espera por ele
      await abrir();
      expect(find.byType(Text).evaluate().length, cheia);
      porta.complete();
      await t.pump(const Duration(seconds: 1));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 2));
    });
  });
}
