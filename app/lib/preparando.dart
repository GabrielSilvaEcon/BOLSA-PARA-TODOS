import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'busca_cena.dart' show FaixaDica;
import 'cena_arte.dart';
import 'efeitos_home.dart' show Efeitos;
import 'pecas_ouro.dart' show barlow;
import 'perfil.dart' show imagemAvatar;
import 'personagem/aro_vip.dart' show ArteVip, temVip;
import 'portal.dart' show confrontoAtual, dicasCarregando;
import 'vs.dart' show SimboloVs;

const cenarioPreparando = AssetImage('assets/preparando/cenario.webp');

/// Preparando a partida: na arena, os holofotes montam o gráfico no telão enquanto o servidor sorteia o ativo. Medidas em pontos da tela
/// aprovada (1189 x 2576). Se passar de 6 s, explica que o servidor está acordando (o grátis dorme quando ninguém usa).
class PreparandoCena extends StatefulWidget {
  const PreparandoCena({super.key});

  @override
  State<PreparandoCena> createState() => _PreparandoCenaState();
}

class _PreparandoCenaState extends State<PreparandoCena> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(0);
  late final _relogio = createTicker((d) => _t.value = d.inMicroseconds / 1e6);
  final _primeira = Random().nextInt(dicasCarregando.length);

  /// O confronto que o portal acabou de mostrar (você x adversário): vale só para esta partida.
  final Map<String, dynamic>? _vs = confrontoAtual;
  late final Widget? _topo = _vs == null ? null : _Confronto(_vs);

  @override
  void initState() {
    super.initState();
    confrontoAtual = null;
    _relogio.start();
  }

  @override
  void dispose() {
    _relogio.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF070B1C),
        child: ValueListenableBuilder<double>(valueListenable: _t, builder: (_, t, __) => _cena(t, Efeitos.ligados(context) ? t : 3)),
      );

  /// [t] = segundos de espera; [s] = o tempo das animações (parado quando estão desligadas no aparelho).
  Widget _cena(double t, double s) {
    final demora = t > 6, pct = _pct(t), entra = Curves.easeOutCubic.transform((s / .45).clamp(0.0, 1.0)), dica = (_primeira + t ~/ 4) % dicasCarregando.length;
    return CenaArte(
      foco: 1600,
      fundo: const Image(image: cenarioPreparando, fit: BoxFit.fill, gaplessPlayback: true),
      filhos: (u) => [
        Positioned.fill(child: CustomPaint(painter: _Luzes(s, u))),
        if (_topo != null)
          Positioned(key: const Key('carregando_vs'), left: 0, top: (214 - 90 * (1 - entra)) * u, width: 1189 * u, height: 202 * u, child: Opacity(opacity: entra, child: FittedBox(fit: BoxFit.fill, child: SizedBox(width: 1189, height: 202, child: _topo)))),
        if (_topo != null) Positioned(left: (594 - 118) * u, top: (318 - 118 * SimboloVs.proporcao) * u, child: Transform.scale(scale: 1 + .03 * sin(s * 4), child: SimboloVs(largura: 236 * u, batida: (s / .9).clamp(0.0, 1.0)))),
        Positioned(
          left: 130 * u,
          top: 676 * u,
          width: 929 * u,
          height: 679 * u,
          child: Transform.scale(scaleY: .15 + .85 * entra, child: Opacity(opacity: entra, child: CustomPaint(key: const Key('carregando_candles'), painter: _Telao(s, u)))),
        ),
        Positioned(left: 150 * u, right: 150 * u, top: 1552 * u, height: 262 * u, child: Center(child: Semantics(label: 'Preparando a partida', child: ExcludeSemantics(child: LetraRelevo('PREPARANDO\nA PARTIDA', tam: 122, u: u, cores: letraPrata, altura: 1.03))))),
        Positioned(
          left: 100 * u,
          right: 100 * u,
          top: 1816 * u,
          height: 96 * u,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: FittedBox(
              key: ValueKey(demora),
              fit: BoxFit.scaleDown,
              child: Text(demora ? 'O servidor está acordando. Na primeira partida\ndo dia pode levar até 1 minuto.' : 'Sorteando um gráfico real da B3',
                  textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: barlow((demora ? 40 : 56) * u, cor: const Color(0xFFF0CF92)).copyWith(height: 1.1, shadows: [Shadow(color: const Color(0xCC000000), blurRadius: 8 * u, offset: Offset(0, 3 * u))])),
            ),
          ),
        ),
        Positioned(left: 88 * u, top: 1932 * u, width: 1013 * u, height: 110 * u, child: CustomPaint(painter: _Barra(pct / 100, s, u))),
        Positioned(
          left: (_ponta(pct / 100).clamp(200.0, 980.0) - 100) * u,
          width: 200 * u,
          top: 2040 * u,
          child: Center(child: Text('${pct.round()}%', key: const Key('carregando_pct'), textScaler: TextScaler.noScaling, style: barlow(58 * u, forte: true, cor: const Color(0xFFF0C66E)).copyWith(height: 1.1, shadows: [Shadow(color: const Color(0xCC000000), blurRadius: 6 * u)]))),
        ),
        Positioned(left: 292 * u, top: 2168 * u, width: 604 * u, height: 8 * u, child: CustomPaint(painter: _Trilho(pct < _mesa ? 0 : 1, u))),
        for (final (i, (x, nome, icone)) in const [(292.0, 'Adversário', Icons.check_rounded), (594.0, 'Gráfico', Icons.analytics_outlined), (896.0, 'Mesa', Icons.desktop_windows_rounded)].indexed)
          () {
            final feito = i == 0 || (i == 1 && pct >= _mesa), agora = !feito && (i == 1 || pct >= _mesa);
            final cor = feito ? const Color(0xFF4FCB66) : (agora ? const Color(0xFFFFD36B) : const Color(0xFF63708F));
            return Positioned(
              left: (x - 150) * u,
              top: 2114 * u,
              width: 300 * u,
              child: Column(children: [
                Container(
                  width: 112 * u,
                  height: 112 * u,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF1A2340),
                    border: Border.all(color: cor, width: 6 * u),
                    boxShadow: [if (agora) BoxShadow(color: const Color(0xFFFFB52E).withValues(alpha: .45 + .25 * sin(s * 4)), blurRadius: 30 * u, spreadRadius: 2 * u)],
                  ),
                  child: Icon(feito ? Icons.check_rounded : icone, size: (feito ? 86 : 64) * u, color: cor),
                ),
                SizedBox(height: 10 * u),
                Text(i == 0 && _vs == null ? 'Conexão' : nome, textScaler: TextScaler.noScaling, style: barlow(44 * u, forte: true, cor: cor)),
              ]),
            );
          }(),
        Positioned(left: 64 * u, right: 64 * u, top: 2352 * u, child: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: FaixaDica(key: ValueKey('dica$dica'), u: u, texto: dicasCarregando[dica]))),
      ],
    );
  }

  static const _mesa = 80;

  /// Porcentagem do carregamento: anda rápido no começo e vai devagar até 95% (o servidor não diz quanto falta; some quando chega).
  static double _pct(double t) => (95 * (1 - exp(-t / (t > 6 ? 12 : 2.5) - (t > 6 ? 1.9 : 0)))).clamp(1.0, 95.0);
}

