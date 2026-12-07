import 'package:flutter/material.dart';

import 'api.dart';
import 'partida.dart';
import 'ticker_online.dart' show BuscaTela;

/// Vai direto para a busca de adversário do Trade Battle (partida rápida, X1 online). Usado pela Home, pelo Social e pelo Aprender.
Future<void> procurarAdversario(BuildContext context, Api api) => Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => BuscaTela(
        api: api,
        rota: '/trade/fila',
        titulo: 'Trade Battle · Online',
        confronto: (id) => '/trade/salas/$id/confronto',
        abrir: (id) => MaterialPageRoute<void>(builder: (_) => PartidaTela(api: api, salaId: id)),
        entrar: () => api.post('/trade/fila', {'corrida': 'rapida'}))));
