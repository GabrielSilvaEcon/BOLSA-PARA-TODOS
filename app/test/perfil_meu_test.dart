import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';
import 'package:tickerhunters/conquistas_batalha.dart';
import 'package:tickerhunters/corpo_inteiro.dart';
import 'package:tickerhunters/liga_tela.dart';
import 'package:tickerhunters/perfil_meu.dart';
import 'package:tickerhunters/corpo_inteiro.dart' show posesDanca;
import 'package:tickerhunters/personagem/cenario.dart';
import 'package:tickerhunters/personagem/editor_personagem.dart';
import 'package:tickerhunters/personagem/personagem.dart';

Map<String, dynamic> _perfil() => {
      'nome': 'Gabriel', 'usuario': 'gabriel', 'bio': 'Aprendendo a operar um dia de cada vez.', 'desde': '2026-08-12', 'titulo': 'Investidor em Formação', 'xp': 1640,
      'personagem': {'pele': 'pele3', 'cabelo': 'short16', 'cor_cabelo': 'castanho_esc', 'olhos': 'variant26', 'sobrancelhas': 'variant03', 'boca': 'variant01', 'oculos': 'variant02', 'detalhe': 'mustache'},
      'nivel': {'nivel': 12, 'pct': .86, 'xp_proximo': 1800, 'maximo': false}, 'ofensiva': 7, 'licoes': 9, 'patrimonio': 125400, 'ranking': {'pos': 24},
      'liga': {'id': 'ouro', 'nome': 'Peixe-Espada', 'cor': '#F2B84B', 'nivel': 2, 'trofeus': 1150, 'pct': .19, 'falta': 650},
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

const _comCla = <String, dynamic>{'cla': {'id': 'c1', 'nome': 'Touros da Bolsa', 'sigla': 'TDB', 'brasao': 'fundo_duplo', 'nivel': 4, 'membros': 12, 'meu_cargo': 'oficial', 'publico': 1, 'pontos_guerra': 0}, 'convites': []};

class _Api extends Api {
  _Api(this.d, this.cla, {String? conta}) : super(tokenAtual: () => conta);
  final Map<String, dynamic> d;
  final Map<String, dynamic>? cla; // null: o servidor não respondeu
  @override
  Future<Map<String, dynamic>> get(String c) async => switch (c) {
        '/perfil' => d,
        '/clas/meu' => cla ?? (throw ApiErro('sem rede')),
        '/trofeus' => {'temporada': {'restante_s': 900000}, 'jogos': {'trade': {'t': 1150, 'divisao': {'id': 'ouro', 'nome': 'Peixe-Espada', 'nivel': 2}, 'ultimos': []}}},
        '/batalha/conquistas' => {'missoes': [], 'medalhas': [], 'vitrine': [], 'recordes': {}},
        _ => {},
      };
}

/// O servidor que ainda não respondeu.
class _Lenta extends Api {
  _Lenta(String conta) : super(tokenAtual: () => conta);
  @override
  Future<Map<String, dynamic>> get(String c) => Completer<Map<String, dynamic>>().future;
}

Future<void> _passar(WidgetTester t, [int n = 20]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _montar(WidgetTester t, Map<String, dynamic> d, {double alto = 1720, double largo = 393, Map<String, dynamic>? cla = _comCla}) async {
  SharedPreferences.setMockInitialValues({'recorde_lucro_partida': 1240.0, 'recorde_seq_mesa': 6.0, 'recorde_seq_aprender': 14.0, 'recorde_patrimonio': 130000.0});
  t.view.physicalSize = Size(largo * 2, alto * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
      key: const Key('foto'), child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito'), home: PerfilTela(key: UniqueKey(), api: _Api(d, cla)))));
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
      '@gabriel', '1.640 / 1.800 XP', 'NÍVEL 12', 'PEIXE-ESPADA', '1.150 troféus', '62% vitórias', 'MINHA COLEÇÃO', 'CONQUISTAS', '31 vitórias', '19 derrotas', '+T\$ 8.420', //
      '+1,8%', '+12,4%', '-6,1%', 'TOUROS DA BOLSA', 'Gestor',
    ]) {
      expect(find.text(x), x == 'TOUROS DA BOLSA' ? findsNWidgets(2) : findsOneWidget, reason: x); // o clã: aos pés do personagem e no cartão
    }
    for (final x in ['Sequência', 'Ranking', 'Lições', 'Patrimônio', 'MEUS RECORDES']) {
      expect(find.text(x), findsNothing, reason: x); // os recordes ficam no Relatório do Trader
    }
    await _foto(t, 'perfil', 924 / 393);
  });

  testWidgets('conta nova e servidor antigo: sem liga nem medalhas, sem erro', (t) async {
    await _montar(t, _novo(), cla: {'cla': null, 'convites': []});
    expect(find.text('Abre no nível 5'), findsOneWidget); // antes do nível mínimo a faixa avisa
    expect(find.byKey(const Key('perfil_liga')), findsNothing);
    expect(find.text('Jogue sua primeira batalha para ver seus números.'), findsOneWidget);
    await _foto(t, 'perfil_novo', 924 / 393);
    await _montar(t, _perfil()..['nome'] = 'Um Nome Muito Comprido Mesmo Para Caber'..['patrimonio'] = 123456789, largo: 320);
    await _foto(t, 'perfil_320', 2);
  });

  testWidgets('faixa do clã: sem clã diz onde entrar; sem resposta do servidor fica só o nome da área', (t) async {
    await _montar(t, _perfil(), cla: {'cla': null, 'convites': []});
    expect(find.text('SEM CLÃ'), findsOneWidget);
    await _foto(t, 'perfil_semcla', 2);
    await _montar(t, _perfil(), cla: null);
    expect([find.text('CLÃ').evaluate().length, find.text('SEM CLÃ').evaluate().length], [1, 0]);
    final longo = {'cla': {...(_comCla['cla'] as Map), 'nome': 'Os Maiores Traders do Br', 'meu_cargo': 'veterano'}};
    await _montar(t, _perfil(), cla: longo, largo: 320);
    expect(find.text('Olheiro'), findsOneWidget);
  });

  testWidgets('os botões abrem as conquistas e, pela foto, o editor de avatar', (t) async {
    await _montar(t, _perfil());
    Future<void> abre(String k, Type tela) async {
      await t.tap(find.byKey(Key(k)));
      await _passar(t);
      expect(find.byType(tela), findsOneWidget);
      expect(t.takeException(), isNull);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _passar(t);
    }

    for (final k in const ['perfil_liga', 'perfil_cla']) {
      await t.tap(find.byKey(Key(k)), warnIfMissed: false); // só informação: não abre nada
      await _passar(t, 4);
      expect([find.byType(LigaTela).evaluate(), find.byType(ClaInicio).evaluate()], everyElement(isEmpty));
    }
    await abre('perfil_conquistas', ConquistasBatalhaTela);
    expect(find.byKey(const Key('perfil_editar')), findsNothing); // nome, usuário e bio ficam nas Configurações
    await abre('perfil_avatar', EditorPersonagem);
    for (final x in ['CONTA', 'Meu plano', 'Privacidade', 'Minha conta', 'Sair da conta', 'Editar avatar']) {
      expect(find.text(x), findsNothing, reason: 'coisas da conta ficam na engrenagem da tela inicial: $x');
    }
  });

  testWidgets('o lápis do banner troca o cenário na hora, testa o trancado e compra ali mesmo', (t) async {
    final antes = avatarSalvo.value;
    addTearDown(() => avatarSalvo.value = antes);
    final api = _ApiCenario(_perfil());
    t.view.physicalSize = const Size(786, 1700);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: PerfilTela(api: api)));
    await _passar(t);
    String cenario() => t.widget<CenarioPerfil>(find.byKey(const Key('perfil_banner'))).id;
    await t.tap(find.byKey(const Key('perfil_cenario')));
    await _passar(t, 6);
    await t.tap(find.byKey(const ValueKey('opcao_cenario_calmo')));
    await _passar(t, 6);
    expect(cenario(), 'calmo');
    await t.tap(find.byKey(const ValueKey('opcao_cenario_touro')));
    await _passar(t, 8);
    // testar mostra no perfil, sem comprar; tirar volta ao que é da pessoa
    expect(cenario(), 'touro');
    expect(find.text('Testando: Touro dourado'), findsOneWidget);
    await t.tap(find.byKey(const Key('teste_tirar')));
    await _passar(t, 4);
    expect(cenario(), 'calmo');
    expect(find.byKey(const Key('teste_comprar')), findsNothing);
    // desistir da compra não fecha a folha
    await t.tap(find.byKey(const ValueKey('opcao_cenario_touro')));
    await _passar(t, 4);
    await t.tap(find.byKey(const Key('teste_comprar')));
    await _passar(t, 8);
    await t.tap(find.byKey(const Key('comprar_nao')));
    await _passar(t, 6);
    expect(api.compras, isEmpty);
    // comprar destranca, e a folha continua aberta
    await t.tap(find.byKey(const Key('teste_comprar')));
    await _passar(t, 8);
    await t.tap(find.byKey(const Key('comprar_sim')));
    await _passar(t, 8);
    expect(api.compras.single['pid'], 'av_cenario_touro');
    expect(cenario(), 'touro');
    expect(find.text('250 TC'), findsNothing);
    expect(find.byKey(const Key('teste_comprar')), findsNothing);
    expect(api.salvos, isEmpty);
    await t.tap(find.byKey(const Key('cenario_fechar')));
    await _passar(t, 8);
    expect(api.salvos.map((c) => (c['personagem'] as Map)['cenario']), ['touro']);
    expect(avatarSalvo.value!['cenario'], 'touro');
  });

  testWidgets('compra recusada: a folha fecha, o motivo aparece e o cenário não muda', (t) async {
    final antes = avatarSalvo.value;
    addTearDown(() => avatarSalvo.value = antes);
    final api = _ApiCenario(_perfil())..recusa = 'Saldo insuficiente.';
    t.view.physicalSize = const Size(786, 1700);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: PerfilTela(api: api)));
    await _passar(t);
    final era = t.widget<CenarioPerfil>(find.byKey(const Key('perfil_banner'))).id;
    await t.tap(find.byKey(const Key('perfil_cenario')));
    await _passar(t, 6);
    // testar e fechar sem comprar: volta ao de antes e nada é salvo
    await t.tap(find.byKey(const ValueKey('opcao_cenario_touro')));
    await _passar(t, 4);
    await t.tap(find.byKey(const Key('cenario_fechar')));
    await _passar(t, 6);
    expect(t.widget<CenarioPerfil>(find.byKey(const Key('perfil_banner'))).id, era);
    expect(api.salvos, isEmpty);
    await t.tap(find.byKey(const Key('perfil_cenario')));
    await _passar(t, 6);
    await t.tap(find.byKey(const ValueKey('opcao_cenario_touro')));
    await _passar(t, 4);
    await t.tap(find.byKey(const Key('teste_comprar')));
    await _passar(t, 8);
    await t.tap(find.byKey(const Key('comprar_sim')));
    await _passar(t, 8);
    expect(find.text('Saldo insuficiente.'), findsOneWidget);
    expect(find.byKey(const Key('cenario_fechar')), findsNothing);
    expect(t.widget<CenarioPerfil>(find.byKey(const Key('perfil_banner'))).id, era);
    expect(api.salvos, isEmpty);
  });

  testWidgets('o personagem fica no meio do cenário, e o nome não cobre a coroa', (t) async {
    for (final z in const [Size(393, 830), Size(360, 640)]) {
      for (final extra in const [{}, {'chapeu': 'liga_baleia'}]) {
        t.view.physicalSize = z;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(const SizedBox());
        await _montar(t, _perfil()..['personagem'] = {'pele': 'pele3', ...extra});
        final cena = t.getRect(find.byKey(const Key('perfil_banner'))), boneco = t.getRect(find.byKey(const Key('perfil_avatar'))), nome = t.getRect(find.byKey(const Key('perfil_arroba')));
        final p = posesDanca[1], k = boneco.width / p.larg;
        expect(boneco.left + p.pes.dx * k, moreOrLessEquals(cena.center.dx, epsilon: 1));
        final alto = extra.containsKey('chapeu') ? 233 * k : 0;
        expect(nome.bottom, lessThanOrEqualTo(boneco.top - alto + 1), reason: '$z $extra');
      }
    }
  });

  testWidgets('aos pés do personagem vai o nome do clã, nunca o título; sem clã, nada', (t) async {
    final faixa = find.byKey(const Key('perfil_cla_nome'));
    await _montar(t, _perfil(), cla: _comCla);
    expect(find.descendant(of: faixa, matching: find.text('TOUROS DA BOLSA')), findsOneWidget);
    expect(find.text('INVESTIDOR EM FORMAÇÃO'), findsNothing);
    await _montar(t, _perfil(), cla: const {'cla': null, 'convites': []});
    expect(faixa, findsNothing);
  });

  testWidgets('cabe em uma tela só, sem rolar', (t) async {
    await _montar(t, _perfil(), alto: 756, largo: 390);
    expect(t.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent, 0);
    await _montar(t, _perfil(), alto: 460, largo: 320); // aparelho baixo: rola, sem estourar
    expect(t.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('abrir de novo mostra o último perfil na hora; em outra conta, não', (t) async {
    t.view.physicalSize = const Size(786, 3440);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    Future<void> abre(Api a) => t.pumpWidget(MaterialApp(home: PerfilTela(key: UniqueKey(), api: a)));
    await abre(_Api(_perfil(), _comCla, conta: 'a'));
    await _passar(t);
    await abre(_Lenta('a'));
    expect([find.text('@gabriel').evaluate().length, find.byKey(const Key('perfil_cla')).evaluate().length], [1, 1]);
    await abre(_Lenta('b'));
    expect(find.text('@gabriel'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('avatar novo aparece na hora, mesmo com a resposta antiga do servidor chegando depois', (t) async {
    final antes = avatarSalvo.value;
    addTearDown(() => avatarSalvo.value = antes);
    final api = _ApiCenario(_perfil());
    await t.pumpWidget(MaterialApp(home: PerfilTela(api: api)));
    await _passar(t);
    String pele() => t.widget<PersonagemFigura>(find.byType(PersonagemFigura).first).cfg['pele']!;
    expect(pele(), 'pele3');
    api.espera = Completer<void>();
    final puxa = t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(); // pedido feito antes de salvar
    await _passar(t, 6);
    await salvarPersonagem(api, {...personagemPadrao, 'pele': 'pele5'});
    await t.pump();
    expect(pele(), 'pele5');
    api.espera!.complete(); // a resposta velha chega agora
    await _passar(t, 12);
    await puxa;
    expect(pele(), 'pele5');
  });
}

Map<String, dynamic> _colecao() => {
      'abas': [
        {'id': 'cenario', 'grupos': [{'nome': 'Mercado', 'itens': [
          {'id': 'av_cenario_touro', 'nome': 'Touro dourado', 'kind': 'avatar', 'preco': 250, 'tem': false, 'raridade': {'rotulo': 'Épico', 'cor': '#B184F2'}, 'previa': {'tipo': 'avatar', 'campo': 'cenario', 'peca': 'touro'}},
        ]}]},
        {'id': 'avatar', 'grupos': [{'nome': 'Rosto', 'itens': [
          {'id': 'av_oculos_visor_neon', 'nome': 'Visor neon', 'kind': 'avatar', 'preco': 150, 'tem': false, 'raridade': {'rotulo': 'Raro', 'cor': '#4DA3FF'}, 'previa': {'tipo': 'avatar', 'campo': 'oculos', 'peca': 'visor_neon'}},
        ]}]},
      ],
      'saldo': 300,
    };

class _ApiCenario extends _Api {
  _ApiCenario(Map<String, dynamic> d) : super(d, _comCla);
  final salvos = <Map<String, dynamic>>[], compras = <Map<String, dynamic>>[];
  String? recusa;
  Completer<void>? espera;
  @override
  Future<Map<String, dynamic>> get(String c) async {
    if (c == '/perfil') await espera?.future;
    if (c == '/colecao') return _colecao();
    if (c != '/perfil/personagem') return {...await super.get(c)};
    return {
      'personagem': d['personagem'],
      'catalogo': {
        'abas': [
          {
            'id': 'cenario',
            'itens': [
              {'id': 'alta', 'nome': 'Mercado em alta', 'preco_tc': 0, 'liberado': true},
              {'id': 'calmo', 'nome': 'Mercado calmo', 'preco_tc': 0, 'liberado': true},
              {'id': 'touro', 'nome': 'Touro dourado', 'preco_tc': 250, 'liberado': false},
            ],
          },
        ],
      },
    };
  }

  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    if (c == '/loja/comprar') {
      if (recusa != null) throw ApiErro(recusa!);
      compras.add(corpo!);
      return {'ok': true};
    }
    salvos.add(corpo!);
    return {'personagem': corpo['personagem']};
  }
}
