import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/social.dart';

class _Api extends Api {
  _Api(this.pedidos) : super(tokenAtual: () => null);
  final List<String> pedidos;
  @override
  Future<Map<String, dynamic>> get(String c) async {
    pedidos.add(c);
    if (c == '/social') return {'amigos': [], 'convites': [], 'recebidos': [], 'enviados': []};
    if (c.startsWith('/ranking/')) {
      final eu = {'pos': 1, 'nome': 'leo', 'valor': 910, 'eu': true, 'divisao': {'id': 'prata', 'nome': 'Prata'}};
      return {'total': 1, 'linhas': [eu], 'eu': eu};
    }
    return {};
  }
}

void main() => testWidgets('Amigos: a aba Ranking mostra só o ranking entre amigos', (t) async {
      t.view.physicalSize = const Size(393 * 3, 873 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final p = <String>[];
      await t.pumpWidget(MaterialApp(home: SocialTela(api: _Api(p))));
      await t.pump(const Duration(seconds: 1));
      expect(p.any((c) => c.startsWith('/ranking/')), isFalse); // só busca quando abre a aba
      await t.tap(find.byKey(const Key('social_aba_1')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(p.where((c) => c.startsWith('/ranking/')).every((c) => c.contains('filtro=amigos')), isTrue);
      expect(find.byKey(const Key('rk_sua_posicao')), findsOneWidget);
      expect(find.byKey(const Key('rk_titulo')), findsNothing); // sem o topo da aba do menu
      expect(t.takeException(), isNull);
    });
