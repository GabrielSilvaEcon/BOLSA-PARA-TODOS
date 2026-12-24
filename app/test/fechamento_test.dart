import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/fechamento.dart';

Map<String, dynamic> tela(int seg, {String modo = 'replay', bool pausada = false}) => {'modo': modo, 'seg': seg, 'fase_key': '1-$modo', 'pausada': pausada};

void main() {
  testWidgets('fechamento: faixa dos 60 e 30 s, selo do leilão, 10…1 e mercado fechado', (t) async {
    final k = GlobalKey<AvisoFechamentoState>();
    await t.pumpWidget(MaterialApp(home: Scaffold(backgroundColor: Colors.black, body: AvisoFechamento(key: k))));
    final a = k.currentState!;
    a.atualizar(tela(62));
    await t.pump();
    expect(find.byKey(const Key('aviso_fechamento')), findsNothing);
    a.atualizar(tela(60));
    await t.pump();
    expect(find.byKey(const Key('aviso_fechamento')), findsNothing); // sem aviso de 60 s
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('aviso_fechamento')), findsNothing);
    expect(find.byKey(const Key('selo_leilao')), findsNothing);
    a.atualizar(tela(31));
    a.atualizar(tela(30));
    await t.pump();
    expect(find.byKey(const Key('aviso_fechamento')), findsOneWidget);
    expect(find.bySemanticsLabel('Reta final: lucro 2x no placar'), findsOneWidget);
    expect(find.byKey(const Key('selo_leilao')), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    // pausa do setup: nada de contagem
    a.atualizar(tela(10, pausada: true));
    await t.pump();
    expect(find.byKey(const Key('contagem_fechamento')), findsNothing);
    a.atualizar(tela(10));
    await t.pump();
    expect(find.text('10'), findsWidgets);
    await t.pump(const Duration(milliseconds: 300));
    a.atualizar(tela(9));
    await t.pump();
    expect(find.text('9'), findsWidgets);
    expect(find.text('10'), findsNothing);
    await t.pump(const Duration(seconds: 1));
    a.atualizar(tela(0, modo: 'resultado'));
    await t.pump();
    expect(find.byKey(const Key('mercado_fechado')), findsOneWidget);
    expect(find.byKey(const Key('selo_leilao')), findsNothing);
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('mercado_fechado')), findsNothing);
    // de novo no resultado: não repete
    a.atualizar(tela(0, modo: 'resultado'));
    await t.pump();
    expect(find.byKey(const Key('mercado_fechado')), findsNothing);
  });
}
