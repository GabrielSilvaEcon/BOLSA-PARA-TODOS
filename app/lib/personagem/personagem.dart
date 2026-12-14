// Personagem do jogador (avatar humano em camadas). O servidor guarda só a CONFIGURAÇÃO (ids das peças e cores: personagem.py);
// aqui o app monta o personagem nos três ângulos. Etapa 1: as camadas são desenhadas em código (provisório, para o editor funcionar).
// Etapa 2: cada camada passa a ser a arte em assets/personagem/<angulo>/<camada>/<id>.webp, na mesma ordem de camadas (ORDEM_CAMADAS).
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Ordem das camadas, de trás para a frente (a mesma que a arte final vai seguir).
const ordemCamadas = ['cabelo_tras', 'roupa', 'pescoco', 'rosto', 'boca', 'nariz', 'olhos', 'sobrancelhas', 'barba', 'cabelo', 'oculos', 'acessorio'];

enum Angulo { frente, tresQuartos, perfil }

extension AnguloNome on Angulo {
  String get id => switch (this) { Angulo.frente => 'frente', Angulo.tresQuartos => 'tres_quartos', Angulo.perfil => 'perfil' };
  String get rotulo => switch (this) { Angulo.frente => 'Frente', Angulo.tresQuartos => '3/4', Angulo.perfil => 'Perfil' };
}

/// Cores do catálogo (as mesmas do servidor), para desenhar sem depender da rede.
const coresPele = {'pele1': 0xFFF6D7C3, 'pele2': 0xFFEDC0A5, 'pele3': 0xFFD9A27E, 'pele4': 0xFFC68A62, 'pele5': 0xFFA86B45, 'pele6': 0xFF8A5232, 'pele7': 0xFF6B3D24, 'pele8': 0xFF4A2A18};
const coresCabelo = {'preto': 0xFF1C1A1A, 'castanho_esc': 0xFF3B2618, 'castanho': 0xFF6A4428, 'ruivo': 0xFFA8471E, 'loiro_esc': 0xFFB5884A, 'loiro': 0xFFE2C27A, 'grisalho': 0xFFA9A9A9, 'branco': 0xFFEDEDED, 'azul': 0xFF2E8BFF, 'rosa': 0xFFE05A9C};
const coresRoupa = {'azul': 0xFF1F5BFF, 'preto': 0xFF1B1E27, 'branco': 0xFFE9EDF5, 'cinza': 0xFF6C7489, 'vermelho': 0xFFD62334, 'verde': 0xFF13A05A, 'dourado': 0xFFE0A21C, 'roxo': 0xFF7A3FE0};

const personagemPadrao = <String, String>{
  'pele': 'pele3', 'rosto': 'oval', 'olhos': 'amendoa', 'sobrancelhas': 'retas', 'nariz': 'reto', 'boca': 'sorriso',
  'cabelo': 'curto', 'cor_cabelo': 'castanho_esc', 'barba': 'nenhuma', 'oculos': 'nenhum', 'acessorio': 'nenhum', 'roupa': 'jaqueta', 'cor_roupa': 'azul',
};

Map<String, String> personagemDe(Object? x) {
  final m = <String, String>{...personagemPadrao};
  if (x is Map) {
    for (final k in personagemPadrao.keys) {
      final v = x[k];
      if (v is String && v.isNotEmpty) m[k] = v;
    }
  }
  return m;
}

/// O personagem montado. Use em qualquer lugar (perfil, ranking, clã...): `PersonagemFigura(cfg: ..., tamanho: 48)`.
class PersonagemFigura extends StatelessWidget {
  const PersonagemFigura({super.key, required this.cfg, this.angulo = Angulo.frente, this.tamanho = 120, this.busto = false});
  final Map<String, String> cfg;
  final Angulo angulo;
  final double tamanho;

  /// true = só cabeça e ombros, enquadrado para ícones redondos (listas, ranking).
  final bool busto;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamanho,
        height: tamanho,
        child: CustomPaint(painter: _PersonagemPintor(cfg, angulo, busto)),
      );
}

class _PersonagemPintor extends CustomPainter {
  _PersonagemPintor(this.c, this.a, this.busto);
  final Map<String, String> c;
  final Angulo a;
  final bool busto;

