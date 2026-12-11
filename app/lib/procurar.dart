import 'package:flutter/material.dart';

import 'api.dart';
import 'partida.dart';
import 'portal.dart';

/// BATALHAR / Procurar adversário do Trade Battle (partida rápida, X1 online): a interface some e fica só a arena; a porta
/// abre quando o servidor confirma o adversário. Usado pela Home, pelo Social, pelo Aprender e pelo Ranking.
Future<void> procurarAdversario(BuildContext context, Api api) => abrirPortal(context,
    api: api,
    rota: '/trade/fila',
    entrar: () => api.post('/trade/fila', {'corrida': 'rapida'}),
    confronto: (id) => '/trade/salas/$id/confronto',
    abrir: (id) => PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, __, ___) => PartidaTela(api: api, salaId: id),
          transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: filho),
        ));
