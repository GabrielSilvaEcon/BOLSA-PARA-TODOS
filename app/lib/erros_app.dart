import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart' show apiBase;

/// Quando uma tela quebra, o servidor do jogo fica sabendo ONDE. Vai só o tipo do erro e as linhas do próprio app: nunca a mensagem (ela pode ter um texto
/// do jogador), nem nome, e-mail ou aparelho. No máximo 5 por abertura e cada erro uma vez só.
class ErrosApp {
  static const maximo = 5;
  static final _vistos = <String>{};

  static ({String tipo, String onde})? resumo(Object erro, StackTrace? pilha) {
    final onde = [
      for (final m in RegExp(r'package:tickerhunters/([\w/]+\.dart)[: ](\d+)').allMatches('${pilha ?? ''}').take(4)) '${m[1]}:${m[2]}',
    ].join(' < ');
    final tipo = '${erro.runtimeType}';
    if (_vistos.length >= maximo || !_vistos.add('$tipo|$onde')) return null;
    return (tipo: tipo, onde: onde);
  }

  @visibleForTesting
  static void esquecer() => _vistos.clear();

  static void _mandar(Object erro, StackTrace? pilha) {
    // queda de internet não é defeito do app
    if (erro is TimeoutException || erro is http.ClientException || '${erro.runtimeType}'.contains('SocketException')) return;
    final r = resumo(erro, pilha);
    if (r == null) return;
    String? token;
    try {
      token = Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {}
    if (token == null) return;
    http
        .post(Uri.parse('$apiBase/erros/app'), headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'}, body: jsonEncode({'tipo': r.tipo, 'onde': r.onde}))
        .timeout(const Duration(seconds: 8))
        .then((_) {}, onError: (_) {});
  }
}

void vigiarErros() {
  final antes = FlutterError.onError;
  FlutterError.onError = (d) {
    antes?.call(d);
    ErrosApp._mandar(d.exception, d.stack);
  };
  PlatformDispatcher.instance.onError = (e, p) {
    if (kDebugMode) debugPrint('$e\n$p');
    ErrosApp._mandar(e, p);
    return true; // um erro solto não fecha o jogo
  };
}
