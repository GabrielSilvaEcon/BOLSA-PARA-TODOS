import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';
import 'package:flutter/scheduler.dart';

import 'cena_arte.dart';
import 'corpo_inteiro.dart';
import 'pecas_ouro.dart';
import 'personagem/personagem.dart';
import 'resultado_palco.dart';
import 'som.dart';

/// As comemorações de vitória (só visual): o que o personagem de quem venceu faz no pódio. Os dois jogadores veem.
const comemoracoesConhecidas = ['punhos', 'dinheiro', 'grafico', 'estatua', 'danca', 'trono'];

/// O tipo que veio do servidor; o que este app não conhece vira a comemoração grátis.
String comemoracaoDe(Object? v) => comemoracoesConhecidas.contains(v) ? '$v' : 'punhos';

/// Os sons de cada uma: (segundo, som).
List<(double, String)> sonsComemoracao(String tipo) => switch (tipo) {
      'dinheiro' => const [(1.0, 'moeda'), (2.0, 'moeda'), (3.0, 'moeda')],
      'grafico' => const [(1.0, 'seq_2'), (1.6, 'seq_3'), (2.2, 'seq_5')],
      'estatua' => const [(_gela, 'sino')],
      'danca' => const [(_Danca.comeca, 'danca')],
      'trono' => const [(_Trono.bate, 'golpe_solta'), (_Trono.coroa, 'recorde')],
      _ => const [],
    };

/// Quando o personagem para de dançar e vira ouro.
const _gela = 1.79;

/// O personagem comemorando. A caixa tem 1000 x 1200 pontos da arte (vezes [escala]) e os pés ficam em [pes]; o que voa pode sair dela.
class Comemoracao extends StatefulWidget {
  const Comemoracao({super.key, required this.tipo, required this.avatar, required this.tempo, required this.escala, this.parado = false, this.comSom = false, this.chaveCorpo});
  final String tipo;
  final Object? avatar;

  /// Segundos desde que a cena começou.
  final ValueListenable<double> tempo;
  final double escala;

  /// Animações desligadas no aparelho: mostra um instante bonito, sem se mexer.
  final bool parado, comSom;
  final Key? chaveCorpo;

  static Size tamanho(double escala) => Size(1000 * escala, 1200 * escala);
  static Offset pes(double escala) => Offset(500 * escala, 1150 * escala);

  @override
  State<Comemoracao> createState() => _ComemoracaoState();
}

class _ComemoracaoState extends State<Comemoracao> {
  /// O tempo do corpo: na estátua ele congela no meio da dança.
  final _corpo = ValueNotifier<double>(0);
  ImageStream? _st;
  late final _ouve = ImageStreamListener((i, _) {
    if (mounted) setState(() => _nota = i.image);
  }, onError: (_, __) {});
  ui.Image? _nota;
  int _sons = 0;

  /// O segundo da cena que está na tela.
  double get _s => widget.parado ? (switch (widget.tipo) { 'estatua' => 5.2, 'danca' => _Danca.comeca + 5.3 * _Danca.tempo, 'trono' => 4.3, _ => 60 }) : widget.tempo.value;

  void _anda() {
    final s = _s;
    _corpo.value = widget.tipo == 'estatua' ? min(s % _volta, _gela) : s;
    if (!widget.comSom || widget.parado) return;
    final l = sonsComemoracao(widget.tipo);
    while (_sons < l.length && s >= l[_sons].$1) {
      Som.tocar(l[_sons++].$2, volume: .5);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.tempo.addListener(_anda);
    if (widget.tipo == 'danca' && widget.comSom && !widget.parado && Som.ligado.value) Som.preparar(const ['danca']); // para entrar no tempo certo
    _anda();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_st == null && widget.tipo == 'dinheiro') _st = const AssetImage('assets/moedas/ts.webp').resolve(createLocalImageConfiguration(context))..addListener(_ouve);
  }

  @override
  void didUpdateWidget(Comemoracao v) {
    super.didUpdateWidget(v);
    if (v.tempo != widget.tempo) {
      v.tempo.removeListener(_anda);
      widget.tempo.addListener(_anda);
    }
    if (_st == null && widget.tipo == 'dinheiro') _st = const AssetImage('assets/moedas/ts.webp').resolve(createLocalImageConfiguration(context))..addListener(_ouve);
  }

  @override
  void dispose() {
    widget.tempo.removeListener(_anda);
    _st?.removeListener(_ouve);
    if (widget.tipo == 'danca' && widget.comSom) Som.parar('danca');
    _corpo.dispose();
    super.dispose();
  }

  Widget _danca() => CorpoInteiro(key: widget.chaveCorpo, movimento: Movimento.festa, avatar: widget.avatar, tempo: _corpo, escala: widget.escala, parado: widget.parado);

