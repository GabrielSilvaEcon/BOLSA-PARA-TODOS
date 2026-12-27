import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/partida.dart' show PartidaTela;
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_arte.dart';
import 'package:tickerhunters/cla/cla_chat_controle.dart';
import 'package:tickerhunters/cla/cla_aviso.dart';
import 'package:tickerhunters/cla/cla_editar.dart';
import 'package:tickerhunters/cla/cla_criar.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';
import 'package:tickerhunters/cla/cla_moderacao.dart';
import 'package:tickerhunters/cla/cla_social.dart';
import 'package:tickerhunters/cla/cla_tema.dart';
import 'package:tickerhunters/replay.dart' show ReplayTela;
import 'replay_test.dart' as rt;

typedef Rota = dynamic Function(Map<String, dynamic>? corpo);

/// Servidor falso: rotas "GET /caminho" / "POST /caminho" (casa por prefixo, sem a query). Guarda todas as chamadas para os testes conferirem.
class ApiFalsa extends Api {
  ApiFalsa(this.rotas) : super(tokenAtual: () => null);
  final Map<String, Rota> rotas;
  final List<String> chamadas = [];
  final List<Map<String, dynamic>?> corpos = [];

  dynamic _achar(String metodo, String caminho, Map<String, dynamic>? corpo) {
    chamadas.add('$metodo $caminho');
    corpos.add(corpo);
    final semQuery = caminho.split('?').first;
    final f = rotas['$metodo $caminho'] ?? rotas['$metodo $semQuery'];
    if (f == null) throw ApiErro('rota não prevista: $metodo $caminho');
    return f(corpo);
  }

  @override
  Future<Map<String, dynamic>> get(String caminho) async => Map<String, dynamic>.from(_achar('GET', caminho, null) as Map);
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async => Map<String, dynamic>.from(_achar('POST', caminho, corpo) as Map);
  int quantas(String prefixo) => chamadas.where((c) => c.startsWith(prefixo)).length;
}

Map<String, dynamic> membro(String email, String cargo, {bool online = false}) => {'email': email, 'nome': email.split('@').first, 'cargo': cargo, 'desde': '2026-03-01T10:00:00.000Z', 'online': online};

Map<String, dynamic> detalheCla({String? cargo = 'lider', int membros = 3}) => {
      'id': 'c1', 'nome': 'Lobos do Mercado', 'sigla': 'LBM', 'lema': 'Caçamos juntos', 'descricao': 'Clã de teste', 'brasao': 'lobo', 'capa': '', 'publico': 1, 'deposito_minimo': 20000, 'nivel': 2, 'pontos_guerra': 130, 'nivel_fim': 300, 'membros': membros,
      'regras': {}, 'meu_cargo': cargo,
      if (cargo != null) 'membros_lista': [membro('ana@x', 'lider', online: true), membro('bia@x', 'oficial'), membro('caio@x', 'membro', online: true)],
    };

