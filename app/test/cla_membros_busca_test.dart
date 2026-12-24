import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/confirmacao.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/cla/cla_api.dart';
import 'package:tickerhunters/cla/cla_criar.dart';
import 'package:tickerhunters/cla/cla_recrutar.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';
import 'package:tickerhunters/cla/cla_pecas.dart';

import 'cla_test.dart' show ApiFalsa, detalheCla, membro, montar;

Map<String, dynamic> cl(int i, {String? entrada, int publico = 1, int membros = 5, String nome = ''}) => {'id': 'c$i', 'nome': nome.isEmpty ? 'Clã $i' : nome, 'sigla': 'C$i', 'lema': 'Lema $i', 'descricao': 'Descrição $i', 'brasao': 'lobo', 'publico': publico, 'nivel': 3, 'membros': membros, 'max_membros': 20, 'pontos_guerra': 1990 - i, 'posicao': i, if (entrada != null) 'entrada': entrada};

Future<void> passo(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  group('membros', () {
    late int recargas;
    Future<void> abrir(WidgetTester t, ApiFalsa api, {String cargo = 'lider', String eu = 'ana@x', Map<String, dynamic>? cla, Size tela = const Size(390, 844), double fonte = 1}) async {
      recargas = 0;
      await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(fonte)), child: Scaffold(body: ClaMembros(api: ClaApi(api), cla: cla ?? detalheCla(cargo: cargo), eu: eu, aoMudar: () async => recargas++)))), tela: tela);
    }

    testWidgets('ordem por cargo, "Você", online, desde quando e o resumo do clã', (t) async {
      final c = detalheCla(cargo: 'oficial')..['membros_lista'] = [membro('zeca@x', 'membro'), membro('duda@x', 'membro', online: true), membro('bia@x', 'oficial'), membro('vera@x', 'veterano'), membro('ana@x', 'lider', online: true)];
      await abrir(t, ApiFalsa({}), eu: 'bia@x', cla: c);
      double y(String s) => t.getTopLeft(find.byKey(ValueKey('mb_$s@x'))).dy;
      expect([y('ana'), y('bia'), y('vera'), y('duda'), y('zeca')], orderedEquals([y('ana'), y('bia'), y('vera'), y('duda'), y('zeca')]..sort()));
      expect(find.text('Você'), findsOneWidget);
      expect(find.text('Online agora'), findsNWidgets(2));
      expect(find.text('No clã desde 03/2026'), findsNWidgets(3));
      expect(find.text('LÍDER'), findsOneWidget);
      expect(find.text('Caçamos juntos'), findsOneWidget);
      expect(find.text('2 online'), findsOneWidget);
      expect([for (final c in ['GESTOR', 'OLHEIRO', 'Membro']) find.text(c).evaluate().length], [1, 1, 2]);
    });

    testWidgets('só o líder tem os três pontinhos; quem pode convidar vê CONVIDAR; o membro vê os CARGOS', (t) async {
      for (final (cargo, eu) in [('oficial', 'bia@x'), ('veterano', 'bia@x'), ('membro', 'caio@x')]) {
        await abrir(t, ApiFalsa({}), cargo: cargo, eu: eu);
        expect(find.byType(PopupMenuButton<String>), findsNothing, reason: cargo);
        expect(find.byKey(const Key('mb_convidar')), cargo == 'membro' ? findsNothing : findsOneWidget, reason: cargo);
      }
      await t.tap(find.byKey(const Key('mb_cargos')));
      await passo(t);
      for (final nome in ['LÍDER', 'GESTOR', 'OLHEIRO']) {
        expect(find.descendant(of: find.byType(JanelaConfirma), matching: find.text(nome)), findsOneWidget);
      }
      await t.tap(find.text('ENTENDI'));
      await passo(t);
      expect(find.byType(JanelaConfirma), findsNothing);
    });

    Map<String, dynamic> pessoa(String h, String nome, {String estado = 'livre', int? nivel = 5}) => {'h': h, 'nome': nome, 'usuario': nome.toLowerCase(), 'nivel': nivel, 'avatar_img': null, 'estado': estado};

    testWidgets('o olheiro convida e não busca os pedidos; o gestor vê, aceita e recusa', (t) async {
      for (final cargo in ['veterano', 'oficial']) {
        final api = ApiFalsa({
          'GET /clas/c1/recrutar': (_) => {'itens': [pessoa('h1', 'Marina', nivel: 12), pessoa('h2', 'Juju', estado: 'convidado', nivel: null)]},
          'GET /clas/c1/solicitacoes': (_) => {'itens': [{'id': 's1', ...pessoa('h3', 'Leo'), 'mensagem': 'Opero todo dia'}, {'id': 's2', ...pessoa('h4', 'Rui'), 'mensagem': ''}]},
          'POST /clas/c1/convidar': (_) => {'ok': true},
          'POST /clas/c1/solicitacoes/s1': (_) => {'ok': true},
          'POST /clas/c1/solicitacoes/s2': (_) => {'ok': true},
        });
        await abrir(t, api, cargo: cargo, eu: 'bia@x');
        await t.tap(find.byKey(const Key('mb_convidar')));
        await t.pumpAndSettle();
        expect(find.byType(ClaRecrutar), findsOneWidget);
        expect(find.text('SEUS AMIGOS SEM CLÃ'), findsOneWidget);
        expect(find.text('@marina · Nível 12'), findsOneWidget);
        expect(find.text('@juju'), findsOneWidget);
        expect(api.quantas('GET /clas/c1/solicitacoes'), cargo == 'oficial' ? 1 : 0);
        await t.tap(find.byKey(const ValueKey('rc_c_h1')));
        await passo(t);
        await t.tap(find.byKey(const ValueKey('rc_c_h1')), warnIfMissed: false);      // já convidada: nada acontece
        await t.tap(find.byKey(const ValueKey('rc_c_h2')), warnIfMissed: false);
        await passo(t);
        expect(find.text('CONVIDADO'), findsNWidgets(2));
        expect(api.quantas('POST /clas/c1/convidar'), 1);
        expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/convidar')], {'h': 'h1'});
        expect(find.byKey(const Key('rc_pedidos')), cargo == 'oficial' ? findsOneWidget : findsNothing);
        if (cargo == 'oficial') {
          expect(find.descendant(of: find.byKey(const Key('rc_quantos')), matching: find.text('2')), findsOneWidget);
          await t.tap(find.byKey(const Key('rc_pedidos')));
          await passo(t);
          expect(find.text('Opero todo dia'), findsOneWidget);
          await t.tap(find.byKey(const ValueKey('rc_sim_s1')));
          await passo(t);
          expect(find.text('Leo'), findsNothing);
          await t.tap(find.byKey(const ValueKey('rc_nao_s2')));
          await passo(t);
          expect(find.text('Nenhum pedido para entrar.'), findsOneWidget);
          expect(find.byKey(const Key('rc_quantos')), findsNothing);
          expect([for (final s in ['s1', 's2']) api.corpos[api.chamadas.indexOf('POST /clas/c1/solicitacoes/$s')]!['aceitar']], [true, false]);
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      }
    });

    testWidgets('recrutar: busca por nome, erro do servidor e sem estouro (pequeno, deitado, tablet, teclado aberto)', (t) async {
      for (final tela in [const Size(320, 568), const Size(844, 390), const Size(1280, 900)]) {
        var falha = true;
        final api = ApiFalsa({
          'GET /clas/c1/recrutar': (_) => falha ? throw ApiErro('Sem conexão') : {'itens': [pessoa('h1', 'Marina de nome bem comprido', estado: 'com_cla')]},
          'GET /clas/c1/solicitacoes': (_) => {'itens': [{'id': 's1', ...pessoa('h3', 'Leonardo de nome bem comprido'), 'mensagem': 'Uma mensagem comprida. ' * 6}]},
        });
        await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: ClaRecrutar(api: ClaApi(api), cla: const {'id': 'c1', 'nome': 'Clã de nome com 24 letra', 'brasao': 'raio', 'membros': 20, 'max_membros': 20, 'meu_cargo': 'lider'}))), tela: tela);
        await passo(t);
        expect(find.text('Sem conexão'), findsOneWidget);
        falha = false;
        await t.enterText(find.byKey(const Key('rc_campo')), '@marina');
        t.view.viewInsets = const FakeViewPadding(bottom: 200);
        await t.pump(const Duration(milliseconds: 500));
        await passo(t);
        expect(api.chamadas.last, contains('texto=%40marina'));
        expect(find.text('JOGADORES'), findsOneWidget);
        expect(find.text('TEM CLÃ'), findsOneWidget);
        expect(t.testTextInput.isVisible, isTrue);
        t.view.resetViewInsets();
        await t.pump();
        await t.tap(find.byKey(const Key('rc_pedidos')));
        await passo(t);
        expect(find.byKey(const ValueKey('rc_sim_s1')), findsOneWidget);
        expect(t.takeException(), isNull, reason: '$tela');
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('líder promove, rebaixa e expulsa na hora; passar a liderança e expulsar pedem confirmação', (t) async {
      final api = ApiFalsa({'POST /clas/c1/cargo': (_) => {'ok': true}, 'POST /clas/c1/lideranca': (_) => {'ok': true}, 'POST /clas/c1/expulsar': (_) => {'ok': true}});
      await abrir(t, api);
      Future<void> menu(String quem, String item) async {
        await t.tap(find.byKey(ValueKey('mb_menu_$quem@x')));
        await passo(t);
        await t.tap(find.text(item));
        await passo(t);
      }

      expect(find.byKey(const ValueKey('mb_menu_ana@x')), findsNothing);        // nele mesmo, não
      await menu('caio', 'Promover a Olheiro');
      expect(api.corpos[api.chamadas.indexOf('POST /clas/c1/cargo')], {'email': 'caio@x', 'cargo': 'veterano'});
      expect(recargas, 1);
      await menu('bia', 'Rebaixar a Membro');
      expect(api.corpos[api.chamadas.lastIndexOf('POST /clas/c1/cargo')], {'email': 'bia@x', 'cargo': 'membro'});
      for (final (item, sim, rota) in [('Passar a liderança', 'PASSAR', 'POST /clas/c1/lideranca'), ('Expulsar do clã', 'EXPULSAR', 'POST /clas/c1/expulsar')]) {
        await menu('caio', item);
        await t.tap(find.text('CANCELAR'));
        await passo(t);
        expect(api.quantas(rota), 0);
        await menu('caio', item);
        await t.tap(find.text(sim));
        await passo(t);
        expect(api.corpos[api.chamadas.indexOf(rota)], {'email': 'caio@x'});
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('sair: líder com outros membros precisa passar a liderança; membro confirma e sai', (t) async {
      final api = ApiFalsa({'POST /clas/c1/sair': (_) => {'ok': true}});
      await abrir(t, api);
      await t.tap(find.byKey(const Key('mb_sair')));
      await passo(t);
      expect(find.textContaining('passe a liderança'), findsOneWidget);
      expect(api.chamadas, isEmpty);
      await t.pump(const Duration(seconds: 5));
      await t.pump(const Duration(seconds: 1));
      await abrir(t, api, cargo: 'membro', eu: 'caio@x');
      await t.tap(find.byKey(const Key('mb_sair')));
      await passo(t);
      await t.tap(find.text('SAIR'));
      await passo(t);
      expect(api.quantas('POST /clas/c1/sair'), 1);
      expect(recargas, 1);
    });

    testWidgets('histórico: texto claro para cada registro, página seguinte e erro com nova tentativa', (t) async {
      Map<String, dynamic> h(int i, String tipo, [Map d = const {}]) => {'tipo': tipo, 'email': 'x$i@x', 'nome': 'Nome $i', 'detalhe': d, 'criado_em': '2026-03-02T10:00:${(59 - i).toString().padLeft(2, '0')}.000Z'};
      var falha = false;
      final api = ApiFalsa({'GET /clas/c1/historico': (_) => falha ? throw ApiErro('sem rede') : {'itens': [h(0, 'promovido', {'para': 'oficial'}), h(1, 'expulso'), h(2, 'tipo_novo'), for (var i = 3; i < 30; i++) h(i, 'entrou')]}});
      await abrir(t, api);
      await t.tap(find.byKey(const Key('mb_historico')));
      await passo(t);
      expect(find.text('Promovido a Gestor'), findsOneWidget);
      expect(find.text('Expulso pelo líder'), findsOneWidget);
      expect(find.text('Registro do clã'), findsOneWidget);
      expect(find.text('02/03\n07:00'), findsWidgets);
      falha = true;
      await t.scrollUntilVisible(find.text('VER MAIS'), 300, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('VER MAIS'));
      await passo(t);
      await t.scrollUntilVisible(find.text('TENTAR DE NOVO'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('sem rede'), findsOneWidget);
      expect(api.chamadas.last, contains('antes='));
      await t.tap(find.byKey(const Key('mb_lista')));
      await passo(t);
      expect(find.text('LÍDER'), findsOneWidget);
    });

    testWidgets('20 membros sem estouro em tela pequena, deitada e tablet, com fonte grande e nomes longos', (t) async {
      final c = detalheCla(membros: 20)..['lema'] = 'L' * 60..['descricao'] = 'palavra ' * 37..['membros_lista'] = [membro('ana@x', 'lider'), for (var i = 0; i < 19; i++) membro('um.nome.bem.comprido.mesmo.$i@x', const ['oficial', 'veterano', 'membro'][i % 3], online: i.isEven)];
      for (final (tela, f) in [(const Size(320, 568), 1.3), (const Size(844, 390), 1.0), (const Size(1280, 900), 1.0)]) {
        await abrir(t, ApiFalsa({}), cla: c, tela: tela, fonte: f);
        await passo(t);
        expect(t.takeException(), isNull, reason: '$tela');
        await t.scrollUntilVisible(find.byKey(const ValueKey('mb_um.nome.bem.comprido.mesmo.17@x')), 150, scrollable: find.byType(Scrollable).first);
        expect(t.takeException(), isNull, reason: '$tela');
        await t.tap(find.byKey(const Key('mb_convidar')), warnIfMissed: true);
        await t.pumpWidget(const SizedBox());
      }
    });
  });

  group('buscar clã', () {
    ApiFalsa servidor(List<Map<String, dynamic>> itens, {bool mais = false, List convites = const [], Map<String, dynamic>? Function()? meu}) => ApiFalsa({
          'GET /clas/meu': (_) => {'cla': meu?.call(), 'convites': meu?.call() == null ? convites : [], 'eu': 'eu@x'},
          'GET /clas': (_) => {'itens': [for (final x in itens) {...x}], 'tem_mais': mais},
          for (final x in itens) 'GET /clas/${x['id']}': (_) => {...x},
        });
    Future<void> abrir(WidgetTester t, ApiFalsa api, {Size tela = const Size(390, 844)}) async {
      await montar(t, ClaInicio(api: api), tela: tela);
      await passo(t);
    }

    testWidgets('sem clã cai direto na busca: cada clã com o botão certo, posição e números', (t) async {
      await abrir(t, servidor([cl(1, entrada: 'livre'), cl(2, entrada: 'lotado', membros: 20), cl(3, entrada: 'pedir', publico: 0), cl(4, entrada: 'pendente', publico: 0), cl(5)]), tela: const Size(390, 1200));
      expect(t.takeException(), isNull);
      expect(find.text('ENCONTRE SEU CLÃ'), findsWidgets);
      expect(find.text('ENTRAR'), findsNWidgets(2));             // livre, e o servidor antigo que não manda `entrada`
      for (final x in ['LOTADO', 'PEDIR', 'PEDIDO', '20/20', '1.989', 'Lema 1', '4', '5']) {
        expect(find.text(x), findsOneWidget, reason: x);
      }
      expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2));
    });

    test('servidor antigo sem `entrada`: decide pelo que está à vista', () {
      expect(entradaCla(cl(1)), 'livre');
      expect(entradaCla(cl(1, publico: 0)), 'pedir');
      expect(entradaCla(cl(1, membros: 20)), 'lotado');
    });

    testWidgets('digitar faz uma consulta só, a resposta atrasada é ignorada e na busca não há medalha', (t) async {
      final api = servidor([cl(1), cl(2), cl(3), cl(4)]);
      await abrir(t, api);
      expect(find.text('4'), findsOneWidget);
      final antes = api.chamadas.length;
      for (final x in ['l', 'lo', 'lob']) {
        await t.enterText(find.byKey(const Key('bc_campo')), x);
      }
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(api.chamadas.length - antes, 1);
      expect(api.chamadas.last, contains('busca=lob'));
      expect(find.text('4'), findsNothing);
      expect((t.widget(find.byKey(const Key('bc_campo'))) as TextField).controller!.text, 'lob');
    });

    testWidgets('filtros trocam a ordem; "Ver mais" pede a página seguinte; lista vazia avisa', (t) async {
      final api = servidor([cl(1), cl(2)], mais: true);
      await abrir(t, api, tela: const Size(390, 1000));
      await t.tap(find.byKey(const Key('bc_membros')));
      await passo(t);
      expect(api.chamadas.last, contains('ordem=membros'));
      await t.tap(find.text('A–Z'));
      await passo(t);
      expect(api.chamadas.last, contains('ordem=nome'));
      await t.scrollUntilVisible(find.text('VER MAIS'), 100, scrollable: find.byType(Scrollable).last);
      await t.tap(find.text('VER MAIS'));
      await passo(t);
      expect(api.chamadas.last, contains('pagina=1'));
      await abrir(t, servidor([]));
      expect(find.text('Nenhum clã encontrado.'), findsOneWidget);
    });

    testWidgets('entrar: abre a ficha, repete a mesma chave se der erro e cai no clã', (t) async {
      Map<String, dynamic>? meu;
      var n = 0;
      final api = servidor([cl(1, entrada: 'livre')], meu: () => meu);
      api.rotas['POST /clas/c1/entrar'] = (_) {
        if (n++ == 0) throw ApiErro('O clã está lotado.');
        meu = detalheCla(cargo: 'membro');
        return {'clan_id': 'c1'};
      };
      api.rotas['GET /clas/c1/chat'] = (_) => {'itens': [], 'cursor': 'x', 'tem_mais_antigas': false, 'proximo_ms': 5000};
      await abrir(t, api);
      await t.tap(find.text('ENTRAR'));
      await passo(t);
      expect(find.text('Descrição 1'), findsOneWidget);
      expect(n, 0);                                              // só abre a ficha: ninguém entra num clã por um toque errado
      await t.tap(find.byKey(const Key('fc_entrar')));
      await passo(t);
      expect(find.text('O clã está lotado.'), findsOneWidget);
      await t.tap(find.byKey(const Key('fc_entrar')));
      await passo(t);
      await passo(t);
      final chaves = [for (var i = 0; i < api.chamadas.length; i++) if (api.chamadas[i] == 'POST /clas/c1/entrar') api.corpos[i]!['chave']];
      expect(chaves.length, 2);
      expect(chaves[0], chaves[1]);
      expect(find.byKey(const Key('cla_aba_papo')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('pedir para entrar vira "PEDIDO" na lista', (t) async {
      final api = servidor([cl(1, entrada: 'pedir', publico: 0)]);
      api.rotas['POST /clas/c1/solicitar'] = (_) => {'ok': true};
      await abrir(t, api);
      await t.tap(find.text('PEDIR'));
      await passo(t);
      await t.tap(find.byKey(const Key('fc_pedir')));
      await passo(t);
      expect(find.text('AGUARDANDO'), findsOneWidget);
      await t.tap(find.byTooltip('Fechar'));
      await passo(t);
      expect(find.text('PEDIDO'), findsOneWidget);
    });

    testWidgets('convite: aparece no alto, mostra a ficha e dá para recusar', (t) async {
      final api = servidor([cl(1, entrada: 'convite')], convites: [{'clan_id': 'c1', 'nome': 'Águias', 'sigla': 'AGL'}]);
      api.rotas['POST /clas/c1/convite/recusar'] = (_) => {'ok': true};
      await abrir(t, api);
      expect(find.text('Convite de ÁGUIAS'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('bc_convite_c1')));
      await passo(t);
      expect(find.text('Você foi convidado para este clã.'), findsOneWidget);
      final antes = api.quantas('GET /clas/meu');
      await t.tap(find.byKey(const Key('fc_recusar')));
      await passo(t);
      expect(api.quantas('POST /clas/c1/convite/recusar'), 1);
      expect(api.quantas('GET /clas/meu'), antes + 1);
    });

    testWidgets('erro da lista deixa tentar de novo; erro ao abrir a tela também', (t) async {
      var falha = true;
      final api = servidor([cl(1)]);
      final boa = api.rotas['GET /clas']!;
      api.rotas['GET /clas'] = (c) => falha ? throw ApiErro('sem rede') : boa(c);
      await abrir(t, api);
      expect(find.text('sem rede'), findsOneWidget);
      falha = false;
      await t.tap(find.text('TENTAR DE NOVO'));
      await passo(t);
      expect(find.text('CLÃ 1'), findsOneWidget);
      falha = true;
      final meu = api.rotas['GET /clas/meu']!;
      api.rotas['GET /clas/meu'] = (c) => falha ? throw ApiErro('Servidor indisponível') : meu(c);
      await abrir(t, api);
      expect(find.text('Servidor indisponível'), findsOneWidget);
      falha = false;
      await t.tap(find.text('Tentar de novo'));
      await passo(t);
      expect(find.text('CLÃ 1'), findsOneWidget);
    });

    testWidgets('CRIAR MEU CLÃ abre a criação', (t) async {
      await abrir(t, servidor([cl(1)]));
      await t.tap(find.byKey(const Key('bc_criar')));
      await t.pumpAndSettle();
      expect(find.byType(ClaCriar), findsOneWidget);
    });

    testWidgets('sem estouro em tela pequena com fonte grande, deitada, tablet, vários convites e teclado (o texto não se perde)', (t) async {
      final itens = [for (var i = 1; i <= 8; i++) cl(i, entrada: const ['livre', 'pedir', 'lotado', 'pendente'][i % 4], publico: i.isEven ? 1 : 0, membros: 20, nome: 'NOME DE CLÃ COM 24 LETRA')];
      for (final (tela, f) in [(const Size(320, 568), 1.3), (const Size(844, 390), 1.0), (const Size(1280, 900), 1.0)]) {
        final api = servidor(itens, convites: [for (var i = 1; i <= 3; i++) {'clan_id': 'c$i', 'nome': 'Um clã de nome comprido', 'sigla': 'X'}]);
        await montar(t, Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(f)), child: ClaInicio(api: api))), tela: tela);
        await passo(t);
        expect(t.takeException(), isNull, reason: '$tela');
        await t.scrollUntilVisible(find.byKey(const ValueKey('bc_cla_c8')), 150, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
        await t.pump();
        await t.drag(find.byType(ListView), const Offset(0, -600));      // até o fim: o último clã inteiro à vista, acima do rodapé
        await t.pumpAndSettle();
        expect(t.getBottomLeft(find.byKey(const ValueKey('bc_cla_c8'))).dy, lessThanOrEqualTo(t.getTopLeft(find.byType(RodapeCla)).dy), reason: '$tela');
        await t.tap(find.byKey(const ValueKey('bc_cla_c8')));
        await passo(t);
        expect(find.byType(FichaCla), findsOneWidget, reason: '$tela');
        expect(t.takeException(), isNull, reason: 'ficha $tela');
        await t.pumpWidget(const SizedBox());
      }
      await abrir(t, servidor(itens));
      await t.showKeyboard(find.byKey(const Key('bc_campo')));
      t.testTextInput.enterText('abc');
      t.view.viewInsets = const FakeViewPadding(bottom: 420);
      addTearDown(t.view.resetViewInsets);
      await passo(t);
      expect(t.takeException(), isNull);
      final campo = t.state<EditableTextState>(find.byType(EditableText));
      expect(campo.textEditingValue.text, 'abc');
      expect(campo.widget.focusNode.hasFocus, isTrue);
      expect(find.byType(BotaoGuerra), findsWidgets);
    });
  });
}
