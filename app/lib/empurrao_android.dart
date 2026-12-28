import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'api.dart';
import 'idioma/idioma.dart';

bool? _tem; // o app foi montado com o projeto do Firebase?
bool _ouvindo = false;
String? _destino, _enviado;
Api? _api;

Future<bool> _iniciar() async {
  if (_tem != null) return _tem!;
  if (!Platform.isAndroid) return _tem = false;
  try {
    await Firebase.initializeApp();
    return _tem = true;
  } catch (_) {
    return _tem = false; // sem app/firebase/google-services.json na compilação: o jogo segue só com os avisos de hora marcada
  }
}

/// Liga ou desliga este celular no servidor. Chamado sempre que a tela inicial carrega ou a escolha muda; só fala com o servidor se algo mudou.
Future<void> sincronizarEmpurrao(Api api, {required bool ligado, required void Function() aoTocar}) async {
  if (!await _iniciar()) return;
  _api = api;
  final m = FirebaseMessaging.instance;
  try {
    if (!_ouvindo) {
      _ouvindo = true;
      FirebaseMessaging.onMessageOpenedApp.listen((x) {
        _destino = '${x.data['abrir'] ?? ''}';
        aoTocar();
      });
      m.onTokenRefresh.listen((t) {
        if (_enviado != null) unawaited(_mandar(t));
      });
      final x = await m.getInitialMessage();
      if (x != null) {
        _destino = '${x.data['abrir'] ?? ''}';
        aoTocar();
      }
    }
    if (ligado) {
      final t = await m.getToken();
      if (t != null && _enviado != '$t ${idiomaAtual.value.codigo}') await _mandar(t);
    } else if (_enviado != '') {
      final t = await m.getToken();
      if (t != null) await api.post('/avisos/aparelho', {'aparelho': t, 'ligado': false});
      _enviado = '';
    }
  } catch (_) {} // sem internet ou sem os serviços do Google: tenta de novo na próxima vez
}

Future<void> _mandar(String t) async {
  final i = idiomaAtual.value.codigo;
  await _api?.post('/avisos/aparelho', {'aparelho': t, 'idioma': i, 'ligado': true});
  _enviado = '$t $i';
}

/// Saiu da conta: o endereço deste celular deixa de existir, e nada mais chega aqui.
Future<void> sairDoEmpurrao() async {
  _enviado = null;
  if (_tem != true) return;
  try {
    await FirebaseMessaging.instance.deleteToken();
  } catch (_) {}
}

/// A tela pedida pelo aviso que a pessoa tocou (uma vez só).
String? destinoDoEmpurrao() {
  final d = _destino;
  _destino = null;
  return d == null || d.isEmpty ? null : d;
}
