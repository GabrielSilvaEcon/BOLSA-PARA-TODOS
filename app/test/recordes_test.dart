import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/recordes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('bate só quando passa do recorde guardado', () async {
    expect(await Recordes.bater(Recordes.lucroPartida, 100), isTrue); // primeiro lucro já é recorde
    expect(await Recordes.bater(Recordes.lucroPartida, 80), isFalse);
    expect(await Recordes.bater(Recordes.lucroPartida, 100), isFalse); // empatar não vale
    expect(await Recordes.bater(Recordes.lucroPartida, 150), isTrue);
  });

  test('patrimônio: o primeiro valor só é guardado, sem festa', () async {
    expect(await Recordes.bater(Recordes.patrimonio, 1000, primeiraConta: false), isFalse);
    expect(await Recordes.bater(Recordes.patrimonio, 1200, primeiraConta: false), isTrue);
  });

  testWidgets('a faixa aparece e some sozinha', (t) async {
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => mostrarRecorde(c, 'Maior lucro', 'T\$ 50', som: false), child: const Text('x')))));
    await t.tap(find.text('x'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('NOVO RECORDE!'), findsOneWidget);
    expect(find.text('Maior lucro: T\$ 50'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    expect(find.text('NOVO RECORDE!'), findsNothing);
  });
}
