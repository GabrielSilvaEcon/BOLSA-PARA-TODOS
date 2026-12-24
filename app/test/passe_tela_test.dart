import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/passe_tela.dart';

Map<String, dynamic> _passe({bool premium = false, bool pego = false}) => {
      'temp': '2026-12', 'pts': 70, 'nivel': 2, 'niveis': 20, 'pontos_nivel': 30, 'no_nivel': 10, 'premium': premium, 'preco_premium': 600,
      'pontos': {'vitoria': 10, 'empate': 6, 'derrota': 4},
      'linhas': [
        for (var n = 1; n <= 20; n++)
          {
            'nivel': n,
            'g': {'tipo': 'ts', 'valor': 200, 'pego': pego && n == 1, 'pode': n <= 2 && !(pego && n == 1)},
            'p': {'tipo': 'item', 'id': 'velas_retro', 'pego': false, 'pode': premium && n <= 2},
          }
      ],
    };

class _ApiFalsa extends Api {
  _ApiFalsa() : super(tokenAtual: () => null);
  final pedidos = <String>[];
  @override
  Future<Map<String, dynamic>> get(String caminho) async => _passe();
  @override
  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) async {
    pedidos.add(caminho);
    if (caminho == '/passe/premium') return {'ok': true, 'passe': _passe(premium: true)};
    return {'tipo': 'ts', 'valor': 200, 'passe': _passe(pego: true)};
  }
}

/// Os brilhos do Pass não param: espera um tempo em vez de esperar tudo parar.
Future<void> passa(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('mostra o nível, pega prêmio grátis e ativa o premium', (t) async {
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: PasseTela(api: api)));
    await passa(t);
    expect(find.descendant(of: find.byKey(const Key('passe_nivel')), matching: find.text('2')), findsOneWidget);
    await t.tap(find.byKey(const Key('passe_g_1')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 3200));
    await t.pump(const Duration(milliseconds: 100));
    expect(api.pedidos, ['/passe/resgatar']);
    expect(find.text('+200 T\$'), findsOneWidget);
    await t.tap(find.byKey(const Key('revelacao_ok')));
    await passa(t);
    await t.tap(find.byKey(const Key('passe_premium')));
    await passa(t);
    await t.ensureVisible(find.byKey(const Key('passe_confirmar')));            // deitado, a janela rola até o botão
    await passa(t);
    await t.tap(find.byKey(const Key('passe_confirmar')));
    await passa(t);
    expect(find.text('PREMIUM ATIVADO!'), findsOneWidget);
    expect(find.text('2 prêmios premium já estão esperando você.'), findsOneWidget);
    await t.tap(find.byKey(const Key('passe_festa_ok')));
    await passa(t);
    expect(find.text('👑 Passe Premium ativo'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
