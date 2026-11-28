import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/grafico/grafico.dart';
import 'package:tickerhunters/tempos_vivo.dart';

class _ApiFalsa extends Api {
  _ApiFalsa() : super(tokenAtual: () => null);
  final pedidos = <String>[];
  @override
  Future<Map<String, dynamic>> get(String caminho) async {
    pedidos.add(caminho);
    if (caminho.contains('tf=1h')) throw ApiErro('Sem dados agora.');
    return {
      'moeda': 'BTC',
      'tf': caminho.split('tf=').last,
      'candles': [
        for (var i = 0; i < 60; i++) {'t': '10:${(i % 60).toString().padLeft(2, '0')}', 'o': 30 + i * 0.01, 'h': 30.5 + i * 0.01, 'l': 29.5 + i * 0.01, 'c': 30.2 + i * 0.01, 'v': 5.0, 'fechado': i < 59}
      ],
      'atrasado': false,
    };
  }
}

void main() {
  testWidgets('contexto ao vivo: abre em 5m, só para olhar, troca de tempo e mostra o erro sem quebrar', (t) async {
    t.view.physicalSize = const Size(900, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: TemposVivo(api: api, base: '/trade/salas/abc'))));
    await t.pump(const Duration(milliseconds: 400));
    expect(api.pedidos.first, '/trade/salas/abc/contexto?tf=5m');
    expect(find.text('Contexto · BTC'), findsOneWidget);
    expect(find.textContaining('Só para olhar'), findsOneWidget);
    for (final tf in ['1m', '5m', '15m', '1h']) {
      expect(find.text(tf), findsOneWidget, reason: tf);
    }
    final g = t.widget<GraficoNativo>(find.byType(GraficoNativo));
    expect(g.somenteLeitura, isTrue);
    expect(g.desenhos, isEmpty);                                                // nada de desenhar aqui
    await t.tap(find.text('15m'));
    await t.pump(const Duration(milliseconds: 400));
    expect(api.pedidos.last, '/trade/salas/abc/contexto?tf=15m');
    await t.tap(find.text('1h'));                                               // o servidor falhou: mostra o motivo, sem estourar
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Sem dados agora.'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());                                       // desmonta (cancela o relógio de 5 s)
  });
}
