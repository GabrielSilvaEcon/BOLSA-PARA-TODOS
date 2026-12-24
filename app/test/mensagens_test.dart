import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cabecalho.dart';
import 'package:tickerhunters/cla/cla_aviso.dart';
import 'package:tickerhunters/mensagens.dart';
import 'package:tickerhunters/social.dart';

import 'cla_test.dart' show ApiFalsa, Rota, montar;

const _em = '2026-03-01T10:00:00.000Z';

Map<String, dynamic> caixaFalsa() => {
      'conversas': [
        {'com_h': 'h1', 'nome': 'Bia', 'ultima': 'bora jogar?', 'em': _em, 'nao_lidas': 2},
      ],
      'avisos': [
        {'id': 'a1', 'clan': 'Lobos', 'titulo': 'Aviso do líder', 'texto': 'Guerra sábado 20h', 'em': _em, 'novo': true},
      ],
      'sistema': [
        {'id': 'n1', 'titulo': 'PETR4 bateu R\$ 40', 'texto': 'alerta de preço', 'quando': _em, 'lida': false},
      ],
    };

Map<String, dynamic> conversaFalsa() => {
      'itens': [
        {'id': 'm1', 'meu': false, 'texto': 'bora jogar?', 'em': _em, 'lida': true},
        {'id': 'm2', 'meu': true, 'texto': 'bora!', 'em': _em, 'lida': true},
      ],
      'tem_mais': false,
    };

