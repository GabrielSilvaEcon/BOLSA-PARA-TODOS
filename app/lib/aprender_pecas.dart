import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;
import 'package:flutter/material.dart' as m show TextPainter;

import 'idioma/pecas.dart';

import 'animacoes.dart';
import 'aprender_mundos.dart' show textoAprender;

export 'aprender_mundos.dart' show textoAprender;

/// Peças comuns das telas de estudo (lição, aula, fim, simulado, certificações), medidas nas artes aprovadas (1125 x 2000).
/// Em todas, [u] é o tamanho na tela de 1 ponto da arte.
const pecas = 'assets/aprender/licao/';
const azulClaro = Color(0xFF8FA9D6), azulEscuro = Color(0xFF1A2238), ouroTexto = Color(0xFFE3B65C), verdeTexto = Color(0xFF2FAE72), vermelhoTexto = Color(0xFFE2484A);
const bordaOuro = [Color(0xFFF6D78A), Color(0xFFD9A751), Color(0xFFC08F3E)];
const bordaAzul = [Color(0xFF48699F), Color(0xFF34548C)];
const fundoAzul = [Color(0xFF1B2A49), Color(0xFF13213B)];

/// Caixa desenhada: fundo em degradê, borda, linha fina por dentro e brilho opcional. Com [placa], os cantos são recortados para dentro.
class PintorCaixa extends CustomPainter {
  const PintorCaixa({required this.raio, required this.larg, required this.borda, this.fundo = fundoAzul, this.linha, this.recuo = 0, this.linhaLarg = 0, this.brilho, this.brilhoTam = 0, this.fio, this.placa = false});
  final double raio, larg, recuo, linhaLarg, brilhoTam;
  final List<Color> borda, fundo;
  final Color? linha, brilho, fio; // fio: o reflexo claro no meio das bordas de cima e de baixo
  final bool placa;

  Path _forma(Size z, double d) {
    final r = (Offset.zero & z).deflate(d);
    if (!placa) return Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(max(raio - d, 1))));
    final passo = raio * 0.2 - d, rho = raio * 0.8 + d;
    final c = max(passo, 0.0), a = passo >= 0 ? passo + rho : passo + sqrt(max(rho * rho - passo * passo, 0));
    final rr = Radius.circular(rho);
    final l = r.left, t = r.top, w = r.right, h = r.bottom;
    return Path()
      ..moveTo(l, t + a)
      ..lineTo(l + c, t + a)
      ..arcToPoint(Offset(l + a, t + c), radius: rr, clockwise: false)
      ..lineTo(l + a, t)
      ..lineTo(w - a, t)
      ..lineTo(w - a, t + c)
      ..arcToPoint(Offset(w - c, t + a), radius: rr, clockwise: false)
      ..lineTo(w, t + a)
      ..lineTo(w, h - a)
      ..lineTo(w - c, h - a)
      ..arcToPoint(Offset(w - a, h - c), radius: rr, clockwise: false)
      ..lineTo(w - a, h)
      ..lineTo(l + a, h)
      ..lineTo(l + a, h - c)
      ..arcToPoint(Offset(l + c, h - a), radius: rr, clockwise: false)
      ..lineTo(l, h - a)
      ..close();
  }

  Shader _grad(List<Color> c, Size z) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c.length == 1 ? [c.first, c.first] : c).createShader(Offset.zero & z);

  @override
  void paint(Canvas c, Size z) {
    final fora = _forma(z, 0);
    if (brilho != null) c.drawPath(fora, Paint()..color = brilho!..maskFilter = MaskFilter.blur(BlurStyle.outer, brilhoTam));
    c.drawPath(fora, Paint()..shader = _grad(fundo, z));
    if (linha != null) {
      c.drawPath(
          _forma(z, recuo),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = linhaLarg
            ..color = linha!);
    }
    if (larg > 0) {
      c.drawPath(
          _forma(z, larg / 2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = larg
            ..strokeJoin = StrokeJoin.round
            ..shader = _grad(borda, z));
    }
    if (fio != null) {
      for (final y in [larg / 2, z.height - larg / 2]) {
        final f = Rect.fromCenter(center: Offset(z.width / 2, y), width: z.width * 0.8, height: max(larg, linhaLarg) * 0.55);
        c.drawRect(f, Paint()..shader = LinearGradient(colors: [fio!.withValues(alpha: 0), fio!, fio!.withValues(alpha: 0)]).createShader(f));
      }
    }
  }

  @override
  bool shouldRepaint(PintorCaixa o) => o.raio != raio || o.larg != larg || o.fundo != fundo || o.borda != borda || o.brilho != brilho || o.linha != linha || o.recuo != recuo;
}