  @override
  Widget build(BuildContext context) {
    final e = widget.escala, z = CorpoInteiro.tamanho(Movimento.festa, e), pes = CorpoInteiro.pes(Movimento.festa, e), chao = Comemoracao.pes(e);
    final caixa = Rect.fromLTWH(chao.dx - pes.dx, chao.dy - pes.dy, z.width, z.height);
    Widget cena(Widget corpo, List<Widget> Function(double s, Widget corpo) f) => ListenableBuilder(listenable: widget.tempo, child: corpo, builder: (_, c) => Stack(clipBehavior: Clip.none, children: f(_s, c!)));
    final filho = switch (widget.tipo) {
      'dinheiro' => cena(CorpoErguido(key: widget.chaveCorpo, avatar: widget.avatar), (s, corpo) {
          // pula com os braços abertos, jogando notas; a pilha cresce nos pés
          final p = widget.parado ? 0.0 : sin(s * pi * 1.5).abs(), baixo = widget.parado ? 0.0 : pow(1 - p, 6).toDouble();
          final cresce = Curves.easeOutBack.transform(((s - .5) / 3).clamp(0.0, 1.0)), w = 646 * e;
          Widget pilha(double dx, double larg, double giro) => Positioned(
                left: chao.dx + (dx - larg / 2) * e,
                top: chao.dy + 34 * e - larg * .855 * e,
                width: larg * e,
                height: larg * .855 * e,
                child: Transform.rotate(angle: giro, child: Transform.scale(scale: cresce, alignment: Alignment.bottomCenter, child: Image.asset('assets/moedas/ts_monte.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium))),
              );
          return [
            Positioned.fill(child: CustomPaint(painter: _Notas(_nota, s, e, false))),
            Positioned(
              left: chao.dx - w / 2,
              top: chao.dy - 830 / 560 * w + 14 * e - 58 * p * e,
              width: w,
              height: w * 833 / 560,
              child: Transform.scale(scaleX: 1 + .035 * baixo, scaleY: 1 - .04 * baixo, alignment: Alignment.bottomCenter, child: corpo),
            ),
            pilha(-265, 270, 0),
            pilha(262, 250, .16),
            Positioned.fill(child: CustomPaint(painter: _Notas(_nota, s, e, true))),
          ];
        }),
      'grafico' => cena(_danca(), (s, corpo) {
          final (alto, bate) = _Escada.subida(s);
          const k = .82;
          return [
            Positioned.fill(child: CustomPaint(painter: _Escada(s, e))),
            Positioned(
              left: caixa.left,
              top: caixa.top - alto * e,
              width: caixa.width,
              height: caixa.height,
              child: Transform.scale(scaleX: k * (1 + .06 * bate), scaleY: k * (1 - .09 * bate), alignment: Alignment(0, 2 * pes.dy / z.height - 1), child: corpo),
            ),
          ];
        }),
      'estatua' => Stack(clipBehavior: Clip.none, children: [
          Positioned.fromRect(
            rect: caixa,
            child: cena(_danca(), (s, corpo) {
              final (ouro, _) = _estado(s);
              return [
                Positioned.fill(child: ouro >= 1 ? _dourado(s, corpo) : corpo),
                if (ouro > 0 && ouro < 1) Positioned.fill(child: ClipRect(clipper: _DosPes(ouro), child: _dourado(s, CorpoInteiro(movimento: Movimento.festa, avatar: widget.avatar, tempo: _corpo, escala: e, parado: widget.parado)))),
              ];
            }),
          ),
          Positioned.fill(child: ListenableBuilder(listenable: widget.tempo, builder: (_, __) => CustomPaint(painter: _BrilhoEstatua(_s, e, _estado(_s))))),
        ]),
      'danca' => Stack(key: widget.chaveCorpo, clipBehavior: Clip.none, children: [
          Positioned.fill(child: ListenableBuilder(listenable: widget.tempo, builder: (_, __) => CustomPaint(painter: _PistaDanca(_s, e)))),
          // as quatro poses ficam prontas e só uma aparece por vez: a troca não pisca
          for (final (i, p) in posesDanca.indexed)
            if (!widget.parado || _Danca.pose(_s) == i)
              Positioned(
                left: chao.dx - p.pes.dx * _Danca.k * e,
                top: chao.dy - p.pes.dy * _Danca.k * e,
                width: p.larg * _Danca.k * e,
                height: p.alt * _Danca.k * e,
                child: ListenableBuilder(
                  listenable: widget.tempo,
                  child: CorpoDanca(i, avatar: widget.avatar),
                  builder: (_, corpo) {
                    final (sx, sy, giro) = widget.parado ? (1.0, 1.0, 0.0) : _Danca.jeito(_s);
                    return Offstage(
                      offstage: _Danca.pose(_s) != i,
                      child: Transform(
                        alignment: Alignment(2 * p.pes.dx / p.larg - 1, 2 * p.pes.dy / p.alt - 1),
                        transform: Matrix4.rotationZ(giro)..scaleByDouble(sx, sy, 1, 1),
                        child: corpo,
                      ),
                    );
                  },
                ),
              ),
        ]),
      'trono' => Stack(key: widget.chaveCorpo, clipBehavior: Clip.none, children: [
          Positioned.fill(child: ListenableBuilder(listenable: widget.tempo, builder: (_, __) => CustomPaint(painter: _LuzTrono(_s, e, false)))),
          Positioned(
            left: chao.dx - 512 * _Trono.k * e,
            top: chao.dy - 966 * _Trono.k * e,
            width: 1024 * _Trono.k * e,
            height: 1024 * _Trono.k * e,
            child: cena(const Image(image: AssetImage('assets/resultado/trono.webp'), fit: BoxFit.fill, filterQuality: FilterQuality.medium), (s, trono) {
              const a = CorpoTrono.arteTrono;
              final t = _Trono.k * e, cai = _Trono.queda(s), pose = _Trono.pose(s);
              final (sx, sy) = _Trono.amassa(s);
              if (cai <= 0) return const [];
              return [
                Positioned.fill(
                  child: Opacity(
                    opacity: (cai * 3).clamp(0.0, 1.0),
                    child: Transform(
                      alignment: const Alignment(0, .86),
                      transform: Matrix4.translationValues(0, -1000 * e * (1 - cai * cai), 0)..scaleByDouble(sx, sy, 1, 1),
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned.fromRect(rect: Rect.fromLTRB(a.left * t, a.top * t, a.right * t, a.bottom * t), child: _reflexo(s, trono)),
                        for (var i = 0; i < 2; i++)
                          if (!widget.parado || pose == i)
                            Positioned.fill(child: Offstage(offstage: pose != i, child: CorpoTrono(i, avatar: widget.avatar, coroa: _Trono.coroou(s), balanco: widget.parado ? 0 : _Trono.balanco(s)))),
                      ]),
                    ),
                  ),
                ),
              ];
            }),
          ),
          // antes de sentar: dança, o trono cai atrás e ele pula para o assento
          if (!widget.parado)
            Positioned.fromRect(
              rect: caixa,
              child: cena(_danca(), (s, corpo) => [
                    Positioned.fill(child: Offstage(offstage: s >= _Trono.pula, child: Transform.scale(scale: .84, alignment: Alignment(0, 2 * pes.dy / z.height - 1), child: corpo))),
                  ]),
            ),
          if (!widget.parado)
            Positioned(
              left: chao.dx - 262 * e,
              top: chao.dy - 777 * e,
              width: 524 * e,
              height: 524 * 833 / 560 * e,
              child: cena(CorpoErguido(avatar: widget.avatar), (s, corpo) {
                final f = ((s - _Trono.pula) / (_Trono.senta - _Trono.pula)).clamp(0.0, 1.0);
                return [Positioned.fill(child: Offstage(offstage: s < _Trono.pula || s >= _Trono.senta, child: Transform.translate(offset: Offset(0, -(250 * sin(f * pi) + 70 * f) * e), child: corpo)))];
              }),
            ),
          Positioned.fill(child: ListenableBuilder(listenable: widget.tempo, builder: (_, __) => CustomPaint(painter: _LuzTrono(_s, e, true)))),
        ]),
      _ => Stack(clipBehavior: Clip.none, children: [Positioned.fromRect(rect: caixa, child: _danca())]),
    };
    return SizedBox.fromSize(size: Comemoracao.tamanho(e), child: filho);
  }

  // ------------------------------------------------------------ estátua de ouro
  /// Dança, vira ouro dos pés à cabeça, fica de estátua, e num clarão volta a dançar.
  static const _volta = 9.0;

  /// (quanto do corpo já é ouro, clarão de quando ele se solta).
  static (double, double) _estado(double s) {
    final p = s % _volta;
    if (p < _gela) return (0, s < _volta ? 0 : (1 - p / .5).clamp(0.0, 1.0));
    return (((p - _gela) / .7).clamp(0.0, 1.0), ((p - _volta + .35) / .35).clamp(0.0, 1.0));
  }

  /// Clareia tudo menos o contorno preto; a cor do ouro vem depois, no banho de metal.
  static const _tomOuro = ColorFilter.matrix([
    .96, 1.88, .36, 0, 62, //
    .90, 1.77, .33, 0, 38, //
    .60, 1.18, .22, 0, 16, //
    0, 0, 0, 1, 0,
  ]);

  /// Um brilho que atravessa o trono de tempos em tempos.
  Widget _reflexo(double s, Widget trono) {
    final f = ((s - _Trono.bate) % 2.8) / 1.1;
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (r) => LinearGradient(begin: Alignment(-3 + 5 * f, -1), end: Alignment(-2 + 5 * f, -.4), colors: const [Color(0x00FFFFFF), Color(0x73FFF6CC), Color(0x00FFFFFF)]).createShader(r),
      child: trono,
    );
  }

