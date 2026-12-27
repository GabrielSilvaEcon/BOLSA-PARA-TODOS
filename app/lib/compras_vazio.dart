import 'api.dart';

/// Navegador: sem compras (ver compras.dart).
bool get comprasNoAparelho => false;

Future<Map<String, String>> precosDaLoja(Iterable<String> produtos) async => const {};

Future<Map<String, dynamic>?> comprarNaPlay(Api api, String produto) async => null;

Future<void> retomarCompras(Api api, {void Function(Map<String, dynamic>)? aoEntregar}) async {}
