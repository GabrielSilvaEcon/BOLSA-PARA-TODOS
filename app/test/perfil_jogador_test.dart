import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_membros.dart';
import 'package:tickerhunters/corpo_inteiro.dart';
import 'package:tickerhunters/mensagens.dart';
import 'package:tickerhunters/perfil_jogador.dart';

import 'cla_test.dart' show ApiFalsa, membro;

Map<String, dynamic> perfil([Map<String, dynamic> mais = const {}]) => {
      'h': 'h1', 'usuario': 'bia_h', 'nome': 'Bia', 'titulo': 'Caçadora', 'bio': 'Gosto de swing trade', 'nivel': 7, 'xp': 840, 'xp_pct': 0.4,
      'rel': 'amigos', 'dono': false, 'restrito': false, 'atividade': 'hoje',
      'estat': {'partidas': 10, 'vitorias': 6, 'empates': 1, 'derrotas': 3, 'taxa': 60.0},
      'h2h': {'v': 3, 'e': 1, 'd': 2},
      'cla': {'nome': 'Touros da Bolsa', 'sigla': 'TDB', 'brasao': 'tres_soldados', 'nivel': 4, 'cargo': 'oficial'},
      'medalhas_batalha': [
        for (final (id, n, f) in [('vitorias', 'ouro', 3), ('partidas', 'prata', 2), ('sequencia', 'bronze', 1), ('liga', null, 0), ('dias', null, 0)]) {'id': id, 'nome': id, 'nivel': n, 'feitos': f, 'total': 3},
      ],
      'vitrine': {
        'divisao': {
          'trade': {'id': 'ouro', 'nome': 'Peixe-Espada', 'cor': '#FFC83D', 'nivel': 2, 'trofeus': 1150},
        },
        'setups': [
          for (final (id, n, nv) in [('martelo', 'Martelo', 2), ('engolfo_alta', 'Engolfo de alta', 5), ('ind_ifr', 'IFR', null)]) {'id': id, 'nome': n, if (nv != null) 'nivel': nv},
        ],
      },
      ...mais,
    }; //