  /// O corpo em ouro, com um reflexo que passa de tempos em tempos.
  Widget _dourado(double s, Widget corpo) {
    final f = ((s % _volta - _gela) % 1.9) / 1.0;
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment(-3 + 5 * f, -1),
        end: Alignment(-2 + 5 * f, -.4),
        colors: const [Color(0x00FFFFFF), Color(0xB3FFFBE0), Color(0x00FFFFFF)],
      ).createShader(r),
      child: ShaderMask(
        blendMode: BlendMode.modulate, // o banho de ouro, com as faixas claras e escuras do metal
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFD661), Color(0xFFFFC743), Color(0xFFFFE79E), Color(0xFFF8B329), Color(0xFFFFD053), Color(0xFFE6951E)],
          stops: [.1, .34, .46, .6, .72, .95],
        ).createShader(r),
        child: ColorFiltered(colorFilter: _tomOuro, child: corpo),
      ),
    );
  }
}

/// Mostra só a parte de baixo, de [f] (0 a 1), contando dos pés.
class _DosPes extends CustomClipper<Rect> {
  const _DosPes(this.f);
  final double f;
  @override
  Rect getClip(Size z) => Rect.fromLTRB(-z.width, z.height * (1 - f), z.width * 2, z.height * 1.1);
  @override
  bool shouldReclip(_DosPes o) => o.f != f;
}

