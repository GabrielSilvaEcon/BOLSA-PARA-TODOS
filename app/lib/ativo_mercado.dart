import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'grafico_tela.dart' show rotaGrafico;
import 'grafico_velas.dart' show numBr;
import 'pecas_ouro.dart';

/// Ativo do jogo que tem gráfico (ação, FII, ETF ou cripto), usado pela Carteira: busca pelo nome ou código e abre o gráfico.
class AtivoMercado {
  AtivoMercado(Map m)
      : codigo = '${m['ticker']}',
        nome = '${m['nome'] ?? ''}',
        logo = m['logo'],
        tipo = '${m['tipo'] ?? 'acao'}',
        _id = '${m['id'] ?? ''}';
  final String codigo, nome, tipo, _id;
  final Object? logo;

  String get caminho => switch (tipo) { 'cripto' => '/mercado/cripto/$_id', 'fii' || 'etf' => '/mercado/fundo/$codigo', _ => '/mercado/acao/$codigo' };
  String get moeda => tipo == 'cripto' ? 'US\$' : 'R\$';
  String get rotuloTipo => switch (tipo) { 'cripto' => 'Cripto', 'fii' => 'FII', 'etf' => 'ETF', _ => 'Ação' };

  static Future<List<AtivoMercado>> buscar(Api api, String texto) async {
    final r = await api.get('/mercado/busca?texto=${Uri.encodeQueryComponent(texto.trim())}');
    return [for (final m in ((r['itens'] as List?) ?? const []).whereType<Map>()) AtivoMercado(m)];
  }

  /// O ativo deste código exato, ou null se o jogo não tem gráfico dele (ex.: ações dos EUA).
  static Future<AtivoMercado?> doCodigo(Api api, String codigo) async {
    final c = codigo.trim().toUpperCase();
    if (c.length < 2) return null;
    for (final a in await buscar(api, c)) {
      if (a.codigo.toUpperCase() == c) return a;
    }
    return null;
  }

  /// Abre o gráfico de dentro da compra ou da posição: o botão de baixo volta para ela.
  Future<void> abrirGrafico(BuildContext context, Api api) =>
      Navigator.of(context).push(rotaGrafico(api, caminho: caminho, codigo: codigo, nome: nome, logo: logo, moeda: moeda, voltarParaOrdem: true));
}

/// Logo do ativo no disco azul de aro dourado das telas de ordem; sem logo, as iniciais.
class DiscoAtivo extends StatelessWidget {
  const DiscoAtivo({super.key, required this.logo, required this.codigo, required this.tam});
  final Object? logo;
  final String codigo;
  final double tam;
  @override
  Widget build(BuildContext context) {
    final ini = Text(codigo.length >= 2 ? codigo.substring(0, 2) : codigo, textScaler: TextScaler.noScaling, style: barlow(tam * .43, forte: true));
    return Container(
      width: tam,
      height: tam,
      padding: EdgeInsets.all(tam * .035),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEEC156), Color(0xFFC18A33)]),
        boxShadow: [BoxShadow(color: const Color(0x80050B16), blurRadius: tam * .08, offset: Offset(0, tam * .04))],
      ),
      child: Container(
        alignment: Alignment.center,
        padding: EdgeInsets.all(tam * .15),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF3663A4), width: tam * .015),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1D4FA2), Color(0xFF173B8A)]),
        ),
        child: logo is String && '$logo'.isNotEmpty ? Image.asset('assets/logos/$logo', fit: BoxFit.contain, errorBuilder: (_, __, ___) => FittedBox(child: ini)) : FittedBox(child: ini),
      ),
    );
  }
}

/// 1234.5 vira "R$ 1.234,50"; abaixo de 1 real, com quatro casas (criptos baratas).
String reais(num v, {String moeda = 'R\$'}) => '$moeda ${numBr(v, v != 0 && v.abs() < 1 ? 4 : 2)}';

/// Quantidade sem zeros à toa: 10, 0,14.
String quantidade(num n) => n == n.roundToDouble() ? numBr(n, 0) : n.toStringAsFixed(6).replaceFirst(RegExp(r'0+$'), '').replaceAll('.', ',');

/// Quantidade digitável, entre os botões de − e +.
class CampoQuantidade extends StatelessWidget {
  const CampoQuantidade({super.key, required this.controle, required this.tam, required this.aoMudar});
  final TextEditingController controle;
  final double tam;
  final VoidCallback aoMudar;
  static double? ler(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  /// Soma [d] sem passar de baixo do zero.
  static void somar(TextEditingController c, double d) {
    final n = ((ler(c) ?? 0) + d).clamp(0.0, 1e9);
    c.text = n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(6).replaceFirst(RegExp(r'0+$'), '').replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: controle,
        onChanged: (_) => aoMudar(),
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]')), LengthLimitingTextInputFormatter(10)],
        cursorColor: ouroLetra,
        // números compridos diminuem para caber entre os botões
        style: barlow(tam * (controle.text.length <= 4 ? 1 : 4.6 / controle.text.length), forte: true),
        decoration: InputDecoration(isDense: true, contentPadding: EdgeInsets.only(bottom: tam * .11), border: InputBorder.none, hintText: '0', hintStyle: barlow(tam, forte: true, cor: cinzaLetra)),
      );
}
