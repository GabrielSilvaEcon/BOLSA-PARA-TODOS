import 'dart:async';

import 'package:flutter/widgets.dart';

/// Estado do chat SEM interface (testável): junta mensagens novas por `id` (o cursor do servidor é inclusivo, então vem repetida), guarda o cursor
/// e o ponto de paginação para trás. Nada de regra de negócio: o servidor decide quem pode ler, enviar e o que foi removido.
class ChatEstado {
  final List<Map<String, dynamic>> itens = []; // do mais antigo para o mais novo
  final Set<String> _ids = {};
  String? cursor;
  bool temMaisAntigas = false;
  int proximoMs = 5000;

  /// Aplica a resposta do servidor. Devolve quantas mensagens são realmente novas.
  int aplicar(Map<String, dynamic> r, {bool antigas = false}) {
    final novas = <Map<String, dynamic>>[];
    for (final m in (r['itens'] as List? ?? const [])) {
      final mm = Map<String, dynamic>.from(m as Map);
      final id = mm['id'].toString();
      if (_ids.add(id)) {
        novas.add(mm);
      } else {
        // mensagem já conhecida pode ter sido removida/ocultada pela moderação
        final i = itens.indexWhere((x) => x['id'] == id);
        if (i >= 0 && mm['removida'] == true && itens[i]['removida'] != true) itens[i] = mm;
      }
    }
    if (antigas) {
      itens.insertAll(0, novas);
      temMaisAntigas = r['tem_mais_antigas'] == true;
    } else {
      itens.addAll(novas);
      if (cursor == null) temMaisAntigas = r['tem_mais_antigas'] == true;
    }
    cursor = (r['cursor'] as String?) ?? cursor;
    proximoMs = ((r['proximo_ms'] as num?) ?? 5000).toInt().clamp(2000, 60000);
    return novas.length;
  }

  String? get maisAntiga => itens.isEmpty ? null : itens.first['em'] as String?;
}

/// Consulta periódica do chat com as regras do projeto: **só com a tela visível e o app em primeiro plano**. Em segundo plano (ou com outra tela por cima)
/// nenhuma consulta é feita; ao voltar, busca na hora e retoma o ritmo (5 s, ou o que o servidor mandar em `proximo_ms`).
class Polling with WidgetsBindingObserver {
  Polling({required this.consultar, required this.visivel, Duration inicial = const Duration(seconds: 5), this.aoErro}) : _intervalo = inicial;
  final Future<Duration?> Function() consultar; // devolve o próximo intervalo (ou null para manter)
  final bool Function() visivel; // a tela é a do topo?
  final void Function(Object)? aoErro;
  Duration _intervalo;
  Timer? _t;
  bool _primeiroPlano = true;
  bool _ocupado = false;
  bool _ativo = false;
  int consultas = 0;

  void iniciar() {
    if (_ativo) return;
    _ativo = true;
    WidgetsBinding.instance.addObserver(this);
    _agendar();
  }

  void parar() {
    _ativo = false;
    _t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }

  void _agendar() {
    _t?.cancel();
    if (!_ativo || !_primeiroPlano) return;
    _t = Timer(_intervalo, _tick);
  }

  Future<void> _tick() async {
    if (!_ativo || !_primeiroPlano) return;
    if (visivel() && !_ocupado) {
      _ocupado = true;
      try {
        consultas++;
        final prox = await consultar();
        if (prox != null) _intervalo = prox;
      } catch (e) {
        aoErro?.call(e);
      } finally {
        _ocupado = false;
      }
    }
    _agendar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    final volta = estado == AppLifecycleState.resumed;
    if (volta == _primeiroPlano) return;
    _primeiroPlano = volta;
    if (volta) {
      _t?.cancel();
      _t = Timer(Duration.zero, _tick); // voltou: atualiza já
    } else {
      _t?.cancel(); // segundo plano: para de consultar
    }
  }
}
