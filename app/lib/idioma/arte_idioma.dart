import 'dart:async' show FutureOr;
import 'dart:ui' show ImmutableBuffer;

import 'package:flutter/services.dart';

/// As imagens com letra desenhada (títulos de tela, avisos e figurinhas) têm uma versão por idioma em assets/idiomas/<código>/<mesmo caminho>.
/// Este pacote entrega a versão do idioma em uso no lugar da original; quem mostra a imagem não precisa saber. As versões são feitas por
/// tools/idiomas/letreiros.py e tools/idiomas/emotes.py, sempre do mesmo tamanho da original.
class ArteIdioma extends AssetBundle {
  ArteIdioma(this.codigo, this.trocas);
  final String codigo;
  final Set<String> trocas;

  /// O pacote do idioma. Sem versões próprias, é o pacote comum.
  static Future<AssetBundle> de(String codigo, {AssetBundle? base}) async {
    final b = base ?? rootBundle, pasta = 'assets/idiomas/$codigo/';
    final manifesto = await AssetManifest.loadFromAssetBundle(b);
    final trocas = {for (final a in manifesto.listAssets()) if (a.startsWith(pasta)) 'assets/${a.substring(pasta.length)}'};
    return trocas.isEmpty ? b : ArteIdioma(codigo, trocas);
  }

  String _real(String k) => trocas.contains(k) ? 'assets/idiomas/$codigo/${k.substring(7)}' : k;

  @override
  Future<ByteData> load(String key) => rootBundle.load(_real(key));
  @override
  Future<ImmutableBuffer> loadBuffer(String key) => rootBundle.loadBuffer(_real(key));
  @override
  Future<String> loadString(String key, {bool cache = true}) => rootBundle.loadString(key, cache: cache);
  @override
  Future<T> loadStructuredData<T>(String key, Future<T> Function(String value) parser) => rootBundle.loadStructuredData(key, parser);
  @override
  Future<T> loadStructuredBinaryData<T>(String key, FutureOr<T> Function(ByteData data) parser) => rootBundle.loadStructuredBinaryData(key, parser);
}