/// Onde está a ponta da luz verde, em pontos da arte.
double _ponta(double p) => 140 + 910 * p;

/// Você x adversário no alto: rosto, faixa com o nome, e a borda do Passe para quem tem. Desenhado em 1189 x 202.
class _Confronto extends StatelessWidget {
  const _Confronto(this.c);
  final Map<String, dynamic> c;

  @override
  Widget build(BuildContext context) {
    final voce = (c['voce'] as Map?) ?? const {}, adv = ((c['adversarios'] as List?)?.whereType<Map>().firstOrNull) ?? const {};
    return Stack(clipBehavior: Clip.none, children: [
      for (final (j, azul) in [(voce, true), (adv, false)]) ...[
        Positioned(
          left: azul ? 200 : 594,
          top: 52,
          width: 395,
          height: 100,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: const Border.symmetric(horizontal: BorderSide(color: Color(0xFFE0B25E), width: 5)),
              gradient: LinearGradient(begin: azul ? Alignment.centerLeft : Alignment.centerRight, end: azul ? Alignment.centerRight : Alignment.centerLeft, colors: azul ? const [Color(0xFF1C4A9C), Color(0xFF1D5DBB), Color(0xFF17407F)] : const [Color(0xFF8E1C28), Color(0xFFB3252F), Color(0xFF7D1723)]),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(azul ? 66 : 112, 4, azul ? 112 : 66, 8),
              child: FittedBox(fit: BoxFit.scaleDown, alignment: azul ? Alignment.centerLeft : Alignment.centerRight, child: Text('${j['nome'] ?? ''}', maxLines: 1, textScaler: TextScaler.noScaling, style: barlow(50, forte: true))),
            ),
          ),
        ),
        Positioned(
          left: (azul ? 152 : 1037) - 94,
          top: 7,
          width: 188,
          height: 188,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: azul ? const Color(0xFF1B56B8) : const Color(0xFFB3202F), boxShadow: [BoxShadow(color: azul ? const Color(0xAA2F8BFF) : const Color(0xAAFF3344), blurRadius: 30, spreadRadius: 4)]),
              child: const SizedBox.expand(),
            ),
            ClipOval(child: SizedBox.square(dimension: 168, child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox.square(dimension: 168, child: imagemAvatar(j['avatar_img']))))),
            if (temVip(j['avatar_img']))
              const OverflowBox(maxWidth: 230, maxHeight: 230, child: ArteVip(lado: 230))
            else
              const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.fromBorderSide(BorderSide(color: Color(0xFFE3B667), width: 11))), child: SizedBox.expand()),
          ]),
        ),
      ],
    ]);
  }
}