void main() {
  group('caixa de Mensagens', () {
    testWidgets('Tudo mostra conversa, aviso e alerta; cada aba mostra só o seu tipo', (t) async {
      final api = ApiFalsa({'GET /mensagens': (_) => caixaFalsa()});
      await montar(t, MensagensTela(api: api), tela: const Size(900, 844));   // a fonte de teste é ~2× mais larga: as 4 abas só cabem em tela larga
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.text('Bia'), findsOneWidget);
      expect(find.text('Guerra sábado 20h'), findsOneWidget);
      expect(find.text('PETR4 bateu R\$ 40'), findsOneWidget);
      await t.tap(find.text('CONVERSAS'));
      await t.pumpAndSettle();
      expect(find.text('Bia'), findsOneWidget);
      expect(find.text('PETR4 bateu R\$ 40'), findsNothing);
      await t.tap(find.text('SISTEMA'));
      await t.pumpAndSettle();
      expect(find.text('PETR4 bateu R\$ 40'), findsOneWidget);
      expect(find.text('Bia'), findsNothing);
    });

    testWidgets('tocar no alerta marca como lido; tocar no aviso marca os avisos como vistos', (t) async {
      final api = ApiFalsa({
        'GET /mensagens': (_) => caixaFalsa(),
        'POST /alertas/lidas': (_) => {'ok': true},
        'POST /mensagens/avisos/vistos': (_) => {'ok': true},
      });
      await montar(t, MensagensTela(api: api));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text('PETR4 bateu R\$ 40'));
      await t.pump(const Duration(milliseconds: 100));
      expect(api.quantas('POST /alertas/lidas'), 1);
      expect(api.corpos[api.chamadas.indexOf('POST /alertas/lidas')], {'ids': ['n1']});
      expect(find.text('ANTERIORES'), findsOneWidget);               // deixou de ser nova
      expect(find.text('alerta de preço'), findsNWidgets(2));       // sem destino: abre o texto inteiro
      await t.tap(find.text('FECHAR'));
      await t.pumpAndSettle();
      await t.tap(find.text('Guerra sábado 20h'));
      await t.pumpAndSettle();
      expect(api.quantas('POST /mensagens/avisos/vistos'), 1);
    });

    testWidgets('tocar na conversa abre as mensagens com o amigo', (t) async {
      final api = ApiFalsa({'GET /mensagens': (_) => caixaFalsa(), 'GET /mensagens/conversa/h1': (_) => conversaFalsa()});
      await montar(t, MensagensTela(api: api));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text('Bia'));
      await t.pumpAndSettle();
      expect(find.byType(ConversaTela), findsOneWidget);
      expect(find.text('bora!'), findsOneWidget);
    });

    testWidgets('novas em cima, quantas faltam em cada aba, "Você:" na minha resposta e pedido de amizade abre os Amigos', (t) async {
      final caixa = caixaFalsa();
      (caixa['conversas'] as List).add({'com_h': 'h2', 'nome': 'Caio', 'ultima': 'valeu!', 'em': '2026-03-02T10:00:00.000Z', 'nao_lidas': 0, 'minha': true});
      (caixa['sistema'] as List).add(<String, Object>{'id': 'n9', 'titulo': 'tiagob3 quer ser seu amigo no TickerHunters', 'texto': 'Toque para responder', 'quando': _em, 'lida': true, 'pagina': 'jogos-amigos'});
      final api = ApiFalsa({'GET /mensagens': (_) => caixa, 'GET /social': (_) => {'amigos': []}});
      await montar(t, MensagensTela(api: api), tela: const Size(900, 1600));
      await t.pump(const Duration(milliseconds: 100));
      double y(String x) => t.getTopLeft(find.text(x)).dy;
      expect(y('NOVAS') < y('Bia') && y('Bia') < y('ANTERIORES') && y('ANTERIORES') < y('Caio'), isTrue);
      expect(find.text('Você: valeu!'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('selo_conversas')), matching: find.text('2')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('selo_avisos')), matching: find.text('1')), findsOneWidget);
      await t.tap(find.text('Toque para responder'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(SocialTela), findsOneWidget);
      expect(api.quantas('POST /alertas/lidas'), 0);                 // já estava lida
      await t.pumpWidget(const SizedBox());
    });

    test('hora curta: hoje, ontem, outro dia e outro ano', () {
      final agora = DateTime(2026, 3, 8, 0, 5);
      expect(quandoCurto(DateTime(2026, 3, 8, 0, 1).toIso8601String(), agora: agora), '00:01');
      expect(quandoCurto(DateTime(2026, 3, 7, 23, 59).toIso8601String(), agora: agora), 'ontem');
      expect(quandoCurto(DateTime(2026, 3, 6, 12).toIso8601String(), agora: agora), '06/03');
      expect(quandoCurto(DateTime(2025, 12, 31, 12).toIso8601String(), agora: agora), '31/12/25');
      expect(quandoCurto(null), '');
    });

    testWidgets('servidor antigo (sem /mensagens): mostra os alertas e avisa que mensagens não estão disponíveis', (t) async {
      final api = ApiFalsa({
        'GET /mensagens': (_) => throw ApiErro('Not Found'),
        'GET /alertas': (_) => {'itens': caixaFalsa()['sistema']},
      });
      await montar(t, MensagensTela(api: api));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      expect(find.text('PETR4 bateu R\$ 40'), findsOneWidget);
      expect(find.textContaining('ainda não estão disponíveis'), findsOneWidget);
    });

    testWidgets('celular de 320 px com fonte 1,3×: sem estouro', (t) async {
      final api = ApiFalsa({'GET /mensagens': (_) => caixaFalsa()});
      await montar(t, MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: MensagensTela(api: api)), tela: const Size(320, 568));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
    });
  });

  group('conversa', () {
    testWidgets('enviar usa a mesma chave se der erro e tocar de novo; com sucesso limpa o campo; texto vazio não envia', (t) async {
      var falhar = true;
      final api = ApiFalsa({
        'GET /mensagens/conversa/h1': (_) => conversaFalsa(),
        'POST /mensagens/enviar': (_) => falhar ? throw ApiErro('Você mandou muitas mensagens') : {'id': 'm3', 'replay': false},
      });
      await montar(t, ConversaTela(api: api, com: 'h1', nome: 'Bia'));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(const Key('chat_enviar')));
      await t.pump();
      expect(api.quantas('POST /mensagens/enviar'), 0);
      await t.enterText(find.byType(TextField), 'oi Bia');
      await t.tap(find.byKey(const Key('chat_enviar')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('muitas mensagens'), findsOneWidget);
      expect(find.text('oi Bia'), findsOneWidget);                 // o texto fica
      falhar = false;
      await t.tap(find.byKey(const Key('chat_enviar')));
      await t.pump(const Duration(milliseconds: 100));
      final envios = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /mensagens/enviar') api.corpos[i]!];
      expect(envios.length, 2);
      expect(envios[0]['chave'], envios[1]['chave']);
      expect(envios[0]['para'], 'h1');
      expect(find.text('oi Bia'), findsNothing);
      await t.pumpWidget(const SizedBox());                        // fecha a tela: o timer de consulta para
    });
  });

  group('escrever', () {
    Map<String, Rota> rotas({String? cargo}) => {
          'GET /social': (_) => {'amigos': [{'h': 'h1', 'nome': 'Bia', 'usuario': 'bia'}, {'h': 'h2', 'nome': 'Caio', 'usuario': 'caio'}]},
          'GET /clas/meu': (_) => {'cla': cargo == null ? null : {'id': 'c1', 'nome': 'Lobos', 'meu_cargo': cargo}, 'convites': []},
          'POST /mensagens/enviar': (_) => {'id': 'm9', 'replay': false},
          'POST /clas/c1/aviso': (_) => {'id': 'p1'},
        };

    testWidgets('escolher o amigo abre a conversa com ele', (t) async {
      final api = ApiFalsa({...rotas(cargo: 'membro'), 'GET /mensagens/conversa/h2': (_) => conversaFalsa()});
      await montar(t, NovaMensagem(api: api));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Aviso para o clã'), findsNothing);           // membro comum não manda aviso
      await t.tap(find.text('Caio'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(ConversaTela), findsOneWidget);
      await t.enterText(find.byType(TextField), 'bora X1?');
      await t.tap(find.byKey(const Key('chat_enviar')));
      await t.pump(const Duration(milliseconds: 100));
      final i = api.chamadas.indexOf('POST /mensagens/enviar');
      expect(api.corpos[i]!['para'], 'h2');
      expect(api.corpos[i]!['texto'], 'bora X1?');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('líder encontra o aviso para o clã; se os amigos falharem dá para tentar de novo', (t) async {
      final api = ApiFalsa({...rotas(cargo: 'lider'), 'GET /social': (_) => throw ApiErro('sem conexão')});
      await montar(t, NovaMensagem(api: api));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('TENTAR DE NOVO'), findsOneWidget);
      await t.tap(find.text('Aviso para o clã'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(ClaAviso), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('cabeçalho', () {
    testWidgets('é o mesmo topo da tela inicial: nome, nível, clã, moedas, mensagens e engrenagem', (t) async {
      final api = ApiFalsa({'GET /eu': (_) => {'perfil': {'usuario': 'Hunter'}, 'nivel': {'nivel': 3, 'pct': .5}, 'moedas': 1234}, 'GET /trade/saldo': (_) => {'saldo': 85296}});
      claDoTopo.value = 'Touros';
      mensagensDoTopo.value = 2;
      addTearDown(() => (claDoTopo.value = null, mensagensDoTopo.value = 0));
      final toques = <String>[];
      await montar(t, Scaffold(body: Column(children: [Cabecalho(api: api, aoTocar: toques.add)])));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(TopoJogador), findsOneWidget);
      for (final s in ['Hunter', 'Nível 3', 'Touros', '1.234', '85.296']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(find.byKey(const Key('home_mensagens_aviso')), findsOneWidget);
      for (final k in ['home_avatar', 'home_ts', 'home_tc', 'home_mensagens', 'home_config']) {
        await t.tap(find.byKey(Key(k)));
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(toques, ['perfil', 'carteira', 'loja', 'mensagens', 'config']);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('ícones por tipo', () {
    bool temIcone(String tipo) => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/notif/$tipo.webp').evaluate().isNotEmpty;

    testWidgets('aviso e cada alerta mostram o ícone do seu tipo; a conversa mostra o rosto', (t) async {
      final caixa = caixaFalsa();
      caixa['sistema'] = <Map<String, dynamic>>[
        ...(caixa['sistema'] as List).cast<Map<String, dynamic>>(),
        {'id': 'n2', 'titulo': 'Você é o 1º do ranking geral', 'texto': 'x', 'quando': _em, 'lida': true},
        {'id': 'n3', 'titulo': 'GABRIEL aceitou sua solicitação de amizade', 'texto': 'x', 'quando': _em, 'lida': true},
        {'id': 'n4', 'titulo': 'Volatilidade da carteira elevada: 45,9% ao ano', 'texto': 'x', 'quando': _em, 'lida': true},
      ];
      final api = ApiFalsa({'GET /mensagens': (_) => caixa});
      await montar(t, MensagensTela(api: api), tela: const Size(900, 1400));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      for (final tipo in ['cla', 'ranking', 'amizade', 'alerta']) {
        expect(temIcone(tipo), isTrue, reason: tipo);
      }
    });
  });
}
