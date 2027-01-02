import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'animacoes.dart' show Pressionavel;
import 'idioma/pecas.dart';

/// O estilo cartoon do jogo (topo da tela inicial e Minha Mesa): letra gordinha com contorno, caixas azuis de borda dourada grossa e botões com
/// volume. Em todas as peças, [u] é o tamanho na tela de 1 ponto da arte (1125 de largura).
const pastaToon = 'assets/toon/';
const contornoAzul = Color(0xFF13233F), contornoMarrom = Color(0xFF5B3510), ouroToon = Color(0xFFFFD166), douradoClaro = Color(0xFFFFE08A);
const fundoToon = [Color(0xFF16263F), Color(0xFF223A5C)], azulToon = [Color(0xFF31588C), Color(0xFF274873)];

/// A letra do estilo, com o contorno em volta.
TextStyle letraToon(double tam, {Color cor = Colors.white, Color contorno = contornoAzul, double grossura = .075}) {
  final g = tam * grossura;
  return TextStyle(
    fontFamily: 'Lilita',
    fontSize: tam,
    height: 1.1,
    letterSpacing: tam * .012,
    color: cor,
    shadows: [
      for (var i = 0; i < 12; i++) Shadow(color: contorno, offset: Offset(cos(i * pi / 6), sin(i * pi / 6)) * g),
      for (final x in [-.7, 0.0, .7]) Shadow(color: contorno, offset: Offset(x * g, g * 2)),
    ],
  );
}

/// Um texto do estilo que encolhe para caber.
class TextoToon extends StatelessWidget {
  const TextoToon(this.t, {super.key, required this.tam, this.cor = Colors.white, this.contorno = contornoAzul, this.alinha = Alignment.center});
  final String t;
  final double tam;
  final Color cor, contorno;
  final Alignment alinha;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alinha,
        // a folga é do contorno: sem ela, a primeira e a última letra ficam cortadas ao encolher
        child: Padding(padding: EdgeInsets.symmetric(horizontal: tam * .09), child: Text(t, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling, style: letraToon(tam, cor: cor, contorno: contorno))),
      );
}

/// Caixa azul de borda dourada, com o contorno escuro em volta e a beirada de baixo mais grossa.
class CaixaToon extends StatelessWidget {
  const CaixaToon({super.key, required this.u, this.child, this.raio = 34, this.borda = 9, this.fundo = azulToon, this.ouro = true, this.volume = 8});
  final double u, raio, borda, volume;
  final Widget? child;
  final List<Color> fundo;
  final bool ouro;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PintorCaixaToon(u, raio, borda, fundo, ouro, volume), child: child);
}

Paint _degrade(Rect r, List<Color> cores, [List<double>? pontos]) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores, stops: pontos).createShader(r);

class _PintorCaixaToon extends CustomPainter {
  const _PintorCaixaToon(this.u, this.raio, this.borda, this.fundo, this.ouro, this.volume);
  final double u, raio, borda, volume;
  final List<Color> fundo;
  final bool ouro;

  @override
  void paint(Canvas c, Size z) {
    final t = Offset.zero & z, esc = 4 * u;
    RRect rr(Rect r, double d) => RRect.fromRectAndRadius(r, Radius.circular(max(raio * u - d, 2 * u)));
    c.drawRRect(rr(t, 0).shift(Offset(0, 7 * u)), Paint()..color = const Color(0x59081224)..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u));
    c.drawRRect(rr(t, 0), Paint()..color = ouro ? contornoMarrom : contornoAzul);
    final b = t.deflate(esc);
    c.drawRRect(rr(b, esc), Paint()..color = ouro ? const Color(0xFFC07A1E) : const Color(0xFF1C355A));
    final a = Rect.fromLTRB(b.left, b.top, b.right, b.bottom - volume * u);
    c.drawRRect(rr(a, esc), ouro ? _degrade(a, const [Color(0xFFFFE08A), Color(0xFFF8BC43), Color(0xFFF0A52E)]) : (Paint()..color = const Color(0xFF3F6CA6)));
    final d = a.deflate(borda * u), e = esc + borda * u;
    c.drawRRect(rr(d.inflate(3 * u), e - 3 * u), Paint()..color = ouro ? const Color(0xFF8A5316) : contornoAzul);
    c.drawRRect(rr(d, e), _degrade(d, fundo));
  }

  @override
  bool shouldRepaint(_PintorCaixaToon o) => o.u != u || o.raio != raio || o.borda != borda || o.fundo != fundo || o.ouro != ouro || o.volume != volume;
}

