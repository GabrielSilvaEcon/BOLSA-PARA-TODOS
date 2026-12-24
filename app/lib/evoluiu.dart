import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cena_arte.dart';
import 'efeitos_home.dart' show Efeitos;
import 'mesa_pecas.dart' show CartaMesa;
import 'monitor_setup.dart';
import 'pecas_ouro.dart' show barlow;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'som.dart';

/// O setup subiu de nível: na oficina, o monitor se carrega de luz, a moldura antiga se quebra e a nova aparece. Medidas em pontos da
/// tela aprovada (1189 x 2576). Tocar adianta a cena.
class EvoluiuTela extends StatefulWidget {
  const EvoluiuTela({super.key, required this.carta});
  final Map<String, dynamic> carta;

  @override
  State<EvoluiuTela> createState() => _EvoluiuTelaState();
}

class _EvoluiuTelaState extends State<EvoluiuTela> with TickerProviderStateMixin {
  static const _quebra = .38;
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..addListener(_marcos);
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  int _marco = 0;
  bool _comecou = false, _pulou = false;
  static const _trilha = [(.04, 'golpe_carga'), (_quebra, 'golpe_solta'), (.40, 'sino'), (.60, 'seq_3'), (.68, 'seq_4'), (.76, 'seq_5')];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    for (final a in ['assets/evoluir/cenario.webp', 'assets/evoluir/titulo.webp', MonitorSetup.moldura(_nv), MonitorSetup.moldura(_nv - 1)]) {
      precacheImage(AssetImage(a), context);
    }
    if (Efeitos.ligados(context)) {
      _a.forward();
      _vivo.repeat();
    } else {
      _a.value = 1;
      Som.tocar('sino');
    }
  }

  void _marcos() {
    while (!_pulou && _marco < _trilha.length && _a.value >= _trilha[_marco].$1) {
      if (_a.isAnimating) {
        Som.tocar(_trilha[_marco].$2);
        _trilha[_marco].$1 == _quebra ? HapticFeedback.heavyImpact() : HapticFeedback.selectionClick();
      }
      _marco++;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    _vivo.dispose();
    super.dispose();
  }

  int get _nv => widget.carta.nivelMesa;
  double _f(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_a.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0B1424),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_a.value >= 1) return;
            _pulou = true;
            _a.value = 1;
          },
          child: AnimatedBuilder(animation: Listenable.merge([_a, _vivo]), builder: (_, __) => _cena()),
        ),
      );

  Widget _cena() {
    final v = _a.value, s = _vivo.value * 24, depois = v >= _quebra, carga = _f(.08, _quebra, Curves.easeIn), nv = _nv, antes = max(1, nv - 1);
    final treme = depois ? 22 * (1 - _f(_quebra, _quebra + .10)) : 7 * carga, clarao = depois ? 1 - _f(_quebra, _quebra + .13) : 0.0;
    final maximo = nv >= widget.carta.nivelMaxMesa, luz = depois ? 1.0 : .55 * carga, boia = sin(s * 1.3) * 7 * _f(.5, .7);
    final titulo = _f(.44, .54, Curves.easeOutBack), nivel = _f(.60, .69, Curves.easeOutBack), painel = _f(.68, .78, Curves.easeOutBack), bonus = _f(.74, .86);
    return CenaArte(
      foco: 1330,
      zoom: 1 + .04 * carga * (depois ? 1 - _f(_quebra, .7) : 1),
      tremor: Offset(sin(v * 610), cos(v * 730)) * treme,
      fundo: const Image(image: AssetImage('assets/evoluir/cenario.webp'), fit: BoxFit.fill),
      sobre: [if (clarao > 0) IgnorePointer(child: ColoredBox(color: const Color(0xFFFFF6DC).withValues(alpha: .9 * clarao)))],
      filhos: (u) {
        Widget texto(String t, double tam, Color cor, {Key? key}) => Text(t, key: key, textScaler: TextScaler.noScaling, style: barlow(tam * u, forte: true, cor: cor));
        const larg = 748.0, ml = 220.0, mt = 665.0;
        final monitor = widget.carta;
        return [
          Positioned.fill(child: CustomPaint(painter: _Luz(s, u, luz, depois ? _f(_quebra, .6) : 0, depois ? v : 0))),
          // o monitor desce até a plataforma, incha com a carga e estoura na moldura nova
          Positioned(
            left: ml * u,
            top: (mt - 260 * (1 - _f(0, .10)) + boia) * u,
            child: Opacity(
              opacity: _f(0, .06),
              child: Transform.scale(
                scale: depois ? 1 + .20 * (1 - _f(_quebra, _quebra + .16, Curves.elasticOut)) : 1 + .05 * carga,
                child: Stack(clipBehavior: Clip.none, children: [
                  MonitorSetup(s: monitor, larg: larg * u, nivel: depois ? nv : antes, acesa: depois || carga > .3, escrito: true, medidores: false),
                  if (!depois && carga > 0) Positioned.fill(child: IgnorePointer(child: _brasa(antes, carga))),
                ]),
              ),
            ),
          ),
          if (depois) ..._pedacos(antes, u, ml, mt, larg, s),
          Positioned(
            left: 190 * u,
            top: 262 * u,
            width: 806 * u,
            child: Opacity(opacity: titulo.clamp(0.0, 1.0), child: Transform.scale(scale: 2.1 - 1.1 * titulo, child: const Image(image: AssetImage('assets/evoluir/titulo.webp'), semanticLabel: 'Setup evoluído!'))),
          ),
          Positioned(left: 150 * u, right: 150 * u, top: 1476 * u, height: 108 * u, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: LetraRelevo(monitor.nomeMesa, tam: 92, u: u, cores: letraPrata)))),
          Positioned(
            left: 0,
            right: 0,
            top: 1602 * u,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < monitor.nivelMaxMesa; i++) Padding(padding: EdgeInsets.symmetric(horizontal: 10.5 * u), child: CustomPaint(size: Size.square(60 * u), painter: _LuzNivel(i < antes, i == nv - 1 && depois ? _f(.54, .62) : 0, s))),
            ]),
          ),
          Positioned(
            left: 60 * u,
            right: 60 * u,
            top: 1700 * u,
            height: 136 * u,
            child: Opacity(
              opacity: nivel.clamp(0.0, 1.0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  texto('NÍVEL $antes', 84, const Color(0xFF8E99A9)),
                  SizedBox(width: 34 * u),
                  SetaCheia(larg: 92 * u, cores: const [Color(0xFFFFE08A), Color(0xFFE0A33A)]),
                  SizedBox(width: 34 * u),
                  Transform.scale(scale: 1.7 - .7 * nivel, child: LetraRelevo('NÍVEL $nv', key: const Key('evoluiu_nivel'), tam: 110, u: u, brilho: const Color(0x99FFB52E))),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 94 * u,
            top: (1855 + 60 * (1 - painel)) * u,
            width: 1001 * u,
            height: 292 * u,
            child: Opacity(
              opacity: painel.clamp(0.0, 1.0),
              child: CustomPaint(
                painter: _Painel(u),
                child: Stack(children: [
                  Positioned(left: 250 * u, right: 250 * u, top: 0, height: 84 * u, child: Center(child: FittedBox(child: texto('BÔNUS NO LUCRO', 53, const Color(0xFFF3CB7C))))),
                  Positioned(
                    left: 40 * u,
                    right: 40 * u,
                    top: 92 * u,
                    height: 124 * u,
                    child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
                      texto('+$antes%', 78, const Color(0xFF8E99A9)),
                      SizedBox(width: 34 * u),
                      SetaCheia(larg: 96 * u, cores: const [Color(0xFF7DF08C), Color(0xFF35B54A)]),
                      SizedBox(width: 34 * u),
                      Opacity(
                        opacity: bonus,
                        child: Transform.scale(
                          scale: 1.5 - .5 * bonus,
                          child: LetraRelevo('+$nv%', key: const Key('evoluiu_bonus'), tam: 112, u: u, cores: const [Color(0xFFA8F7A8), Color(0xFF58DC62), Color(0xFF2FA83E)], contorno: const Color(0xFF0C3515), brilho: const Color(0xAA3BE05A)),
                        ),
                      ),
                    ])),
                  ),
                  Positioned(left: 40 * u, right: 40 * u, top: 210 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text('nas operações que ele avisar', textScaler: TextScaler.noScaling, style: barlow(42 * u, cor: const Color(0xFFA9B6C8))))),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 2186 * u,
            height: 116 * u,
            child: Opacity(
              opacity: _f(.80, .90),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: maximo
                    ? LetraRelevo('NÍVEL MÁXIMO!', key: const Key('evoluiu_maximo'), tam: 78, u: u, brilho: const Color(0x99FFB52E))
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x99060C18), BlendMode.srcATop), child: MonitorSetup(s: {'id': monitor['id']}, larg: 158 * u, nivel: nv + 1)),
                        CustomPaint(
                          painter: _Fita(u),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(28 * u, 10 * u, 48 * u, 12 * u),
                            child: Text.rich(TextSpan(children: [const TextSpan(text: 'PRÓXIMO: ', style: TextStyle(color: Color(0xFF9FB0C8))), TextSpan(text: 'NÍVEL ${nv + 1}')]), textScaler: TextScaler.noScaling, style: barlow(48 * u, forte: true)),
                          ),
                        ),
                      ]),
              ),
            ),
          ),
          Positioned(
            left: 326 * u,
            width: 537 * u,
            top: 2344 * u,
            child: IgnorePointer(
              ignoring: v < 1,
              child: Opacity(
                opacity: _f(.88, 1),
                child: BotaoResultado(key: const Key('evoluiu_ok'), u: u, alt: 140, cor: CorResultado.verde, aoTocar: () => Navigator.of(context).pop(), child: texto('CONTINUAR', 64, Colors.white)),
              ),
            ),
          ),
        ];
      },
    );
  }

  /// A moldura antiga em brasa, antes de quebrar.
  Widget _brasa(int nivel, double carga) => Opacity(opacity: .8 * carga, child: Image.asset(MonitorSetup.moldura(nivel), fit: BoxFit.fill, color: const Color(0xFFFFE9A6), colorBlendMode: BlendMode.srcATop));

  /// A moldura antiga em pedaços: os quatro cantos ficam boiando dos lados e os meios voam para fora da tela.
  List<Widget> _pedacos(int nivel, double u, double ml, double mt, double larg, double s) {
    final k = larg / 344 * u, sai = _f(_quebra, _quebra + .20), voa = _f(_quebra, _quebra + .26, Curves.easeOutQuad);
    const canto = [Offset(0, 24), Offset(92, 24), Offset(84, 40), Offset(88, 54), Offset(34, 58), Offset(32, 98), Offset(24, 108), Offset(20, 102), Offset(0, 112)];
    const cima = [Offset(92, 24), Offset(252, 24), Offset(260, 40), Offset(250, 56), Offset(180, 52), Offset(96, 58), Offset(84, 40)];
    const lado = [Offset(0, 112), Offset(20, 102), Offset(30, 110), Offset(30, 186), Offset(20, 194), Offset(0, 184)];
    Offset espelha(Offset p, bool x, bool y) => Offset(x ? 344 - p.dx : p.dx, y ? 297 - p.dy : p.dy);
    Widget peca(List<Offset> pontos, Offset vai, double gira, double some) {
      final meio = pontos.reduce((a, b) => a + b) / pontos.length.toDouble();
      return Positioned(
        left: ml * u,
        top: mt * u,
        width: 344 * k,
        height: 286 * k,
        child: IgnorePointer(
          child: Opacity(
            opacity: some,
            child: Transform.translate(
              offset: vai * u,
              child: Transform.rotate(
                angle: gira,
                alignment: Alignment(meio.dx / 172 - 1, meio.dy / 143 - 1),
                child: ClipPath(clipper: _Recorte([for (final p in pontos) p * k]), child: Image.asset(MonitorSetup.moldura(nivel), fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              ),
            ),
          ),
        ),
      );
    }

    return [
      for (final (i, (x, y)) in const [(false, false), (true, false), (false, true), (true, true)].indexed)
        peca([for (final p in canto) espelha(p, x, y)], Offset((x ? 1 : -1) * (y ? 118.0 : 176.0), (y ? 72 : 92) + sin(s * 1.5 + i * 1.7) * 9) * sai, (x ? 1 : -1) * (y ? -.22 : .16) * sai + sin(s + i) * .03 * sai, 1),
      if (voa < 1) ...[
        for (final y in [false, true]) peca([for (final p in cima) espelha(p, false, y)], Offset(y ? 90 : -70, y ? 620 : -760) * voa, (y ? -1 : 1) * 1.6 * voa, 1 - voa),
        for (final x in [false, true]) peca([for (final p in lado) espelha(p, x, false)], Offset(x ? 640 : -640, -60) * voa, (x ? 1 : -1) * 2.2 * voa, 1 - voa),
      ],
    ];
  }
}

class _Recorte extends CustomClipper<Path> {
  const _Recorte(this.pontos);
  final List<Offset> pontos;
  @override
  Path getClip(Size z) => Path()..addPolygon(pontos, true);
  @override
  bool shouldReclip(_Recorte o) => true;
}

/// A luz da oficina: a coluna que sai da plataforma, os raios atrás do monitor, os fogos do título, as faíscas e as lascas.
class _Luz extends CustomPainter {
  const _Luz(this.s, this.u, this.forca, this.abre, this.v);
  final double s, u, forca, abre, v;

  @override
  void paint(Canvas c, Size z) {
    if (forca <= 0) return;
    Offset o(double x, double y) => Offset(x * u, y * u);
    const ouro = Color(0xFFFFCB5E);
    final meio = o(594, 985), halo = Rect.fromCircle(center: meio, radius: 760 * u);
    c.drawCircle(meio, 760 * u, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [ouro.withValues(alpha: .42 * forca), ouro.withValues(alpha: .13 * forca), ouro.withValues(alpha: 0)], stops: const [.3, .62, 1]).createShader(halo));
    for (var i = 0; i < 20; i++) {
      final a = i * pi / 10 + s * .07, d = (i.isEven ? 860 : 700) * u * (.5 + .5 * forca), e = i.isEven ? .055 : .035;
      c.drawPath(
          Path()..addPolygon([meio, meio + Offset(cos(a - e), sin(a - e)) * d, meio + Offset(cos(a + e), sin(a + e)) * d], true),
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u)
            ..shader = RadialGradient(colors: [ouro.withValues(alpha: .27 * forca), ouro.withValues(alpha: 0)], stops: const [.45, 1]).createShader(Rect.fromCircle(center: meio, radius: d)));
    }
    // da plataforma para o monitor
    final base = Rect.fromCenter(center: o(594, 1376), width: 560 * u, height: 104 * u);
    c.drawPath(
        Path()..addPolygon([o(330, 1376), o(250, 1240), o(940, 1240), o(858, 1376)], true),
        Paint()
          ..blendMode = BlendMode.plus
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * u)
          ..color = ouro.withValues(alpha: .10 * forca));
    c.drawOval(base, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [const Color(0xFFFFD98A).withValues(alpha: .34 * forca), ouro.withValues(alpha: 0)]).createShader(base));
    final g = Random(5);
    if (abre <= 0) {
      // a carga: riscos de luz correndo para dentro do monitor
      for (var i = 0; i < 30; i++) {
        final a = g.nextDouble() * 2 * pi, f = (s * (.8 + g.nextDouble()) + g.nextDouble()) % 1.0, d = (720 - 420 * f) * u, dir = Offset(cos(a), sin(a) * .8);
        c.drawLine(meio + dir * d, meio + dir * (d + 70 * u * f), Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5 * u
          ..color = const Color(0xFFFFE7A8).withValues(alpha: forca * sin(f * pi)));
      }
      return;
    }
    for (final (i, (x, y, r)) in const [(262.0, 212.0, 128.0), (922.0, 268.0, 158.0), (156.0, 470.0, 96.0)].indexed) {
      pintaFogo(c, o(x, y), r * u, const Color(0xFFE9BE6C), ((s + i * .9) / 3.1) % 1.0, i * 7 + 3);
    }
    // lascas de metal da moldura antiga: saltam e ficam boiando
    for (var i = 0; i < 16; i++) {
      final l = i.isEven ? -1 : 1, x = 594 + l * (400 + 150 * g.nextDouble()) , y = 850 + 420 * g.nextDouble(), t = 14 + 20 * g.nextDouble(), q = Offset.lerp(o(594 + l * 330, 985), o(x, y + sin(s * 1.4 + i) * 10), abre)!;
      c.save();
      c.translate(q.dx, q.dy);
      c.rotate(g.nextDouble() * 6 + abre * 5 * l + s * .15 * l);
      final p = Path()..addPolygon([Offset(-t * u, -t * .5 * u), Offset(t * .5 * u, -t * .8 * u), Offset(t * u, t * .4 * u), Offset(-t * .3 * u, t * .7 * u)], true);
      c.drawPath(p, Paint()..color = Color.lerp(const Color(0xFF56657C), const Color(0xFF9FB0C6), g.nextDouble())!);
      c.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * u
        ..color = const Color(0xFF1B2433));
      c.restore();
    }
    for (var i = 0; i < 46; i++) {
      final a = g.nextDouble() * 2 * pi, vel = .16 + .22 * g.nextDouble(), f = (s * vel + g.nextDouble()) % 1.0, d = (330 + 420 * f) * u, q = meio + Offset(cos(a) * d, sin(a) * d * .85 - 60 * f * u);
      final cor = Color.lerp(ouro, Colors.white, g.nextDouble() * .6)!.withValues(alpha: abre * sin(f * pi));
      i % 6 == 0 ? pintaEstrela(c, q, (16 + 12 * g.nextDouble()) * u, cor) : c.drawCircle(q, (2.5 + 3.5 * g.nextDouble()) * u, Paint()..color = cor);
    }
    for (final (i, (x, y, r)) in const [(728.0, 208.0, 30.0), (1052.0, 458.0, 36.0), (182.0, 262.0, 18.0), (834.0, 405.0, 22.0), (1028.0, 372.0, 18.0)].indexed) {
      pintaEstrela(c, o(x, y), r * u * (.7 + .3 * sin(s * 3 + i * 1.9)), const Color(0xFFFFEFC2).withValues(alpha: abre));
    }
  }

  @override
  bool shouldRepaint(_Luz o) => o.s != s || o.v != v || o.forca != forca || o.u != u;
}

