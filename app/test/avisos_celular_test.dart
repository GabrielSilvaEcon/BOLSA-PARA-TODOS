import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/avisos_celular.dart';
import 'package:tickerhunters/convite_avisos.dart';

const _canal = MethodChannel('tickerhunters/avisos');
int _ms(DateTime d) => d.millisecondsSinceEpoch;

void main() {
  // quarta, 6 de janeiro de 2027, 15h; guerra de sábado 00h a domingo 24h; a temporada acaba no dia 1º
  final agora = DateTime(2027, 1, 6, 15);
  final agenda = {
    'temporada_fim': _ms(DateTime(2027, 2, 1)),
    'guerras': [
      [_ms(DateTime(2027, 1, 9)), _ms(DateTime(2027, 1, 11))],
      [_ms(DateTime(2027, 1, 16)), _ms(DateTime(2027, 1, 18))],
    ],
  };

  group('o plano', () {
    test('no máximo um por dia, sempre de 10h a 21h, e nunca no passado', () {
      for (var h = 0; h < 24 * 31; h += 5) {
        final a = DateTime(2027, 1, 1).add(Duration(hours: h)), l = planejarAvisos(agora: a, agenda: agenda, cofres: 2);
        expect({for (final x in l) '${x.quando.month}-${x.quando.day}'}.length, l.length);
        for (final x in l) {
          expect(x.quando.isAfter(a), isTrue);
          expect(x.quando.hour, inInclusiveRange(10, 20));
        }
      }
    });

    test('a guerra avisa de manhã, quando começa, e no fim da tarde, quando está acabando', () {
      final l = planejarAvisos(agora: agora, agenda: agenda, ligados: {TipoAviso.guerra});
      expect([for (final a in l) a.quando], [DateTime(2027, 1, 9, 10), DateTime(2027, 1, 10, 19), DateTime(2027, 1, 16, 10), DateTime(2027, 1, 17, 19)]);
      expect(l.map((a) => a.abrir).toSet(), {'guerra'});
    });

    test('a temporada avisa na véspera e passa na frente do resto no mesmo dia', () {
      final l = planejarAvisos(agora: DateTime(2027, 1, 29, 12), agenda: {...agenda, 'guerras': []}, cofres: 1);
      final dia30 = l.where((a) => a.quando.day == 30).single;
      expect((dia30.tipo, dia30.quando, dia30.abrir), (TipoAviso.temporada, DateTime(2027, 1, 30, 18), 'liga'));
    });

    test('o de cofres diz a verdade: quantos esperam, os prêmios ou o que dá para ganhar; e fica mais raro', () {
      List<AvisoMarcado> p({int c = 0, int l = 0, int s = 0}) => planejarAvisos(agora: agora, agenda: const {}, cofres: c, premiosLiga: l, premiosPasse: s);
      expect(p(c: 1).first.titulo, 'Você tem 1 cofre para abrir');
      expect(p(c: 3).first.titulo, 'Você tem 3 cofres para abrir');
      expect((p(l: 2).first.titulo, p(l: 2).first.abrir, p(s: 2).first.abrir), ('Você tem prêmios esperando', 'liga', 'passe'));
      expect(p().first.titulo, 'Hoje tem cofre para ganhar');
      expect([for (final a in p()) a.quando.day], [7, 9, 13, 20]);
    });

    test('desligado não avisa', () => expect(planejarAvisos(agora: agora, agenda: agenda, cofres: 2, ligados: const {}), isEmpty));
  });

  group('a ponte com o celular', () {
    late List<MethodCall> chamadas;
    late String situacao;
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      AvisosCelular.zerar();
      chamadas = [];
      situacao = 'sim';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canal, (c) async {
        chamadas.add(c);
        if (c.method == 'pedir') situacao = 'sim';
        return switch (c.method) { 'situacao' => situacao, 'pedir' => true, 'aberto' => 'cofres', _ => null };
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canal, null));
    List lista() => jsonDecode('${(chamadas.lastWhere((c) => c.method == 'agendar').arguments as Map)['lista']}') as List;

    test('a tela inicial marca os avisos; desligar um tipo refaz a lista; sair da conta apaga tudo', () async {
      await AvisosCelular.atualizar(cofres: 2); // ainda sem a resposta da tela inicial
      expect(chamadas, isEmpty);
      await AvisosCelular.atualizar(home: {'agenda': const {}});
      expect(lista().first['titulo'], 'Você tem 2 cofres para abrir');
      expect(lista().first['abrir'], 'cofres');
      await AvisosCelular.definir(TipoAviso.premios, false);
      expect(lista(), isEmpty);
      await AvisosCelular.definir(TipoAviso.premios, true);
      expect(lista(), isNotEmpty);
      await AvisosCelular.esquecer();
      expect(lista(), isEmpty);
    });

    test('sem permissão não marca nada', () async {
      situacao = 'nao';
      await AvisosCelular.atualizar(home: {'agenda': const {}});
      expect(chamadas.map((c) => c.method), ['situacao']);
    });

    test('o convite aparece uma vez só e nunca no primeiro dia', () async {
      situacao = 'perguntar';
      await AvisosCelular.preparar();
      expect(await AvisosCelular.convidar(), isFalse);
      await (await SharedPreferences.getInstance()).setString('aviso_primeiro_dia', '2020-1-1');
      expect(await AvisosCelular.convidar(), isTrue);
      expect(await AvisosCelular.convidar(), isFalse);
    });

    testWidgets('o convite: QUERO pede a permissão do Android; AGORA NÃO não pede nada', (t) async {
      situacao = 'perguntar';
      await AvisosCelular.preparar();
      await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => convidarAvisos(c), child: const Text('abrir')))));
      for (final (k, n) in [('avisos_nao', 0), ('avisos_sim', 1)]) {
        await t.tap(find.text('abrir'));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(k)));
        await t.pumpAndSettle();
        expect(chamadas.where((c) => c.method == 'pedir').length, n);
      }
      expect(AvisosCelular.situacao.value, 'sim');
    });
  });
}
