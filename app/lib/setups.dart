import 'package:flutter/material.dart';

import 'carta_setup.dart';

/// Setups colecionáveis. Tudo vem do servidor (`GET /setups`): a tela só mostra o que a pessoa conquistou e deixa equipar um.
/// A arte de cada setup mora em assets/setups/<id>/ (o servidor já manda o caminho só quando o arquivo existe); sem arte, entra o
/// espaço provisório, claramente marcado, e nunca uma arte inventada.

/// Ícone provisório de cada setup (desenhado em código até a arte final).
IconData iconeDoSetup(String id) => _iconeDe(id);

IconData _iconeDe(String id) => switch (id) {
      'larry_williams' => Icons.bolt,
      'turtle_trading' => Icons.waves,
      'mark_minervini' => Icons.rocket_launch,
      'martelo' => Icons.vertical_align_bottom,
      'engolfo_alta' => Icons.stacked_bar_chart,
      'estrela_cadente' => Icons.star_border,
      'martelo_invertido' => Icons.vertical_align_top,
      'enforcado' => Icons.vertical_align_bottom,
      'engolfo_baixa' => Icons.stacked_bar_chart,
      'penetracao' => Icons.trending_up,
      'nuvem_negra' => Icons.cloud,
      'harami_alta' => Icons.child_friendly,
      'estrela_manha' => Icons.wb_sunny,
      'estrela_noite' => Icons.nightlight_round,
      'tres_soldados' => Icons.military_tech,
      'tres_corvos' => Icons.flight,
      'ind_mm_cruzamento' => Icons.compare_arrows,
      'ind_ifr' => Icons.speed,
      'ind_tendencia' => Icons.show_chart,
      'ind_vwap' => Icons.balance,
      'ind_volume' => Icons.equalizer,
      'ind_adx' => Icons.fitness_center,
      'ind_macd' => Icons.call_split,
      'ind_obv' => Icons.water_drop,
      'ind_ichimoku' => Icons.cloud_queue,
      'ind_fibonacci' => Icons.architecture,
      'ind_poc' => Icons.align_horizontal_left,
      'ind_gap' => Icons.unfold_more,
      _ => Icons.ssid_chart,
    };

/// Carta do setup: a arte enviada, ou o espaço provisório (marcado) quando ela ainda não existe ou não carrega.
class SetupCarta extends StatelessWidget {
  const SetupCarta({super.key, required this.setup, this.largura = 150});
  final Map<String, dynamic> setup;
  final double largura;

  /// A carta (frente) com a arte da raridade, o desenho do padrão e os textos do cadastro. Para virar ao toque, use [CartaGirando].
  @override
  Widget build(BuildContext context) => CartaSetup(setup: setup, largura: largura);
}

/// Barra das cartas juntadas (anima de `de` até `frag`).
class BarraFragmentos extends StatelessWidget {
  const BarraFragmentos({super.key, required this.frag, required this.custo, this.de, this.cor = const Color(0xFFFFC93C), this.altura = 14});
  final int frag, custo;
  final int? de;
  final Color cor;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final fim = custo <= 0 ? 1.0 : (frag / custo).clamp(0.0, 1.0);
    final ini = custo <= 0 ? fim : ((de ?? frag) / custo).clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: ini, end: fim),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Stack(alignment: Alignment.center, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(altura),
          child: Stack(children: [
            Container(height: altura, color: const Color(0xFF1B2B55)),
            FractionallySizedBox(
              widthFactor: v,
              child: Container(height: altura, decoration: BoxDecoration(gradient: LinearGradient(colors: [cor.withValues(alpha: .75), cor]))),
            ),
          ]),
        ),
        Text('${(v * custo).round().clamp(0, custo)} / $custo', style: TextStyle(fontSize: altura * .72, fontWeight: FontWeight.w900, color: Colors.white, shadows: const [Shadow(blurRadius: 3)])),
      ]),
    );
  }
}
