import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'conquistas_batalha.dart' show VitrineMedalhas;
import 'corpo_inteiro.dart';
import 'escudo.dart';
import 'pecas_ouro.dart' show barlow;
import 'resultado_paineis.dart';
import 'vs.dart';

const _nomes = {'bronze': 'SARDINHA', 'prata': 'ATUM', 'ouro': 'PEIXE-ESPADA', 'platina': 'TUBARÃO', 'diamante': 'ORCA', 'lenda': 'BALEIA'};

/// A cena da busca: você em pé na arena e, do outro lado, a cápsula que está trazendo o adversário. Medidas em pontos da tela aprovada
/// (1189 x 2576). [entrada] vai de 0 a 1 depois que o servidor confirma o adversário: a cápsula se abre, ele aparece e o VS bate no meio.
class CenaBusca extends StatelessWidget {
  const CenaBusca({super.key, required this.liga, required this.titulo, required this.tempo, required this.relogio, required this.entrada, required this.avatarVoce, required this.adv, required this.voce, required this.rodape, this.parada = false});
  final String liga, titulo, tempo;

  /// Segundos desde que a tela abriu.
  final ValueNotifier<double> relogio;
  final Animation<double> entrada;
  final Object? avatarVoce;

  /// Os dois jogadores do confronto; null enquanto o servidor não confirma (nada é inventado).
  final Map? voce, adv;

  /// Dica, planos e cancelar (ou o erro), com a escala da tela.
  final Widget Function(double u) rodape;

