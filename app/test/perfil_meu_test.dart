import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/conquistas_batalha.dart';
import 'package:tickerhunters/liga_tela.dart';
import 'package:tickerhunters/perfil.dart';
import 'package:tickerhunters/perfil_meu.dart';
import 'package:tickerhunters/personagem/personagem.dart';

Map<String, dynamic> _perfil() => {
      'nome': 'Gabriel', 'usuario': 'gabriel', 'bio': 'Aprendendo a operar um dia de cada vez.', 'desde': '2026-08-12', 'titulo': 'Investidor em Formação', 'xp': 1640,
      'personagem': {'pele': 'pele3', 'cabelo': 'short16', 'cor_cabelo': 'castanho_esc', 'olhos': 'variant26', 'sobrancelhas': 'variant03', 'boca': 'variant01', 'oculos': 'variant02', 'detalhe': 'mustache'},
      'nivel': {'nivel': 12, 'pct': .86, 'xp_proximo': 1800, 'maximo': false}, 'ofensiva': 7, 'licoes': 9, 'patrimonio': 125400, 'ranking': {'pos': 24},
      'liga': {'id': 'ouro', 'nome': 'Ouro', 'cor': '#F2B84B', 'nivel': 2, 'trofeus': 1150, 'pct': .19, 'falta': 650},
      'estat': {'partidas': 50, 'vitorias': 31, 'derrotas': 19, 'taxa': 62.0}, 'ultimas': [true, true, true, true, false],
      'desempenho': {'lucro': 8420, 'ret_medio': 1.8, 'melhor': {'ret': 12.4, 'ativo': 'BTC'}, 'pior': {'ret': -6.1, 'ativo': 'ETH'}},
      'conquistas': {'ok': 1, 'total': 9, 'medalhas': [{'emblema': '🎓', 'nome': 'Primeira lição'}]},
      'medalhas_batalha': [
        for (final (id, nome, n, f) in const [('vitorias', 'Vencedor', 'ouro', 3), ('partidas', 'Veterano', 'prata', 2), ('sequencia', 'Imparável', 'ouro', 3), ('liga', 'Escalador', 'bronze', 1), ('dias', 'Assíduo', null, 0)])
          {'id': id, 'nome': nome, 'emblema': '🏆', 'nivel': n, 'feitos': f, 'total': 3},
      ],
    };

/// Conta nova (ou servidor antigo, sem os campos novos): nada pode quebrar.
Map<String, dynamic> _novo() => {'nome': 'Jogador', 'usuario': '', 'bio': '', 'desde': '', 'titulo': 'Curioso', 'xp': 0, 'nivel': {'nivel': 1, 'pct': 0, 'xp_proximo': 40}, 'ofensiva': 0, 'licoes': 0, 'patrimonio': null,
      'ranking': {}, 'estat': {'partidas': 0, 'vitorias': 0, 'derrotas': 0, 'taxa': null}, 'desempenho': {'partidas': 0}, 'conquistas': {'ok': 0, 'total': 9, 'medalhas': []}};

class _Api extends Api {
  _Api(this.d) : super(tokenAtual: () => null);
  final Map<String, dynamic> d;
  @override
  Future<Map<String, dynamic>> get(String c) async => switch (c) {
        '/perfil' => d,
        '/trofeus' => {'temporada': {'restante_s': 900000}, 'jogos': {'trade': {'t': 1150, 'divisao': {'id': 'ouro', 'nome': 'Ouro', 'nivel': 2}, 'ultimos': []}}},
        '/batalha/conquistas' => {'missoes': [], 'medalhas': [], 'vitrine': [], 'recordes': {}},
        _ => {},
      };
}

