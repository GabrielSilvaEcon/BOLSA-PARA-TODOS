import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/conta.dart';
import 'package:tickerhunters/idioma/idioma.dart';
import 'package:tickerhunters/pecas_ouro.dart';
import 'package:tickerhunters/termos.dart';

class _ApiFalsa extends Api {
  _ApiFalsa() : super(tokenAtual: () => null);
  final posts = <String>[];
  final corpos = <Map<String, dynamic>?>[];
  bool recusa = false;
  @override
  Future<Map<String, dynamic>> get(String caminho) async {
    if (caminho == '/conta') return {'nome': 'Ana', 'email': 'ana@x.com', 'cadastro': '2026-01-05', 'provedor': 'google', 'tipo': 'Usuário', 'email_verificado': true};
    if (caminho == '/conta/atividades') {
      return {
        'itens': [
          {'rotulo': 'Nome atualizado', 'tom': 'info', 'quando': '2026-11-20T10:30'}
        ]
      };
    }
    if (caminho == '/perfil') {
      return {
        'nome': 'Ana', 'usuario': 'ana', 'bio': '',
        'privacidade': {'visivel': 'todos', 'pedidos': 'todos', 'mostrar_bio': true, 'mostrar_nivel': true, 'mostrar_conquistas': true, 'mostrar_jogos': true, 'mostrar_historico': false},
        'opcoes': {
          'visivel': {'todos': 'Todo mundo', 'amigos': 'Só amigos'},
          'pedidos': {'todos': 'Todo mundo', 'ninguem': 'Ninguém'},
        },
      };
    }
    return {'json': '{"a":1}'};
  }

  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    posts.add('$caminho ${corpo ?? {}}');
    corpos.add(corpo);
    if (recusa) throw ApiErro('Não consegui salvar agora.');
    return {'ok': true, 'msg': 'Nome atualizado.', 'nome': corpo?['nome']};
  }
}

