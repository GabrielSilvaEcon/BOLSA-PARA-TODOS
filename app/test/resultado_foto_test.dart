import 'dart:io';
import 'dart:ui' show ImageByteFormat;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/compartilhar.dart';
import 'package:tickerhunters/mesa_incompleta.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/resultado_partida.dart';

void main() {
  final dir = Platform.environment['RES_FOTO'];
  for (final estado in ['vitoria', 'derrota']) {
    testWidgets('foto do resultado $estado', (t) async {
      if (dir == null) return;
      final r = FontLoader('Roboto')..addFont(rootBundle.load('assets/fonts/Nunito-SemiBold.ttf'));
      await r.load();
      for (final f in ['Baloo2-ExtraBold', 'Baloo2-Bold']) {
        final l = FontLoader('Baloo2')..addFont(rootBundle.load('assets/fonts/$f.ttf'));
        await l.load();
      }
      t.view.physicalSize = const Size(1125, 3300);
      t.view.devicePixelRatio = 3;
      final v = estado == 'vitoria';
      final velas = [for (var i = 0; i < 40; i++) {'o': 30.0 + i * 0.1, 'h': 30.5 + i * 0.1, 'l': 29.8 + i * 0.1, 'c': 30.2 + i * 0.1, 't': 'x'}];
      final fim = {
        'resultado': {'pontos': v ? 50.0 : 30.0, 'fin': {'pnl': v ? 42.8 : -18.5, 'pct_aposta': 12.5, 'bonus_cartas': [{'setup': 'a', 'nome': 'A', 'nivel': 2, 'pct': 2, 'pnl': 5, 'extra': 1.2}]}},
        'revelado': {'ticker': 'PETR4', 'nome': 'Petrobras', 'de': '05/01', 'ate': '06/01', 'tf_nome': '15 min'},
        'placar': [
          {'rotulo': 'Você', 'voce': true, 'pos': 1, 'pontos': v ? 50.0 : 30.0},
          {'rotulo': 'Lucas_B3', 'voce': false, 'pos': 2, 'pontos': v ? 30.0 : 50.0},
        ],
        'xp': {'xp': 40},
        'trofeus': {'delta': v ? 30 : -18, 't': 1150, 'divisao': 'Peixe-Espada', 'resultado': estado, if (v) 'cofre': 'raro', 'passe': {'pts': 10},
          'dv': {'id': 'ouro', 'nome': 'Peixe-Espada', 'cor': '#F2B84B', 'nivel': 2, 'pct': 0.6, 'min': 1000, 'falta': 650, 'prox': {'nome': 'Tubarão', 'min': 1800}}},
        'mentor': {'notas': [{'nome': 'Leitura de tendência', 'valor': 82}, {'nome': 'Momento da entrada', 'valor': 74}, {'nome': 'Gestão de risco', 'valor': 90}]},
      };
      final tela = {'candles': velas, 'revelados': 20, 'mesa': {'operacoes': [{'direcao': 'alta', 'q': 10, 'val': 68.0}, {'direcao': 'baixa', 'q': 10, 'val': 20.0}, {'direcao': 'alta', 'q': 10, 'val': -15.0}]}};
      final k = GlobalKey();
      await t.runAsync(() async {
        await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: ResultadoPartidaTela(r: ResultadoPartida.de(fim, tela), continuar: () {}, fim: fim, tela: tela, jogarNovamente: () {}, voltarAoMenu: () {}))));
        for (var i = 0; i < 12; i++) { await Future.delayed(const Duration(milliseconds: 250)); await t.pump(const Duration(milliseconds: 250)); }
        for (final e in find.byType(Image).evaluate()) { await precacheImage((e.widget as Image).image, e); }
        for (final e in find.byType(Container).evaluate()) {
          final d = (e.widget as Container).decoration;
          if (d is BoxDecoration && d.image != null) await precacheImage(d.image!.image, e);
        }
        await t.pump(const Duration(milliseconds: 300));
        final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 2.0);
        final png = await img.toByteData(format: ImageByteFormat.png);
        File('$dir/res_$estado.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    });
  }

  // RES_FOTO=pasta: a tela Compartilhar nos três resultados
  if (dir != null) {
    setUpAll(() async {
      // sem tocador de som no teste
      final vazio = const StandardMethodCodec().encodeSuccessEnvelope(null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.allMessagesHandler = (canal, resposta, msg) => canal.startsWith('xyz.luan/') ? Future.value(vazio) : resposta?.call(msg);
      await PecasPersonagem.carregar();
      for (final (f, arqs) in [('Barlow', ['Barlow-Medium', 'Barlow-Bold']), ('MaterialIcons', ['MaterialIcons-Regular'])]) {
        final l = FontLoader(f);
        for (final a in arqs) {
          final c = File(f == 'Barlow' ? 'assets/fonts/$a.ttf' : '/opt/flutter/bin/cache/artifacts/material_fonts/$a.otf');
          if (c.existsSync()) l.addFont(c.readAsBytes().then((b) => ByteData.view(b.buffer)));
        }
        await l.load();
      }
    });
    for (final (nome, estado, z) in const [('vitoria', 'vitoria', Size(390, 845)), ('derrota', 'derrota', Size(390, 845)), ('empate', 'empate', Size(390, 845)), ('320', 'vitoria', Size(320, 568)), ('800', 'vitoria', Size(800, 1280))]) {
      testWidgets('foto de compartilhar $nome', (t) async {
        t.view.physicalSize = z * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final v = estado == 'vitoria', k = GlobalKey();
        final fim = {
          'resultado': {'pontos': 87.5, 'fin': {'pnl': v ? 168.64 : -42.1}},
          'placar': [{'rotulo': 'Você', 'voce': true, 'pos': 1, 'pontos': 87.5}, {'rotulo': 'X', 'voce': false, 'pos': 2, 'pontos': v ? 30.0 : (estado == 'empate' ? 87.5 : 95.0)}],
          'trofeus': {'delta': v ? 30 : (estado == 'empate' ? 0 : -18), 't': 1850, 'resultado': estado, 'dv': {'id': 'platina', 'nome': 'Tubarão', 'cor': '#8FB4C8', 'nivel': 0, 'pct': .1, 'min': 1800}},
        };
        final r = ResultadoPartida.de(fim, const {'candles': [], 'mesa': {'operacoes': []}});
        expect(r.estado, estado);
        await t.runAsync(() async {
          await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: CompartilharTela(r: r, avatar: 'pg:{"cabelo":"short04","corCabelo":"6a4e35"}'))));
          for (var i = 0; i < 12; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 60));
            await t.pump(const Duration(milliseconds: 60));
          }
          final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 2.0);
          File('$dir/comp_$nome.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
        });
        await t.pumpWidget(const SizedBox());
      });
    }
    for (final (nome, tem, z, monta) in const [('1', ['ind_mm_cruzamento', 'martelo'], Size(390, 845), false), ('3', <String>[], Size(390, 845), false), ('pronta', ['ind_mm_cruzamento'], Size(390, 845), true), ('320', ['ind_mm_cruzamento'], Size(320, 568), false), ('800', ['ind_mm_cruzamento', 'martelo'], Size(800, 1280), false)]) {
      testWidgets('foto da mesa incompleta $nome', (t) async {
        t.view.physicalSize = z * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final k = GlobalKey();
        await t.runAsync(() async {
          await t.pumpWidget(RepaintBoundary(key: k, child: MaterialApp(debugShowCheckedModeBanner: false, home: MesaIncompletaTela(api: _ApiMesa(), dados: {'equipados': tem, 'limite': 3}))));
          for (var i = 0; i < 16; i++) {
            if (monta && i == 4) await t.tap(find.byKey(const Key('mesa_montar')));
            await Future<void>.delayed(const Duration(milliseconds: 60));
            await t.pump(const Duration(milliseconds: 60));
          }
          final img = await (k.currentContext!.findRenderObject() as dynamic).toImage(pixelRatio: 2.0);
          File('$dir/mesa_$nome.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
        });
        await t.pump(const Duration(seconds: 2));
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}

class _ApiMesa extends Api {
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async => {'limite': 3, 'equipados': ['ind_mm_cruzamento', 'martelo', 'setup_classico']};
}
