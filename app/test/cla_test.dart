import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_arte.dart';
import 'package:tickerhunters/cla/cla_chat_controle.dart';
import 'package:tickerhunters/cla/cla_editar.dart';
import 'package:tickerhunters/cla/cla_ranking.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';
import 'package:tickerhunters/cla/cla_social.dart';
import 'package:tickerhunters/cla/cla_tema.dart';
import 'package:tickerhunters/mensagens.dart';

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

Future<void> montar(WidgetTester t, Widget w, {Size tela = const Size(390, 844)}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(MaterialApp(home: KeyedSubtree(key: UniqueKey(), child: w)));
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
    testWidgets('início sem clã: convites, buscar e criar; sem estourar em tela pequena', (t) async {
      final api = ApiFalsa({
        'GET /clas/meu': (_) => {'cla': null, 'convites': [{'clan_id': 'c9', 'nome': 'Águias', 'sigla': 'AGL', 'de': 'x@x', 'deposito_minimo': 30000, 'expira_em': '2026-03-10T10:00:00.000Z'}]},
      });
      await montar(t, ClaInicio(api: api), tela: const Size(360, 640));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.text('Entre para um clã'), findsOneWidget);
      expect(find.text('Buscar clãs'), findsOneWidget);
      expect(find.text('Criar meu clã'), findsOneWidget);
      await t.dragUntilVisible(find.text('Convites recebidos'.toUpperCase()), find.byType(ListView), const Offset(0, -200));   // o banner ficou mais alto: a seção de convites está abaixo da dobra
      expect(find.text('Convites recebidos'.toUpperCase()), findsOneWidget);
      expect(find.text('Águias [AGL]'), findsOneWidget);
      expect(find.textContaining('Convite expira'), findsOneWidget);
    });

    testWidgets('início: erro do servidor mostra "Tentar de novo" e recarrega', (t) async {
      var falha = true;
      final api = ApiFalsa({'GET /clas/meu': (_) => falha ? throw ApiErro('Servidor indisponível') : {'cla': null, 'convites': []}});
      await montar(t, ClaInicio(api: api));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Servidor indisponível'), findsOneWidget);
      falha = false;
      await t.tap(find.text('Tentar de novo'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Entre para um clã'), findsOneWidget);
    });

    testWidgets('busca: pagina, espera parar de digitar e mostra vazio', (t) async {
      var pedidos = <String>[];
      final api = ApiFalsa({
        'GET /clas': (_) => {'itens': [{'id': 'c1', 'nome': 'Lobos', 'sigla': 'LBO', 'lema': 'x', 'brasao': 'lobo', 'publico': 1, 'nivel': 3, 'membros': 12, 'posicao': 1}], 'tem_mais': true},
      });
      await montar(t, ClaBusca(api: api, cla: ClaApi(api)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('LOBOS'), findsOneWidget);
      expect(find.text('Carregar mais'), findsOneWidget);
      pedidos = List.of(api.chamadas);
      await t.enterText(find.byType(TextField), 'l');
      await t.enterText(find.byType(TextField), 'lo');
      await t.enterText(find.byType(TextField), 'lob');
      await t.pump(const Duration(milliseconds: 600));
      expect(api.chamadas.length - pedidos.length, 1); // 3 toques no teclado, 1 só consulta
      expect(api.chamadas.last, contains('busca=lob'));
    });

    testWidgets('busca sem resultados', (t) async {
      final api = ApiFalsa({'GET /clas': (_) => {'itens': [], 'tem_mais': false}});
      await montar(t, ClaBusca(api: api, cla: ClaApi(api)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Nenhum clã encontrado.'), findsOneWidget);
    });

    testWidgets('criar clã envia a mesma chave se tocar de novo e mostra o erro do servidor', (t) async {
      var n = 0;
      final api = ApiFalsa({'POST /clas': (c) => n++ == 0 ? throw ApiErro('Já existe um clã com esse nome.') : {'clan_id': 'cNovo', 'nome': 'X', 'sigla': 'XXX'}, 'GET /clas/cNovo': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': []}});
      await montar(t, ClaCriar(api: api, cla: ClaApi(api)), tela: const Size(390, 2300));
      await t.enterText(find.widgetWithText(TextField, 'Nome do clã'), 'Lobos');
      await t.enterText(find.widgetWithText(TextField, 'Sigla (2 a 4 letras)'), 'lbo');
      await t.ensureVisible(find.widgetWithText(FilledButton, 'Criar clã'));
      await t.tap(find.widgetWithText(FilledButton, 'Criar clã'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Já existe um clã com esse nome.'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Criar clã'));
      await t.pump(const Duration(milliseconds: 200));
      final posts = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas') api.corpos[i]!];
      expect(posts.length, 2);
      expect(posts[0]['chave'], posts[1]['chave']); // retry = mesma operação: o servidor não cria dois clãs nem cobra duas vezes
      expect(posts[0].containsKey('deposito'), isFalse);        // criar clã não leva mais depósito
      expect(posts[0]['nome'], 'Lobos');
    });

    testWidgets('perfil de quem não é membro: entrar não leva depósito e repete a mesma chave', (t) async {
      var tentativa = 0;
      final api = ApiFalsa({
        'GET /clas/c1': (_) => detalheCla(cargo: null),
        'POST /clas/c1/entrar': (c) => tentativa++ == 0 ? throw ApiErro('Saldo insuficiente na Carteira.') : {'clan_id': 'c1', 'cargo': 'membro'},
        'POST /clas/c1/solicitar': (_) => {'ok': true},
      });
      await montar(t, ClaPerfil(api: api, clanId: 'c1', cla: ClaApi(api)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Lobos do Mercado [LBM]'), findsOneWidget);
      expect(find.text('Entrar no clã'), findsOneWidget);
      expect(find.text('Sair do clã'), findsNothing);
      expect(find.text('O histórico é visível só para membros.'), findsOneWidget);
      await t.tap(find.text('Entrar no clã'));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('Saldo insuficiente na Carteira.'), findsOneWidget);
      api.rotas['GET /clas/c1'] = (_) => detalheCla();
      api.rotas['GET /clas/c1/historico'] = (_) => {'itens': []};
      await t.pump(const Duration(seconds: 5));
      await t.tap(find.text('Entrar no clã'));
      await t.pump(const Duration(milliseconds: 300));
      final posts = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/entrar') api.corpos[i]!];
      expect(posts.length, 2);
      expect(posts[0]['chave'], posts[1]['chave']);
      expect(posts[0].containsKey('deposito'), isFalse);
    });

    testWidgets('perfil de membro: lista com cargo e online; líder vê ações de cargo, expulsão só abre votação', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': [{'tipo': 'entrou', 'email': 'caio@x', 'criado_em': '2026-03-02T10:00:00.000Z', 'detalhe': {}}]}, 'POST /clas/c1/expulsao': (_) => {'votacao_id': 'v1'}});
      await montar(t, ClaPerfil(api: api, clanId: 'c1', cla: ClaApi(api)), tela: const Size(390, 1000));   // o cabeçalho com bandeira ficou mais alto: o histórico precisa caber na tela do teste
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('Membros (3)'.toUpperCase()), findsOneWidget);
      expect(find.text('OFICIAL'), findsOneWidget);
      expect(find.text('Sair do clã'), findsOneWidget);
      expect(find.text('Entrou no clã'), findsOneWidget);
      expect(find.byIcon(Icons.gavel_rounded), findsNWidgets(2)); // não aparece para o próprio líder
      expect(find.byTooltip('Abrir votação de expulsão'), findsNWidgets(2));
    });

    testWidgets('mural: fixadas primeiro; só quem pode vê o botão de publicar', (t) async {
      final api = ApiFalsa({'GET /clas/c1/mural': (_) => {'fixadas': [{'id': 'f1', 'autor': 'ana@x', 'titulo': 'Regras', 'texto': 'Respeite todos', 'tipo': 'aviso', 'fixado': 1, 'criado_em': '2026-03-01T10:00:00.000Z'}], 'itens': [{'id': 'p1', 'autor': 'bia@x', 'titulo': '', 'texto': 'Guerra no sábado', 'tipo': 'comunicado', 'fixado': 0, 'criado_em': '2026-03-05T10:00:00.000Z'}], 'tem_mais': false}});
      await montar(t, ClaMural(api: ClaApi(api), clanId: 'c1', pode: true));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('Regras'), findsOneWidget);
      expect(find.byIcon(Icons.push_pin), findsOneWidget);
      expect(find.text('Guerra no sábado'), findsOneWidget);
      expect(find.byIcon(Icons.add_circle_outline), findsOneWidget);
      await montar(t, ClaMural(api: ClaApi(api), clanId: 'c1', pode: false));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byIcon(Icons.add_circle_outline), findsNothing);
    });

    testWidgets('moderação: só o trecho denunciado e decisão com envio ao servidor', (t) async {
      final api = ApiFalsa({
        'GET /clas/c1/moderacao': (_) => {'itens': [{'id': 'd1', 'alvo_email': 'caio@x', 'mensagem_id': 'm1', 'autor': 'bia@x', 'motivo': 'ofensa', 'trecho': 'texto ofensivo', 'criado_em': '2026-03-05T10:00:00.000Z'}]},
        'POST /clas/c1/moderacao/d1': (_) => {'ok': true},
      });
      await montar(t, ClaModeracao(api: ClaApi(api), clanId: 'c1'));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('"texto ofensivo"'), findsOneWidget);
      api.rotas['GET /clas/c1/moderacao'] = (_) => {'itens': []};
      await t.tap(find.text('Silenciar 24 h'));
      await t.pump(const Duration(milliseconds: 200));
      final i = api.chamadas.indexOf('POST /clas/c1/moderacao/d1');
      expect(api.corpos[i], {'decisao': 'silenciar', 'horas': 24});
      expect(find.text('Nenhuma denúncia aberta.'), findsOneWidget);
    });

    testWidgets('votações: sucessão de liderança e expulsão com votos', (t) async {
      final api = ApiFalsa({
        'GET /clas/c1/votacoes': (_) => {'itens': [{'id': 'v1', 'alvo_email': 'caio@x', 'motivo': 'Abuso no chat', 'estado': 'votando', 'defesa_ate': '2026-03-03T10:00:00.000Z', 'encerra_em': '2026-03-05T10:00:00.000Z', 'elegiveis': 3, 'sim': 0, 'nao': 0, 'defesa_texto': 'Foi sem querer'}]},
        'GET /clas/c1/sucessao': (_) => {'aberta': {'id': 's1', 'candidatos': ['bia@x', 'caio@x'], 'encerra_em': '2026-03-05T10:00:00.000Z', 'inativo_dias': 31}},
        'POST /clas/c1/expulsao/v1/votar': (b) => {'ok': true, 'estado': 'votando'},
      });
      await montar(t, ClaVotacoes(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', nomes: const {'bia@x': 'Bia', 'caio@x': 'Caio'}));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('inativo há 31 dias'), findsOneWidget);
      expect(find.text('Defesa: Foi sem querer'), findsOneWidget);
      await t.tap(find.text('Expulsar'));
      await t.pump(const Duration(milliseconds: 200));
      final i = api.chamadas.indexOf('POST /clas/c1/expulsao/v1/votar');
      expect(api.corpos[i], {'voto': 'sim'});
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

    testWidgets('conversa privada e chat sem trocas não consultam as propostas', (t) async {
      final api = ApiFalsa({'GET /clas/c1/chat': (_) => resp([])});
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(seconds: 31));
      expect(api.quantas('GET /clas/c1/trocas'), 0);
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
      await t.tap(find.text('Denunciar'));
      await t.pump(const Duration(milliseconds: 200));
      final i = api.chamadas.indexOf('POST /clas/c1/denunciar');
      expect(api.corpos[i]!['mensagem_id'], '2');
    });

    testWidgets('moderador vê remover/silenciar; membro comum não', (t) async {
      final api = ApiFalsa({'GET /clas/c1/chat': (_) => resp([msg('2', 'caio@x', 'normal', '2026-03-01T10:00:09.000Z')])});
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', moderador: true));
      await t.pump(const Duration(milliseconds: 100));
      await t.longPress(find.text('normal'));
      await t.pumpAndSettle();
      expect(find.text('Remover mensagem'), findsOneWidget);
      expect(find.text('Silenciar autor por 24 h'), findsOneWidget);
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x'));
      await t.pump(const Duration(milliseconds: 100));
      await t.longPress(find.text('normal'));
      await t.pumpAndSettle();
      expect(find.text('Remover mensagem'), findsNothing);
      expect(find.text('Denunciar'), findsOneWidget);
    });

    testWidgets('conversa privada usa as rotas privadas (nunca o chat geral)', (t) async {
      final api = ApiFalsa({'GET /clas/c1/privadas/bia%40x': (_) => resp([msg('1', 'bia@x', 'psiu', '2026-03-01T10:00:00.000Z')])});
      await montar(t, ClaChat(api: ClaApi(api), clanId: 'c1', eu: 'ana@x', com: 'bia@x', titulo: 'Bia'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('psiu'), findsOneWidget);
      expect(api.chamadas.every((c) => c.contains('/privadas/')), true);
    });
  });

  group('ranking de clãs', () {
    testWidgets('ranking competitivo: posição, divisão e destaque do meu clã; vazio', (t) async {
      final api = ApiFalsa({'GET /clas/ranking/temporada': (_) => {'temporada': '2026-03', 'itens': [{'posicao': 1, 'clan_id': 'c2', 'nome': 'Águias', 'sigla': 'AGL', 'nivel': 4, 'pontos': 18, 'vitorias': 6, 'empates': 0, 'derrotas': 1, 'divisao': 'Ouro'}, {'posicao': 2, 'clan_id': 'c1', 'nome': 'Lobos', 'sigla': 'LBO', 'nivel': 2, 'pontos': 7, 'vitorias': 2, 'empates': 1, 'derrotas': 2, 'divisao': 'Prata'}]}});
      await montar(t, ClaRanking(api: api, cla: ClaApi(api), meuClan: 'c1'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Águias [AGL]'), findsOneWidget);
      expect(find.text('Ouro'), findsWidgets);   // selo (e a aba, quando visível)
      expect(find.text('Minha Posição'), findsOneWidget);
      expect(find.text('2V 1E 2D · Nv 2'), findsOneWidget);
      final vazio = ApiFalsa({'GET /clas/ranking/temporada': (_) => {'temporada': '2026-03', 'itens': []}});
      await montar(t, ClaRanking(api: vazio, cla: ClaApi(vazio)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Nenhum clã pontuou'), findsOneWidget);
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
      expect(caminhoBandeira('touro'), 'assets/cla/bandeira_touro.webp');
      expect(caminhoBandeira('xyz'), isNull);
      expect(caminhoBandeira('martelo'), isNull); // desenhada na cor do brasão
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

    testWidgets('escolher um brasão novo muda a seleção e o nome; o antigo do clã continua à mão', (t) async {
      String? novo;
      await montar(t, Scaffold(body: SingleChildScrollView(child: EscolhaBrasao(atual: 'lobo', original: 'lobo', aoEscolher: (b) => novo = b))), tela: const Size(390, 1500));
      expect(find.byKey(const ValueKey('brasao_lobo')), findsOneWidget);
      expect(find.byKey(const ValueKey('brasao_touro')), findsNothing);
      await t.tap(find.byKey(const ValueKey('brasao_oco')));
      expect(novo, 'oco');
      await montar(t, Scaffold(body: SingleChildScrollView(child: EscolhaBrasao(atual: 'oco', aoEscolher: (_) {}))), tela: const Size(320, 1500));
      expect(find.text('Escolhido: Ombro-Cabeça-Ombro'), findsOneWidget);
      expect(find.byKey(const ValueKey('brasao_lobo')), findsNothing);
      expect(t.takeException(), isNull);
      await montar(t, const Scaffold(body: Center(child: BandeiraClan(brasao: 'martelo'))));
      expect(find.byType(BrasaoClan), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('brasão novo mostra a imagem', (t) async {
      await montar(t, const Scaffold(body: Center(child: BrasaoClan(brasao: 'lobo'))));
      expect(t.takeException(), isNull);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('bandeira: imagem com arte; sem arte, cartão com o brasão', (t) async {
      await montar(t, const Scaffold(body: Center(child: BandeiraClan(brasao: 'touro'))));
      expect(find.byType(Image), findsOneWidget);
      await montar(t, const Scaffold(body: Center(child: BandeiraClan(brasao: 'xyz'))));
      expect(t.takeException(), isNull);
      expect(find.byType(BrasaoClan), findsOneWidget);
    });
  });

  group('medalha de ranking', () {
    testWidgets('posições 1 a 6 usam a arte', (t) async {
      for (final n in [1, 2, 6]) {
        await montar(t, Scaffold(body: Center(child: MedalhaRank(posicao: n))));
        expect(t.takeException(), isNull, reason: 'posição $n');
        expect(find.byType(Image), findsOneWidget, reason: 'posição $n');
      }
    });

    testWidgets('fora de 1–6 (0, negativa, 7, 150) mostra hexágono com o número, sem exceção', (t) async {
      for (final n in [7, 150, 0, -3]) {
        await montar(t, Scaffold(body: Center(child: MedalhaRank(posicao: n))));
        expect(t.takeException(), isNull, reason: 'posição $n');
        expect(find.byType(Image), findsNothing, reason: 'posição $n');
        expect(find.text('$n'), findsOneWidget, reason: 'posição $n');
      }
    });

    testWidgets('leitor de tela fala "1º lugar"', (t) async {
      final h = t.ensureSemantics();
      await montar(t, const Scaffold(body: Center(child: MedalhaRank(posicao: 1))));
      expect(find.bySemanticsLabel('1º lugar'), findsOneWidget);
      h.dispose();
    });

    testWidgets('em tela de 320 px e fonte 1,3×, o número de 3 dígitos cabe', (t) async {
      await montar(t, const MediaQuery(data: MediaQueryData(textScaler: TextScaler.linear(1.3)), child: Scaffold(body: Center(child: MedalhaRank(posicao: 100)))), tela: const Size(320, 568));
      expect(t.takeException(), isNull);
    });
  });

  group('tema dos clãs', () {
    testWidgets('banner: cabe em 320 px com fonte 1,3×, e sem a imagem usa a reserva', (t) async {
      for (final img in ['assets/cla/urso_muralha.webp', 'assets/cla/nao_existe.webp']) {
        await montar(t, MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: Scaffold(body: ClaBanner(imagem: img, child: const Text('Entre para um clã')))), tela: const Size(320, 568));
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull, reason: img);
        expect(find.text('Entre para um clã'), findsOneWidget);
      }
    });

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

  group('tela inicial sem clã (visual novo)', () {
    List<Map<String, dynamic>> itens(int n) => [for (var i = 1; i <= n; i++) {'id': 'c$i', 'posicao': i, 'nome': 'Clã $i', 'sigla': 'C$i', 'lema': 'Lema $i', 'brasao': 'lobo', 'publico': 1, 'nivel': 2, 'membros': 5, 'pontos_guerra': 100 - i}];
    // a lista da tela inicial vem da busca "Mais fortes" (tem dados mesmo antes de algum clã pontuar na temporada)
    Map<String, Rota> rotas(Rota busca) => {'GET /clas/meu': (_) => {'cla': null, 'convites': []}, 'GET /clas': busca};

    testWidgets('prévia: até 5 clãs com medalha, mais o atalho do ranking completo', (t) async {
      await montar(t, ClaInicio(api: ApiFalsa(rotas((_) => {'temporada': 'T1', 'itens': itens(6), 'tem_mais': true}))), tela: const Size(360, 1900));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.byType(MedalhaRank), findsNWidgets(5));
      expect(find.text('CLÃ 1'), findsOneWidget);
      expect(find.text('CLÃ 6'), findsNothing);
      expect(find.text('Entrar'), findsNWidgets(5));
      expect(find.text('Ver ranking completo'), findsOneWidget);
    });

    testWidgets('ranking vazio: sem medalhas, botões de buscar e criar seguem lá', (t) async {
      await montar(t, ClaInicio(api: ApiFalsa(rotas((_) => {'itens': [], 'tem_mais': false}))));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(MedalhaRank), findsNothing);
      expect(find.text('Buscar clãs'), findsOneWidget);
      expect(find.text('Criar meu clã'), findsOneWidget);
    });

    testWidgets('ranking com erro não derruba a tela nem mostra "Tentar de novo"', (t) async {
      await montar(t, ClaInicio(api: ApiFalsa(rotas((_) => throw ApiErro('fora do ar')))));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.text('Entre para um clã'), findsOneWidget);
      expect(find.text('Tentar de novo'), findsNothing);
    });

    testWidgets('320 px com fonte 1,3× e 5 clãs: sem estouro', (t) async {
      await montar(t, MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: ClaInicio(api: ApiFalsa(rotas((_) => {'itens': itens(5), 'tem_mais': false})))), tela: const Size(320, 568));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
    });

    testWidgets('os botões continuam abrindo a busca e a criação', (t) async {
      await montar(t, ClaInicio(api: ApiFalsa(rotas((_) => {'itens': [], 'tem_mais': false}))), tela: const Size(360, 900));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text('Buscar clãs'));
      await t.pumpAndSettle();
      expect(find.byType(ClaBusca), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await t.pumpAndSettle();
      await t.tap(find.text('Criar meu clã'));
      await t.pumpAndSettle();
      expect(find.byType(ClaCriar), findsOneWidget);
    });
  });

  group('perfil, cartão e ranking com arte', () {
    testWidgets('perfil do clã mostra bandeira e brasão grandes', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': []}});
      await montar(t, ClaPerfil(api: api, clanId: 'c1', cla: ClaApi(api)), tela: const Size(360, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      expect(find.byType(BandeiraClan), findsOneWidget);
      expect(find.byType(BrasaoClan), findsWidgets);
    });

    testWidgets('início com clã: topo com pontos de guerra, online agora', (t) async {
      final api = ApiFalsa({
        'GET /clas/meu': (_) => {'cla': detalheCla(), 'convites': []},
      });
      await montar(t, ClaInicio(api: api), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.descendant(of: find.byKey(const Key('cla_pontos')), matching: find.text('130 pontos')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('cla_online')), matching: find.text('2 online')), findsOneWidget);
      expect(find.text('NÍVEL 2'), findsOneWidget);
      expect(find.text('130 / 300'), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('início com clã: topo traz o salão do castelo, também em 320 px com fonte 1,3×', (t) async {
      final api = ApiFalsa({'GET /clas/meu': (_) => {'cla': detalheCla(), 'convites': []}, 'GET /clas/c1/nao-lidas': (_) => {'chat': 0, 'privadas': {}}});
      await montar(t, MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: ClaInicio(api: api)), tela: const Size(320, 568));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/cla/casa_salao.webp'), findsOneWidget);
    });

    testWidgets('ranking: medalhas com arte de 1 a 6 e hexágono do 7º em diante', (t) async {
      final itens = [for (var i = 1; i <= 8; i++) {'posicao': i, 'clan_id': 'c$i', 'nome': 'Clã $i', 'sigla': 'C$i', 'nivel': 1, 'pontos': 50 - i, 'vitorias': 1, 'empates': 0, 'derrotas': 0, 'divisao': 'Ouro'}];
      final api = ApiFalsa({'GET /clas/ranking/temporada': (_) => {'temporada': 'T1', 'itens': itens}});
      await montar(t, ClaRanking(api: api, cla: ClaApi(api), meuClan: 'c3'), tela: const Size(360, 1000));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.byType(MedalhaRank), findsNWidgets(8));
      expect(find.descendant(of: find.byType(MedalhaRank), matching: find.byType(Image)), findsNWidgets(6));
      expect(find.descendant(of: find.byType(MedalhaRank).at(6), matching: find.text('7')), findsOneWidget);
      expect(find.descendant(of: find.byType(MedalhaRank).at(7), matching: find.text('8')), findsOneWidget);
    });
  });

  group('brasão na criação, edição e busca', () {
    Future<List<Map<String, dynamic>>> criarCom(WidgetTester t, {String? tocar}) async {
      final api = ApiFalsa({'POST /clas': (c) => {'clan_id': 'cNovo', 'nome': 'X', 'sigla': 'XXX'}, 'GET /clas/cNovo': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': []}});
      await montar(t, ClaCriar(api: api, cla: ClaApi(api)), tela: const Size(390, 2300));
      await t.enterText(find.widgetWithText(TextField, 'Nome do clã'), 'Lobos');
      await t.enterText(find.widgetWithText(TextField, 'Sigla (2 a 4 letras)'), 'lbo');
      if (tocar != null) await t.tap(find.byKey(ValueKey('brasao_$tocar')));
      await t.ensureVisible(find.widgetWithText(FilledButton, 'Criar clã'));
      await t.tap(find.widgetWithText(FilledButton, 'Criar clã'));
      await t.pump(const Duration(milliseconds: 200));
      return [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas') api.corpos[i]!];
    }

    testWidgets('criação: oferece os brasões com arte e envia o escolhido', (t) async {
      final posts = await criarCom(t, tocar: 'oco');
      expect(posts.single['brasao'], 'oco');
    });

    testWidgets('criação: sem escolher, o clã nasce com o primeiro da lista (Martelo)', (t) async {
      final posts = await criarCom(t);
      expect(posts.single['brasao'], 'martelo');
    });

    testWidgets('edição de clã antigo ("escudo"): nenhum brasão novo vem marcado e salvar sem tocar mantém o antigo', (t) async {
      final h = t.ensureSemantics();   // sem isso o rótulo "selecionado" nem existe e a checagem passaria vazia
      final api = ApiFalsa({'GET /clas/c1': (_) => {...detalheCla(), 'brasao': 'escudo'}, 'POST /clas/c1/editar': (_) => {'ok': true}});
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2300));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      for (final b in brasoes) {
        expect(find.byKey(ValueKey('brasao_$b')), findsOneWidget, reason: b);
        expect(find.bySemanticsLabel(RegExp('Brasão $b, .*selecionado')), findsNothing);
      }
      await t.ensureVisible(find.widgetWithText(FilledButton, 'Salvar alterações'));
      await t.tap(find.widgetWithText(FilledButton, 'Salvar alterações'));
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
      await t.tap(find.byKey(const ValueKey('brasao_raio')));
      await t.pump();
      expect(find.bySemanticsLabel(RegExp('Brasão raio, Raio, selecionado')), findsOneWidget);
      h.dispose();
    });

    testWidgets('busca: resultado sem brasão monta a reserva, com brasão mostra a arte', (t) async {
      final api = ApiFalsa({'GET /clas': (_) => {'itens': [
            {'id': 'c1', 'nome': 'Lobos', 'sigla': 'LBO', 'lema': 'x', 'brasao': 'lobo', 'publico': 1, 'nivel': 3, 'membros': 12, 'posicao': 1},
            {'id': 'c2', 'nome': 'Sem Brasão', 'sigla': 'SEM', 'lema': 'y', 'publico': 1, 'nivel': 1, 'membros': 2, 'posicao': 2},
          ], 'tem_mais': false}});
      await montar(t, ClaBusca(api: api, cla: ClaApi(api)), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
      expect(find.text('LOBOS'), findsOneWidget);
      expect(find.text('SEM BRASÃO'), findsOneWidget);
      expect(find.descendant(of: find.byType(BrasaoClan), matching: find.byType(Image)), findsOneWidget);   // só o clã com brasão tem arte
    });
  });

  group('telas estreitas com fonte grande (320 px, 1,3×)', () {
    Widget grande(Widget w) => MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: w);

    testWidgets('ranking com 8 clãs e nomes longos não estoura', (t) async {
      final itens = [for (var i = 1; i <= 8; i++) {'posicao': i * 20, 'clan_id': 'c$i', 'nome': 'Clã com um nome bem comprido $i', 'sigla': 'C$i', 'nivel': 12, 'pontos': 1234, 'vitorias': 10, 'empates': 2, 'derrotas': 3, 'divisao': 'Ouro'}];   // a fonte de teste (Ahem) é ~2× mais larga que a real: valores curtos para o teste medir o layout, não a fonte
      final api = ApiFalsa({'GET /clas/ranking/temporada': (_) => {'temporada': 'T1', 'itens': itens}});
      await montar(t, grande(ClaRanking(api: api, cla: ClaApi(api), meuClan: 'c2')), tela: const Size(320, 568));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
    });

    testWidgets('perfil com bandeira e brasão não estoura', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': []}});
      await montar(t, grande(ClaPerfil(api: api, clanId: 'c1', cla: ClaApi(api))), tela: const Size(320, 568));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
    });

    testWidgets('criação com os 8 brasões não estoura', (t) async {
      final api = ApiFalsa({});
      await montar(t, grande(ClaCriar(api: api, cla: ClaApi(api))), tela: const Size(320, 568));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
    });
  });

  group('banner em telas largas (tablet)', () {
    testWidgets('celular: arte em cima (~150 px); tablet: faixa horizontal com o texto à esquerda e o urso à direita', (t) async {
      await montar(t, const Scaffold(body: SingleChildScrollView(child: ClaBanner(child: Text('x')))), tela: const Size(360, 800));
      expect(t.getSize(find.byType(Image).first).height, inInclusiveRange(150, 180));
      await montar(t, const Scaffold(body: SingleChildScrollView(child: ClaBanner(child: Text('x')))), tela: const Size(1280, 900));
      expect(t.takeException(), isNull);
      final img = t.getRect(find.byType(Image).first);
      expect(img.height, inInclusiveRange(220, 320));
      expect(img.left, greaterThan(400));                                   // a arte fica à direita
      expect(t.getTopLeft(find.text('x')).dx, lessThan(img.left));          // o texto fica à esquerda dela
    });
  });

  group('busca com o visual da referência', () {
    List<Map<String, dynamic>> clas(int n) => [for (var i = 1; i <= n; i++) {'id': 'c$i', 'nome': 'Clã número $i', 'sigla': 'C$i', 'lema': 'Lema $i', 'brasao': brasoes[(i - 1) % brasoes.length], 'publico': i == 2 ? 0 : 1, 'nivel': 3, 'membros': 10 + i, 'pontos_guerra': 2000 - i * 10, 'posicao': i}];
    ApiFalsa servidor(int n) => ApiFalsa({'GET /clas': (_) => {'itens': clas(n), 'tem_mais': false}});

    testWidgets('cartão: medalha de posição, nome em caixa alta, lema, membros, pontos e botão Entrar', (t) async {
      final api = servidor(3);
      await montar(t, ClaBusca(api: api, cla: ClaApi(api)), tela: const Size(390, 1000));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.byType(MedalhaRank), findsNWidgets(3));
      expect(find.text('CLÃ NÚMERO 1'), findsOneWidget);
      expect(find.text('Lema 1'), findsOneWidget);
      expect(find.text('11/20'), findsOneWidget);
      expect(find.text('1990'), findsOneWidget);
      expect(find.text('Entrar'), findsNWidgets(3));
      expect(find.text('PRIVADO'), findsOneWidget);   // só o clã 2 é privado
    });

    testWidgets('tocar em Entrar abre o perfil do clã', (t) async {
      final api = servidor(1);
      await montar(t, ClaBusca(api: api, cla: ClaApi(api)), tela: const Size(390, 1000));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text('Entrar'));
      await t.pumpAndSettle();
      expect(find.byType(ClaPerfil), findsOneWidget);
    });

    testWidgets('os filtros trocam a ordem na consulta', (t) async {
      final api = servidor(2);
      await montar(t, ClaBusca(api: api, cla: ClaApi(api)), tela: const Size(800, 1000));   // a fonte de teste é ~2× mais larga: a 3ª pílula só é construída em tela maior
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text('Mais cheios'));
      await t.pump(const Duration(milliseconds: 100));
      expect(api.chamadas.last, contains('ordem=membros'));
      await t.tap(find.text('A–Z'));
      await t.pump(const Duration(milliseconds: 100));
      expect(api.chamadas.last, contains('ordem=nome'));
    });

    testWidgets('celular de 320 px com fonte 1,3× e tablet de 1280 px: sem estouro', (t) async {
      for (final tela in const [Size(320, 568), Size(1280, 900)]) {
        final api = servidor(3);
        await montar(t, MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: ClaBusca(api: api, cla: ClaApi(api))), tela: tela);
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull, reason: '$tela');
        expect(find.text('Entrar'), findsWidgets, reason: '$tela');
      }
    });
  });

  group('ranking completo inclui clãs que ainda não pontuaram', () {
    Map<String, dynamic> busca(String id, String nome) => {'id': id, 'nome': nome, 'sigla': id.toUpperCase(), 'lema': '', 'brasao': 'lobo', 'publico': 1, 'nivel': 1, 'membros': 3, 'pontos_guerra': 0, 'posicao': 1};

    testWidgets('temporada vazia: lista os clãs existentes com "Sem pontos", sem a mensagem de vazio', (t) async {
      final api = ApiFalsa({
        'GET /clas/ranking/temporada': (_) => {'temporada': 'T1', 'itens': []},
        'GET /clas': (_) => {'itens': [busca('aa', 'Alfa'), busca('bb', 'Beta')], 'tem_mais': false},
      });
      await montar(t, ClaRanking(api: api, cla: ClaApi(api)), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.text('Alfa [AA]'), findsOneWidget);
      expect(find.text('Beta [BB]'), findsOneWidget);
      expect(find.text('Sem pontos'), findsNWidgets(2));
      expect(find.textContaining('Nenhum clã pontuou'), findsNothing);
    });

    testWidgets('quem pontuou vem primeiro; os demais seguem depois, sem repetir', (t) async {
      final api = ApiFalsa({
        'GET /clas/ranking/temporada': (_) => {'temporada': 'T1', 'itens': [{'posicao': 1, 'clan_id': 'aa', 'nome': 'Alfa', 'sigla': 'AA', 'nivel': 2, 'pontos': 9, 'vitorias': 3, 'empates': 0, 'derrotas': 0, 'divisao': 'Ouro'}]},
        'GET /clas': (_) => {'itens': [busca('aa', 'Alfa'), busca('bb', 'Beta')], 'tem_mais': false},
      });
      await montar(t, ClaRanking(api: api, cla: ClaApi(api)), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Alfa [AA]'), findsOneWidget);
      expect(find.text('Ouro'), findsWidgets);
      expect(find.text('Sem pontos'), findsOneWidget);
      expect(t.getTopLeft(find.text('Alfa [AA]')).dy, lessThan(t.getTopLeft(find.text('Beta [BB]')).dy));
      expect(find.descendant(of: find.byType(MedalhaRank).at(1), matching: find.byType(Image)), findsOneWidget);   // Beta é o 2º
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
      expect(find.text('OFICIAL'), findsOneWidget);
      expect(find.text('ana'), findsNothing);
    });

    testWidgets('o bate-papo ocupa a maior parte da tela; com o teclado aberto o topo encolhe e o campo continua à vista', (t) async {
      await montar(t, ClaInicio(api: servidor()), tela: const Size(390, 844));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getSize(find.byType(ClaChat)).height, greaterThan(844 * .6));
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
      expect(find.byType(ClaPerfil), findsOneWidget);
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

    testWidgets('⚙: gestão só para líder/oficial; Votações para todos', (t) async {
      const gestao = ['Recrutamento', 'Moderação', 'Editar clã', 'Aviso para o clã'];
      for (final cargo in ['lider', 'membro']) {
        await montar(t, ClaInicio(api: servidor(cargo: cargo)), tela: const Size(390, 900));
        await t.pump(const Duration(milliseconds: 200));
        await t.tap(find.byTooltip('Gestão do clã'));
        await t.pumpAndSettle();
        expect(find.text('Votações'), findsOneWidget);
        for (final item in gestao) {
          expect(find.text(item), cargo == 'lider' ? findsOneWidget : findsNothing, reason: '$cargo: $item');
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

    testWidgets('oficial vê o ⚙, mas sem "Aviso para o clã"', (t) async {
      await montar(t, ClaInicio(api: servidor('oficial')), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle();
      expect(find.text('Moderação'), findsOneWidget);
      expect(find.text('Aviso para o clã'), findsNothing);
    });

    testWidgets('líder: "Aviso para o clã" abre o Escrever já para o clã todo', (t) async {
      await montar(t, ClaInicio(api: servidor('lider')), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle();
      await t.tap(find.text('Aviso para o clã'));
      await t.pumpAndSettle();
      expect(find.byType(EscreverTela), findsOneWidget);
      expect(find.text('Para: Todo o clã'), findsOneWidget);
    });
  });

  group('visual das referências (painéis com arte e Perfil)', () {
    bool temArte(String nome) => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/cla/$nome.webp').evaluate().isNotEmpty;
    testWidgets('painel com arte mostra a imagem de cada lado; sem arte ou com arquivo inexistente não quebra', (t) async {
      await montar(t, const Scaffold(body: Column(children: [
        ClaPainel(arte: 'ref_moedas_reserva', child: Text('a')),
        ClaPainel(arteEsq: 'ref_lateral_esq', arte: 'ref_lateral_dir', child: Text('b')),
        ClaPainel(arte: 'nao_existe', child: Text('c')),
        ClaPainel(child: Text('d')),
      ])), tela: const Size(390, 900));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.byType(Image), findsNWidgets(4));       // 1 + 2 + 1 (a inexistente tenta carregar e cai na reserva)
      for (final x in ['a', 'b', 'c', 'd']) {
        expect(find.text(x), findsOneWidget);
      }
    });

    testWidgets('tela com castelo no topo e botão com ícone e seta', (t) async {
      var n = 0;
      await montar(t, ClaTela(titulo: 'Reserva do Clã', arteTopo: 'ref_castelo_reserva', child: ClaBotao('Resgate parcial', icone: const Icon(Icons.inventory_2_rounded), seta: true, aoPressionar: () => n++)));
      await t.pump(const Duration(milliseconds: 100));
      expect(temArte('ref_castelo_reserva'), isTrue);
      expect(find.byIcon(Icons.inventory_2_rounded), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      await t.tap(find.text('Resgate parcial'));
      expect(n, 1);
    });

    testWidgets('Perfil: laterais do cartão com castelo e tocha, e o urso no histórico com um só registro', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': [{'tipo': 'criou', 'email': 'ana@x', 'criado_em': '2026-03-02T10:00:00.000Z', 'detalhe': {}}]}});
      await montar(t, ClaPerfil(api: api, clanId: 'c1', cla: ClaApi(api)), tela: const Size(390, 1300));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      for (final a in ['ref_lateral_esq', 'ref_lateral_dir', 'ref_urso_cla']) {
        expect(temArte(a), isTrue, reason: a);
      }
      expect(find.text('Clã criado'), findsOneWidget);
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
      for (final a in ['casa_salao', 'aba_papo', 'aba_guerra', 'aba_membros', 'brasao_lobo']) {
        expect(arte(a), isTrue, reason: a);
      }
    });

    testWidgets('perfil: "Sair do clã" com ícone de porta', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(), 'GET /clas/c1/historico': (_) => {'itens': []}});
      await montar(t, ClaPerfil(api: api, clanId: 'c1', cla: ClaApi(api)), tela: const Size(390, 1300));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('Sair do clã'), findsOneWidget);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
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