/// Cartão azul-marinho de borda dourada, com a linha azul por dentro.
class CartaoOuro extends StatelessWidget {
  const CartaoOuro({super.key, required this.u, required this.child, this.raio = 40, this.padding = EdgeInsets.zero, this.linha = true, this.brilho = false});
  final double u, raio;
  final Widget child;
  final EdgeInsets padding;
  final bool linha, brilho;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: PintorCaixa(
          raio: raio * u,
          larg: 7 * u,
          borda: bordaOuro,
          linha: linha ? const Color(0xFF2C4879) : null,
          recuo: 17 * u,
          linhaLarg: 4 * u,
          brilho: brilho ? const Color(0x88E8B95C) : const Color(0x66050A18),
          brilhoTam: 9 * u,
          fio: brilho ? const Color(0xFFFFF3C8) : null,
        ),
        child: Padding(padding: padding, child: child),
      );
}

/// Fundo da lição: a cidade do mapa, escurecida. [tinta] é o clarão embaixo depois da resposta (verde ou vermelho).
class FundoLicao extends StatelessWidget {
  const FundoLicao({super.key, this.tinta, this.escuro = 0.4});
  final Color? tinta;
  final double escuro;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xFF0B1126)),
        Image.asset('assets/aprender/mundos/mapa.webp', fit: BoxFit.cover),
        ColoredBox(color: const Color(0xFF050A1C).withValues(alpha: escuro)),
        const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE6060B1E), Color(0x99060B1E), Color(0x00060B1E)], stops: [0, 0.09, 0.2]))),
        if (tinta != null)
          DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tinta!.withValues(alpha: 0), tinta!.withValues(alpha: 0.07), tinta!.withValues(alpha: 0.24)], stops: const [0.5, 0.68, 1]))),
      ]);
}

/// Fechar, barra de progresso dourada e "2/5".
class TopoLicao extends StatelessWidget {
  const TopoLicao({super.key, required this.u, required this.pct, required this.feitos, required this.total, required this.aoFechar});
  final double u, pct;
  final Object feitos, total;
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 104 * u,
        child: Row(children: [
          SizedBox(width: 62 * u),
          Tooltip(
            message: 'Fechar',
            child: Pressionavel(
              aoTocar: aoFechar,
              child: Container(
                width: 104 * u,
                height: 104 * u,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF13203A), border: Border.all(color: const Color(0xFF304C7E), width: 5 * u)),
                child: Center(child: CustomPaint(size: Size(35 * u, 35 * u), painter: const _PintorX())),
              ),
            ),
          ),
          SizedBox(width: 39 * u),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: pct.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => SizedBox(height: 58 * u, child: CustomPaint(painter: _PintorBarra(v, u))),
            ),
          ),
          SizedBox(width: 22 * u),
          SizedBox(width: 124 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text('$feitos/$total', style: textoAprender(58 * u, Colors.white)))),
          SizedBox(width: 59 * u),
        ]),
      );
}

class _PintorX extends CustomPainter {
  const _PintorX();

