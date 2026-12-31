import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'idioma/idioma.dart' show anotarNomes, limparLicao, marcarLicao;
import 'rede.dart';

/// Servidor do jogo (api/main.py, já no ar no Render). Mesmo motor do app atual.
const String apiBase = 'https://tickerhunters-api.onrender.com';

class ApiErro implements Exception {
  ApiErro(this.mensagem, {this.queda = false});
  final String mensagem;

  /// O servidor está fora ou não respondeu (é queda, e não uma recusa com motivo).
  final bool queda;
  @override
  String toString() => mensagem;
}

/// O recado do servidor quando ele respondeu e recusou. Nulo = foi a conexão que caiu.
String? motivoDoServidor(Object e) => e is ApiErro && !e.queda ? e.mensagem : null;

/// Chamadas ao servidor. O token é lido a cada chamada (o Supabase renova o token sozinho).
class Api {
  Api({this.tokenAtual});
  final String? Function()? tokenAtual;

  static http.Client? _cliente;
  static Zone? _zona;

  /// O mesmo cliente para o app inteiro (a zona só muda nos testes, que trocam o cliente).
  static http.Client get _http {
    if (!identical(_zona, Zone.current)) {
      _zona = Zone.current;
      _cliente = novoCliente();
      _lembradas.clear();
    }
    return _cliente!;
  }

  static bool _curta = false;

  /// Consulta que se repete sozinha (partida, fila, guerra): se uma se perder, a próxima já vem. Espera pouco e não insiste, para a tela não congelar.
  Future<Map<String, dynamic>> consultar(String caminho) {
    _curta = true;
    try {
      return get(caminho);
    } finally {
      _curta = false;
    }
  }

  /// Jogada dentro da partida: espera pouco por resposta e tenta de novo logo. Só para rotas em que o servidor ignora a repetição.
  Future<Map<String, dynamic>> jogar(String caminho, Map<String, dynamic> corpo) {
    _curta = true;
    try {
      return post(caminho, corpo);
    } finally {
      _curta = false;
    }
  }

  Map<String, String> get _cabecalhos {
    final t = tokenAtual?.call();
    return {
      'Content-Type': 'application/json',
      if (t != null && t.isNotEmpty) 'Authorization': 'Bearer $t',
    };
  }

  /// Chamadas com nova tentativa: o servidor grátis "dorme" e leva alguns segundos para acordar.
  /// Tenta até 4 vezes (esperas de 2, 4 e 8 s) quando não há resposta ou o servidor responde 5xx.
  Future<Map<String, dynamic>> get(String caminho) {
    final chave = '${tokenAtual?.call()} $caminho', g = _adiantadas[chave];
    if (g != null) {
      if (DateTime.now().isBefore(g.vale)) {
        // a primeira entrega abre uma janela curta: as abas nascem juntas e algumas pedem a mesma coisa
        if (!g.entregue) _adiantadas[chave] = (vale: DateTime.now().add(Duration(seconds: g.corpo == null ? 1 : 3)), entregue: true, corpo: g.corpo);
        if (g.corpo == null) return Future.error(ApiErro('O servidor não respondeu.', queda: true)); // já tentou na abertura: a tela mostra logo o "tentar de novo"
        return Future.value(jsonDecode(g.corpo!) as Map<String, dynamic>); // cópia: uma tela não mexe nos dados da outra
      }
      _adiantadas.remove(chave);
    }
    return _buscar(caminho);
  }

  /// Busca agora e guarda para a primeira tela que pedir o mesmo [caminho] (a abertura do app usa isto para a tela inicial nascer pronta).
  /// Vale por até 60 s, para a mesma sessão, e só nos 3 s depois da primeira entrega (daí em diante busca de novo).
  Future<Map<String, dynamic>> adiantar(String caminho) async {
    final leva = _leva;
    void guardar(String? corpo) {
      if (leva != _leva) return; // chegou depois que a abertura terminou: já seria velha
      _adiantadas['${tokenAtual?.call()} $caminho'] = (vale: DateTime.now().add(const Duration(seconds: 60)), entregue: false, corpo: corpo);
    }

    try {
      final r = await _buscar(caminho);
      guardar(jsonEncode(r));
      return r;
    } catch (_) {
      guardar(null);
      rethrow;
    }
  }

  // ------------------------------------------------------------------ a última resposta de cada tela
  /// O que cada tela mostrou por último nesta sessão: ela abre com isso na hora e troca pela resposta nova quando chega. Só na memória do aparelho e só da conta aberta.
  /// Fica de fora o que não pode aparecer velho nem por um instante: partida, fila, guerra, carteira, compra e administração.
  static final _lembradas = <String, String>{};
  static String? _donoLembradas;
  static const _maxLembradas = 40;
  static const _telasLembradas = {
    '/aprender', '/batalha/conquistas', '/clas/meu', '/colecao', '/conta', '/conta/atividades', '/loja', '/mensagens', '/passe', '/perfil', '/perfil/personagem', //
    '/setups', '/social', '/trade/batalhas', '/trade/relatorio', '/trofeus',
  };
  static const _gruposLembrados = ['/aprender/area/', '/mensagens/conversa/', '/ranking/', '/social/perfil/'];

  static bool _lembravel(String caminho) => _telasLembradas.contains(caminho.split('?').first) || _gruposLembrados.any(caminho.startsWith);