class _BrilhoEstatua extends CustomPainter {
  const _BrilhoEstatua(this.s, this.e, this.estado);
  final double s, e;
  final (double, double) estado;

  @override
  void paint(Canvas c, Size z) {
    final (ouro, solta) = estado;
    final x = z.width / 2, chao = 1150 * e;
    if (ouro > 0 && ouro < 1) {
      // a linha de luz que sobe transformando em ouro
      final y = chao - 896 * e * ouro, q = Rect.fromCenter(center: Offset(x, y), width: 560 * e, height: 110 * e);
      c.drawOval(q, Paint()
        ..blendMode = BlendMode.plus
        ..shader = const RadialGradient(colors: [Color(0xCCFFF1B0), Color(0x55FFBC2A), Color(0x00FFBC2A)], stops: [0, .4, 1]).createShader(Rect.fromCircle(center: q.center, radius: 280 * e)));
    }
    if (ouro >= 1) {
      for (final (i, (dx, dy, t)) in const [(-205.0, 760.0, 44.0), (190.0, 850.0, 56.0), (-120.0, 330.0, 34.0), (150.0, 420.0, 40.0), (30.0, 640.0, 38.0), (-60.0, 930.0, 40.0), (215.0, 610.0, 30.0)].indexed) {
        final b = max(0.0, sin(s * 2.7 + i * 1.9));
        pintaEstrela(c, Offset(x + dx * e, chao - dy * e), t * e * (.5 + .5 * b), const Color(0xFFFFFBE2).withValues(alpha: b));
      }
    }
    if (solta > 0) {
      c.drawCircle(Offset(x, chao - 480 * e), 620 * e, Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [const Color(0xFFFFF6CF).withValues(alpha: solta), const Color(0xFFFFBC2A).withValues(alpha: .5 * solta), const Color(0x00FFBC2A)], stops: const [0, .45, 1]).createShader(Rect.fromCircle(center: Offset(x, chao - 480 * e), radius: 620 * e)));
    }
  }

  @override
  bool shouldRepaint(_BrilhoEstatua o) => o.s != s || o.e != e;
}

/// As notas de T$ caindo: atrás do personagem ou na frente dele (maiores e menos).
class _Notas extends CustomPainter {
  const _Notas(this.img, this.s, this.e, this.frente);
  final ui.Image? img;
  final double s, e;
  final bool frente;

  static final _g = List.generate(24, (i) {
    final r = Random(i * 53 + 7);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextDouble());
  });

  @override
  void paint(Canvas c, Size z) {
    final n = img;
    if (n == null) return;
    final origem = Rect.fromLTWH(0, 0, n.width.toDouble(), n.height.toDouble()), entra = ((s - .3) / 1.0).clamp(0.0, 1.0);
    for (final (i, g) in (frente ? _g.take(7) : _g.skip(7)).indexed) {
      final lado = i.isEven ? -1 : 1, ciclo = s * (frente ? .3 : .22) * (.8 + .4 * g.$3) + g.$2, f = ciclo % 1.0;
      // na frente, só dos lados: o rosto fica livre
      final x = z.width / 2 + (frente ? lado * (250 + 190 * g.$1) : (g.$1 - .5) * 1000) * e + sin(s * 2 + g.$4 * 7) * 38 * e;
      final y = (-60 + 1230 * f) * e, larg = (frente ? 165 : 112) * (.85 + .3 * g.$3) * e, some = min(1.0, min(f / .08, (1 - f) / .08)) * entra;
      if (some <= 0) continue;
      c.save();
      c.translate(x, y);
      c.rotate(sin(s * 1.7 + g.$2 * 9) * .7 + (g.$4 - .5));
      c.scale(1, .3 + .7 * cos(s * (2.2 + g.$1 * 1.4) + g.$4 * 6).abs());
      c.drawImageRect(n, origem, Rect.fromCenter(center: Offset.zero, width: larg, height: larg * n.height / n.width), Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Colors.white.withValues(alpha: some));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Notas o) => o.s != s || o.img != img || o.e != e;
}

/// Um candle de alta (verde) ou de baixa (vermelho), em pé sobre a [base].
void _candle(Canvas c, double e, double x, double base, double larg, double alt, double pavio, double luz, {bool alta = true}) {
  if (alt <= 2 * e) return;
  final r = RRect.fromRectAndRadius(Rect.fromLTWH(x - larg / 2, base - alt, larg, alt), Radius.circular(min(9 * e, alt / 2)));
  final borda = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 7 * e
    ..color = alta ? const Color(0xFF06341F) : const Color(0xFF3D0710);
  if (pavio > 0) {
    final p = Rect.fromCenter(center: Offset(x, base - alt - pavio / 2), width: 11 * e, height: pavio + 6 * e);
    c.drawRect(p, borda);
    c.drawRect(p, Paint()..color = alta ? const Color(0xFF38D982) : const Color(0xFFFF5A64));
  }
  c.drawRRect(r, borda);
  c.drawRRect(r, Paint()..shader = LinearGradient(colors: [alta ? const Color(0xFF7DF5B0) : const Color(0xFFFF9AA0), Color.lerp(alta ? const Color(0xFF2BC873) : const Color(0xFFF0424E), Colors.white, luz * .55)!, alta ? const Color(0xFF12904C) : const Color(0xFFA31A28)], stops: const [0, .35, 1]).createShader(r.outerRect));
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - larg * .36, base - alt + 9 * e, larg * .13, max(0, alt - 18 * e)), Radius.circular(6 * e)), Paint()..color = const Color(0x66FFFFFF));
}

