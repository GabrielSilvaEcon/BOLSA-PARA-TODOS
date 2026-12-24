import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../cena_arte.dart';
import '../efeitos_home.dart' show Efeitos;
import '../pecas_ouro.dart' show barlow;
import '../resultado_paineis.dart' show PainelResultado;
import '../som.dart';
import 'foco.dart' show FalaMentor;

/// COFRE DE BOAS-VINDAS (só na primeira vez): o cofre fechado, a abertura, e tudo o que a pessoa ganhou saltando para fora. Medidas em pontos
/// da tela aprovada (1189 x 2576).
class CofreBoasVindasTela extends StatefulWidget {
  const CofreBoasVindasTela({super.key, required this.dados, required this.aoAbrir, required this.aoContinuar});

  /// O que o servidor manda em /comeco: ts, setups e kit.
  final Map<String, dynamic> dados;

  /// Guarda no servidor que o cofre foi aberto.
  final Future<void> Function() aoAbrir;
  final VoidCallback aoContinuar;

  static const artes = ['sala', 'titulo_cofre', 'pedestal', 'cofre_corpo', 'cofre_porta', 'cofre_aberto', 'ts', 'monitores', 'monitor', 'kit', 'botao'];

  @override
  State<CofreBoasVindasTela> createState() => _CofreBoasVindasTelaState();
}

class _CofreBoasVindasTelaState extends State<CofreBoasVindasTela> with TickerProviderStateMixin {
  late final _sai = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..addListener(_sons);
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  /// 0 = porta fechada, 1 = escancarada.
  late final _porta = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _aberto = false, _abrindo = false;
  int _som = 0;

  List<Map<String, dynamic>> get _setups => [for (final s in (widget.dados['setups'] as List?) ?? const []) if (s is Map) s.cast<String, dynamic>()];
  String get _ts => '${widget.dados['ts'] ?? 10000}'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Efeitos.ligados(context) && !_vivo.isAnimating) _vivo.repeat();
    for (final a in CofreBoasVindasTela.artes) {
      precacheImage(AssetImage('assets/comeco/$a.webp'), context);
    }
  }

  void _sons() {
    while (_som < 3 && _sai.value > .02 + _som * .1) {
      _som++;
      Som.tocar('moeda');
    }
  }

  @override
  void dispose() {
    _sai.dispose();
    _porta.dispose();
    _vivo.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    if (_abrindo) return;
    setState(() => _abrindo = true);
    // treme enquanto guarda no servidor (sem internet, quem chamou avisa e tenta de novo)
    await Future.wait([widget.aoAbrir(), Future<void>.delayed(const Duration(milliseconds: 700))]);
    if (!mounted) return;
    Som.tocar('recorde');
    final ligados = Efeitos.ligados(context);
    setState(() => _aberto = true);
    if (!ligados) {
      _porta.value = _sai.value = 1;
      return;
    }
    unawaited(_porta.forward());
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (mounted) unawaited(_sai.forward());
  }

  double _f(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_sai.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0A1730),
        child: MediaQuery.withNoTextScaling(
          child: AnimatedBuilder(animation: Listenable.merge([_sai, _vivo, _porta]), builder: (_, __) => CenaArte(fundo: Image.asset('assets/comeco/sala.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium), filhos: _pecas, foco: 1450)),
        ),
      );

  List<Widget> _pecas(double u) {
    final s = _vivo.value * 24;
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);

    /// Um prêmio que sai da porta do cofre e fica flutuando no lugar dele.
    Widget premio(int i, double x, double y, double w, double h, Widget f) {
      final t = _f(.02 + i * .1, .32 + i * .1, Curves.easeOutBack), ate = Offset(x + w / 2, y + h / 2), p = Offset.lerp(const Offset(600, 1260), ate, t)!;
      return em(p.dx - w / 2, p.dy - h / 2 + 9 * sin(s * pi / 2 + i * 2), w, h, Opacity(opacity: (t * 3).clamp(0.0, 1.0), child: Transform.scale(scale: max(0.0, .2 + .8 * t), child: f)));
    }

    final luz = _porta.value == 0 ? 0.0 : ((_porta.value - .2) / .6).clamp(0.0, 1.0);
    final cartoes = [
      ('T\$ $_ts', 'para começar', _arte('ts')),
      ('${_setups.length} SETUPS', 'para sua mesa', _arte('monitor')),
      ('KIT DE AVATAR', 'crie seu rosto', _arte('kit')),
    ];
    return [
      Positioned.fill(child: CustomPaint(painter: _Luz(s, u, luz))),
      em(125, 209, 940, 266, Semantics(label: 'Cofre de Boas-Vindas', child: _arte('titulo_cofre'))),
      em(150, 492, 889, 84, FittedBox(fit: BoxFit.scaleDown, child: Text(_aberto ? 'Tudo isso já é seu!' : 'Você venceu a sua primeira partida!', style: barlow(66 * u, forte: true)))),
      em(145, 1408, 900, 227, _arte('pedestal', BoxFit.fill)),
      em(
        264 + (_abrindo && !_aberto ? 5 * sin(s * 62) : 0),
        1013,
        770,
        511,
        Transform.scale(alignment: const Alignment(-.3, 1), scale: _abrindo ? 1 : 1 + .012 * sin(s * 3), child: _Cofre(porta: _porta.value, u: u)),
      ),
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Clarao(s, u, luz, _porta.value)))),
      if (_aberto) ...[
        premio(0, 104, 758, 268, 238, _arte('ts')),
        premio(1, 407, 679, 374, 244, _arte('monitores')),
        premio(2, 790, 720, 332, 286, _arte('kit')),
        for (final (i, (valor, frase, arte)) in cartoes.indexed)
          () {
            final t = _f(.42 + i * .08, .62 + i * .08, Curves.easeOutBack);
            return em(
              63.0 + 365 * i,
              1680,
              333,
              295,
              Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: max(0.0, .7 + .3 * t),
                  child: PainelResultado(
                    u: u,
                    alt: 295,
                    child: Stack(children: [
                      Positioned(left: 30 * u, right: 30 * u, top: 24 * u, height: 138 * u, child: Center(child: arte)),
                      Positioned(left: 18 * u, right: 18 * u, top: 168 * u, height: 56 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(valor, style: barlow(46 * u, forte: true, cor: const Color(0xFFEFCB6E))))),
                      Positioned(left: 18 * u, right: 18 * u, top: 222 * u, height: 48 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(frase, style: barlow(40 * u)))),
                    ]),
                  ),
                ),
              ),
            );
          }(),
      ],
      em(60, 2010, 1066, 270, Center(child: FalaMentor(u: u, texto: _aberto ? 'Mandou bem! Agora vamos criar o seu personagem.' : 'Isso merece um prêmio. Abra o cofre: tudo o que tem dentro é seu.'))),
      em(
        237,
        2331,
        715,
        152,
        _aberto
            ? Opacity(opacity: _f(.75, .95), child: _Botao(key: const Key('bv_continuar'), u: u, texto: 'CRIAR MEU AVATAR', aoTocar: widget.aoContinuar))
            : _Botao(key: const Key('bv_abrir'), u: u, texto: 'ABRIR COFRE', aoTocar: _abrindo ? null : _abrir),
      ),
    ];
  }

  Widget _arte(String a, [BoxFit f = BoxFit.contain]) => Image.asset('assets/comeco/$a.webp', fit: f, filterQuality: FilterQuality.medium);
}

