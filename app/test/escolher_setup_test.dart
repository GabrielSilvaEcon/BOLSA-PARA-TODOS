import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/setups.dart';

Map<String, dynamic> _s(String id, String nome, String rar, String tipo, String dir, String reg, {bool eq = false}) => {
      'id': id, 'nome': nome, 'raridade': rar, 'tipo': tipo, 'direcao': dir, 'regiao': reg, 'subtitulo': 'Sub $nome', 'stop_texto': 'Stop $nome', 'alvo_texto': 'Alvo $nome',
      'caracteristicas': ['Condição A', 'Condição B', 'Condição C'], 'cores': {'principal': '#2EE59D', 'brilho': '#FFD76A'}, 'assets': {'carta': null}, 'equipado': eq, 'fonte_regra': '',
    };

Map<String, dynamic> _dados() => {
      'limite': 3,
      'itens': [
        _s('martelo', 'Martelo', 'comum', 'candle', 'compra', 'Suporte / Zona de alta', eq: true),
        _s('engolfo_alta', 'Engolfo de Alta', 'rara', 'candle', 'compra', 'Suporte / Zona de alta'),
        _s('estrela_cadente', 'Estrela Cadente', 'comum', 'candle', 'venda', 'Resistência / Zona de baixa'),
        _s('turtle_trading', 'Turtle Trading', 'epica', 'estrategia', 'ambos', 'Qualquer região'),
        _s('larry_williams', 'Larry Williams', 'epica', 'estrategia', 'ambos', 'Qualquer região'),
        _s('mark_minervini', 'Mark Minervini', 'epica', 'estrategia', 'compra', 'Qualquer região'),
        _s('setup_classico', 'Setup Clássico', 'epica', 'estrategia', 'compra', 'Qualquer região'),
        _s('ind_ifr', 'IFR', 'comum', 'indicador', 'ambos', 'Qualquer região'),
      ],
    };

Future<void> _abre(WidgetTester t, Size tela) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  final api = Api(tokenAtual: () => null);
  await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (ctx) => TextButton(onPressed: () => escolherSetups(ctx, api, inicial: _dados()), child: const Text('abrir'))))));
  await t.tap(find.text('abrir'));
  await t.pumpAndSettle();
}

Finder _carta(String nome) => find.ancestor(of: find.text(nome).first, matching: find.byType(GestureDetector)).first;

/// Arrasta o carrossel até a carta aparecer.
Future<void> _ate(WidgetTester t, String nome) async {
  bool visivel() {
    if (find.text(nome).evaluate().isEmpty) return false;
    final x = t.getCenter(_carta(nome)).dx;
    return x > 60 && x < t.view.physicalSize.width - 60;
  }
  await t.ensureVisible(find.byType(PageView));
  await t.pumpAndSettle();
  for (var i = 0; i < 8 && !visivel(); i++) {
    await t.dragFrom(t.getTopLeft(find.byType(PageView)) + const Offset(30, 60), const Offset(-200, 0));
    await t.ensureVisible(find.byType(PageView));
    await t.pumpAndSettle();
  }
}

void main() {
  for (final tela in [const Size(390, 800), const Size(900, 700)]) {
    testWidgets('pop-up Meus Setups desenha sem estourar o layout em ${tela.width.toInt()}x${tela.height.toInt()}', (t) async {
      await _abre(t, tela);
      expect(t.takeException(), isNull);
      expect(find.text('Meus Setups'), findsOneWidget);
      expect(find.byType(PageView), findsOneWidget);                 // a escolha é num carrossel
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Martelo'), findsOneWidget);
    });
  }

  testWidgets('escolha no carrossel: 1 de cada tipo (candle, estratégia, indicador); outro do mesmo tipo troca; Confirmar só com os três', (t) async {
    await _abre(t, const Size(390, 800));
    expect(find.text('Escolha 1 de cada tipo'), findsOneWidget);
    await _ate(t, 'Engolfo de Alta');
    await t.tapAt(t.getTopLeft(_carta('Engolfo de Alta')) + const Offset(40, 40));
    await t.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);                       // trocou o martelo
    await _ate(t, 'Turtle Trading');
    await t.tapAt(t.getTopLeft(_carta('Turtle Trading')) + const Offset(40, 40));
    await t.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('Escolha 1 de cada tipo'), findsOneWidget);
    await _ate(t, 'IFR');
    await t.tapAt(t.getTopLeft(_carta('IFR')) + const Offset(40, 40));
    await t.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('Confirmar Setups'), findsOneWidget);
    expect(find.text('EM USO'), findsWidgets);
  });

  testWidgets('segurar a carta por 2 segundos abre o verso virado e NÃO marca nem desmarca o setup', (t) async {
    await _abre(t, const Size(390, 800));
    await _ate(t, 'Engolfo de Alta');
    final g = await t.startGesture(t.getTopLeft(_carta('Engolfo de Alta')) + const Offset(40, 40));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 1000));
    await t.pump(const Duration(milliseconds: 1100));
    await g.up();
    await t.pumpAndSettle();
    expect(find.textContaining('Toque na carta para voltar à frente'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    await t.tap(find.text('Fechar'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
