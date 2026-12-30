import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'idioma/idioma.dart' show anotarNomes, idiomaAtual, limparLicao, marcarLicao;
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
      'Accept-Language': idiomaAtual.value.codigo, // lições só do Brasil não vêm para quem joga em outro idioma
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

  static final _adiantadas = <String, ({DateTime vale, bool entregue, String? corpo})>{};
  static int _leva = 0;

  /// Fim da abertura: o que chegar daqui em diante não é mais guardado. Com [limpar], joga fora também o que já chegou.
  static void encerrarAdiantadas({bool limpar = false}) {
    _leva++;
    if (limpar) _adiantadas.clear();
  }

  Future<Map<String, dynamic>> _buscar(String caminho) => _estudo(caminho, _com_tentativas(() => _http.get(Uri.parse('$apiBase$caminho'), headers: _cabecalhos)));

  Future<Map<String, dynamic>> post(String caminho, [Map<String, dynamic>? corpo]) => _estudo(
        caminho,
        _com_tentativas(() => _http.post(Uri.parse('$apiBase$caminho'), headers: _cabecalhos, body: jsonEncode(caminho.startsWith('/aprender') ? limparLicao(corpo ?? {}) : corpo ?? {})), jogada: true),
      );

  /// O que vem do Aprender é traduzido pelo dicionário das lições.
  static Future<Map<String, dynamic>> _estudo(String caminho, Future<Map<String, dynamic>> r) async => caminho.startsWith('/aprender') ? marcarLicao(await r) as Map<String, dynamic> : await r;

  Future<Map<String, dynamic>> put(String caminho, [Map<String, dynamic>? corpo]) => _com_tentativas(
        () => _http.put(Uri.parse('$apiBase$caminho'), headers: _cabecalhos, body: jsonEncode(corpo ?? {})),
      );

  Future<Map<String, dynamic>> delete(String caminho) => _com_tentativas(() => _http.delete(Uri.parse('$apiBase$caminho'), headers: _cabecalhos));

  Future<Map<String, dynamic>> _com_tentativas(Future<http.Response> Function() chamada, {bool jogada = false}) async {
    final curta = _curta;
    final esperas = curta ? [if (jogada) const Duration(milliseconds: 500)] : const [Duration(seconds: 2), Duration(seconds: 4), Duration(seconds: 8)];
    for (var i = 0; ; i++) {
      try {
        final r = await chamada().timeout(Duration(seconds: curta ? 8 : 45));
        if (r.statusCode >= 500 && i < esperas.length) {
          await Future.delayed(esperas[i]);
          continue;
        }
        return _ler(r);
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
