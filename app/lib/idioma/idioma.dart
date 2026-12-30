import 'dart:convert';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'arte_idioma.dart';

/// Os idiomas do jogo. Todo texto é escrito em português do Brasil no código e no servidor; na hora de mostrar, [tr] procura a tradução em
/// assets/idiomas/<código>.json (o texto em português é a chave; {} é um pedaço que muda, como um nome ou um número).
/// O que não tiver tradução aparece em português: nunca some e nunca quebra.
enum Idioma {
  ptBR('pt-BR', 'Português (Brasil)'),
  ptPT('pt-PT', 'Português (Portugal)'),
  en('en', 'English'),
  es('es', 'Español');

  const Idioma(this.codigo, this.nome);
  final String codigo, nome;

  static Idioma? doCodigo(String? c) => values.where((i) => i.codigo == c).firstOrNull;

  /// O idioma do celular: português de Portugal fora do Brasil, espanhol para qualquer país de língua espanhola, e inglês para o resto.
  static Idioma doCelular(Locale l) => switch (l.languageCode) {
        'pt' => l.countryCode == null || l.countryCode == 'BR' ? ptBR : ptPT,
        'es' => es,
        _ => en,
      };
}

const _guardado = 'idioma';

/// O idioma em uso. Fora do app aberto (testes) é português do Brasil.
final idiomaAtual = ValueNotifier<Idioma>(Idioma.ptBR);

/// De onde saem as imagens: as que têm letra desenhada mudam com o idioma.
AssetBundle pacoteArtes = rootBundle;

/// Antes da primeira tela: o idioma que a pessoa escolheu na engrenagem ou, se nunca escolheu, o do celular.
Future<void> iniciarIdioma() async {
  Idioma i;
  try {
    i = Idioma.doCodigo((await SharedPreferences.getInstance()).getString(_guardado)) ?? Idioma.doCelular(PlatformDispatcher.instance.locale);
  } catch (_) {
    i = Idioma.doCelular(PlatformDispatcher.instance.locale);
  }
  await _usar(i);
}

/// Troca na engrenagem: vale na hora e fica guardada no aparelho.
Future<void> trocarIdioma(Idioma i) async {
  await _usar(i);
  try {
    await (await SharedPreferences.getInstance()).setString(_guardado, i.codigo);
  } catch (_) {} // sem guardar: vale até fechar o app
}

Future<void> _usar(Idioma i) async {
  AssetBundle artes = rootBundle;
  if (i != Idioma.ptBR) {
    try {
      final jogo = await rootBundle.loadString('assets/idiomas/${i.codigo}.json'), aulas = await rootBundle.loadString('assets/idiomas/licoes/${i.codigo}.json');
      definirTraducoes((jsonDecode(jogo) as Map).cast<String, String>(), licoes: (jsonDecode(aulas) as Map).cast<String, String>());
      artes = await ArteIdioma.de(i.codigo);
    } catch (_) {
      i = Idioma.ptBR; // sem o arquivo, melhor tudo em português do que misturado
    }
  }
  pacoteArtes = artes;
  idiomaAtual.value = i;
}

Map<String, String> _exatas = const {}, _caixaAlta = const {};
Map<String, List<_Molde>> _moldes = const {};
final _prontas = <String, String>{}; // o que já foi traduzido: as telas pedem o mesmo texto muitas vezes

/// Textos que apareceram sem tradução (só nos testes, para achar o que falta).
@visibleForTesting
Set<String>? semTraducao;

@visibleForTesting
void definirTraducoes(Map<String, String> m, {Map<String, String> licoes = const {}}) {
  _prontas.clear();
  _licoes = {for (final e in licoes.entries) e.key.toUpperCase(): e.value.toUpperCase(), ...licoes};
  _exatas = {for (final e in m.entries) if (!e.key.contains('{}')) e.key: e.value};
  _caixaAlta = {for (final e in _exatas.entries) e.key.toUpperCase(): e.value.toUpperCase()};
  final moldes = [for (final e in m.entries) if (e.key.contains('{}')) _Molde(e.key, e.value)]..sort((a, b) => b.fixo.compareTo(a.fixo)); // o mais específico primeiro
  _moldes = {};
  for (final x in moldes) {
    (_moldes[x.pista] ??= []).add(x);
  }
}

final _letra = RegExp(r'[A-Za-zÀ-ÿ]');
final _palavra = RegExp(r'[A-Za-zÀ-ÿ]+');

