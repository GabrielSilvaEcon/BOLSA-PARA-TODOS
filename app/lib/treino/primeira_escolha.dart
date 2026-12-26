import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;

import '../idioma/pecas.dart';

import '../cena_arte.dart';
import '../efeitos_home.dart' show Efeitos;
import '../grafico/modelo.dart' show Vela;
import '../mesa/mesa_nativa.dart' show confrontoPartida;
import '../pecas_ouro.dart' show barlow;
import '../perfil.dart' show imagemAvatar;
import '../som.dart';
import 'alvos.dart';
import 'foco.dart' show FalaMentor;
import 'passos.dart' show passosPrimeira;

/// PRIMEIRA PARTIDA: a primeira tela de quem acabou de criar a conta. O confronto, o gráfico parado no meio do caminho e dois botões enormes.
/// Medidas em pontos da tela aprovada (1189 x 2576).
class PrimeiraEscolha extends StatefulWidget {
  const PrimeiraEscolha({super.key, required this.velas, required this.escolha, required this.aoEscolher, this.erro = ''});
  final List<Vela> velas;

  /// Quantas velas cabem no telão, como na arte aprovada.
  static const cabem = 46;

  /// alta, baixa ou nada ainda.
  final String? escolha;
  final void Function(String) aoEscolher;
  final String erro;

  static const artes = ['assets/comeco/primeira.webp', 'assets/comeco/subir.webp', 'assets/comeco/cair.webp'];

  @override
  State<PrimeiraEscolha> createState() => _PrimeiraEscolhaState();
}