  @override
  void paint(Canvas c, Size z) {
    final t = Paint()
      ..color = Colors.white
      ..strokeWidth = z.width * 0.24
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset.zero, Offset(z.width, z.height), t);
    c.drawLine(Offset(z.width, 0), Offset(0, z.height), t);
  }

  @override
  bool shouldRepaint(_PintorX o) => false;
}

class _PintorBarra extends CustomPainter {
  const _PintorBarra(this.v, this.u);
  final double v, u;

  @override
  void paint(Canvas c, Size z) {
    final r = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(z.height / 2));
    c.drawRRect(r, Paint()..color = const Color(0xFF111A33));
    c.drawRRect(
        r.deflate(2.5 * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * u
          ..color = const Color(0xFF304C7E));
    if (v <= 0) return;
    final cheia = Rect.fromLTWH(10 * u, 10 * u, max((z.width - 20 * u) * v, z.height - 20 * u), z.height - 20 * u);
    final ouro = RRect.fromRectAndRadius(cheia, Radius.circular(cheia.height / 2));
    final ponta = Offset(cheia.right - 20 * u, cheia.center.dy);
    c.drawCircle(ponta, 30 * u, Paint()..color = const Color(0xAAFFC95A)..maskFilter = MaskFilter.blur(BlurStyle.normal, 15 * u));
    c.drawRRect(ouro, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2D07C), Color(0xFFDCAA52), Color(0xFFCB9442)]).createShader(cheia));
    c.save();
    c.clipRRect(ouro);
    c.drawRRect(RRect.fromLTRBR(cheia.left + 14 * u, cheia.top + 5 * u, cheia.right - 14 * u, cheia.top + 13 * u, Radius.circular(4 * u)), Paint()..color = const Color(0x66FFF3C8));
    c.drawCircle(ponta, 62 * u, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF6CF), Color(0x00FFE9A0)]).createShader(Rect.fromCircle(center: ponta, radius: 62 * u)));
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorBarra o) => o.v != v || o.u != u;
}

/// Placa da pergunta: moldura dourada de cantos recortados e, com [etiqueta], a etiqueta dourada presa em cima.
class PlacaPergunta extends StatelessWidget {
  const PlacaPergunta({super.key, required this.u, required this.texto, this.etiqueta, this.aviso, this.compacta = false});
  final double u;
  final String texto;
  final String? etiqueta, aviso;
  final bool compacta; // com gráfico embaixo

  @override
  Widget build(BuildContext context) {
    final com = etiqueta != null, n = texto.length;
    final tam = com && !compacta ? (n > 118 ? 56 : (n > 100 ? 61 : 67)) : (n > 110 ? 47 : 56);
    return Padding(
      padding: EdgeInsets.only(top: com ? 32 * u : 0),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        CustomPaint(
          painter: PintorCaixa(placa: true, raio: 56 * u, larg: 10 * u, borda: bordaOuro, fundo: const [Color(0xFF131E39), Color(0xFF16233F)], linha: const Color(0xFF2F4B80), recuo: 24 * u, linhaLarg: 4 * u, brilho: const Color(0x99040814), brilhoTam: 12 * u),
          child: Container(
            width: 919 * u,
            constraints: BoxConstraints(minHeight: (compacta ? 240 : (com ? 376 : 300)) * u),
            padding: com ? EdgeInsets.fromLTRB(68 * u, (compacta ? 70 : 92) * u, 68 * u, (compacta ? 50 : 76) * u) : EdgeInsets.symmetric(horizontal: 72 * u, vertical: 66 * u),
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(texto, textAlign: TextAlign.center, style: textoAprender(tam * u, Colors.white).copyWith(height: 1.27)),
              if (aviso != null) ...[
                SizedBox(height: 18 * u),
                Text(aviso!, textAlign: TextAlign.center, style: textoAprender(38 * u, ouroTexto, FontWeight.w500)),
              ],
            ]),
          ),
        ),
        if (com)
          Positioned(
            top: -32 * u,
            child: CustomPaint(
              painter: _PintorEtiqueta(u),
              child: Container(height: 77 * u, padding: EdgeInsets.symmetric(horizontal: 42 * u), alignment: Alignment.center, child: Text(etiqueta!, style: textoAprender(39 * u, azulEscuro))),
            ),
          ),
      ]),
    );
  }
}