  /// A busca acabou sem adversário: a cápsula apaga.
  final bool parada;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bc) {
        final w = bc.maxWidth, h = bc.maxHeight, pad = MediaQuery.paddingOf(context);
        // a cena inteira cabe na tela: em aparelho baixo encolhe; em aparelho alto sobra céu em cima e chão embaixo
        final u = min(w / 1189, (h - pad.bottom * .5) / (2576 - (pad.top > 0 ? 40 : 0))), sobra = max(0.0, h - pad.bottom * .5 - 2576 * u), y0 = max(sobra / 2, pad.top - 100 * u);
        final f = max(w / 1189, u + sobra / 1700);
        double fase(double a, double b, [Curve cv = Curves.linear]) => cv.transform(((entrada.value - a) / (b - a)).clamp(0.0, 1.0));
        return ColoredBox(
          color: const Color(0xFF0B1224),
          child: Stack(clipBehavior: Clip.hardEdge, children: [
            AnimatedBuilder(
              animation: Listenable.merge([relogio, entrada]),
              builder: (context, _) {
                final t = relogio.value, achou = entrada.value > 0, bate = fase(.53, .60), treme = (sin(fase(.03, .22) * pi) * 5 + (bate > 0 ? (1 - bate) * 16 : 0)) * u;
                final abre = fase(.16, .34, Curves.easeOutCubic), some = 1 - fase(0, .10), clarao = sin(fase(.13, .34) * pi);
                // a câmera chega perto dos dois quando a cápsula se abre
                final zoom = 1 + .1 * fase(.16, .5, Curves.easeInOut);
                return Transform(
                  transform: Matrix4.translationValues(sin(t * 71) * treme, cos(t * 59) * treme, 0)..scaleByDouble(zoom, zoom, 1, 1),
                  origin: Offset(w / 2, y0 + 250 * u),
                  child: SizedBox(
                    width: w,
                    height: h,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Positioned(left: (w - 1189 * f) / 2, top: y0 + 1700 * (u - f), width: 1189 * f, height: 2576 * f, child: const Image(image: AssetImage('assets/busca/cenario.webp'), fit: BoxFit.fill)),
                      Positioned(
                        left: (w - 1189 * u) / 2,
                        top: y0,
                        width: 1189 * u,
                        height: 2576 * u,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Positioned.fill(child: CustomPaint(painter: _Fundo(t, u, parada ? .15 : 1, 1 - fase(.45, .55)))),
                          ..._voce(t, u),
                          ..._capsula(t, u, abre, clarao),
                          if (some > 0) Positioned(left: 474 * u, top: 1216 * u, width: 240 * u, height: 160 * u, child: Opacity(opacity: some, child: _vsApagado(u))),
                          if (clarao > 0)
                            Positioned(
                              left: 208 * u,
                              top: 640 * u,
                              width: 1400 * u,
                              height: 1400 * u,
                              child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Colors.white.withValues(alpha: clarao), Colors.white.withValues(alpha: .92 * clarao), const Color(0xFFFFA89A).withValues(alpha: .5 * clarao), const Color(0x00FF4040)], stops: const [0, .3, .55, 1])))),
                            ),
                          _faixa(u, 57, 'azul', 'Você'),
                          _faixaAdv(u, fase(.30, .42)),
                          for (final (x, j, k) in [(57.0, voce, 'eu'), (677.0, adv, 'rival')])
                            if ((j?['vitrine'] as List?)?.isNotEmpty ?? false)
                              Positioned(left: x * u, width: 461 * u, top: 1905 * u, child: Opacity(opacity: fase(.34, .46), child: Center(child: VitrineMedalhas(key: Key('vitrine_confronto_$k'), itens: j!['vitrine'] as List, tamanho: 16)))),
                          if (adv != null && entrada.value > .44)
                            Positioned(left: (594 - 300) * u, top: (1530 - 300 * SimboloVs.proporcao) * u, child: IgnorePointer(child: SimboloVs(largura: 600 * u, batida: fase(.44, .66)))),
                          Positioned(left: 424 * u, top: 96 * u, width: 340 * u, height: 334 * u, child: Center(child: Escudo(id: liga, cor: const Color(0xFFFFD166), nivel: 0, tamanho: 330 * u))),
                          Positioned(left: 250 * u, right: 250 * u, top: 344 * u, child: _texto('LIGA', 44, u, _ouro)),
                          Positioned(left: 250 * u, right: 250 * u, top: 392 * u, child: _texto(_nomes[liga] ?? 'SARDINHA', 54, u, _ouro)),
                          Positioned(left: 60 * u, right: 60 * u, top: 505 * u, child: Transform.scale(scale: achou ? 1 + .12 * sin(fase(0, .12) * pi) : 1, child: _texto(titulo, 113, u, _prata, altura: .99))),
                          if (tempo.isNotEmpty) Positioned(left: 300 * u, right: 300 * u, top: 738 * u, child: Opacity(opacity: some, child: _texto(tempo, 99, u, _ouro))),
                        ]),
                      ),
                    ]),
                  ),
                );
              },
            ),
            Positioned(left: (w - 1189 * u) / 2, top: y0, width: 1189 * u, height: 2576 * u, child: rodape(u)),
          ]),
        );
      });

  static const _ouro = [Color(0xFFFFE9A8), Color(0xFFE9BC5C), Color(0xFFB9822F)], _prata = [Color(0xFFFFFFFF), Color(0xFFEDF0F5), Color(0xFFA9B2C2)];

  /// Letras em relevo: degradê por dentro e contorno escuro por fora.
  Widget _texto(String t, double tam, double u, List<Color> cores, {double altura = 1.1}) {
    final e = barlow(tam * u, forte: true).copyWith(height: altura);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Stack(children: [
        ExcludeSemantics(
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(text: t, style: e.copyWith(color: null, foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = tam * .10 * u
              ..color = const Color(0xFF2A1B10), shadows: [Shadow(color: const Color(0xCC000000), offset: Offset(0, tam * .05 * u), blurRadius: tam * .08 * u)])),
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) {
            // o degradê recomeça a cada linha
            final n = '\n'.allMatches(t).length + 1;
            return LinearGradient(begin: Alignment.topCenter, end: Alignment(0, -1 + 2 / n), tileMode: TileMode.repeated, colors: cores, stops: const [.2, .5, .85]).createShader(r);
          },
          child: Text(t, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: e.copyWith(color: Colors.white)),
        ),
      ]),
    );
  }

  Widget _vsApagado(double u) => FittedBox(
        child: ExcludeSemantics(
          child: RichText(
            text: TextSpan(text: 'VS', style: barlow(150 * u, forte: true).copyWith(color: null, foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 6 * u
              ..color = const Color(0xFFD9B25A))),
          ),
        ),
      );

  Widget _faixa(double u, double x, String cor, String nome, {Key? key}) => Positioned(
        left: x * u,
        top: 1770 * u,
        width: 461 * u,
        height: 126 * u,
        child: DecoratedBox(
          decoration: BoxDecoration(image: DecorationImage(image: AssetImage('assets/resultado/faixa_$cor.webp'), fit: BoxFit.fill)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(54 * u, 3 * u, 54 * u, 34 * u),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, key: key, maxLines: 1, textScaler: TextScaler.noScaling, style: barlow(62 * u, forte: true).copyWith(shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, 3 * u), blurRadius: 4 * u)]))),
          ),
        ),
      );

  /// A faixa vermelha vira uma vez: "???" de um lado, o nome de verdade do outro.
  Widget _faixaAdv(double u, double vira) {
    final nome = adv != null && vira > .5 ? '${adv!['nome'] ?? 'Adversário'}' : '???';
    return Positioned.fill(
      child: Transform(
        transform: Matrix4.identity()..scaleByDouble(1, adv == null ? 1 : max(.02, cos(vira * pi).abs()), 1, 1),
        origin: Offset(0, 1833 * u),
        child: Stack(children: [_faixa(u, 677, 'verm', nome)]),
      ),
    );
  }

  List<Widget> _voce(double t, double u) {
    const m = Movimento.pronto;
    final e = .795 * u, z = CorpoInteiro.tamanho(m, e), pes = CorpoInteiro.pes(m, e);
    return [
      Positioned(left: 33 * u, top: 1632 * u, width: 523 * u, height: 184 * u, child: const Image(image: AssetImage('assets/busca/plataforma.webp'), fit: BoxFit.fill)),
      Positioned.fill(child: CustomPaint(painter: _Subida(t, u, 294, 1692, 232, 640, const Color(0xFF5CC8FF)))),
      Positioned(left: 294 * u - pes.dx, top: 1716 * u - pes.dy, width: z.width, height: z.height, child: CorpoInteiro(key: const Key('busca_voce'), movimento: m, avatar: voce?['avatar_img'] ?? avatarVoce, tempo: relogio, escala: e)),
    ];
  }

  // os cabelos por que a sombra passa enquanto procura
  static const _sombras = ['long05', 'short16', 'long19', 'short04', 'long12', 'short09'];

  List<Widget> _capsula(double t, double u, double abre, double clarao) {
    const m = Movimento.pronto;
    final revelado = adv != null ? ((entrada.value - .2) / .12).clamp(0.0, 1.0) : 0.0, cresce = adv != null ? Curves.easeOutBack.transform(((entrada.value - .24) / .16).clamp(0.0, 1.0)) : 0.0;
    final e = (.625 + .15 * cresce) * u, z = CorpoInteiro.tamanho(m, e), pes = CorpoInteiro.pes(m, e), vez = (t / .8).floor(), troca = (t / .8) % 1;
    final avatar = adv != null && entrada.value > .1 ? adv!['avatar_img'] : 'pg:{"cabelo":"${_sombras[vez % _sombras.length]}"}';
    // a sombra "embaralha" no instante em que muda de forma
    final falha = adv == null && !parada && troca < .14 ? sin(troca / .14 * pi) : 0.0;
    final corpo = CorpoInteiro(key: const Key('busca_adv'), movimento: m, avatar: avatar, tempo: relogio, escala: e);
    final vidro = parada ? .35 : 1 - abre;
    return [
      Positioned(left: 672 * u, top: 1607 * u, width: 471 * u, height: 204 * u, child: const Image(image: AssetImage('assets/busca/base.webp'), fit: BoxFit.fill)),
      if (vidro > 0) Positioned.fill(child: CustomPaint(painter: _Vidro(t, u, vidro, parada, frente: false))),
      if (abre > 0) Positioned.fill(child: CustomPaint(painter: _Subida(t, u, 908, 1650, 205, 620, const Color(0xFFFF6A6A)))),
      Positioned(
        left: 908 * u - pes.dx + falha * 14 * u * (vez.isEven ? 1 : -1),
        top: 1662 * u - pes.dy,
        width: z.width,
        height: z.height,
        child: Opacity(
          opacity: 1 - falha * .6,
          child: Stack(clipBehavior: Clip.none, children: [
            if (revelado < 1) ...[
              Positioned.fill(child: Opacity(opacity: (1 - revelado) * (parada ? .3 : 1), child: ImageFiltered(imageFilter: ui.ImageFilter.compose(outer: ui.ImageFilter.blur(sigmaX: 6 * u, sigmaY: 6 * u, tileMode: TileMode.decal), inner: ui.ImageFilter.dilate(radiusX: 9 * u, radiusY: 9 * u)), child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFFFF4A50), BlendMode.srcIn), child: _copia(corpo))))),
              Positioned.fill(child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFF0B0508), BlendMode.srcIn), child: _copia(corpo))),
            ],
            if (revelado > 0) Positioned.fill(child: Opacity(opacity: revelado, child: corpo)),
          ]),
        ),
      ),
      if (vidro > 0) Positioned.fill(child: CustomPaint(painter: _Vidro(t, u, vidro, parada, frente: true))),
      if (vidro > 0)
        Positioned(
          left: 780 * u,
          width: 250 * u,
          top: (1190 + 8 * sin(t * 2.2)) * u,
          child: Opacity(opacity: (1 - entrada.value / .1).clamp(0.0, 1.0) * (parada ? .5 : 1), child: _texto('?', 205, u, _ouro)),
        ),
      if (abre > 0 && abre < 1) Positioned.fill(child: CustomPaint(painter: _Cacos(abre, u))),
      Positioned(
        left: (702 + 330 * abre) * u,
        top: (843 - 300 * abre + (parada ? 0 : sin(t * 1.8) * 1.5)) * u,
        width: 411 * u,
        height: 185 * u,
        child: Transform.rotate(angle: 1.1 * abre, child: Opacity(opacity: 1 - Curves.easeInQuint.transform(abre), child: const Image(image: AssetImage('assets/busca/topo.webp'), fit: BoxFit.fill))),
      ),
    ];
  }

  /// O mesmo corpo desenhado mais de uma vez (sombra e brilho): sem a chave, para não repetir.
  static Widget _copia(CorpoInteiro c) => CorpoInteiro(movimento: c.movimento, avatar: c.avatar, tempo: c.tempo, escala: c.escala);
}

