import 'dart:async';

import 'package:flutter/material.dart';

import 'cla_api.dart';

const verdeGuerra = Color(0xFF45B86B), vermelhoGuerra = Color(0xFFFF6B6E), apagadoGuerra = Color(0xFFA2B8C9), claroGuerra = Color(0xFFF4F7F9);

/// "+1,20%" com vírgula e sinal.
String pctGuerra(num? v) {
  final n = (v ?? 0).toDouble();
  return '${n > 0 ? '+' : (n < 0 ? '−' : '')}${n.abs().toStringAsFixed(2).replaceAll('.', ',')}%';
}

/// "+T\$ 1.250": lucro ou prejuízo em centavos, com sinal e sem os centavos.
String lucroGuerra(num? centavos) {
  final n = ((centavos ?? 0) / 100).round();
  return '${n > 0 ? '+' : (n < 0 ? '−' : '')}T\$ ${'${n.abs()}'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
}

Color corGuerra(num? v) => (v ?? 0) > 0 ? verdeGuerra : ((v ?? 0) < 0 ? vermelhoGuerra : claroGuerra);

/// Preço em dólar no jeito brasileiro: 100.250,00 (moedas baratas levam mais casas).
String precoGuerra(num p) {
  final s = p.toStringAsFixed(p >= 100 ? 2 : (p >= 1 ? 3 : 5)).split('.');
  return '${s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')},${s[1]}';
}

/// Uma barra do gráfico: abertura, máxima, mínima e fechamento.
typedef BarraPreco = ({double a, double max, double min, double f});

/// O que as telas da guerra leem do servidor, sempre atual: o estado da guerra, o gráfico (só para quem está operando) e o relógio.
/// NENHUMA regra aqui: preço, lucro, placar e prêmio vêm prontos do servidor.
class DadosGuerra extends ChangeNotifier {
  DadosGuerra(this.api, this.clanId, {this.comGrafico = false});
  final ClaApi api;
  final String clanId;
  final bool comGrafico;

  Map<String, dynamic>? e;
  String? erro;
  List<BarraPreco> barras = const [];
  String intervalo = '15m';
  Timer? _batida;
  final _desdeCarga = Stopwatch();
  DateTime? _agoraServidor;
  int _segundos = 0; // desde a última consulta
  bool _lendo = false, _fim = false;

  Map get regras => (e?['regras'] as Map?) ?? const {};
  Map get eu => (e?['eu'] as Map?) ?? const {};
  Map get meuCla => (e?['meu_cla'] as Map?) ?? const {};
  Map? get resultado => e?['resultado'] as Map?;
  bool get aoVivo => e?['guerra']?['estado'] == 'ao_vivo';
  List<Map> lista(Object? l) => ((l as List?) ?? const []).whereType<Map>().toList();

  /// O ativo sorteado para esta guerra: um só, igual para todos.
  Map get ativo => lista(regras['moedas']).firstOrNull ?? const {};
  String get moeda => '${ativo['simbolo'] ?? ''}';
  String get nomeAtivo => '${ativo['nome'] ?? moeda}';
  num? get preco => (e?['precos'] as Map?)?[moeda] as num?;

  /// Liga a consulta: a cada 6 s com a guerra no ar; encerrada, só de vez em quando e na hora em que a próxima começa.
  void ligar() {
    _batida?.cancel();
    _batida = Timer.periodic(const Duration(seconds: 1), (_) {
      _segundos++;
      if (e == null && erro == null) return;
      final espera = e == null || aoVivo ? 6 : (resultado == null ? 15 : 60);
      if (_segundos >= espera || (_segundos >= 3 && falta == Duration.zero)) carregar(silencioso: true);
      if (e != null) _avisar();
    });
    carregar(silencioso: e != null);
  }

  void pausar() => _batida?.cancel();

  Future<void> carregar({bool silencioso = false}) async {
    if (_lendo && silencioso) return;
    _lendo = true;
    try {
      final r = await api.guerraViva(clanId);
      if (_fim) return;
      e = r;
      erro = null;
      _agoraServidor = DateTime.tryParse('${r['guerra']?['agora']}');
      if (comGrafico) _grafico();
    } catch (x) {
      if (!silencioso) erro = x.toString();
    } finally {
      _lendo = false;
      _segundos = 0;
      _desdeCarga
        ..reset()
        ..start();
      _avisar();
    }
  }

  void trocarIntervalo(String i) {
    if (i == intervalo) return;
    intervalo = i;
    barras = const [];
    _avisar();
    _grafico();
  }

  Future<void> _grafico() async {
    final m = moeda, i = intervalo;
    if (!aoVivo || m.isEmpty) return;
    try {
      final r = await api.graficoViva(clanId, m, intervalo: i);
      double n(Map x, String k) => ((x[k] ?? x['f']) as num).toDouble();
      final v = [for (final x in lista(r['velas'])) (a: n(x, 'a'), max: n(x, 'max'), min: n(x, 'min'), f: n(x, 'f'))];
      if (_fim || m != moeda || i != intervalo) return;
      barras = v;
      _avisar();
    } catch (_) {} // sem o gráfico a ordem continua valendo
  }

  /// Quanto falta para o fim (ao vivo) ou para a próxima guerra (encerrada), pelo relógio do servidor.
  Duration? get falta {
    final alvo = DateTime.tryParse('${(e?['guerra'] as Map?)?[aoVivo ? 'fim' : 'proxima']}');
    if (alvo == null || _agoraServidor == null) return null;
    final d = alvo.difference(_agoraServidor!.add(_desdeCarga.elapsed));
    return d.isNegative ? Duration.zero : d;
  }

  /// "23:59:59"; [dias] separa os dias: "4 dias 12:30:45".
  String contagem({bool dias = false}) {
    final f = falta;
    if (f == null) return '--:--:--';
    String d(int n) => n.toString().padLeft(2, '0');
    final n = dias ? f.inDays : 0, hms = '${d(f.inHours - n * 24)}:${d(f.inMinutes % 60)}:${d(f.inSeconds % 60)}';
    return n == 0 ? hms : '$n dia${n == 1 ? '' : 's'} $hms';
  }

  void _avisar() {
    if (!_fim) notifyListeners();
  }

  @override
  void dispose() {
    _fim = true;
    _batida?.cancel();
    super.dispose();
  }
}
