import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'cabecalho.dart' show FaixaCenario;
import 'corpo_inteiro.dart' show CorpoDanca, posesDanca;
import 'idioma/pecas.dart';
import 'perfil_pecas.dart';
import 'personagem/aro_vip.dart' show ArteVip, temVip;
import 'personagem/cenario.dart';
import 'personagem/editor_pecas.dart' show FundoPalco;
import 'personagem/personagem.dart' show personagemDe;
import 'toque.dart';

/// A cena do perfil (o meu e o dos outros): o personagem de corpo inteiro no cenário dele, com nível, nome e título ao lado.
/// Medidas na largura 1125; [alt] é a altura da cena nessa régua.
class CenaPerfil extends StatelessWidget {
  const CenaPerfil({super.key, required this.u, required this.alt, required this.personagem, required this.nivel, required this.nome, required this.usuario, this.titulo = '', this.hoje = false, this.abaixo, this.aoTocar, this.extras = const []});
  final double u, alt;
  final Object? personagem, nivel;
  final String nome, titulo;
  final Widget usuario;

  /// Jogou hoje: a bolinha verde ao lado do nível.
  final bool hoje;

  /// O que vai embaixo do título (a barra de XP do meu perfil).
  final Widget? abaixo;
  final VoidCallback? aoTocar;
  final List<Widget> extras;

  @override
  Widget build(BuildContext context) {
    const pose = 1;
    final cfg = personagemDe(personagem);
    final p = posesDanca[pose], corpo = math.min(alt * .74, 780.0), k = corpo / p.alt, chao = alt - 70; // k: pontos da tela por ponto da pose
    final esq = 305 - p.pes.dx * k, topo = chao - p.pes.dy * k, aro = 343 * k; // aro: metade da borda do Passe, que cresce junto com o corpo
    final boneco = CorpoDanca(pose, avatar: 'pg:${jsonEncode(cfg)}');
    Widget linha(double h, Widget w) => SizedBox(height: h * u, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: w)));
    return FaixaCenario(
      v: u,
      curva: 56,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CenarioPerfil(cfg['cenario']!, key: const Key('perfil_banner'), alinhamento: Alignment.bottomCenter, desenho: (calmo) => FundoPalco(u, calmo: calmo))),
        // escurece atrás do nome, para ler em qualquer cenário
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(.5, -.55), radius: .75, colors: [Color(0xC0071A45), Color(0x8C071A45), Color(0x00071A45)], stops: [0, .5, 1])))),
        if (temVip(cfg))
          Positioned(left: (esq + p.rosto.dx * k - aro) * u, top: (topo + p.rosto.dy * k - aro) * u, child: IgnorePointer(child: ArteVip(lado: 2 * aro * u))),
        // a sombra no chão
        Positioned(
          left: (305 - 170) * u,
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
          left: 590 * u,
          right: 50 * u,
          top: 46 * u,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            linha(
              58,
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
            ),
            SizedBox(height: 14 * u),
            linha(84, TextoContorno(nome, tam: 68 * u)),
            linha(48, usuario),
            SizedBox(height: 12 * u),
            if (titulo.isNotEmpty) ...[linha(55, FaixaTitulo(titulo.toUpperCase(), u: u)), SizedBox(height: 14 * u)],
            if (abaixo != null) abaixo!,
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