/// O raio que separa os dois lados: muda de forma várias vezes por segundo.
class _Fundo extends CustomPainter {
  const _Fundo(this.t, this.u, this.forca, this.alfa);
  final double t, u, forca, alfa;

  /// Cada trecho se parte ao meio com um desvio menor que o anterior: a linha fica irregular como um raio de verdade.
  static Path raio(Random g, Offset a, Offset b, double abre, int vezes) {
    var p = [a, b];
    for (var v = 0, d = abre; v < vezes; v++, d *= .56) {
      p = [
        for (var i = 0; i < p.length - 1; i++) ...[p[i], Offset.lerp(p[i], p[i + 1], .5)! + Offset((g.nextDouble() - .5) * 2 * d, (g.nextDouble() - .5) * d * .7)],
        p.last,
      ];
    }
    return Path()..addPolygon(p, false);
  }

  @override
  void paint(Canvas c, Size z) {
    if (alfa <= 0) return;
    final s = (t * 9).floor(), g = Random(s * 7 + 3), a = alfa * forca * (.75 + .25 * sin(t * 13).abs());
    void risca(Path p, Color cor, double larg) {
      c.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = larg * 3.2 * u
        ..blendMode = BlendMode.plus
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u)
        ..color = cor.withValues(alpha: .55 * a));
      c.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = larg * u
        ..color = Color.lerp(cor, Colors.white, .45)!.withValues(alpha: a));
    }

    Offset o(double x, double y) => Offset(x * u, y * u);
    risca(raio(g, o(594, 890), o(594, 1660), 78 * u, 6), const Color(0xFF9A5BFF), 6);
    risca(raio(g, o(600, 960), o(588, 1580), 58 * u, 6), const Color(0xFFFFC85A), 9);
    for (var i = 0; i < 5; i++) {
      final y = 1050 + g.nextDouble() * 430, l = i.isEven ? 1 : -1;
      risca(raio(g, o(594, y), o(594 + l * (50 + g.nextDouble() * 60), y + (g.nextDouble() - .4) * 190), 26 * u, 4), i < 2 ? const Color(0xFFFFC85A) : const Color(0xFF9A5BFF), 3.4);
    }
  }

  @override
  bool shouldRepaint(_Fundo o) => true;
}

