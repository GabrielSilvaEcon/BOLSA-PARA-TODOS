import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tickerhunters/config.dart';
import 'package:tickerhunters/links_email.dart';
import 'package:tickerhunters/login.dart';
import 'package:tickerhunters/senha_nova.dart';

void main() {
  tearDown(() => (escolhendoSenha.value = false, linkVencido.value = false));

  test('no celular, o link do e-mail volta para o app; e só o de trocar senha pede a senha nova', () {
    expect(linkDoEmail, linkGoogleApp);
    aoMudarSessao(AuthChangeEvent.signedIn);
    aoMudarSessao(AuthChangeEvent.userUpdated);
    expect(escolhendoSenha.value, isFalse);
    aoMudarSessao(AuthChangeEvent.passwordRecovery);
    aoMudarSessao(AuthChangeEvent.tokenRefreshed);
    expect(escolhendoSenha.value, isTrue);
  });

  test('só link vencido ou de outro aparelho avisa; queda de rede não', () {
    aoFalharLink(AuthException('sem rede'));
    aoFalharLink(Exception('x'));
    expect(linkVencido.value, isFalse);
    aoFalharLink(AuthException('Email link is invalid or has expired', statusCode: 'otp_expired'));
    expect(linkVencido.value, isTrue);
    linkVencido.value = false;
    aoFalharLink(AuthException('Code verifier could not be found in local storage.'));
    expect(linkVencido.value, isTrue);
  });

  testWidgets('a tela de entrar explica o link vencido', (t) async {
    await t.pumpWidget(const MaterialApp(home: LoginTela()));
    linkVencido.value = true;
    await t.pump();
    expect(find.textContaining('Este link não vale mais'), findsOneWidget);
  });

  for (final tela in const [Size(390, 844), Size(360, 640)]) {
    testWidgets('senha nova (${tela.width.toInt()}x${tela.height.toInt()}): confere, grava e entra no jogo', (t) async {
      t.view.physicalSize = tela;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      escolhendoSenha.value = true;
      final gravadas = <String>[];
      Object? erro;
      await t.pumpWidget(MaterialApp(home: SenhaNovaTela(alterar: (n) async => erro != null ? throw erro : gravadas.add(n))));
      Future<void> tenta(String a, String b) async {
        await t.enterText(find.descendant(of: find.byKey(const Key('nova_senha')), matching: find.byType(EditableText)), a);
        await t.enterText(find.descendant(of: find.byKey(const Key('nova_confirma')), matching: find.byType(EditableText)), b);
        await t.ensureVisible(find.byKey(const Key('nova_salvar')));
        await t.tap(find.byKey(const Key('nova_salvar')));
        await t.pump();
        await t.pump();
      }

      await tenta('curta', 'curta');
      expect(find.textContaining('pelo menos 8'), findsOneWidget);
      await tenta('senha-boa-1', 'senha-boa-2');
      expect(find.text('As senhas não são iguais.'), findsOneWidget);
      erro = AuthException('New password should be different from the old password.', code: 'same_password');
      await tenta('senha-boa-1', 'senha-boa-1');
      expect(find.textContaining('Essa já é a sua senha'), findsOneWidget);
      expect(gravadas, isEmpty);
      expect(escolhendoSenha.value, isTrue);
      erro = null;
      await tenta('senha-boa-1', 'senha-boa-1');
      expect((gravadas.single, escolhendoSenha.value), ('senha-boa-1', false));
      expect(t.takeException(), isNull);
    });
  }
}