/// O ritmo da Dança do Trader: 12 tempos de meio segundo, junto com `assets/som/danca.wav`.
abstract final class _Danca {
  static const comeca = 1.0, tempo = .5, k = .965;
  static const _passos = [0, 2, 0, 2, 0, 1, 0, 1, 2, 1, 3, 3];

  /// Quantos tempos já passaram desde a primeira batida (negativo antes dela).
  static double batida(double s) => (s - comeca) / tempo;
  static int pose(double s) => s < comeca ? 3 : _passos[batida(s).floor() % 12];

  /// (largura, altura, inclinação): bate no tempo, estica e balança no contratempo.
  static (double, double, double) jeito(double s) {
    if (s < comeca) {
      final f = s / comeca; // espera de braços cruzados e se agacha antes de começar
      final a = f > .8 ? sin((f - .8) / .2 * pi / 2) : .12 * sin(f * pi * 5).abs();
      return (1 + .05 * a, 1 - .07 * a, 0);
    }
    final b = batida(s), f = b - b.floor(), n = b.floor() % 12, segura = n == 11;
    final bate = segura ? 0.0 : exp(-f * 9) * cos(f * 16), meio = f > .5 ? sin((f - .5) * 2 * pi) : 0.0, sai = !segura && f > .84 ? (f - .84) / .16 : 0.0;
    final lado = switch (pose(s)) { 0 => -1.0, 2 => 1.0, 1 => .5, _ => 0.0 };
    return (1 - .07 * bate + .02 * meio + .04 * sai, 1 + .10 * bate - .025 * meio - .06 * sai, lado * (.05 * bate + .015 * meio));
  }
}

/// A pista da dança: candles que pulam na batida, como o equalizador de um som, e a luz do chão.
class _PistaDanca extends CustomPainter {
  const _PistaDanca(this.s, this.e);
  final double s, e;

  static double _alto(int i, int b) {
    if (b < 0) return 70 + 34 * ((i * 5) % 3);
    if (b % 12 >= 10) return 330 + 52 * i.toDouble(); // o fim da música: a tendência é de alta
    return 90 + 370 * Random(i * 97 + b * 13).nextDouble();
  }

  @override
  void paint(Canvas c, Size z) {
    final x = z.width / 2, base = 1150 * e, b = _Danca.batida(s), n = b.floor(), f = b - n, bate = b < 0 ? 0.0 : exp(-f * 3.5), entra = (s / .6).clamp(0.0, 1.0);
    const luzes = [Color(0xFF3FA9FF), Color(0xFFFFBC2A), Color(0xFF2BE08A), Color(0xFFB66BFF)];
    final luz = n >= 0 && n % 12 >= 10 ? luzes[1] : luzes[max(0, n) % 4], meio = Offset(x, base - 420 * e);
    c.drawCircle(meio, 620 * e, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [luz.withValues(alpha: .16 + .26 * bate), luz.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: meio, radius: 620 * e)));
    // na batida o candle pula; depois assenta um pouco até a próxima
    for (var i = 0; i < 8; i++) {
      final antes = _alto(i, n - 1), agora = _alto(i, n), sobe = Curves.easeOutBack.transform((f / .4).clamp(0.0, 1.0)), fim = n >= 0 && n % 12 >= 10;
      final alt = (antes * (fim ? 1 : .86) + (agora - antes * (fim ? 1 : .86)) * sobe) * (fim ? 1 : 1 - .14 * ((f - .4) / .6).clamp(0.0, 1.0));
      _candle(c, e, x + (-336 + 96 * i) * e, base, 66 * e, max(0.0, alt) * entra * e, 46 * entra * e, bate * .5, alta: agora >= antes || n < 0);
    }
    if (n >= 0) {
      // faíscas que saltam dos dois lados em cada batida
      final forte = n % 12 == 10;
      for (var i = 0; i < (forte ? 22 : 8); i++) {
        final g = Random(n * 41 + i), lado = i.isEven ? -1 : 1, d = Curves.easeOutCubic.transform(f);
        final p = Offset(x + lado * (150 + (forte ? 330 : 230) * d * (.5 + g.nextDouble())) * e, base - (80 + (forte ? 900 : 560) * g.nextDouble() * (.4 + .6 * d)) * e);
        pintaEstrela(c, p, (18 + 20 * g.nextDouble()) * (1 - f) * e, Color.lerp(luz, Colors.white, .6)!.withValues(alpha: 1 - f));
      }
    }
  }

  @override
  bool shouldRepaint(_PistaDanca o) => o.s != s || o.e != e;
}

/// O gráfico que cresce em degraus com o personagem em cima do último candle, e a seta da alta.
class _Escada extends CustomPainter {
  const _Escada(this.s, this.e);
  final double s, e;

  static const _degraus = [(1.0, 70.0), (1.6, 80.0), (2.2, 90.0)];

  /// (altura do personagem, quanto ele está amassado pela batida do degrau).
  static (double, double) subida(double s) {
    var alto = 0.0, bate = 0.0;
    for (final (t, a) in _degraus) {
      if (s < t) break;
      alto += a * Curves.easeOutBack.transform(((s - t) / .34).clamp(0.0, 1.0));
      bate = max(bate, sin(pi * ((s - t - .2) / .3).clamp(0.0, 1.0)));
    }
    return (alto, bate);
  }