/// Luz e faíscas subindo de uma plataforma.
class _Subida extends CustomPainter {
  const _Subida(this.t, this.u, this.x, this.y, this.raio, this.alt, this.cor);
  final double t, u, x, y, raio, alt;
  final Color cor;

  @override
  void paint(Canvas c, Size z) {
    final base = Rect.fromCenter(center: Offset(x * u, y * u), width: 2 * raio * u, height: raio * .42 * u), abre = raio * .3 * u;
    final p = Path()
      ..moveTo(base.left, base.center.dy)
      ..lineTo(base.left - abre, base.center.dy - alt * u)
      ..lineTo(base.right + abre, base.center.dy - alt * u)
      ..lineTo(base.right, base.center.dy)
      ..arcTo(base, 0, pi, false)
      ..close();
    c.drawPath(p, Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 * u)
      ..shader = ui.Gradient.linear(Offset(0, base.bottom), Offset(0, base.center.dy - alt * u), [cor.withValues(alpha: .30 + .05 * sin(t * 3)), cor.withValues(alpha: 0)]));
    final g = Random((x * 3).round());
    for (var i = 0; i < 16; i++) {
      final v = (t * (.16 + .16 * g.nextDouble()) + g.nextDouble()) % 1.0, dx = (g.nextDouble() - .5) * 2 * raio * u * 1.05, tam = (5 + 8 * g.nextDouble()) * u;
      final q = Offset(base.center.dx + dx, base.center.dy - v * alt * .85 * u);
      c.drawLine(q, q - Offset(0, tam * 2), Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = tam * .5
        ..color = Color.lerp(cor, Colors.white, .5)!.withValues(alpha: sin(v * pi) * .9));
    }
  }

  @override
  bool shouldRepaint(_Subida o) => true;
}

