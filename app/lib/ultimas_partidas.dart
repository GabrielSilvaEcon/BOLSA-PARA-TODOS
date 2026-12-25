import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'efeitos_home.dart' show Efeitos;
import 'pecas_ouro.dart' show FecharOuro, barlow;
import 'perfil_figuras.dart' show milhar;

/// As últimas partidas (até 10) num gráfico dos troféus. [ultimos] = o que cada uma somou, da mais antiga para a mais nova.
/// [aoJogar] roda depois que a janela fecha; nulo = botão apagado.
Future<void> abrirUltimasPartidas(BuildContext context, {required List<int> ultimos, required int trofeus, required String liga, VoidCallback? aoJogar}) async {
  final jogar = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: const Color(0x99060D1A),
    transitionDuration: const Duration(milliseconds: 260),
    transitionBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: filho)),
    pageBuilder: (_, __, ___) => BackdropFilter(filter: ImageFilter.blur(sigmaX: 2.2, sigmaY: 2.2), child: UltimasPartidas(ultimos: ultimos, trofeus: trofeus, liga: liga, podeJogar: aoJogar != null)),
  );
  if (jogar == true) aoJogar?.call();
}

const _verde = Color(0xFF4DBB6A), _vermelho = Color(0xFFE0484B), _ouro = Color(0xFFE9BE5A), _cinza = Color(0xFF9AA6B6);

/// A janela, em pontos da arte aprovada (923 de largura; ela vai do y 228 ao 1818).
class UltimasPartidas extends StatefulWidget {
  const UltimasPartidas({super.key, required this.ultimos, required this.trofeus, required this.liga, this.podeJogar = true});
  final List<int> ultimos;
  final int trofeus;
  final String liga;
  final bool podeJogar;

  @override
  State<UltimasPartidas> createState() => _UltimasPartidasState();
}

