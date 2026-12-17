import '../navegacao.dart';
import 'dart:math';

import '../api.dart';

/// Identificador de operação (idempotência): gerado UMA vez por intenção do usuário e reaproveitado se ele tocar de novo ou a rede repetir.
String chaveOp() {
  final r = Random.secure();
  const l = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(20, (_) => l[r.nextInt(l.length)]).join();
}

/// Cache simples com validade: evita pedir de novo a mesma lista ao voltar para a tela (economia de consultas no servidor).
class CacheCla {
  CacheCla({this.validade = const Duration(seconds: 30), DateTime Function()? agora}) : _agora = agora ?? DateTime.now;
  final Duration validade;
  final DateTime Function() _agora;
  final Map<String, (DateTime, Map<String, dynamic>)> _m = {};

  Map<String, dynamic>? ler(String k) {
    final e = _m[k];
    if (e == null || _agora().difference(e.$1) > validade) return null;
    return e.$2;
  }

  void gravar(String k, Map<String, dynamic> v) => _m[k] = (_agora(), v);
  void invalidar([String? prefixo]) => prefixo == null ? _m.clear() : _m.removeWhere((k, _) => k.startsWith(prefixo));
}

/// Todas as chamadas dos Clãs, Reserva e Guerras. NENHUMA regra de negócio aqui: o app só pede, mostra a resposta do servidor e repete a mesma `chave`.
class ClaApi {
  ClaApi(this.api, {CacheCla? cache}) : cache = cache ?? CacheCla();
  final Api api;
  final CacheCla cache;

  Future<Map<String, dynamic>> _lerComCache(String caminho, {bool forcar = false}) async {
    if (!forcar) {
      final c = cache.ler(caminho);
      if (c != null) return c;
    }
    final r = await api.get(caminho);
    cache.gravar(caminho, r);
    return r;
  }

  // ---- clãs
  Future<Map<String, dynamic>> meu({bool forcar = false}) => _lerComCache('/clas/meu', forcar: forcar);
  Future<Map<String, dynamic>> buscar({String busca = '', int pagina = 0, String ordem = 'nivel'}) =>
      _lerComCache('/clas?busca=${Uri.encodeQueryComponent(busca)}&pagina=$pagina&por_pagina=20&ordem=$ordem');
  Future<Map<String, dynamic>> detalhe(String id, {bool forcar = false}) => _lerComCache('/clas/$id', forcar: forcar);
  Future<Map<String, dynamic>> criar(Map<String, dynamic> corpo) async {
    final r = await api.post('/clas', corpo);
    cache.invalidar();
    return r;
  }

  Future<Map<String, dynamic>> entrar(String id, int depositoCentavos, String chave) async {
    final r = await api.post('/clas/$id/entrar', {'chave': chave, 'deposito': depositoCentavos});
    cache.invalidar();
    if (depositoCentavos > 0) saldoMudou.value++; // depósito saiu da Carteira
    return r;
  }

  Future<Map<String, dynamic>> sair(String id) async {
    final r = await api.post('/clas/$id/sair');
    cache.invalidar();
    return r;
  }

  Future<Map<String, dynamic>> solicitar(String id, String msg) => api.post('/clas/$id/solicitar', {'mensagem': msg});
  Future<Map<String, dynamic>> solicitacoes(String id) => api.get('/clas/$id/solicitacoes');
  Future<Map<String, dynamic>> decidirSolicitacao(String id, String sid, bool aceitar) => api.post('/clas/$id/solicitacoes/$sid', {'aceitar': aceitar});
  Future<Map<String, dynamic>> convidar(String id, String email) => api.post('/clas/$id/convidar', {'email': email});
  Future<Map<String, dynamic>> recusarConvite(String id) async {
    final r = await api.post('/clas/$id/convite/recusar');
    cache.invalidar('/clas/meu');
    return r;
  }

  Future<Map<String, dynamic>> cargo(String id, String email, String cargo) async {
    final r = await api.post('/clas/$id/cargo', {'email': email, 'cargo': cargo});
    cache.invalidar('/clas/$id');
    return r;
  }

  Future<Map<String, dynamic>> lideranca(String id, String email) async {
    final r = await api.post('/clas/$id/lideranca', {'email': email});
    cache.invalidar();
    return r;
  }

  Future<Map<String, dynamic>> editar(String id, Map<String, dynamic> corpo) async {
    final r = await api.post('/clas/$id/editar', corpo);
    cache.invalidar();
    return r;
  }

  Future<Map<String, dynamic>> historico(String id, {String? antes}) => api.get('/clas/$id/historico?limite=30${antes == null ? '' : '&antes=${Uri.encodeQueryComponent(antes)}'}');
  Future<Map<String, dynamic>> votacoes(String id) => api.get('/clas/$id/votacoes');
  Future<Map<String, dynamic>> abrirExpulsao(String id, String alvo, String motivo) => api.post('/clas/$id/expulsao', {'alvo': alvo, 'motivo': motivo});
  Future<Map<String, dynamic>> votarExpulsao(String id, String vid, String voto) => api.post('/clas/$id/expulsao/$vid/votar', {'voto': voto});
  Future<Map<String, dynamic>> defesa(String id, String vid, String texto) => api.post('/clas/$id/expulsao/$vid/defesa', {'texto': texto});