/// Botão dourado com volume. [pequeno] = o TROCAR dos monitores.
class BotaoToon extends StatelessWidget {
  const BotaoToon(this.texto, {super.key, required this.u, required this.aoTocar, this.altura = 120, this.tam = 62, this.raio = 30, this.icone, this.verde = false, this.ocupado = false});
  final String texto;
  final double u, altura, tam, raio;
  final IconData? icone;
  final bool verde, ocupado;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final contorno = verde ? const Color(0xFF0E4A2A) : const Color(0xFF7A4410);
    return Semantics(
      button: true,
      child: Pressionavel(
        aoTocar: ocupado ? null : aoTocar,
        child: Opacity(
          opacity: aoTocar == null ? .45 : 1,
          child: CustomPaint(
            painter: _PintorBotao(u, raio, verde, altura > 90 ? 1 : .62),
            child: SizedBox(
              height: altura * u,
              child: Padding(
                padding: EdgeInsets.fromLTRB(altura * .2 * u, altura * .07 * u, altura * .2 * u, altura * .16 * u),
                child: Center(
                  child: ocupado
                      ? SizedBox.square(dimension: altura * .45 * u, child: CircularProgressIndicator(strokeWidth: 6 * u, color: Colors.white))
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (icone != null) Icon(icone, size: tam * 1.12 * u, color: const Color(0xFFFFF6DA), shadows: letraToon(tam * u, contorno: contorno).shadows),
                            if (icone != null) SizedBox(width: tam * .12 * u),
                            TextoToon(texto, tam: tam * u, cor: const Color(0xFFFFF6DA), contorno: contorno),
                          ]),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorBotao extends CustomPainter {
  const _PintorBotao(this.u, this.raio, this.verde, this.k);
  final double u, raio, k;
  final bool verde;

  @override
  void paint(Canvas c, Size z) {
    final t = Offset.zero & z, e = 5 * k * u;
    RRect rr(Rect r, double d) => RRect.fromRectAndRadius(r, Radius.circular(max(raio * u - d, 2 * u)));
    c.drawRRect(rr(t, 0).shift(Offset(0, 8 * k * u)), Paint()..color = const Color(0x59081224)..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * k * u));
    c.drawRRect(rr(t, 0), Paint()..color = verde ? const Color(0xFF0E4A2A) : contornoMarrom);
    final b = t.deflate(e);
    c.drawRRect(rr(b, e), Paint()..color = verde ? const Color(0xFF1C7F48) : const Color(0xFFC77A16));
    final a = Rect.fromLTRB(b.left, b.top, b.right, b.bottom - 11 * k * u);
    c.drawRRect(rr(a, e), Paint()..color = verde ? const Color(0xFF9CF0B8) : const Color(0xFFFFE59A));
    final d = a.deflate(5 * k * u);
    c.drawRRect(rr(d, e + 5 * k * u), _degrade(d, verde ? const [Color(0xFF52D583), Color(0xFF2FAE62)] : const [Color(0xFFFFCB4D), Color(0xFFF2A526)]));
    // o brilho do canto de cima
    final m = Paint()..color = const Color(0x66FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 6 * k * u..strokeCap = StrokeCap.round;
    final y = d.top + 11 * k * u;
    c.drawLine(Offset(d.left + raio * .8 * u, y), Offset(d.left + raio * 1.7 * u, y), m);
  }

  @override
  bool shouldRepaint(_PintorBotao o) => o.u != u || o.raio != raio || o.verde != verde || o.k != k;
}

/// As abas que saem da prateleira dourada: a escolhida é dourada e mais alta.
class AbaToon extends StatelessWidget {
  const AbaToon({super.key, required this.u, required this.texto, required this.ativa});
  final double u;
  final String texto;
  final bool ativa;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorAba(u, ativa),
        child: Padding(
          padding: EdgeInsets.fromLTRB(22 * u, (ativa ? 12 : 20) * u, 22 * u, 10 * u),
          child: Center(child: TextoToon(texto, tam: 46 * u, cor: ativa ? Colors.white : const Color(0xFF8FC1EA), contorno: ativa ? contornoMarrom : contornoAzul)),
        ),
      );
}

class _PintorAba extends CustomPainter {
  const _PintorAba(this.u, this.ativa);
  final double u;
  final bool ativa;

  @override
  void paint(Canvas c, Size z) {
    RRect f(double d) => RRect.fromRectAndCorners(Rect.fromLTRB(d, (ativa ? 0 : 8 * u) + d, z.width - d, z.height), topLeft: Radius.circular(24 * u - d), topRight: Radius.circular(24 * u - d));
    final r = Offset.zero & z;
    if (ativa) c.drawRRect(f(0), Paint()..color = const Color(0x80FFC54A)..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * u));
    c.drawRRect(f(0), Paint()..color = ativa ? contornoMarrom : contornoAzul);
    c.drawRRect(f(4 * u), Paint()..color = ativa ? douradoClaro : const Color(0xFF35609A));
    c.drawRRect(f(10 * u), _degrade(r, ativa ? const [Color(0xFFFFCB4D), Color(0xFFF2A526)] : const [Color(0xFF274A78), Color(0xFF213F68)]));
  }

  @override
  bool shouldRepaint(_PintorAba o) => o.u != u || o.ativa != ativa;
}

/// A barra dourada que fecha o topo.
class PrateleiraToon extends StatelessWidget {
  const PrateleiraToon({super.key, required this.u});
  final double u;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .14, .14, .45, .78, .78, 1], colors: [contornoMarrom, contornoMarrom, Color(0xFFFFE08A), Color(0xFFF8BC43), Color(0xFFD98F22), contornoMarrom, contornoMarrom]),
          boxShadow: [BoxShadow(color: const Color(0x73081224), blurRadius: 12 * u, offset: Offset(0, 7 * u))],
        ),
        child: const SizedBox.expand(),
      );
}