/// Um texto com partes que mudam: "Faltam {} TC".
class _Molde {
  _Molde(String pt, this.para)
      : fixo = pt.replaceAll('{}', '').length,
        pista = _maiorPalavra(pt),
        _re = RegExp('^${pt.split('{}').map(RegExp.escape).join('(.*?)')}\$', caseSensitive: true, dotAll: true);
  final String para, pista;
  final int fixo;
  final RegExp _re;

  /// A palavra fixa mais longa: só os textos que a contêm precisam ser comparados com o molde.
  static String _maiorPalavra(String pt) {
    var m = '';
    for (final p in pt.split('{}')) {
      for (final x in _palavra.allMatches(p)) {
        // a palavra colada numa parte que muda pode ser só um pedaço
        final colada = (x.start == 0 && !identical(p, pt) && !pt.startsWith(p)) || (x.end == p.length && !pt.endsWith(p));
        if (!colada && x[0]!.length > m.length) m = x[0]!;
      }
    }
    return m;
  }

  String? aplicar(String s, bool umaFrase) {
    final m = _re.firstMatch(s);
    if (m == null || umaFrase && [for (var i = 1; i <= m.groupCount; i++) m[i]!].any(_outraFrase.hasMatch)) return null;
    // molde quase vazio ("{} de {}") só vale com as duas partes conhecidas: "Pedido of novo" é pior que a frase em português
    if (fixo < 6 && [for (var i = 1; i <= m.groupCount; i++) m[i]!].any((x) => x.contains(' ') && _conhecido(x) == null)) return null;
    final partes = [for (var i = 1; i <= m.groupCount; i++) _pedaco(m[i]!)];
    var i = 0;
    // {} na mesma ordem do português; {2} quando a outra língua muda a ordem
    return para.replaceAllMapped(RegExp(r'\{(\d*)\}'), (x) {
      final n = x[1]!.isEmpty ? i++ : int.parse(x[1]!) - 1;
      return n < partes.length ? partes[n] : '';
    });
  }
}

/// A parte que muda pode ser ela mesma um texto do jogo (o nome de uma liga ou de um item).
String _pedaco(String s) => _conhecido(s) ?? (_emendas.any(s.contains) ? tr(s) : _numeros(s));
String? _conhecido(String s) => s.contains(marcaLicao) ? _marcado(s) : _proprios.contains(s) ? s : !_letra.hasMatch(s) ? _numeros(s) : _exatas[s] ?? _caixaAlta[s] ?? _porMolde(s) ?? _minuscula(s);

/// Onde acaba uma frase e começa outra: a parte que muda de um molde não pode engolir a frase seguinte.
final _outraFrase = RegExp(r'[.!?] +[A-ZÀ-Ý]|\n'), _entreFrases = RegExp(r'(?<=[.!?]) +(?=[A-ZÀ-Ý])');

String? _porMolde(String s, {bool umaFrase = true}) {
  final vistas = <String>{};
  _Molde? melhor;
  String? saida;
  for (final p in ['', for (final m in _palavra.allMatches(s)) m[0]!]) {
    if (!vistas.add(p)) continue;
    for (final x in _moldes[p] ?? const <_Molde>[]) {
      if (melhor != null && x.fixo <= melhor.fixo) break;
      final r = x.aplicar(s, umaFrase);
      if (r != null) {
        melhor = x;
        saida = r;
        break;
      }
    }
  }
  return saida;
}

final _milhar = RegExp(r'\d{1,3}(?:\.\d{3})+(?:,\d+)?|\d+,\d+');

/// 1.250,50 vira 1,250.50 em inglês e em espanhol (México e Estados Unidos escrevem assim).
String _numeros(String s) => idiomaAtual.value == Idioma.ptPT
    ? s
    : (idiomaAtual.value == Idioma.en ? s.replaceAllMapped(RegExp(r'(\d+)º'), (m) => '${m[1]}${_ordem(int.parse(m[1]!))}') : s).replaceAllMapped(_milhar, (m) => m[0]!.replaceAllMapped(RegExp('[.,]'), (x) => x[0] == '.' ? ',' : '.'));

/// 1º vira 1st, 2nd, 3rd, 4th...
String _ordem(int n) => n % 100 ~/ 10 == 1 ? 'th' : const {1: 'st', 2: 'nd', 3: 'rd'}[n % 10] ?? 'th';

const _emendas = [' · ', '\n', ' — ', ': ', '  '];

/// O desenho no começo da frase ("📈 Médias 9 e 21", "▲ Suporte"): fica como está e o resto é traduzido.
final _enfeite = RegExp(r'^[^A-Za-zÀ-ÿ0-9@\s{(\[]+ (?=\S)');

