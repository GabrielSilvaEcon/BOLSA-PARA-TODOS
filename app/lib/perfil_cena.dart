import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'cabecalho.dart' show FaixaCenario;
import 'corpo_inteiro.dart' show CorpoDanca, posesDanca;
import 'idioma/pecas.dart';
import 'perfil_pecas.dart';
import 'personagem/cenario.dart';
import 'personagem/editor_pecas.dart' show FundoPalco;
import 'personagem/personagem.dart' show personagemDe;
import 'toque.dart';

/// A cena do perfil (o meu e o dos outros): o personagem de corpo inteiro no meio do cenário dele, onde toda arte tem o espaço livre (os desenhos
/// ficam nos lados). Nome em cima, no céu; o clã aos pés dele; nível no canto de baixo.
/// Medidas na largura 1125; [alt] é a altura da cena nessa régua.
class CenaPerfil extends StatelessWidget {
  const CenaPerfil({super.key, required this.u, required this.alt, required this.personagem, required this.nivel, required this.nome, required this.usuario, this.cla = '', this.hoje = false, this.abaixo, this.aoTocar, this.extras = const []});
  final double u, alt;
  final Object? personagem, nivel;
  final String nome;

  /// O nome do clã, na faixa aos pés do personagem; vazio = sem faixa.
  final String cla;
  final Widget usuario;

  /// Jogou hoje: a bolinha verde ao lado do nível.
  final bool hoje;

  /// O que vai embaixo do nível (a barra de XP do meu perfil).
  final Widget? abaixo;
  final VoidCallback? aoTocar;
  final List<Widget> extras;

  static const _meio = 1125 / 2;

  /// Quanto a cabeça passa por cima da arte da pose, em pontos dela: o personagem encolhe o bastante para o nome nunca cobrir o que ele usa.
  static const _altas = {'liga_baleia': 235.0, 'liga_espada': 213.0, 'liga_orca': 182.0, 'liga_tubarao': 162.0, 'liga_atum': 130.0, 'liga_sardinha': 120.0};

  @override
  Widget build(BuildContext context) {
    const pose = 1;
    final cfg = personagemDe(personagem);
    final p = posesDanca[pose], chao = alt - 84, acima = _altas[cfg['chapeu']] ?? 70.0;
    final k = math.min((chao - 150) / (p.pes.dy + acima), 780 / p.alt); // k: pontos da tela por ponto da pose
    final esq = _meio - p.pes.dx * k, topo = chao - p.pes.dy * k;
    final boneco = CorpoDanca(pose, avatar: 'pg:${jsonEncode(cfg)}');
    Widget linha(double h, Widget w) => SizedBox(height: h * u, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: w)));
    return FaixaCenario(
      v: u,
      curva: 56,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CenarioPerfil(cfg['cenario']!, key: const Key('perfil_banner'), alinhamento: Alignment.bottomCenter, desenho: (calmo) => FundoPalco(u, calmo: calmo))),
        // escurece só o alto, atrás do nome, para ler em qualquer cenário
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 240 * u,
          child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xD9071A45), Color(0x99071A45), Color(0x00071A45)], stops: [0, .55, 1]))),
        ),
        // a sombra no chão
        Positioned(
          left: (_meio - 170) * u,
          top: (chao - 22) * u,
          width: 340 * u,
          height: 30 * u,
          child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.all(Radius.elliptical(170 * u, 15 * u)), color: const Color(0x80030A1C), boxShadow: [BoxShadow(color: const Color(0x99030A1C), blurRadius: 22 * u, spreadRadius: 6 * u)])),
        ),
        Positioned(
          left: esq * u,
          top: topo * u,
          width: p.larg * k * u,
          height: p.alt * k * u,
          child: aoTocar == null ? boneco : Toque(key: const Key('perfil_avatar'), behavior: HitTestBehavior.opaque, onTap: aoTocar, child: Semantics(button: true, label: 'Editar avatar', child: boneco)),
        ),
        Positioned(
          left: 60 * u,
          right: 60 * u,
          top: 18 * u,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            linha(84, TextoContorno(nome, tam: 68 * u)),
            SizedBox(key: const Key('perfil_arroba'), child: linha(44, usuario)),
          ]),
        ),
        if (cla.isNotEmpty) Positioned(key: const Key('perfil_cla_nome'), left: 350 * u, right: 350 * u, bottom: 16 * u, child: linha(52, FaixaTitulo(cla.toUpperCase(), u: u))),
        Positioned(
          left: 46 * u,
          bottom: 84 * u,
          width: 310 * u,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              PlacaPerfil(u: u, larg: 210, alt: 56, child: Text('NÍVEL ${nivel ?? '—'}', key: const Key('perfil_nivel'), style: rubik(31 * u, p: FontWeight.w600, cor: const Color(0xFFF6DC93)))),
              if (hoje)
                Padding(
                  padding: EdgeInsets.only(left: 14 * u),
                  child: Semantics(
                    label: 'Jogou hoje',
                    child: Container(
                      key: const Key('pj_hoje'),
                      width: 34 * u,
                      height: 34 * u,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE4B043), width: 4 * u), gradient: const RadialGradient(center: Alignment(-.2, -.3), colors: [Color(0xFF49E06C), Color(0xFF22B045)])),
                    ),
                  ),
                ),
            ]),
            if (abaixo != null) ...[SizedBox(height: 12 * u), abaixo!],
          ]),
        ),
        ...extras,
      ]),
    );
  }
}

/// Placa azul-noite de pontas chanfradas e borda dourada (o nível e o nome do quadro).
class PlacaPerfil extends StatelessWidget {
  const PlacaPerfil({required this.u, required this.larg, required this.alt, required this.child});
  final double u, larg, alt;
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorPlaca(u),
        child: SizedBox(width: larg * u, height: alt * u, child: Padding(padding: EdgeInsets.symmetric(horizontal: alt * .5 * u), child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)))),
      );
}

class _PintorPlaca extends CustomPainter {
  const _PintorPlaca(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final k = s.height * .42, a = Offset.zero & s;
    final p = Path()
      ..moveTo(k, 0)
      ..lineTo(s.width - k, 0)
      ..lineTo(s.width, s.height / 2)
      ..lineTo(s.width - k, s.height)
      ..lineTo(k, s.height)
      ..lineTo(0, s.height / 2)
      ..close();
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);
    c.drawPath(p, deg(const [Color(0xFF1D4386), Color(0xFF12295A)]));
    c.drawPath(p, deg(const [Color(0xFFF0CF7F), Color(0xFFB58634)])..style = PaintingStyle.stroke..strokeWidth = 4 * u..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_PintorPlaca o) => o.u != u;
}