/// Uma das luzes do nível; [nova] 0..1 acende com um clarão em cruz.
class _LuzNivel extends CustomPainter {
  const _LuzNivel(this.acesa, this.nova, this.s);
  final bool acesa;
  final double nova, s;

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), r = z.width / 2, liga = acesa || nova > 0;
    if (nova > 0) pintaEstrela(c, o, r * 2.7 * (1 + .6 * sin(nova * pi)) * (.92 + .08 * sin(s * 4)) * min(1.0, nova * 3), const Color(0xFFFFE9A6));
    if (liga) {
      c.drawCircle(o, r * 1.25, Paint()
        ..color = const Color(0x88F1B94A)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .4));
    }
    c.drawCircle(o, r, Paint()..color = liga ? const Color(0xFF8A5B1C) : const Color(0xFF3A4960));
    c.drawCircle(o, r * .86, Paint()..color = liga ? const Color(0xFFE2AC4C) : const Color(0xFF111B2B));
    c.drawCircle(o, r * .72, Paint()..shader = RadialGradient(colors: liga ? const [Color(0xFFFFF8D8), Color(0xFFFFD66E), Color(0xFFEDAE3E)] : const [Color(0xFF1D2A3E), Color(0xFF162133), Color(0xFF111B2B)]).createShader(Rect.fromCircle(center: o, radius: r * .72)));
    if (nova <= 0) return;
    final p = (1 + .9 * sin(nova * pi)) * (.92 + .08 * sin(s * 4)) * min(1.0, nova * 3);
    c.drawCircle(o, r * 1.9 * p, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [const Color(0xFFFFE9A6).withValues(alpha: .7), const Color(0x00FFC84E)]).createShader(Rect.fromCircle(center: o, radius: r * 1.9 * p)));
  }

  @override
  bool shouldRepaint(_LuzNivel o) => o.acesa != acesa || o.nova != nova || o.s != s;
}

