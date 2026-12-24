import 'dart:math';

import 'package:flutter/material.dart';

import '../cena_arte.dart';
import '../cofres.dart' show AberturaCofre;
import '../efeitos_home.dart' show Efeitos;
import '../monitor_setup.dart';
import '../pecas_ouro.dart' show barlow;
import '../personagem/personagem.dart';
import '../resultado_paineis.dart' show BotaoResultado, CorResultado, PainelResultado;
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

  @override
  State<CofreBoasVindasTela> createState() => _CofreBoasVindasTelaState();
}

class _CofreBoasVindasTelaState extends State<CofreBoasVindasTela> with TickerProviderStateMixin {
  late final _sai = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..addListener(_sons);
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  bool _aberto = false, _abrindo = false;
  int _som = 0;

  List<Map<String, dynamic>> get _setups => [for (final s in (widget.dados['setups'] as List?) ?? const []) if (s is Map) s.cast<String, dynamic>()];
  List<String> _kit(String k) => [for (final x in ((widget.dados['kit'] as Map?)?[k] as List?) ?? const []) '$x'];
  String get _ts => '${widget.dados['ts'] ?? 10000}'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Efeitos.ligados(context) && !_vivo.isAnimating) _vivo.repeat();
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
    _vivo.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    if (_abrindo) return;
    setState(() => _abrindo = true);
    await showGeneralDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xEE050A1C),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
      pageBuilder: (_, __, ___) => AberturaCofre(pedido: widget.aoAbrir().then((_) => const {'raridade': 'lendario', 'rotulo': 'Cofre de Boas-Vindas'}), raridade: 'lendario', nome: 'Cofre de Boas-Vindas'),
    );
    if (!mounted) return;
    setState(() => _aberto = true);
    Som.tocar('recorde');
    Efeitos.ligados(context) ? _sai.forward() : _sai.value = 1;
  }

  double _f(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_sai.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0A1730),
        child: MediaQuery.withNoTextScaling(
          child: AnimatedBuilder(animation: Listenable.merge([_sai, _vivo]), builder: (_, __) => CenaArte(fundo: const _Sala(), filhos: _pecas, foco: 1450)),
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

    final cartoes = [
      ('T\$ $_ts', 'para começar', Image.asset('assets/moedas/ts_monte.webp') as Widget),
      ('${_setups.length} SETUPS', 'para sua mesa', _monitores()),
      ('KIT DE AVATAR', 'crie seu rosto', _rostos()),
    ];
    return [
      Positioned.fill(child: CustomPaint(painter: _Luz(s, u, _aberto ? _f(0, .25) : 0))),
      em(120, 200, 949, 276, const FittedBox(child: LetraRelevo('COFRE DE\nBOAS-VINDAS', tam: 150, u: 1, altura: .94))),
      em(150, 500, 889, 84, FittedBox(fit: BoxFit.scaleDown, child: Text(_aberto ? 'Tudo isso já é seu!' : 'Você venceu a sua primeira partida!', style: barlow(66 * u, forte: true)))),
      em(200, 930, 789, 640, Transform.scale(scale: _aberto ? 1 : 1 + .012 * sin(s * 3), child: Image.asset(_aberto ? 'assets/cofre/aberto_lendario.webp' : 'assets/cofre/lendario.webp', key: const Key('bv_cofre'), fit: BoxFit.contain, filterQuality: FilterQuality.medium))),
      if (_aberto) ...[
        premio(0, 90, 750, 290, 250, Image.asset('assets/moedas/ts_monte.webp', filterQuality: FilterQuality.medium)),
        premio(1, 390, 680, 410, 250, _monitores()),
        premio(2, 790, 725, 340, 280, _rostos()),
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
          2332,
          715,
          150,
          _aberto
              ? Opacity(opacity: _f(.75, .95), child: BotaoResultado(key: const Key('bv_continuar'), u: u, alt: 150, cor: CorResultado.verde, aoTocar: widget.aoContinuar, child: Text('CRIAR MEU AVATAR', style: barlow(64 * u, forte: true))))
              : BotaoResultado(key: const Key('bv_abrir'), u: u, alt: 150, cor: CorResultado.verde, aoTocar: _abrindo ? null : _abrir, child: Text('ABRIR COFRE', style: barlow(64 * u, forte: true)))),
    ];
  }

  /// Os setups ganhos, um na frente e os outros atrás.
  Widget _monitores() => FittedBox(
        child: SizedBox(
          width: 372,
          height: 240,
          child: Stack(children: [
            for (final (i, s) in _setups.take(3).toList().indexed.toList().reversed)
              Positioned(left: const [78.0, 0.0, 200.0][i], top: const [66.0, 0.0, 0.0][i], child: MonitorSetup(s: s, larg: i == 0 ? 216 : 172)),
          ]),
        ),
      );

  /// Rostos sem cor de roupa nem cenário, com os cabelos e os óculos do kit.
  Widget _rostos() {
    final c = _kit('cabelo'), o = _kit('oculos').where((x) => x != 'nenhum').firstOrNull ?? 'nenhum';
    Widget rosto(int i, String cor, double t, [String oculos = 'nenhum']) =>
        PersonagemFigura(cfg: {...personagemPadrao, if (i < c.length) 'cabelo': c[i], 'cor_cabelo': cor, 'oculos': oculos, 'pele': const ['pele3', 'pele2', 'pele6'][i]}, tamanho: t);
    return FittedBox(
      child: SizedBox(
        width: 340,
        height: 280,
        child: Stack(children: [
          Positioned(left: 0, top: 90, child: rosto(2, 'loiro', 150)),
          Positioned(right: 0, top: 90, child: rosto(1, 'castanho_esc', 150)),
          Positioned(left: 55, top: 0, child: rosto(0, 'castanho', 230, o)),
        ]),
      ),
    );
  }
}

