import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/avaliacao.dart';
import 'package:tickerhunters/painel_retorno.dart';

import 'cla_test.dart' show ApiFalsa, montar;

final _pasta = Platform.environment['RET_FOTO'];
final _chave = GlobalKey();

Map<String, dynamic> _painel({bool vazio = false}) => {
      'desde': '2027-01-02', 'contas': vazio ? 0 : 148,
      'ativos': vazio ? {'hoje': 0, 'semana': 0, 'mes': 0} : {'hoje': 31, 'semana': 84, 'mes': 131},
      'voltas': [
        {'dias': 1, 'de': vazio ? 0 : 96, 'voltaram': vazio ? 0 : 38, 'pct': vazio ? null : 40},
        {'dias': 7, 'de': vazio ? 0 : 22, 'voltaram': vazio ? 0 : 4, 'pct': vazio ? null : 18},
        {'dias': 30, 'de': 0, 'voltaram': 0, 'pct': null},
      ],
      'caminho': [
        for (final (i, nome, n) in [('conta', 'Criaram a conta', 120), ('comeco', 'Terminaram o começo', 81), ('partida1', 'Jogaram 1 partida', 70), ('partida3', 'Jogaram 3 partidas', 42), ('licao', 'Fizeram uma lição', 25), ('voltou', 'Voltaram em outro dia', 51)])
          {'id': i, 'nome': nome, 'n': vazio ? 0 : n, 'pct': vazio ? null : (100 * n / 120).round()},
      ],
      'paradas': [
        for (final (i, nome, n) in [('partida1', 'Na primeira partida', 9), ('cofre', 'No cofre de boas-vindas', 0), ('avatar', 'Criando o avatar', 21), ('mesa', 'Montando a mesa', 6), ('partida2', 'Na segunda partida', 3)]) {'id': i, 'nome': nome, 'n': vazio ? 0 : n},
      ],
      'por_dia': [
        for (var i = vazio ? 13 : 0; i < 14; i++) {'dia': '2027-01-${(i + 3).toString().padLeft(2, '0')}', 'jogadores': vazio ? 0 : 6 + (i * 7) % 26, 'novos': 1},
      ],
    };

Future<void> _passa(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _foto(WidgetTester t, String nome) async {
  if (_pasta == null) return;
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await _passa(t);
  await t.runAsync(() async {
    final i = await (_chave.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    File('$_pasta/$nome.png').writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (_pasta == null) return;
    final l = FontLoader('Rubik');
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Rubik-$p.ttf').readAsBytesSync())));
    }
    await l.load();
  });

  String texto(WidgetTester t, String chave) => (find.descendant(of: find.byKey(Key(chave)), matching: find.byType(RichText), matchRoot: true).evaluate().first.widget as RichText).text.toPlainText();

  testWidgets('o painel mostra quem voltou, até onde chegaram e os dias', (t) async {
    await montar(t, PainelRetornoTela(api: ApiFalsa({'GET /admin/retorno': (_) => _painel()})), foto: _chave);
    await _passa(t);
    await _foto(t, 'retorno1');
    expect(texto(t, 'volta_1'), '40% (38 de 96)');
    expect(texto(t, 'volta_30'), 'Ainda não dá para saber'); // nunca um 0% inventado
    await t.dragUntilVisible(find.byKey(const Key('parada_avatar')), find.byType(ListView), const Offset(0, -300));
    await _foto(t, 'retorno2');
    expect(texto(t, 'parada_avatar'), '21');
    expect(find.byKey(const Key('parada_cofre')), findsNothing);
    await t.dragUntilVisible(find.text('16/01'), find.byType(ListView), const Offset(0, -300));
    await _foto(t, 'retorno3');
    expect(t.takeException(), isNull);
  });

  testWidgets('sem ninguém ainda, a tela não quebra', (t) async {
    await montar(t, PainelRetornoTela(api: ApiFalsa({'GET /admin/retorno': (_) => _painel(vazio: true)})), foto: _chave);
    await _passa(t);
    await t.dragUntilVisible(find.text('Nenhuma conta nova em 30 dias.'), find.byType(ListView), const Offset(0, -300));
    await _foto(t, 'retorno_vazio');
    expect(t.takeException(), isNull);
  });

  group('pedido de nota', () {
    late int pedidos;
    late DateTime hoje;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      pedidos = 0;
      hoje = DateTime(2027, 1, 1);
      Avaliacao.ligado = true;
      Avaliacao.agora = () => hoje;
      Avaliacao.pedir = () async {
        pedidos++;
        return true;
      };
    });
    tearDown(() {
      Avaliacao.ligado = false;
      Avaliacao.agora = DateTime.now;
    });

    test('só na 3ª vitória e depois a cada 90 dias', () async {
      await Avaliacao.venceu();
      await Avaliacao.venceu();
      expect(pedidos, 0);
      await Avaliacao.venceu();
      await Avaliacao.venceu();
      expect(pedidos, 1);
      hoje = hoje.add(const Duration(days: 89));
      await Avaliacao.venceu();
      expect(pedidos, 1);
      hoje = hoje.add(const Duration(days: 1));
      await Avaliacao.venceu();
      expect(pedidos, 2);
    });

    test('fora da loja não pede, e loja fora do ar não derruba nada', () async {
      Avaliacao.ligado = false;
      for (var i = 0; i < 5; i++) {
        await Avaliacao.venceu();
      }
      expect(pedidos, 0);
      Avaliacao.ligado = true;
      Avaliacao.pedir = () async => throw PlatformException(code: 'x');
      for (var i = 0; i < 5; i++) {
        await Avaliacao.venceu();
      }
    });
  });
}