class _PrimeiraEscolhaState extends State<PrimeiraEscolha> with TickerProviderStateMixin {
  late final _entra = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 20));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entra.isAnimating || _entra.isCompleted) return;
    if (Efeitos.ligados(context)) {
      _entra.forward();
      _vivo.repeat();
    } else {
      _entra.value = 1;
    }
  }

  @override
  void dispose() {
    _entra.dispose();
    _vivo.dispose();
    super.dispose();
  }

  double _f(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_entra.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Material(
        key: const Key('primeira_partida'),
        color: const Color(0xFF1A3364),
        child: MediaQuery.withNoTextScaling(
          child: AnimatedBuilder(
            animation: Listenable.merge([_entra, _vivo]),
            builder: (_, __) => CenaArte(fundo: const SizedBox.shrink(), filhos: _pecas),
          ),
        ),
      );

  List<Widget> _pecas(double u) {
    final velas = widget.velas.length > PrimeiraEscolha.cabem ? widget.velas.sublist(widget.velas.length - PrimeiraEscolha.cabem) : widget.velas;
    final s = _vivo.value * 20, conf = confrontoPartida, voce = (conf?['voce'] as Map?)?['avatar_img'], rival = ((conf?['adversarios'] as List?)?.whereType<Map>().firstOrNull)?['avatar_img'];
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
    Widget rosto(double cx, Object? img, List<Color> cores) => em(
          cx - 116,
          544 - 116.0,
          232,
          232,
          ClipOval(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: cores)), child: Padding(padding: EdgeInsets.only(top: 14 * u), child: imagemAvatar(img)))),
        );
    Widget botao(String id, String rotulo, double x, double fase) {
      final outro = widget.escolha != null && widget.escolha != id, t = _f(.5 + fase * .1, .75 + fase * .1, Curves.easeOutBack);
      // os dois respiram igual, um de cada vez: a tela não sugere a resposta
      final pulso = widget.escolha == null ? max(0.0, sin(s * pi + fase * pi)) * .025 : (outro ? -.04 : .04);
      return em(
        x,
        2006,
        504,
        326,
        Opacity(
          opacity: t.clamp(0.0, 1.0) * (outro ? .35 : 1),
          child: Transform.translate(
            offset: Offset(0, 120 * u * (1 - t)),
            child: Transform.scale(scale: 1 + pulso, child: _BotaoArte(key: Key('leitura_$id'), rotulo: rotulo, arte: id == 'alta' ? 'subir' : 'cair', aoTocar: widget.escolha == null ? () => widget.aoEscolher(id) : null)),
          ),
        ),
      );
    }

    return [
      Positioned.fill(child: Image.asset(PrimeiraEscolha.artes[0], fit: BoxFit.fill, filterQuality: FilterQuality.medium, semanticLabel: 'Primeira partida')),
      Positioned.fill(child: CustomPaint(painter: _Beira(MediaQuery.sizeOf(context).width > 1195 * u, u))),
      if (voce != null && voce != 'sombra') rosto(286, voce, const [Color(0xFF3B83BE), Color(0xFF144090)]),
      rosto(904, rival, const [Color(0xFFD9453F), Color(0xFF8E1C22)]),
      Positioned.fill(child: CustomPaint(painter: _Vida(s, _f(0, .45, Curves.linear), u))),
      em(64, 828, 1061, 766, CustomPaint(painter: _GraficoAposta(velas, _f(.1, .62, Curves.easeInOut), _f(.6, .8), s, widget.escolha, u))),
      em(
        866,
        828 + _GraficoAposta.ultimoY(velas) - 92,
        92,
        184,
        Opacity(
          opacity: _f(.66, .8) * (widget.escolha == null ? 1 : .25),
          child: Transform.scale(scale: (.4 + .6 * _f(.66, .9, Curves.easeOutBack)) * (1 + .05 * sin(s * pi)), child: FittedBox(child: LetraRelevo('?', tam: 190, u: u, brilho: const Color(0xCCFFB01F), contorno: const Color(0xFFA56615)))),
        ),
      ),
      em(60, 1672, 1066, 276, Opacity(opacity: _f(.4, .55), child: Center(child: FalaMentor(u: u, texto: widget.erro.isEmpty ? passosPrimeira.first.texto : widget.erro)))),
      Positioned(
        left: 65 * u,
        top: 2006 * u,
        width: 1060 * u,
        height: 326 * u,
        child: const Alvo(id: 'esc_direcao', child: SizedBox.expand()),
      ),
      botao('alta', 'Subir', 65, 0),
      botao('baixa', 'Cair', 621, 1),
      em(200, 2390, 789, 60, FittedBox(fit: BoxFit.scaleDown, child: Text('Treino: sem risco nenhum', style: barlow(45 * u, cor: const Color(0xFFE6B545))))),
      em(
        460,
        2474,
        269,
        34,
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < 5; i++)
            Container(
              width: 28 * u,
              height: 28 * u,
              decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? const Color(0xFFFFCD4B) : const Color(0xFF4964A0), boxShadow: [if (i == 0) BoxShadow(color: const Color(0xAAFFB01F), blurRadius: 18 * u)]),
            ),
        ]),
      ),
    ];
  }
}

/// Botão com a arte aprovada inteira: afunda ao tocar.
class _BotaoArte extends StatefulWidget {
  const _BotaoArte({super.key, required this.rotulo, required this.arte, required this.aoTocar});
  final String rotulo, arte;
  final VoidCallback? aoTocar;

  @override
  State<_BotaoArte> createState() => _BotaoArteState();
}

class _BotaoArteState extends State<_BotaoArte> {
  bool _fundo = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.rotulo,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _fundo = true),
          onTapCancel: () => setState(() => _fundo = false),
          onTapUp: (_) => setState(() => _fundo = false),
          onTap: widget.aoTocar == null
              ? null
              : () {
                  Som.tocar('toque');
                  widget.aoTocar!();
                },
          child: AnimatedScale(scale: _fundo ? .94 : 1, duration: const Duration(milliseconds: 90), child: Image.asset('assets/comeco/${widget.arte}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true)),
        ),
      );
}

/// Em tela larga (tablet), a arte termina suave nas laterais.
class _Beira extends CustomPainter {
  const _Beira(this.larga, this.u);
  final bool larga;
  final double u;

