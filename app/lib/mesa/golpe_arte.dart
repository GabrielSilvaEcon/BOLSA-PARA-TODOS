import 'dart:math';

import 'package:flutter/material.dart';

import '../personagem/personagem.dart';
import '../uniforme.dart';

/// Os golpes que existem. "energia" é o grátis; os outros são itens (loja_catalogo.py, tipo "golpe"). Nome que o app não conhece vira energia.
const golpesConhecidos = {'energia', 'touro', 'urso', 'foguete', 'sino', 'baleia'};
String golpeDe(Object? x) => golpesConhecidos.contains(x) ? '$x' : 'energia';

/// Uma pose do golpe em pixels da arte (assets/golpe): onde fica a bola do rosto, os pés e a energia nas mãos.
class PoseGolpe {
  const PoseGolpe(this.n, this.larg, this.alt, this.rosto, this.raio, this.pes, this.mao);
  final int n;
  final double larg, alt, raio;
  final Offset rosto, pes, mao;
}

const posesGolpe = [
  PoseGolpe(1, 598, 778, Offset(289.5, -95.5), 156.3, Offset(299, 766), Offset(107, 247)), // junta a energia
  PoseGolpe(2, 704, 774, Offset(370.5, -95.5), 156.7, Offset(395, 761), Offset(167, 240)), // carregado
  PoseGolpe(3, 845, 805, Offset(480.4, -76.5), 156.6, Offset(491.5, 790), Offset(200, 183)), // solta
  PoseGolpe(4, 547, 869, Offset(326, -93.6), 153.8, Offset(263, 853), Offset(92, 270)), // a energia se apaga
];

/// O rosto do jogador com a expressão de cada pose (o resto do avatar não muda).
const expressaoGolpe = [
  {'sobrancelhas': 'variant02', 'boca': 'variant09'},
  {'sobrancelhas': 'variant02', 'boca': 'variant23'},
  {'sobrancelhas': 'variant02', 'boca': 'variant15'},
  {'sobrancelhas': 'variant10', 'boca': 'variant04', 'olhos': 'variant18'},
];

/// O tamanho de cada arte, em pixels.
const _tam = {
  'touro1': Size(867, 822), 'touro2': Size(888, 797), 'touro3': Size(922, 724), 'touro4': Size(855, 900), //
  'urso1': Size(833, 832), 'urso2': Size(906, 882), 'urso3': Size(913, 819), 'urso4': Size(926, 867), //
  'foguete1': Size(735, 885), 'foguete2': Size(700, 846), 'foguete3': Size(898, 840), 'foguete4': Size(750, 761), 'blocos': Size(367, 491), //
  'sino1': Size(745, 887), 'sino2': Size(920, 892), 'sino3': Size(745, 875), 'sino4': Size(953, 948), //
  'baleia1': Size(895, 879), 'baleia2': Size(914, 800), 'baleia3': Size(780, 867), 'baleia4': Size(922, 796),
};
double altoGolpe(String n, double larg) => larg * _tam[n]!.height / _tam[n]!.width;

/// As imagens que cada golpe usa (para carregar antes de a cena começar).
List<String> artesDoGolpe(String golpe) => ['cenario', for (final n in _tam.keys) if (n.startsWith(golpe) || (golpe == 'foguete' && n == 'blocos')) n];

Widget imagemGolpe(String n) => Image.asset('assets/golpe/$n.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true);

/// O corpo da pose com o rosto do jogador por trás da gola.
class CorpoGolpe extends StatelessWidget {
  const CorpoGolpe(this.p, this.cfg, {super.key});
  final PoseGolpe p;
  final Map<String, String> cfg;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final k = bc.maxWidth / p.larg, ela = corpoEla('golpe/pose${p.n}', cfg), rosto = ela?.rosto ?? p.rosto, lado = (ela?.raio ?? p.raio) * 1.03 / .2896 * k;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(left: rosto.dx * k - .477 * lado, top: rosto.dy * k - .508 * lado, width: lado, height: lado, child: PersonagemFigura(cfg: cfg, tamanho: lado)),
          camadaCorpo('golpe/pose${p.n}', cfg, Rect.fromLTWH(0, 0, p.larg, p.alt), k),
        ]);
      });
}

/// O foguete com o rosto do jogador na janela. As janelas foram medidas na arte: centro, meia largura e meia altura.
class FogueteGolpe extends StatelessWidget {
  const FogueteGolpe(this.n, this.cfg, {super.key, this.vazio = false});

