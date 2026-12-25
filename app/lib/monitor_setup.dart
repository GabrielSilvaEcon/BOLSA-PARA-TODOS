import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'cla/cla_troca.dart' show SinalGrande;
import 'grafico_carta.dart';
import 'mesa_pecas.dart' show letraMesa, pastaMesa;

/// Um setup: um monitor de trade com o gráfico do sinal na tela. A moldura melhora a cada nível (cinza, luz azul, cantos dourados, toda dourada e, no 5, com o
/// touro). A arte tem 344 x 286 pontos, com o vão da tela vazado; tudo o que aparece na tela é escrito pelo app.
class MonitorSetup extends StatelessWidget {
  const MonitorSetup({super.key, required this.s, required this.larg, this.nivel, this.escrito = false, this.medidores = true, this.trancado = false, this.acesa = false});
  final Map<String, dynamic> s;
  final double larg;

  /// Nível da moldura (sem ele, vale o do setup; quem ainda não tem o setup vê a moldura do nível 1).
  final int? nivel;

  /// Com nome, lado, luzes do nível e barra na tela (só em tamanho grande). Sem isso, só o gráfico.
  final bool escrito;

  /// Sem eles, a tela escrita mostra só o nome e o lado.
  final bool medidores;
  final bool trancado, acesa;

  static const proporcao = 286 / 344;
  static const pasta = 'assets/setup_painel/';
  static const tela = Rect.fromLTRB(26, 51.5, 318, 245.5);

  static String moldura(int nivel) => '${pasta}nv${nivel.clamp(1, 5)}.webp';

  @override
  Widget build(BuildContext context) {
    final k = larg / 344, nv = nivel ?? (s['nivel'] as num?)?.toInt(), id = '${s['id']}';
    return SizedBox(
      width: larg,
      height: larg * proporcao,
      child: Stack(clipBehavior: Clip.none, children: [
        if (acesa || (nv ?? 0) >= 5)
          Positioned(
            left: 12 * k,
            right: 12 * k,
            top: 40 * k,
            bottom: 28 * k,
            child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * k), boxShadow: [BoxShadow(color: const Color(0xFFF1C75A).withValues(alpha: acesa ? .75 : .4), blurRadius: 24 * k, spreadRadius: 5 * k)])),
          ),
        Positioned.fromRect(
          rect: Rect.fromLTRB((tela.left - 2) * k, (tela.top - 2) * k, (tela.right + 2) * k, (tela.bottom + 2) * k),
          child: CustomPaint(
            painter: _Tela(trancado),
            child: trancado
                ? Center(child: Image.asset('${pastaMesa}cadeado.webp', width: 84 * k, height: 104 * k, fit: BoxFit.fill, filterQuality: FilterQuality.medium))
                : Stack(children: [
                    if (escrito) ..._escritos(k, nv),
                    Positioned(left: (escrito ? 34 : 14) * k, right: (escrito ? 34 : 14) * k, top: (escrito ? 36 : 24) * k, bottom: (!escrito ? 12 : (medidores ? 30 : 8)) * k, child: _grafico(id)),
                  ]),
          ),
        ),
        Positioned.fill(child: Opacity(opacity: trancado ? .55 : 1, child: Image.asset(moldura(nv ?? 1), key: Key('moldura_nv${(nv ?? 1).clamp(1, 5)}'), fit: BoxFit.fill, filterQuality: FilterQuality.medium))),
      ]),
    );
  }

  Widget _grafico(String id) => SinalGrande.tem(id) && !(escrito && medidores)
      ? Center(child: AspectRatio(aspectRatio: escrito ? 1.6 : 1.25, child: CustomPaint(size: Size.infinite, painter: SinalGrande(id, margem: .04))))
      : FittedBox(child: SizedBox(width: 168, height: 102, child: CustomPaint(painter: GraficoCarta(id, tela: TelaGrafico.mini))));

  List<Widget> _escritos(double k, int? nv) {
    final tem = (s['frag'] as num?)?.toInt() ?? 0, custo = (s['custo'] as num?)?.toInt() ?? 0;
    Text t(String x, double tam) => Text(x, maxLines: 1, textScaler: TextScaler.noScaling, style: letraMesa(tam * k, Colors.white));
    final (rotulo, cor) = switch ('${s['direcao']}') { 'venda' => ('VENDA', const Color(0xFFFF6B66)), 'ambos' => ('OS DOIS', const Color(0xFF6FB8F2)), _ => ('COMPRA', const Color(0xFF5BE58A)) };
    return [
      Positioned(
        left: 14 * k,
        top: 10 * k,
        width: ((nv ?? 0) >= 5 ? 108 : 176) * k,
        height: 25 * k,
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: t('${s['nome'] ?? ''}'.toUpperCase(), 21)),
      ),
      if (s['direcao'] != null)
        Positioned(
          right: 13 * k,
          top: 11 * k,
          child: Container(
            height: 21 * k,
            padding: EdgeInsets.symmetric(horizontal: 6 * k),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(4 * k), color: cor.withValues(alpha: .18), border: Border.all(color: cor, width: 1.2 * k), boxShadow: [BoxShadow(color: cor.withValues(alpha: .25), blurRadius: 6 * k)]),
            child: Text(rotulo, textScaler: TextScaler.noScaling, style: letraMesa(12.5 * k, cor)),
          ),
        ),
      if (nv != null && medidores) ...[
        Positioned(left: 14 * k, bottom: 27 * k, child: t('NÍVEL $nv', 13)),
        Positioned(
          left: 14 * k,
          bottom: 12 * k,
          child: Row(children: [
            for (var i = 0; i < 5; i++)
              Container(
                width: 11.5 * k,
                height: 11.5 * k,
                margin: EdgeInsets.only(right: 5 * k),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < nv ? null : const Color(0xFF122036),
                  gradient: i < nv ? const RadialGradient(colors: [Color(0xFFFFF0B8), Color(0xFFF0C25A)]) : null,
                  border: Border.all(color: i < nv ? const Color(0xFFC08A2E) : const Color(0xFF34507A), width: 1.2 * k),
                  boxShadow: [if (i < nv) BoxShadow(color: const Color(0x99F1C75A), blurRadius: 5 * k)],
                ),
              ),
          ]),
        ),
      ],
      if (custo > 0 && medidores)
        Positioned(
          right: 13 * k,
          bottom: 11 * k,
          width: 96 * k,
          height: 16 * k,
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(4 * k), color: const Color(0xFF0C1930), border: Border.all(color: const Color(0xFF2C5C96), width: 1.3 * k)),
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(2 * k),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (tem / custo).clamp(0.0, 1.0),
                    child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(2.5 * k), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: tem >= custo ? const [Color(0xFFF8DC8A), Color(0xFFD99B34)] : const [Color(0xFF4FB4F5), Color(0xFF1F7FD0)]))),
                  ),
                ),
              ),
              t('$tem/$custo', 11),
            ]),
          ),
        ),
    ];
  }
}