class _UltimasPartidasState extends State<UltimasPartidas> with TickerProviderStateMixin {
  late final _entra = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  late final _pulsa = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  bool _comecou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    if (Efeitos.ligados(context)) {
      _entra.forward();
      _pulsa.repeat(reverse: true);
    } else {
      _entra.value = 1;
    }
  }

  @override
  void dispose() {
    _entra.dispose();
    _pulsa.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), sobra = MediaQuery.paddingOf(context), n = widget.ultimos.length;
    // com até 5 partidas some a segunda fileira de fichas; sem nenhuma, somem também os quadros
    final tira = n == 0 ? 436.0 : (n <= 5 ? 96.0 : 0.0), alto = 1590 - tira;
    final e = min(min(tela.width, 600) / 923, (tela.height - sobra.vertical - 16) / alto);
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * e, top: (y - 228) * e, width: w * e, height: h * e, child: f);
    Widget cabe(Widget f) => FittedBox(fit: BoxFit.scaleDown, child: f);
    final v = widget.ultimos.where((x) => x > 0).length, d = widget.ultimos.where((x) => x < 0).length, saldo = widget.ultimos.fold<int>(0, (a, x) => a + x);
    Widget taca(double w) => Image.asset('assets/liga/taca.webp', width: w * e, filterQuality: FilterQuality.medium);
    Widget quadro(double x, double w, String num, Color cor, String nome, {bool comTaca = false}) => em(
          x,
          1219,
          w,
          138,
          CustomPaint(
            painter: _Caixa(e, 18),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16 * e, 14 * e, 16 * e, 10 * e),
              child: Column(children: [
                Expanded(child: cabe(Row(mainAxisSize: MainAxisSize.min, children: [Text(num, style: barlow(53 * e, forte: true, cor: cor).copyWith(height: 1.15)), if (comTaca) ...[SizedBox(width: 12 * e), taca(47)]]))),
                SizedBox(height: 44 * e, child: cabe(Text(nome, style: barlow(35 * e, cor: _cinza)))),
              ]),
            ),
          ),
        );
    return SafeArea(
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: 923 * e,
              height: alto * e,
              child: Stack(clipBehavior: Clip.none, children: [
                em(50, 253, 823, 1565 - tira, CustomPaint(painter: _Moldura(e))),
                em(157, 312, 611, 74, Semantics(header: true, label: 'Últimas partidas', child: Image.asset('assets/liga/t_ultimas.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium))),
                em(101, 423, 720, 4, const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF9B7A44), Color(0xFFE6C878), Color(0xFF9B7A44)])))),
                em(
                  120,
                  468,
                  683,
                  104,
                  cabe(Row(mainAxisSize: MainAxisSize.min, children: [
                    taca(94),
                    SizedBox(width: 20 * e),
                    Text(milhar(widget.trofeus), key: const Key('up_trofeus'), style: barlow(100 * e, forte: true).copyWith(height: 1, shadows: [Shadow(color: const Color(0x80040A16), blurRadius: 5 * e, offset: Offset(0, 4 * e))])),
                  ])),
                ),
                em(120, 575, 683, 46, cabe(Text(widget.liga, style: barlow(36 * e, cor: _cinza)))),
                em(
                  101,
                  654,
                  721,
                  528,
                  CustomPaint(
                    painter: _Caixa(e, 18, fundo: const [Color(0xFF1A2B47), Color(0xFF13223A)]),
                    child: n == 0
                        ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Opacity(opacity: .5, child: taca(150)),
                            SizedBox(height: 34 * e),
                            Padding(padding: EdgeInsets.symmetric(horizontal: 60 * e), child: Text('Seu gráfico começa na primeira partida online. Vença para ele subir!', textAlign: TextAlign.center, style: barlow(42 * e, cor: const Color(0xFFD3DEE6)).copyWith(height: 1.25))),
                          ])
                        : AnimatedBuilder(animation: Listenable.merge([_entra, _pulsa]), builder: (_, __) => CustomPaint(size: Size.infinite, painter: _Grafico(widget.ultimos, widget.trofeus, e, Curves.easeInOutCubic.transform((_entra.value / .75).clamp(0.0, 1.0)), _pulsa.value))),
                  ),
                ),
                if (n > 0) ...[
                  // a taça que marca onde o jogador está agora
                  () {
                    final p = _Grafico.ponto(widget.ultimos, widget.trofeus, n);
                    return em(
                      101 + p.dx - 30,
                      654 + p.dy - 84,
                      60,
                      58,
                      ScaleTransition(scale: CurvedAnimation(parent: _entra, curve: const Interval(.72, .92, curve: Curves.easeOutBack)), alignment: Alignment.bottomCenter, child: taca(58)),
                    );
                  }(),
                  quadro(101, 224, '$v', _verde, v == 1 ? 'Vitória' : 'Vitórias'),
                  quadro(349, 225, '$d', _vermelho, d == 1 ? 'Derrota' : 'Derrotas'),
                  quadro(597, 225, '${saldo > 0 ? '+' : ''}$saldo', saldo < 0 ? _vermelho : _ouro, 'Saldo', comTaca: true),
                  em(101, 1388, 128, 38, cabe(Text('Última', style: barlow(31 * e, forte: true, cor: const Color(0xFFF0CD6E))))),
                  for (final (i, x) in widget.ultimos.reversed.take(10).indexed)
                    em(
                      101 + 148.3 * (i % 5),
                      1435 + 96.0 * (i ~/ 5),
                      128,
                      77,
                      ScaleTransition(scale: CurvedAnimation(parent: _entra, curve: Interval(.2 + .05 * i, .5 + .05 * i, curve: Curves.easeOutBack)), child: _Ficha(x, e, ultima: i == 0)),
                    ),
                ],
                em(
                  222,
                  1653 - tira,
                  479,
                  114,
                  Opacity(
                    opacity: widget.podeJogar ? 1 : .45,
                    child: Pressionavel(
                      key: const Key('up_jogar'),
                      aoTocar: widget.podeJogar ? () => Navigator.of(context).pop(true) : null,
                      child: Semantics(button: true, label: 'Jogar e subir', child: Image.asset('assets/liga/jogar_subir.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                    ),
                  ),
                ),
                em(816, 228, 80, 80, FecharOuro(key: const Key('up_fechar'), u: e, tam: 80)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// O resultado de uma partida. A mais nova tem a borda dourada acesa.
class _Ficha extends StatelessWidget {
  const _Ficha(this.x, this.e, {required this.ultima});
  final int x;
  final double e;
  final bool ultima;

  @override
  Widget build(BuildContext context) {
    final (borda, fundo) = x > 0 ? (_verde, const Color(0xFF307F4D)) : (x < 0 ? (_vermelho, const Color(0xFFA53434)) : (const Color(0xFF7C8CA6), const Color(0xFF44536F)));
    return Container(
      padding: EdgeInsets.all((ultima ? 4.5 : 0) * e),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17 * e),
        gradient: ultima ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFD9A440)]) : null,
        boxShadow: [if (ultima) BoxShadow(color: const Color(0x99F0C250), blurRadius: 14 * e) else BoxShadow(color: const Color(0x66040A16), blurRadius: 8 * e, offset: Offset(0, 5 * e))],
      ),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(15 * e), color: fundo, border: Border.all(color: borda, width: 4 * e)),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(x > 0 ? '+$x' : '$x', style: barlow(48 * e, forte: true).copyWith(height: 1.1, shadows: [Shadow(color: const Color(0x66040A16), blurRadius: 3 * e, offset: Offset(0, 2 * e))]))),
      ),
    );
  }
}

