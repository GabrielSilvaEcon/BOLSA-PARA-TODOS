import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'versao.dart' show versaoPlay;

/// A faixa de idade que a Google Play informa (Play Age Signals), quando a pessoa ou a lei do lugar permite. Só existe no app instalado pela loja.
/// Serve só para proteger mais: o servidor nunca deixa de proteger alguém por causa dela, e ela não vai para anúncio nem para mais nada.
Future<Map<String, dynamic>?> mandarSinalDeIdade(Api api, {bool ligado = versaoPlay}) async {
  if (!ligado || kIsWeb) return null;
  try {
    final r = await const MethodChannel('tickerhunters/avisos').invokeMapMethod<String, dynamic>('idade');
    if (r == null) return null; // não compartilhada, ou a loja não respondeu: vale o que a pessoa informou
    return await api.post('/idade/loja', {'ate': r['ate']});
  } catch (_) {
    return null;
  }
}
