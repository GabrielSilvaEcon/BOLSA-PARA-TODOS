import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/corpo_inteiro.dart';
import 'package:tickerhunters/personagem/editor_personagem.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/uniforme.dart';

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final posts = <(String, Map<String, dynamic>?)>[];
  static Map _aba(String id, List<(String, int)> itens) => {'id': id, 'nome': id, 'itens': [for (final (i, p) in itens) {'id': i, 'nome': '$id $i', 'preco_tc': p, 'liberado': p == 0, 'disponivel': true}]};
  @override
  Future<Map<String, dynamic>> get(String c) async => {
        'catalogo': {
          'abas': [
            _aba('cabelo', [('short04', 0)]),
            _aba('corpo', [('masculino', 0), ('feminino', 0)]),
            _aba('jaqueta', [('original', 0), ('rosa', 120)])..['itens'].add({'id': 'ouro', 'nome': 'Jaqueta dourada', 'preco_tc': 900, 'liberado': false, 'disponivel': true, 'so_em': {'texto': 'Pass Premium', 'como': 'vem com o Pass Premium'}}),
            _aba('calca', [('original', 0)]),
            _aba('tenis', [('original', 0), ('ouro', 0)]),
          ]
        },
        'personagem': personagemPadrao,
      };
  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? b]) async {
    posts.add((c, b));
    return {};
  }
}

