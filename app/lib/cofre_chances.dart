import 'package:flutter/material.dart' hide Semantics, Text;

import 'cofres.dart' show arteCofre, coresCofre, nomesCofre;
import 'idioma/pecas.dart';
import 'pecas_ouro.dart' show BotaoOuro, barlow, cinzaLetra, janelaOuro, ouroLetra;
import 'revelacao.dart' show milhar;
import 'som.dart';
import 'toque.dart';

/// As chances dos cofres, do jeito que o servidor sorteia (`GET /loja`, campo `chances`): nada é calculado aqui.
/// Em cima, os quatro cofres e a chance de cada um numa vitória; embaixo, o que o cofre escolhido pode trazer.
Future<void> abrirChancesCofres(BuildContext context, Map chances, {String raridade = 'comum'}) {
  var rar = raridade;
  return janelaOuro<void>(context, (c, u) => [
        Text('CHANCES DOS COFRES', textAlign: TextAlign.center, style: barlow(72 * u, forte: true, cor: ouroLetra)),
        SizedBox(height: 10 * u),
        Text('Cada cofre traz um prêmio só, por sorteio.', textAlign: TextAlign.center, style: barlow(42 * u, cor: cinzaLetra)),
        SizedBox(height: 36 * u),
        StatefulBuilder(builder: (_, muda) => _Corpo(chances: chances, rar: rar, u: u, aoTrocar: (r) {
              Som.tocar('toque');
              muda(() => rar = r);
            })),
        SizedBox(height: 40 * u),
        BotaoOuro('ENTENDI', key: const Key('chances_fechar'), u: u, larg: 520, alt: 124, tam: 50, aoTocar: () => Navigator.of(c).pop()),
      ]);
}

/// 72 vira "72%"; 6.5 vira "6,5%".
String pctCofre(Object? v) {
  final n = (v as num?) ?? 0;
  return '${n == n.roundToDouble() ? n.round() : n.toStringAsFixed(1).replaceAll('.', ',')}%';
}

class _Corpo extends StatelessWidget {
  const _Corpo({required this.chances, required this.rar, required this.u, required this.aoTrocar});
  final Map chances;
  final String rar;
  final double u;
  final ValueChanged<String> aoTrocar;

  @override
  Widget build(BuildContext context) {
    final vit = (chances['vitoria'] as Map?) ?? const {}, linhas = (((chances['premios'] as Map?) ?? const {})[rar] as List? ?? const []).whereType<Map>();
    final cor = coresCofre[rar]!;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        for (final r in coresCofre.keys)
          Expanded(
            child: Semantics(
              button: true,
              selected: r == rar,
              child: Toque(
                key: Key('chances_$r'),
                behavior: HitTestBehavior.opaque,
                onTap: () => aoTrocar(r),
                child: Container(
                  height: 306 * u,
                  margin: EdgeInsets.symmetric(horizontal: 9 * u),
                  padding: EdgeInsets.fromLTRB(8 * u, 14 * u, 8 * u, 10 * u),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28 * u),
                    color: r == rar ? Color.lerp(const Color(0xFF17316E), coresCofre[r], .28) : const Color(0xFF17316E),
                    border: Border.all(color: r == rar ? coresCofre[r]! : const Color(0xFF3C5A9C), width: (r == rar ? 7 : 3) * u),
                  ),
                  child: Column(children: [
                    Expanded(child: Image.asset(arteCofre(r), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                    SizedBox(height: 6 * u),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(nomesCofre[r]!, style: barlow(46 * u, forte: true, cor: Color.lerp(coresCofre[r], Colors.white, .35)!))),
                  ]),
                ),
              ),
            ),
          ),
      ]),
      SizedBox(height: 30 * u),
      if (vit[rar] != null) ...[
        Text('Quando uma vitória dá cofre, a chance de vir este é ${pctCofre(vit[rar])}.', textAlign: TextAlign.center, style: barlow(44 * u, cor: Colors.white)),
        SizedBox(height: 26 * u),
      ],
      Container(
        padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 8 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(30 * u), color: const Color(0xFF12285C), border: Border.all(color: const Color(0xFF3C5A9C), width: 3 * u)),
        child: Column(children: [
          for (final (i, p) in linhas.indexed) ...[
            if (i > 0) Container(height: 3 * u, color: const Color(0xFF27427F)),
            _linha(p, cor),
          ],
        ]),
      ),
      SizedBox(height: 26 * u),
      if (linhas.any((p) => p['tipo'] == 'golpe')) ...[
        Text('Quem já tem o Sino da Bolsa recebe uma peça de avatar lendária no lugar dele.', textAlign: TextAlign.center, style: barlow(38 * u, cor: cinzaLetra)),
        SizedBox(height: 12 * u),
      ],
      Text('Vale para os cofres das vitórias e das ligas. Se você já tiver todas as peças dessa raridade, vem uma de outra. Se não faltar nenhuma peça, vêm 10 TickerCoins. Se nenhum setup precisar de repetidos, vem T\$.', textAlign: TextAlign.center, style: barlow(38 * u, cor: cinzaLetra)),
    ]);
  }

  Widget _linha(Map p, Color cor) {
    final tipo = p['tipo'], n = p['valor'] is num ? (p['valor'] as num).toInt() : 0, pct = ((p['pct'] as num?) ?? 0).toDouble();
    final (arte, nome) = switch (tipo) {
      'fragmentos' => ('passe/ic_cartas', '$n cópias de um setup'),
      'ts' => ('moedas/ts', 'T\$ ${milhar(n)}'),
      'golpe' => ('golpe/sino1', 'Setup especial Sino da Bolsa'),
      _ => ('passe/av_raro', switch (p['raridade']) { 'lendario' => 'Peça de avatar lendária', 'epico' => 'Peça de avatar épica', 'comum' => 'Peça de avatar simples', _ => 'Peça de avatar rara' }),
    };
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 20 * u),
      child: Row(children: [
        SizedBox(width: 118 * u, height: 108 * u, child: Image.asset('assets/$arte.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        SizedBox(width: 28 * u),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nome, style: barlow(48 * u, forte: true, cor: Colors.white)),
            SizedBox(height: 12 * u),
            ClipRRect(
              borderRadius: BorderRadius.circular(9 * u),
              child: SizedBox(
                height: 18 * u,
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(color: Color(0xFF27427F)),
                  FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: (pct / 100).clamp(0.0, 1.0), child: ColoredBox(color: cor)),
                ]),
              ),
            ),
          ]),
        ),
        SizedBox(width: 24 * u),
        SizedBox(width: 170 * u, child: Text(pctCofre(pct), textAlign: TextAlign.right, style: barlow(64 * u, forte: true, cor: ouroLetra))),
      ]),
    );
  }
}