  /// Antes de o jogador embarcar, a janela não tem ninguém.
  final bool vazio;
  final int n;
  final Map<String, String> cfg;
  static const _janelas = {1: (Offset(367.2, 246.4), 47.0, 47.0, 0.0), 2: (Offset(526.5, 173.5), 45.5, 45.5, .3), 3: (Offset(448.6, 431.8), 77.0, 46.5, 0.0)};

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final (c, rx, ry, giro) = _janelas[n]!;
        final k = bc.maxWidth / _tam['foguete$n']!.width, lado = 40 * (n == 3 ? 1.12 : 1) / .2896 * k;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: (c.dx - rx) * k,
            top: (c.dy - ry) * k,
            width: rx * 2 * k,
            height: ry * 2 * k,
            child: ClipOval(
              child: Stack(clipBehavior: Clip.none, children: [
                const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0xFF7FD0F2), Color(0xFF1D4F86)])))),
                if (!vazio) Positioned(left: rx * k - .477 * lado, top: (ry + 5) * k - .508 * lado, width: lado, height: lado, child: Transform.rotate(angle: giro, child: PersonagemFigura(cfg: cfg, tamanho: lado))),
              ]),
            ),
          ),
          Positioned.fill(child: imagemGolpe('foguete$n')),
        ]);
      });
}

/// O golpe parado, para a Loja, a Coleção e a janela do cofre. Enche o espaço que tiver, em pé no chão.
class GolpeCapa extends StatelessWidget {
  const GolpeCapa(this.golpe, {super.key, this.cfg});
  final String golpe;
  final Map<String, String>? cfg;

  @override
  Widget build(BuildContext context) {
    final eu = cfg ?? personagemPadrao;
    Widget em(double x, double y, double l, String n, [Widget? f]) => Positioned(left: x, top: y, width: l, height: altoGolpe(n, l), child: f ?? imagemGolpe(n));
    return FittedBox(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: 1000,
        height: 900,
        child: Stack(clipBehavior: Clip.none, children: switch (golpeDe(golpe)) {
          'touro' => [em(30, 40, 940, 'touro2')],
          'urso' => [em(50, 14, 900, 'urso2')],
          'foguete' => [em(390, 10, 600, 'foguete4'), em(40, 0, 740, 'foguete2', FogueteGolpe(2, eu))],
          'baleia' => [em(20, 60, 960, 'baleia2')],
          'sino' => [em(70, 0, 860, 'sino4'), em(200, 175, 600, 'sino1')],
          _ => [
              const Positioned(left: 40, top: 200, width: 560, height: 560, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0xFFFFF3C4), Color(0xCCFFC23E), Color(0x00FF9A2E)], stops: [0, .3, 1])))),
              Positioned(left: 250, top: 225, width: 610, height: 610 * 774 / 704, child: CorpoGolpe(posesGolpe[1], {...eu, ...expressaoGolpe[1]})),
            ],
        }),
      ),
    );
  }
}

/// A tela trincada na hora em que o golpe acerta: [k] vai de 0 (acertou) a 1 (sumiu).
class RachaduraGolpe extends CustomPainter {
  const RachaduraGolpe(this.k, this.cor, {this.garras = false});
  final double k;
  final Color cor;

  /// Os quatro riscos da patada, por cima das rachaduras.
  final bool garras;

  @override
  void paint(Canvas c, Size z) {
    if (k <= 0 || k >= 1) return;
    final o = Offset(z.width * .5, z.height * .55), some = (1 - pow(k, 3)).toDouble(), cresce = Curves.easeOut.transform((k / .12).clamp(0.0, 1.0)), r = Random(11);
    final fio = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = z.width * .006..color = Colors.white.withValues(alpha: .85 * some);
    final luz = Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * .02..color = cor.withValues(alpha: .35 * some)..blendMode = BlendMode.plus;
    const n = 13;
    final pontas = <List<Offset>>[];
    for (var i = 0; i < n; i++) {
      var a = 2 * pi * i / n + r.nextDouble() * .3, p = o + Offset(cos(a), sin(a)) * z.width * .1;
      final pts = [p];
      for (var j = 0; j < 5; j++) {
        a += (r.nextDouble() - .5) * .5;
        p += Offset(cos(a), sin(a)) * z.width * (.12 + .1 * r.nextDouble()) * cresce;
        pts.add(p);
      }
      pontas.add(pts);
      final cam = Path()..addPolygon(pts, false);
      c.drawPath(cam, luz);
      c.drawPath(cam, fio);
    }
    for (var i = 0; i < n; i++) {
      for (final j in [1, 3]) {
        if (r.nextDouble() < .6) c.drawLine(pontas[i][j], pontas[(i + 1) % n][j], fio);
      }
    }
    if (!garras) return;
    final corre = Curves.easeOut.transform((k / .16).clamp(0.0, 1.0));
    for (var i = 0; i < 4; i++) {
      final x = z.width * (.42 + .2 * i), a = Offset(x, z.height * (.2 + .015 * i)), b = Offset(x - z.width * .46, z.height * (.8 + .015 * i)), m = Offset(x - z.width * .08, z.height * .55), g = z.width * .022;
      Offset em(double t) => a * ((1 - t) * (1 - t)) + m * (2 * t * (1 - t)) + b * (t * t);
      final esq = <Offset>[], dir = <Offset>[];
      for (var s = 0; s <= 16; s++) {
        final t = s / 16 * corre, w = g * sin(pi * (s / 16));
        esq.add(em(t) + Offset(-w, -w * .3));
        dir.add(em(t) + Offset(w, w * .3));
      }
      final risco = Path()..addPolygon([...esq, ...dir.reversed], true);
      c.drawPath(risco, Paint()..color = cor.withValues(alpha: .6 * some)..maskFilter = MaskFilter.blur(BlurStyle.normal, g));
      c.drawPath(risco, Paint()..color = const Color(0xFFF2FCFF).withValues(alpha: some));
    }
  }

