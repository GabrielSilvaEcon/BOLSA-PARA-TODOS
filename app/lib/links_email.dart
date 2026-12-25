import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart' show ValueNotifier;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'idioma/idioma.dart';

/// A pessoa chegou pelo link "trocar senha" do e-mail: falta escolher a senha nova.
final escolhendoSenha = ValueNotifier<bool>(false);

/// O link do e-mail já foi usado, venceu ou foi pedido em outro aparelho.
final linkVencido = ValueNotifier<bool>(false);

bool _salvando = false;

/// Um só ouvinte, ligado na abertura: o Supabase repete os avisos antigos a cada ouvinte novo, e a tela de senha voltaria sozinha.
void vigiarLinksDoEmail() {
  Supabase.instance.client.auth.onAuthStateChange.listen((e) {
    aoMudarSessao(e.event);
    _idiomaNaConta();
  }, onError: aoFalharLink);
  idiomaAtual.addListener(_idiomaNaConta);
}

@visibleForTesting
void aoMudarSessao(AuthChangeEvent e) {
  if (e == AuthChangeEvent.passwordRecovery) escolhendoSenha.value = true;
  if (e == AuthChangeEvent.signedOut) escolhendoSenha.value = false;
  if (e == AuthChangeEvent.signedIn || e == AuthChangeEvent.passwordRecovery) linkVencido.value = false;
}

@visibleForTesting
void aoFalharLink(Object erro, [StackTrace? _]) {
  if (erro is AuthException && (erro.statusCode == 'otp_expired' || erro.message.contains('Code verifier'))) linkVencido.value = true;
}

/// Guarda o idioma do jogo no cadastro do login: é por ele que o e-mail (confirmar conta, trocar senha) sai no idioma da pessoa.
Future<void> _idiomaNaConta() async {
  final auth = Supabase.instance.client.auth, lg = idiomaAtual.value.codigo;
  if (_salvando || auth.currentUser == null || auth.currentUser!.userMetadata?['idioma'] == lg) return;
  _salvando = true;
  try {
    await auth.updateUser(UserAttributes(data: {'idioma': lg}));
  } catch (_) {
    // sem rede: tenta de novo na próxima abertura
  } finally {
    _salvando = false;
  }
}
