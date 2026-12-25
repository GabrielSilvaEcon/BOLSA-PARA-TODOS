import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/emotes.dart';
import 'package:tickerhunters/idioma/arte_idioma.dart';
import 'package:tickerhunters/idioma/idioma.dart';

Map<String, String> _dic(String c) => (jsonDecode(File('assets/idiomas/$c.json').readAsStringSync()) as Map).cast<String, String>();
void _usar(Idioma i) {
  idiomaAtual.value = i;
  definirTraducoes(_dic(i.codigo));
}

(int, int) _tamanho(File f) {
  final b = f.readAsBytesSync(), t = String.fromCharCodes(b.sublist(12, 16));
  if (t == 'VP8X') return (1 + b[24] + (b[25] << 8) + (b[26] << 16), 1 + b[27] + (b[28] << 8) + (b[29] << 16));
  if (t == 'VP8L') return (1 + b[21] + ((b[22] & 0x3F) << 8), 1 + (b[22] >> 6) + (b[23] << 2) + ((b[24] & 0xF) << 10));
  return ((b[26] | b[27] << 8) & 0x3FFF, (b[28] | b[29] << 8) & 0x3FFF);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => idiomaAtual.value = Idioma.ptBR);

  test('idioma do celular', () {
    expect(Idioma.doCelular(const Locale('pt', 'BR')), Idioma.ptBR);
    expect(Idioma.doCelular(const Locale('pt', 'PT')), Idioma.ptPT);
    expect(Idioma.doCelular(const Locale('es', 'MX')), Idioma.es);
    expect(Idioma.doCelular(const Locale('fr', 'FR')), Idioma.en);
  });

  test('português do Brasil não muda nada', () {
    definirTraducoes(_dic('en'));
    expect(tr('Alterar senha'), 'Alterar senha');
  });

  test('texto simples, maiúsculas, partes que mudam e números', () {
    _usar(Idioma.en);
    expect(tr('Alterar senha'), 'Change password');
    expect(tr('ALTERAR SENHA'), 'CHANGE PASSWORD');
    expect(tr('faltam 1.250 TC'), '1,250 TC short');
    expect(tr('LIGA PEIXE-ESPADA'), 'SWORDFISH LEAGUE');
    expect(tr('FALTAM 330 TROFÉUS PARA PASSAR MARINA'), '330 TROPHIES TO PASS MARINA');
    expect(tr('R\$ 19,90'), 'R\$ 19.90');
    expect([for (final n in [1, 2, 3, 4, 11, 22]) tr('$nº')], ['1st', '2nd', '3rd', '4th', '11th', '22nd']);
    expect(tr('Texto que ninguém traduziu'), 'Texto que ninguém traduziu');
    _usar(Idioma.ptPT);
    expect(tr('Alterar senha'), 'Alterar palavra-passe');
    expect(tr('R\$ 19,90'), 'R\$ 19,90');
  });

  test('nome de jogador e de clã nunca é traduzido', () {
    _usar(Idioma.en);
    expect(tr('Clara'), 'Light');
    anotarNomes({'linhas': [{'nome': 'Clara', 'usuario': 'clara'}, {'nome': 'Cartola', 'sigla': 'CAR'}], 'itens': [{'nome': 'Boné', 'previa': {}}]});
    expect(tr('Clara'), 'Clara');
    expect(tr('CLARA'), 'CLARA');
    expect(tr('FALTAM 330 TROFÉUS PARA PASSAR CARTOLA'), '330 TROPHIES TO PASS CARTOLA');
    expect(tr('Boné'), 'Cap');
  });

  test('dicionários: os mesmos textos nos dois idiomas e nenhuma tradução vazia', () {
    final en = _dic('en'), es = _dic('es'), pt = _dic('pt-PT');
    expect(en.keys.toSet().difference(es.keys.toSet()), isEmpty);
    expect(es.keys.toSet().difference(en.keys.toSet()), isEmpty);
    for (final d in [en, es, pt]) {
      expect([for (final e in d.entries) if (e.value.trim().isEmpty && e.key.trim().isNotEmpty) e.key], isEmpty);
      expect([for (final e in d.entries) if (RegExp(r'\{\d*\}').allMatches(e.value).length > '{}'.allMatches(e.key).length) e.key], isEmpty, reason: 'variável que não existe no original');
    }
  });

  test('imagens com letra: cada versão tem original e o mesmo tamanho', () {
    for (final c in ['en', 'es', 'pt-PT']) {
      final raiz = Directory('assets/idiomas/$c');
      final artes = raiz.listSync(recursive: true).whereType<File>().toList();
      expect(artes, isNotEmpty);
      for (final a in artes) {
        final o = File('assets/${a.path.substring(raiz.path.length + 1)}');
        expect(o.existsSync(), isTrue, reason: a.path);
        expect(_tamanho(a), _tamanho(o), reason: a.path);
      }
    }
    // toda figurinha com frase tem a versão em inglês e em espanhol
    const semFrase = {'six_seven', 'aura', 'gg', 'f'};
    for (final e in emotesPartida.keys.where((e) => !semFrase.contains(e))) {
      for (final c in ['en', 'es']) {
        expect(File('assets/idiomas/$c/emotes/$e.webp').existsSync(), isTrue, reason: '$c $e');
      }
    }
  });

  test('o pacote de imagens entrega a versão do idioma', () async {
    final p = await ArteIdioma.de('en');
    final a = await p.load('assets/config/titulo.webp'), b = await rootBundle.load('assets/idiomas/en/config/titulo.webp');
    expect(a.lengthInBytes, b.lengthInBytes);
    expect((await p.load('assets/config/topo.webp')).lengthInBytes, (await rootBundle.load('assets/config/topo.webp')).lengthInBytes);
  });
}
