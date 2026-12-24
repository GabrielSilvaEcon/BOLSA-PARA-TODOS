import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'personagem/aro_vip.dart';
import 'perfil_pecas.dart';
import 'personagem/editor_pecas.dart' show DiscoRosto;
import 'personagem/personagem.dart';

/// O que o Meu Perfil e o perfil de outro jogador têm em comum: o rosto no medalhão, a barra de vitórias e as medalhas.

String milhar(num v) {
  final s = v.abs().round().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// O rosto dentro do medalhão dourado, com o arco do XP enchendo até [pct]. `u` é a medida em que o medalhão tem raio 240.
class RostoMedalhao extends StatelessWidget {
  const RostoMedalhao({super.key, required this.personagem, required this.pct, required this.u});
  final Object? personagem;
  final double pct, u;

  @override
  Widget build(BuildContext context) {
    final cfg = personagemDe(personagem), fundo = fundoDe(cfg);
    if (temVip(cfg)) return _RostoVip(cfg: cfg, pct: pct, u: u);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: pct),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeOutCubic,
      builder: (_, v, rosto) => CustomPaint(painter: Medalhao(u, v), child: fundo == null ? rosto : CustomPaint(painter: DiscoRosto(u * 171 / 194, fundo), child: rosto)),
      child: Center(
        child: ClipOval(child: SizedBox.square(dimension: 344 * u, child: OverflowBox(maxWidth: 366 * u, maxHeight: 366 * u, child: PersonagemFigura(cfg: cfg, tamanho: 366 * u)))),
      ),
    );
  }
}

/// O medalhão de quem tem o Passe Premium: a borda exclusiva no lugar do aro dourado, com o arco do XP por dentro dela.
class _RostoVip extends StatelessWidget {
  const _RostoVip({required this.cfg, required this.pct, required this.u});
  final Map<String, String> cfg;
  final double pct, u;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        SizedBox.square(
          dimension: 304 * u,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutCubic,
            builder: (_, v, rosto) => CustomPaint(painter: _FundoVip(u, v, fundoDe(cfg) ?? const [Color(0xFFF2D57E), Color(0xFFDDB45C), Color(0xFFB98A3C)]), child: rosto),
            child: Center(
              child: ClipOval(child: SizedBox.square(dimension: 266 * u, child: OverflowBox(maxWidth: 292 * u, maxHeight: 292 * u, child: PersonagemFigura(cfg: cfg, tamanho: 292 * u)))),
            ),
          ),
        ),
        Positioned.fill(child: OverflowBox(maxWidth: 582 * u, maxHeight: 582 * u, child: IgnorePointer(child: ArteVip(lado: 582 * u)))),
      ]);
}

class _FundoVip extends CustomPainter {
  _FundoVip(this.u, this.pct, this.fundo);
  final double u, pct;
  final List<Color> fundo;

  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), arco = Rect.fromCircle(center: o, radius: 142 * u);
    c.drawCircle(o, 152 * u, Paint()..color = const Color(0xFF122745));
    c.drawCircle(o, 133 * u, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundo).createShader(arco));
    if (pct <= 0) return;
    c.drawArc(
        arco,
        -math.pi / 2,
        pct.clamp(.004, 1.0) * 2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13 * u
          ..strokeCap = StrokeCap.round
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8CEBFF), Color(0xFF63BFF7), Color(0xFF3C80E6)]).createShader(arco));
  }

  @override
  bool shouldRepaint(_FundoVip o) => o.pct != pct || o.u != u;
}

/// Vitórias em verde e derrotas em vermelho, na proporção.
class BarraVitorias extends StatelessWidget {
  const BarraVitorias({super.key, required this.v, required this.x, required this.u});
  final int v, x;
  final double u;

  @override
  Widget build(BuildContext context) {
    Widget parte(int n, Color cor) => Expanded(flex: n, child: DecoratedBox(decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(10 * u)), child: const SizedBox.expand()));
    return ClipRRect(
      borderRadius: BorderRadius.circular(10 * u),
      child: SizedBox(
        height: 20 * u,
        child: v + x == 0
            ? const ColoredBox(color: Color(0xFF2B4664), child: SizedBox.expand())
            : Row(children: [
                if (v > 0) parte(v, perfilVerde),
                if (v > 0 && x > 0) SizedBox(width: 5 * u),
                if (x > 0) parte(x, perfilVermelho),
              ]),
      ),
    );
  }
}

/// Conquistas do Aprender + níveis das medalhas de batalha: quantas já foram e quantas existem.
(int, int) contarConquistas(Map aprender, List<Map> medalhas) {
  var ok = (aprender['ok'] as num?)?.toInt() ?? 0, total = (aprender['total'] as num?)?.toInt() ?? 0;
  for (final m in medalhas) {
    ok += (m['feitos'] as num?)?.toInt() ?? 0;
    total += (m['total'] as num?)?.toInt() ?? 0;
  }
  return (ok, total);
}

/// Medalha de batalha -> desenho prateado (o app pinta de bronze ou ouro).
const _arteMedalha = {'vitorias': 'trofeu', 'partidas': 'espadas', 'sequencia': 'chama', 'liga': 'escudo', 'dias': 'calendario'};

/// Quanto de vermelho, verde e azul o desenho prateado ganha em cada nível (medido nas medalhas da arte).
const _cor = {'bronze': (1.16, .74, .54), 'prata': (.93, 1.0, 1.1), 'ouro': (1.3, .99, .47)};

class MedalhaBatalha extends StatelessWidget {
  const MedalhaBatalha(this.m, {super.key, required this.alt});
  final Map m;
  final double alt;

  @override
  Widget build(BuildContext context) {
    final n = m['nivel'], u = alt / 142;
    final arte = n == null ? 'trancada' : _arteMedalha[m['id']] ?? 'trofeu', colorida = arte == 'chama' && n == 'ouro'; // a chama de ouro tem arte própria
    final (r, g, b) = _cor[n] ?? (1.0, 1.0, 1.0);
    final img = Image.asset('assets/perfil/medalha_$arte${colorida ? '_ouro' : ''}.webp', height: alt, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    return Semantics(
      label: '${m['nome']}: ${n ?? 'ainda não conquistada'}',
      child: Stack(alignment: Alignment.topCenter, children: [
        if (n == 'ouro') Container(width: 116 * u, height: 116 * u, decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x66F2B84B), blurRadius: 20 * u)])),
        n == null || colorida ? img : ColorFiltered(colorFilter: ColorFilter.matrix([r, 0, 0, 0, 0, 0, g, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]), child: img),
      ]),
    );
  }
}
