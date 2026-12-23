import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_aviso.dart';
import 'package:tickerhunters/cla/cla_editar.dart';
import 'package:tickerhunters/cla/cla_guerra_viva.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';
import 'package:tickerhunters/cla/cla_social.dart';

import 'cla_test.dart' show ApiFalsa, detalheCla, montar;

void main() {
  group('edição do clã', () {
    testWidgets('líder: campos preenchidos, salva só com o que o servidor aceita e mostra o erro dele', (t) async {
      var tentativa = 0;
      final api = ApiFalsa({
        'GET /clas/c1': (_) => {...detalheCla(), 'regras': {'aprovacao_manual': true}},
        'POST /clas/c1/editar': (c) => tentativa++ == 0 ? throw ApiErro('Já existe um clã com esse nome.') : {'ok': true},
      });
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2300));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.widgetWithText(TextField, 'Caçamos juntos'), findsOneWidget);
      expect((t.widget(find.widgetWithText(TextField, 'Clã de teste')) as TextField).controller!.text, 'Clã de teste');
      await t.enterText(find.widgetWithText(TextField, 'Caçamos juntos'), 'Novo lema');
      expect((t.widget(find.byKey(const Key('cr_previa_nome'))) as Text).data, 'LOBOS DO MERCADO');
      expect(find.byKey(const Key('cr_nome')), findsNothing);                // nome e sigla não mudam aqui
      expect(find.byKey(const ValueKey('brasao_lobo')), findsOneWidget);     // o brasão antigo que o clã já usa continua na fila
      await t.tap(find.byKey(const ValueKey('brasao_foguete')));
      await t.tap(find.byKey(const Key('cr_aberto')));
      await t.pump();
      await t.tap(find.text('SALVAR ALTERAÇÕES'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Já existe um clã'), findsOneWidget); // mensagem do servidor, como veio
      await t.tap(find.text('SALVAR ALTERAÇÕES'));
      await t.pump(const Duration(milliseconds: 300));
      final corpos = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/editar') api.corpos[i]!];
      expect(corpos.length, 2);
      expect(corpos[1], {'lema': 'Novo lema', 'descricao': 'Clã de teste', 'brasao': 'foguete', 'publico': true, 'aprovacao_manual': false});
    });

    testWidgets('quem não é líder vê o bloqueio e nenhum botão de salvar', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(cargo: 'oficial')});
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Só o líder pode editar o clã.'), findsOneWidget);
      expect(find.text('SALVAR ALTERAÇÕES'), findsNothing);
    });

    testWidgets('erro de carregamento permite tentar de novo', (t) async {
      var falha = true;
      final api = ApiFalsa({'GET /clas/c1': (_) => falha ? throw ApiErro('sem rede') : detalheCla()});
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2300));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('sem rede'), findsOneWidget);
      falha = false;
      await t.tap(find.text('Tentar de novo'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('SALVAR ALTERAÇÕES'), findsOneWidget);
    });

  });

  group('aviso para o clã', () {
    final avisos = [
      {'id': 'a1', 'clan': 'Lobos do Mercado', 'titulo': 'Aviso do líder', 'texto': 'Parabéns pelo 3º lugar na guerra!\nVamos por mais.', 'em': '2026-03-08T21:10:00Z', 'novo': false},
      {'id': 'a2', 'clan': 'Lobos do Mercado', 'titulo': 'Aviso do líder', 'texto': 'Bem-vindos, novos membros!', 'em': '2026-03-02T09:45:00Z', 'novo': true},
    ];

    testWidgets('mostra como vai chegar, guarda o texto se falhar e só repete a chave do mesmo texto', (t) async {
      var falhas = 2;
      final api = ApiFalsa({'GET /mensagens': (_) => {'avisos': avisos}, 'POST /clas/c1/aviso': (_) => falhas-- > 0 ? throw ApiErro('sem rede') : {'id': 'p1'}});
      await montar(t, ClaAviso(api: api, cla: detalheCla(membros: 18)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Chega para todos os 18 membros'), findsOneWidget);
      expect(find.text('0/1000'), findsOneWidget);
      await t.tap(find.byKey(const Key('av_enviar')), warnIfMissed: false);
      expect(api.quantas('POST /clas/c1/aviso'), 0);                        // vazio não envia
      await t.enterText(find.byKey(const Key('av_texto')), 'Guerra sábado!\nEntrem cedo.');
      await t.pump();
      expect((t.widget(find.byKey(const Key('av_previa'))) as Text).data, 'Guerra sábado! Entrem cedo.');
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byKey(const Key('av_enviar')));
        await t.pump(const Duration(milliseconds: 100));
        expect(find.text('sem rede'), findsOneWidget);
      }
      await t.enterText(find.byKey(const Key('av_texto')), 'Guerra sábado, 9h!');
      await t.pump();
      await t.tap(find.byKey(const Key('av_enviar')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Aviso enviado para o clã.'), findsOneWidget);
      final c = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/aviso') api.corpos[i]!];
      expect(c[0]['chave'], c[1]['chave']);
      expect(c[2]['chave'], isNot(c[0]['chave']));
      expect(c[2]['texto'], 'Guerra sábado, 9h!');
    });

    testWidgets('últimos avisos abrem inteiros; sem a lista a tela continua servindo', (t) async {
      await montar(t, ClaAviso(api: ApiFalsa({'GET /mensagens': (_) => {'avisos': avisos}}), cla: detalheCla()), tela: const Size(390, 1500));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(const ValueKey('av_a1')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Parabéns pelo 3º lugar na guerra!\nVamos por mais.'), findsOneWidget);
      await montar(t, ClaAviso(key: UniqueKey(), api: ApiFalsa({'GET /mensagens': (_) => throw ApiErro('sem rede')}), cla: detalheCla(membros: 1)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('ÚLTIMOS AVISOS'), findsNothing);
      expect(find.text('Só você está no clã por enquanto'), findsOneWidget);
    });

    testWidgets('cabe em celular pequeno, deitado, tablet, com fonte grande e com o teclado aberto', (t) async {
      for (final tela in [const Size(320, 568), const Size(844, 390), const Size(1280, 900)]) {
        final api = ApiFalsa({'GET /mensagens': (_) => {'avisos': avisos}});
        await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: ClaAviso(api: api, cla: {...detalheCla(), 'nome': 'Um nome de clã comprido'}))), tela: tela);
        await t.pump(const Duration(milliseconds: 100));
        await t.ensureVisible(find.byKey(const Key('av_texto')));
        await t.tap(find.byKey(const Key('av_texto')));
        await t.enterText(find.byKey(const Key('av_texto')), 'Entrem cedo na guerra. ' * 60);
        t.view.viewInsets = const FakeViewPadding(bottom: 200);
        await t.pump();
        expect(t.testTextInput.isVisible, isTrue, reason: '$tela: o teclado continua aberto');
        t.view.resetViewInsets();
        await t.pump();
        expect((t.widget(find.byKey(const Key('av_texto'))) as TextField).controller!.text.length, 1000);
        expect(t.takeException(), isNull, reason: '$tela');
        await t.pumpWidget(const SizedBox());
      }
    });
  });

  group('navegação entre as telas', () {
    testWidgets('do início a todas as telas do clã e de volta', (t) async {
      final api = ApiFalsa({
        'GET /clas/meu': (_) => {'cla': detalheCla(), 'convites': []},
        'GET /clas/c1/nao-lidas': (_) => {'chat': 0, 'privadas': {}},
        'GET /clas/c1': (_) => detalheCla(),
        'GET /clas/c1/historico': (_) => {'itens': []},
        'GET /clas/c1/chat': (_) => {'itens': [], 'cursor': 'x', 'tem_mais_antigas': false, 'proximo_ms': 5000},
        'GET /clas/c1/mural': (_) => {'fixadas': [], 'itens': [], 'tem_mais': false},
        'GET /clas/c1/guerra-viva': (_) => {'guerra': {'estado': 'encerrada', 'agora': '2026-03-04T12:00:00.000Z', 'fim': '2026-03-03T03:00:00.000Z'}, 'regras': {'banca': 1000000, 'premio': 500000, 'moedas': [], 'max_operacoes': 30, 'melhores': 10, 'min_jogadores': 3, 'max_abertas': 6, 'min_ordem': 10000, 'custo_pct': 0.1}, 'eu': {'caixa': 1000000, 'patrimonio': 1000000, 'retorno_pct': 0.0, 'ops': 0, 'posicoes': [], 'fechadas': []}, 'ranking': [], 'meu_cla': {}, 'resultado': null},
        'GET /clas/c1/guerras/atual': (_) => {'guerra': null},
        'GET /clas/c1/guerras/historico': (_) => {'itens': []},
        'GET /clas/c1/conquistas': (_) => {'itens': []},
        'GET /clas/ranking/temporada': (_) => {'temporada': '2026-03', 'itens': []},
        'GET /clas/c1/solicitacoes': (_) => {'itens': []},
        'GET /clas/c1/recrutar': (_) => {'itens': []},
        'GET /clas/c1/moderacao': (_) => {'itens': []},
        'GET /clas': (_) => {'itens': [], 'tem_mais': false},
      });
      await montar(t, ClaInicio(api: api), tela: const Size(390, 1300));
      await t.pump(const Duration(milliseconds: 200));
      Future<void> voltar(String razao) async {
        await t.pageBack();
        await t.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('cla_aba_papo')), findsOneWidget, reason: 'voltou para o início depois de $razao');
      }

      Future<void> conferirTitulo(String titulo, String razao) async {
        await t.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.descendant(of: find.byType(AppBar), matching: find.text(titulo)), findsOneWidget, reason: razao);
      }

      // as abas trocam o conteúdo na própria tela
      for (final (aba, tipo) in [('membros', ClaMembros), ('guerra', ClaGuerraViva), ('papo', ClaChat)]) {
        await t.tap(find.byKey(Key('cla_aba_$aba')));
        await t.pump(const Duration(milliseconds: 300));
        expect(find.byType(tipo), findsOneWidget, reason: aba);
      }
      // menu ⚙ do líder
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.text('Recrutar'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('RECRUTAR'), findsWidgets);
      expect(find.text('Lobos do Mercado'.toUpperCase()), findsWidgets);
      await t.tap(find.byKey(const Key('cla_voltar')).last);
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.text('Editar clã'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('EDITAR CLÃ'), findsWidgets);
      await t.tap(find.byKey(const Key('cla_voltar')).last);
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.text('Aviso para o clã'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('AVISO PARA O CLÃ'), findsWidgets);
      await t.tap(find.byKey(const Key('cla_voltar')).last);
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.byTooltip('Gestão do clã'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.text('Moderação'));
      await conferirTitulo('Moderação', 'Moderação');
      await voltar('Moderação');
      expect(t.takeException(), isNull);
    });
  });
}