  Color _cor(Map<String, int> t, String k, int pad) => Color(t[c[k]] ?? pad);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    canvas.save();
    if (busto) {
      canvas.translate(-w * .22, -w * .02);
      canvas.scale(1.44);
    }
    final pele = _cor(coresPele, 'pele', 0xFFD9A27E);
    final cab = _cor(coresCabelo, 'cor_cabelo', 0xFF3B2618);
    final roupa = _cor(coresRoupa, 'cor_roupa', 0xFF1F5BFF);
    final sombra = Color.lerp(pele, Colors.black, .28)!;
    // giro: desloca os traços do rosto para o lado e estreita a cabeça
    final giro = switch (a) { Angulo.frente => 0.0, Angulo.tresQuartos => .55, Angulo.perfil => 1.0 };
    final cx = w * .5, cy = w * .40;
    final larg = w * switch (c['rosto']) { 'redondo' => .40, 'quadrado' => .39, 'longo' => .33, 'coracao' => .37, _ => .36 } * (1 - giro * .12);
    final alt = w * switch (c['rosto']) { 'longo' => .50, 'redondo' => .42, _ => .46 };
    final dx = giro * larg * .32;                   // centro dos traços

    Paint p(Color k) => Paint()..color = k..isAntiAlias = true;
    Paint grad(Rect r, Color k) => Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(k, Colors.white, .18)!, k, Color.lerp(k, Colors.black, .32)!]).createShader(r);

    // cabelo de trás (longos)
    if (c['cabelo'] == 'longo_liso' || c['cabelo'] == 'longo_ondulado' || c['cabelo'] == 'tranças') {
      final r = Rect.fromCenter(center: Offset(cx - dx * .3, cy + alt * .35), width: larg * 1.25, height: alt * 1.35);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(larg * .5)), grad(r, cab));
    }
    // roupa (ombros) e pescoço
    final ombros = Rect.fromLTWH(w * .12, w * .74, w * .76, w * .42);
    final camisa = Path()
      ..moveTo(ombros.left, ombros.bottom)
      ..quadraticBezierTo(ombros.left, ombros.top + w * .02, cx - w * .1, ombros.top)
      ..lineTo(cx + w * .1, ombros.top)
      ..quadraticBezierTo(ombros.right, ombros.top + w * .02, ombros.right, ombros.bottom)
      ..close();
    canvas.drawPath(camisa, grad(ombros, roupa));
    final pesc = Rect.fromCenter(center: Offset(cx - dx * .2, w * .70), width: larg * .42, height: w * .16);
    canvas.drawRRect(RRect.fromRectAndRadius(pesc, Radius.circular(w * .04)), p(sombra));
    _detalheRoupa(canvas, w, cx, ombros, roupa);
    // cabeça
    final cabeca = Rect.fromCenter(center: Offset(cx, cy), width: larg, height: alt);
    final rr = switch (c['rosto']) { 'quadrado' => larg * .32, 'coracao' => larg * .45, _ => larg * .5 };
    canvas.drawRRect(RRect.fromRectAndRadius(cabeca, Radius.circular(rr)), grad(cabeca, pele));
    if (giro < .9) {     // orelha do lado visível
      canvas.drawOval(Rect.fromCenter(center: Offset(cx - larg * .5 + giro * larg * .15, cy + alt * .04), width: larg * .14, height: alt * .2), p(sombra));
    }
    final fx = cx + dx, ey = cy - alt * .02;
    final sep = larg * .2 * (1 - giro * .55);
    // olhos
    final (ow, oh) = switch (c['olhos']) { 'redondos' => (.075, .07), 'puxados' => (.09, .035), 'caidos' => (.08, .045), 'estreitos' => (.085, .028), _ => (.085, .05) };
    for (final lado in giro > .9 ? [1] : [-1, 1]) {
      final o = Offset(fx + lado * sep, ey);
      canvas.drawOval(Rect.fromCenter(center: o, width: w * ow, height: w * oh), p(Colors.white));
      canvas.drawCircle(o.translate(giro * w * .01, 0), w * oh * .45, p(const Color(0xFF3A2614)));
      // sobrancelha
      final sb = Paint()..color = Color.lerp(cab, Colors.black, .2)!..strokeWidth = w * switch (c['sobrancelhas']) { 'grossas' => .022, 'finas' => .008, _ => .014 }..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
      final arco = c['sobrancelhas'] == 'arqueadas' ? w * .018 : 0.0;
      final path = Path()
        ..moveTo(o.dx - w * ow * .6, ey - w * .055)
        ..quadraticBezierTo(o.dx, ey - w * .07 - arco, o.dx + w * ow * .6, ey - w * .055);
      canvas.drawPath(path, sb);
    }
    // nariz
    final nw = w * switch (c['nariz']) { 'largo' => .07, 'fino' => .035, _ => .05 };
    final nariz = Path()
      ..moveTo(fx + giro * w * .02, ey + alt * .04)
      ..lineTo(fx + giro * w * .05 + nw * .2, ey + alt * .17)
      ..lineTo(fx - nw * .5 + giro * w * .02, ey + alt * .18);
    canvas.drawPath(nariz, Paint()..color = sombra..style = PaintingStyle.stroke..strokeWidth = w * .01..strokeJoin = StrokeJoin.round);
    // boca
    final by = cy + alt * .28, bw = w * switch (c['boca']) { 'carnuda' => .13, 'fina' => .1, _ => .12 } * (1 - giro * .4);
    final lab = Paint()..color = const Color(0xFF9C4A3E)..style = PaintingStyle.stroke..strokeWidth = w * (c['boca'] == 'carnuda' ? .02 : .012)..strokeCap = StrokeCap.round;
    final curva = switch (c['boca']) { 'sorriso' => w * .03, 'confiante' => w * .015, _ => 0.0 };
    canvas.drawPath(Path()..moveTo(fx - bw / 2, by)..quadraticBezierTo(fx + (c['boca'] == 'confiante' ? bw * .3 : 0), by + curva, fx + bw / 2, by - (c['boca'] == 'confiante' ? w * .01 : 0)), lab);
    // barba
    if (c['barba'] != 'nenhuma' && c['barba'] != null) {
      final bp = Paint()..color = cab.withValues(alpha: c['barba'] == 'rala' ? .45 : .92);
      switch (c['barba']) {
        case 'bigode':
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, by - w * .025), width: bw * 1.1, height: w * .025), Radius.circular(w * .02)), bp);
        case 'cavanhaque':
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, by + w * .05), width: bw * .7, height: w * .07), Radius.circular(w * .03)), bp);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, by - w * .025), width: bw * 1.0, height: w * .02), Radius.circular(w * .02)), bp);
        default:
          final barba = Path()
            ..moveTo(cx - larg * .48, cy + alt * .02)
            ..quadraticBezierTo(cx - larg * .45, cy + alt * .62, cx + dx * .5, cy + alt * .6)
            ..quadraticBezierTo(cx + larg * .45, cy + alt * .62, cx + larg * .48, cy + alt * .02)
            ..lineTo(cx + larg * .4, cy + alt * .2)
            ..quadraticBezierTo(fx, by + w * .04, cx - larg * .4, cy + alt * .2)
            ..close();
          canvas.drawPath(barba, bp);
      }
    }
    _cabelo(canvas, w, cx, cy, larg, alt, cab, giro);
    // óculos
    if (c['oculos'] != 'nenhum' && c['oculos'] != null) {
      final op = Paint()..color = c['oculos'] == 'aviador' ? const Color(0xFFC9A24A) : const Color(0xFF15181F)..style = PaintingStyle.stroke..strokeWidth = w * .012;
      for (final lado in giro > .9 ? [1] : [-1, 1]) {
        final o = Offset(fx + lado * sep, ey);
        final r = Rect.fromCenter(center: o, width: w * .1, height: w * .075);
        if (c['oculos'] == 'redondo') {
          canvas.drawOval(r, op);
        } else {
          canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(w * (c['oculos'] == 'aviador' ? .03 : .01))), op);
        }
      }
      if (giro <= .9) canvas.drawLine(Offset(fx - sep + w * .05, ey), Offset(fx + sep - w * .05, ey), op);
    }
    // acessório
    switch (c['acessorio']) {
      case 'brinco':
        canvas.drawCircle(Offset(cx - larg * .5 + giro * larg * .15, cy + alt * .16), w * .014, p(const Color(0xFFFFC93C)));
      case 'fone':
        final fp = Paint()..color = const Color(0xFF1B1E27)..style = PaintingStyle.stroke..strokeWidth = w * .03;
        canvas.drawArc(Rect.fromCenter(center: Offset(cx, cy - alt * .05), width: larg * 1.18, height: alt * 1.05), math.pi, math.pi, false, fp);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx - larg * .55, cy), width: w * .07, height: w * .12), Radius.circular(w * .02)), p(const Color(0xFF2E8BFF)));
      case 'bone':
        final bon = Rect.fromCenter(center: Offset(cx, cy - alt * .36), width: larg * 1.08, height: alt * .4);
        canvas.drawArc(bon, math.pi, math.pi, true, grad(bon, roupa));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - larg * .1 + dx, cy - alt * .38, larg * .75, alt * .07), Radius.circular(w * .02)), p(Color.lerp(roupa, Colors.black, .3)!));
    }
    canvas.restore();
  }

  void _detalheRoupa(Canvas canvas, double w, double cx, Rect o, Color roupa) {
    final escuro = Paint()..color = Color.lerp(roupa, Colors.black, .35)!;
    final claro = Paint()..color = Color.lerp(roupa, Colors.white, .35)!;
    switch (c['roupa']) {
      case 'jaqueta' || 'terno':
        canvas.drawPath(Path()..moveTo(cx - w * .1, o.top)..lineTo(cx, o.top + w * .16)..lineTo(cx + w * .1, o.top)..close(), Paint()..color = c['roupa'] == 'terno' ? Colors.white : const Color(0xFF1B1E27));
        canvas.drawLine(Offset(cx, o.top + w * .16), Offset(cx, o.bottom), escuro..strokeWidth = w * .012);
      case 'moletom':
        canvas.drawArc(Rect.fromCenter(center: Offset(cx, o.top), width: w * .32, height: w * .14), 0, math.pi, false, escuro..style = PaintingStyle.stroke..strokeWidth = w * .03);
      case 'polo':
        canvas.drawPath(Path()..moveTo(cx - w * .09, o.top)..lineTo(cx - w * .02, o.top + w * .07)..lineTo(cx + w * .02, o.top + w * .07)..lineTo(cx + w * .09, o.top)..close(), claro);
      case 'esportiva':
        canvas.drawRect(Rect.fromLTWH(o.left + w * .06, o.top + w * .12, o.width - w * .12, w * .03), claro);
      case 'futurista' || 'armadura_neon':
        final n = Paint()..color = const Color(0xFF3FE6FF)..style = PaintingStyle.stroke..strokeWidth = w * .01;
        canvas.drawPath(Path()..moveTo(o.left + w * .1, o.top + w * .14)..lineTo(cx, o.top + w * .24)..lineTo(o.right - w * .1, o.top + w * .14), n);
      default:
        canvas.drawArc(Rect.fromCenter(center: Offset(cx, o.top), width: w * .22, height: w * .1), 0, math.pi, false, escuro..style = PaintingStyle.stroke..strokeWidth = w * .015);
    }
  }

  void _cabelo(Canvas canvas, double w, double cx, double cy, double larg, double alt, Color cab, double giro) {
    final estilo = c['cabelo'];
    if (estilo == 'careca') return;
    final topo = Rect.fromCenter(center: Offset(cx, cy - alt * .22), width: larg * 1.06, height: alt * .66);
    final pc = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cab, Colors.white, .2)!, cab, Color.lerp(cab, Colors.black, .3)!]).createShader(topo);
    switch (estilo) {
      case 'raspado':
        canvas.drawArc(topo.deflate(w * .01), math.pi, math.pi, true, pc..color = cab.withValues(alpha: .55));
      case 'black':
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy - alt * .42), width: larg * 1.55, height: alt * .8), pc);
      case 'cacheado':
        for (var i = 0; i < 9; i++) {
          final ang = math.pi + i * math.pi / 8;
          canvas.drawCircle(Offset(cx + math.cos(ang) * larg * .5, cy - alt * .12 + math.sin(ang) * alt * .42), larg * .16, pc);
        }
        canvas.drawArc(topo, math.pi, math.pi, true, pc);
      case 'topete':
        canvas.drawArc(topo, math.pi, math.pi, true, pc);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + larg * .1 + giro * larg * .1, cy - alt * .5), width: larg * .7, height: alt * .3), pc);
      case 'coque':
        canvas.drawArc(topo, math.pi, math.pi, true, pc);
        canvas.drawCircle(Offset(cx - giro * larg * .3, cy - alt * .6), larg * .2, pc);
      case 'tranças':
        canvas.drawArc(topo, math.pi, math.pi, true, pc);
        for (final lado in [-1, 1]) {
          for (var i = 0; i < 4; i++) {
            canvas.drawOval(Rect.fromCenter(center: Offset(cx + lado * larg * .55, cy + alt * (.0 + i * .16)), width: larg * .16, height: alt * .16), pc);
          }
        }
      case 'longo_liso' || 'longo_ondulado':
        canvas.drawArc(topo, math.pi, math.pi, true, pc);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - larg * .55, cy - alt * .22, larg * .14, alt * .8), Radius.circular(w * .04)), pc);
        if (giro < .9) canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx + larg * .41, cy - alt * .22, larg * .14, alt * .8), Radius.circular(w * .04)), pc);
      case 'ondulado':
        canvas.drawArc(topo, math.pi, math.pi, true, pc);
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(Offset(cx - larg * .4 + i * larg * .2, cy - alt * .22), larg * .11, pc);
        }
      default:
        canvas.drawArc(topo, math.pi, math.pi, true, pc);
    }
  }

  @override
  bool shouldRepaint(_PersonagemPintor o) => o.a != a || o.busto != busto || o.c.toString() != c.toString();
}
