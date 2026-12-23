import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_api.dart';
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
      for (final (item, titulo) in [('Moderação', 'Moderação'), ('Aviso para o clã', 'Aviso para o clã')]) {
        await t.tap(find.byTooltip('Gestão do clã'));
        await t.pumpAndSettle(const Duration(milliseconds: 100));
        await t.tap(find.text(item));
        await conferirTitulo(titulo, item);
        await voltar(item);
      }
      expect(t.takeException(), isNull);
    });
  });
}
