import 'package:url_launcher/url_launcher.dart';

import 'api.dart' show apiBase;
import 'idioma/idioma.dart';

/// Endereço dos Termos de Uso e da Política de Privacidade, no idioma em que a pessoa está jogando.
Uri get enderecoTermos => Uri.parse('$apiBase/privacidade?idioma=${idiomaAtual.value.codigo}');

/// Abre o guia para mães, pais e responsáveis no navegador.
Future<bool> abrirPaginaResponsaveis() => abrirSite(Uri.parse('$apiBase/responsaveis?idioma=${idiomaAtual.value.codigo}'));

/// Abre os Termos no navegador. Devolve false se o aparelho não conseguiu abrir.
Future<bool> abrirTermos() => abrirSite(enderecoTermos);

/// Abre um endereço no navegador. Devolve false se o aparelho não conseguiu.
Future<bool> abrirSite(Uri endereco) async {
  try {
    return await launchUrl(endereco, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