/// Os holofotes do chão pulsando, os fachos com poeira e os flashes da plateia.
class _Luzes extends CustomPainter {
  const _Luzes(this.s, this.u);
  final double s, u;

  @override
  void paint(Canvas c, Size z) {
    Offset o(double x, double y) => Offset(x * u, y * u);
    const azul = Color(0xFF7CD0FF), verm = Color(0xFFFF8088);
    for (final (i, (x, y, dx, r, cor)) in const [(95.0, 1597.0, 210.0, 44.0, azul), (330.0, 1552.0, 90.0, 30.0, azul), (858.0, 1552.0, -90.0, 30.0, verm), (1090.0, 1597.0, -210.0, 44.0, verm)].indexed) {
      final p = .55 + .45 * sin(s * 2.6 + i * 1.4), q = o(x, y);
      c.drawCircle(q, r * 2.6 * u, Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: .55 * p), cor.withValues(alpha: .4 * p), cor.withValues(alpha: 0)], stops: const [0, .35, 1]).createShader(Rect.fromCircle(center: q, radius: r * 2.6 * u)));
      final topo = o(x + dx + 26 * sin(s * .9 + i), 1130), l = r * u;
      c.drawPath(
          Path()..addPolygon([q + Offset(-l * .8, 0), topo + Offset(-l * 3.4, 0), topo + Offset(l * 3.4, 0), q + Offset(l * .8, 0)], true),
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * u)
            ..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [cor.withValues(alpha: .22 * p), cor.withValues(alpha: 0)]).createShader(Rect.fromLTRB(0, topo.dy, z.width, q.dy)));
    }
    final g = Random(3);
    for (var i = 0; i < 30; i++) {
      final x = g.nextDouble() * 1189, y = 840 + g.nextDouble() * 600, b = sin(s * (1.2 + 2 * g.nextDouble()) + i * 2.3);
      if (b > .72) pintaEstrela(c, o(x, y), 15 * u * (b - .72) / .28, Color.lerp(x < 594 ? azul : verm, Colors.white, .6)!);
    }
    for (var i = 0; i < 26; i++) {
      final f = (s * (.05 + .06 * g.nextDouble()) + g.nextDouble()) % 1.0, x = 1189 * g.nextDouble() + 20 * sin(s + i), y = 1620 - 900 * f;
      c.drawCircle(o(x, y), (2 + 2.5 * g.nextDouble()) * u, Paint()..color = (x < 594 ? azul : verm).withValues(alpha: .6 * sin(pi * f)));
    }
  }

  @override
  bool shouldRepaint(_Luzes o) => o.s != s || o.u != u;
}

/// O telão: a moldura dourada recortada com o fio azul e vermelho, e o gráfico sendo montado bloco a bloco. O da frente ainda é pó de luz;
/// quando fecha, vira sólido e o gráfico anda para a esquerda.
class _Telao extends CustomPainter {
  const _Telao(this.s, this.u);
  final double s, u;