/// Quadro azul-escuro de borda dourada.
class _Caixa extends CustomPainter {
  const _Caixa(this.e, this.raio, {this.fundo = const [Color(0xFF14233E), Color(0xFF14243C)]});
  final double e, raio;
  final List<Color> fundo;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset.zero & z, r = RRect.fromRectAndRadius(a.deflate(2 * e), Radius.circular(raio * e));
    c.drawRRect(r.shift(Offset(0, 5 * e)), Paint()
      ..color = const Color(0x59040A16)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * e));
    c.drawRRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundo).createShader(a));
    c.drawRRect(r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * e
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFCBA765), Color(0xFF8C7143)]).createShader(a));
  }

  @override
  bool shouldRepaint(_Caixa o) => o.e != e;
}

/// A moldura da janela: borda dourada, fio azul por dentro e um arco em cada canto.
class _Moldura extends CustomPainter {
  const _Moldura(this.e);
  final double e;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset.zero & z;
    c.drawRRect(RRect.fromRectAndRadius(a.shift(Offset(0, 8 * e)), Radius.circular(24 * e)), Paint()
      ..color = const Color(0xB3040A16)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 * e));
    final fora = RRect.fromRectAndRadius(a.deflate(4 * e), Radius.circular(21 * e));
    c.drawRRect(fora, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF214261), Color(0xFF1C3452), Color(0xFF182C45), Color(0xFF111C33)], stops: [0, .15, .5, 1]).createShader(a));
    final ouro = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDDBB74), Color(0xFFB48C48), Color(0xFFA37D43)]).createShader(a);
    // o fio azul para nos arcos
    c.save();
    c.clipRRect(fora);
    final raio = 47 * e, cantos = [a.topLeft + Offset(5, 5) * e, a.topRight + Offset(-5, 5) * e, a.bottomLeft + Offset(5, -5) * e, a.bottomRight + Offset(-5, -5) * e];
    var dentro = Path()..addRect(a);
    for (final o in cantos) {
      dentro = Path.combine(PathOperation.difference, dentro, Path()..addOval(Rect.fromCircle(center: o, radius: raio)));
    }
    c.save();
    c.clipPath(dentro);
    c.drawRRect(RRect.fromRectAndRadius(a.deflate(19.5 * e), Radius.circular(14 * e)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * e
      ..color = const Color(0xFF314B6D));
    c.restore();
    for (final o in cantos) {
      c.drawCircle(o, raio, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * e
        ..shader = ouro);
    }
    c.restore();
    c.drawRRect(fora, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8 * e
      ..shader = ouro);
  }

  @override
  bool shouldRepaint(_Moldura o) => o.e != e;
}

/// Os troféus partida a partida. [anda] 0..1 = quanto da linha já foi desenhado; [luz] = o brilho do último ponto.
class _Grafico extends CustomPainter {
  const _Grafico(this.ultimos, this.trofeus, this.e, this.anda, this.luz);
  final List<int> ultimos;
  final int trofeus;
  final double e, anda, luz;

  // a grade, dentro do quadro de 721 x 528
  static const _x0 = 48.0, _x1 = 672.0, _y0 = 55.0, _y1 = 487.0, _alto = 119.0, _baixo = 453.0;

  /// Troféus antes da primeira e depois de cada partida, refeitos de trás para a frente.
  static List<int> valores(List<int> ultimos, int trofeus) {
    final v = [trofeus];
    for (final x in ultimos.reversed) {
      v.insert(0, v.first - x);
    }
    return v;
  }

  /// Onde fica o ponto [i] (0 = antes da primeira partida), em pontos do quadro.
  static Offset ponto(List<int> ultimos, int trofeus, int i) {
    final v = valores(ultimos, trofeus), maior = v.reduce(max), menor = v.reduce(min), faixa = maior - menor;
    return Offset(_x0 + (_x1 - _x0) * i / (v.length - 1), faixa == 0 ? (_alto + _baixo) / 2 : _baixo - (_baixo - _alto) * (v[i] - menor) / faixa);
  }

