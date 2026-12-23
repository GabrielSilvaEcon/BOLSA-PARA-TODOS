import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/compartilhar.dart';
import 'package:tickerhunters/resultado_partida.dart';

void main() {
  testWidgets('a imagem compartilhada tem a tela inteira, mais alta que o celular', (t) async {
    t.view.physicalSize = const Size(400, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    esperaCaptura = const Duration(milliseconds: 300);
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }))));
    final filhos = [for (var i = 0; i < 12; i++) Container(height: 150, color: Colors.blue, child: Text('bloco $i'))];
    await t.runAsync(() async {
      compartilharConteudo(ctx, filhos, 'x').catchError((_) {}); // o share do sistema não existe no teste; a foto vem antes
      for (var i = 0; i < 200 && ultimaCaptura == null; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        await t.pump();
      }
    });
    await t.pump();
    expect(ultimaCaptura, isNotNull);
    expect(ultimaCaptura!.height, greaterThan(12 * 150)); // nada cortado: 1800+ de altura num "celular" de 700
  });

  test('cada tela do carrossel tem um texto próprio', () {
    final r = ResultadoPartida(
        estado: 'vitoria', pnl: 1, pct: 1, pontos: 1, placar: const [], operacoes: const [], vitorias: 1, derrotas: 0, empates: 0, compras: 1, vendas: 0,
        ticker: 'X', nome: 'X', periodo: '', variacao: 0, precoFinal: 1, velas: const [], trofeus: null, xp: null);
    final textos = {for (final t in ['resultado', 'operacoes', 'analise', 'mentor', 'raiox']) textoDaTela(t, r)};
    expect(textos.length, 5);
  });
}