final _proprios = <String>{};

/// Nomes de jogadores e de clãs não se traduzem (a jogadora "Clara" não vira "Light"). A Api passa aqui cada resposta do servidor: quem tem
/// usuário, foto, personagem, sigla ou brasão é uma pessoa ou um clã.
void anotarNomes(Object? j) {
  if (idiomaAtual.value == Idioma.ptBR) return;
  if (j is List) return j.forEach(anotarNomes);
  if (j is! Map) return;
  final gente = const ['usuario', 'avatar', 'avatar_img', 'personagem', 'email', 'sigla', 'brasao', 'clan_id'].any(j.containsKey) && !j.containsKey('itens');
  for (final k in [if (gente) ...const ['nome', 'usuario'], 'nome_rival', 'autor', 'lider', 'adversario']) {
    final n = j[k];
    if (n is String && n.trim().isNotEmpty && n.length <= 40 && _proprios.length < 5000 && _proprios.add(n.trim())) {
      _proprios.add(n.trim().toUpperCase());
      _prontas.clear(); // uma tradução guardada pode ter este nome dentro
    }
  }
  j.values.forEach(anotarNomes);
}

// ---------------------------------------------------------------- lições
/// As áreas do Aprender que já têm as lições nos outros idiomas (com exemplos de cada país). Em português do Brasil aparecem todas.
const areasTraduzidas = {'trading', 'tecnica', 'risco', 'psicologia', 'economia', 'cripto', 'financas', 'economizar', 'cartoes', 'investimentos', 'especializacoes', 'certificacoes'};
bool areaNoIdioma(Object? id) => idiomaAtual.value == Idioma.ptBR || areasTraduzidas.contains(id);

/// As lições têm dicionário próprio (assets/idiomas/licoes): ali "Fundo" é o ponto baixo do gráfico, e não o cenário da loja, e a B3 vira a
/// bolsa do país. Para [tr] saber onde procurar, o que chega de /aprender leva na frente este caractere, que não aparece na tela.
@visibleForTesting
const marcaLicao = '\u2063';
const _camposLicao = {'titulo', 'descricao', 'pergunta', 'instrucao', 'opcoes', 'itens', 'esquerda', 'direita', 'explicacao', 'certa', 'certas', 'texto', 'legenda', 'rotulo', 'proxima', 'cert'};
Map<String, String> _licoes = const {};

/// Marca os textos de uma resposta de /aprender. Em português do Brasil não mexe em nada.
Object? marcarLicao(Object? j, [bool dentro = false]) => idiomaAtual.value == Idioma.ptBR
    ? j
    : switch (j) {
        Map m => <String, dynamic>{for (final e in m.entries) '${e.key}': marcarLicao(e.value, _camposLicao.contains(e.key))},
        List l => [for (final x in l) marcarLicao(x, dentro)],
        String s when dentro && s.isNotEmpty => '$marcaLicao$s',
        _ => j,
      };

/// Tira a marca do que volta para o servidor (a ordem e os pares montados pelo jogador).
Object? limparLicao(Object? j) => switch (j) {
      Map m => <String, dynamic>{for (final e in m.entries) '${e.key}'.replaceAll(marcaLicao, ''): limparLicao(e.value)},
      List l => [for (final x in l) limparLicao(x)],
      String s => s.replaceAll(marcaLicao, ''),
      _ => j,
    };

final _item = RegExp(r'^(\d+\. |•  )');

/// Um texto das lições, inteiro ou em pedaços ("a = b; c = d", "1. a\n2. b"). Nulo quando nenhum pedaço está no dicionário delas.
String? _licao(String s) {
  final r = _licoes[s];
  if (r != null) return r;
  if (s.contains('\n')) {
    final linhas = s.split('\n'), feitas = [for (final l in linhas) _licao(l)];
    return feitas.any((x) => x != null) ? [for (final (i, l) in linhas.indexed) feitas[i] ?? tr(l)].join('\n') : null;
  }
  final n = _item.firstMatch(s)?[0];
  if (n != null) {
    final x = _licao(s.substring(n.length));
    return x == null ? null : '$n$x';
  }
  for (final e in const [' → ', '; ', ' = ', ' · ', ', ']) {
    if (!s.contains(e)) continue;
    final partes = s.split(e), feitas = [for (final p in partes) _licao(p)];
    if (feitas.any((x) => x != null)) return [for (final (i, p) in partes.indexed) feitas[i] ?? tr(p)].join(e);
  }
  return null;
}