/// A sala do cofre.
class _Sala extends StatelessWidget {
  const _Sala();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.02), radius: .9, colors: [Color(0xFF2C4A72), Color(0xFF14294A), Color(0xFF0A1730)], stops: [0, .55, 1])),
      );
}

/// O pedestal, os raios, as estrelas e o papel dourado.
class _Luz extends CustomPainter {
  const _Luz(this.s, this.u, this.f);
  final double s, u, f;

  @override
  void paint(Canvas c, Size z) {
    Rect oval(double x, double y, double w, double h) => Rect.fromLTWH(x * u, y * u, w * u, h * u);
    // pedestal
    c.drawOval(oval(120, 1420, 950, 230), Paint()..color = const Color(0x80030A18)..maskFilter = MaskFilter.blur(BlurStyle.normal, 26 * u));
    c.drawOval(oval(145, 1430, 900, 200), Paint()..color = const Color(0xFFB5873A));
    c.drawOval(oval(153, 1424, 884, 190), Paint()..color = const Color(0xFF17294A));
    c.drawOval(oval(160, 1400, 870, 180), Paint()..color = const Color(0xFFD8AA54));
    c.drawOval(oval(172, 1402, 846, 168), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A557C), Color(0xFF22395C)]).createShader(oval(172, 1402, 846, 168)));
    if (f <= 0) return;
    pintaRaios(c, Offset(600 * u, 1230 * u), 900 * u, const Color(0xFFFFD36B), .34 * f, s * .12);
    for (var i = 0; i < 16; i++) {
      final g = Random(i * 17 + 3), b = sin(s * (1.6 + g.nextDouble()) + i * 1.7);
      if (b > 0) pintaEstrela(c, Offset((90 + 1010 * g.nextDouble()) * u, (690 + 720 * g.nextDouble()) * u), (12 + 20 * g.nextDouble()) * b * u, const Color(0xFFFFF0B8).withValues(alpha: b * f));
    }
    pintaPapel(c, z.width, 1650 * u, u, s, f);
  }

  @override
  bool shouldRepaint(_Luz o) => o.s != s || o.f != f || o.u != u;
}