Future<void> montar(WidgetTester t, Widget w, {Size tela = const Size(390, 844), Key? foto}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(RepaintBoundary(key: foto, child: MaterialApp(home: KeyedSubtree(key: UniqueKey(), child: w))));
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> fundo(WidgetTester t) async {
  for (final e in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
    t.binding.handleAppLifecycleStateChanged(e);
  }
}

Future<void> frente(WidgetTester t) async {
  for (final e in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    t.binding.handleAppLifecycleStateChanged(e);
  }
}

void main() {
  group('formatos e utilitários', () {
    test('centavos viram T\$ só para mostrar', () {
      expect(tcentavos(123456), 'T\$ 1.234,56');
      expect(tcentavos(5), 'T\$ 0,05');
      expect(tcentavos(-250, sinal: true), '−T\$ 2,50');
      expect(tcentavos(1000, sinal: true), '+T\$ 10,00');
      expect(tcentavos(null), 'T\$ 0,00');
    });
    test('data em horário de Brasília', () => expect(dataBr('2026-03-14T03:00:00.000Z'), '14/03 00:00'));
    test('valor digitado vira centavos (vírgula e ponto de milhar)', () {
      expect(paraCentavos('1.234,56'), 123456);
      expect(paraCentavos('200'), 20000);
      expect(paraCentavos('T\$ 10,5'), 1050);
      expect(paraCentavos(''), isNull);
      expect(paraCentavos('abc'), isNull);
      expect(paraCentavos('0'), isNull);
    });
    test('chaves de operação são únicas e longas o bastante', () {
      final a = {for (var i = 0; i < 200; i++) chaveOp()};
      expect(a.length, 200);
      expect(a.first.length, greaterThanOrEqualTo(8));
    });
    test('cache expira e invalida por prefixo', () {
      var agora = DateTime(2026, 1, 1, 12);
      final c = CacheCla(validade: const Duration(seconds: 30), agora: () => agora);
      c.gravar('/clas/meu', {'a': 1});
      c.gravar('/clas/x', {'b': 2});
      expect(c.ler('/clas/meu'), {'a': 1});
      agora = agora.add(const Duration(seconds: 31));
      expect(c.ler('/clas/meu'), isNull);
      c.gravar('/clas/meu', {'a': 1});
      c.gravar('/outro', {'z': 1});
      c.invalidar('/clas');
      expect(c.ler('/clas/meu'), isNull);
      expect(c.ler('/outro'), isNotNull);
    });
  });

  group('estado do chat (sem tela)', () {
    Map<String, dynamic> m(String id, String em, {bool removida = false}) => {'id': id, 'de': 'a@x', 'texto': 't$id', 'removida': removida, 'em': em};

    test('junta por id: o cursor inclusivo traz repetida e ela não duplica', () {
      final e = ChatEstado();
      expect(e.aplicar({'itens': [m('1', '2026-03-01T10:00:00.000Z'), m('2', '2026-03-01T10:00:05.000Z')], 'cursor': '2026-03-01T10:00:05.000Z', 'tem_mais_antigas': true, 'proximo_ms': 5000}), 2);
      expect(e.aplicar({'itens': [m('2', '2026-03-01T10:00:05.000Z'), m('3', '2026-03-01T10:00:09.000Z')], 'cursor': '2026-03-01T10:00:09.000Z'}), 1);
      expect(e.itens.map((x) => x['id']), ['1', '2', '3']);
      expect(e.cursor, '2026-03-01T10:00:09.000Z');
      expect(e.temMaisAntigas, true);
    });
    test('mensagens antigas entram no começo e atualizam o "tem mais"', () {
      final e = ChatEstado()..aplicar({'itens': [m('5', '2026-03-01T10:00:50.000Z')], 'cursor': '2026-03-01T10:00:50.000Z', 'tem_mais_antigas': true});
      e.aplicar({'itens': [m('3', '2026-03-01T10:00:30.000Z'), m('4', '2026-03-01T10:00:40.000Z')], 'cursor': '2026-03-01T10:00:50.000Z', 'tem_mais_antigas': false}, antigas: true);
      expect(e.itens.map((x) => x['id']), ['3', '4', '5']);
      expect(e.temMaisAntigas, false);
      expect(e.maisAntiga, '2026-03-01T10:00:30.000Z');
    });
    test('mensagem removida pela moderação atualiza a que já estava na lista', () {
      final e = ChatEstado()..aplicar({'itens': [m('1', '2026-03-01T10:00:00.000Z')], 'cursor': 'x'});
      e.aplicar({'itens': [m('1', '2026-03-01T10:00:00.000Z', removida: true)], 'cursor': 'x'});
      expect(e.itens.single['removida'], true);
    });
    test('o ritmo do servidor é respeitado dentro de limites', () {
      expect((ChatEstado()..aplicar({'itens': [], 'proximo_ms': 100})).proximoMs, 2000);
      expect((ChatEstado()..aplicar({'itens': [], 'proximo_ms': 999999})).proximoMs, 60000);
    });
  });

  group('polling: só com tela à frente e app em primeiro plano', () {
    testWidgets('consulta no ritmo, para em segundo plano e volta ao retomar', (t) async {
      var visivel = true;
      final p = Polling(consultar: () async => const Duration(seconds: 5), visivel: () => visivel)..iniciar();
      await t.pump(const Duration(seconds: 5));
      await t.pump(const Duration(seconds: 5));
      expect(p.consultas, 2); // 2 consultas em 10 s
      await fundo(t);
      await t.pump(const Duration(seconds: 60));
      expect(p.consultas, 2); // 60 s em segundo plano: nenhuma consulta
      await frente(t);
      await t.pump(const Duration(milliseconds: 10));
      expect(p.consultas, 3); // voltou: atualiza na hora
      visivel = false; // outra tela por cima
      await t.pump(const Duration(seconds: 20));
      expect(p.consultas, 3);
      visivel = true;
      await t.pump(const Duration(seconds: 5));
      expect(p.consultas, 4);
      p.parar();
      await t.pump(const Duration(seconds: 30));
      expect(p.consultas, 4);
    });
  });

  group('telas', () {
    testWidgets('criar clã envia a mesma chave se tocar de novo e mostra o erro do servidor', (t) async {
      var n = 0;
      final api = ApiFalsa({'POST /clas': (c) => n++ == 0 ? throw ApiErro('Já existe um clã com esse nome.') : {'clan_id': 'cNovo', 'nome': 'X', 'sigla': 'XXX'}, 'GET /clas/cNovo': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': []}});
      await montar(t, ClaCriar(cla: ClaApi(api)), tela: const Size(390, 2300));
      await t.enterText(find.byKey(const Key('cr_nome')), 'Lobos');
      await t.enterText(find.byKey(const Key('cr_sigla')), 'lbo');
            await t.tap(find.byKey(const Key('cr_criar')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Já existe um clã com esse nome.'), findsOneWidget);
      await t.tap(find.byKey(const Key('cr_criar')));
      await t.pump(const Duration(milliseconds: 200));
      final posts = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas') api.corpos[i]!];
      expect(posts.length, 2);
      expect(posts[0]['chave'], posts[1]['chave']); // retry = mesma operação: o servidor não cria dois clãs nem cobra duas vezes
      expect(posts[0].containsKey('deposito'), isFalse);        // criar clã não leva mais depósito
      expect(posts[0]['nome'], 'Lobos');
    });

    testWidgets('moderação: uma denúncia aberta por vez, decisão vai ao servidor e quem denunciou não aparece', (t) async {
      Map<String, dynamic> d(String id, String nome, String trecho, {bool pode = true, String? cargo = 'membro'}) =>
          {'id': id, 'alvo_email': '$id@x', 'nome': nome, 'cargo': cargo, 'mensagem_id': 'm$id', 'motivo': 'ofensa', 'motivos': ['ofensa', 'golpe'], 'quantas': 3, 'pode_punir': pode, 'trecho': trecho, 'criado_em': '2026-03-05T10:00:00.000Z'};
      final fila = [d('d1', 'Caio', 'texto ofensivo'), d('d2', 'Bia', 'entra no meu grupo', pode: false, cargo: null)];
      final api = ApiFalsa({'GET /clas/c1/moderacao': (_) => {'itens': [...fila]}, 'POST /clas/c1/moderacao/d1': (_) => {'ok': true}, 'POST /clas/c1/moderacao/d2': (_) => {'ok': true}});
      await montar(t, ClaModeracao(api: ClaApi(api), clanId: 'c1'), tela: const Size(1189, 2114));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('2 DENÚNCIAS ABERTAS'), findsOneWidget);
      expect(find.text('texto ofensivo'), findsOneWidget);
      expect(find.text('Motivo: ofensa, golpe · 3 denúncias'), findsOneWidget);
      fila.removeAt(0);
      await t.tap(find.text('SILENCIAR 24H'));
      await t.pump(const Duration(milliseconds: 200));
      expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/moderacao/d1')], {'decisao': 'silenciar', 'horas': 24});
      expect(find.text('1 DENÚNCIA ABERTA'), findsOneWidget);
      expect(find.text('Já saiu do clã: só dá para arquivar.'), findsOneWidget);
      await t.tap(find.text('REMOVER'));
      await t.pump(const Duration(milliseconds: 200));
      expect(api.quantas('POST /clas/c1/moderacao/d2'), 0);
      fila.clear();
      await t.tap(find.text('ARQUIVAR'));
      await t.pump(const Duration(milliseconds: 200));
      expect(api.quantas('POST /clas/c1/moderacao/d2'), 1);
      expect(find.text('NENHUMA DENÚNCIA'), findsOneWidget);
    });
  });

  group('chat', () {
    Map<String, dynamic> resp(List<Map<String, dynamic>> itens, {bool mais = false, String? cursor}) => {'itens': itens, 'cursor': cursor ?? (itens.isEmpty ? '2026-03-01T10:00:00.000Z' : itens.last['em']), 'tem_mais_antigas': mais, 'proximo_ms': 5000};
    Map<String, dynamic> msg(String id, String de, String texto, String em, {bool removida = false}) => {'id': id, 'de': de, 'texto': texto, 'removida': removida, 'em': em};

    testWidgets('mostra mensagens, consulta a cada 5 s só o que é novo, para em segundo plano', (t) async {
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([msg('1', 'bia@x', 'Bom dia', '2026-03-01T10:00:00.000Z')]),
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Bom dia'), findsOneWidget);
      expect(api.quantas('GET /clas/c1/chat'), 1);
      api.rotas['GET /clas/c1/chat'] = (_) => resp([msg('1', 'bia@x', 'Bom dia', '2026-03-01T10:00:00.000Z'), msg('2', 'caio@x', 'E aí', '2026-03-01T10:00:07.000Z')]);
      await t.pump(const Duration(seconds: 5, milliseconds: 100));
      expect(find.text('E aí'), findsOneWidget);
      expect(find.text('Bom dia'), findsOneWidget); // a repetida não duplica
      expect(api.chamadas.last, contains('depois=')); // pede só desde o cursor
      final antes = api.quantas('GET /clas/c1/chat');
      await fundo(t);
      await t.pump(const Duration(seconds: 60));
      expect(api.quantas('GET /clas/c1/chat'), antes); // segundo plano: zero consultas
      await frente(t);
      await t.pump(const Duration(milliseconds: 100));
      expect(api.quantas('GET /clas/c1/chat'), antes + 1);
    });

    testWidgets('replay no chat: cartão com o placar, ASSISTIR abre do lado de quem mandou, sem compartilhar', (t) async {
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([
              msg('1', 'bia@x', 'Olha esse duelo', '2026-03-01T10:00:00.000Z'),
              {...msg('2', 'bia@x', '🎬 Replay em Nuvorim', '2026-03-01T10:00:05.000Z'), 'replay': {'resultado': 'vitoria', 'eu': 1250.5, 'adv': -300, 'ativo': 'Nuvorim'}},
            ]),
        'GET /clas/c1/chat/2/replay': (_) => {'meu': false, 'nome': 'Bia', 'avatar_img': '', 'ativo': 'Nuvorim', 'resultado': 'vitoria', 'adv': {'nome': 'rival1'}, 'tela': rt.tela()},
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', nomes: const {'bia@x': 'Bia'}));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('VITÓRIA'), findsOneWidget);
      expect(find.text('🎬 Replay em Nuvorim'), findsNothing); // o texto é só para o app antigo
      await t.longPress(find.text('Replay do duelo'));
      for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 300)); }
      expect(find.text('DENUNCIAR'), findsOneWidget);
      await t.tapAt(const Offset(5, 5));
      for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 300)); }
      await t.tap(find.byKey(const Key('replay_ver_2')));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(ReplayTela), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('replay_eu')), matching: find.text('Bia')), findsOneWidget);
      expect(find.byKey(const Key('replay_compartilhar')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('proposta de troca aparece no meio do chat, na hora certa, com TROCAR ali mesmo', (t) async {
      Map<String, dynamic> setup(String id, String nome) => {'id': id, 'nome': nome, 'nivel': 2, 'tenho': 3, 'dono': true, 'custo': 8};
      Map<String, dynamic> p(String id, String de, {bool posso = true, String? motivo}) =>
          {'id': id, 'de': de, 'meu': de == 'ana@x', 'desde': '2026-03-01T10:00:05.000Z', 'da': setup('martelo', 'Martelo'), 'quer': setup('enforcado', 'Enforcado'), 'posso': posso, 'motivo': motivo};
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([msg('1', 'bia@x', 'Bom dia', '2026-03-01T10:00:00.000Z'), msg('2', 'caio@x', 'Quem troca?', '2026-03-01T10:00:09.000Z')]),
        'GET /clas/c1/trocas': (_) => {'trocas': [p('t1', 'bia@x')]},
        'POST /clas/c1/trocas/aceitar': (_) => {'trocas': [p('t2', 'ana@x', posso: false), p('t3', 'caio@x', posso: false, motivo: 'Você não tem este setup repetido')]},
        'POST /clas/c1/trocas/cancelar': (_) => {'trocas': []},
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', nomes: const {'bia@x': 'Bia'}, trocas: true), tela: const Size(390, 1100));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Bia quer trocar'), findsOneWidget);
      final yBom = t.getTopLeft(find.text('Bom dia')).dy, yTroca = t.getTopLeft(find.text('Bia quer trocar')).dy, yQuem = t.getTopLeft(find.text('Quem troca?')).dy;
      expect(yBom < yTroca && yTroca < yQuem, isTrue);                            // entre as mensagens, pela hora da proposta
      await t.tap(find.byKey(const Key('trocar_t1')));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(seconds: 1));
      expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/trocas/aceitar')], {'de': 'bia@x', 'troca': 't1'});
      expect(find.text('Sua proposta'), findsOneWidget);
      expect(find.text('Você não tem este setup repetido'), findsOneWidget);       // a do Caio não dá para aceitar: o botão fica apagado
      await t.tap(find.byKey(const Key('trocar_t3')), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
      expect(api.quantas('POST /clas/c1/trocas/aceitar'), 1);
      await t.tap(find.byKey(const Key('trocar_t2')));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(seconds: 1));
      expect(api.quantas('POST /clas/c1/trocas/cancelar'), 1);
      expect(find.text('Sua proposta'), findsNothing);
    });

    testWidgets('botão + do chat abre o pop-up de trocar setup', (t) async {
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([]),
        'GET /clas/c1/trocas': (_) => {'trocas': []},
        'GET /clas/c1/trocas/opcoes': (_) => {'dar': [], 'querer': [], 'aberta': null, 'horas': 24},
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', trocas: true));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(const Key('chat_mais')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Trocar setup'));
      for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 300)); }
      expect(find.byKey(const Key('troca_popup')), findsOneWidget);
      expect(find.textContaining('você precisa de um setup repetido'), findsOneWidget);
      await t.tap(find.byKey(const Key('troca_fechar')));
      for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 300)); }
      expect(find.byKey(const Key('troca_popup')), findsNothing);
    });

    Map<String, dynamic> dsf(String id, String de, {String corrida = 'rapida', int resta = 170}) => {'id': id, 'de': de, 'meu': de == 'ana@x', 'corrida': corrida, 'desde': '2026-03-01T10:00:05.000Z', 'resta': resta};
    const mesaCheia = {'limite': 3, 'equipados': ['a', 'b', 'c']};

    testWidgets('desafio X1 aparece no meio do chat; quem perde a vez vê o motivo', (t) async {
      var abertos = [dsf('d1', 'bia@x')];
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([msg('1', 'bia@x', 'Bom dia', '2026-03-01T10:00:00.000Z'), msg('2', 'caio@x', 'Quem joga?', '2026-03-01T10:00:09.000Z')]),
        'GET /clas/c1/trocas': (_) => {'trocas': []},
        'GET /clas/c1/desafios': (_) => {'desafios': abertos, 'comecou': null},
        'GET /setups': (_) => mesaCheia,
        'POST /clas/c1/desafios/aceitar': (_) {
          abertos = [];
          throw ApiErro('Outra pessoa aceitou primeiro.');
        },
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', nomes: const {'bia@x': 'Bia'}, trocas: true), tela: const Size(390, 1000));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Bia quer um X1'), findsOneWidget);
      expect(find.text('Partida Rápida · '), findsOneWidget);
      final yBom = t.getTopLeft(find.text('Bom dia')).dy, y = t.getTopLeft(find.text('Bia quer um X1')).dy, yQuem = t.getTopLeft(find.text('Quem joga?')).dy;
      expect(yBom < y && y < yQuem, isTrue);
      await t.tap(find.byKey(const Key('desafiar_d1')));
      for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 200)); }
      expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/desafios/aceitar')], {'de': 'bia@x', 'desafio': 'd1'});
      expect(find.text('Outra pessoa aceitou primeiro.'), findsOneWidget);
      expect(find.text('Bia quer um X1'), findsNothing);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('+ → Desafiar X1: escolhe o modo, espera na conversa e cancela; sair do clã também cancela', (t) async {
      var abertos = <Map<String, dynamic>>[];
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([]),
        'GET /clas/c1/trocas': (_) => {'trocas': []},
        'GET /clas/c1/desafios': (_) => {'desafios': abertos, 'comecou': null},
        'GET /setups': (_) => mesaCheia,
        'POST /clas/c1/desafios': (c) => {'desafios': abertos = [dsf('d2', 'ana@x', corrida: '${c!['corrida']}')], 'comecou': null},
        'POST /clas/c1/desafios/cancelar': (_) => {'desafios': abertos = [], 'comecou': null},
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', trocas: true));
      await t.pump(const Duration(milliseconds: 100));
      Future<void> desafia() async {
        await t.tap(find.byKey(const Key('chat_mais')));
        for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 250)); }
        await t.tap(find.text('Desafiar X1'));
        for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 250)); }
        await t.tap(find.byKey(const Key('x1_vivo')));
        for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 250)); }
      }

      await desafia();
      expect(find.text('Seu desafio X1'), findsOneWidget);
      expect(find.text('Ao Vivo · '), findsOneWidget);
      expect(t.takeException(), isNull);
      final antes = api.quantas('GET /clas/c1/desafios');
      await t.pump(const Duration(seconds: 2));
      expect(api.quantas('GET /clas/c1/desafios'), greaterThan(antes), reason: 'espera conferindo a cada 2 s');
      await t.tap(find.byKey(const Key('desafiar_d2')));
      for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 250)); }
      expect(find.text('Seu desafio X1'), findsNothing);
      expect(api.quantas('POST /clas/c1/desafios/cancelar'), 1);
      await desafia();
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(api.quantas('POST /clas/c1/desafios/cancelar'), 2);
    });

    testWidgets('quando alguém aceita, a partida abre sozinha para quem desafiou, uma vez só', (t) async {
      Map<String, dynamic> estado = {'desafios': [dsf('d3', 'ana@x')], 'comecou': null};
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([]),
        'GET /clas/c1/trocas': (_) => {'trocas': []},
        'GET /clas/c1/desafios': (_) => estado,
        'GET /trade/salas/p77': (_) => throw ApiErro('partida de teste'),
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', trocas: true));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Seu desafio X1'), findsOneWidget);
      estado = {'desafios': [], 'comecou': 'p77'};
      await t.pump(const Duration(seconds: 2));
      for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 250)); }
      expect(find.byType(PartidaTela), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      for (var i = 0; i < 4; i++) { await t.pump(const Duration(milliseconds: 250)); }
      await t.pump(const Duration(seconds: 6));
      expect(find.byType(PartidaTela), findsNothing);
      expect(api.quantas('GET /trade/salas/p77'), 1);
    });

    testWidgets('conversa privada e chat sem trocas não consultam as propostas', (t) async {
      final api = ApiFalsa({'GET /clas/c1/chat': (_) => resp([])});
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(seconds: 31));
      expect(api.quantas('GET /clas/c1/trocas'), 0);
      expect(api.quantas('GET /clas/c1/desafios'), 0);
      expect(find.byKey(const Key('chat_mais')), findsNothing);
    });

    testWidgets('enviar usa chave e limpa o campo; erro do servidor (ex.: silenciado) aparece e mantém o texto', (t) async {
      var ok = false;
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([]),
        'POST /clas/c1/chat': (c) => ok ? {'id': 'm9'} : throw ApiErro('Você está silenciado até 2026-03-02 10:00 (UTC).'),
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Nenhuma mensagem ainda. Diga olá!'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'oi pessoal');
      await t.tap(find.byKey(const Key('chat_enviar')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('silenciado'), findsOneWidget);
      expect((t.widget(find.byType(TextField)) as TextField).controller!.text, 'oi pessoal');
      ok = true;
      await t.tap(find.byKey(const Key('chat_enviar')));
      await t.pump(const Duration(milliseconds: 200));
      final posts = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/chat') api.corpos[i]!];
      expect(posts.length, 2);
      expect(posts[0]['chave'], posts[1]['chave']); // reenvio do mesmo texto = mesma operação
      expect((t.widget(find.byType(TextField)) as TextField).controller!.text, '');
    });

    testWidgets('mensagem removida aparece como tal e não tem menu; denúncia vai ao servidor', (t) async {
      final api = ApiFalsa({
        'GET /clas/c1/chat': (_) => resp([msg('1', 'bia@x', 'ofensivo', '2026-03-01T10:00:00.000Z', removida: true), msg('2', 'caio@x', 'normal', '2026-03-01T10:00:09.000Z')]),
        'POST /clas/c1/denunciar': (_) => {'ok': true},
      });
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Mensagem removida'), findsOneWidget);
      expect(find.text('ofensivo'), findsNothing);
      await t.longPress(find.text('normal'));
      await t.pumpAndSettle();
      await t.tap(find.text('DENUNCIAR'));
      await t.pumpAndSettle();
      expect(find.text('Conversa imprópria com menor de idade'), findsOneWidget);
      await t.tap(find.text('Ofensa'));
      await t.pump(const Duration(milliseconds: 200));
      final i = api.chamadas.indexOf('POST /clas/c1/denunciar');
      expect(api.corpos[i]!['motivo'], 'ofensa');
      expect(api.corpos[i]!['mensagem_id'], '2');
    });

    testWidgets('moderador vê remover/silenciar; membro comum não', (t) async {
      final api = ApiFalsa({'GET /clas/c1/chat': (_) => resp([msg('2', 'caio@x', 'normal', '2026-03-01T10:00:09.000Z')])});
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', moderador: true));
      await t.pump(const Duration(milliseconds: 100));
      await t.longPress(find.text('normal'));
      await t.pumpAndSettle();
      expect(find.text('REMOVER MENSAGEM'), findsOneWidget);
      expect(find.text('SILENCIAR POR 24 H'), findsOneWidget);
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(milliseconds: 100));
      await t.longPress(find.text('normal'));
      await t.pumpAndSettle();
      expect(find.text('REMOVER MENSAGEM'), findsNothing);
      expect(find.text('DENUNCIAR'), findsOneWidget);
    });

    testWidgets('conversa privada usa as rotas privadas (nunca o chat geral)', (t) async {
      final api = ApiFalsa({'GET /clas/c1/privadas/bia%40x': (_) => resp([msg('1', 'bia@x', 'psiu', '2026-03-01T10:00:00.000Z')])});
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', com: 'bia@x', titulo: 'Bia'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('psiu'), findsOneWidget);
      expect(api.chamadas.every((c) => c.contains('/privadas/')), true);
    });
  });

  group('desempenho (medidas informativas e limites)', () {
    testWidgets('chat com 600 mensagens constrói só as visíveis (lista preguiçosa)', (t) async {
      final itens = [for (var i = 0; i < 600; i++) {'id': 'm$i', 'de': i.isEven ? 'bia@x' : 'ana@x', 'texto': 'mensagem número $i', 'removida': false, 'em': '2026-03-01T10:${(i ~/ 60).toString().padLeft(2, '0')}:${(i % 60).toString().padLeft(2, '0')}.000Z'}];
      final api = ApiFalsa({'GET /clas/c1/chat': (_) => {'itens': itens, 'cursor': itens.last['em'], 'tem_mais_antigas': false, 'proximo_ms': 5000}});
      final sw = Stopwatch()..start();
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(milliseconds: 100));
      sw.stop();
      final construidos = find.textContaining('mensagem número').evaluate().length;
      // ignore: avoid_print
      print('MEDIDA chat 600 mensagens: ${sw.elapsedMilliseconds} ms para abrir; $construidos balões realmente construídos de 600');
      expect(construidos, lessThan(40));
      expect(t.takeException(), isNull);
    });

    testWidgets('1 minuto de chat aberto: ~12 consultas; em segundo plano: 0 (comparação com consulta a cada 1 s)', (t) async {
      final api = ApiFalsa({'GET /clas/c1/chat': (_) => {'itens': [], 'cursor': '2026-03-01T10:00:00.000Z', 'tem_mais_antigas': false, 'proximo_ms': 5000}});
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(milliseconds: 50));
      for (var s = 0; s < 60; s++) {
        await t.pump(const Duration(seconds: 1));
      }
      final aberto = api.quantas('GET /clas/c1/chat');
      await fundo(t);
      for (var s = 0; s < 60; s++) {
        await t.pump(const Duration(seconds: 1));
      }
      final emFundo = api.quantas('GET /clas/c1/chat') - aberto;
      // ignore: avoid_print
      print('MEDIDA consultas em 60 s: aberto=$aberto (1 inicial + polling de 5 s) · segundo plano=$emFundo · comparação: polling de 1 s faria 60');
      expect(aberto, inInclusiveRange(11, 14));
      expect(emFundo, 0);
    });

    test('mesclar 2000 mensagens por id é barato', () {
      final e = ChatEstado();
      final sw = Stopwatch()..start();
      for (var rodada = 0; rodada < 40; rodada++) {
        e.aplicar({'itens': [for (var i = 0; i < 100; i++) {'id': 'm${rodada * 50 + i}', 'de': 'a', 'texto': 't', 'removida': false, 'em': 'x'}], 'cursor': 'x'}); // 50% repetidas a cada rodada
      }
      sw.stop();
      // ignore: avoid_print
      print('MEDIDA mesclar 4000 itens (50% repetidos): ${sw.elapsedMicroseconds} µs; únicos=${e.itens.length}');
      expect(e.itens.length, 2050);
      expect(sw.elapsedMilliseconds, lessThan(200));
    });
  });

  group('arte dos clãs', () {
    test('caminhos: os 32 brasões e os da primeira coleção têm arte', () {
      expect(caminhoBrasao('lobo'), 'assets/cla/brasao_lobo.webp');
      expect(caminhoBrasao('aguia_azul'), 'assets/cla/brasao_aguia_azul.webp');
      expect(caminhoBrasao('escudo'), isNull);
      expect(caminhoBrasao('espada'), isNull);
      expect(caminhoBrasao(null), isNull);
      expect(caminhoBrasao(''), isNull);
      expect(brasoes.length, 32);
      expect(brasoes.toSet().length, 32);
      expect(brasoes.any(brasoesDaPrimeiraColecao.contains), isFalse);
      for (final b in [...brasoes, ...brasoesDaPrimeiraColecao]) {
        expect(File(caminhoBrasao(b)!).existsSync(), isTrue, reason: b);
        expect(b.length, lessThanOrEqualTo(40), reason: 'o servidor corta em 40 letras');
      }
    });

    testWidgets('brasão desconhecido, nulo ou antigo cai no desenho atual, sem erro', (t) async {
      for (final b in ['xyz', null, '', 'escudo', 'espada']) {
        await montar(t, Scaffold(body: Center(child: BrasaoClan(brasao: b))));
        expect(t.takeException(), isNull, reason: 'brasão $b');
        expect(find.byType(Image), findsNothing, reason: 'brasão $b');
        expect(find.byIcon(b == 'espada' ? Icons.gavel_rounded : Icons.shield_rounded), findsOneWidget, reason: 'brasão $b');
      }
    });

    testWidgets('edição: o brasão antigo do clã continua à mão depois de escolher outro; os outros antigos não aparecem', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(), 'POST /clas/c1/editar': (_) => {'ok': true}});
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 1500));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byKey(const ValueKey('brasao_raio')));
      await t.pump();
      expect((t.widget(find.byKey(const Key('cr_brasao_nome'))) as Text).data, 'Raio');
      expect(find.byKey(const ValueKey('brasao_lobo')), findsOneWidget);
      expect(find.byKey(const ValueKey('brasao_touro')), findsNothing);
      await t.tap(find.byKey(const Key('cr_padroes')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('brasao_martelo')));
      await t.pump();
      expect((t.widget(find.byKey(const Key('cr_brasao_nome'))) as Text).data, 'Martelo');
      expect(t.takeException(), isNull);
    });

    testWidgets('edição: a fila abre com o brasão do clã à vista e a tela cabe em celular pequeno, deitado, tablet e com fonte grande', (t) async {
      for (final tela in [const Size(320, 568), const Size(844, 390), const Size(1280, 900)]) {
        for (final b in ['elliott', 'montanha', 'martelo']) {
          final api = ApiFalsa({'GET /clas/c1': (_) => {...detalheCla(), 'brasao': b}});
          await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: ClaEditar(api: ClaApi(api), clanId: 'c1'))), tela: tela);
          await t.pump(const Duration(milliseconds: 200));
          expect(find.byKey(ValueKey('brasao_$b')).hitTestable(), findsOneWidget, reason: '$tela $b');
          expect(t.takeException(), isNull, reason: '$tela $b');
          await t.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('brasão novo mostra a imagem', (t) async {
      await montar(t, const Scaffold(body: Center(child: BrasaoClan(brasao: 'lobo'))));
      expect(t.takeException(), isNull);
      expect(find.byType(Image), findsOneWidget);
    });

  });

  group('tema dos clãs', () {
    testWidgets('botão principal e secundário: texto achável, tocam, e desabilitam sem ação ou ocupados', (t) async {
      var n = 0;
      await montar(t, Scaffold(body: Column(children: [ClaBotao('Buscar clãs', aoPressionar: () => n++), ClaBotao('Criar meu clã', secundario: true, aoPressionar: () => n += 10), const ClaBotao('Parado', aoPressionar: null)])));
      await t.tap(find.text('Buscar clãs'));
      await t.tap(find.text('Criar meu clã'));
      await t.tap(find.text('Parado'));
      expect(n, 11);
      await montar(t, Scaffold(body: ClaBotao('Enviando', ocupado: true, aoPressionar: () => n++)));
      await t.tap(find.byType(FilledButton));
      expect(n, 11);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('painel em destaque tem brilho dourado; o comum, azul neon', (t) async {
      BoxDecoration dec(Finder f) => (t.widget<Container>(find.descendant(of: f, matching: find.byType(Container)).first)).decoration! as BoxDecoration;
      await montar(t, const Scaffold(body: Column(children: [ClaPainel(key: ValueKey('a'), destaque: true, child: Text('a')), ClaPainel(key: ValueKey('b'), child: Text('b'))])));
      expect(dec(find.byKey(const ValueKey('a'))).boxShadow!.first.color.withValues(alpha: 1), ClaCores.ouro);
      expect(dec(find.byKey(const ValueKey('b'))).boxShadow!.first.color.withValues(alpha: 1), ClaCores.neon);
    });
  });

  group('perfil, cartão e ranking com arte', () {
    testWidgets('início com clã: topo com pontos de guerra, online agora', (t) async {
      final api = ApiFalsa({
        'GET /clas/meu': (_) => {'cla': detalheCla(), 'convites': []},
      });
      await montar(t, ClaInicio(api: api), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.descendant(of: find.byKey(const Key('cla_pontos')), matching: find.text('130 / 300')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('cla_online')), matching: find.text('2 online')), findsOneWidget);
      expect(find.text('NÍVEL 2'), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('início com clã: topo traz o salão do castelo, também em 320 px com fonte 1,3×', (t) async {
      final api = ApiFalsa({'GET /clas/meu': (_) => {'cla': detalheCla(), 'convites': []}, 'GET /clas/c1/nao-lidas': (_) => {'chat': 0, 'privadas': {}}});
      await montar(t, MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: ClaInicio(api: api)), tela: const Size(320, 568));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/cla/guerra_salao.webp'), findsOneWidget);
    });

  });

  group('brasão na criação, edição e busca', () {
    Future<List<Map<String, dynamic>>> criarCom(WidgetTester t, {String? tocar}) async {
      final api = ApiFalsa({'POST /clas': (c) => {'clan_id': 'cNovo', 'nome': 'X', 'sigla': 'XXX'}, 'GET /clas/cNovo': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': []}});
      await montar(t, ClaCriar(cla: ClaApi(api)), tela: const Size(390, 2300));
      await t.enterText(find.byKey(const Key('cr_nome')), 'Lobos');
      await t.enterText(find.byKey(const Key('cr_sigla')), 'lbo');
      if (tocar != null) await t.tap(find.byKey(ValueKey('brasao_$tocar')));
            await t.tap(find.byKey(const Key('cr_criar')));
      await t.pump(const Duration(milliseconds: 200));
      return [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas') api.corpos[i]!];
    }

    testWidgets('criação: oferece os brasões com arte e envia o escolhido', (t) async {
      final posts = await criarCom(t, tocar: 'estrela_manha');
      expect(posts.single['brasao'], 'estrela_manha');
    });

    testWidgets('criação: sem escolher, o clã nasce com o primeiro da lista (Martelo)', (t) async {
      final posts = await criarCom(t);
      expect(posts.single['brasao'], 'martelo');
    });

    testWidgets('criação: símbolos em outra aba, entrada aberta ou com aprovação, limite de letras', (t) async {
      final api = ApiFalsa({'POST /clas': (c) => {'clan_id': 'cNovo'}});
      await montar(t, ClaCriar(cla: ClaApi(api)), tela: const Size(390, 844));
      expect(find.textContaining('axa'), findsNothing);                      // criar é grátis
      expect(find.text('NOME DO CLÃ'), findsWidgets);
      expect(find.byKey(const ValueKey('brasao_raio')), findsNothing);
      await t.tap(find.byKey(const Key('cr_simbolos')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('brasao_raio')));
      await t.enterText(find.byKey(const Key('cr_nome')), 'Um nome de clã comprido demais');
      await t.enterText(find.byKey(const Key('cr_sigla')), 'abcdef');
      await t.enterText(find.byKey(const Key('cr_lema')), 'Caçamos juntos');
      await t.pump();
      expect(find.text('24/24'), findsOneWidget);
      expect(find.text('14/60'), findsOneWidget);
      expect((t.widget(find.byKey(const Key('cr_previa_nome'))) as Text).data, 'UM NOME DE CLÃ COMPRIDO');   // a prévia acompanha o que se escreve
      expect(find.text('ABCD'), findsOneWidget);
      expect(find.text('Raio'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('cr_aprovacao')));
      await t.tap(find.byKey(const Key('cr_aprovacao')));
      await t.tap(find.byKey(const Key('cr_criar')));
      await t.pump(const Duration(milliseconds: 200));
      final c = api.corpos[api.chamadas.indexOf('POST /clas')]!;
      expect([c['brasao'], c['publico'], c['aprovacao_manual'], c['sigla'], c['lema']], ['raio', false, true, 'abcd', 'Caçamos juntos']);
      expect(t.takeException(), isNull);
    });

    testWidgets('edição de clã antigo ("escudo"): nenhum brasão novo vem marcado e salvar sem tocar mantém o antigo', (t) async {
      final h = t.ensureSemantics();   // sem isso o rótulo "selecionado" nem existe e a checagem passaria vazia
      final api = ApiFalsa({'GET /clas/c1': (_) => {...detalheCla(), 'brasao': 'escudo'}, 'POST /clas/c1/editar': (_) => {'ok': true}});
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2300));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      expect(find.byKey(const ValueKey('brasao_martelo')), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.selected == true && (w.properties.label ?? '').startsWith('Brasão')), findsNothing);
      await t.tap(find.text('SALVAR ALTERAÇÕES'));
      await t.pump(const Duration(milliseconds: 200));
      final i = api.chamadas.indexOf('POST /clas/c1/editar');
      expect(api.corpos[i]!['brasao'], 'escudo');
      h.dispose();
    });

    testWidgets('edição: tocar num brasão o marca como selecionado para o leitor de tela', (t) async {
      final h = t.ensureSemantics();
      final api = ApiFalsa({'GET /clas/c1': (_) => {...detalheCla(), 'brasao': 'escudo'}});
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2300));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byKey(const Key('cr_simbolos')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('brasao_raio')));
      await t.pump();
      expect(t.getSemantics(find.bySemanticsLabel('Brasão raio, Raio')), isSemantics(isSelected: true, isButton: true));
      h.dispose();
    });

  });

  group('telas estreitas com fonte grande (320 px, 1,3×)', () {
    Widget grande(Widget w) => Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: w));

    testWidgets('criação não estoura em celular pequeno, deitado, tablet e com o teclado aberto (o texto não se perde)', (t) async {
      for (final tela in [const Size(320, 568), const Size(844, 390), const Size(1280, 900)]) {
        final api = ApiFalsa({'POST /clas': (_) => throw ApiErro('Já existe um clã com esse nome.')});
        await montar(t, grande(ClaCriar(cla: ClaApi(api))), tela: tela);
        await t.ensureVisible(find.byKey(const Key('cr_desc')));
        await t.pump();
        await t.tap(find.byKey(const Key('cr_desc')));
        await t.enterText(find.byKey(const Key('cr_desc')), 'Clã de quem gosta de operar junto. ' * 8);
        t.view.viewInsets = const FakeViewPadding(bottom: 200);
        await t.pump();
        expect(t.testTextInput.isVisible, isTrue, reason: '$tela: o teclado continua aberto');
        t.view.resetViewInsets();
        await t.pump();
        expect((t.widget(find.byKey(const Key('cr_desc'))) as TextField).controller!.text.length, greaterThan(270));
        await t.tap(find.byKey(const Key('cr_criar')));
        await t.pump(const Duration(milliseconds: 100));
        expect(find.text('Já existe um clã com esse nome.'), findsOneWidget);
        expect(t.takeException(), isNull, reason: '$tela');
        await t.pumpWidget(const SizedBox());
      }
    });
  });

  group('tela do clã (3 abas, bate-papo aberto)', () {
    Map<String, dynamic> msg(String id, String de, String texto) => {'id': id, 'de': de, 'texto': texto, 'removida': false, 'em': '2026-03-01T10:00:0${id.length}.000Z'};
    ApiFalsa servidor({String cargo = 'lider', Map<String, dynamic>? guerra, Map<String, dynamic>? viva}) => ApiFalsa({
          'GET /clas/meu': (_) => {'cla': detalheCla(cargo: cargo), 'convites': [], 'eu': 'ana@x'},
          'GET /clas/c1/nao-lidas': (_) => {'chat': 0, 'privadas': {}},
          'GET /clas/c1/chat': (_) => {'itens': [msg('m1', 'bia@x', 'bora guerra sábado?'), msg('m22', 'ana@x', 'fechado')], 'cursor': '2026-03-01T10:00:03.000Z', 'tem_mais_antigas': false, 'proximo_ms': 5000},
          'GET /clas/c1/guerra-viva': (_) => viva ?? {'guerra': {'estado': 'encerrada', 'agora': '2026-03-04T12:00:00.000Z', 'fim': '2026-03-03T03:00:00.000Z'}},
        });

    testWidgets('topo, 3 abas e o bate-papo aberto na própria tela; sem mural, privadas nem ranking', (t) async {
      await montar(t, ClaInicio(api: servidor()), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      expect(find.text('LOBOS DO MERCADO'), findsWidgets);
      for (final aba in ['BATE-PAPO', 'GUERRA', 'MEMBROS']) {
        expect(find.text(aba), findsOneWidget, reason: aba);
      }
      expect(find.text('3'), findsOneWidget);                   // quantos membros
      expect(find.text('AO VIVO'), findsNothing);
      expect(find.text('bora guerra sábado?'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Escreva uma mensagem'), findsOneWidget);
      for (final saiu in ['Mural de avisos', 'Mensagens privadas', 'Ranking de Clãs', 'Chat do clã', 'Reserva']) {
        expect(find.text(saiu), findsNothing, reason: saiu);
      }
    });

    testWidgets('minha mensagem fica à direita, sem nome; a dos outros à esquerda, com nome e cargo', (t) async {
      await montar(t, ClaInicio(api: servidor()), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getTopRight(find.text('fechado')).dx, greaterThan(340));
      expect(t.getTopLeft(find.text('bora guerra sábado?')).dx, lessThan(100));
      expect(find.text('bia'), findsOneWidget);
      expect(find.text('GESTOR'), findsOneWidget);
      expect(find.text('ana'), findsNothing);
    });

    testWidgets('o bate-papo ocupa a maior parte da tela; com o teclado aberto o topo encolhe e o campo continua à vista', (t) async {
      await montar(t, ClaInicio(api: servidor()), tela: const Size(390, 844));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getSize(find.byType(ClaChat)).height, greaterThan(844 * .66));
      t.view.viewInsets = const FakeViewPadding(bottom: 330);
      addTearDown(t.view.resetViewInsets);
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('cla_pontos')), findsNothing);
      expect(t.getBottomLeft(find.byType(TextField)).dy, lessThan(844 - 330));
      expect(t.getSize(find.byType(ClaChat)).height, greaterThan(300));
    });

    testWidgets('etiqueta AO VIVO só com a guerra no ar', (t) async {
      await montar(t, ClaInicio(api: servidor(viva: {'guerra': {'estado': 'ao_vivo', 'agora': '2026-03-07T12:00:00.000Z', 'fim': '2026-03-09T03:00:00.000Z'}})), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('AO VIVO'), findsOneWidget);
    });

    testWidgets('trocar de aba não perde o texto escrito e o bate-papo escondido não consulta o servidor', (t) async {
      final api = servidor();
      api.rotas['GET /clas/c1'] = (_) => detalheCla();
      api.rotas['GET /clas/c1/historico'] = (_) => {'itens': []};
      await montar(t, ClaInicio(api: api), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byType(TextField), 'rascunho');
      await t.tap(find.byKey(const Key('cla_aba_membros')));
      await t.pump(const Duration(milliseconds: 200));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byType(ClaMembros), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);                // sem segunda barra de título
      expect(find.text('LÍDER'), findsOneWidget);
      final antes = api.quantas('GET /clas/c1/chat');
      await t.pump(const Duration(seconds: 12));
      expect(api.quantas('GET /clas/c1/chat'), antes);
      await t.tap(find.byKey(const Key('cla_aba_papo')));
      await t.pump(const Duration(milliseconds: 200));
      expect((t.widget(find.byType(TextField)) as TextField).controller!.text, 'rascunho');
      await t.pump(const Duration(seconds: 6));
      expect(api.quantas('GET /clas/c1/chat'), greaterThan(antes));
    });

    testWidgets('⚙: cada cargo vê só o que pode fazer; os cargos do clã, todos veem', (t) async {
      const gestao = ['Recrutar', 'Moderação', 'Editar clã', 'Aviso para o clã'];
      for (final (cargo, pode) in [('lider', gestao), ('oficial', ['Recrutar', 'Moderação']), ('veterano', ['Recrutar']), ('membro', <String>[])]) {
        await montar(t, ClaInicio(api: servidor(cargo: cargo)), tela: const Size(390, 900));
        await t.pump(const Duration(milliseconds: 200));
        await t.tap(find.byTooltip('Gestão do clã'));
        await t.pumpAndSettle();
        expect(find.text('Cargos do clã'), findsOneWidget);
        expect(find.text('Votações'), findsNothing);
        for (final item in gestao) {
          expect(find.text(item), pode.contains(item) ? findsOneWidget : findsNothing, reason: '$cargo: $item');
        }
        await t.tapAt(const Offset(10, 880));   // fecha o menu
        await t.pumpAndSettle();
      }
    });

    testWidgets('sem estouro nas 3 abas: 320 px com fonte 1,3×, celular deitado e tablet (conversa no centro)', (t) async {
      for (final (tela, fonte) in [(const Size(320, 568), 1.3), (const Size(844, 390), 1.0), (const Size(1280, 900), 1.0)]) {
        final api = servidor();
        api.rotas['GET /clas/c1'] = (_) => detalheCla();
        api.rotas['GET /clas/c1/historico'] = (_) => {'itens': []};
        await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(fonte)), child: ClaInicio(api: api))), tela: tela);
        await t.pump(const Duration(milliseconds: 200));
        for (final aba in ['papo', 'guerra', 'membros']) {
          await t.tap(find.byKey(Key('cla_aba_$aba')));
          await t.pump(const Duration(milliseconds: 200));
          expect(t.takeException(), isNull, reason: '$tela $aba');
        }
        if (tela.width > 1000) {
          await t.tap(find.byKey(const Key('cla_aba_papo')));
          await t.pump(const Duration(milliseconds: 200));
          expect(t.getTopLeft(find.byType(TextField)).dx, greaterThan(360));
          expect(t.getTopRight(find.byType(TextField)).dx, lessThan(920));
        }
      }
    });
  });

  group('aviso para o clã (só o líder)', () {
    ApiFalsa servidor(String cargo) => ApiFalsa({
          'GET /clas/meu': (_) => {'cla': detalheCla(cargo: cargo), 'convites': [], 'eu': 'ana@x'},
          'GET /clas/c1/chat': (_) => {'itens': [], 'cursor': 'x', 'tem_mais_antigas': false, 'proximo_ms': 5000},
          'GET /clas/c1/guerra-viva': (_) => {'guerra': {'estado': 'encerrada', 'agora': '2026-03-04T12:00:00.000Z', 'fim': '2026-03-03T03:00:00.000Z'}},
        });

    testWidgets('gestor vê o ⚙, mas sem "Aviso para o clã"', (t) async {
      await montar(t, ClaInicio(api: servidor('oficial')), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle();
      expect(find.text('Moderação'), findsOneWidget);
      expect(find.text('Aviso para o clã'), findsNothing);
    });

    testWidgets('líder: o menu abre a tela de aviso com o clã dele', (t) async {
      await montar(t, ClaInicio(api: servidor('lider')), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle();
      await t.tap(find.text('Aviso para o clã'));
      await t.pumpAndSettle();
      expect(find.byType(ClaAviso), findsOneWidget);
      expect(find.text('Chega para todos os 3 membros'), findsOneWidget);
    });
  });

  group('tela do clã com o kit de arte', () {
    bool arte(String nome) => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/cla/$nome.webp').evaluate().isNotEmpty;
    ApiFalsa servidor() => ApiFalsa({
          'GET /clas/meu': (_) => {'cla': detalheCla(), 'convites': [], 'eu': 'ana@x'},
          'GET /clas/c1/chat': (_) => {'itens': [], 'cursor': 'x', 'tem_mais_antigas': false, 'proximo_ms': 5000},
          'GET /clas/c1/guerra-viva': (_) => {'guerra': {'estado': 'encerrada', 'agora': '2026-03-04T12:00:00.000Z', 'fim': '2026-03-03T03:00:00.000Z'}},
        });

    testWidgets('salão no topo, desenho em cada aba e o brasão do clã', (t) async {
      await montar(t, ClaInicio(api: servidor()), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      for (final a in ['guerra_salao', 'aba_papo', 'aba_guerra', 'aba_membros', 'brasao_lobo']) {
        expect(arte(a), isTrue, reason: a);
      }
    });

    testWidgets('celular de 320 px com fonte 1,3× e tablet: sem estouro', (t) async {
      await montar(t, MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: ClaInicio(api: servidor())), tela: const Size(320, 640));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      await montar(t, ClaInicio(api: servidor()), tela: const Size(1280, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
    });
  });
}