/// Um pedaço de uma aula, já sem a marca.
String traduzirBloco(String s) => idiomaAtual.value == Idioma.ptBR || s.isEmpty ? s : _marcado('$marcaLicao$s');

String _marcado(String s) {
  final i = s.indexOf(marcaLicao), antes = s.substring(0, i), t = s.substring(i + 1).replaceAll(marcaLicao, '');
  if (antes.isEmpty || _item.stringMatch(antes) == antes) return '$antes${_licao(t) ?? _licao('$antes$t') ?? tr(t)}';
  return _porMolde(s) ?? _licao('$antes$t') ?? '${tr(antes)}${_licao(t) ?? tr(t)}';
}

/// O texto no idioma em uso. Em português do Brasil, devolve o mesmo texto.
String tr(String s) {
  if (idiomaAtual.value == Idioma.ptBR || s.isEmpty) return s;
  final p = _prontas[s];
  if (p != null) return p;
  if (_prontas.length > 4000) _prontas.clear(); // relógios e preços mudam o tempo todo
  return _prontas[s] = _traduzir(s);
}

String _traduzir(String s) {
  if (s.contains(marcaLicao)) return _marcado(s);
  if (_proprios.contains(s.trim())) return s;
  if (!_letra.hasMatch(s)) return _numeros(s);
  final nu = s.trim(), r = _exatas[nu] ?? _caixaAlta[nu] ?? _porMolde(nu) ?? _frases(nu) ?? _maiusculo(nu) ?? _minuscula(nu);
  if (r != null) return nu.length == s.length ? r : s.replaceFirst(nu, r); // guarda os espaços das pontas
  for (final e in _emendas) {
    if (s.contains(e)) return s.split(e).map(tr).join(e);
  }
  final enfeite = _enfeite.firstMatch(nu)?[0];
  if (enfeite != null) return s.replaceFirst(nu, '$enfeite${tr(nu.substring(enfeite.length))}');
  if (nu.contains(', ')) {
    // "Boné, em uso": só quando cada parte tem tradução, para não misturar idiomas numa frase
    final partes = [for (final p in nu.split(', ')) !_letra.hasMatch(p) ? _numeros(p) : _exatas[p] ?? _caixaAlta[p] ?? _porMolde(p)];
    if (!partes.contains(null)) return partes.join(', ');
  }
  semTraducao?.add(nu);
  return _numeros(s);
}

/// "O preço tocou o teto 2 vezes. Depois voltou.": frase por frase, só quando todas têm tradução.
String? _frases(String s) {
  final l = s.split(_entreFrases);
  if (l.length < 2 || s.contains('\n')) return null;
  final r = [for (final f in l) !_letra.hasMatch(f) ? _numeros(f) : _exatas[f] ?? _porMolde(f) ?? _minuscula(f)];
  return r.contains(null) ? _porMolde(s, umaFrase: false) : r.join(' ');
}

/// "FALTAM 330 TROFÉUS": o molde está em minúsculas no dicionário e a tela mostrou em maiúsculas.
String? _maiusculo(String s) {
  if (s != s.toUpperCase()) return null;
  for (final l in _moldes.values) {
    for (final x in l) {
      final r = x.emMaiusculas(s);
      if (r != null) return r;
    }
  }
  return null;
}

/// Uma frase do dicionário no meio de outra, já sem a maiúscula do começo.
String? _minuscula(String s) {
  if (s.length < 2 || s[0] == s[0].toUpperCase()) return null;
  final m = s[0].toUpperCase() + s.substring(1), r = _exatas[m] ?? _porMolde(m);
  return r == null || r.isEmpty ? null : r[0].toLowerCase() + r.substring(1);
}

extension on _Molde {
  static final _cache = <_Molde, RegExp>{};
  String? emMaiusculas(String s) {
    final re = _cache[this] ??= RegExp(_re.pattern.toUpperCase().replaceAll('(.*?)', '(.*?)'), dotAll: true);
    if (!re.hasMatch(s)) return null;
    final m = re.firstMatch(s)!, partes = [for (var i = 1; i <= m.groupCount; i++) _pedaco(m[i]!)];
    var i = 0;
    return para.toUpperCase().replaceAllMapped(RegExp(r'\{(\d*)\}'), (x) {
      final n = x[1]!.isEmpty ? i++ : int.parse(x[1]!) - 1;
      return n < partes.length ? partes[n] : '';
    });
  }
}