Future<void> _passar(WidgetTester t, [int n = 20]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _montar(WidgetTester t, Map<String, dynamic> d, {double alto = 1700, double largo = 393, Future<void> Function()? sair}) async {
  SharedPreferences.setMockInitialValues({'recorde_lucro_partida': 1240.0, 'recorde_seq_mesa': 6.0, 'recorde_seq_aprender': 14.0, 'recorde_patrimonio': 130000.0});
  t.view.physicalSize = Size(largo * 2, alto * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
      key: const Key('foto'), child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'), home: PerfilTela(key: UniqueKey(), api: _Api(d), aoSair: sair ?? () async {}))));
  await _passar(t);
  expect(t.takeException(), isNull);
}

Future<void> _foto(WidgetTester t, String nome, double razao) async {
  final pasta = Platform.environment['RES_FOTO'];
  if (pasta == null) return;
  debugDisableShadows = false;
  for (final r in find.byType(PerfilTela).evaluate()) {
    void sujo(Element e) {
      e.renderObject?.markNeedsPaint();
      e.visitChildren(sujo);
    }

    sujo(r);
  }
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await _passar(t, 4);
  final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
  await t.runAsync(() async {
    final d = await (await b.toImage(pixelRatio: razao)).toByteData(format: ui.ImageByteFormat.png);
    File('$pasta/$nome.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
  debugDisableShadows = true;
}

void main() {
  setUpAll(() async {
    await PecasPersonagem.carregar();
    for (final (f, a) in const [('Rubik', 'Rubik-Regular'), ('Rubik', 'Rubik-Medium'), ('Rubik', 'Rubik-SemiBold'), ('Rubik', 'Rubik-Bold'), ('Rubik', 'Rubik-Italic'), ('Nunito', 'Nunito-Black')]) {
      await (FontLoader(f)..addFont(rootBundle.load('assets/fonts/$a.ttf'))).load();
    }
    final raiz = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
    final ic = File('$raiz/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())))).load();
  });

  testWidgets('mostra os dados reais do jogador, de cima a baixo', (t) async {
    await _montar(t, _perfil());
    for (final x in const [
      '@gabriel', 'INVESTIDOR EM FORMAÇÃO', '1.640 / 1.800 XP', '12', 'LIGA OURO', '1.150 troféus', '7 dias', '#24', 'T\$ 125.400', '62%', '31 vitórias', '19 derrotas', 'Últimas 5', '+T\$ 8.420', //
      '+1,8%', '+12,4%', '-6,1%', 'BTC', 'T\$ 1.240', '6 seguidas', '14 seguidas', '10 de 24', 'No jogo desde 12/08/2026', 'Sair da conta',
    ]) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    await _foto(t, 'perfil', 924 / 393);
  });

  testWidgets('conta nova e servidor antigo: sem liga nem medalhas, sem erro', (t) async {
    await _montar(t, _novo());
    expect(find.byKey(const Key('perfil_liga')), findsNothing);
    expect(find.text('Jogue sua primeira batalha para ver seus números.'), findsOneWidget);
    expect(find.text('Lições'), findsOneWidget); // sem carteira, as lições no lugar do patrimônio
    await _foto(t, 'perfil_novo', 924 / 393);
    await _montar(t, _perfil()..['nome'] = 'Um Nome Muito Comprido Mesmo Para Caber'..['patrimonio'] = 123456789, largo: 320);
    await _foto(t, 'perfil_320', 2);
  });

  testWidgets('os botões abrem a liga, as conquistas (com as do Aprender), a edição e saem da conta', (t) async {
    var saiu = 0;
    await _montar(t, _perfil(), sair: () async => saiu++);
    Future<void> abre(String k, Type tela) async {
      await t.tap(find.byKey(Key(k)));
      await _passar(t);
      expect(find.byType(tela), findsOneWidget);
      expect(t.takeException(), isNull);
      if (tela == ConquistasBatalhaTela) expect(find.text('🎓 Primeira lição'), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _passar(t);
    }

    await abre('perfil_liga', LigaTela);
    await abre('perfil_conquistas', ConquistasBatalhaTela);
    await abre('perfil_editar', EditarPerfilTela);
    await abre('perfil_op_cadeado', EditarPerfilTela);
    await t.tap(find.byKey(const Key('perfil_op_sair')));
    await _passar(t);
    expect(saiu, 0); // pergunta antes
    await t.tap(find.text('Sim, sair'));
    await _passar(t);
    expect(saiu, 1);
  });
}
