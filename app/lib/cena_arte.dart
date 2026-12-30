import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'pecas_ouro.dart' show barlow;

/// Uma tela inteira medida em pontos da arte (1189 x 2576): a cena cabe em qualquer aparelho e o fundo cobre a tela toda.
class CenaArte extends StatelessWidget {
  const CenaArte({super.key, required this.fundo, required this.filhos, this.tremor = Offset.zero, this.foco = 1300, this.zoom = 1, this.sobre = const []});
  final Widget fundo;

  /// As peças da cena, posicionadas com a escala recebida.
  final List<Widget> Function(double u) filhos;

  /// Camadas de tela cheia, por cima de tudo (clarão, confete).
  final List<Widget> sobre;

  /// Quanto a cena treme, em pontos da arte.
  final Offset tremor;

  /// A altura da arte que não sai do lugar quando o fundo precisa ser maior que a cena.
  final double foco, zoom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bc) {
        final w = bc.maxWidth, h = bc.maxHeight, pad = MediaQuery.paddingOf(context), baixo = pad.bottom * .5;
        final u = min(w / 1189, (h - baixo) / (2576 - (pad.top > 0 ? 40 : 0))), sobra = max(0.0, h - baixo - 2576 * u), y0 = max(sobra / 2, pad.top - 100 * u);
        // o fundo sempre chega ao alto da tela, mesmo com a cena abaixo da câmera do aparelho
        final f = max(max(w / 1189, u + sobra / 1700), u + max(0.0, y0) / foco) * zoom;
        return ClipRect(
          child: Stack(fit: StackFit.expand, children: [
            Transform.translate(
              offset: tremor * u,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(left: (w - 1189 * f) / 2, top: y0 + foco * (u - f), width: 1189 * f, height: 2576 * f, child: fundo),
                Positioned(left: (w - 1189 * u) / 2, top: y0, width: 1189 * u, height: 2576 * u, child: Stack(clipBehavior: Clip.none, children: filhos(u))),
              ]),
            ),
            ...sobre,
          ]),
        );
      });
}

const letraOuro = [Color(0xFFFFE8A2), Color(0xFFF1B941), Color(0xFFD28C24)], letraPrata = [Color(0xFFFFFFFF), Color(0xFFEDF0F5), Color(0xFFB7C0CE)];

/// Letras em relevo: degradê por dentro (recomeça a cada linha) e contorno escuro por fora.
class LetraRelevo extends StatelessWidget {
  const LetraRelevo(this.t, {super.key, required this.tam, required this.u, this.cores = letraOuro, this.altura = 1.1, this.brilho, this.contorno = const Color(0xFF2A1B10), this.grossura = .10, this.letra});
  final String t;
  final double tam, u, altura;
  final List<Color> cores;
  final Color? brilho;
  final Color contorno;

  /// A espessura do contorno, em partes do tamanho da letra.
  final double grossura;

  /// A letra, quando não é a Barlow.
  final TextStyle? letra;

  @override
  Widget build(BuildContext context) {
    final t = tr(this.t), e = (letra ?? barlow(tam * u, forte: true)).copyWith(height: altura), linhas = '\n'.allMatches(t).length + 1;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Stack(children: [
        ExcludeSemantics(
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              text: t,
              style: e.copyWith(
                color: null,
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeJoin = StrokeJoin.round
                  ..strokeWidth = tam * grossura * u
                  ..color = contorno,
                shadows: [if (brilho != null) Shadow(color: brilho!, blurRadius: tam * .3 * u), Shadow(color: const Color(0xCC000000), offset: Offset(0, tam * .05 * u), blurRadius: tam * .08 * u)],
              ),
            ),
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment(0, -1 + 2 / linhas), tileMode: TileMode.repeated, colors: cores, stops: const [.2, .5, .85]).createShader(r),
          child: TextoLivre(t, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: e.copyWith(color: Colors.white)),
        ),
      ]),
    );
  }
}

/// Uma seta cheia que nasce transparente e termina na ponta.
class SetaCheia extends StatelessWidget {
  const SetaCheia({super.key, required this.larg, required this.cores});
  final double larg;
  final List<Color> cores;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(larg, larg * .58), painter: _PintorSeta(cores));
}