/// Abre a janela tocando num rosto, como no app.
Future<ApiFalsa> abrir(WidgetTester t, Map<String, dynamic> p, {Size tela = const Size(390, 844), Map<String, dynamic Function(dynamic)> rotas = const {}}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final api = ApiFalsa({'GET /social/perfil/h1': (_) => p, ...rotas});
  await t.pumpWidget(MaterialApp(key: UniqueKey(), home: Scaffold(body: Center(child: FotoPerfil(const {'h': 'h1'}, api: api, tam: 60)))));
  await t.tap(find.byKey(const Key('perfil_de_h1')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  return api;
}

Future<void> toca(WidgetTester t, Finder f) async {
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
}

void main() {
  for (final tela in const [Size(390, 844), Size(320, 568), Size(844, 390), Size(1000, 1300)]) {
    testWidgets('tocar no rosto abre o perfil em janela, com tudo o que a arte pede (${tela.width.toInt()}x${tela.height.toInt()})', (t) async {
      await abrir(t, perfil(), tela: tela);
      expect(find.byType(PerfilJogador), findsOneWidget);
      expect(t.getSize(find.byType(PerfilJogador)).width, lessThan(tela.width));
      final lista = find.descendant(of: find.byType(PerfilJogador), matching: find.byType(Scrollable)).first;
      for (final x in ['Bia', '@bia_h', 'Gosto de swing trade', 'VOCÊS DOIS', '3 × 2', '1 empate', 'LIGA PEIXE-ESPADA', '1.150 troféus', 'TOUROS DA BOLSA', 'Nível 4 • Gestor', '60%', '6 vitórias', '3 derrotas', 'SETUPS NA MESA', 'Engolfo de alta', 'IFR', 'CONQUISTAS', '6 de 15']) {
        for (var i = 0; i < 60 && find.text(x).evaluate().isEmpty; i++) {
          await t.drag(lista, const Offset(0, -80));
          await t.pump();
        }
        expect(find.text(x), findsWidgets, reason: x);
      }
      expect(find.byKey(const Key('pj_desafiar')), findsOneWidget);
      expect(t.takeException(), isNull);
      await toca(t, find.byKey(const Key('pj_fechar')));
      expect(find.byType(PerfilJogador), findsNothing);
    });
  }

  testWidgets('o personagem aparece de corpo inteiro, com o clã aos pés; a bolinha de hoje só quando vale', (t) async {
    await abrir(t, perfil({'personagem': {'pele': 'pele3'}, 'atividade': null}));
    int n(Finder f) => f.evaluate().length;
    expect([n(find.byType(CorpoDanca)), n(find.byKey(const Key('pj_hoje'))), n(find.text('CAÇADORA'))], [1, 0, 0]);
    expect(find.text('NÍVEL 7'), findsOneWidget);
    expect(find.byKey(const Key('perfil_avatar')), findsNothing, reason: 'o personagem dos outros não abre o editor');
    expect(find.descendant(of: find.byKey(const Key('perfil_cla_nome')), matching: find.text('TOUROS DA BOLSA')), findsOneWidget);
    await abrir(t, perfil({'cla': null}));
    expect([n(find.byType(CorpoDanca)), n(find.byKey(const Key('perfil_cla_nome'))), n(find.byKey(const Key('pj_hoje')))], [1, 0, 1]);
    expect(t.takeException(), isNull);
  });

  testWidgets('o botão de baixo segue a amizade: adicionar, cancelar, aceitar; o meu perfil não tem botões', (t) async {
    for (final (rel, chave, rota, corpo) in [
      (null, 'pj_adicionar', 'POST /social/pedir', {'usuario': 'bia_h'}),
      ('enviada', 'pj_cancelar', 'POST /social/remover', {'h': 'h1'}),
      ('recebida', 'pj_aceitar', 'POST /social/responder', {'h': 'h1', 'aceitar': true}),
    ]) {
      final api = await abrir(t, perfil({'rel': rel, 'h2h': null}), rotas: {rota: (_) => {'ok': true}});
      expect(find.byKey(const Key('pj_nos_dois')), findsNothing, reason: 'nunca jogaram e não são amigos');
      await toca(t, find.byKey(Key(chave)));
      expect(api.corpos[api.chamadas.indexOf(rota)], corpo);
      expect(api.quantas('GET /social/perfil/h1'), 2, reason: 'a janela se atualiza');
      await t.pump(const Duration(seconds: 5));
    }
    await abrir(t, perfil({'rel': null, 'dono': true, 'h2h': null}));
    expect(find.byKey(const Key('pj_opcoes')), findsNothing);
    expect(find.byKey(const Key('pj_adicionar')), findsNothing);
  });

  testWidgets('conversar fecha a janela e abre a conversa', (t) async {
    await abrir(t, perfil(), rotas: {'GET /mensagens/conversa/h1': (_) => {'itens': [], 'tem_mais': false}});
    await toca(t, find.byKey(const Key('pj_falar')));
    expect(find.byType(PerfilJogador), findsNothing);
    expect(find.byType(ConversaTela), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('três pontinhos: denunciar, desfazer com confirmação e bloquear, que fecha a janela', (t) async {
    final api = await abrir(t, perfil(), rotas: {for (final r in ['denunciar', 'remover', 'bloquear']) 'POST /social/$r': (_) => {'ok': true}});
    await toca(t, find.byKey(const Key('pj_opcoes')));
    await toca(t, find.text('DENUNCIAR'));
    await toca(t, find.text('Trapaça nos jogos'));
    expect(api.corpos[api.chamadas.indexOf('POST /social/denunciar')], {'h': 'h1', 'motivo': 'trapaca'});
    await toca(t, find.byKey(const Key('pj_opcoes')));
    await toca(t, find.text('DESFAZER AMIZADE'));
    expect(api.quantas('POST /social/remover'), 0);
    await toca(t, find.text('DESFAZER'));
    expect(api.quantas('POST /social/remover'), 1);
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(seconds: 1));
    await toca(t, find.byKey(const Key('pj_opcoes')));
    await toca(t, find.text('BLOQUEAR'));
    await toca(t, find.text('BLOQUEAR'));
    expect(api.quantas('POST /social/bloquear'), 1);
    expect(find.byType(PerfilJogador), findsNothing);
    expect(find.text('Jogador bloqueado.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('opções e motivos cabem em qualquer tela; Voltar e X não fazem nada', (t) async {
    addTearDown(t.view.reset);
    for (final z in const [Size(320, 568), Size(390, 845), Size(800, 1280), Size(845, 390)]) {
      t.view.physicalSize = z;
      t.view.devicePixelRatio = 1;
      final api = await abrir(t, perfil({'rel': null}));
      await toca(t, find.byKey(const Key('pj_opcoes')));
      expect(find.text('DESFAZER AMIZADE'), findsNothing, reason: 'só para quem já é amigo');
      await toca(t, find.byKey(const Key('op_voltar')));
      expect(find.text('BLOQUEAR'), findsNothing);
      await toca(t, find.byKey(const Key('pj_opcoes')));
      await toca(t, find.text('DENUNCIAR'));
      expect(find.text('Outro motivo'), findsOneWidget);
      await toca(t, find.byKey(const Key('op_fechar')));
      expect(find.text('Outro motivo'), findsNothing);
      expect(api.chamadas.where((c) => c.startsWith('POST')), isEmpty);
      expect(t.takeException(), isNull, reason: '$z');
    }
  });

  testWidgets('perfil só para amigos, perfil sem nada à mostra e erro', (t) async {
    await abrir(t, {'h': 'h1', 'usuario': 'x', 'nome': 'X', 'restrito': true, 'rel': null, 'dono': false, 'avatar_img': null});
    expect(find.textContaining('só para amigos'), findsOneWidget);
    expect(find.byKey(const Key('pj_adicionar')), findsOneWidget);
    expect(find.text('DESEMPENHO'), findsNothing);
    await abrir(t, {'h': 'h1', 'usuario': 'x', 'nome': 'X', 'restrito': false, 'rel': null, 'dono': false, 'avatar_img': null, 'cla': null});
    expect(find.textContaining('escolheu não mostrar'), findsOneWidget);
    await abrir(t, const {}, rotas: {'GET /social/perfil/h1': (_) => throw ApiErro('Este perfil não está disponível.')});
    expect(find.text('Este perfil não está disponível.'), findsOneWidget);
    expect(find.text('TENTAR DE NOVO'), findsOneWidget);
    expect(find.byKey(const Key('pj_opcoes')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('sem conta para abrir (jogador da casa ou perfil escondido) o rosto não é botão', (t) async {
    final api = ApiFalsa({});
    await t.pumpWidget(MaterialApp(home: Center(child: FotoPerfil(const {'h': null}, api: api, tam: 60))));
    await t.tap(find.byType(FotoPerfil), warnIfMissed: false);
    await t.pump();
    expect(find.byType(PerfilJogador), findsNothing);
  });

  testWidgets('no clã, tocar no rosto de um membro abre o perfil dele', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = ApiFalsa({'GET /social/perfil/hb': (_) => perfil()});
    final cla = {'id': 'c1', 'nome': 'Lobos', 'sigla': 'LOB', 'membros': 2, 'max_membros': 20, 'meu_cargo': 'membro', 'membros_lista': [membro('ana', 'lider'), {...membro('bia', 'membro'), 'h': 'hb'}]};
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ClaMembros(api: ClaApi(api), cla: cla, eu: 'ana', aoMudar: () async {}))));
    await t.pump(const Duration(milliseconds: 300));
    await toca(t, find.byKey(const Key('perfil_de_hb')));
    expect(find.byType(PerfilJogador), findsOneWidget);
    expect(api.chamadas, contains('GET /social/perfil/hb'));
    expect(t.takeException(), isNull);
  });
}