  @override
  void paint(Canvas c, Size z) {
    if (!larga) return;
    for (final esq in [true, false]) {
      final r = Rect.fromLTWH(esq ? -1 : z.width - 90 * u, 0, 90 * u + 1, z.height);
      c.drawRect(r, Paint()..shader = LinearGradient(begin: esq ? Alignment.centerLeft : Alignment.centerRight, end: esq ? Alignment.centerRight : Alignment.centerLeft, colors: const [Color(0xFF1A3364), Color(0x000E1B2B)]).createShader(r));
    }
  }

  @override
  bool shouldRepaint(_Beira o) => o.larga != larga || o.u != u;
}

/// O que se mexe na parte de cima: a luz correndo entre os dois, o clarão do VS e as estrelas do título.
class _Vida extends CustomPainter {
  const _Vida(this.s, this.entra, this.u);
  final double s, entra, u;

  @override
  void paint(Canvas c, Size z) {
    final o = Offset(597 * u, 552 * u);
    // na chegada: escuro que abre e o clarão da batida
    if (entra < 1) {
      c.drawRect(Rect.fromLTWH(0, 0, z.width, 800 * u), Paint()..color = const Color(0xFF1A3364).withValues(alpha: pow(1 - entra, 2).toDouble()));
      final b = ((entra - .35) / .65).clamp(0.0, 1.0);
      if (b > 0) {
        final r = (140 + 520 * b) * u;
        c.drawCircle(o, r, Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [const Color(0xFFFFF3C4).withValues(alpha: .9 * (1 - b)), const Color(0x00FFAD29)]).createShader(Rect.fromCircle(center: o, radius: r)));
      }
    }
    final pulso = .16 + .12 * sin(s * pi), r = 210 * u;
    c.drawCircle(o, r, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [const Color(0xFFFFB832).withValues(alpha: pulso * entra), const Color(0x00FFAD29)]).createShader(Rect.fromCircle(center: o, radius: r)));
    // uma faísca azul e outra vermelha correm até o VS
    final k = (s * .55) % 1;
    for (final (de, ate, cor) in [(418.0, 500.0, const Color(0xFF7CD0FF)), (772.0, 700.0, const Color(0xFFFF8E80))]) {
      for (final y in [479.0, 630.0]) {
        c.drawCircle(Offset((de + (ate - de) * k) * u, y * u), 9 * u, Paint()
          ..color = cor.withValues(alpha: sin(k * pi) * entra)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * u));
      }
    }
    for (final (i, (x, y, t)) in const [(126.0, 210.0, 28.0), (1066.0, 286.0, 26.0), (610.0, 212.0, 24.0), (860.0, 300.0, 20.0)].indexed) {
      final b = sin(s * 2.2 + i * 1.9);
      if (b > 0) pintaEstrela(c, Offset(x * u, y * u), t * b * u, const Color(0xFFFFF0B8).withValues(alpha: b * entra));
    }
  }

  @override
  bool shouldRepaint(_Vida o) => o.s != s || o.entra != entra || o.u != u;
}

/// O gráfico da aposta: as velas entram da esquerda para a direita e, do último preço, saem os dois caminhos.
class _GraficoAposta extends CustomPainter {
  const _GraficoAposta(this.velas, this.entra, this.setas, this.s, this.escolha, this.u);
  final List<Vela> velas;
  final double entra, setas, s, u;
  final String? escolha;

  static (double, double) _limites(List<Vela> v) {
    final alto = v.map((x) => x.h).reduce(max), baixo = v.map((x) => x.l).reduce(min);
    return (max(alto, baixo + .0001), baixo);
  }

  static double _y(double p, double alto, double faixa) => 54 + (alto - p) / faixa * 663;

  /// A altura do último preço no painel.
  static double ultimoY(List<Vela> v) {
    if (v.isEmpty) return 383;
    final (alto, baixo) = _limites(v);
    return _y(v.last.c, alto, alto - baixo);
  }

  static const _verde = Color(0xFF3DB57E), _verm = Color(0xFFE94B49);

