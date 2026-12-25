import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/login.dart';

void main() {
  Future<void> toca(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  for (final tela in const [Size(390, 844), Size(360, 640), Size(820, 1180)]) {
    testWidgets('tela de entrar (${tela.width.toInt()}x${tela.height.toInt()}): Google, e-mail e criar conta, sem estourar', (t) async {
      t.view.physicalSize = tela;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(home: LoginTela()));
      expect(find.byKey(const Key('entrar_google')), findsOneWidget);
      expect(find.text('Entrar com o Google'), findsOneWidget);
      expect(find.text('Jogo educativo. Sem recomendação de compra ou venda.'), findsOneWidget);
      expect(find.byKey(const Key('entrar_termos')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await toca(t, find.byKey(const Key('entrar_email')));
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('Esqueci a senha'), findsOneWidget);
      await toca(t, find.byKey(const Key('entrar_enviar')));
      expect(find.textContaining('Informe um e-mail válido'), findsOneWidget);
      await toca(t, find.text('Quero criar uma conta'));
      expect(find.byKey(const Key('campo_nome')), findsOneWidget);
      expect(find.textContaining('Informe um e-mail válido'), findsNothing);
      expect(t.takeException(), isNull);

      // com o teclado aberto o quadro encolhe e rola
      t.view.viewInsets = FakeViewPadding(bottom: tela.height * .42);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      t.view.resetViewInsets();
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));

      // o voltar do celular fecha o quadro, não o app
      await t.binding.handlePopRoute();
      await t.pump();
      expect(find.byType(TextField), findsNothing);
      await toca(t, find.byKey(const Key('entrar_criar')));
      expect(find.byType(TextField), findsNWidgets(3));
      await t.tapAt(const Offset(3, 3));
      await t.pump();
      expect(find.byType(TextField), findsNothing);
    });
  }
}
