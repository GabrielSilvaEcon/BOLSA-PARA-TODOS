import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/escola/controle.dart';
import 'package:tickerhunters/escola/escola.dart';
import 'package:tickerhunters/escola/grafico_escola.dart';
import 'package:tickerhunters/escola/mercado_treino.dart';
import 'package:tickerhunters/escola/passos.dart';
import 'package:tickerhunters/escola/resultado_treino.dart';
import 'package:tickerhunters/velas_ouro.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('os 14 itens estão na ordem pedida, fundamentos antes do avançado', () {
    final titulos = [...moduloGrafico.map((e) => e.$1.titulo), ...moduloPartida.map((p) => p.titulo)].where((t) => RegExp(r'^\d+ ·').hasMatch(t)).toList();
    final nums = titulos.map((t) => int.parse(t.split(' ').first)).toList();
    expect(nums, List.generate(14, (i) => i + 1));
  });

  test('o gráfico de ensino confere os toques de cada tarefa', () {
    final velas = MercadoTreino.gerarVelas().sublist(14, MercadoTreino.nHistorico);
    const s = Size(400, 300);
    final g = GraficoEscola(velas: velas, visao: const VisaoGrafico(niveis: true));
    final ge = Geometria(g, s);
    expect(g.acertou(TarefaGrafico.ultimaVela, Offset(ge.x(velas.length - 1), 150), s), isTrue);
    expect(g.acertou(TarefaGrafico.ultimaVela, const Offset(10, 150), s), isFalse);
    expect(g.acertou(TarefaGrafico.suporte, Offset(200, ge.y(20.0)), s), isTrue);
    expect(g.acertou(TarefaGrafico.resistencia, Offset(200, ge.y(20.0)), s), isFalse);
    final iv = velas.indexWhere((v) => (v['c'] as num) > (v['o'] as num));
    final v = velas[iv];
    expect(g.acertou(TarefaGrafico.velaVerde, Offset(ge.x(iv), ge.y(((v['o'] as num) + (v['c'] as num)) / 2)), s), isTrue);
    final lupa = GraficoEscola(velas: velas, visao: const VisaoGrafico(lupa: true));
    final gl = Geometria(lupa, s);
    expect(lupa.acertou(TarefaGrafico.pavio, Offset(200, gl.yLupa(20.9)), s), isTrue);
    expect(lupa.acertou(TarefaGrafico.pavio, Offset(200, gl.yLupa(20.4)), s), isFalse); // isso é o corpo
  });

  test('vindo do Mentor, a partida guiada pula a explicação e para no passo que ele mandou treinar', () async {
    final m = MercadoTreino(segPorVela: 1);
    final c = ControleEscola(m, foco: 'p_stop', limiteDemora: const Duration(hours: 1));
    expect(c.passo.id, 'p_dir'); // as jogadas que montam a operação continuam
    m.confirmarEstrategia('alta');
    await Future<void>.delayed(Duration.zero);
    expect(c.passo.id, 'p_compra'); // pulou mesa, comprar/vender, valor e saldo
    m.acao({'tipo': 'mercado', 'direcao': 'alta', 'q': 100});
    m.revelarUma();
    m.revelarUma();
    m.revelarUma();
    await Future<void>.delayed(Duration.zero);
    expect(c.passo.id, 'p_stop'); // pulou a explicação do lucro
    expect(c.emFoco, isTrue);
    m.acao({'tipo': 'definir_stop', 'preco': 20.5});
    expect(c.passo.id, 'p_alvo'); // depois do foco segue normal
    expect(c.emFoco, isFalse);
    c.dispose();
  });

  test('a partida guiada avança com as jogadas, segura o relógio e percebe a dificuldade', () {
    final m = MercadoTreino(segPorVela: 1);
    final c = ControleEscola(m, limiteDemora: const Duration(hours: 1));
    expect(c.passo.id, 'p_dir');
    c.erro();
    c.erro();
    expect(c.dificuldade, isTrue);
    expect(c.texto, contains('💡'));
    m.confirmarEstrategia('alta');
    expect(c.passo.id, 'p_mesa');
    c.proximo(); // p_cv
    c.proximo(); // p_valor
    c.proximo(); // p_saldo
    c.proximo(); // p_compra
    expect(c.passo.espera, 'abriu');
    m.andar(10);
    expect(m.revelados, 0); // explicando: o relógio não anda
    c.voltar();
    expect(c.revisao, isTrue);
    c.continuar();
    m.acao({'tipo': 'mercado', 'direcao': 'alta', 'q': 100});
    expect(c.passo.id, 'p_anda');
    expect(m.rodando, isTrue);
    m.revelarUma();
    m.revelarUma();
    m.revelarUma();
    expect(c.passo.id, 'p_lucro');
    expect(m.rodando, isFalse);
    c.proximo();
    m.acao({'tipo': 'definir_stop', 'preco': 20.5});
    m.acao({'tipo': 'definir_alvo', 'preco': 22.0});
    expect(c.passo.id, 'p_relogio');
    c.proximo();
    expect(c.passo.id, 'p_livre');
    expect(m.rodando, isTrue);
    while (m.fase != 'fim') {
      m.revelarUma();
    }
    expect(c.terminou, isTrue);
    c.dispose();
  });

  test('onde a operação fechou, em palavras simples', () {
    expect(fechouOnde('alvo'), 'no seu alvo');
    expect(fechouOnde('stop'), 'no seu stop');
    expect(fechouOnde('manual'), 'quando você zerou');
  });

  testWidgets('módulo 1: errar duas vezes acende a resposta; acertar avança', (t) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final prog = ProgressoEscola(null);
    await t.pumpWidget(MaterialApp(home: ModuloGraficoTela(progresso: prog)));
    expect(find.text('1 · O que é o gráfico'), findsOneWidget);
    await t.tap(find.text('Próximo'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Toque na vela mais RECENTE do gráfico.'), findsOneWidget);
    final g = find.byType(GraficoEscola);
    final r = t.getRect(g);
    await t.tapAt(r.centerLeft + const Offset(4, 0)); // errado: a vela mais velha
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(seconds: 1));
    await t.tapAt(r.centerLeft + const Offset(6, 40));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('💡'), findsOneWidget);
    expect(find.textContaining('Olhe onde está brilhando'), findsOneWidget);
    await t.tapAt(r.centerRight - const Offset(3, 0));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('2 · Velas verdes e vermelhas'), findsOneWidget);
    expect(prog.passo, 'g_cores');
  });

  testWidgets('resultado do treino mostra a conta passo a passo e lembra que é fictício', (t) async {
    final m = MercadoTreino();
    m.confirmarEstrategia('alta');
    m.acao({'tipo': 'mercado', 'direcao': 'alta', 'q': 100});
    while (m.fase != 'fim') {
      m.revelarUma();
    }
    t.view.physicalSize = const Size(900, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ResultadoTreinoTela(fim: m.resumoFinal(), api: ApiTreino(m))));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Você comprou 100 ações'), findsOneWidget);
    expect(find.text('Fechou quando o tempo acabou'), findsOneWidget);
    expect(find.text('Treino não muda seu saldo nem o ranking.'), findsOneWidget);
    final p = t.widget<CustomPaint>(find.byKey(const Key('treino_grafico'))).painter! as PintorVelasOuro;
    expect(p.marcas.single.entrada, (m.operacoes.single['entrada'] as num).toDouble());
    expect(p.marcas.single.ate, lessThan(p.velas.length));
    expect(find.text('IR PARA O JOGO'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('resultado do treino: sem operação, várias operações e prejuízo, em telas pequenas', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    Map<String, dynamic> op(double v, String m) => {'direcao': 'baixa', 'q': 50, 'entrada': 38.2, 'saida': 39.0, 'val': v, 'motivo': m, 'de': 2, 'ate': 5};
    for (final z in const [Size(320, 568), Size(390, 844)]) {
      for (final ops in [<Map<String, dynamic>>[], [op(-40, 'stop')], [op(-40, 'stop'), op(25, 'alvo'), op(10, 'zerar')]]) {
        t.view.physicalSize = z;
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(MaterialApp(home: ResultadoTreinoTela(fim: {'total': ops.fold(0.0, (a, o) => a + (o['val'] as double)), 'operacoes': ops, 'velas': MercadoTreino().visiveis}, api: ApiTreino(MercadoTreino()))));
        await t.pump(const Duration(seconds: 2));
        expect(t.takeException(), isNull);
        expect(find.textContaining('nenhuma operação'), ops.isEmpty ? findsOneWidget : findsNothing);
      }
    }
  });
}
