import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'versao.dart' show versaoPlay;

/// Pedido de nota: a janela é da própria Google Play, por cima do jogo, e só existe no app instalado pela loja.
/// Regras do Google: nada de perguntar antes se a pessoa gostou, nada de prêmio e nada de botão que abra a janela (a loja decide se ela aparece
/// e nunca conta ao app se a pessoa avaliou).
class Avaliacao {
  static const vitorias = 3, descanso = Duration(days: 90);
  static const _n = 'avaliacao_vitorias', _em = 'avaliacao_em';

  @visibleForTesting
  static bool ligado = versaoPlay && !kIsWeb;
  @visibleForTesting
  static DateTime Function() agora = DateTime.now;
  @visibleForTesting
  static Future<bool> Function() pedir = _pedir;

  static Future<bool> _pedir() async {
    final loja = InAppReview.instance;
    if (!await loja.isAvailable()) return false;
    await loja.requestReview();
    return true;
  }

  /// Mais uma vitória neste aparelho. Pede a nota na 3ª e, depois, no máximo uma vez a cada 90 dias. Falhar aqui não aparece para ninguém.
  static Future<void> venceu() async {
    if (!ligado) return;
    try {
      final sp = await SharedPreferences.getInstance();
      final n = (sp.getInt(_n) ?? 0) + 1, em = sp.getInt(_em);
      await sp.setInt(_n, n);
      if (n < vitorias || (em != null && agora().difference(DateTime.fromMillisecondsSinceEpoch(em)) < descanso)) return;
      if (await pedir()) await sp.setInt(_em, agora().millisecondsSinceEpoch);
    } catch (_) {}
  }
}