class _PintorSeta extends CustomPainter {
  const _PintorSeta(this.cores);
  final List<Color> cores;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    c.drawPath(
        Path()..addPolygon([Offset(0, h * .28), Offset(w * .55, h * .28), Offset(w * .55, 0), Offset(w, h / 2), Offset(w * .55, h), Offset(w * .55, h * .72), Offset(0, h * .72)], true),
        Paint()..shader = LinearGradient(colors: [cores.last.withValues(alpha: 0), cores.last, cores.first], stops: const [0, .45, 1]).createShader(Offset.zero & z));
  }

  @override
  bool shouldRepaint(_PintorSeta o) => o.cores != cores;
}

/// Um fogo de artifício em [q]; [f] 0..1 vai de abrir até sumir.
void pintaFogo(Canvas c, Offset q, double raio, Color cor, double f, int semente) {
  final g = Random(semente), ab = Curves.easeOutCubic.transform(min(1, f / .5)), some = (1 - (f - .45) / .5).clamp(0.0, 1.0);
  if (some <= 0) return;
  final r = Rect.fromCircle(center: q, radius: raio * 1.1);
  c.drawCircle(q, raio * 1.1, Paint()
    ..blendMode = BlendMode.plus
    ..shader = RadialGradient(colors: [cor.withValues(alpha: .3 * some), cor.withValues(alpha: 0)]).createShader(r));
  final risco = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeWidth = raio * .034
    ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: some), cor.withValues(alpha: some), cor.withValues(alpha: some * .9)], stops: const [0, .35, 1]).createShader(r);
  for (var k = 0; k < 26; k++) {
    final a = k * 2 * pi / 26 + g.nextDouble() * .2, x = g.nextDouble(), d = raio * (k.isEven ? .85 + .2 * x : .5 + .25 * x), dir = Offset(cos(a), sin(a));
    final de = max(0.0, (f - .25) / .75) * .7, p = q + dir * d * ab + Offset(0, raio * .33 * f * f);
    c.drawLine(q + dir * d * (.12 + de) * ab, p, risco);
    c.drawCircle(p, raio * .028, Paint()..color = Color.lerp(cor, Colors.white, .5)!.withValues(alpha: some));
  }
}

/// Uma estrela de quatro pontas.
void pintaEstrela(Canvas c, Offset q, double r, Color cor) {
  final p = Path()..moveTo(q.dx, q.dy - r);
  for (final (x, y, mx, my) in const [(1.0, 0.0, 1.0, -1.0), (0.0, 1.0, 1.0, 1.0), (-1.0, 0.0, -1.0, 1.0), (0.0, -1.0, -1.0, -1.0)]) {
    p.quadraticBezierTo(q.dx + mx * r * .12, q.dy + my * r * .12, q.dx + x * r, q.dy + y * r);
  }
  c.drawPath(p, Paint()..color = cor);
}

/// Raios de luz girando em volta de [meio].
void pintaRaios(Canvas c, Offset meio, double raio, Color cor, double forca, double giro) {
  for (var i = 0; i < 20; i++) {
    final a = i * pi / 10 + giro, d = i.isEven ? raio : raio * .81, e = i.isEven ? .055 : .035;
    c.drawPath(
        Path()..addPolygon([meio, meio + Offset(cos(a - e), sin(a - e)) * d, meio + Offset(cos(a + e), sin(a + e)) * d], true),
        Paint()
          ..blendMode = BlendMode.plus
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, raio * .007)
          ..shader = RadialGradient(colors: [cor.withValues(alpha: forca), cor.withValues(alpha: 0)], stops: const [.45, 1]).createShader(Rect.fromCircle(center: meio, radius: d)));
  }
}

final _papel = List.generate(22, (i) {
  final x = Random(i * 41 + 5);
  return (x.nextDouble(), x.nextDouble(), x.nextDouble());
});

/// Papel dourado caindo sem parar, leve; [u] = tamanho de um ponto, [forca] 0..1 = quanto aparece.
void pintaPapel(Canvas c, double w, double h, double u, double s, double forca) {
  for (final (i, g) in _papel.indexed) {
    final f = (s * (.07 + .06 * g.$3) + g.$2) % 1.0;
    c.save();
    c.translate(g.$1 * w + sin(s * 1.3 + i) * 18 * u, f * h);
    c.rotate(s * (1 + g.$3) + i);
    c.scale(1, cos(s * 3 + i).abs() * .75 + .25);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 38 * u, height: 17 * u), Radius.circular(4 * u)),
        Paint()..color = (i % 3 == 0 ? const Color(0xFFFFD663) : const Color(0xFFEBAB29)).withValues(alpha: .9 * forca * min(1, sin(f * pi) * 2.5)));
    c.restore();
  }
}