class _PintorEtiqueta extends CustomPainter {
  const _PintorEtiqueta(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final b = 26 * u, w = z.width, h = z.height;
    final p = Path()
      ..moveTo(0, h / 2)
      ..lineTo(b, 4 * u)
      ..quadraticBezierTo(b + 3 * u, 0, b + 9 * u, 0)
      ..lineTo(w - b - 9 * u, 0)
      ..quadraticBezierTo(w - b - 3 * u, 0, w - b, 4 * u)
      ..lineTo(w, h / 2)
      ..lineTo(w - b, h - 4 * u)
      ..quadraticBezierTo(w - b - 3 * u, h, w - b - 9 * u, h)
      ..lineTo(b + 9 * u, h)
      ..quadraticBezierTo(b + 3 * u, h, b, h - 4 * u)
      ..close();
    c.drawPath(p.shift(Offset(0, 6 * u)), Paint()..color = const Color(0x88040814)..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u));
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDFB160), Color(0xFFD6A350), Color(0xFFBF8E45)]).createShader(Offset.zero & z));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * u
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8E0A0), Color(0xFFC6924A), Color(0xFF966428)]).createShader(Offset.zero & z));
  }

  @override
  bool shouldRepaint(_PintorEtiqueta o) => o.u != u;
}

/// Como uma opção (ou um item, ou um cartão dos pares) aparece.
enum EstadoOpcao { livre, escolhida, certa, errada, apagada }

/// Moldura das opções: azul, dourada (escolhida), verde (certa), vermelha (errada) ou apagada.
PintorCaixa molduraOpcao(EstadoOpcao e, double u, {double raio = 30, bool suave = false}) {
  final (fundo, borda, linha, brilho, fio) = switch (e) {
    EstadoOpcao.escolhida => (const [Color(0xFF223457), Color(0xFF182643)], bordaOuro, const Color(0x99B8904C), const Color(0xD9F0BC58), const Color(0xFFFFF6D6)),
    EstadoOpcao.certa when suave => (const [Color(0xFF1F5A50), Color(0xFF1A3B42)], const [Color(0xFF35A877), Color(0xFF278F62)], const Color(0x882F9A6C), const Color(0x442FD084), null),
    EstadoOpcao.certa => (const [Color(0xFF2D9C68), Color(0xFF217F5B), Color(0xFF1F7053)], const [Color(0xFF66DD93), Color(0xFF3FC279)], const Color(0x994FCF88), const Color(0xAA3BE383), const Color(0xFFDFFFE6)),
    EstadoOpcao.errada => (const [Color(0xFFC23031), Color(0xFFAC2728), Color(0xFF9E2526)], const [Color(0xFFE05556), Color(0xFFC43A3B)], const Color(0x99E26060), const Color(0x66E04040), null),
    EstadoOpcao.apagada => (const [Color(0xF2142039), Color(0xF20F1B31)], const [Color(0xFF2A416B), Color(0xFF223860)], const Color(0x661F3560), null, null),
    EstadoOpcao.livre => (fundoAzul, bordaAzul, const Color(0xFF26407A), const Color(0x88040814), null),
  };
  return PintorCaixa(raio: raio * u, larg: 7 * u, borda: borda, fundo: fundo, linha: linha, recuo: 16 * u, linhaLarg: 3.5 * u, brilho: brilho, brilhoTam: (e == EstadoOpcao.escolhida ? 15 : 11) * u, fio: fio);
}

