import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/conta.dart';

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
  for (final tela in const [Size(390, 844), Size(360, 640)]) {
    for (final comSenha in [true, false]) {
      testWidgets('Configurações (${tela.width.toInt()}x${tela.height.toInt()}, ${comSenha ? 'com senha' : 'Google'}) mostra dados, segurança, atividades e privacidade sem estourar', (t) async {
        t.view.physicalSize = tela;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final api = _ApiFalsa();
        final trocas = <String>[];
        await t.pumpWidget(MaterialApp(
          home: ContaTela(api: api, seguranca: SegurancaConta(alterarSenha: (n) async => trocas.add(n), sairOutros: () async {}, entraComSenha: () => comSenha)),
        ));
        await t.pump(const Duration(milliseconds: 300));
        final rol = find.byType(Scrollable).first;
        for (final txt in ['Dados da conta', 'ana@x.com', '05/01/2026', 'Google', 'Mostrar conquistas', 'Segurança', 'Nome atualizado', 'Privacidade e seus dados', 'Sair da conta']) {
          await t.scrollUntilVisible(find.text(txt), 120, scrollable: rol);
          expect(find.text(txt), findsWidgets, reason: txt);
          if (txt == 'Segurança') {
            // a caixa de senha fica logo abaixo de Segurança (confere aqui: rolando até o fim, a lista desmonta o que ficou lá em cima)
            if (comSenha) await t.scrollUntilVisible(find.text('Alterar senha').first, 120, scrollable: rol);
            expect(find.text('Alterar senha'), comSenha ? findsWidgets : findsNothing);
          }
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('trocar nome chama o servidor; senha curta ou diferente não chega ao Supabase', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    final trocas = <String>[];
    await t.pumpWidget(MaterialApp(home: ContaTela(api: api, seguranca: SegurancaConta(alterarSenha: (n) async => trocas.add(n), sairOutros: () async {}, entraComSenha: () => true))));
    await t.pump(const Duration(milliseconds: 300));
    await t.enterText(find.widgetWithText(TextField, 'Nome'), 'Ana Paula');
    await t.tap(find.text('Salvar nome'));
    await t.pump(const Duration(milliseconds: 500));
    expect(api.posts.single, contains('/conta/nome'));
    expect(api.posts.single, contains('Ana Paula'));
    FocusManager.instance.primaryFocus?.unfocus(); // some a alça do cursor, que ficava embaixo do dedo do teste
    await t.pump(const Duration(milliseconds: 300));
    final rol = find.byType(Scrollable).first;
    await t.scrollUntilVisible(find.text('Nova senha (mínimo 8 caracteres)'), 120, scrollable: rol);
    await t.enterText(find.widgetWithText(TextField, 'Nova senha (mínimo 8 caracteres)'), 'curta');
    await t.enterText(find.widgetWithText(TextField, 'Repita a nova senha'), 'curta');
    await t.ensureVisible(find.widgetWithText(FilledButton, 'Alterar senha'));
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Alterar senha'), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 500));
    expect(trocas, isEmpty);
    await t.pump(const Duration(seconds: 6));      // o aviso (SnackBar) some e para de cobrir o botão
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.widgetWithText(TextField, 'Nova senha (mínimo 8 caracteres)'), 'senhaboa123');
    await t.enterText(find.widgetWithText(TextField, 'Repita a nova senha'), 'senhaboa123');
    await t.ensureVisible(find.widgetWithText(FilledButton, 'Alterar senha'));
    await t.pump();
    final bt = find.widgetWithText(FilledButton, 'Alterar senha');
    t.widget<FilledButton>(bt).onPressed!();     // o toque em si já é coberto pelo botão "Salvar nome"; aqui vale a regra de senha
    await t.pump(const Duration(milliseconds: 500));
    expect(trocas, ['senhaboa123']);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('privacidade do perfil: grava na hora e volta ao que era se o servidor recusar', (t) async {
    t.view.physicalSize = const Size(390, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: ContaTela(api: api, seguranca: SegurancaConta(entraComSenha: () => false))));
    await t.pump(const Duration(milliseconds: 300));
    bool ligado() => t.widget<Switch>(find.byKey(const Key('priv_mostrar_bio'))).value;
    await t.tap(find.byKey(const Key('priv_mostrar_bio')));
    await t.pump(const Duration(milliseconds: 300));
    expect(api.posts.single, startsWith('/perfil '));
    expect(api.corpos.single!.keys, ['privacidade'], reason: 'não mexe no nome, na bio nem no avatar');
    expect((api.corpos.single!['privacidade'] as Map)['mostrar_bio'], false);
    expect((api.corpos.single!['privacidade'] as Map)['mostrar_historico'], false, reason: 'o que já estava escolhido continua');
    expect(ligado(), false);
    api.recusa = true;
    await t.tap(find.byKey(const Key('priv_mostrar_bio')));
    await t.pump(const Duration(milliseconds: 300));
    expect(ligado(), false);
    expect(find.text('Não consegui salvar agora.'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pump(const Duration(seconds: 1));
    api.recusa = false;
    await t.tap(find.byKey(const Key('priv_visivel')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Só amigos').last);
    await t.pump(const Duration(milliseconds: 400));
    expect((api.corpos.last!['privacidade'] as Map)['visivel'], 'amigos');
    expect(t.takeException(), isNull);
  });

  testWidgets('sair da conta pergunta antes', (t) async {
    t.view.physicalSize = const Size(390, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var saiu = 0;
    await t.pumpWidget(MaterialApp(home: ContaTela(api: _ApiFalsa(), seguranca: SegurancaConta(entraComSenha: () => false, sairTudo: () async => saiu++))));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('conta_sair')));
    await t.pump(const Duration(milliseconds: 300));
    expect(saiu, 0);
    await t.tap(find.text('Sim, sair'));
    await t.pump(const Duration(milliseconds: 300));
    expect(saiu, 1);
  });
}