  @override
  void paint(Canvas c, Size z) {
    // pontos da arte com a origem no canto do painel
    c.save();
    c.scale(u);
    const area = Rect.fromLTWH(0, 0, 1061, 766);
    c.clipRRect(RRect.fromRectAndRadius(area, const Radius.circular(20)));
    c.drawRect(area, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF194489), Color(0xFF173777), Color(0xFF18326C)], stops: [0, .6, 1]).createShader(area));
    if (velas.isEmpty) return c.restore();
    final (alto, baixo) = _limites(velas);
    final faixa = alto - baixo;
    double y(double p) => _y(p, alto, faixa);
    final linha = Paint()
      ..color = const Color(0x5C4673A8)
      ..strokeWidth = 2.4;
    for (var x = 98.0; x <= 937; x += 119.8) {
      c.drawLine(Offset(x, 0), Offset(x, 766), linha);
    }
    final passo = faixa <= 1.6 ? .2 : faixa / 6;
    for (var p = (baixo / passo).ceil() * passo; p < alto; p += passo) {
      c.drawLine(Offset(0, y(p)), Offset(937, y(p)), linha);
      final t = TextPainter(text: TextSpan(text: p.toStringAsFixed(2).replaceAll('.', ','), style: barlow(37, cor: const Color(0xFFA4B6CD))), textDirection: TextDirection.ltr)..layout();
      t.paint(c, Offset(1000 - t.width / 2, y(p) - t.height / 2));
      t.dispose();
    }
    final ultimo = y(velas.last.c), trac = Paint()
      ..color = const Color(0x80A4B6CD)
      ..strokeWidth = 2.4;
    for (var x = 0.0; x < 937; x += 17) {
      c.drawLine(Offset(x, ultimo), Offset(x + 9, ultimo), trac);
    }
    final n = velas.length, dx = 660 / max(1, n - 1), ate = entra * (n + 5);
    for (final (i, v) in velas.indexed) {
      final f = ((ate - i) / 5).clamp(0.0, 1.0);
      if (f <= 0) break;
      final x = 12 + i * dx, cor = (v.alta ? _verde : _verm).withValues(alpha: f), meio = y((v.o + v.c) / 2);
      double cresce(double p) => meio + (y(p) - meio) * f;
      c.drawLine(Offset(x, cresce(v.h)), Offset(x, cresce(v.l)), Paint()..color = cor..strokeWidth = 3.2);
      c.drawRect(Rect.fromLTRB(x - dx * .36, min(cresce(v.o), cresce(v.c)), x + dx * .36, max(max(cresce(v.o), cresce(v.c)), min(cresce(v.o), cresce(v.c)) + 3)), Paint()..color = cor);
    }
    if (setas > 0) {
      for (final (id, cor, sobe) in [('alta', _verde, true), ('baixa', _verm, false)]) {
        final forte = escolha == id, some = escolha != null && !forte;
        final d = sobe ? -1.0 : 1.0, a = Offset(698, ultimo + d * 20), b = Offset(906, ultimo + d * 232 * (sobe ? 1.02 : 1)), l = (b - a).distance, v = (b - a) / l;
        final k = cor.withValues(alpha: some ? .15 : 1), p = Paint()
          ..color = k
          ..strokeWidth = forte ? 11 : 7;
        // os traços andam no sentido da seta
        for (var q = (s * 22) % 21 - 21; q < l * setas - 26; q += 21) {
          final i = max(0.0, q), f = min(q + 12, l * setas - 26);
          if (f > i) c.drawLine(a + v * i, a + v * f, p);
        }
        final ponta = a + v * l * setas, lado = Offset(-v.dy, v.dx), t = forte ? 1.35 : 1.0;
        c.drawPath(
            Path()
              ..moveTo(ponta.dx, ponta.dy)
              ..lineTo((ponta - v * 42 * t + lado * 21 * t).dx, (ponta - v * 42 * t + lado * 21 * t).dy)
              ..lineTo((ponta - v * 33 * t).dx, (ponta - v * 33 * t).dy)
              ..lineTo((ponta - v * 42 * t - lado * 21 * t).dx, (ponta - v * 42 * t - lado * 21 * t).dy)
              ..close(),
            Paint()..color = k);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_GraficoAposta o) => o.entra != entra || o.setas != setas || o.s != s || o.escolha != escolha || o.velas != velas || o.u != u;
}