  @override
  void paint(Canvas c, Size z) {
    final (alto, _) = subida(s);
    final x = z.width / 2, base = 1150 * e;
    double sobe(double t, double d) => Curves.easeOutBack.transform(((s - t) / d).clamp(0.0, 1.0));
    final onda = s < 3.2 ? -1.0 : ((s - 3.2) % 2.6) / .9 * 8; // a luz que corre pelos candles
    double luz(int i) => max(0.0, 1 - (onda - i).abs());
    // o brilho verde atrás de tudo
    final acende = ((s - 1) / 1.4).clamp(0.0, 1.0), meio = Offset(x, base - 330 * e);
    c.drawCircle(meio, 520 * e, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [const Color(0xFF2BE08A).withValues(alpha: .26 * acende), const Color(0x002BE08A)]).createShader(Rect.fromCircle(center: meio, radius: 520 * e)));
    // a tendência: candles menores atrás, dos dois lados
    const lados = [(-333.0, 70.0), (-257.0, 125.0), (-181.0, 105.0), (181.0, 330.0), (257.0, 420.0), (333.0, 520.0)];
    for (final (i, (dx, alt)) in lados.indexed) {
      final k = sobe(i < 3 ? .5 + i * .2 : 2.3 + (i - 3) * .16, .4), pulo = s < 3 ? 1.0 : 1 + .03 * sin(s * 3 + i);
      _candle(c, e, x + dx * e, base, 56 * e, alt * k * pulo * e, 44 * k * e, luz(i < 3 ? i : i + 1));
    }
    // o candle do personagem
    _candle(c, e, x, base + 6 * e, 250 * e, alto <= 0 ? 0 : (alto + 6) * e, 0, luz(3));
    // a seta dourada da alta, por trás dele
    final p = ((s - 2.5) / .7).clamp(0.0, 1.0);
    if (p > 0) {
      final linha = Path()..moveTo(x - 430 * e, base - 150 * e);
      for (final (dx, y) in const [(-300.0, 250.0), (-205.0, 205.0), (-40.0, 470.0), (120.0, 420.0), (400.0, 760.0)]) {
        linha.lineTo(x + dx * e, base - y * e);
      }
      final m = linha.computeMetrics().first, parte = m.extractPath(0, m.length * p), fim = m.getTangentForOffset(m.length * p)!;
      Paint traco(double l, Color cor) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = l * e
        ..color = cor;
      final a = -fim.angle, ponta = Path()
        ..moveTo(62, 0)
        ..lineTo(-26, -50)
        ..lineTo(-26, 50)
        ..close();
      final seta = ponta.transform((Matrix4.translationValues(fim.position.dx, fim.position.dy, 0)..rotateZ(a)..scaleByDouble(e, e, 1, 1)).storage);
      for (final (l, cor) in const [(34.0, Color(0xFF4A2A00)), (20.0, Color(0xFFFFC429))]) {
        c.drawPath(parte, traco(l, cor));
        c.drawPath(seta, traco(l == 34 ? 14 : 1, cor));
        c.drawPath(seta, Paint()..color = cor);
      }
    }
    // faíscas a cada degrau
    for (final (i, (t, _)) in _degraus.indexed) {
      final f = (s - t) / .7;
      if (f <= 0 || f >= 1) continue;
      for (var k = 0; k < 12; k++) {
        final g = Random(i * 31 + k), a = pi + g.nextDouble() * pi, d = (150 + 210 * g.nextDouble()) * Curves.easeOutCubic.transform(f) * e;
        pintaEstrela(c, Offset(x + cos(a) * d, base - alto * e + sin(a) * d * .5), (12 + 14 * g.nextDouble()) * e * (1 - f), const Color(0xFFD8FFE8).withValues(alpha: 1 - f));
      }
    }
  }

  @override
  bool shouldRepaint(_Escada o) => o.s != s || o.e != e;
}

/// O Trono de Ouro (só do Pass Premium): o trono cai no pódio, ele pula e senta, os louros de ouro descem na cabeça e ele cruza as pernas.
abstract final class _Trono {
  static const k = 1.2, bate = 1.3, pula = 1.75, senta = 2.3, coroa = 3.6, cruza = 5.0;

  /// 0 = ainda no alto, 1 = no chão.
  static double queda(double s) => ((s - .85) / (bate - .85)).clamp(0.0, 1.0);

  /// -1 = ninguém sentado, 0 = postura de rei, 1 = pernas cruzadas.
  static int pose(double s) => s < senta ? -1 : (s < cruza || (s - cruza) % 8 >= 5 ? 0 : 1);

  /// 0 = os louros não apareceram, 1 = na cabeça (com um pulinho ao encostar).
  static double coroou(double s) {
    if (s < 2.8) return 0;
    if (s < coroa) return .02 + .98 * Curves.easeInOut.transform((s - 2.8) / (coroa - 2.8));
    final f = ((s - coroa) / .3).clamp(0.0, 1.0);
    return 1 - .05 * sin(f * pi);
  }

  static double balanco(double s) => s < coroa + .3 ? 0 : .035 * sin((s - coroa) * 1.7);