  /// A resposta anterior de [caminho], ou nulo se ainda não houve. É sempre uma cópia. A tela que usa isto pede a nova em seguida, com [get].
  Map<String, dynamic>? lembrar(String caminho) {
    if (_donoLembradas == null || tokenAtual?.call() != _donoLembradas || !identical(_zona, Zone.current)) return null;
    final t = _lembradas[caminho];
    if (t == null) return null;
    final r = jsonDecode(t) as Map<String, dynamic>;
    return caminho.startsWith('/aprender') ? marcarLicao(r) as Map<String, dynamic> : r;
  }

  static int _acoes = 0;

  /// [acao] = o valor de [_acoes] quando o pedido saiu: se a pessoa agiu nesse meio-tempo, a resposta pode ser de antes da ação e não é guardada.
  void _guardar(String caminho, String? dono, int acao, http.Response r) {
    if (acao != _acoes || dono == null || dono.isEmpty || r.statusCode != 200 || !_lembravel(caminho) || tokenAtual?.call() != dono) return;
    if (_donoLembradas != dono) _lembradas.clear(); // outra conta (ou a sessão foi renovada): nada da anterior aparece
    _donoLembradas = dono;
    _lembradas.remove(caminho);
    if (_lembradas.length >= _maxLembradas) _lembradas.remove(_lembradas.keys.first);
    _lembradas[caminho] = utf8.decode(r.bodyBytes);
  }

  /// Uma ação muda o que as telas dela mostram: essas voltam a esperar a resposta nova (ninguém vê o item que acabou de comprar ainda à venda).
  static void _esquecer(String caminho) {
    _acoes++;
    if (_lembradas.isEmpty) return;
    const premios = ['/batalha', '/colecao', '/loja', '/passe', '/perfil', '/setups', '/trofeus'];
    final area = '/${caminho.split('?').first.split('/').elementAtOrNull(1) ?? ''}';
    final fora = [
      area,
      if (premios.contains(area) || area == '/comeco') ...premios,
      if (area == '/perfil' || area == '/conta') ...['/social', '/perfil'],
      if (area == '/social') '/mensagens',
      if (area == '/alertas') '/mensagens',
    ];
    _lembradas.removeWhere((k, _) => fora.any(k.startsWith));
  }

  /// Busca, uma de cada vez, as telas que a pessoa ainda não abriu, para a primeira visita também ser rápida. Para na primeira falha.
  Future<void> aquecer(List<String> caminhos) async {
    for (final c in caminhos) {
      if (lembrar(c) != null) continue;
      try {
        await consultar(c);
      } catch (_) {
        return;
      }
    }
  }

  static final _adiantadas = <String, ({DateTime vale, bool entregue, String? corpo})>{};
  static int _leva = 0;

  /// Fim da abertura: o que chegar daqui em diante não é mais guardado. Com [limpar], joga fora também o que já chegou.
  static void encerrarAdiantadas({bool limpar = false}) {
    _leva++;
    if (limpar) _adiantadas.clear();
  }

  Future<Map<String, dynamic>> _buscar(String caminho) {
    final dono = tokenAtual?.call(), acao = _acoes;
    return _estudo(caminho, _com_tentativas(() => _http.get(Uri.parse('$apiBase$caminho'), headers: _cabecalhos), aoChegar: (r) => _guardar(caminho, dono, acao, r)));
  }

  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) => _estudo(
        caminho,
        _com_tentativas(() => _http.post(Uri.parse('$apiBase$caminho'), headers: _cabecalhos, body: jsonEncode(caminho.startsWith('/aprender') ? limparLicao(corpo ?? {}) : corpo ?? {})), jogada: true).whenComplete(() => _esquecer(caminho)),
      );

  /// O que vem do Aprender é traduzido pelo dicionário das lições.
  static Future<Map<String, dynamic>> _estudo(String caminho, Future<Map<String, dynamic>> r) async => caminho.startsWith('/aprender') ? marcarLicao(await r) as Map<String, dynamic> : await r;

  Future<Map<String, dynamic>> put(String caminho, [Map<String, dynamic>? corpo]) => _com_tentativas(
        () => _http.put(Uri.parse('$apiBase$caminho'), headers: _cabecalhos, body: jsonEncode(corpo ?? {})),
      ).whenComplete(() => _esquecer(caminho));

  Future<Map<String, dynamic>> delete(String caminho) => _com_tentativas(() => _http.delete(Uri.parse('$apiBase$caminho'), headers: _cabecalhos)).whenComplete(() => _esquecer(caminho));

  Future<Map<String, dynamic>> _com_tentativas(Future<http.Response> Function() chamada, {bool jogada = false, void Function(http.Response)? aoChegar}) async {
    final curta = _curta;
    final esperas = curta ? [if (jogada) const Duration(milliseconds: 500)] : const [Duration(seconds: 2), Duration(seconds: 4), Duration(seconds: 8)];
    for (var i = 0; ; i++) {
      try {
        final r = await chamada().timeout(Duration(seconds: curta ? 8 : 45));
        if (r.statusCode >= 500 && i < esperas.length) {
          await Future.delayed(esperas[i]);
          continue;
        }
        final dados = _ler(r);
        aoChegar?.call(r);
        return dados;
      } catch (e) {
        if (e is ApiErro || i >= esperas.length) rethrow;
        await Future.delayed(esperas[i]);
      }
    }
  }

  Map<String, dynamic> _ler(http.Response r) {
    final dados = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(r.bodyBytes));
    anotarNomes(dados);
    if (r.statusCode >= 400) {
      final msg = dados is Map && dados['detail'] != null ? dados['detail'].toString() : 'Erro ${r.statusCode}';
      throw ApiErro(msg, queda: r.statusCode >= 500);
    }
    return dados as Map<String, dynamic>;
  }
}
