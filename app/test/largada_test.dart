import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/partida.dart';
import 'package:tickerhunters/som.dart';

/// Servidor de mentira: a partida começa na contagem e, quando o teste manda, o gráfico anda.
class _Servidor extends Api {
  _Servidor() : super(tokenAtual: null);
  String fase = 'analise';
  int seg = 5;
  final pedidos = <String>[];
  Map<String, dynamic> _r() {
    final d = (jsonDecode(File('test/fixtures/mesa_inicio.json').readAsStringSync()) as Map).cast<String, dynamic>();
    return {'id': 'p1', 'fase': fase, 'tela': {...d, 'modo': fase, 'corrida': true, 'seg': fase == 'analise' ? seg : 120}};
  }

  @override
  Future<Map<String, dynamic>> get(String caminho) async => _r();
  @override
  Future<Map<String, dynamic>> consultar(String caminho) async => _r();
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    pedidos.add(caminho);
    return _r();
  }

  @override
  Future<Map<String, dynamic>> jogar(String caminho, [Map<String, dynamic>? corpo]) => post(caminho, corpo);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Som.ligado.value = false;
    final vazio = const StandardMethodCodec().encodeSuccessEnvelope(null);
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.allMessagesHandler = (canal, resposta, msg) => canal.startsWith('xyz.luan/') ? Future.value(vazio) : resposta?.call(msg);
  });

  for (final z in const [Size(320, 568), Size(390, 844), Size(800, 1280)]) {
    testWidgets('a partida abre direto na mesa, com a contagem por cima e os toques travados (${z.width.toInt()})', (t) async {
      t.view.physicalSize = z;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = _Servidor();
      await t.pumpWidget(MaterialApp(home: PartidaTela(api: s)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('COMEÇA EM'), findsWidgets);
      expect(find.byKey(const Key('largada_numero')), findsOneWidget);
      expect(find.byKey(const Key('mesa_relogio')), findsOneWidget, reason: 'a mesa já está na tela');
      for (final p in const [Offset(.25, .93), Offset(.75, .93), Offset(.5, .5)]) {
        await t.tapAt(Offset(z.width * p.dx, z.height * p.dy));
        await t.pump();
      }
      expect(s.pedidos, ['/trade/solo'], reason: 'nenhum toque vira ordem durante a contagem, e nada é confirmado');
      s.fase = 'replay';
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('largada')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }
}
