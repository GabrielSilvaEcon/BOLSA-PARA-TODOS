import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/mensagens.dart';
import 'package:tickerhunters/perfil_jogador.dart';
import 'package:tickerhunters/social.dart';

import 'cla_test.dart' show ApiFalsa;

class _Api extends Api {
  _Api(this.pedidos) : super(tokenAtual: () => null);
  final List<String> pedidos;
  @override
  Future<Map<String, dynamic>> get(String c) async {
    pedidos.add(c);
    if (c == '/social') return {'amigos': [], 'convites': [], 'recebidos': [], 'enviados': []};
    if (c.startsWith('/ranking/')) {
      final eu = {'pos': 1, 'nome': 'leo', 'valor': 910, 'eu': true, 'divisao': {'id': 'prata', 'nome': 'Prata'}};
      return {'total': 1, 'linhas': [eu], 'eu': eu};
    }
    return {};
  }
}

Map<String, dynamic> _p(String h, String nome, {String? atividade}) => {'h': h, 'nome': nome, 'usuario': nome.toLowerCase(), 'nivel': 4, 'atividade': atividade};

void main() {
  testWidgets('Amigos: desafio e pedido em cima, quem jogou hoje, os outros; cada botão chama a sua rota', (t) async {
    t.view.physicalSize = const Size(1189, 2600);
    t.view.devicePixelRatio = 2.8;
    addTearDown(t.view.reset);
    final api = ApiFalsa({
      'GET /social': (_) => {
            'amigos': [_p('h1', 'Marina', atividade: 'hoje'), _p('h2', 'Clara', atividade: 'semana'), _p('h3', 'Bruno')],
            'convites': [{..._p('h1', 'Marina'), 'jogo': 'trade', 'jogo_nome': 'Trade Battle'}],
            'recebidos': [_p('h4', 'Tiago')],
            'enviados': [_p('h5', 'Rafa')],
          },
      'GET /social/perfil/h2': (_) => {..._p('h2', 'Clara'), 'rel': 'amigos', 'dono': false, 'restrito': false},
      'GET /mensagens/conversa/h1': (_) => {'itens': [], 'tem_mais': false},
      for (final r in ['responder', 'convite/recusar', 'remover']) 'POST /social/$r': (_) => {'ok': true},
    });
    await t.pumpWidget(MaterialApp(home: SocialTela(api: api)));
    await t.pump(const Duration(milliseconds: 200));
    double y(String x) => t.getTopLeft(find.text(x)).dy;
    final ordem = ['Marina te desafiou!', 'quer ser seu amigo', 'JOGARAM HOJE', 'OUTROS AMIGOS', 'PEDIDOS ENVIADOS'].map(y).toList();
    expect(ordem, [...ordem]..sort());
    Future<void> toca(Finder f) async {
      await t.tap(f);
      await t.pump(const Duration(milliseconds: 300));
    }

    await toca(find.byKey(const Key('am_nao_h1')));
    expect(api.corpos[api.chamadas.indexOf('POST /social/convite/recusar')], {'h': 'h1'});
    await toca(find.byKey(const Key('am_sim_h4')));
    expect(api.corpos[api.chamadas.indexOf('POST /social/responder')], {'h': 'h4', 'aceitar': true});
    await toca(find.text('CANCELAR'));
    expect(api.corpos[api.chamadas.indexOf('POST /social/remover')], {'h': 'h5'});
    await t.pump(const Duration(seconds: 5)); // o aviso some
    await t.pump(const Duration(seconds: 1));
    // tocar no amigo abre o perfil dele em janela; ao fechar, a lista se atualiza
    final antes = api.quantas('GET /social');
    await toca(find.byKey(const Key('am_perfil_h2')));
    expect(find.byType(PerfilJogador), findsOneWidget);
    await toca(find.byKey(const Key('pj_fechar')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(PerfilJogador), findsNothing);
    expect(api.quantas('GET /social'), greaterThan(antes + 1));
    await toca(find.byKey(const Key('am_falar_h1')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(ConversaTela), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Amigos: sem amigos, erro e celular pequeno com letra grande não quebram', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    var falha = true;
    final api = ApiFalsa({'GET /social': (_) => falha ? throw ApiErro('sem conexão') : {'amigos': [], 'convites': [], 'recebidos': [], 'enviados': []}});
    for (final tela in const [Size(320, 568), Size(844, 390)]) {
      falha = true;
      t.view.physicalSize = tela;
      await t.pumpWidget(MaterialApp(key: UniqueKey(), builder: (c, f) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.5)), child: f!), home: SocialTela(api: api)));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('sem conexão'), findsOneWidget);
      falha = false;
      await t.ensureVisible(find.text('TENTAR DE NOVO'));
      await t.pump();
      await t.tap(find.text('TENTAR DE NOVO'));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('ainda não tem amigos'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Amigos: a aba Ranking mostra só o ranking entre amigos', (t) async {
      t.view.physicalSize = const Size(393 * 3, 873 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final p = <String>[];
      await t.pumpWidget(MaterialApp(home: SocialTela(api: _Api(p))));
      await t.pump(const Duration(seconds: 1));
      expect(p.any((c) => c.startsWith('/ranking/')), isFalse); // só busca quando abre a aba
      await t.tap(find.byKey(const Key('social_aba_1')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(p.where((c) => c.startsWith('/ranking/')).every((c) => c.contains('filtro=amigos')), isTrue);
      expect(find.byKey(const Key('rk_sua_posicao')), findsOneWidget);
      expect(find.byKey(const Key('rk_titulo')), findsNothing); // sem o topo da aba do menu
      expect(t.takeException(), isNull);
    });
}
