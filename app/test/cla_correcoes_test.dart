import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_editar.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';

import 'cla_test.dart' show ApiFalsa, detalheCla, montar;

void main() {
  group('edição do clã', () {
    testWidgets('líder: campos preenchidos, salva só com o que o servidor aceita e mostra o erro dele', (t) async {
      var tentativa = 0;
      final api = ApiFalsa({
        'GET /clas/c1': (_) => {...detalheCla(), 'capa': 'ouro', 'regras': {'aprovacao_manual': true}},
        'POST /clas/c1/editar': (c) => tentativa++ == 0 ? throw ApiErro('Já existe um clã com esse nome.') : {'ok': true},
      });
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 2300));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.widgetWithText(TextField, 'Caçamos juntos'), findsOneWidget);
      expect((t.widget(find.widgetWithText(TextField, 'Clã de teste')) as TextField).controller!.text, 'Clã de teste');
      await t.enterText(find.widgetWithText(TextField, 'Caçamos juntos'), 'Novo lema');
      await t.tap(find.byKey(const ValueKey('capa_oceano')));
      await t.tap(find.byKey(const ValueKey('brasao_foguete')));
      await t.pump();
      await t.tap(find.text('Salvar alterações'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Já existe um clã'), findsOneWidget); // mensagem do servidor, como veio
      await t.tap(find.text('Salvar alterações'));
      await t.pump(const Duration(milliseconds: 300));
      final corpos = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/editar') api.corpos[i]!];
      expect(corpos.length, 2);
      expect(corpos[1], {'lema': 'Novo lema', 'descricao': 'Clã de teste', 'brasao': 'foguete', 'capa': 'oceano', 'publico': true, 'aprovacao_manual': true});
    });

    testWidgets('quem não é líder vê o bloqueio e nenhum botão de salvar', (t) async {
      final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(cargo: 'oficial')});
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Só o líder pode editar o clã.'), findsOneWidget);
      expect(find.text('Salvar alterações'), findsNothing);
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
      expect(find.text('Salvar alterações'), findsOneWidget);
    });

    testWidgets('perfil: botão Editar só para o líder', (t) async {
      for (final (cargo, esperado) in [('lider', 1), ('oficial', 0), ('membro', 0)]) {
        final api = ApiFalsa({'GET /clas/c1': (_) => detalheCla(cargo: cargo), 'GET /clas/c1/historico': (_) => {'itens': []}});
        await montar(t, ClaPerfil(api: api, clanId: 'c1', cla: ClaApi(api)));
        await t.pump(const Duration(milliseconds: 200));
        expect(find.byTooltip('Editar clã'), findsNWidgets(esperado), reason: cargo);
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
        'GET /clas/c1/moderacao': (_) => {'itens': []},
        'GET /clas/c1/votacoes': (_) => {'itens': []},
        'GET /clas/c1/sucessao': (_) => {'aberta': null},
        'GET /clas': (_) => {'itens': [], 'tem_mais': false},
      });
      await montar(t, ClaInicio(api: api), tela: const Size(390, 1300));
      await t.pump(const Duration(milliseconds: 200));
      Future<void> voltar(String razao) async {
        await t.pageBack();
        await t.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.text('Clãs'), findsWidgets, reason: 'voltou para o início depois de $razao');
      }

      Future<void> conferirTitulo(String titulo, String razao) async {
        await t.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.descendant(of: find.byType(AppBar), matching: find.text(titulo)), findsOneWidget, reason: razao);
      }

      // os botões grandes (o bate-papo já está aberto na própria tela)
      for (final (chave, titulo) in [('hub_cla', 'Lobos do Mercado'), ('hub_guerra', 'Guerra de Clãs')]) {
        await t.tap(find.byKey(ValueKey(chave)));
        await conferirTitulo(titulo, chave);
        await voltar(chave);
      }
      // menu ⚙ do líder
      for (final (item, titulo) in [('Recrutamento', 'Recrutamento'), ('Moderação', 'Moderação'), ('Editar clã', 'Editar clã'), ('Aviso para o clã', 'Aviso para o clã')]) {
        await t.tap(find.byTooltip('Gestão do clã'));
        await t.pumpAndSettle(const Duration(milliseconds: 100));
        await t.tap(find.text(item));
        await conferirTitulo(titulo, item);
        await voltar(item);
      }
      // votações: pelo perfil do clã
      await t.tap(find.byKey(const ValueKey('hub_cla')));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await t.tap(find.byTooltip('Votações'));
      await conferirTitulo('Votações e liderança', 'Votações');
      await t.pageBack();
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      await voltar('perfil');
      expect(t.takeException(), isNull);
      expect(t.takeException(), isNull);
    });
  });
}