  // ---- social
  Future<Map<String, dynamic>> chat(String id, {String? depois, String? antes}) =>
      api.get('/clas/$id/chat?limite=30${depois == null ? '' : '&depois=${Uri.encodeQueryComponent(depois)}'}${antes == null ? '' : '&antes=${Uri.encodeQueryComponent(antes)}'}');
  Future<Map<String, dynamic>> enviarChat(String id, String texto, String chave) => api.post('/clas/$id/chat', {'texto': texto, 'chave': chave});
  Future<Map<String, dynamic>> naoLidas(String id) => api.get('/clas/$id/nao-lidas');
  Future<Map<String, dynamic>> privada(String id, String com, {String? depois, String? antes}) =>
      api.get('/clas/$id/privadas/${Uri.encodeComponent(com)}?limite=30${depois == null ? '' : '&depois=${Uri.encodeQueryComponent(depois)}'}${antes == null ? '' : '&antes=${Uri.encodeQueryComponent(antes)}'}');
  Future<Map<String, dynamic>> enviarPrivada(String id, String para, String texto, String chave) => api.post('/clas/$id/privadas', {'para': para, 'texto': texto, 'chave': chave});
  Future<Map<String, dynamic>> mural(String id, {String? antes}) => api.get('/clas/$id/mural?limite=20${antes == null ? '' : '&antes=${Uri.encodeQueryComponent(antes)}'}');
  Future<Map<String, dynamic>> publicar(String id, Map<String, dynamic> corpo) => api.post('/clas/$id/mural', corpo);
  Future<Map<String, dynamic>> fixar(String id, String pub, bool fixado) => api.post('/clas/$id/mural/$pub/fixar', {'fixado': fixado});
  Future<Map<String, dynamic>> removerPublicacao(String id, String pub) => api.post('/clas/$id/mural/$pub/remover');
  Future<Map<String, dynamic>> denunciar(String id, String mensagem, String motivo) => api.post('/clas/$id/denunciar', {'mensagem_id': mensagem, 'motivo': motivo});
  Future<Map<String, dynamic>> moderacao(String id) => api.get('/clas/$id/moderacao');
  Future<Map<String, dynamic>> decidirDenuncia(String id, String did, String decisao, {int horas = 0}) => api.post('/clas/$id/moderacao/$did', {'decisao': decisao, 'horas': horas});
  Future<Map<String, dynamic>> silenciar(String id, String email, int horas, String motivo) => api.post('/clas/$id/silenciar', {'email': email, 'horas': horas, 'motivo': motivo});
  Future<Map<String, dynamic>> removerMensagem(String id, String mid) => api.post('/clas/$id/chat/$mid/remover');
  Future<Map<String, dynamic>> sucessao(String id) => api.get('/clas/$id/sucessao');
  Future<Map<String, dynamic>> votarSucessao(String id, String sid, String candidato) => api.post('/clas/$id/sucessao/$sid/votar', {'candidato': candidato});

  // ---- Reserva
  Future<Map<String, dynamic>> reserva(String id) => api.get('/clas/$id/reserva');
  Future<Map<String, dynamic>> extrato(String id, {int? antesSeq}) => api.get('/clas/$id/reserva/extrato?limite=30${antesSeq == null ? '' : '&antes_seq=$antesSeq'}');
  Future<Map<String, dynamic>> resgatar(String id, int centavos, String chave) async {
    final r = await api.post('/clas/$id/reserva/resgatar', {'chave': chave, 'valor': centavos});
    saldoMudou.value++; // dinheiro da Reserva entrou/saiu da Carteira: topo e Home na hora
    return r;
  }
  Future<Map<String, dynamic>> sacar(String id, int? centavos, String chave) async {
    final r = await api.post('/clas/$id/reserva/sacar', {'chave': chave, if (centavos != null) 'valor': centavos});
    saldoMudou.value++; // dinheiro da Reserva entrou/saiu da Carteira: topo e Home na hora
    return r;
  }
  Future<Map<String, dynamic>> reinvestir(String id, int? centavos, String chave) async {
    final r = await api.post('/clas/$id/reserva/reinvestir', {'chave': chave, if (centavos != null) 'valor': centavos});
    saldoMudou.value++; // dinheiro da Reserva entrou/saiu da Carteira: topo e Home na hora
    return r;
  }
  Future<Map<String, dynamic>> reinvestirAuto(String id, bool ligado) => api.post('/clas/$id/reserva/reinvestir-auto', {'ligado': ligado});

  // ---- Guerras
  Future<Map<String, dynamic>> guerraAtual(String id) => api.get('/clas/$id/guerras/atual');
  Future<Map<String, dynamic>> guerraHistorico(String id) => api.get('/clas/$id/guerras/historico');
  Future<Map<String, dynamic>> guerraDetalhe(String id, String gid) => api.get('/clas/$id/guerras/$gid');
  Future<Map<String, dynamic>> desafiar(String id, String alvo, int formato) => api.post('/clas/$id/guerras', {'alvo': alvo, 'formato': formato});
  Future<Map<String, dynamic>> procurarGuerra(String id, int formato) => api.post('/clas/$id/guerras/procurar', {'formato': formato});
  Future<Map<String, dynamic>> responderDesafio(String id, String gid, bool aceitar) => api.post('/clas/$id/guerras/$gid/responder', {'aceitar': aceitar});
  Future<Map<String, dynamic>> cancelarDesafio(String id, String gid) => api.post('/clas/$id/guerras/$gid/cancelar');
  Future<Map<String, dynamic>> escalacao(String id, String gid) => api.get('/clas/$id/guerras/$gid/escalacao');
  Future<Map<String, dynamic>> escalar(String id, String gid, List<String> emails) => api.post('/clas/$id/guerras/$gid/escalacao', {'emails': emails});
  Future<Map<String, dynamic>> conquistas(String id) => api.get('/clas/$id/conquistas');
  Future<Map<String, dynamic>> rankingTemporada({String? temporada}) => _lerComCache('/clas/ranking/temporada${temporada == null ? '' : '?temporada=$temporada'}');
}