/// O tubo da cápsula: atrás do personagem, o brilho e os anéis; na frente, o vidro, os raios e a linha do leitor.
class _Vidro extends CustomPainter {
  const _Vidro(this.t, this.u, this.a, this.apagada, {required this.frente});
  final double t, u, a;
  final bool frente, apagada;

  static const _verm = Color(0xFFFF3B47);

  @override
  void paint(Canvas c, Size z) {
    Rect r(double x0, double y0, double x1, double y1) => Rect.fromLTRB(x0 * u, y0 * u, x1 * u, y1 * u);
    final tubo = r(724, 960, 1092, 1650), fundo = r(724, 1612, 1092, 1690), aneis = [r(748, 962, 1068, 1014), fundo.deflate(20 * u)];
    final forma = Path()
      ..moveTo(tubo.left, tubo.top)
      ..lineTo(tubo.left, tubo.bottom)
      ..arcTo(fundo, pi, -pi, false)
      ..lineTo(tubo.right, tubo.top)
      ..close();
    final pulso = .85 + .15 * sin(t * 4);
    if (!frente) {
      c.drawPath(forma, Paint()..shader = ui.Gradient.linear(tubo.topCenter, tubo.bottomCenter, [_verm.withValues(alpha: .30 * a * pulso), _verm.withValues(alpha: .20 * a), _verm.withValues(alpha: .50 * a * pulso)], [0, .45, 1]));
      for (final e in aneis) {
        c.drawOval(e, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 20 * u
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u)
          ..color = _verm.withValues(alpha: .8 * a * pulso));
        c.drawOval(e, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * u
          ..color = const Color(0xFFFFB4B4).withValues(alpha: a));
      }
      return;
    }
    // vidro: mais forte nas beiradas, com dois reflexos
    c.drawPath(forma, Paint()
      ..shader = ui.Gradient.linear(tubo.centerLeft, tubo.centerRight, [_verm.withValues(alpha: .55 * a), _verm.withValues(alpha: .06 * a), _verm.withValues(alpha: .04 * a), _verm.withValues(alpha: .5 * a)], [0, .2, .8, 1]));
    c.save();
    c.clipPath(forma);
    c.drawRect(r(748, 960, 800, 1690), Paint()..color = Colors.white.withValues(alpha: .13 * a));
    c.drawRect(r(810, 960, 820, 1690), Paint()..color = Colors.white.withValues(alpha: .10 * a));
    if (!apagada) {
      final g = Random((t * 8).floor() * 13 + 1);
      final luz = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9 * u
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u)
        ..color = _verm.withValues(alpha: .8 * a), fio = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * u
        ..color = const Color(0xFFFFC2BE).withValues(alpha: .9 * a);
      for (var i = 0; i < 4; i++) {
        final esq = i.isEven, x = (esq ? 750.0 : 1066.0) + (g.nextDouble() - .5) * 36, y = i < 2 ? 985.0 : 1640.0, d = i < 2 ? 1 : -1;
        final p = _Fundo.raio(g, Offset(x * u, y * u), Offset((x + (g.nextDouble() - .5) * 60) * u, (y + d * (90 + g.nextDouble() * 150)) * u), 34 * u, 4);
        c.drawPath(p, luz);
        c.drawPath(p, fio);
      }
      // o leitor sobe e desce
      final y = (1300 + 290 * sin(t * 1.5)) * u, l = Rect.fromLTRB(tubo.left, y - 26 * u, tubo.right, y + 26 * u);
      c.drawRect(l, Paint()..shader = ui.Gradient.linear(l.topCenter, l.bottomCenter, [_verm.withValues(alpha: 0), _verm.withValues(alpha: .55 * a), _verm.withValues(alpha: 0)], [0, .5, 1]));
      c.drawRect(Rect.fromLTRB(tubo.left, y - 2.5 * u, tubo.right, y + 2.5 * u), Paint()..color = const Color(0xFFFFD0CC).withValues(alpha: a));
    }
    c.restore();
    for (final x in [tubo.left, tubo.right]) {
      c.drawLine(Offset(x, tubo.top), Offset(x, tubo.bottom), Paint()
        ..strokeWidth = 14 * u
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u)
        ..color = _verm.withValues(alpha: .6 * a));
      c.drawLine(Offset(x, tubo.top), Offset(x, tubo.bottom), Paint()
        ..strokeWidth = 5 * u
        ..color = const Color(0xFFFF9C9C).withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_Vidro o) => true;
}

