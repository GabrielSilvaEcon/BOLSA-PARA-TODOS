import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/ativo_carteira.dart';
import 'package:tickerhunters/cla/cla_inicio.dart' show ClaInicio;
import 'package:tickerhunters/compra.dart';
import 'package:tickerhunters/treino/treino_tela.dart';
import 'package:tickerhunters/grafico_tela.dart';
import 'package:tickerhunters/navegacao.dart';
import 'package:tickerhunters/som.dart';
import 'package:tickerhunters/treino_grafico.dart';

import 'grafico_treino_test.dart' show serie, exercicio;

const _petr = {'ticker': 'PETR4', 'nome': 'Petrobras', 'setor': 'Petróleo'};
const _btc = {'tipo': 'cripto', 'id': 'bitcoin', 'ticker': 'BTC', 'nome': 'Bitcoin'};

/// A Carteira sem a área de Análise: a busca e o gráfico ficam na compra e na posição; o Treino Gráfico, no botão Treino.
class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final pedidos = <String>[];
  final ordens = <Map?>[];
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    if (c == '/carteira/ordem') ordens.add(corpo);
    return {'ok': true, 'novos': []};
  }

  @override
  Future<Map<String, dynamic>> get(String c) async {
    pedidos.add(c);
    if (c == '/treino/grafico') return {'graficos': [exercicio()]};
    if (c.startsWith('/mercado/busca')) {
      final t = Uri.parse(c).queryParameters['texto']!.toLowerCase();
      return {'itens': [for (final a in [_petr, _btc]) if ('${a['ticker']} ${a['nome']}'.toLowerCase().contains(t)) a]};
    }
    if (c.startsWith('/carteira/preco')) return {'ativo': 'PETR4', 'rotulo': 'Petrobras · PETR4', 'px': 40.63};
    if (c.contains('/historico')) return {'serie': serie(30)};
    if (c.startsWith('/mercado/')) return {'nome': 'Petrobras', 'setor': 'Petróleo e Gás', 'preco': 40.63, 'var_dia': 1.2, 'serie': serie(250), 'fonte': 'Yahoo Finance'};
    if (c == '/carteira') return {'comecou': true, 'patrimonio': 11240.5, 'disponivel': 3200.0, 'investido': 8040.5, 'posicoes': []};
    return {};
  }
}

Future<void> _passar(WidgetTester t, [int n = 5]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _foto(WidgetTester t, String nome) async {
  final pasta = Platform.environment['RES_FOTO'];
  if (pasta == null) return;
  await _passar(t, 8);
  final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('foto')));
  await t.runAsync(() async {
    final d = await (await b.toImage(pixelRatio: 1.5)).toByteData(format: ui.ImageByteFormat.png);
    File('$pasta/$nome.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}

Future<void> _montar(WidgetTester t, Widget w) async {
  SharedPreferences.setMockInitialValues({'musica_ligada': false});
  t.view.physicalSize = const Size(393 * 2, 873 * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
      key: const Key('foto'),
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: const Color(0xFF070D26), fontFamily: 'Nunito'), home: w)));
  await _passar(t);
}

