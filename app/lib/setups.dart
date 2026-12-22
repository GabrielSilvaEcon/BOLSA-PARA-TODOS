import 'som.dart';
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

Color _corDe(Map s) => const Color(0xFF4DA3FF); // sem raridade: todas com a mesma cor

/// Carta do setup: a arte enviada, ou o espaço provisório (marcado) quando ela ainda não existe ou não carrega.
class SetupCarta extends StatelessWidget {
  const SetupCarta({super.key, required this.setup, this.largura = 150});
  final Map<String, dynamic> setup;
  final double largura;

  /// A carta (frente) com a arte da raridade, o desenho do padrão e os textos do cadastro. Para virar ao toque, use [CartaGirando].
  @override
  Widget build(BuildContext context) => CartaSetup(setup: setup, largura: largura);
}

/// Aviso de setup novo vindo de um baú.
Future<void> revelarSetup(BuildContext context, Map<String, dynamic> setup, {VoidCallback? abrirMesa, String titulo = 'NOVA CARTA!'}) {
  final cor = _corDe(setup);
  Som.tocar('ativar');
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF10274A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cor, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(titulo, style: TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 12),
            CartaRevelando(setup: setup, largura: 230),
            const SizedBox(height: 10),
            Text('${setup['nome']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 6),
            const Text('Coloque na sua mesa para ela avisar você nas partidas.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12.5)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))),
              if (abrirMesa != null) ...[
                const SizedBox(width: 8),
                Expanded(
                    child: FilledButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          abrirMesa();
                        },
                        child: const Text('Minha Mesa'))),
              ],
            ]),
          ],
        ),
      ),
    ),
  );
}

/// Barra de fragmentos de um setup (anima de `de` até `frag`).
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

/// Fragmentos que vieram num baú ou numa partida: "+4 fragmentos" e a barra enchendo. Se completou, avisa que liberou.
Future<void> revelarFragmentos(BuildContext context, Map f) {
  final n = ((f['n'] as num?) ?? 0).toInt(), frag = ((f['frag'] as num?) ?? 0).toInt(), custo = ((f['custo'] as num?) ?? 1).toInt();
  final liberou = f['liberou'] == true, dono = f['dono'] == true;
  final pronta = dono && !liberou && custo > 0 && frag >= custo; // já dá para tocar em EVOLUIR na mesa
  final nv = ((f['nivel'] as num?) ?? 1).toInt();
  final id = '${f['id']}';
  Som.tocar(liberou || pronta ? 'ativar' : 'moeda');
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF10274A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFFFC93C), width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(liberou ? '🔓 CARTA LIBERADA!' : pronta ? '⭐ PRONTA PARA EVOLUIR!' : '+$n CARTA${n == 1 ? '' : 'S'}!', key: const Key('frag_titulo'), style: const TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, fontSize: 20)),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: .3, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (_, v, ch) => Transform.scale(scale: v, child: ch),
            child: Image.asset(liberou ? 'assets/efeitos/setup_liberado.webp' : pronta ? 'assets/efeitos/nivel.webp' : 'assets/efeitos/fragmentos.webp', key: const Key('frag_arte'), height: 120),
          ),
          const SizedBox(height: 10),
          Text('${f['nome'] ?? id}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 10),
          if (liberou)
            const Text('Você ganhou esta carta! Coloque na sua mesa e use nas partidas X1.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70))
          else ...[
            if (dono) Text('${'★' * nv}', style: const TextStyle(color: Color(0xFFFFC93C), fontSize: 22, letterSpacing: 3)),
            if (custo > 0) BarraFragmentos(frag: frag, custo: custo, de: (frag - n).clamp(0, custo), altura: 18),
            const SizedBox(height: 6),
            Text(pronta ? 'Toque em EVOLUIR em Minha Mesa: nível ${nv + 1}!' : custo - frag <= 0 ? (dono ? 'Nível máximo!' : '') : dono ? 'Faltam ${custo - frag} para o nível ${nv + 1}!' : 'Faltam ${custo - frag} para liberar!', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Continuar'))),
        ]),
      ),
    ),
  );
}
