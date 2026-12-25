import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/compartilhar.dart';
import 'package:tickerhunters/convite.dart';
import 'package:tickerhunters/idioma/idioma.dart';
import 'package:tickerhunters/replay.dart';
import 'package:tickerhunters/replay_video.dart';
import 'package:tickerhunters/resultado_partida.dart';

import 'replay_test.dart' as rt;

const _link = 'https://tickerhunters-api.onrender.com/jogar';

ResultadoPartida _r(String estado, {double pnl = 24.1, String ticker = 'PETR4', Map? trofeus}) => ResultadoPartida.de({
      'resultado': {'pontos': pnl, 'fin': {'pnl': pnl, 'pct_aposta': 12.5}},
      'revelado': {'ticker': ticker, 'nome': 'X'},
      'placar': [{'rotulo': 'Você', 'voce': true, 'pontos': pnl}, {'rotulo': 'aline_bull', 'voce': false, 'pontos': 1.0}],
      'trofeus': {'resultado': estado, ...?trofeus},
    }, const {'candles': [], 'mesa': {'operacoes': []}});

/// Guarda o que chegou, no lugar do gravador do aparelho.
class _Gravador extends GravadorVideo {
  _Gravador({this.falha = false});
  final bool falha;
  int quadros = 0, fechou = 0;
  (int, int)? medida;
  @override
  Future<String> abrir(int largura, int altura, int fps) async {
    if (falha) throw Exception('sem gravador');
    medida = (largura, altura);
    return '/tmp/replay.mp4';
  }

  @override
  Future<void> quadro(Uint8List rgba) async {
    expect(rgba.length, 720 * 1280 * 4);
    quadros++;
  }

  @override
  Future<void> fechar() async => fechou++;
}

void main() {
  tearDown(() => idiomaAtual.value = Idioma.ptBR);

  test('cada resultado tem a sua frase, e o link do jogo vai sempre no fim', () {
    final v = textoDoResultado(_r('vitoria', trofeus: {'t': 1030, 'dv': {'nome': 'Liga Peixe-Espada'}}));
    expect(v, contains('Venci um duelo'));
    expect(v, contains('em dinheiro do jogo, operando PETR4.'));
    expect(v, contains('com 1030 troféus'));
    final d = textoDoResultado(_r('derrota', pnl: -15));
    expect(d, contains('revanche'));
    expect(d, isNot(contains('Lucro')), reason: 'quem perdeu dinheiro não anuncia lucro');
    for (final x in [v, d, textoDoResultado(_r('empate')), textoDoReplay(estado: 'vitoria', ativo: 'PETR4', pct: 3.2), textoDoReplay(estado: '', ativo: '', pct: 0), textoDoRelatorio(1, const {'partidas': 14, 'acerto': 61, 'total': 1240.5}), textoDoRelatorio(0, const {})]) {
      expect(x, endsWith(_link));
      expect(x, isNot(contains('null')));
      expect(x, isNot(contains('aline_bull')), reason: 'o nome do adversário não sai do jogo');
    }
    expect(textoDoReplay(estado: 'vitoria', ativo: 'PETR4', pct: 3.2), contains('+3,20%'));
    expect(textoDoRelatorio(1, const {'partidas': 14, 'acerto': 61, 'total': -20}), isNot(contains('Lucro')));
  });

  test('em outro idioma, o texto e a página do link vão naquele idioma', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final (l, palavra) in const [(Idioma.en, 'duel'), (Idioma.es, 'duelo')]) {
      await trocarIdioma(l);
      final x = textoDoResultado(_r('vitoria', trofeus: {'t': 1030, 'dv': {'nome': 'Liga Peixe-Espada'}}));
      expect(x, contains(palavra));
      expect(x, isNot(contains('Venci')));
      expect(x, isNot(contains('dinheiro')));
      expect(x, endsWith('$_link?idioma=${l.codigo}'));
    }
  });

  for (final falha in [false, true]) {
    testWidgets(falha ? 'aparelho que não grava vídeo: vai a imagem do resultado, com o mesmo texto' : 'vídeo: grava os quadros uma vez, compartilha com o texto e o deixa copiado', (t) async {
      final (g, video, imagem) = (gravadorVideo, compartilharVideo, compartilharPng);
      final falso = _Gravador(falha: falha), videos = <String>[], imagens = <String>[];
      String? copiado;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copiado = (c.arguments as Map)['text'] as String;
        return null;
      });
      gravadorVideo = falso;
      compartilharVideo = (c, x) async => videos.add('$c|$x');
      compartilharPng = (p, x) async => imagens.add(x);
      addTearDown(() {
        gravadorVideo = g;
        compartilharVideo = video;
        compartilharPng = imagem;
      });
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(home: Scaffold(body: VideoReplayTela(d: DadosReplay(rt.tela()), titulo: 'PETR4', estado: 'vitoria'))));
        await t.pump();
        await t.tap(find.byKey(const Key('video_enviar')));
        final relogio = Stopwatch()..start(); // são 348 quadros desenhados de verdade
        while (videos.isEmpty && imagens.isEmpty && relogio.elapsed < const Duration(seconds: 90)) {
          await t.pump(const Duration(milliseconds: 16));
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      });
      final texto = falha ? imagens.single : videos.single.split('|').last;
      expect(texto, contains('PETR4'));
      expect(texto, endsWith(_link));
      expect(copiado, texto);
      if (falha) {
        expect(videos, isEmpty);
      } else {
        expect(videos.single, startsWith('/tmp/replay.mp4|'));
        expect([falso.medida, falso.quadros, falso.fechou], [(720, 1280), VideoReplayTela.quadros, 1]);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 7));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
