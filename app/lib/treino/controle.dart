import 'dart:async';

import 'package:flutter/foundation.dart';

import 'alvos.dart';
import 'mercado.dart';
import 'passos.dart';

/// Conduz a partida de treino: qual passo está na tela, o que o conclui e quando o relógio anda.
/// Percebe dificuldade (2 erros ou demora) e mostra a ajuda extra do passo.
class ControleTreino extends ChangeNotifier {
  ControleTreino(this.mercado, {this.limiteDemora = const Duration(seconds: 20)}) : passos = passosDe(mercado.treino) {
    mercado.aoEvento = _evento;
    Alvos.ouvinte = _evento;
    _entrar();
  }

  final MercadoTreino mercado;
  final List<Passo> passos;
  final Duration limiteDemora;

  int i = 0, _velasNoPasso = 0, _erros = 0;
  bool terminou = false, _demorou = false;
  Timer? _demora;

  Passo get passo => passos[i];
  bool get dificuldade => _erros >= 2 || _demorou;
  bool get _queda => mercado.estrategia == 'baixa' && passo.queda != null;

  String get titulo => _queda ? passo.queda!.$1 : passo.titulo;
  String get texto => '${_queda ? passo.queda!.$2 : passo.texto}${dificuldade && passo.dica != null ? '\n${passo.dica}' : ''}';
  List<String> get alvos => _queda ? passo.queda!.$3 : passo.alvos;

  /// Passo de ler: tem o botão Entendi.
  bool get leitura => passo.espera == null && passo.velas == 0;

  void _entrar() {
    _velasNoPasso = _erros = 0;
    _demorou = false;
    _demora?.cancel();
    mercado.rodando = passo.velas > 0 || passo.anda;
    mercado.linhaPedida = passo.espera == 'stop' || passo.espera == 'alvo' ? passo.espera : null;
    if (passo.espera != null && !passo.anda) {
      _demora = Timer(limiteDemora, () {
        _demorou = true;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void _evento(String e) {
    if (terminou) return;
    if (e == 'fim') {
      terminou = true;
      _demora?.cancel();
      notifyListeners();
    } else if (passo.espera == e || (e == 'segurou' && passo.velas > 0) || (e == 'vela' && passo.velas > 0 && ++_velasNoPasso >= passo.velas)) {
      proximo();
    }
  }

  void erro() {
    _erros++;
    notifyListeners();
  }

  void proximo() {
    if (i >= passos.length - 1) return;
    i++;
    _entrar();
  }

  @override
  void dispose() {
    _demora?.cancel();
    mercado.aoEvento = null;
    if (Alvos.ouvinte == _evento) Alvos.ouvinte = null;
    super.dispose();
  }
}