  /// O trono amassa quando bate no chão e quando ele senta.
  static (double, double) amassa(double s) {
    double m(double t, double q) => s < t ? 0 : q * exp(-(s - t) * 9) * cos((s - t) * 22);
    final a = m(bate, .10) + m(senta, .05) + m(coroa, .015);
    return (1 + a * .5, 1 - a);
  }
}

/// A luz do trono: raios roxos e dourados e a onda da queda atrás; os brilhos e o clarão dos louros na frente.
class _LuzTrono extends CustomPainter {
  const _LuzTrono(this.s, this.e, this.frente);
  final double s, e;
  final bool frente;

  static const _ouro = Color(0xFFFFBC2A), _roxo = Color(0xFF9B4DFF);

  @override
  void paint(Canvas c, Size z) {
    final x = z.width / 2, base = 1150 * e, meio = Offset(x, base - 640 * e), cabeca = Offset(x, base - (966 - 328) * _Trono.k * e), topo = cabeca - Offset(0, 95 * e);
    if (!frente) {
      final acende = ((s - _Trono.bate) / .6).clamp(0.0, 1.0);
      if (acende > 0) {
        final forte = s > _Trono.coroa ? 1 + .8 * exp(-(s - _Trono.coroa) * 2) : 1.0;
        c.drawCircle(meio, 640 * e, Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [_roxo.withValues(alpha: min(1, .42 * acende * forte)), _roxo.withValues(alpha: .16 * acende), _roxo.withValues(alpha: 0)], stops: const [0, .5, 1]).createShader(Rect.fromCircle(center: meio, radius: 640 * e)));
        for (var i = 0; i < 14; i++) {
          final a = i * pi / 7 + s * .16, r = 660 * e, w = i.isEven ? .11 : .07, cor = i.isEven ? _ouro : _roxo;
          c.drawPath(
              Path()
                ..moveTo(meio.dx, meio.dy)
                ..lineTo(meio.dx + cos(a - w) * r, meio.dy + sin(a - w) * r)
                ..lineTo(meio.dx + cos(a + w) * r, meio.dy + sin(a + w) * r)
                ..close(),
              Paint()
                ..blendMode = BlendMode.plus
                ..shader = RadialGradient(colors: [cor.withValues(alpha: min(1, .34 * acende * forte)), cor.withValues(alpha: 0)], stops: const [.2, 1]).createShader(Rect.fromCircle(center: meio, radius: r)));
        }
      }
      // a sombra que cresce no chão avisa que vem algo do alto
      final q = _Trono.queda(s);
      if (q < 1 && s > .5) {
        final f = ((s - .5) / (_Trono.bate - .5)).clamp(0.0, 1.0);
        c.drawOval(Rect.fromCenter(center: Offset(x, base - 8 * e), width: 640 * f * e, height: 90 * f * e), Paint()..color = Colors.black.withValues(alpha: .35 * f));
      }
      return;
    }
    // a batida no chão: onda e poeira dourada
    final b = (s - _Trono.bate) / .7;
    if (b > 0 && b < 1) {
      final o = Curves.easeOutCubic.transform(b);
      c.drawOval(Rect.fromCenter(center: Offset(x, base), width: (420 + 760 * o) * e, height: (70 + 130 * o) * e), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26 * (1 - b) * e
        ..color = const Color(0xFFFFF0B8).withValues(alpha: 1 - b));
      for (var i = 0; i < 18; i++) {
        final g = Random(i * 17 + 3), lado = i.isEven ? -1 : 1, p = Offset(x + lado * (240 + 330 * g.nextDouble() * o) * e, base - (20 + 190 * g.nextDouble() * sin(b * pi)) * e);
        c.drawCircle(p, (16 + 30 * g.nextDouble()) * (.5 + .5 * o) * e, Paint()..color = const Color(0xFFFFDE91).withValues(alpha: .5 * (1 - b)));
      }
    }
    // o facho que traz os louros
    final luz = s < 2.6 ? 0.0 : (s < _Trono.coroa ? ((s - 2.6) / .4).clamp(0.0, 1.0) : (1 - (s - _Trono.coroa) / .5).clamp(0.0, 1.0));
    if (luz > 0) {
      final r = Rect.fromLTRB(x - 170 * e, topo.dy - 560 * e, x + 170 * e, topo.dy + 90 * e);
      c.drawPath(
          Path()
            ..moveTo(x - 60 * e, r.top)
            ..lineTo(x + 60 * e, r.top)
            ..lineTo(r.right, r.bottom)
            ..lineTo(r.left, r.bottom)
            ..close(),
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0x00FFE591), const Color(0xFFFFE591).withValues(alpha: .42 * luz), const Color(0x00FFE591)], stops: const [0, .7, 1]).createShader(r));
    }
    // o clarão e as estrelas quando ela encosta
    final k = (s - _Trono.coroa) / 1.0;
    if (k > 0 && k < 1) {
      final o = Curves.easeOutCubic.transform(k);
      c.drawCircle(topo, 330 * e, Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [const Color(0xFFFFF6CF).withValues(alpha: .8 * (1 - k)), const Color(0x00FFBC2A)]).createShader(Rect.fromCircle(center: topo, radius: 330 * e)));
      for (var i = 0; i < 16; i++) {
        final g = Random(i * 29 + 5), a = i * pi / 8 + g.nextDouble() * .3, d = (170 + 260 * g.nextDouble()) * o * e;
        pintaEstrela(c, topo + Offset(cos(a) * d, sin(a) * d), (22 + 26 * g.nextDouble()) * (1 - k) * e, Color.lerp(i % 3 == 0 ? _roxo : _ouro, Colors.white, .55)!.withValues(alpha: 1 - k));
      }
    }
    // o ouro faísca
    if (s > _Trono.senta) {
      for (final (i, (dx, dy, t)) in const [(-270.0, 860.0, 36.0), (262.0, 905.0, 44.0), (-300.0, 420.0, 40.0), (305.0, 400.0, 36.0), (-95.0, 1085.0, 34.0), (92.0, 1090.0, 40.0), (0.0, 205.0, 34.0), (-285.0, 110.0, 30.0)].indexed) {
        final b = max(0.0, sin(s * 2.3 + i * 2.1));
        pintaEstrela(c, Offset(x + dx * e, base - dy * e), t * e * (.4 + .6 * b), const Color(0xFFFFFBE2).withValues(alpha: b));
      }
    }
  }

  @override
  bool shouldRepaint(_LuzTrono o) => o.s != s || o.e != e;
}

