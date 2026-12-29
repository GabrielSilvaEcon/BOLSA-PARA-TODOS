import 'package:flutter/material.dart';

import 'api.dart';

/// O visual da batalha que o jogador equipou na Loja: cor dos candles e fundo do gráfico. Só aparência.
class VisualBatalha {
  const VisualBatalha({this.alta, this.baixa, this.fundoDe, this.fundoPara, this.imagem});
  final Color? alta, baixa, fundoDe, fundoPara;

  /// Arte do fundo (assets/batalha/<img>.webp), quando o fundo tem uma.
  final String? imagem;

  /// O fundo equipado, na batalha e no replay; null = o da tela. A arte fica escurecida para os candles continuarem fáceis de ler.
  BoxDecoration? get fundo => fundoDe == null || fundoPara == null
      ? null
      : BoxDecoration(
          gradient: LinearGradient(colors: [fundoDe!, fundoPara!], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          image: imagem == null ? null : DecorationImage(image: AssetImage(imagem!), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Color(0x8C000000), BlendMode.darken)),
        );

  static Color? _cor(dynamic s) {
    final t = '${s ?? ''}'.replaceAll('#', '');
    final v = int.tryParse(t, radix: 16);
    return v == null || t.length != 6 ? null : Color(0xFF000000 | v);
  }

  factory VisualBatalha.de(Map? m) {
    final v = m?['velas'] as Map?, f = m?['fundo'] as Map?;
    return VisualBatalha(alta: _cor(v?['alta']), baixa: _cor(v?['baixa']), fundoDe: _cor(f?['de']), fundoPara: _cor(f?['para']), imagem: f?['img'] is String ? 'assets/batalha/${f!['img']}.webp' : null);
  }
}

/// Que parte da arte de um fundo aparece quando ela é cortada num quadro: a luz da Aurora (fbat_cidade) fica no alto; nas outras, o meio.
Alignment focoDoFundo(dynamic img) => img == 'fbat_cidade' ? Alignment.topCenter : Alignment.center;

final visualBatalha = ValueNotifier<VisualBatalha>(const VisualBatalha());

/// Lê do servidor o que está equipado (chamado ao abrir o app e ao mexer na Loja). Se falhar, fica o padrão.
Future<void> carregarVisualBatalha(Api api) async {
  try {
    visualBatalha.value = VisualBatalha.de(await api.get('/loja/visual-batalha'));
  } catch (_) {}
}
