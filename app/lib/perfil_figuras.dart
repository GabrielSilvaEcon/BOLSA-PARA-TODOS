import 'package:flutter/material.dart' hide Semantics;

import 'idioma/pecas.dart';

import 'personagem/aro_vip.dart';
import 'perfil_pecas.dart';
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

/// O rosto no medalhão, com o aro enchendo de azul até [pct] do XP, ou com a borda do Passe Premium no lugar do aro.
/// `u` é a medida em que o medalhão tem raio 240. [rosto] troca o desenho do rosto (438 x 438 em `u`).
class RostoMedalhao extends StatelessWidget {
  const RostoMedalhao({super.key, required this.personagem, required this.pct, required this.u, this.rosto});
  final Object? personagem;
  final double pct, u;
  final Widget? rosto;

  @override
  Widget build(BuildContext context) {
    final cfg = personagemDe(personagem), fundo = fundoDe(cfg);
    return AroVip(
      de: cfg,
      furo: .92,
      child: SizedBox.square(
        dimension: 480 * u,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: temVip(cfg) ? 0 : pct),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (_, v, rosto) => CustomPaint(painter: Medalhao(u, v, fundo: fundo), child: rosto),
          child: Center(
            child: ClipOval(child: SizedBox.square(dimension: 438 * u, child: rosto ?? OverflowBox(maxWidth: 452 * u, maxHeight: 452 * u, child: PersonagemFigura(cfg: cfg, tamanho: 452 * u, cabe: true)))),
          ),
        ),
      ),
    );
  }
}

/// O rosto solto na frente do cenário do perfil, sem círculo, um pouco maior que no medalhão. Quem tem o Passe Premium continua com a borda dele.
/// `u` como no [RostoMedalhao]: o quadro tem 480.
class RostoSolto extends StatelessWidget {
  const RostoSolto({super.key, required this.personagem, required this.u});
  final Object? personagem;
  final double u;

  @override
  Widget build(BuildContext context) {
    final cfg = personagemDe(personagem), lado = (temVip(cfg) ? 420 : 510) * u;
    return AroVip(
      de: cfg,
      furo: .92,
      child: SizedBox.square(dimension: 480 * u, child: OverflowBox(minWidth: 0, minHeight: 0, maxWidth: lado, maxHeight: lado, child: PersonagemFigura(cfg: cfg, tamanho: lado, cabe: true))),
    );
  }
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
            ? const ColoredBox(color: Color(0xFF365590), child: SizedBox.expand())
            : Row(children: [
                if (v > 0) parte(v, perfilVerde),
                if (v > 0 && x > 0) SizedBox(width: 5 * u),
                if (x > 0) parte(x, perfilVermelho),
              ]),
      ),
    );
  }
}

/// Níveis das medalhas de batalha: quantos já foram e quantos existem.
(int, int) contarConquistas(List<Map> medalhas) {
  var ok = 0, total = 0;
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
        if (n == 'ouro') Container(width: 116 * u, height: 116 * u, decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x66F7B334), blurRadius: 20 * u)])),
        n == null || colorida ? img : ColorFiltered(colorFilter: ColorFilter.matrix([r, 0, 0, 0, 0, 0, g, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]), child: img),
      ]),
    );
  }
}