/// A comemoração se mexendo sozinha, cabendo na caixa (o pedestal da Loja). [viva] = false: um quadro parado, para as miniaturas.
class ComemoracaoCapa extends StatefulWidget {
  const ComemoracaoCapa(this.tipo, {super.key, this.cfg, this.viva = false});
  final String tipo;
  final Map? cfg;
  final bool viva;

  @override
  State<ComemoracaoCapa> createState() => _ComemoracaoCapaState();
}

class _ComemoracaoCapaState extends State<ComemoracaoCapa> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(0);
  Ticker? _tk;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.viva && _tk == null && !MediaQuery.disableAnimationsOf(context)) _tk = createTicker((d) => _t.value = d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _tk?.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: FittedBox(
          alignment: Alignment.bottomCenter,
          child: Comemoracao(tipo: comemoracaoDe(widget.tipo), avatar: 'pg:${jsonEncode(personagemDe(widget.cfg))}', tempo: _t, escala: 1, parado: _tk == null),
        ),
      );
}

/// A comemoração em tela cheia, no palco da vitória, com o avatar da pessoa.
Future<void> verComemoracao(BuildContext context, {required String tipo, required String nome, Map? personagem}) => showGeneralDialog<void>(
      context: context,
      barrierColor: const Color(0xFF0F2970),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
      pageBuilder: (_, __, ___) => PreviaComemoracao(tipo: comemoracaoDe(tipo), nome: nome, avatar: 'pg:${jsonEncode(personagemDe(personagem))}'),
    );

class PreviaComemoracao extends StatefulWidget {
  const PreviaComemoracao({super.key, required this.tipo, required this.nome, required this.avatar});
  final String tipo, nome, avatar;
  @override
  State<PreviaComemoracao> createState() => _PreviaComemoracaoState();
}

class _PreviaComemoracaoState extends State<PreviaComemoracao> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(0);
  Ticker? _tk;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tk == null && !MediaQuery.disableAnimationsOf(context)) _tk = createTicker((d) => _t.value = d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _tk?.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0F2970),
        child: LayoutBuilder(builder: (_, z) {
          final w = z.maxWidth, h = z.maxHeight, r = min(w / 1189, h / 1900), e = 1.12 * r, chao = h * .5 + 600 * r, pes = Comemoracao.pes(e), t = Comemoracao.tamanho(e), pad = MediaQuery.paddingOf(context).top;
          return Stack(clipBehavior: Clip.hardEdge, children: [
            const Positioned.fill(child: Image(image: AssetImage('assets/resultado/palco.webp'), fit: BoxFit.cover, alignment: Alignment.topCenter)),
            Positioned(left: 0, right: 0, top: chao - 1240 * r, height: 1390 * r, child: RepaintBoundary(child: CustomPaint(painter: FestaResultado(_t, w / 1189, r, true)))),
            Positioned(left: w / 2 - 430 * r, top: chao - 103 * r, width: 860 * r, height: 325 * r, child: Image.asset('assets/resultado/podio_ouro.webp', fit: BoxFit.fill)),
            Positioned(left: w / 2 - pes.dx, top: chao - pes.dy, width: t.width, height: t.height, child: Comemoracao(tipo: widget.tipo, avatar: widget.avatar, tempo: _t, escala: e, parado: _tk == null, comSom: true)),
            Positioned(
              left: 24 * r,
              right: 24 * r,
              top: pad + 40 * r,
              child: Column(children: [
                Text('PRÉVIA DA COMEMORAÇÃO', textScaler: TextScaler.noScaling, style: barlow(44 * r, forte: true, cor: const Color(0xFFDCE7FF)).copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 6)])),
                SizedBox(height: 128 * r, child: FittedBox(child: LetraRelevo(widget.nome.toUpperCase(), tam: 118, u: r))),
              ]),
            ),
            Positioned(left: 60 * r, right: 60 * r, bottom: MediaQuery.paddingOf(context).bottom + 70 * r, child: Text('Os dois jogadores veem quando você vence', textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: barlow(48 * r, forte: true, cor: Colors.white).copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 8)]))),
            Positioned(right: 6, top: pad + 2, child: IconButton(key: const Key('previa_fechar'), tooltip: tr('Fechar'), onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded, size: 30, color: Colors.white))),
          ]);
        }),
      );
}