/// Uma opção de resposta: a letra no círculo (ou quadrado, quando dá para marcar várias), o texto e o sinal de certo ou errado.
class OpcaoLicao extends StatelessWidget {
  const OpcaoLicao({super.key, required this.u, required this.texto, required this.marca, this.estado = EstadoOpcao.livre, this.aoTocar, this.baixa = false, this.quadrada = false, this.brilhos = false});
  final double u;
  final String texto, marca;
  final EstadoOpcao estado;
  final VoidCallback? aoTocar;
  final bool baixa, quadrada, brilhos; // baixa: a versão mais fina, de depois da resposta

  @override
  Widget build(BuildContext context) {
    final n = texto.length;
    final tam = n > 80 ? 38 : (n > 48 ? 43 : (n > 28 ? 48 : 54));
    final e = estado, apagada = e == EstadoOpcao.apagada, sel = e == EstadoOpcao.escolhida;
    final cor = apagada ? const Color(0xFF6F809F) : Colors.white;
    final aro = switch (e) { EstadoOpcao.certa => const Color(0xFF6BE09A), EstadoOpcao.errada => const Color(0xFFEF7B7B), EstadoOpcao.apagada => const Color(0xFF2F4874), _ => const Color(0xFF3F609B) };
    final alt = baixa ? 142.0 : 158.0;
    return Semantics(
      selected: sel,
      child: Pressionavel(
        aoTocar: aoTocar,
        child: CustomPaint(
          painter: molduraOpcao(e, u),
          foregroundPainter: brilhos ? PintorEstrelas(u) : null,
          child: Container(
            constraints: BoxConstraints(minHeight: alt * u),
            padding: EdgeInsets.fromLTRB(41 * u, 24 * u, 40 * u, 24 * u),
            child: Row(children: [
              Container(
                width: 86 * u,
                height: 86 * u,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: quadrada ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius: quadrada ? BorderRadius.circular(20 * u) : null,
                  gradient: sel ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF6D88E), Color(0xFFD9A751), Color(0xFFBF8B3C)]) : null,
                  color: sel ? null : const Color(0x33060C1C),
                  border: Border.all(color: sel ? const Color(0xFFF1CF85) : aro, width: 5 * u),
                ),
                child: Text(marca, style: textoAprender(48 * u, sel ? azulEscuro : cor)),
              ),
              SizedBox(width: 31 * u),
              Expanded(child: Text(texto, style: textoAprender(tam * u, cor, FontWeight.w600).copyWith(height: 1.18))),
              if (e == EstadoOpcao.certa || e == EstadoOpcao.errada) ...[
                SizedBox(width: 16 * u),
                CustomPaint(size: Size(72 * u, 60 * u), painter: _PintorSinal(e == EstadoOpcao.certa)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _PintorSinal extends CustomPainter {
  const _PintorSinal(this.certo);
  final bool certo;

  @override
  void paint(Canvas c, Size z) {
    final p = Path();
    if (certo) {
      p
        ..moveTo(z.width * 0.1, z.height * 0.56)
        ..lineTo(z.width * 0.38, z.height * 0.86)
        ..lineTo(z.width * 0.9, z.height * 0.14);
    } else {
      final m = (z.width - z.height) / 2 + z.height * 0.12;
      p
        ..moveTo(m, z.height * 0.12)
        ..lineTo(z.width - m, z.height * 0.88)
        ..moveTo(z.width - m, z.height * 0.12)
        ..lineTo(m, z.height * 0.88);
    }
    Paint t(double l) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter
      ..strokeWidth = z.height * l;
    c.drawPath(p.shift(Offset(0, z.height * 0.06)), t(0.2)..color = const Color(0x55000000));
    c.drawPath(p, t(0.2)..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: certo ? const [Color(0xFFE4FBE4), Color(0xFF9FE3B0)] : const [Color(0xFFFBD3CF), Color(0xFFEE8F8B)]).createShader(Offset.zero & z));
  }

  @override
  bool shouldRepaint(_PintorSinal o) => o.certo != certo;
}

/// Brilhos de quatro pontas em volta da resposta certa e do selo.
class PintorEstrelas extends CustomPainter {
  const PintorEstrelas(this.u);
  final double u;
  static const _p = [(-0.015, 0.02, 11.0, true), (-0.022, 0.62, 10.0, false), (0.03, 0.8, 6.0, false), (0.875, 0.17, 10.0, false), (0.835, 0.76, 9.0, true), (0.957, 0.72, 6.0, false), (1.012, -0.02, 14.0, true), (1.036, 0.25, 11.0, false), (1.026, 0.65, 9.0, true)];

  @override
  void paint(Canvas c, Size z) {
    for (final (x, y, r, verde) in _p) {
      estrela(c, Offset(x * z.width, y * z.height), r * u * 1.3, verde ? const Color(0xFF8DF5B4) : const Color(0xFFFFE08A));
    }
  }

  static void estrela(Canvas c, Offset o, double r, Color cor) {
    final p = Path()..moveTo(o.dx, o.dy - r);
    for (var i = 1; i <= 4; i++) {
      final a = -pi / 2 + i * pi / 2;
      p.quadraticBezierTo(o.dx + cos(a - pi / 4) * r * 0.16, o.dy + sin(a - pi / 4) * r * 0.16, o.dx + cos(a) * r, o.dy + sin(a) * r);
    }
    c.drawCircle(o, r * 0.7, Paint()..color = cor.withValues(alpha: 0.35)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.5));
    c.drawPath(p, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(PintorEstrelas o) => o.u != u;
}

enum CorBotao { ouro, verde, azul }

/// Botão grande: dourado, verde (depois do acerto) ou azul com ícone (LER A AULA ANTES). Sem [aoTocar], fica cinza.
class BotaoLicao extends StatelessWidget {
  const BotaoLicao({super.key, required this.u, required this.texto, this.aoTocar, this.cor = CorBotao.ouro, this.altura = 143, this.largura = 905, this.tam = 57, this.icone, this.ocupado = false});
  final double u, altura, largura, tam;
  final String texto;
  final VoidCallback? aoTocar;
  final CorBotao cor;
  final String? icone;
  final bool ocupado;

  @override
  Widget build(BuildContext context) {
    final vivo = aoTocar != null || ocupado;
    final (fundo, base, linha, letra, fio) = !vivo
        ? (const [Color(0xFF44566F), Color(0xFF37475E), Color(0xFF314053)], const Color(0xFF242F41), const Color(0xFF5B6B84), const Color(0xFF8391A6), null)
        : switch (cor) {
            CorBotao.ouro => (const [Color(0xFFEFC96C), Color(0xFFE3B357), Color(0xFFD7A449)], const Color(0xFFA46D2D), const Color(0xFFF8E0A0), azulEscuro, const Color(0xFFFFF6D6)),
            CorBotao.verde => (const [Color(0xFF3BB878), Color(0xFF2A9D66), Color(0xFF238A5B)], const Color(0xFF186345), const Color(0xFF6EDC9C), Colors.white, const Color(0xFFE2FFE9)),
            CorBotao.azul => (const [Color(0xFF234078), Color(0xFF1B3160)], const Color(0xFF1B3160), const Color(0x664A78C8), Colors.white, null),
          };
    final azul = cor == CorBotao.azul && vivo;
    return Pressionavel(
      aoTocar: aoTocar,
      child: CustomPaint(
        painter: _PintorBotao(u: u, fundo: fundo, base: base, linha: linha, fio: fio, borda: azul ? const Color(0xFF3E66AE) : null, brilho: vivo && cor == CorBotao.ouro),
        child: SizedBox(
          width: largura * u,
          height: altura * u,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 18 * u),
            child: Center(
              child: ocupado
                  ? SizedBox(width: 60 * u, height: 60 * u, child: CircularProgressIndicator(strokeWidth: 7 * u, color: letra))
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (icone != null) ...[Image.asset('$pecas$icone.webp', height: 44 * u), SizedBox(width: 18 * u)],
                        Text(texto, style: textoAprender(tam * u, letra)),
                      ]),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorBotao extends CustomPainter {
  const _PintorBotao({required this.u, required this.fundo, required this.base, required this.linha, this.fio, this.borda, this.brilho = false});
  final double u;
  final List<Color> fundo;
  final Color base, linha;
  final Color? fio, borda;
  final bool brilho;

  @override
  void paint(Canvas c, Size z) {
    RRect r(double d, [double baixo = 0]) => RRect.fromLTRBR(d, d, z.width - d, z.height - d - baixo, Radius.circular(max(30 * u - d, 2)));
    c.drawRRect(r(0).shift(Offset(0, 5 * u)), Paint()..color = const Color(0x99040814)..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u));
    c.drawRRect(r(0), Paint()..color = base); // o degrau escuro embaixo
    final cima = r(0, 7 * u);
    c.drawRRect(cima, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundo).createShader(Offset.zero & z));
    c.drawRRect(
        r(14 * u, 5 * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * u
          ..color = linha);
    if (borda != null) {
      c.drawRRect(
          r(3 * u),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6 * u
            ..color = borda!);
    }
    if (fio != null) {
      for (final y in [14 * u, z.height - 19 * u]) {
        final f = Rect.fromCenter(center: Offset(z.width / 2, y), width: z.width * 0.66, height: 5 * u);
        final s = LinearGradient(colors: [fio!.withValues(alpha: 0), fio!, fio!.withValues(alpha: 0)]).createShader(f);
        if (brilho) c.drawRect(f.inflate(2 * u), Paint()..shader = s..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * u));
        c.drawRect(f, Paint()..shader = s);
      }
    }
  }

  @override
  bool shouldRepaint(_PintorBotao o) => o.u != u || o.fundo != fundo;
}

/// Topo das telas de leitura: voltar, título dourado no meio e, à direita, um extra (o tempo da aula).
class TopoLeitura extends StatelessWidget {
  const TopoLeitura({super.key, required this.u, required this.titulo, this.fundo = const Color(0xFF0C1124), this.direita});
  final double u;
  final String titulo;
  final Color fundo;
  final Widget? direita;

  @override
  Widget build(BuildContext context) {
    final cima = max(MediaQuery.paddingOf(context).top, 50 * u);
    return Container(
      padding: EdgeInsets.only(top: cima),
      height: cima + 154 * u,
      decoration: BoxDecoration(color: fundo, border: Border(bottom: BorderSide(color: const Color(0xFF2B4270), width: 4 * u))),
      child: Stack(alignment: Alignment.center, children: [
        Text(titulo, style: textoAprender(58 * u, ouroTexto)),
        Align(
          alignment: Alignment.centerLeft,
          child: Tooltip(
            message: 'Voltar',
            child: InkResponse(
              onTap: () => Navigator.of(context).maybePop(),
              child: Padding(padding: EdgeInsets.fromLTRB(46 * u, 20 * u, 40 * u, 20 * u), child: Icon(Icons.arrow_back_rounded, color: ouroTexto, size: 72 * u)),
            ),
          ),
        ),
        if (direita != null) Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(right: 52 * u), child: direita)),
      ]),
    );
  }
}

/// Texto que acompanha a curva da faixa. [raio] é o do arco; encolhe para caber em [largura].
class TextoCurvo extends StatelessWidget {
  const TextoCurvo(this.texto, {super.key, required this.estilo, required this.raio, required this.largura});
  final String texto;
  final TextStyle estilo;
  final double raio, largura;

  @override
  Widget build(BuildContext context) => Semantics(label: texto, child: CustomPaint(size: Size(largura, (estilo.fontSize ?? 20) * 1.4), painter: _PintorCurvo(tr(texto), estilo, raio)));
}

class _PintorCurvo extends CustomPainter {
  const _PintorCurvo(this.t, this.e, this.r);
  final String t;
  final TextStyle e;
  final double r;

  @override
  void paint(Canvas c, Size z) {
    // o texto já chega traduzido: as letras e os pedaços não passam pelo tradutor
    m.TextPainter tp(String s, double k) => m.TextPainter(text: TextSpan(text: s, style: e.copyWith(fontSize: e.fontSize! * k)), textDirection: TextDirection.ltr)..layout();
    final cheio = tp(t, 1).width;
    final k = min(1.0, z.width / cheio);
    final total = cheio * k;
    for (var i = 0; i < t.length; i++) {
      final p = tp(t[i], k);
      final x = tp(t.substring(0, i + 1), k).width - p.width / 2 - total / 2; // posição de verdade da letra na palavra
      final a = x / r;
      c.save();
      c.translate(z.width / 2 + r * sin(a), z.height / 2 + r * (1 - cos(a)));
      c.rotate(a);
      p.paint(c, Offset(-p.width / 2, -p.height / 2));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_PintorCurvo o) => o.t != t || o.e != e || o.r != r;
}

/// Faixa azul de aviso no fim da lição (meta do dia, nível novo, conquista).
class FaixaAviso extends StatelessWidget {
  const FaixaAviso({super.key, required this.u, required this.icone, required this.texto});
  final double u;
  final Widget icone;
  final String texto;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorFaixa(u),
        child: Container(
          width: 905 * u,
          height: 186 * u,
          padding: EdgeInsets.fromLTRB(100 * u, 0, 100 * u, 16 * u),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(height: 104 * u, child: FittedBox(child: icone)),
                SizedBox(width: 26 * u),
                Text(texto, style: textoAprender(57 * u, Colors.white, FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );
}

class _PintorFaixa extends CustomPainter {
  const _PintorFaixa(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final ouro = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..color = const Color(0xFFD9AE5E);
    for (final d in [false, true]) {
      c.save();
      if (d) {
        c.translate(z.width, 0);
        c.scale(-1, 1);
      }
      final p = Path()
        ..moveTo(0, 26 * u)
        ..lineTo(125 * u, 26 * u)
        ..lineTo(125 * u, 183 * u)
        ..lineTo(4 * u, 183 * u)
        ..lineTo(42 * u, 104 * u)
        ..close();
      c.drawPath(p, Paint()..shader = const LinearGradient(colors: [Color(0xFF244C78), Color(0xFF102844)]).createShader(Rect.fromLTWH(0, 0, 125 * u, 186 * u)));
      c.drawLine(Offset(8 * u, 36 * u), Offset(72 * u, 36 * u), ouro);
      c.drawLine(Offset(14 * u, 173 * u), Offset(72 * u, 173 * u), ouro);
      c.drawPath(
          Path()
            ..moveTo(70 * u, 170 * u)
            ..lineTo(125 * u, 170 * u)
            ..lineTo(125 * u, 183 * u)
            ..close(),
          Paint()..color = const Color(0xFF0A1A2E));
      c.restore();
    }
    final m = Rect.fromLTRB(70 * u, 0, z.width - 70 * u, 170 * u);
    c.drawRect(m.shift(Offset(0, 5 * u)), Paint()..color = const Color(0x88040814)..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u));
    c.drawRect(m, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF19365A), Color(0xFF1D3F64), Color(0xFF132C49)]).createShader(m));
    c.drawLine(m.topLeft + Offset(0, 12 * u), m.topRight + Offset(0, 12 * u), ouro);
    c.drawLine(m.bottomLeft - Offset(0, 12 * u), m.bottomRight - Offset(0, 12 * u), ouro);
  }

  @override
  bool shouldRepaint(_PintorFaixa o) => o.u != u;
}