/// O botão verde de pontas douradas da tela aprovada.
class _Botao extends StatefulWidget {
  const _Botao({super.key, required this.u, required this.texto, required this.aoTocar});
  final double u;
  final String texto;
  final VoidCallback? aoTocar;

  @override
  State<_Botao> createState() => _BotaoState();
}

class _BotaoState extends State<_Botao> {
  bool _fundo = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _fundo = true),
          onTapCancel: () => setState(() => _fundo = false),
          onTapUp: (_) => setState(() => _fundo = false),
          onTap: widget.aoTocar == null
              ? null
              : () {
                  Som.tocar('toque');
                  widget.aoTocar!();
                },
          child: AnimatedScale(
            scale: _fundo ? .95 : 1,
            duration: const Duration(milliseconds: 90),
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/comeco/botao.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
              Center(child: Text(widget.texto, style: barlow(64 * widget.u, forte: true).copyWith(shadows: [Shadow(color: const Color(0x99042A12), offset: Offset(0, 4 * widget.u), blurRadius: 4 * widget.u)]))),
            ]),
          ),
        ),
      );
}

/// O cofre: o corpo parado e a porta girando na dobradiça da direita, até virar a arte dele escancarado. Pontos da arte: 997 x 661.
class _Cofre extends StatelessWidget {
  const _Cofre({required this.porta, required this.u});
  final double porta, u;

  /// Leva um retângulo [w] x [h] para os quatro cantos dados (em cima à esquerda, à direita, embaixo à direita, à esquerda).
  static Matrix4 quatroCantos(double w, double h, List<Offset> q) {
    final [a, b, c, d] = q;
    final x1 = b.dx - c.dx, x2 = d.dx - c.dx, x3 = a.dx - b.dx + c.dx - d.dx, y1 = b.dy - c.dy, y2 = d.dy - c.dy, y3 = a.dy - b.dy + c.dy - d.dy;
    final den = x1 * y2 - x2 * y1, g = (x3 * y2 - x2 * y3) / den, k = (x1 * y3 - x3 * y1) / den;
    return Matrix4(
      (b.dx - a.dx + g * b.dx) / w, (b.dy - a.dy + g * b.dy) / w, 0, g / w, //
      (d.dx - a.dx + k * d.dx) / h, (d.dy - a.dy + k * d.dy) / h, 0, k / h, //
      0, 0, 1, 0, //
      a.dx, a.dy, 0, 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = 770 / 997 * u, t = Curves.easeInOutCubic.transform(porta), ang = t * 148 * pi / 180, v = sin(ang);
    double vai(double a, double b) => a + (b - a) * t;
    // a dobradiça quase não sai do lugar; a outra borda dá a volta e cresce quando vem para a frente
    final livre = 630 - vai(328, 286) * cos(ang), ds = Offset(vai(630, 636), vai(97, 125)), di = Offset(vai(630, 636), vai(530, 520)), ls = Offset(livre, vai(80, 118) - 55 * v), li = Offset(livre, vai(555, 526) + 55 * v);
    final cantos = [for (final o in ang < pi / 2 ? [ls, ds, di, li] : [ds, ls, li, di]) o * e];
    final chega = ((porta - .9) / .1).clamp(0.0, 1.0);
    Widget arte(String a) => Image.asset('assets/comeco/$a.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    return Stack(key: const Key('bv_cofre'), clipBehavior: Clip.none, children: [
      if (chega < 1) ...[
        Positioned.fill(child: arte('cofre_corpo')),
        if ((cantos[0].dx - cantos[1].dx).abs() > 1)
          Positioned(left: 0, top: 0, width: 500, height: 690, child: Transform(transform: quatroCantos(500, 690, cantos), child: arte('cofre_porta'))),
      ],
      if (chega > 0) Positioned.fill(child: Opacity(opacity: chega, child: arte('cofre_aberto'))),
    ]);
  }
}