  // (ponta de cima, corpo de cima, corpo de baixo, ponta de baixo) a partir do alto do telão; os que caem têm a primeira medida negativa
  static final _blocos = () {
    final l = [
      (471.0, 496.0, 572.0, 598.0), (402.0, 423.0, 499.0, 527.0), (-369.0, 422.0, 462.0, 492.0), (-445.0, 463.0, 530.0, 566.0), (455.0, 476.0, 530.0, 555.0), (412.0, 455.0, 478.0, 498.0), (-434.0, 457.0, 507.0, 532.0),
      (454.0, 483.0, 508.0, 538.0), (409.0, 429.0, 485.0, 510.0), (334.0, 374.0, 430.0, 452.0), (302.0, 350.0, 375.0, 418.0), (237.0, 265.0, 349.0, 379.0), (194.0, 224.0, 266.0, 290.0), (149.0, 209.0, 225.0, 265.0),
      (-190.0, 213.0, 300.0, 328.0), (-271.0, 300.0, 351.0, 392.0), (232.0, 324.0, 352.0, 420.0), (182.0, 284.0, 324.0, 390.0), (114.0, 239.0, 286.0, 398.0), (114.0, 219.0, 242.0, 344.0), (136.0, 185.0, 222.0, 274.0), (67.0, 110.0, 187.0, 237.0), //
    ];
    final g = Random(12);
    var y = l.last.$2;
    for (var i = 0; i < 400; i++) {
      final alvo = 330 + 170 * sin(i * .31) + 70 * sin(i * .83), novo = (y + (alvo - y) * .4 + (g.nextDouble() - .5) * 90).clamp(120.0, 560.0), a = min(y, novo), b = max(max(y, novo), a + 10), p = a - 12 - 34 * g.nextDouble();
      l.add((novo < y ? p : -p, a, b, b + 12 + 34 * g.nextDouble()));
      y = novo;
    }
    return l;
  }();

  Path _forma(double k) {
    // recuo de k pontos para dentro, no mesmo desenho
    const p = [(36.0, 0.0), (268.0, 0.0), (284.0, 27.0), (646.0, 27.0), (670.0, 0.0), (896.0, 0.0), (929.0, 34.0), (929.0, 210.0), (904.0, 236.0), (904.0, 442.0), (929.0, 467.0), (929.0, 646.0), (896.0, 679.0), (670.0, 679.0), (646.0, 654.0), (284.0, 654.0), (268.0, 679.0), (36.0, 679.0), (0.0, 646.0), (0.0, 467.0), (25.0, 442.0), (25.0, 236.0), (0.0, 210.0), (0.0, 34.0)];
    return Path()..addPolygon([for (final (x, y) in p) Offset((464.5 + (x - 464.5) * (1 - k / 464.5)) * u, (339.5 + (y - 339.5) * (1 - k / 339.5)) * u)], true);
  }