/// As costas do monitor, com o logo do jogo: aparece antes de revelar o setup que veio.
class MonitorVerso extends StatelessWidget {
  const MonitorVerso({super.key, required this.larg});
  final double larg;

  @override
  Widget build(BuildContext context) => Image.asset('${MonitorSetup.pasta}verso.webp', key: const Key('setup_verso'), width: larg, height: larg * MonitorSetup.proporcao, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
}

/// O vidro do monitor: azul bem escuro, a grade fina e o reflexo na diagonal.
class _Tela extends CustomPainter {
  const _Tela(this.trancado);
  final bool trancado;

  @override
  void paint(Canvas c, Size z) {
    final r = Offset.zero & z, k = z.width / 296;
    c.drawRect(r, Paint()..shader = const RadialGradient(radius: .9, colors: [Color(0xFF15283F), Color(0xFF0B1424)]).createShader(r));
    if (trancado) return;
    final g = Paint()
      ..color = const Color(0x2E3E8F9E)
      ..strokeWidth = .9 * k;
    for (var x = 25 * k; x < z.width; x += 24.6 * k) {
      c.drawLine(Offset(x, 0), Offset(x, z.height), g);
    }
    for (var y = 24 * k; y < z.height; y += 24.6 * k) {
      c.drawLine(Offset(0, y), Offset(z.width, y), g);
    }
    c.drawPath(
        Path()..addPolygon([Offset(z.width * .16, 0), Offset(z.width * .6, 0), Offset(z.width * .3, z.height * .55), Offset(0, z.height * .55), Offset(0, z.height * .3)], true),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x1FA8D4F0), Color(0x00A8D4F0)]).createShader(Rect.fromLTWH(0, 0, z.width, z.height * .55)));
    c.drawRect(r.deflate(5 * k), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * k
      ..color = const Color(0x332F6A86));
  }

  @override
  bool shouldRepaint(_Tela o) => o.trancado != trancado;
}
