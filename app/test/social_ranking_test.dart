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
      final eu = {'pos': 1, 'nome': 'leo', 'valor': 910, 'eu': true, 'divisao': {'id': 'prata', 'nome': 'Atum'}};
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

  Map<String, dynamic> linha(int pos, String nome, num? v, {bool eu = false}) =>
      {'pos': pos, 'nome': nome, 'usuario': nome.toLowerCase(), 'valor': v, 'eu': eu, 'h': eu ? null : 'h$pos', 'divisao': {'id': 'prata', 'nome': 'Atum'}, 'hoje': eu ? 42 : 0};

  Future<ApiFalsa> abreRanking(WidgetTester t, List<Map<String, dynamic>> linhas, {Size tela = const Size(393, 873), Map<String, dynamic>? eu}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = tela;
    addTearDown(t.view.reset);
    final d = {'nome': 'Trade Battle', 'total': linhas.length, 'linhas': linhas, 'eu': eu ?? linhas.where((x) => x['eu'] == true).firstOrNull};
    final api = ApiFalsa({
      'GET /social': (_) => {'amigos': [], 'convites': [], 'recebidos': [], 'enviados': []},
      for (final j in ['trade', 'estudo', 'carteira'])
        for (final p in ['geral', 'semana', 'mes', 'temporada'])
          for (final m in ['trofeus', 'retorno', 'melhor', 'pior']) 'GET /ranking/$j/tela?filtro=amigos&periodo=$p&metrica=$m': (_) => d,
      'GET /trofeus': (_) => <String, dynamic>{},
    });
    await t.pumpWidget(MaterialApp(key: UniqueKey(), home: SocialTela(api: api)));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('social_aba_1')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    return api;
  }

  Future<String> faixa(WidgetTester t) async {
    final f = find.byKey(const Key('ra_falta'));
    for (var i = 0; i < 12 && f.evaluate().isEmpty; i++) { // celular deitado: a faixa está mais embaixo
      await t.drag(find.byType(ListView).last, const Offset(0, -60));
      await t.pump();
    }
    return t.widget<Text>(f).data!;
  }

  testWidgets('Ranking dos amigos: pódio, quanto falta, desafiar e a sua posição', (t) async {
    await abreRanking(t, [linha(1, 'Marina', 1240), linha(2, 'Leo', 910, eu: true), linha(3, 'Bruno', 780), linha(4, 'Clara', 655)]);
    expect(await faixa(t), 'FALTAM 330 TROFÉUS PARA PASSAR MARINA');
    for (final i in [1, 2, 3]) {
      expect(find.byKey(Key('ra_podio_$i')), findsOneWidget);
    }
    expect(find.text('VOCÊ'), findsOneWidget);
    expect(find.text('4º'), findsOneWidget);
    expect(find.byKey(const Key('ra_desafiar_h4')), findsOneWidget);
    expect(find.text('SUA POSIÇÃO: 2º'), findsOneWidget);
    expect(find.text('+42 HOJE'), findsOneWidget);
    // Retorno: não se fala em troféus
    await t.tap(find.byKey(const Key('rk_metrica_retorno')));
    await t.pump(const Duration(milliseconds: 600));
    expect(await faixa(t), startsWith('MARINA ESTÁ LOGO À FRENTE: +'));
    expect(t.takeException(), isNull);
  });

  testWidgets('Ranking dos amigos: sozinho, na frente, empatado, fora da lista e telas de todo tamanho', (t) async {
    final leo = linha(1, 'Leo', 910, eu: true);
    for (final z in const [Size(320, 568), Size(393, 873), Size(844, 390), Size(800, 1180)]) {
      await abreRanking(t, [leo], tela: z);
      expect(await faixa(t), 'CHAME AMIGOS PARA DISPUTAR COM VOCÊ');
      expect(find.text('Vaga livre', skipOffstage: false), findsNWidgets(2));
      await abreRanking(t, [leo, linha(2, 'Bia', 100)], tela: z);
      expect(await faixa(t), 'VOCÊ ESTÁ NA FRENTE DOS SEUS AMIGOS!');
      await abreRanking(t, [linha(1, 'Bia', 910), linha(1, 'Leo', 910, eu: true)], tela: z);
      expect(await faixa(t), 'FALTA 1 TROFÉU PARA PASSAR BIA');
      await abreRanking(t, [linha(1, 'Bia', 910)], tela: z, eu: {'pos': null, 'nome': 'Leo', 'valor': null, 'eu': true});
      expect(await faixa(t), 'JOGUE ONLINE PARA ENTRAR NA DISPUTA');
      expect(find.text('SUA POSIÇÃO: —'), findsOneWidget);
      await abreRanking(t, const [], tela: z);
      expect(await faixa(t), 'JOGUE ONLINE PARA ENTRAR NA DISPUTA');
      expect(t.takeException(), isNull, reason: '$z');
    }
  });
}