const _miolo = Offset(596, 1252);

/// Por trás do cofre: os raios, as estrelas e o papel dourado.
class _Luz extends CustomPainter {
  const _Luz(this.s, this.u, this.f);
  final double s, u, f;

  @override
  void paint(Canvas c, Size z) {
    if (f <= 0) return;
    // os raios sobem de dentro do cofre e somem antes do teto; o chão fica limpo
    final r = Rect.fromLTWH(0, 560 * u, z.width, 880 * u);
    c.saveLayer(r, Paint());
    pintaRaios(c, _miolo * u, 820 * u, const Color(0xFFFFDC85), .34 * f, s * .07);
    c.drawRect(r, Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], stops: [0, .3, .5, .86]).createShader(r));
    c.restore();
    // a luz dourada atrás de cada prêmio
    for (final (x, y, t) in const [(238.0, 877.0, 205.0), (594.0, 800.0, 240.0), (956.0, 863.0, 225.0)]) {
      final o = Offset(x, y) * u;
      c.drawCircle(o, t * u, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD873).withValues(alpha: .5 * f), const Color(0xFFFFC64D).withValues(alpha: .22 * f), const Color(0x00FFB43C)], stops: const [0, .6, 1]).createShader(Rect.fromCircle(center: o, radius: t * u)));
    }
    for (var i = 0; i < 18; i++) {
      final g = Random(i * 17 + 3), b = sin(s * (1.6 + g.nextDouble()) + i * 1.7);
      if (b > 0) pintaEstrela(c, Offset((90 + 1010 * g.nextDouble()) * u, (690 + 720 * g.nextDouble()) * u), (12 + 20 * g.nextDouble()) * b * u, const Color(0xFFFFF0B8).withValues(alpha: b * f));
    }
    pintaPapel(c, z.width, 1650 * u, u, s, f);
  }

  @override
  bool shouldRepaint(_Luz o) => o.s != s || o.f != f || o.u != u;
}

/// A luz que sai de dentro do cofre, e o clarão na hora que a porta abre.
class _Clarao extends CustomPainter {
  const _Clarao(this.s, this.u, this.f, this.porta);
  final double s, u, f, porta;

  @override
  void paint(Canvas c, Size z) {
    if (f <= 0) return;
    final o = _miolo * u;
    // o vão do cofre (pontos da tela)
    final vao = Path()..addPolygon([for (final (x, y) in const [(507.0, 1100.0), (717.0, 1113.0), (717.0, 1405.0), (507.0, 1423.0)]) Offset(x, y) * u], true);
    c.save();
    c.clipPath(vao);
    c.drawPath(vao, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFFBE6).withValues(alpha: f), const Color(0xFFFFE28A).withValues(alpha: .75 * f), const Color(0xFFF7BE55).withValues(alpha: .4 * f), const Color(0x00E09A2E)], stops: const [0, .24, .6, 1]).createShader(Rect.fromCircle(center: o, radius: 200 * u)));
    pintaRaios(c, o, 230 * u, const Color(0xFFFFF0B8), .4 * f, -s * .16);
    c.restore();
    final r = (250 + 14 * sin(s * pi)) * u;
    c.drawCircle(o, r, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [const Color(0xFFFFE9A8).withValues(alpha: .3 * f), const Color(0x00FFB43C)]).createShader(Rect.fromCircle(center: o, radius: r)));
    pintaEstrela(c, o, (78 + 12 * sin(s * 4)) * u, const Color(0xFFFFFFFF).withValues(alpha: .6 * f));
    final b = ((porta - .25) / .6).clamp(0.0, 1.0);
    if (b > 0 && b < 1) {
      final k = sin(b * pi), t = (300 + 900 * b) * u;
      c.drawCircle(o, t, Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [const Color(0xFFFFF6D0).withValues(alpha: .8 * k), const Color(0x00FFB43C)]).createShader(Rect.fromCircle(center: o, radius: t)));
    }
  }

  @override
  bool shouldRepaint(_Clarao o) => o.s != s || o.f != f || o.u != u || o.porta != porta;
}
