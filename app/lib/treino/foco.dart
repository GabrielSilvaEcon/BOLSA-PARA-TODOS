import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import '../idioma/pecas.dart';

import '../pecas_ouro.dart' show barlow;
import '../resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'alvos.dart';
import '../toque.dart';

/// A fala do Mentor: o rosto no aro dourado e o balão azul de fio dourado, como na tela aprovada do cofre de boas-vindas (1189 de largura).
class FalaMentor extends StatelessWidget {
  const FalaMentor({super.key, required this.u, required this.texto, this.titulo, this.botao, this.aoBotao, this.progresso, this.aoSair, this.letra = 47});
  final double u, letra;
  final String texto;
  final String? titulo, botao;
  final VoidCallback? aoBotao, aoSair;

  /// (passo atual, total).
  final (int, int)? progresso;

  static const rosto = 260.0;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: Row(children: [
          Image.asset('assets/mentor/rosto.webp', width: rosto * u, height: rosto * u, filterQuality: FilterQuality.medium),
          SizedBox(width: 18 * u),
          Expanded(
            child: CustomPaint(
              painter: _Balao(u),
              child: Padding(
                padding: EdgeInsets.fromLTRB(76 * u, 34 * u, 40 * u, 34 * u),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (titulo != null) ...[
                    Row(children: [
                      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(titulo!, key: const Key('mentor_titulo'), style: barlow(54 * u, forte: true, cor: const Color(0xFFF5C86C))))),
                      if (aoSair != null)
                        Toque(
                          key: const Key('treino_sair'),
                          behavior: HitTestBehavior.opaque,
                          onTap: aoSair,
                          child: Padding(padding: EdgeInsets.only(left: 24 * u), child: Text('Sair', style: barlow(42 * u, cor: const Color(0xFF9DB4D2)))),
                        ),
                    ]),
                    SizedBox(height: 8 * u),
                  ],
                  Text(texto, key: const Key('mentor_texto'), style: barlow(letra * u).copyWith(height: 1.22)),
                  if (progresso != null || botao != null) SizedBox(height: 26 * u),
                  if (progresso != null || botao != null)
                    Row(children: [
                      if (progresso != null)
                        for (var k = 0; k < progresso!.$2; k++)
                          Container(
                            width: (k + 1 == progresso!.$1 ? 40 : 20) * u,
                            height: 20 * u,
                            margin: EdgeInsets.only(right: 12 * u),
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10 * u), color: k < progresso!.$1 ? const Color(0xFFF0B63F) : const Color(0xFF3B5B9B)),
                          ),
                      const Spacer(),
                      if (botao != null)
                        SizedBox(
                          width: 330 * u,
                          child: BotaoResultado(key: const Key('mentor_botao'), u: u * .8, cor: CorResultado.verde, aoTocar: aoBotao, child: Text(botao!, style: barlow(46 * u, forte: true))),
                        ),
                    ]),
                ]),
              ),
            ),
          ),
        ]),
      );
}

/// Balão com a pontinha do lado do rosto.
class _Balao extends CustomPainter {
  const _Balao(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final m = z.height / 2, x = 34 * u;
    final p = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromLTRBR(x, 0, z.width, z.height, Radius.circular(30 * u))),
      Path()
        ..moveTo(x + 4 * u, m - 38 * u)
        ..lineTo(0, m)
        ..lineTo(x + 4 * u, m + 38 * u)
        ..close(),
    );
    c.drawPath(p.shift(Offset(0, 8 * u)), Paint()..color = const Color(0x99020713)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF244688), Color(0xFF1A3B7D)]).createShader(Offset.zero & z));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * u
          ..color = const Color(0xFFDCAA44));
  }

  @override
  bool shouldRepaint(_Balao o) => o.u != u;
}

/// O que o Mentor pede agora.
class Pedido {
  const Pedido(this.texto, {this.titulo, this.alvos = const [], this.toca = false, this.solta = false, this.claro = false, this.naTela = false, this.botao, this.aoBotao, this.progresso, this.grande = false});
  final String texto;
  final String? titulo, botao;
  final List<String> alvos;

  /// O elemento aceso aceita toque (e ganha a seta).
  final bool toca;

  /// Não escurece a tela: só a fala, com o jogo à vista.
  final bool solta;

  /// Acende o elemento sem escurecer o resto.
  final bool claro;

  /// A tela já traz o Mentor e a fala: aqui só entra o Sair, quando pode sair.
  final bool naTela;

  /// A pessoa está com dificuldade: a seta cresce.
  final bool grande;
  final VoidCallback? aoBotao;
  final (int, int)? progresso;
}

/// A camada do Mentor: escurece a tela, deixa aceso só o que é da vez (borda dourada pulsando e uma seta) e fala. O resto não responde ao toque.
class FocoMentor extends StatefulWidget {
  const FocoMentor({super.key, required this.pedido, this.aoSair});

  /// Lido a cada quadro: o que está aceso pode mudar de lugar ou de tela.
  final Pedido? Function() pedido;
  final VoidCallback? aoSair;

  @override
  State<FocoMentor> createState() => _FocoMentorState();
}