/// O vidro em pedaços quando a cápsula se abre.
class _Cacos extends CustomPainter {
  const _Cacos(this.p, this.u);
  final double p, u;

  @override
  void paint(Canvas c, Size z) {
    final g = Random(11);
    for (var i = 0; i < 34; i++) {
      final lado = i.isEven ? -1.0 : 1.0, x = 908 + lado * (120 + 64 * g.nextDouble()), y = 980 + 660 * g.nextDouble(), v = 180 + 360 * g.nextDouble(), t = 16 + 34 * g.nextDouble(), gira = (g.nextDouble() - .5) * 9;
      c.save();
      c.translate((x + lado * v * p) * u, (y + (g.nextDouble() - .6) * 260 * p + 260 * p * p) * u);
      c.rotate(gira * p + g.nextDouble() * 6);
      c.drawPath(
          Path()
            ..moveTo(0, -t * u)
            ..lineTo(t * .7 * u, t * .5 * u)
            ..lineTo(-t * .5 * u, t * .7 * u)
            ..close(),
          Paint()..color = Color.lerp(const Color(0xFFFF6E72), Colors.white, g.nextDouble() * .7)!.withValues(alpha: .85 * (1 - p)));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Cacos o) => o.p != p;
}

/// Os risquinhos de luz em volta da lâmpada (centro 37 pontos à direita).
class _RaiosLampada extends CustomPainter {
  const _RaiosLampada(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    for (var i = 0; i < 7; i++) {
      final d = Offset.fromDirection(-pi + pi * i / 6), o = Offset(37 * u, -6 * u);
      c.drawLine(o + d * 37 * u, o + d * 48 * u, Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5 * u
        ..color = const Color(0xFFFFD36B));
    }
  }

  @override
  bool shouldRepaint(_RaiosLampada o) => o.u != u;
}

/// A dica do dia, na faixa com a lâmpada.
class FaixaDica extends StatelessWidget {
  const FaixaDica({super.key, required this.u, required this.texto, this.erro = false});
  final double u;
  final String texto;
  final bool erro;

  @override
  Widget build(BuildContext context) => PainelResultado(
        u: u,
        alt: 164,
        child: Padding(
          padding: EdgeInsets.fromLTRB(44 * u, 14 * u, 40 * u, 14 * u),
          child: Row(children: [
            if (!erro) CustomPaint(painter: _RaiosLampada(u)),
            Icon(erro ? Icons.wifi_off_rounded : Icons.lightbulb_rounded, size: 74 * u, color: erro ? const Color(0xFFFF8F8F) : const Color(0xFFFFD36B), shadows: [Shadow(color: erro ? const Color(0x99FF5050) : const Color(0xCCFFB52E), blurRadius: 26 * u)]),
            SizedBox(width: 34 * u),
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: SizedBox(width: c.maxWidth, child: Text(texto, key: erro ? const Key('busca_erro') : const Key('portal_dica'), textScaler: TextScaler.noScaling, style: barlow(44 * u, cor: const Color(0xFFE9EEF6))))),
              ),
            ),
          ]),
        ),
      );
}