void main() {
  setUpAll(() async {
    final m = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    for (final c in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers', 'xyz.luan/audioplayers.global/events']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    Som.ligado.value = false;
    Musica.ligada.value = false;
    for (final (fam, arqs) in const [('Nunito', ['Nunito-SemiBold', 'Nunito-Black']), ('Baloo2', ['Baloo2-ExtraBold']), ('Lilita', ['LilitaOne-Regular'])]) {
      final l = FontLoader(fam);
      for (final a in arqs) {
        l.addFont(rootBundle.load('assets/fonts/$a.ttf'));
      }
      await l.load();
    }
  });

  testWidgets('compra: acha pelo nome, mostra preço e gráfico, abre o gráfico completo e volta', (t) async {
    final api = _Api();
    await _montar(t, Scaffold(backgroundColor: const Color(0xFF070D26), body: CompraTela(api: api)));
    await t.enterText(find.byKey(const Key('compra_ativo')), 'petrob');
    await _passar(t);
    expect(find.text('Petrobras'), findsOneWidget);
    await _foto(t, 'compra_busca');
    await t.tap(find.byKey(const Key('sugestao_PETR4')));
    await _passar(t);
    expect(t.widget<TextField>(find.byKey(const Key('compra_ativo'))).controller!.text, 'PETR4'); // o código entrou no campo e a lista saiu
    expect(find.byKey(const Key('sugestao_PETR4')), findsNothing);
    expect(find.text('R\$ 40,63'), findsWidgets);
    expect(api.pedidos, contains('/mercado/acao/PETR4/historico?periodo=1m'));
    await _foto(t, 'compra_grafico');
    await t.ensureVisible(find.byKey(const Key('ver_grafico')));
    await t.pump();
    await t.tap(find.byKey(const Key('ver_grafico')));
    await _passar(t);
    expect(find.byType(GraficoTela), findsOneWidget);
    expect(find.byKey(const Key('graf_simular')), findsNothing);
    expect(find.text('TREINAR ANÁLISE'), findsNothing);
    await t.ensureVisible(find.byKey(const Key('graf_voltar')));
    await t.pump();
    await _foto(t, 'compra_grafico_completo');
    await t.tap(find.byKey(const Key('graf_voltar')));
    await _passar(t);
    expect(find.byType(GraficoTela), findsNothing);
    expect(find.byType(CompraTela), findsOneWidget);
    // escreveu só o nome e foi direto confirmar: usa o código do único que combina
    await t.ensureVisible(find.byKey(const Key('compra_ativo')));
    await t.pump();
    await t.enterText(find.byKey(const Key('compra_ativo')), 'bitcoin');
    await _passar(t);
    expect(find.byKey(const Key('ver_grafico')), findsNothing); // o gráfico era do ativo anterior
    await t.enterText(find.byType(TextField).last, '2');
    await t.ensureVisible(find.byKey(const Key('ordem_confirmar')));
    await t.pump();
    await t.tap(find.byKey(const Key('ordem_confirmar')));
    await _passar(t, 2);
    expect(api.ordens.single, {'ativo': 'BTC', 'qtd': 2.0, 'lado': 'C'});
    expect(t.takeException(), isNull);
    await _passar(t, 30);
  });

  testWidgets('posição de cripto na Carteira também tem gráfico', (t) async {
    final api = _Api();
    await _montar(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => abrirAtivoCarteira(c, api, {'id': 'CRIPTO:BTC', 'nome': 'Bitcoin · BTC', 'classe': 'cripto', 'qtd': 0.14, 'valor': 4250.3, 'pct': 0.024, 'preco': 1}), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await _passar(t);
    expect(api.pedidos, contains('/mercado/cripto/bitcoin/historico?periodo=1m'));
    await t.ensureVisible(find.byKey(const Key('ver_grafico')));
    await t.pump();
    await _foto(t, 'posicao');
    await t.tap(find.byKey(const Key('ver_grafico')));
    await _passar(t);
    expect(t.widget<GraficoTela>(find.byType(GraficoTela)).caminho, '/mercado/cripto/bitcoin');
    expect(t.takeException(), isNull);
  });

  testWidgets('posição: vender uma fração manda só o que se tem; trocar de período busca a série', (t) async {
    final api = _Api();
    await _montar(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => abrirAtivoCarteira(c, api, {'id': 'CRIPTO:BTC', 'nome': 'Bitcoin · BTC', 'classe': 'cripto', 'qtd': 0.14, 'valor': 4250.3, 'pct': 0.024, 'preco': 1000}), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await _passar(t);
    await t.tap(find.byKey(const Key('per_1a')));
    await _passar(t);
    expect(api.pedidos, contains('/mercado/cripto/bitcoin/historico?periodo=1a'));
    await t.ensureVisible(find.byKey(const Key('lado_V')));
    await t.tap(find.byKey(const Key('lado_V')));
    await t.pump();
    expect(find.text('R\$ 140,00'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('ordem_confirmar')));
    await t.tap(find.byKey(const Key('ordem_confirmar')));
    await _passar(t, 2);
    expect(api.ordens.single, {'ativo': 'BTC', 'qtd': 0.14, 'lado': 'V'});
    expect(t.takeException(), isNull);
    await _passar(t, 30);
  });

  testWidgets('menu: Clã no lugar da Carteira, que está desligada; e o Treino Gráfico abre pelo botão Treino', (t) async {
    final api = _Api();
    await _montar(t, Principal(api: api));
    expect(find.text('Mercado'), findsNothing);
    expect(find.text('Carteira'), findsNothing);
    expect(find.byType(ClaInicio), findsNothing); // escondido, o clã não consulta o servidor
    await t.tap(find.byKey(const Key('nav_6')));
    await _passar(t);
    expect(find.byType(ClaInicio), findsOneWidget);
    expect(find.byKey(const Key('cla_voltar')), findsNothing);
    expect(api.pedidos.where((p) => p.startsWith('/carteira') || p.startsWith('/mercado')), isEmpty);
    abrirAba(0);
    await _passar(t);
    await t.tap(find.text('TREINO'));
    await _passar(t);
    expect(find.byType(TreinoTela), findsOneWidget);
    await _foto(t, 'treino');
    await t.ensureVisible(find.text('Treino Gráfico'));
    await t.pump();
    await t.tap(find.text('Treino Gráfico'));
    await _passar(t);
    expect(find.byType(TreinoGraficoTela), findsOneWidget);
    await _foto(t, 'treino_grafico');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
