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

  test('texto de várias frases, com enfeite na frente ou montado em pedaços não mistura línguas', () {
    const esperado = {
      'O preço tocou o teto 2 vezes e passou por ele com volume alto. Depois voltou para dentro: é o falso rompimento.': (
        'The price touched the ceiling 2 times',
        'El precio tocó el techo 2 veces',
      ),
      'Lucro de +0,01% do capital (movimento típico do ativo: 3,32%) → +0,4 de 100.': ('Profit of +0.01% of the capital', 'Ganancia del +0.01% del capital'),
      'Sua nota de saída caiu de 70 para 50 (média das 3 últimas partidas contra as 3 anteriores). Vale rever esse ponto.': ('Your exit score fell from 70 to 50', 'Tu nota de salida cayó de 70 a 50'),
      'Um pedido de cada vez. Tente de novo.': ('One request at a time.', 'Una solicitud a la vez.'),
      'Jogue batalhas em 15 dias diferentes': ('Play battles on 15 different days', 'Juega batallas en 15 días diferentes'),
      '📈 Médias 9 e 21': ('📈 9 and 21 averages', '📈 Medias'),
      'Martelo  +4%': ('Hammer  +4%', 'Martillo  +4%'),
      'Ao Vivo · ': ('Live · ', 'En Vivo · '),
      'Jaqueta dourada ainda não é seu': ('', 'Todavía no tienes '),
    };
    final portugues = RegExp(r'[ãõ]|\b(não|você|do|da|dos|das|com|uma|depois|caiu|subiu|preço|dias diferentes)\b', caseSensitive: false);
    for (final (idioma, qual) in [(Idioma.en, 0), (Idioma.es, 1)]) {
      _usar(idioma);
      for (final e in esperado.entries) {
        final r = tr(e.key);
        expect(r, startsWith(qual == 0 ? e.value.$1 : e.value.$2));
        expect(portugues.hasMatch(r), isFalse, reason: r);
      }
    }
    // frase sem tradução fica inteira em português, em vez de "Pedido of novo"
    _usar(Idioma.en);
    expect(tr('Pedaço comprido de texto novo'), 'Pedaço comprido de texto novo');
  });

  test('nome de jogador e de clã nunca é traduzido', () {
    _usar(Idioma.en);
    expect(tr('Clara'), 'Light');
    anotarNomes({'linhas': [{'nome': 'Clara', 'usuario': 'clara'}, {'nome': 'Cartola', 'sigla': 'CAR'}], 'itens': [{'nome': 'Boné', 'previa': {}}]});
    expect(tr('Clara'), 'Clara');
    expect(tr('CLARA'), 'CLARA');
    expect(tr('FALTAM 330 TROFÉUS PARA PASSAR CARTOLA'), '330 TROPHIES TO PASS CARTOLA');
    expect(tr('Boné'), 'Cap');
    expect([tr('Hoje'), tr('acertos'), tr('≈ 3 ações'), tr('3 dias\nseguidos'), tr('1 jogador · precisa de 3 para valer')], ['Today', 'wins', '≈ 3 shares', '3 days\nin a row', '1 player · needs 3 to count']);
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

  group('lições', () {
    Map<String, String> lic(String c) => (jsonDecode(File('assets/idiomas/licoes/$c.json').readAsStringSync()) as Map).cast<String, String>();
    void usar(Idioma i) {
      idiomaAtual.value = i;
      definirTraducoes(_dic(i.codigo), licoes: lic(i.codigo));
    }

    String l(String s) => tr('$marcaLicao$s');

    test('a mesma palavra muda de sentido dentro da lição', () {
      usar(Idioma.en);
      expect([tr('Fundo'), l('Fundo')], ['Backdrop', 'Trough']);
      expect([tr('B3'), l('B3')], ['B3', 'NYSE']);
      usar(Idioma.ptPT);
      expect(l('B3'), 'Euronext Lisbon');
    });

    test('nome no meio de um texto do app e respostas em pedaços', () {
      usar(Idioma.en);
      expect(tr('0 de 8 lições · mapa 1 de 2'), '0 of 8 lessons · map 1 of 2');
      expect(tr('Próxima: ${marcaLicao}O gráfico de preços'), 'Next: The price chart');
      expect(tr('Trading · ${marcaLicao}Gestão e psicologia'), 'Trading · Risk management and psychology');
      expect(tr('${marcaLicao}O candle, disponível'), 'The candle, available');
      expect(tr('1. ${marcaLicao}Escrever o plano\n2. Testar no Trade Battle com dinheiro virtual'), '1. Write the plan\n2. Test it in Trade Battle with virtual money');
      expect(tr('${marcaLicao}Medo = Sair cedo demais\nRevanche = Operar correndo depois de perder'), 'Fear = Getting out too early\nRevenge = Rushing into trades after a loss');
      expect(l('Capital de R\$ 10.000 e risco de 1% = R\$ 100 por operação. Entrada a R\$ 20 e stop a R\$ 19 = R\$ 1 de risco por ação. Posição: 100 ÷ 1 = **100 ações**.'), startsWith('Capital of \$10,000 and 1% risk'));
      expect(l('1. Liste o que vai **entrar**.\n2. Liste as despesas **fixas**.'), '1. List what will **come in**.\n2. List the **fixed** expenses.');
      expect(l('Texto novo sem tradução'), 'Texto novo sem tradução');
    });

    test('a marca vai nos textos, nunca nos códigos, e não volta para o servidor', () {
      final r = {'id': 'x', 'tipo': 'pares', 'esquerda': ['Medo'], 'graficos': [{'legenda': 'a', 'tipo': 'linha'}]};
      expect(marcarLicao(r), same(r)); // português do Brasil: intacto
      usar(Idioma.es);
      expect(marcarLicao(r), {'id': 'x', 'tipo': 'pares', 'esquerda': ['${marcaLicao}Medo'], 'graficos': [{'legenda': '${marcaLicao}a', 'tipo': 'linha'}]});
      expect(limparLicao({'id': 'x', 'resposta': {'${marcaLicao}Medo': '${marcaLicao}Sair'}}), {'id': 'x', 'resposta': {'Medo': 'Sair'}});
    });

    test('o simulado leva o nome do exame de cada país', () {
      for (final (id, nome) in [(Idioma.en, 'MOCK EXAM SERIES 7'), (Idioma.es, 'SIMULACRO AMIB FIGURA 2'), (Idioma.ptPT, 'SIMULAÇÃO CONSULTORIA')]) {
        usar(id);
        final f = marcarLicao({'fim': {'simulado': true, 'cert': 'C-Pro R'}}) as Map;
        expect(tr('SIMULADO ${f['fim']['cert']}'.toUpperCase()).toUpperCase(), nome);
      }
    });

    test('só aparecem as áreas já traduzidas', () {
      expect(areaNoIdioma('certificacoes'), isTrue);
      usar(Idioma.en);
      for (final a in ['trading', 'tecnica', 'risco', 'psicologia', 'cripto', 'financas', 'economizar', 'cartoes', 'investimentos', 'especializacoes', 'certificacoes']) {
        expect(areaNoIdioma(a), isTrue, reason: a);
      }
      expect(areaNoIdioma('outra'), isFalse);
    });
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