  @override
  void paint(Canvas c, Size z) {
    final r = Offset.zero & z, fora = _forma(0), dentro = _forma(24);
    const lados = LinearGradient(colors: [Color(0xFF3FC3FF), Color(0xFF4F8CFF), Color(0xFFFF5A6E), Color(0xFFFF4450)], stops: [0, .42, .58, 1]);
    c.drawPath(dentro, Paint()..color = const Color(0x6B0A1230));
    c.drawPath(dentro, Paint()..shader = const LinearGradient(colors: [Color(0x4D2A9BFF), Color(0x14203060), Color(0x14402040), Color(0x4DFF3344)], stops: [0, .4, .6, 1]).createShader(r));
    c.save();
    c.clipPath(dentro);
    for (var y = 30.0; y < 660; y += 9) {
      c.drawRect(Rect.fromLTWH(0, y * u, z.width, 1.6 * u), Paint()..color = const Color(0x0DFFFFFF));
    }
    final linha = 40 + (s * 150) % 640; // a varredura
    c.drawRect(Rect.fromLTWH(0, linha * u, z.width, 60 * u), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x008FE3FF), Color(0x1F8FE3FF)]).createShader(Rect.fromLTWH(0, linha * u, z.width, 60 * u)));
    // começa com 10 fechados, corre até 16 e segue num passo calmo
    final cabeca = s < 1.2 ? 10 + 5 * s : 16 + (s - 1.2) * 1.9, anda = max(0.0, cabeca - 16);
    for (var i = max(0, anda.floor() - 1); i < cabeca + 6; i++) {
      final x = 71 + (i - anda) * 36.1, f = (cabeca - i).clamp(0.0, 1.0), pontas = ((x - 30) / 40).clamp(0.0, 1.0) * ((900 - x) / 30).clamp(0.0, 1.0);
      if (pontas <= 0) continue;
      final (a0, b, d, e) = _blocos[i % _blocos.length];
      final a = a0.abs(), sobe = a0 > 0;
      final cor = sobe ? const Color(0xFF4CCB6B) : const Color(0xFFEB4F47), corpo = Rect.fromLTRB((x - 12) * u, b * u, (x + 12) * u, d * u);
      if (f > 0) {
        final p = Paint()..color = cor.withValues(alpha: f * pontas);
        if (f < 1) {
          c.drawRect(corpo.inflate(8 * u), Paint()
            ..color = const Color(0xFF9FF7E8).withValues(alpha: .7 * sin(pi * f) * pontas)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * u));
        }
        c.drawRect(Rect.fromLTRB((x - 1.8) * u, a * u, (x + 1.8) * u, e * u), p);
        c.drawRect(corpo, p);
        c.drawRect(corpo.deflate(3 * u), Paint()..color = Color.lerp(cor, Colors.white, .16)!.withValues(alpha: f * pontas * .7));
      }
      if (f < 1) {
        // ainda é pó: contorno pontilhado, haste em pontos e partículas chegando
        final forca = (1 - f) * pontas * (1 - (i - cabeca).clamp(0, 6) / 9), ponto = Paint()..color = const Color(0xFF7FF0E2).withValues(alpha: forca), g = Random(i * 7 + 1), enche = 1 - ((i - cabeca) / 3).clamp(0.0, 1.0);
        if (enche > 0) c.drawRect(corpo, Paint()..color = const Color(0xFF7FF0E2).withValues(alpha: .55 * enche * forca));
        for (var y = a; y < e; y += 9) {
          if (y < b || y > d) c.drawRect(Rect.fromLTWH((x - 1.5) * u, y * u, 3 * u, 5 * u), ponto);
        }
        for (var y = b; y <= d; y += 7) {
          c.drawRect(Rect.fromLTWH((x - 13) * u, y * u, 3 * u, 3.6 * u), ponto);
          c.drawRect(Rect.fromLTWH((x + 10) * u, y * u, 3 * u, 3.6 * u), ponto);
        }
        for (var k = -13.0; k <= 11; k += 7) {
          c.drawRect(Rect.fromLTWH((x + k) * u, b * u, 3.6 * u, 3 * u), ponto);
          c.drawRect(Rect.fromLTWH((x + k) * u, d * u, 3.6 * u, 3 * u), ponto);
        }
        for (var k = 0; k < 7; k++) {
          final v = (s * (.5 + g.nextDouble() * .6) + g.nextDouble()) % 1.0, ang = g.nextDouble() * 2 * pi, dist = (1 - v) * (46 + 50 * g.nextDouble());
          c.drawCircle(Offset((x + cos(ang) * dist) * u, ((b + d) / 2 + sin(ang) * dist * 1.8) * u), (1.6 + 1.8 * g.nextDouble()) * u, Paint()..color = const Color(0xFF9FF7EA).withValues(alpha: forca * sin(pi * v)));
        }
      }
    }
    c.restore();
    // o fio de luz, a moldura dourada e os contornos
    final pulsa = .75 + .25 * sin(s * 3);
    Paint traco(double l, {Shader? sh, Color? cor, double borra = 0}) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l * u
      ..strokeJoin = StrokeJoin.miter
      ..shader = sh
      ..color = cor ?? Colors.black
      ..maskFilter = borra > 0 ? MaskFilter.blur(BlurStyle.normal, borra * u) : null;
    c.drawPath(_forma(28), traco(16, sh: lados.createShader(r), cor: Colors.black.withValues(alpha: .55 * pulsa), borra: 10));
    c.drawPath(_forma(28), traco(4.5, sh: lados.createShader(r)));
    c.drawPath(_forma(12), traco(28, cor: const Color(0xFF3A2412)));
    c.drawPath(_forma(12), traco(21, sh: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF4D08A), Color(0xFFC08B43), Color(0xFFE8BC6E), Color(0xFFA9742F)]).createShader(r)));
    c.drawPath(_forma(6), traco(3, cor: const Color(0x99FFF0C4)));
    for (final (a, b) in const [((290.0, 10.0), (640.0, 10.0)), ((290.0, 669.0), (640.0, 669.0)), ((6.0, 246.0), (6.0, 432.0)), ((923.0, 246.0), (923.0, 432.0))]) {
      final p = Offset(a.$1 * u, a.$2 * u), q = Offset(b.$1 * u, b.$2 * u);
      c.drawLine(p, q, traco(12, sh: lados.createShader(r), cor: Colors.black.withValues(alpha: .6 * pulsa), borra: 6));
      c.drawLine(p, q, traco(4, sh: lados.createShader(r)));
    }
    c.drawPath(fora, traco(2, cor: const Color(0x662A1608)));
  }

  @override
  bool shouldRepaint(_Telao o) => o.s != s || o.u != u;
}