void main() {
  test('tinta: cada peça pega a sua cor; o dourado, a peça original e o transparente não mudam', () {
    // jaqueta, calça, tênis, dourado sobre a jaqueta e um ponto vazio
    final arte = Uint8List.fromList([36, 48, 84, 255, 36, 37, 48, 255, 235, 235, 240, 255, 220, 165, 80, 255, 0, 0, 0, 0]);
    final mascara = Uint8List.fromList([255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 0, 0, 255, 255, 0, 0, 255]);
    final o = tingir((arte: arte, mascara: mascara, larg: 5, alt: 1, largM: 5, altM: 1, cores: [0xC8283A, null, 0x4AA3F0]));
    expect(o[0], greaterThan(o[2] * 2), reason: 'jaqueta azul virou vermelha');
    expect(o.sublist(4, 8), arte.sublist(4, 8), reason: 'calça original');
    expect(o[10], greaterThan(o[8] * 2), reason: 'tênis branco virou azul');
    expect(o.sublist(12, 16), arte.sublist(12, 16), reason: 'detalhe dourado');
    expect(o.sublist(16), [0, 0, 0, 0]);
  });

  test('a jaqueta do Passe brilha como metal: dourada, com reflexos, e o contorno preto continua', () {
    const n = 150;
    Uint8List pinta(List<int> ponto) => tingir((arte: Uint8List.fromList([for (var i = 0; i < n; i++) ...ponto]), mascara: Uint8List.fromList([for (var i = 0; i < n; i++) ...[255, 0, 0, 255]]), larg: 1, alt: n, largM: 1, altM: n, cores: [coresUniforme['jaqueta']!['ouro'], null, null]));
    final o = pinta([36, 48, 84, 255]), verm = [for (var i = 0; i < n; i++) o[i * 4]]..sort();
    for (var i = 0; i < n; i++) {
      expect(o[i * 4] > o[i * 4 + 1] && o[i * 4 + 1] > o[i * 4 + 2], isTrue, reason: 'ponto $i é dourado');
    }
    expect(verm.last - verm.first, greaterThan(20), reason: 'tem reflexo');
    final preto = pinta([4, 4, 6, 255]);
    expect([for (var i = 0; i < n; i++) preto[i * 4]].reduce((a, b) => a > b ? a : b), lessThan(80));
  });

  test('no uniforme original é a própria arte; toda arte do corpo tem máscara', () {
    expect(arteCorpo('resultado/danca4', null), const AssetImage('assets/resultado/danca4.webp'));
    expect(arteCorpo('resultado/danca4', 'pg:{"jaqueta":"cor_que_nao_existe"}'), const AssetImage('assets/resultado/danca4.webp'));
    final a = arteCorpo('resultado/danca4', 'pg:{"jaqueta":"rosa"}');
    expect(a, isNot(isA<AssetImage>()));
    expect(a, arteCorpo('resultado/danca4', const {'jaqueta': 'rosa'}), reason: 'a mesma roupa sai do cache');
    for (final n in ['danca1', 'danca2', 'danca3', 'danca4', 'trono_corpo1', 'trono_corpo2', 'corpo_festa', 'corpo_triste', 'corpo_pe', 'corpo_ergue', 'pose1', 'pose2', 'pose3', 'pose4']) {
      expect(File('assets/uniforme/$n.webp').existsSync(), isTrue, reason: n);
    }
  });

  test('corpo feminino: mesma chamada, arte e medidas dela; toda arte tem imagem e máscara', () {
    const ela = {'corpo': 'feminino'};
    expect(arteCorpo('resultado/danca4', ela), const AssetImage('assets/mulher/danca4.webp'));
    expect(arteCorpo('resultado/danca4', 'pg:{"corpo":"feminino","jaqueta":"rosa"}'), isNot(arteCorpo('resultado/danca4', const {'jaqueta': 'rosa'})));
    for (final a in ['resultado/danca1', 'resultado/danca2', 'resultado/danca3', 'resultado/danca4', 'resultado/trono_corpo1', 'resultado/trono_corpo2', 'liga/corpo_ergue', 'golpe/pose1', 'golpe/pose2', 'golpe/pose3', 'golpe/pose4']) {
      expect(corpoEla(a, ela), isNotNull, reason: a);
      expect(corpoEla(a, const {'corpo': 'masculino'}), isNull);
    }
    for (final n in ['danca1', 'danca2', 'danca3', 'danca4', 'trono_corpo1', 'trono_corpo2', 'corpo_festa', 'corpo_triste', 'corpo_pe', 'corpo_ergue', 'pose1', 'pose2', 'pose3', 'pose4']) {
      expect(File('assets/mulher/$n.webp').existsSync() && File('assets/uniforme/mulher_$n.webp').existsSync(), isTrue, reason: n);
    }
  });

  testWidgets('corpo inteiro feminino: guarda, festa e derrota desenham sem erro, em movimento e parados', (t) async {
    final s = ValueNotifier<double>(0);
    addTearDown(s.dispose);
    await t.pumpWidget(MaterialApp(home: Wrap(children: [for (final m in Movimento.values) for (final p in [true, false]) CorpoInteiro(movimento: m, avatar: 'pg:{"corpo":"feminino"}', tempo: s, escala: .2, parado: p)])));
    for (var i = 0; i < 30; i++) {
      s.value += .13;
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('editor: o grupo CORPO mostra o corpo inteiro; a cor paga fica em teste e a da pessoa é salva', (t) async {
    t.view.physicalSize = const Size(390, 845);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api();
    await t.pumpWidget(MaterialApp(home: EditorPersonagem(api: api)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('editor_rosto')), findsOneWidget, reason: 'o personagem solto no cenário, sem círculo em volta do rosto');
    expect(find.byKey(const Key('editor_corpo')), findsNothing);
    await t.tap(find.byKey(const ValueKey('grupo_corpo')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('aba_corpo')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('editor_corpo')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('opcao_corpo_feminino')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('aba_jaqueta')));
    await t.pump(const Duration(milliseconds: 400));
    await t.ensureVisible(find.byKey(const ValueKey('opcao_jaqueta_rosa')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('opcao_jaqueta_rosa')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('TIRAR'), findsOneWidget);
    expect(find.byKey(const Key('editor_salvar')), findsNothing, reason: 'não dá para salvar sem comprar');
    await t.tap(find.text('TIRAR'));
    await t.pump(const Duration(milliseconds: 400));
    // a jaqueta do Passe: dá para experimentar, mas não há botão de comprar
    expect(find.descendant(of: find.byKey(const ValueKey('opcao_jaqueta_ouro')), matching: find.text('Pass Premium')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('opcao_jaqueta_ouro')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('opcao_jaqueta_ouro')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('teste_exclusiva')), findsOneWidget);
    expect(find.byKey(const Key('teste_comprar')), findsNothing);
    await t.tap(find.text('TIRAR'));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('aba_tenis')));
    await t.pump(const Duration(milliseconds: 400));
    await t.ensureVisible(find.byKey(const ValueKey('opcao_tenis_ouro')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('opcao_tenis_ouro')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('editor_salvar')));
    await t.pump(const Duration(milliseconds: 400));
    final p = jsonDecode(jsonEncode(api.posts.last.$2)) as Map;
    expect((p['personagem'] as Map)['tenis'], 'ouro');
    expect((p['personagem'] as Map)['corpo'], 'feminino');
    expect((p['personagem'] as Map)['jaqueta'], 'original');
    await t.pump(const Duration(seconds: 5));
  });
}
