import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'comemoracao.dart' show ComemoracaoCapa;
import 'mesa/golpe_arte.dart' show GolpeCapa;
import 'personagem/cenario.dart';
import 'personagem/personagem.dart';
import 'visual_batalha.dart';

Color _cor(Object? hex, [Color padrao = const Color(0xFF6CA3FF)]) {
  final s = '${hex ?? ''}'.replaceFirst('#', '');
  if (s.length != 6) return padrao;
  final v = int.tryParse(s, radix: 16);
  return v == null ? padrao : Color(0xFF000000 | v);
}

/// Miniatura do item (o que o servidor manda em `previa`): emoji, anel de moldura, tema, fundo, efeito ou texto.
class PreviaItem extends StatelessWidget {
  const PreviaItem(this.p, {super.key, this.tamanho = 72});
  final Map<String, dynamic> p;
  final double? tamanho; // nulo = enche o espaço que tiver

  /// O mesmo desenho da Loja, no tamanho pedido (a animação de prêmio mostra o próprio item, grande).
  @override
  Widget build(BuildContext context) => p['tipo'] == 'avatar' && p['campo'] != 'cenario'
      ? PersonagemFigura(cfg: {...personagemPadrao, '${p['campo']}': '${p['peca']}'}, tamanho: tamanho ?? 72, cabe: true, disco: p['campo'] == 'fundo')
      : SizedBox.square(dimension: tamanho, child: FittedBox(child: _Previa(p)));
}

class _Previa extends StatelessWidget {
  const _Previa(this.p);
  final Map<String, dynamic> p;

  @override
  Widget build(BuildContext context) {
    final cor = _cor(p['cor']);
    switch (p['tipo']) {
      case 'avatar':
        if (p['campo'] == 'cenario') return ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 104, height: 62, child: MiniCenario('${p['peca']}', rosto: const SizedBox.shrink())));
        return PersonagemFigura(cfg: {...personagemPadrao, '${p['campo']}': '${p['peca']}'}, tamanho: 72, cabe: true, disco: p['campo'] == 'fundo');
      case 'emoji':
        return Container(
          width: 62,
          height: 62,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: cor.withValues(alpha: 0.18), border: Border.all(color: cor, width: 2)),
          child: Text('${p['valor'] ?? '⭐'}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 32)),
        );
      case 'anel':
        final cores = ((p['cores'] as List?) ?? const []).map(_cor).toList();
        return Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: cores.length < 2 ? cor : null,
            gradient: cores.length >= 2 ? SweepGradient(colors: [...cores, cores.first]) : null,
            boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.6), blurRadius: 10)],
          ),
          child: ClipOval(child: Image.asset('assets/mascote.webp', fit: BoxFit.cover)),
        );
      case 'tema':
        final pl = (p['paleta'] as Map?) ?? const {};
        return Container(
          width: 92,
          height: 62,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: _cor(pl['fundo'], const Color(0xFF0A192E)), border: Border.all(color: _cor(pl['borda'], cor), width: 2)),
          child: Column(
            children: [
              Container(height: 14, decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: _cor(pl['cartao'], cor))),
              const SizedBox(height: 5),
              Row(children: [
                Expanded(child: Container(height: 16, decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: _cor(pl['elevado'], cor)))),
                const SizedBox(width: 5),
                Container(width: 24, height: 16, decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: _cor(pl['destaque'], cor))),
              ]),
            ],
          ),
        );
      case 'comemoracao':
        return SizedBox(width: 92, height: 80, child: ComemoracaoCapa('${p['comemoracao']}'));
      case 'golpe':
        return SizedBox(width: 92, height: 74, child: GolpeCapa('${p['golpe']}'));
      case 'velas':
        Color c(dynamic x) => VisualBatalha.de({'velas': {'alta': x, 'baixa': x}}).alta ?? cor;
        final a = c(p['alta']), b = c(p['baixa']);
        return Row(mainAxisSize: MainAxisSize.min, key: const Key('previa_velas'), children: [
          for (final (k, h) in [(a, 34.0), (b, 22.0), (a, 40.0), (b, 28.0)])
            Container(width: 10, height: h, margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(color: k, borderRadius: BorderRadius.circular(2))),
        ]);
      case 'fundo':
        return Container(
          width: 92,
          height: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cor, width: 2),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_cor(p['de']), _cor(p['para'])]),
            image: p['img'] is String ? DecorationImage(image: AssetImage('assets/batalha/${p['img']}.webp'), fit: BoxFit.cover) : null,
          ),
        );
      case 'efeito':
        final cores = ((p['cores'] as List?) ?? const []).map(_cor).toList();
        final cs = cores.isEmpty ? [cor] : cores;
        return SizedBox(
          width: 80,
          height: 62,
          child: Stack(
            children: [
              for (var i = 0; i < 7; i++)
                Positioned(
                  left: (i * 23 % 64).toDouble(),
                  top: (i * 17 % 46).toDouble(),
                  child: Icon(i.isEven ? Icons.auto_awesome : Icons.circle, size: i.isEven ? 18 : 10, color: cs[i % cs.length]),
                ),
            ],
          ),
        );
      default:
        return Text('${p['valor'] ?? '★'}', style: TextStyle(fontFamily: 'Baloo2', fontSize: 34, fontWeight: FontWeight.w900, color: cor));
    }
  }
}