/// A barra de carregamento: moldura dourada com as pontas em flecha, a luz verde e o brilho na frente dela.
class _Barra extends CustomPainter {
  const _Barra(this.p, this.s, this.u);
  final double p, s, u;

  @override
  void paint(Canvas c, Size z) {
    Path flecha(double k) {
      final m = z.height / 2, w = z.width;
      return Path()..addPolygon([Offset(k * 1.5, m), Offset(44 * u + k, 14 * u + k), Offset(w - 44 * u - k, 14 * u + k), Offset(w - k * 1.5, m), Offset(w - 44 * u - k, z.height - 14 * u - k), Offset(44 * u + k, z.height - 14 * u - k)], true);
    }

    final r = Offset.zero & z;
    const ouro = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8DA94), Color(0xFFCF9A4C), Color(0xFF9C6A2B)]);
    c.drawPath(flecha(-4 * u), Paint()..color = const Color(0xFF2A190B));
    c.drawPath(flecha(0), Paint()..shader = ouro.createShader(r));
    final dentro = flecha(13 * u);
    c.drawPath(flecha(10 * u), Paint()..color = const Color(0xFF2A190B));
    c.drawPath(dentro, Paint()..color = const Color(0xFF1E2030));
    final x = (_ponta(p) - 88) * u, y = z.height / 2;
    c.save();
    c.clipPath(dentro);
    final cheio = Rect.fromLTRB(0, 0, x, z.height);
    c.drawRect(cheio, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8CF08A), Color(0xFF45BD4B), Color(0xFF2C8F36)], stops: [.2, .52, .85]).createShader(r));
    c.drawRect(Rect.fromLTRB(0, z.height * .27, x, z.height * .42), Paint()..color = const Color(0x40FFFFFF));
    final v = (s * .55) % 1.0 * (x + 260 * u) - 260 * u; // um brilho corre por dentro
    c.drawRect(Rect.fromLTWH(v, 0, min(260 * u, max(0, x - v)), z.height), Paint()..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x55FFFFFF), Color(0x00FFFFFF)]).createShader(Rect.fromLTWH(v, 0, 260 * u, z.height)));
    c.restore();
    for (final l in [false, true]) {
      c.save();
      c.translate(l ? z.width : 0, y);
      c.scale(l ? -1 : 1, 1);
      final aba = Path()..addPolygon([Offset(0, 0), Offset(34 * u, -50 * u), Offset(74 * u, -50 * u), Offset(40 * u, 0), Offset(74 * u, 50 * u), Offset(34 * u, 50 * u)], true);
      c.drawPath(aba, Paint()..shader = ouro.createShader(Rect.fromLTWH(0, -50 * u, 74 * u, 100 * u)));
      Paint t(double w, Color cor) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * u
        ..color = cor;
      c.drawPath(aba, t(4, const Color(0xFF3A2412)));
      c.drawPath(Path()..addPolygon([Offset(48 * u, -36 * u), Offset(22 * u, 0), Offset(48 * u, 36 * u)], false), t(5, const Color(0xFF6B4519)));
      c.restore();
    }
    final q = Offset(x, y), raio = (58 + 7 * sin(s * 7)) * u;
    c.drawCircle(q, raio, Paint()
      ..blendMode = BlendMode.plus
      ..shader = const RadialGradient(colors: [Color(0xFFFFFFFF), Color(0xAA8CFF7A), Color(0x0050FF50)], stops: [.05, .3, 1]).createShader(Rect.fromCircle(center: q, radius: raio)));
    pintaEstrela(c, q, raio * .9, const Color(0xCCE9FFDC));
  }

  @override
  bool shouldRepaint(_Barra o) => o.p != p || o.s != s || o.u != u;
}

/// A linha que liga as três etapas: verde até onde já foi.
class _Trilho extends CustomPainter {
  const _Trilho(this.feitas, this.u);
  final int feitas;
  final double u;

  @override
  void paint(Canvas c, Size z) {
    for (final i in [0, 1]) {
      final a = z.width / 2 * i + 56 * u, b = z.width / 2 * (i + 1) - 56 * u;
      c.drawRect(Rect.fromLTRB(a, 1 * u, b, 6 * u), Paint()..color = i <= feitas ? const Color(0xFF4FCB66) : const Color(0xFF4A5878));
    }
  }

  @override
  bool shouldRepaint(_Trilho o) => o.feitas != feitas || o.u != u;
}