/// O painel do bônus: fio dourado, cantoneiras e a plaquinha do título com as pontas.
class _Painel extends CustomPainter {
  const _Painel(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final r = Rect.fromLTRB(5 * u, 42 * u, z.width - 5 * u, z.height - 5 * u);
    Paint ouro(Rect a) => Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2CE84), Color(0xFFB98338)]).createShader(a);
    Path chanfro(Rect a, double k) => Path()..addPolygon([Offset(a.left + k, a.top), Offset(a.right - k, a.top), Offset(a.right, a.top + k), Offset(a.right, a.bottom - k), Offset(a.right - k, a.bottom), Offset(a.left + k, a.bottom), Offset(a.left, a.bottom - k), Offset(a.left, a.top + k)], true);
    final forma = chanfro(r, 16 * u);
    c.drawPath(forma, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF01B2C4B), Color(0xF0131F38)]).createShader(r));
    c.drawPath(chanfro(r.deflate(13 * u), 12 * u), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * u
      ..color = const Color(0x665D86B4));
    c.drawPath(forma, ouro(r)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * u);
    // cantoneiras
    for (final (x, y) in const [(0, 0), (1, 0), (0, 1), (1, 1)]) {
      c.save();
      c.translate(x == 0 ? r.left : r.right, y == 0 ? r.top : r.bottom);
      c.scale(x == 0 ? 1 : -1, y == 0 ? 1 : -1);
      final p = Path()..addPolygon([for (final (a, b) in const [(-6, 14), (14, -6), (66, -6), (54, 9), (22, 9), (9, 22), (9, 54), (-6, 66)]) Offset(a * u, b * u)], true);
      c.drawPath(p, Paint()..color = const Color(0xFFE3B667));
      c.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * u
        ..color = const Color(0xFF5D3F16));
      c.drawCircle(Offset(30 * u, 30 * u), 5 * u, Paint()..color = const Color(0xFF49658C));
      c.restore();
    }
    final t = Rect.fromLTRB(214 * u, 0, z.width - 214 * u, 84 * u), placa = Path()..addPolygon([Offset(t.left + 30 * u, t.top), Offset(t.right - 30 * u, t.top), t.centerRight, Offset(t.right - 30 * u, t.bottom), Offset(t.left + 30 * u, t.bottom), t.centerLeft], true);
    c.drawPath(placa, Paint()..color = const Color(0xFF16243F));
    c.drawPath(placa, ouro(t)
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 5 * u);
    for (final l in [-1, 1]) {
      for (var i = 1; i <= 2; i++) {
        final x = l < 0 ? t.left - (i * 20 - 6) * u : t.right + (i * 20 - 6) * u, d = 24 * u * l;
        c.drawPath(Path()..addPolygon([Offset(x - d, t.center.dy - 22 * u), Offset(x, t.center.dy), Offset(x - d, t.center.dy + 22 * u)], false), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * u
          ..color = Color(i == 1 ? 0xFFE3B667 : 0xFFA9782F));
      }
    }
  }

  @override
  bool shouldRepaint(_Painel o) => o.u != u;
}

/// A fita "PRÓXIMO", com a ponta cortada.
class _Fita extends CustomPainter {
  const _Fita(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final p = Path()..addPolygon([Offset(-6 * u, 0), Offset(z.width, 0), Offset(z.width - 20 * u, z.height), Offset(-6 * u, z.height)], true);
    c.drawPath(p, Paint()..color = const Color(0xF01C3557));
    c.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..color = const Color(0xFF3F6FA8));
  }

  @override
  bool shouldRepaint(_Fita o) => o.u != u;
}