  @override
  bool shouldRepaint(RachaduraGolpe o) => o.k != k;
}

/// O ouro líquido no chão da baleia: enche até [k] e ondula. [nivel] é a altura da superfície, em fração da tela.
class MarGolpe extends CustomPainter {
  const MarGolpe(this.k, this.t, this.nivel);
  final double k, t, nivel;

  @override
  void paint(Canvas c, Size z) {
    if (k <= 0) return;
    for (final (i, cor, borda) in const [(0, Color(0xFFB36A12), Color(0xFF6B3A06)), (1, Color(0xFFE09A22), Color(0xFF7A4508)), (2, Color(0xFFFFC94A), Color(0xFF8A520C))]) {
      final y0 = z.height * (1.02 - (1.02 - nivel) * k + .022 * i), a = z.height * (.008 + .002 * i);
      double y(double x) => y0 + a * sin(x / z.width * (7 + 2 * i) + t * (2.1 + .7 * i) + i * 1.9) + a * .5 * sin(x / z.width * 15 - t * 1.7 + i);
      final topo = [for (var s = 0; s <= 40; s++) Offset(z.width * s / 40, y(z.width * s / 40))];
      c.drawPath(Path()..addPolygon([...topo, Offset(z.width, z.height), Offset(0, z.height)], true), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .25)!, cor, borda]).createShader(Rect.fromLTRB(0, y0 - a, z.width, z.height)));
      c.drawPath(Path()..addPolygon(topo, false), Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * .007..color = borda);
      c.drawPath(Path()..addPolygon([for (final p in topo) p + Offset(0, z.width * .011)], false), Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * .005..color = const Color(0xFFFFF0B8).withValues(alpha: .75));
    }
  }

  @override
  bool shouldRepaint(MarGolpe o) => o.t != t || o.k != k || o.nivel != nivel;
}

/// Gotas e moedas de ouro que voam quando a onda quebra: [t] em segundos desde a batida.
class RespingoGolpe extends CustomPainter {
  const RespingoGolpe(this.t);
  final double t;

  @override
  void paint(Canvas c, Size z) {
    if (t <= 0 || t > 1.9) return;
    final r = Random(21), borda = Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * .005..color = const Color(0xFF7A4508);
    for (var i = 0; i < 34; i++) {
      final x0 = z.width * r.nextDouble(), vx = (r.nextDouble() - .5) * z.width * .7, vy = -z.height * (.75 + .85 * r.nextDouble()), n = r.nextDouble() * .18, u = t - n, moeda = i % 3 != 0, raio = z.width * (moeda ? .024 + .014 * r.nextDouble() : .008 + .01 * r.nextDouble()), fase = r.nextDouble() * 6;
      if (u <= 0) continue;
      final p = Offset(x0 + vx * u, z.height * .95 + vy * u + z.height * 1.05 * u * u);
      if (p.dy > z.height * 1.05) continue;
      final o = Rect.fromCenter(center: p, width: raio * 2 * (moeda ? max(.18, cos(u * 9 + fase).abs()) : 1), height: raio * 2 * (moeda ? 1 : 1.35));
      c.drawOval(o, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF3B8), Color(0xFFFFC634), Color(0xFFC97B12)]).createShader(o));
      c.drawOval(o, borda);
      if (moeda) c.drawOval(o.deflate(min(o.width, o.height) * .2), Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * .003..color = const Color(0xFFB8760F));
    }
  }

  @override
  bool shouldRepaint(RespingoGolpe o) => o.t != t;
}

/// O céu do foguete: escurece o cenário e acende as estrelas, que correm para baixo enquanto ele sobe.
class CeuGolpe extends CustomPainter {
  const CeuGolpe(this.k, this.t);
  final double k, t;

  @override
  void paint(Canvas c, Size z) {
    if (k <= 0) return;
    c.drawRect(Offset.zero & z, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFF050A22).withValues(alpha: k), const Color(0xFF132B66).withValues(alpha: k * .96), const Color(0xFF3A3F8C).withValues(alpha: k * .75)]).createShader(Offset.zero & z));
    final r = Random(5);
    for (var i = 0; i < 70; i++) {
      final x = r.nextDouble() * z.width, v = 30 + 90 * r.nextDouble(), y = (r.nextDouble() * z.height + t * v) % z.height, b = .35 + .65 * r.nextDouble();
      c.drawLine(Offset(x, y), Offset(x, y - v * .06), Paint()..strokeCap = StrokeCap.round..strokeWidth = .8 + 1.6 * b..color = Colors.white.withValues(alpha: k * b * (.7 + .3 * sin(t * 4 + i))));
    }
  }

  @override
  bool shouldRepaint(CeuGolpe o) => o.t != t || o.k != k;
}
