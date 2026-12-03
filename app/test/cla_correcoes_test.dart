import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_editar.dart';
import 'package:tickerhunters/cla/cla_guerra.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';
import 'package:tickerhunters/cla/cla_reserva.dart';

import 'cla_test.dart' show ApiFalsa, detalheCla, montar, fundo, frente;

Map<String, dynamic> guerraMin(String estado) => {
      'id': 'g1', 'estado': estado, 'formato': 5, 'semana': '2026-W11', 'a': 'c1', 'b': 'c2', 'vencedor': null, 'motivo': null, 'inicio': '2026-03-14T03:00:00.000Z', 'fim': '2026-03-16T03:00:00.000Z',
      'placar': {'c1': {'total': 10, 'participacao': 100, 'liquido': 10}, 'c2': {'total': 5, 'participacao': 100, 'liquido': 5}}, 'liberacao_financeira': 'ok', 'orcamento_ativo': false, 'meu_cla': 'c1',
      'graficos_por_dia': 5, 'classificados_domingo': null, 'resultado': null, 'clas': {'c1': {'nome': 'Lobos'}, 'c2': {'nome': 'Águias'}}, 'escalacao': [], 'jogadores': [],
    };

void main() {
  group('hub da guerra: atualização periódica', () {
    Widget hub(ApiFalsa api) => ClaGuerraHub(api: api, cla: ClaApi(api), clanId: 'c1', cargo: 'lider', eu: 'ana@x');

    testWidgets('em partida: a cada 30 s com a tela à frente; em segundo plano e com outra tela por cima: nenhuma consulta', (t) async {
      final api = ApiFalsa({
        'GET /clas/c1/guerras/atual': (_) => {'guerra': guerraMin('sabado')},
        'GET /clas/c1/guerras/historico': (_) => {'itens': []},
        'GET /clas/c1/conquistas': (_) => {'itens': []},
      });
      await montar(t, hub(api));
      await t.pump(const Duration(milliseconds: 100));
      expect(api.quantas('GET /clas/c1/guerras/atual'), 1);
      await t.pump(const Duration(seconds: 30));
      await t.pump(const Duration(seconds: 30));
      expect(api.quantas('GET /clas/c1/guerras/atual'), 3); // 1 inicial + 1 por 30 s
      await fundo(t);
      await t.pump(const Duration(minutes: 10));
      expect(api.quantas('GET /clas/c1/guerras/atual'), 3); // segundo plano: zero
      await frente(t);
      await t.pump(const Duration(milliseconds: 100));
      expect(api.quantas('GET /clas/c1/guerras/atual'), 4); // voltou: atualiza na hora
      // navegação: outra tela por cima do hub
      await t.ensureVisible(find.text('Histórico de guerras'));
      await t.tap(find.text('Histórico de guerras'));
      await t.pumpAndSettle();
      final antes = api.quantas('GET /clas/c1/guerras/atual');
      await t.pump(const Duration(minutes: 5));
      expect(api.quantas('GET /clas/c1/guerras/atual'), antes); // coberto por outra tela: zero
      await t.pageBack();
      await t.pumpAndSettle();
      expect(api.quantas('GET /clas/c1/guerras/atual'), antes + 1); // ao voltar, recarrega uma vez
      await t.pump(const Duration(seconds: 30));
      expect(api.quantas('GET /clas/c1/guerras/atual'), antes + 2); // e retoma o ritmo
    });

    testWidgets('fora de partida o ritmo é de 2 min; sem guerra, 5 min', (t) async {
      final api = ApiFalsa({'GET /clas/c1/guerras/atual': (_) => {'guerra': guerraMin('escalacao')}});
      await montar(t, hub(api));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(seconds: 30)); // 1ª consulta periódica (ritmo inicial de 30 s); depois passa a 2 min
      final n0 = api.quantas('GET /clas/c1/guerras/atual');
      await t.pump(const Duration(seconds: 100));
      expect(api.quantas('GET /clas/c1/guerras/atual'), n0);
      await t.pump(const Duration(seconds: 25));
      expect(api.quantas('GET /clas/c1/guerras/atual'), n0 + 1);
      final sem = ApiFalsa({'GET /clas/c1/guerras/atual': (_) => {'guerra': null}});
      await montar(t, hub(sem));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(seconds: 30));
      final m0 = sem.quantas('GET /clas/c1/guerras/atual');
      await t.pump(const Duration(minutes: 4));
      expect(sem.quantas('GET /clas/c1/guerras/atual'), m0);
      await t.pump(const Duration(minutes: 1, seconds: 5));
      expect(sem.quantas('GET /clas/c1/guerras/atual'), m0 + 1);
    });
  });

  group('edição do clã', () {
    testWidgets('líder: campos preenchidos, salva só com o que o servidor aceita e mostra o erro dele', (t) async {
      var tentativa = 0;
      final api = ApiFalsa({
        'GET /clas/c1': (_) => {...detalheCla(), 'capa': 'ouro', 'regras': {'aprovacao_manual': true}},
        'POST /clas/c1/editar': (c) => tentativa++ == 0 ? throw ApiErro('O depósito mínimo do clã deve ficar entre T\$ 100,00 e T\$ 5000,00.') : {'ok': true},
      });
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 1400));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.widgetWithText(TextField, 'Caçamos juntos'), findsOneWidget);
      expect((t.widget(find.widgetWithText(TextField, 'Clã de teste')) as TextField).controller!.text, 'Clã de teste');
      expect(find.text('200,00'), findsOneWidget); // 20000 centavos
      await t.enterText(find.widgetWithText(TextField, 'Caçamos juntos'), 'Novo lema');
      await t.tap(find.byKey(const ValueKey('capa_oceano')));
      await t.tap(find.byKey(const ValueKey('brasao_dragao')));
      await t.pump();
      await t.enterText(find.widgetWithText(TextField, '200,00'), '1,00');
      await t.tap(find.text('Salvar alterações'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('deve ficar entre'), findsOneWidget); // mensagem do servidor, como veio
      await t.enterText(find.widgetWithText(TextField, '1,00'), '250,00');
      await t.tap(find.text('Salvar alterações'));
      await t.pump(const Duration(milliseconds: 300));
      final corpos = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/editar') api.corpos[i]!];
      expect(corpos.length, 2);
      expect(corpos[1], {'lema': 'Novo lema', 'descricao': 'Clã de teste', 'brasao': 'dragao', 'capa': 'oceano', 'publico': true, 'aprovacao_manual': true, 'deposito_minimo': 25000});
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
      await montar(t, ClaEditar(api: ClaApi(api), clanId: 'c1'), tela: const Size(390, 1400));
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

  group('Reserva desligada', () {
    Map<String, dynamic> resp(bool emissao) => {
          'minha': {'aberta': true, 'capital': 100000, 'disponivel': 0, 'deposito_inicial': 100000, 'reinvestir': false, 'desde': '2026-03-01T10:00:00.000Z', 'config': {'emissao_ativa': emissao}},
          'cla': {'capital_total': 100000, 'contas': 1},
          'selic': null,
        };

    testWidgets('avisa que os rendimentos não estão ativos e que não haverá pagamento retroativo; quando ativos, o aviso some', (t) async {
      final off = ApiFalsa({'GET /clas/c1/reserva': (_) => resp(false), 'GET /clas/c1/reserva/extrato': (_) => {'itens': []}});
      await montar(t, ClaReserva(api: ClaApi(off), clanId: 'c1'), tela: const Size(390, 2200));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('ainda não estão ativos'), findsOneWidget);
      expect(find.textContaining('não haverá pagamento retroativo'), findsOneWidget);
      expect(find.text('Resgate parcial'), findsOneWidget); // resgatar continua permitido
      final on = ApiFalsa({'GET /clas/c1/reserva': (_) => resp(true), 'GET /clas/c1/reserva/extrato': (_) => {'itens': []}});
      await montar(t, ClaReserva(api: ClaApi(on), clanId: 'c1'), tela: const Size(390, 2200));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('ainda não estão ativos'), findsNothing);
    });
  });

  group('navegação entre as telas', () {
    testWidgets('do início a todas as telas do clã e de volta; do hub da guerra às telas de guerra', (t) async {
      final api = ApiFalsa({
        'GET /clas/meu': (_) => {'cla': detalheCla(), 'convites': []},
        'GET /clas/c1/nao-lidas': (_) => {'chat': 0, 'privadas': {}},
        'GET /clas/c1': (_) => detalheCla(),
        'GET /clas/c1/historico': (_) => {'itens': []},
        'GET /clas/c1/chat': (_) => {'itens': [], 'cursor': 'x', 'tem_mais_antigas': false, 'proximo_ms': 5000},
        'GET /clas/c1/mural': (_) => {'fixadas': [], 'itens': [], 'tem_mais': false},
        'GET /clas/c1/reserva': (_) => {'minha': {'aberta': false, 'config': {}}, 'cla': {'capital_total': 0, 'contas': 0}, 'selic': null},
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

      // os 3 botões grandes (o bate-papo já está aberto na própria tela)
      for (final (chave, titulo) in [('hub_cla', 'Lobos do Mercado'), ('hub_guerra', 'Guerra de clãs'), ('hub_reserva', 'Reserva do Clã')]) {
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
      // guerra: hub → desafiar, histórico, ranking
      await t.ensureVisible(find.text('Guerra'));
      await t.tap(find.text('Guerra'));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      for (final (atalho, titulo) in [('Desafiar outro clã', 'Desafiar clã'), ('Histórico de guerras', 'Histórico de guerras'), ('Ranking e temporada', 'Ranking dos clãs')]) {
        await t.ensureVisible(find.text(atalho));
        await t.tap(find.text(atalho));
        await t.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.descendant(of: find.byType(AppBar), matching: find.text(titulo)), findsOneWidget, reason: atalho);
        await t.pageBack();
        await t.pumpAndSettle(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull);
    });
  });
}