  @override
  void paint(Canvas c, Size z) {
    c.save();
    c.scale(e);
    final n = ultimos.length, col = n < 4 ? 5 : n, p = [for (var i = 0; i <= n; i++) ponto(ultimos, trofeus, i)];
    final grade = Paint()
      ..color = const Color(0x595A7BA6)
      ..strokeWidth = 1.8;
    for (var i = 1; i <= col; i++) {
      final x = _x0 + (_x1 - _x0) * i / col;
      c.drawLine(Offset(x, _y0), Offset(x, _y1), grade);
    }
    for (var i = 0; i < 7; i++) {
      final y = _y0 + (_y1 - _y0) * i / 7;
      c.drawLine(Offset(_x0, y), Offset(_x1, y), grade);
    }
    final eixo = Paint()
      ..color = const Color(0xFF3C5777)
      ..strokeWidth = 4;
    c.drawLine(const Offset(_x0, _y0), const Offset(_x0, _y1), eixo);
    c.drawLine(const Offset(_x0 - 2, _y1), const Offset(_x1, _y1), eixo);

    // curva que passa pelos pontos sem inventar picos: nos altos e baixos ela fica deitada
    final incl = [for (var i = 0; i <= n; i++) i == 0 || i == n ? null : (p[i + 1].dy - p[i].dy) * (p[i].dy - p[i - 1].dy) <= 0 ? 0.0 : (p[i + 1].dy - p[i - 1].dy) / (p[i + 1].dx - p[i - 1].dx)];
    final linha = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < n; i++) {
      final a = p[i], b = p[i + 1], dx = b.dx - a.dx, reta = (b.dy - a.dy) / dx;
      // limite que evita a curva passar do ponto
      double k(double? m) => m == null ? reta : (m.abs() > 3 * reta.abs() ? 3 * reta : m);
      linha.cubicTo(a.dx + dx / 3, a.dy + k(incl[i]) * dx / 3, b.dx - dx / 3, b.dy - k(incl[i + 1]) * dx / 3, b.dx, b.dy);
    }
    final ate = _x0 + (_x1 - _x0) * anda;
    c.save();
    c.clipRect(Rect.fromLTRB(0, 0, ate, 528));
    c.drawPath(Path.from(linha)..lineTo(_x1, _y1)..lineTo(_x0, _y1)..close(),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x80D9AE50), Color(0x4DB8934A), Color(0x05B8934A)]).createShader(const Rect.fromLTRB(_x0, _alto, _x1, _y1)));
    c.drawPath(linha, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = const Color(0x40F0C250)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawPath(linha, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFEDC560));
    c.restore();
    for (var i = 0; i <= n; i++) {
      final ultimo = i == n, nasce = ((ate - p[i].dx) / 40 + (i == 0 || (ultimo && anda == 1) ? 1 : 0)).clamp(0.0, 1.0);
      if (nasce == 0) continue;
      final cor = ultimo ? const Color(0xFFF5CB55) : (i == 0 ? const Color(0xFF8593A8) : (ultimos[i - 1] > 0 ? const Color(0xFF45B565) : (ultimos[i - 1] < 0 ? const Color(0xFFE0474A) : const Color(0xFF8593A8))));
      final r = (ultimo ? 17.0 : 13.0) * nasce;
      if (ultimo || i > 0) {
        c.drawCircle(p[i], r * (ultimo ? 1.7 + .4 * luz : 1.4), Paint()
          ..color = cor.withValues(alpha: ultimo ? .35 + .3 * luz : .3)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .6));
      }
      c.drawCircle(p[i], r, Paint()..color = Color.lerp(cor, const Color(0xFF0E1B2E), ultimo ? 0 : .55)!);
      c.drawCircle(p[i], r * (ultimo ? .92 : .74), Paint()..color = cor);
      if (ultimo) c.drawCircle(p[i] - Offset(0, r * .15), r * .6, Paint()..color = const Color(0xFFFFE59A));
    }
    // quantos troféus havia antes da primeira: ao lado do ponto, do lado em que a linha não passa
    final sobe = p[1].dy < p[0].dy, t = TextPainter(text: TextSpan(text: milhar(valores(ultimos, trofeus).first), style: barlow(33, cor: const Color(0xFF8593A8))), textDirection: TextDirection.ltr)..layout();
    t.paint(c, Offset(p[0].dx + 27, p[0].dy - t.height / 2 + (sobe ? 0 : -24)));
    t.dispose();
    c.restore();
  }

  @override
  bool shouldRepaint(_Grafico o) => o.anda != anda || o.luz != luz || o.e != e || o.ultimos != ultimos;
}