void main() {
  Future<_ApiFalsa> abre(WidgetTester t, {Size tela = const Size(390, 844), SegurancaConta? seg}) async {
    t.view.physicalSize = tela;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: ContaTela(api: api, seguranca: seg ?? SegurancaConta(entraComSenha: () => false))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    return api;
  }

  Future<void> toca(WidgetTester t, String k) async {
    await t.ensureVisible(find.byKey(Key(k)));
    await t.pump();
    await t.tap(find.byKey(Key(k)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> fecha(WidgetTester t) async {
    await t.tapAt(const Offset(4, 4)); // fora da janela
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  for (final tela in const [Size(390, 844), Size(360, 640), Size(820, 1180)]) {
    testWidgets('Configurações (${tela.width.toInt()}x${tela.height.toInt()}): conta, som, privacidade, sair e excluir, sem estourar', (t) async {
      await abre(t, tela: tela);
      for (final txt in ['CONTA', 'ana@x.com', 'Confirmado', 'Alterar senha', 'Desconectar outros aparelhos', 'Atividades da conta', 'SOM', 'Efeitos sonoros', 'Música de fundo', 'PRIVACIDADE', 'Quem vê meu perfil', 'Pedidos de amizade', 'Copiar meus dados', 'SAIR DA CONTA', 'Excluir minha conta']) {
        expect(find.text(txt), findsOneWidget, reason: txt);
      }
      expect(find.text('Todo mundo'), findsNWidgets(2));
      for (final (k, txt) in const [('conta_dados', '05/01/2026'), ('conta_senha', 'Você entra com o Google: a senha e a verificação são gerenciadas pela sua conta Google.'), ('conta_atividades', '20/11 10:30'), ('conta_visivel', 'Mostrar conquistas'), ('conta_pedidos', 'Ninguém')]) {
        await toca(t, k);
        expect(find.text(txt), findsOneWidget, reason: k);
        await fecha(t);
        expect(find.text(txt), findsNothing, reason: k);
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('trocar nome chama o servidor e o recado aparece na janela', (t) async {
    final api = await abre(t);
    await toca(t, 'conta_dados');
    await t.enterText(find.widgetWithText(TextField, 'Nome'), 'Ana Paula');
    await toca(t, 'conta_salvar_nome');
    expect(api.posts.single, contains('/conta/nome'));
    expect(api.posts.single, contains('Ana Paula'));
    expect(find.text('Nome atualizado.'), findsOneWidget);
  });

  testWidgets('editar perfil manda só o que mudou; sem mudança, só fecha', (t) async {
    final api = await abre(t);
    await toca(t, 'conta_perfil');
    await toca(t, 'conta_salvar_perfil');
    expect(api.posts, isEmpty);
    expect(find.byKey(const Key('conta_salvar_perfil')), findsNothing);
    await toca(t, 'conta_perfil');
    await t.enterText(find.widgetWithText(TextField, 'Bio'), ' Aprendendo a operar ');
    api.recusa = true;
    await toca(t, 'conta_salvar_perfil');
    expect(find.text('Não consegui salvar agora.'), findsOneWidget, reason: 'a janela continua aberta com o motivo');
    api.recusa = false;
    await toca(t, 'conta_salvar_perfil');
    expect(api.corpos.last, {'bio': 'Aprendendo a operar'});
    expect(find.text('Perfil atualizado!'), findsOneWidget);
  });

  testWidgets('senha curta ou diferente não chega ao Supabase; a boa fecha a janela', (t) async {
    final trocas = <String>[];
    await abre(t, seg: SegurancaConta(alterarSenha: (n) async => trocas.add(n), entraComSenha: () => true));
    await toca(t, 'conta_senha');
    Future<void> tenta(String a, String b) async {
      await t.enterText(find.widgetWithText(TextField, 'Nova senha (mínimo 8 caracteres)'), a);
      await t.enterText(find.widgetWithText(TextField, 'Repita a nova senha'), b);
      await toca(t, 'conta_trocar_senha');
    }

    await tenta('curta', 'curta');
    expect(find.text('A nova senha precisa ter pelo menos 8 caracteres.'), findsOneWidget);
    await tenta('senhaboa123', 'senhaboa124');
    expect(find.text('As senhas não são iguais.'), findsOneWidget);
    expect(trocas, isEmpty);
    await tenta('senhaboa123', 'senhaboa123');
    expect(trocas, ['senhaboa123']);
    expect(find.text('Repita a nova senha'), findsNothing);
    expect(find.text('Senha alterada.'), findsOneWidget);
  });

  testWidgets('privacidade do perfil: grava na hora e volta ao que era se o servidor recusar', (t) async {
    final api = await abre(t);
    await toca(t, 'conta_visivel');
    bool ligado() => t.widget<ChaveOuro>(find.byKey(const Key('priv_mostrar_bio'))).ligada;
    await toca(t, 'priv_mostrar_bio');
    expect(api.posts.single, startsWith('/perfil '));
    expect(api.corpos.single!.keys, ['privacidade'], reason: 'não mexe no nome, na bio nem no avatar');
    expect((api.corpos.single!['privacidade'] as Map)['mostrar_bio'], false);
    expect((api.corpos.single!['privacidade'] as Map)['mostrar_historico'], false, reason: 'o que já estava escolhido continua');
    expect(ligado(), false);
    api.recusa = true;
    await toca(t, 'priv_mostrar_bio');
    expect(ligado(), false);
    expect(find.text('Não consegui salvar agora.'), findsOneWidget);
    api.recusa = false;
    await toca(t, 'priv_visivel_amigos');
    expect((api.corpos.last!['privacidade'] as Map)['visivel'], 'amigos');
    await fecha(t);
    expect(find.text('Só amigos'), findsOneWidget, reason: 'a linha mostra a escolha nova');
    expect(t.takeException(), isNull);
  });

  testWidgets('desconectar outros aparelhos e sair da conta perguntam antes', (t) async {
    var saiu = 0, outros = 0;
    await abre(t, seg: SegurancaConta(entraComSenha: () => false, sairTudo: () async => saiu++, sairOutros: () async => outros++));
    await toca(t, 'conta_outros');
    expect(outros, 0);
    await toca(t, 'conta_sim');
    expect(outros, 1);
    await t.pump(const Duration(seconds: 6));
    await t.pump(const Duration(seconds: 1));
    await toca(t, 'conta_sair');
    expect(saiu, 0);
    await toca(t, 'conta_sim');
    expect(saiu, 1);
  });

  testWidgets('excluir a conta só anda depois de digitar EXCLUIR', (t) async {
    var saiu = 0;
    final api = await abre(t, seg: SegurancaConta(entraComSenha: () => false, sairTudo: () async => saiu++));
    await toca(t, 'conta_excluir');
    await toca(t, 'conta_excluir_sim');
    expect(api.posts, isEmpty);
    await t.enterText(find.widgetWithText(TextField, 'Digite EXCLUIR para confirmar'), 'excluir');
    await t.pump();
    await toca(t, 'conta_excluir_sim');
    expect(api.posts.single, contains('/conta/excluir'));
    expect(api.corpos.single!['confirmacao'], 'EXCLUIR');
    expect(saiu, 1);
  });

  testWidgets('Termos e Privacidade abre a página no idioma do jogo', (t) async {
    await abre(t);
    await t.scrollUntilVisible(find.byKey(const Key('conta_termos')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Termos e Privacidade'), findsOneWidget);
    addTearDown(() => idiomaAtual.value = Idioma.ptBR);
    expect('$enderecoTermos', endsWith('/privacidade?idioma=pt-BR'));
    idiomaAtual.value = Idioma.en;
    expect('$enderecoTermos', endsWith('/privacidade?idioma=en'));
  });
}
