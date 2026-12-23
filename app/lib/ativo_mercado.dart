import 'package:flutter/material.dart';

import 'api.dart';
import 'grafico_tela.dart' show rotaGrafico;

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

/// Logo do ativo (ícone do setor) num disco; sem logo, as iniciais.
Widget logoAtivo(Object? logo, String tk, {double tam = 44}) => Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(colors: [Color(0xFF2A579E), Color(0xFF143362)]),
        border: Border.all(color: const Color(0xFF6CA3FF), width: 1.5),
      ),
      alignment: Alignment.center,
      padding: EdgeInsets.all(tam * 0.16),
      child: logo is String && logo.isNotEmpty ? Image.asset('assets/logos/$logo', fit: BoxFit.contain, errorBuilder: (_, __, ___) => _iniciais(tk, tam)) : _iniciais(tk, tam),
    );

Widget _iniciais(String tk, double tam) => Text(tk.length >= 2 ? tk.substring(0, 2) : tk, style: TextStyle(fontSize: tam * 0.32, fontWeight: FontWeight.w900, color: Colors.white));

/// Botão "Ver gráfico completo" (compra e posição da Carteira).
class BotaoVerGrafico extends StatelessWidget {
  const BotaoVerGrafico({super.key, required this.aoTocar});
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const Key('ver_grafico'),
          onPressed: aoTocar,
          icon: const Icon(Icons.candlestick_chart_rounded, color: Color(0xFFFFC93C)),
          label: const Text('Ver gráfico completo', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
          style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFFFC93C)), padding: const EdgeInsets.symmetric(vertical: 11)),
        ),
      );
}
