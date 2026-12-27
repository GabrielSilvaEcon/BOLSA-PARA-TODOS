import 'package:flutter/material.dart';

import 'api.dart';
import 'mesa_incompleta.dart';
import 'navegacao.dart' show abrirAba;
import 'partida.dart';
import 'portal.dart';

/// BATALHAR / Procurar adversário do Trade Battle (partida rápida, X1 online): a interface some e fica só a arena; a porta
/// abre quando o servidor confirma o adversário. Usado pela Home, pelo Social, pelo Aprender e pelo Ranking.
/// Toda batalha é a rápida, de barras de 15 minutos (1 hora e 1 dia ficam no servidor, para eventos e torneios).

bool _indo = false; // um segundo toque no BATALHAR não abre outra busca

Future<void> procurarAdversario(BuildContext context, Api api) async {
  if (_indo) return;
  _indo = true;
  try {
    if (!await setupsProntos(context, api) || !context.mounted) return;
  } finally {
    _indo = false;
  }
  return abrirPortal(context,
    api: api,
    rota: '/trade/fila',
    entrar: () => api.post('/trade/fila', const {'corrida': 'rapida'}),
    confronto: (id) => '/trade/salas/$id/confronto',
    abrir: (id) => PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, __, ___) => PartidaTela(api: api, salaId: id),
          transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: filho),
        ));
}

/// Antes da Batalha: com a mesa incompleta (menos de 3 setups), oferece montar na hora ou abrir a Minha Mesa.
/// Devolve true quando pode seguir para a partida. Sem rede, deixa seguir (o servidor confere de novo).
Future<bool> setupsProntos(BuildContext context, Api api) async {
  if (MesaIncompletaTela.completa(api)) return true;
  final Map<String, dynamic> d;
  // a primeira vez depende do servidor: a tela escurece na hora, para o toque não parecer perdido
  final espera = OverlayEntry(builder: (_) => const ColoredBox(color: Color(0x99060C18), child: Center(child: CircularProgressIndicator(color: Color(0xFFF1B846)))));
  Navigator.of(context, rootNavigator: true).overlay?.insert(espera);
  try {
    d = await api.get('/setups').timeout(const Duration(seconds: 5));
  } catch (_) {
    return true;
  } finally {
    espera.remove();
  }
  MesaIncompletaTela.anotar(api, d);
  if (MesaIncompletaTela.faltam(d) <= 0 || !context.mounted) return true;
  final escolha = await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<String>(
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, __, ___) => MesaIncompletaTela(api: api, dados: d),
    transitionsBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
  ));
  if (escolha == 'mesa' && context.mounted) {
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst); // o que estiver por cima (Amigos) sai da frente da aba
    abrirAba(5);
  }
  return escolha == 'pronta';
}