/// O escudo com o nível. A cor sobe com ele ([faixa] de 1 a 5): cinza, azul, azul de borda dourada, dourado e dourado com coroa.
class EscudoNivel extends StatelessWidget {
  const EscudoNivel({super.key, required this.nivel, required this.larg, this.faixa = 4});
  final int nivel, faixa;
  final double larg;

  @override
  Widget build(BuildContext context) {
    final escuro = faixa >= 4 ? contornoMarrom : contornoAzul;
    return SizedBox(
      width: larg,
      height: larg * 1.1,
      child: CustomPaint(
        painter: _PintorEscudo(faixa),
        child: Padding(
          padding: EdgeInsets.fromLTRB(larg * .13, larg * .17, larg * .13, larg * .2),
          child: Column(children: [
            Expanded(flex: 30, child: TextoToon('Nível', tam: larg * .25, contorno: escuro)),
            Expanded(flex: 46, child: TextoToon('$nivel', tam: larg * .42, contorno: escuro)),
          ]),
        ),
      ),
    );
  }
}

class _PintorEscudo extends CustomPainter {
  const _PintorEscudo(this.faixa);
  final int faixa;

  static Path _forma(Size z, double d) {
    final l = d, r = z.width - d, t = z.height * .07 + d, b = z.height - d * 1.25, m = z.width / 2, h = z.height, q = z.width * .09;
    return Path()
      ..moveTo(l + q, t)
      ..lineTo(r - q, t)
      ..quadraticBezierTo(r, t, r, t + q)
      ..lineTo(r, h * .58)
      ..quadraticBezierTo(r - z.width * .03, h * .82, m, b)
      ..quadraticBezierTo(l + z.width * .03, h * .82, l, h * .58)
      ..lineTo(l, t + q)
      ..quadraticBezierTo(l, t, l + q, t)
      ..close();
  }

  @override
  void paint(Canvas c, Size z) {
    final r = Offset.zero & z, k = z.width, ouro = faixa >= 4, borda = faixa >= 3;
    final fora = _forma(z, 0);
    c.drawPath(fora.shift(Offset(0, k * .04)), Paint()..color = const Color(0x66081224)..maskFilter = MaskFilter.blur(BlurStyle.normal, k * .04));
    if (faixa >= 5) {
      final m = z.width / 2, y = z.height * .1;
      final coroa = Path()..addPolygon([Offset(m - k * .26, y), Offset(m - k * .3, -k * .15), Offset(m - k * .13, -k * .05), Offset(m, -k * .22), Offset(m + k * .13, -k * .05), Offset(m + k * .3, -k * .15), Offset(m + k * .26, y)], true);
      c.drawPath(coroa, Paint()..color = contornoMarrom..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = k * .07);
      c.drawPath(coroa, Paint()..color = const Color(0xFFFFCB4D));
    }
    c.drawPath(fora, Paint()..color = borda ? contornoMarrom : contornoAzul);
    c.drawPath(_forma(z, k * .035), _degrade(r, borda ? const [Color(0xFFFFE59A), Color(0xFFE79B28)] : (faixa == 2 ? const [Color(0xFF8ED0FF), Color(0xFF3E86C8)] : const [Color(0xFFC9D3E2), Color(0xFF7F8EA6)])));
    c.drawPath(_forma(z, k * .1), Paint()..color = ouro ? const Color(0xFF9A5B14) : contornoAzul);
    c.drawPath(_forma(z, k * .125), _degrade(r, ouro ? const [Color(0xFFFFC94A), Color(0xFFE08F1F)] : (faixa == 1 ? const [Color(0xFF6C7D98), Color(0xFF4D5D78)] : const [Color(0xFF4A83BF), Color(0xFF2C5A90)])));
  }

  @override
  bool shouldRepaint(_PintorEscudo o) => o.faixa != faixa;
}
