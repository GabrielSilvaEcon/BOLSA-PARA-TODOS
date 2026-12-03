import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cabecalho.dart';
import 'package:tickerhunters/mensagens.dart';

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
      await t.tap(find.text('Conversas'));
      await t.pumpAndSettle();
      expect(find.text('Bia'), findsOneWidget);
      expect(find.text('PETR4 bateu R\$ 40'), findsNothing);
      await t.tap(find.text('Sistema'));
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
      await t.tap(find.byTooltip('Enviar'));
      await t.pump();
      expect(api.quantas('POST /mensagens/enviar'), 0);
      await t.enterText(find.byType(TextField), 'oi Bia');
      await t.tap(find.byTooltip('Enviar'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('muitas mensagens'), findsOneWidget);
      expect(find.text('oi Bia'), findsOneWidget);                 // o texto fica
      falhar = false;
      await t.tap(find.byTooltip('Enviar'));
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

    testWidgets('escolhe um amigo e envia para ele', (t) async {
      final api = ApiFalsa(rotas(cargo: 'membro'));
      await montar(t, EscreverTela(api: api));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Todo o clã'), findsNothing);                 // membro comum não manda aviso
      await t.tap(find.text('Caio'));
      await t.enterText(find.byType(TextField), 'bora X1?');
      await t.tap(find.text('Enviar'));
      await t.pump(const Duration(milliseconds: 100));
      final i = api.chamadas.indexOf('POST /mensagens/enviar');
      expect(api.corpos[i]!['para'], 'h2');
      expect(api.corpos[i]!['texto'], 'bora X1?');
    });

    testWidgets('líder vê "Todo o clã" e o aviso vai para a rota do clã', (t) async {
      final api = ApiFalsa(rotas(cargo: 'lider'));
      await montar(t, EscreverTela(api: api));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text('Todo o clã'));
      await t.enterText(find.byType(TextField), 'Guerra sábado 20h');
      await t.tap(find.text('Enviar'));
      await t.pump(const Duration(milliseconds: 100));
      final i = api.chamadas.indexOf('POST /clas/c1/aviso');
      expect(i, greaterThanOrEqualTo(0));
      expect(api.corpos[i]!['texto'], 'Guerra sábado 20h');
      expect(api.quantas('POST /mensagens/enviar'), 0);
    });

    testWidgets('aberto já para o clã (pelo ⚙ do líder): destino fixo em "Todo o clã"', (t) async {
      final api = ApiFalsa(rotas(cargo: 'lider'));
      await montar(t, EscreverTela(api: api, paraCla: 'c1'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Para: Todo o clã'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Reunião');
      await t.tap(find.text('Enviar'));
      await t.pump(const Duration(milliseconds: 100));
      expect(api.quantas('POST /clas/c1/aviso'), 1);
    });
  });

  group('sino', () {
    Map<String, dynamic> eu(int alertas) => {'alertas': alertas, 'nivel': {'nivel': 3, 'pct': .5}, 'moedas': 10, 'trofeus': 77};

    testWidgets('número do sino = alertas + mensagens; abre a tela de Mensagens', (t) async {
      final api = ApiFalsa({'GET /eu': (_) => eu(2), 'GET /mensagens/contagem': (_) => {'n': 3}, 'GET /mensagens': (_) => caixaFalsa()});
      await montar(t, Scaffold(body: Cabecalho(api: api)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('5'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Mensagens'));
      await t.pumpAndSettle();
      expect(find.byType(MensagensTela), findsOneWidget);
    });

    testWidgets('o sino é um envelope (Mensagens) com o número em cima', (t) async {
      final api = ApiFalsa({'GET /eu': (_) => eu(2), 'GET /mensagens/contagem': (_) => {'n': 1}});
      await montar(t, Scaffold(body: Cabecalho(api: api)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byIcon(Icons.mail_rounded), findsOneWidget);
      expect(find.byIcon(Icons.notifications_rounded), findsNothing);
    });

    testWidgets('servidor antigo (sem contagem): o sino mostra só os alertas', (t) async {
      final api = ApiFalsa({'GET /eu': (_) => eu(2), 'GET /mensagens/contagem': (_) => throw ApiErro('Not Found')});
      await montar(t, Scaffold(body: Cabecalho(api: api)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('2'), findsOneWidget);
    });
  });

  group('ícones por tipo', () {
    bool temIcone(String tipo) => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/notif/$tipo.webp').evaluate().isNotEmpty;

    testWidgets('conversa, aviso e cada alerta mostram o ícone do seu tipo', (t) async {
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
      for (final tipo in ['mensagem', 'cla', 'ranking', 'amizade', 'alerta']) {
        expect(temIcone(tipo), isTrue, reason: tipo);
      }
    });
  });
}