class _FocoMentorState extends State<FocoMentor> with SingleTickerProviderStateMixin {
  late final _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  final _aqui = GlobalKey();

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  Rect? _buraco(Pedido p) {
    final cx = _aqui.currentContext?.findRenderObject(), g = Alvos.juntos(p.alvos);
    if (cx is! RenderBox || !cx.hasSize || g == null) return null;
    return Rect.fromPoints(cx.globalToLocal(g.topLeft), cx.globalToLocal(g.bottomRight)).inflate(5);
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
        key: _aqui,
        child: AnimatedBuilder(
          animation: _pulso,
          builder: (context, _) {
            final p = widget.pedido();
            if (p == null) return const SizedBox.shrink();
            if (p.naTela) {
              if (widget.aoSair == null) return const SizedBox.shrink();
              return SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: TextButton(key: const Key('treino_sair'), onPressed: widget.aoSair, child: Text('Sair', style: barlow(17, cor: const Color(0xFFB9CBE2)))),
                ),
              );
            }
            final b = _buraco(p);
            if (p.alvos.isNotEmpty && b == null) return const SizedBox.shrink(); // o elemento ainda não apareceu: nada trava
            return Material(type: MaterialType.transparency, child: LayoutBuilder(builder: (_, z) => _monta(p, b, z.biggest)));
          },
        ),
      );

  Widget _monta(Pedido p, Rect? b, Size t) {
    final margem = MediaQuery.paddingOf(context), larg = min(t.width, 520.0), u = larg / 1189, t0 = Curves.easeInOut.transform(_pulso.value);
    final fala = TweenAnimationBuilder<double>(
      key: ValueKey('${p.titulo}|${p.alvos}'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutBack,
      builder: (_, v, f) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: .88 + .12 * v, child: f)),
      child: FalaMentor(u: u, titulo: p.titulo, texto: p.texto, botao: p.botao, aoBotao: p.aoBotao, progresso: p.progresso, aoSair: widget.aoSair),
    );
    // a fala fica do lado com mais espaço, acima ou abaixo do que está aceso; elemento grande (o gráfico) recebe a fala por cima da parte de baixo dele
    final seta = p.toca ? (p.grande ? 74.0 : 58.0) : 0.0, acima = b == null ? 0.0 : b.top - margem.top, abaixo = b == null ? 0.0 : t.height - b.bottom - margem.bottom;
    final lado = (t.width - larg) / 2 + 20 * u;
    double? topo, base;
    var setaEmbaixo = false;
    if (b == null) {
      topo = p.solta ? margem.top + t.height * .13 : null;
      base = p.solta ? null : t.height * .34;
    } else if (max(acima, abaixo) < 190) {
      base = margem.bottom + 14;
    } else if (acima >= abaixo) {
      base = t.height - b.top + 12 + seta;
    } else {
      topo = b.bottom + 12 + seta;
      setaEmbaixo = true;
    }
    return Stack(children: [
      if (!p.solta) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Escuro(b, t0, p.claro)))),
      ..._trava(p.toca ? b : null, t),
      if (b != null && p.toca && max(acima, abaixo) >= 190)
        Positioned(
          left: b.center.dx - seta / 2,
          top: setaEmbaixo ? b.bottom + 4 + 8 * t0 : b.top - seta - 4 - 8 * t0,
          child: IgnorePointer(child: Transform.flip(flipY: setaEmbaixo, child: CustomPaint(key: const Key('mentor_seta'), size: Size.square(seta), painter: const _Seta()))),
        ),
      Positioned(left: lado, right: lado, top: topo, bottom: base, child: fala),
    ]);
  }

  /// Só o que está aceso (e quando é para tocar) recebe o toque.
  List<Widget> _trava(Rect? b, Size t) {
    Widget bloco(Rect r) => Positioned.fromRect(rect: r, child: const AbsorbPointer(child: SizedBox.expand()));
    if (b == null) return [bloco(Offset.zero & t)];
    return [
      bloco(Rect.fromLTRB(0, 0, t.width, max(0, b.top))),
      bloco(Rect.fromLTRB(0, min(b.bottom, t.height), t.width, t.height)),
      bloco(Rect.fromLTRB(0, max(0, b.top), max(0, b.left), min(b.bottom, t.height))),
      bloco(Rect.fromLTRB(min(b.right, t.width), max(0, b.top), t.width, min(b.bottom, t.height))),
    ];
  }
}

/// Fundo escuro com o buraco no que está aceso e a borda dourada pulsando.
class _Escuro extends CustomPainter {
  const _Escuro(this.b, this.t, this.claro);
  final Rect? b;
  final double t;
  final bool claro;

  @override
  void paint(Canvas c, Size s) {
    final tudo = Path()..addRect(Offset.zero & s), tinta = Paint()..color = const Color(0xB8030A1C);
    if (b == null) return c.drawPath(tudo, tinta);
    final r = RRect.fromRectAndRadius(b!, const Radius.circular(16));
    if (!claro) c.drawPath(Path.combine(PathOperation.difference, tudo, Path()..addRRect(r)), tinta);
    c.drawRRect(
        r.inflate(1 + 3 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = const Color(0xFFF7B334).withValues(alpha: .25 + .35 * t)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Color.lerp(const Color(0xFFEBA92E), const Color(0xFFFFE8A2), t)!);
  }

  @override
  bool shouldRepaint(_Escuro o) => o.b != b || o.t != t || o.claro != claro;
}

/// Seta dourada cheia, apontando para baixo.
class _Seta extends CustomPainter {
  const _Seta();

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final p = Path()
      ..moveTo(w * .34, h * .06)
      ..lineTo(w * .66, h * .06)
      ..lineTo(w * .66, h * .46)
      ..lineTo(w * .92, h * .46)
      ..lineTo(w * .5, h * .94)
      ..lineTo(w * .08, h * .46)
      ..lineTo(w * .34, h * .46)
      ..close();
    c.drawPath(p.shift(const Offset(0, 3)), Paint()..color = const Color(0x99000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFEEA2), Color(0xFFF7B22A), Color(0xFFE09116)]).createShader(Offset.zero & z));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w * .05
          ..color = const Color(0xFF5C3306));
  }

  @override
  bool shouldRepaint(_Seta o) => false;
}
