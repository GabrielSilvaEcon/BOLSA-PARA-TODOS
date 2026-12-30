import 'dart:ui' as ui;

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
            child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * k), boxShadow: [BoxShadow(color: const Color(0xFFF6C33E).withValues(alpha: acesa ? .75 : .4), blurRadius: 24 * k, spreadRadius: 5 * k)])),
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
                  color: i < nv ? null : const Color(0xFF1D376F),
                  gradient: i < nv ? const RadialGradient(colors: [Color(0xFFFFF0B8), Color(0xFFF5BD3F)]) : null,
                  border: Border.all(color: i < nv ? const Color(0xFFD69423) : const Color(0xFF39589B), width: 1.2 * k),
                  boxShadow: [if (i < nv) BoxShadow(color: const Color(0x99F6C33E), blurRadius: 5 * k)],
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
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(4 * k), color: const Color(0xFF132D69), border: Border.all(color: const Color(0xFF2653A2), width: 1.3 * k)),
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(2 * k),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (tem / custo).clamp(0.0, 1.0),
                    child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(2.5 * k), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: tem >= custo ? const [Color(0xFFFAD567), Color(0xFFE69E26)] : const [Color(0xFF4FB4F5), Color(0xFF1F7FD0)]))),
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

/// A moldura do nível em volta de uma tela de qualquer tamanho (nos monitores da mesa): os cantos e o meio de cada lado não esticam. Ela passa um
/// pouco da tela, para cobrir a moldura desenhada na sala; [e] = pontos de tela por ponto da arte.
class MolduraNivel extends StatefulWidget {
  const MolduraNivel({super.key, required this.nivel, required this.e});
  final int nivel;
  final double e;

  @override
  State<MolduraNivel> createState() => _MolduraNivelState();
}

class _MolduraNivelState extends State<MolduraNivel> {
  ImageStream? _st;
  ui.Image? _img;
  late final _ouve = ImageStreamListener((i, _) {
    if (mounted) setState(() => _img = i.image);
  }, onError: (_, __) {});

  void _busca() {
    _st?.removeListener(_ouve);
    _st = AssetImage(MonitorSetup.moldura(widget.nivel)).resolve(createLocalImageConfiguration(context))..addListener(_ouve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_st == null) _busca();
  }

  @override
  void didUpdateWidget(MolduraNivel v) {
    super.didUpdateWidget(v);
    if (v.nivel != widget.nivel) _busca();
  }

  @override
  void dispose() {
    _st?.removeListener(_ouve);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _img == null ? null : _PintorMoldura(_img!, widget.nivel.clamp(1, 5), widget.e)));
}

class _PintorMoldura extends CustomPainter {
  const _PintorMoldura(this.img, this.nivel, this.e);
  final ui.Image img;
  final int nivel;
  final double e;

  // onde a moldura começa e acaba na arte de 344 pontos (o pé do monitor fica de fora)
  static const _borda = Rect.fromLTRB(5, 31.6, 338.8, 263), _touro = Rect.fromLTRB(131, 5, 203, 74);

  @override
  void paint(Canvas c, Size z) {
    final k = img.width / 344, p = Paint()..filterQuality = FilterQuality.medium;
    void corta(Rect de, Rect para) => c.drawImageRect(img, Rect.fromLTRB(de.left * k, de.top * k, de.right * k, de.bottom * k), para, p);
    // cada lado: canto, trecho que estica, meio, trecho que estica e canto
    (List<double>, List<double>) cortes(double a, double b, double canto, double meio, double tam) {
      final m = (a + b) / 2, d = tam / 2;
      return ([a, a + canto, m - meio, m + meio, b - canto, b], [0, canto * e, d - meio * e, d + meio * e, tam - canto * e, tam]);
    }

    final (dx, px) = cortes(_borda.left, _borda.right, 66, 38, z.width);
    final (dy, py) = cortes(_borda.top, _borda.bottom, 62, 24, z.height);
    for (var i = 0; i < 5; i++) {
      for (var j = 0; j < 5; j++) {
        if (i > 0 && i < 4 && j > 0 && j < 4) continue; // a tela
        if (nivel == 5 && j == 0 && i == 2) {
          // atrás do touro, a barra lisa do lado
          corta(Rect.fromLTRB(128.5, dy[0], 131, dy[1]), Rect.fromLTRB(px[2], py[0], px[3], py[1]));
          continue;
        }
        corta(Rect.fromLTRB(dx[i], dy[j], dx[i + 1], dy[j + 1]), Rect.fromLTRB(px[i], py[j], px[i + 1], py[j + 1]));
      }
    }
    if (nivel < 5) return;
    // o touro, menor, sentado na borda: não cobre o nome
    final t = e * .6, r = Rect.fromLTWH(z.width / 2 - _touro.width / 2 * t, 21 * e - _touro.height * t, _touro.width * t, _touro.height * t);
    c.save();
    c.clipPath(Path()..addPolygon([for (final (x, y) in const [(0.0, 0.0), (72.0, 0.0), (72.0, 26.0), (64.0, 27.0), (62.0, 36.0), (54.0, 40.0), (52.0, 58.0), (44.0, 69.0), (28.0, 69.0), (20.0, 58.0), (18.0, 40.0), (10.0, 36.0), (8.0, 27.0), (0.0, 26.0)]) r.topLeft + Offset(x, y) * t], true));
    corta(_touro, r);
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorMoldura o) => o.img != img || o.nivel != nivel || o.e != e;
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
    c.drawRect(r, Paint()..shader = const RadialGradient(radius: .9, colors: [Color(0xFF203D76), Color(0xFF162C5E)]).createShader(r));
    if (trancado) return;
    final g = Paint()
      ..color = const Color(0x2E3A7BA3)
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
      ..color = const Color(0x332E5FA0));
  }

  @override
  bool shouldRepaint(_Tela o) => o.trancado != trancado;
}
