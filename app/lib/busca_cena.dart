import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'cena_arte.dart';
import 'conquistas_batalha.dart' show VitrineMedalhas;
import 'corpo_inteiro.dart';
import 'pecas_ouro.dart' show barlow;
import 'personagem/cenario.dart' show CenarioPerfil;
import 'personagem/editor_pecas.dart' show FundoPalco;
import 'personagem/personagem.dart' show personagemPadrao;
import 'resultado_paineis.dart';
import 'vs.dart';

const _niveisBot = {'Normal': 'Nível normal', 'Difícil': 'Nível difícil', 'Mestre': 'Nível mestre'};

/// O cenário do perfil que vem junto do avatar ("pg:{...}").
String cenarioDoAvatar(Object? avatar) {
  if (avatar is String && avatar.startsWith('pg:')) {
    try {
      final c = (jsonDecode(avatar.substring(3)) as Map)['cenario'];
      if (c is String && RegExp(r'^\w+$').hasMatch(c)) return c;
    } catch (_) {}
  }
  return personagemPadrao['cenario']!;
}

/// A busca de adversário: a tela partida na diagonal, você embaixo e o adversário em cima, cada um de corpo inteiro no cenário do seu perfil.
/// Medidas em pontos da tela aprovada (1170 x 2535). [entrada] vai de 0 a 1 depois que o servidor confirma o adversário: a sombra ganha rosto,
/// o cenário dele acende e o VS bate no meio.
class CenaBusca extends StatelessWidget {
  const CenaBusca({super.key, required this.titulo, required this.tempo, required this.relogio, required this.entrada, required this.avatarVoce, required this.adv, required this.voce, required this.rodape, this.nomeVoce, this.claVoce, this.parada = false});
  final String titulo, tempo;

  /// Segundos desde que a tela abriu.
  final ValueNotifier<double> relogio;
  final Animation<double> entrada;
  final Object? avatarVoce;

  /// O que o aparelho já sabe de você, enquanto o servidor não manda o confronto.
  final String? nomeVoce, claVoce;

  /// Os dois jogadores do confronto; null enquanto o servidor não confirma (nada é inventado).
  final Map? voce, adv;

  /// Cancelar (ou o erro), com a escala da tela.
  final Widget Function(double u) rodape;

  /// A busca acabou sem adversário.
  final bool parada;

  static const _chaoAdv = 1185.0, _chaoVoce = 2130.0;

  // os cabelos por que a sombra passa enquanto procura
  static const _sombras = ['long05', 'short16', 'long19', 'short04', 'long12', 'short09'];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bc) {
        final w = bc.maxWidth, h = bc.maxHeight, pad = MediaQuery.paddingOf(context);
        // a cena inteira cabe na tela: em aparelho baixo encolhe; em aparelho alto sobra cenário em cima e embaixo
        final u = min(w / 1170, (h - pad.bottom * .5) / (2535 - (pad.top > 0 ? 40 : 0))), y0 = max((h - pad.bottom * .5 - 2535 * u) / 2, pad.top - 90 * u), x0 = (w - 1170 * u) / 2;
        double fase(double a, double b, [Curve cv = Curves.linear]) => cv.transform(((entrada.value - a) / (b - a)).clamp(0.0, 1.0));
        final meu = voce?['avatar_img'] ?? avatarVoce, cenAdv = adv == null ? null : adv!['bot'] == true ? 'centro' : cenarioDoAvatar(adv!['avatar_img']); // o BOT não tem perfil: fica na cidade
        final corte = (y0 + 1330 * u, y0 + 1150 * u); // altura da linha na esquerda e na direita
        // os cenários não mudam a cada quadro
        Widget cenario(String id, double topo, double alt) => Positioned(
            left: 0, right: 0, top: topo, height: alt, child: RepaintBoundary(child: CenarioPerfil(id, desenho: (calmo) => FundoPalco(max(w / 1125, alt / 675), calmo: calmo))));
        final meuCenario = cenario(cenarioDoAvatar(meu), corte.$2 - 30 * u, h - corte.$2 + 30 * u), cenarioCidade = cenario('centro', 0, corte.$1 + 10 * u), cenarioDele = cenAdv == null ? null : cenario(cenAdv, 0, corte.$1 + 10 * u);
        Widget veu(List<double> p, List<Color> c) => Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: p, colors: c))));
        const noite = Color(0xFF0A1430), nada = Color(0x000A1430);
        return ColoredBox(
          color: noite,
          child: Stack(clipBehavior: Clip.hardEdge, children: [
            AnimatedBuilder(
              animation: Listenable.merge([relogio, entrada]),
              builder: (context, _) {
                final t = relogio.value, bate = fase(.53, .60), treme = (sin(fase(.03, .22) * pi) * 5 + (bate > 0 ? (1 - bate) * 16 : 0)) * u;
                final some = 1 - fase(0, .10), clarao = sin(fase(.13, .34) * pi), revela = adv == null ? 0.0 : fase(.2, .32);
                return Transform.translate(
                  offset: Offset(sin(t * 71) * treme, cos(t * 59) * treme),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(
                      child: ClipPath(
                        clipper: _Metade(corte, true),
                        child: Stack(children: [
                          cenarioCidade,
                          const Positioned.fill(child: ColoredBox(color: Color(0xD90A1430))),
                          if (cenarioDele != null && revela > 0) Positioned.fill(child: Opacity(opacity: revela, child: Stack(children: [cenarioDele]))),
                          veu(const [0, .1, .2, 1], const [Color(0xE60A1430), Color(0x990A1430), nada, nada]),
                        ]),
                      ),
                    ),
                    Positioned.fill(
                      child: ClipPath(
                        clipper: _Metade(corte, false),
                        child: Stack(children: [meuCenario, veu(const [0, .8, 1], const [nada, nada, Color(0xF20A1430)])]),
                      ),
                    ),
                    Positioned.fill(child: CustomPaint(painter: _Raio(t, u, corte, parada ? .4 : 1))),
                    Positioned(
                      left: x0,
                      top: y0,
                      width: 1170 * u,
                      height: 2535 * u,
                      child: Stack(clipBehavior: Clip.none, children: [
                        ..._adversario(t, u, revela),
                        if (clarao > 0)
                          Positioned(
                            left: 230 * u,
                            top: 150 * u,
                            width: 1200 * u,
                            height: 1200 * u,
                            child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Colors.white.withValues(alpha: clarao), Colors.white.withValues(alpha: .85 * clarao), const Color(0xFFFFE3A0).withValues(alpha: .45 * clarao), const Color(0x00FFC94A)], stops: const [0, .3, .55, 1])))),
                          ),
                        _sombra(u, 340, _chaoVoce),
                        _corpo(u, 340, _chaoVoce, meu, key: const Key('busca_voce')),
                        if (some > 0 && adv == null && tempo.isNotEmpty)
                          Positioned(
                            left: 50 * u,
                            width: 500 * u,
                            top: 540 * u,
                            child: Column(children: [
                              LetraRelevo(tempo, tam: 150, u: u),
                              SizedBox(height: 8 * u),
                              Text('Se ninguém aparecer, você enfrenta um BOT, um adversário do próprio jogo.', textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: _leve(u, 40)),
                            ]),
                          ),
                        if (adv != null) _placa(u, x0, 380, '${adv!['nome'] ?? 'Adversário'}', adv!, 'rival', fase(.30, .42, Curves.easeOutCubic)),
                        _placa(u, x0, 1880, '${voce?['nome'] ?? nomeVoce ?? 'Você'}', voce ?? {'cla': claVoce}, 'eu', 1),
                        if (adv != null && entrada.value > .44) Positioned(left: (585 - 270) * u, top: (1240 - 270 * SimboloVs.proporcao) * u, child: IgnorePointer(child: SimboloVs(largura: 540 * u, batida: fase(.44, .66)))),
                        _titulo(t, u),
                      ]),
                    ),
                  ]),
                );
              },
            ),
            Positioned(left: x0, top: y0, width: 1170 * u, height: 2535 * u, child: rodape(u)),
          ]),
        );
      });

  static TextStyle _leve(double u, double tam) => barlow(tam * u, forte: true).copyWith(height: 1.15, shadows: [Shadow(color: const Color(0xE6000000), blurRadius: 10 * u), Shadow(color: const Color(0xB3000000), offset: Offset(0, 2 * u), blurRadius: 3 * u)]);

  /// Enquanto procura, a lupa passeia ao lado do título.
  Widget _titulo(double t, double u) {
    final procura = adv == null && !parada;
    return Positioned(
      left: 40 * u,
      right: 40 * u,
      top: 100 * u,
      height: 140 * u,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (procura) ...[
            Transform.translate(offset: Offset(cos(t * 2.4) * 7 * u, sin(t * 2.4) * 7 * u), child: CustomPaint(key: const Key('busca_lupa'), size: Size.square(130 * u), painter: const _Lupa())),
            SizedBox(width: 26 * u),
          ],
          LetraRelevo(titulo, tam: 104, u: u, cores: letraPrata, altura: .99),
        ]),
      ),
    );
  }

  /// O corpo inteiro com os pés em ([x], [chao]).
  Widget _corpo(double u, double x, double chao, Object? avatar, {Key? key}) {
    const m = Movimento.pronto;
    final e = .92 * u, z = CorpoInteiro.tamanho(m, e), pes = CorpoInteiro.pes(m, e);
    return Positioned(left: x * u - pes.dx, top: chao * u - pes.dy, width: z.width, height: z.height, child: CorpoInteiro(key: key, movimento: m, avatar: avatar, tempo: relogio, escala: e));
  }

  Widget _sombra(double u, double x, double chao) =>
      Positioned(left: (x - 200) * u, top: (chao - 32) * u, width: 400 * u, height: 58 * u, child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.all(Radius.elliptical(200 * u, 29 * u)), color: const Color(0x73000000))));

  List<Widget> _adversario(double t, double u, double revela) {
    final vez = (t / .8).floor(), troca = (t / .8) % 1;
    // a sombra "embaralha" no instante em que muda de forma
    final falha = adv == null && !parada && troca < .14 ? sin(troca / .14 * pi) : 0.0;
    return [
      _sombra(u, 830, _chaoAdv),
      if (revela < 1)
        Positioned.fill(
          child: Transform.translate(
            offset: Offset(falha * 14 * u * (vez.isEven ? 1 : -1), 0),
            child: Opacity(
              opacity: (1 - falha * .6) * (1 - revela),
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(Color(0xFF040914), BlendMode.srcIn),
                child: Stack(clipBehavior: Clip.none, children: [_corpo(u, 830, _chaoAdv, 'pg:{"cabelo":"${_sombras[vez % _sombras.length]}"}')]),
              ),
            ),
          ),
        ),
      if (revela > 0) Positioned.fill(child: Opacity(opacity: revela, child: Stack(clipBehavior: Clip.none, children: [_corpo(u, 830, _chaoAdv, adv!['avatar_img'], key: const Key('busca_adv'))]))),
      if (adv == null) Positioned(left: 700 * u, width: 260 * u, top: (610 + (parada ? 0 : 8 * sin(t * 2.2))) * u, child: Opacity(opacity: parada ? .4 : 1, child: LetraRelevo('?', tam: 260, u: u))),
    ];
  }

  /// A faixa presa na borda da tela com o nome e o clã (ou o aviso de que é um BOT); embaixo dela, as medalhas que a pessoa escolheu mostrar.
  /// A do adversário vem da esquerda, em cima; a sua, da direita, no chão. [x0] é a sobra de tela ao lado da cena (tablet e dobrável).
  Widget _placa(double u, double x0, double y, String nome, Map j, String quem, double k) {
    final eu = quem == 'eu', cla = j['cla'], lado = eu ? 1 : -1, larg = 550 * u + x0, sobra = 60 * u; // a sobra cobre o tremor da batida
    Widget linha(Text t) => FittedBox(fit: BoxFit.scaleDown, alignment: eu ? Alignment.centerRight : Alignment.centerLeft, child: t);
    final bot = j['bot'] == true;
    return Positioned(
      left: (eu ? 620 * u : -x0 - sobra) + lado * (1 - k) * larg,
      top: y * u,
      width: larg + sobra,
      child: Opacity(
        opacity: k.clamp(0.0, 1.0),
        child: Column(crossAxisAlignment: eu ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          CustomPaint(
            painter: _FaixaNome(u, eu),
            child: Container(
              width: larg + sobra,
              constraints: BoxConstraints(minHeight: 130 * u),
              padding: EdgeInsets.fromLTRB(eu ? 74 * u : x0 * .4 + sobra + 44 * u, 16 * u, eu ? x0 * .4 + sobra + 44 * u : 74 * u, 18 * u),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, crossAxisAlignment: eu ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                linha(Text(nome, maxLines: 1, textScaler: TextScaler.noScaling, style: barlow(76 * u, forte: true).copyWith(height: 1.1, shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, 3 * u), blurRadius: 4 * u)]))),
                if (bot)
                  Column(key: const Key('busca_bot'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                    linha(Text('ADVERSÁRIO DO JOGO', textScaler: TextScaler.noScaling, style: _leve(u, 42).copyWith(color: const Color(0xFFFFD98A)))),
                    if (_niveisBot[j['bot_nivel']] case final n?) linha(Text(n, textScaler: TextScaler.noScaling, style: _leve(u, 40))),
                  ])
                else if (cla is String && cla.isNotEmpty)
                  linha(Text(cla, key: Key('busca_cla_$quem'), maxLines: 1, textScaler: TextScaler.noScaling, style: _leve(u, 42).copyWith(color: const Color(0xFFFFD98A)))),
              ]),
            ),
          ),
          if ((j['vitrine'] as List?)?.isNotEmpty ?? false)
            Padding(padding: EdgeInsets.fromLTRB(x0 * .4 + sobra + 44 * u, 14 * u, x0 * .4 + sobra + 44 * u, 0), child: VitrineMedalhas(key: Key('vitrine_confronto_$quem'), itens: j['vitrine'] as List, tamanho: 16)),
        ]),
      ),
    );
  }
}

/// O fundo da faixa do nome: azul (você) ou vermelho (adversário), cortado na diagonal do lado de dentro, com fio dourado.
class _FaixaNome extends CustomPainter {
  const _FaixaNome(this.u, this.eu);
  final double u;
  final bool eu;

  @override
  void paint(Canvas c, Size s) {
    final d = 46 * u, a = Offset.zero & s;
    final forma = eu ? (Path()..addPolygon([Offset(d, 0), Offset(s.width, 0), Offset(s.width, s.height), Offset(0, s.height)], true)) : (Path()..addPolygon([Offset.zero, Offset(s.width, 0), Offset(s.width - d, s.height), Offset(0, s.height)], true));
    c.drawShadow(forma, const Color(0xFF000000), 6 * u, true);
    c.drawPath(forma, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: eu ? const [Color(0xFF2C63DE), Color(0xFF153A94)] : const [Color(0xFFD23B45), Color(0xFF7E1824)]).createShader(a));
    c.drawPath(
        forma,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * u
          ..strokeJoin = StrokeJoin.round
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE7A6), Color(0xFFD0922F)]).createShader(a));
  }

  @override
  bool shouldRepaint(_FaixaNome o) => o.u != u || o.eu != eu;
}

/// Metade de cima ou de baixo da tela, cortada na diagonal. [y] = altura do corte na esquerda e na direita.
class _Metade extends CustomClipper<Path> {
  const _Metade(this.y, this.cima);
  final (double, double) y;
  final bool cima;

  @override
  Path getClip(Size z) => Path()
    ..moveTo(0, y.$1)
    ..lineTo(z.width, y.$2)
    ..lineTo(z.width, cima ? 0 : z.height)
    ..lineTo(0, cima ? 0 : z.height)
    ..close();

  @override
  bool shouldReclip(_Metade o) => o.y != y || o.cima != cima;
}

/// A linha de energia que separa os dois lados, com faíscas que mudam várias vezes por segundo.
class _Raio extends CustomPainter {
  const _Raio(this.t, this.u, this.y, this.forca);
  final double t, u, forca;
  final (double, double) y;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset(-30 * u, y.$1 + 5 * u), b = Offset(z.width + 30 * u, y.$2 - 5 * u), pulso = (.8 + .2 * sin(t * 5)) * forca;
    void fio(Path p, double larg, Color cor, [double borra = 0]) => c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = larg * u
          ..color = cor
          ..maskFilter = borra > 0 ? MaskFilter.blur(BlurStyle.normal, borra * u) : null);
    final reta = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    fio(reta, 38, const Color(0xFFFFB52E).withValues(alpha: .75 * pulso), 18);
    fio(reta, 11, Color.lerp(const Color(0xFFB98A3A), const Color(0xFFFFEDB4), pulso)!);
    if (forca < 1) return;
    final g = Random((t * 9).floor() * 7 + 3);
    for (var i = 0; i < 4; i++) {
      final k = g.nextDouble() * .8, p = Path();
      for (var j = 0; j <= 7; j++) {
        final o = Offset.lerp(a, b, k + j * .03)! + Offset(0, j == 0 || j == 7 ? 0 : (g.nextDouble() - .5) * 74 * u);
        j == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      fio(p, 10, const Color(0x80FFC24A), 6);
      fio(p, 3.5, const Color(0xF2FFF3CF));
    }
  }

  @override
  bool shouldRepaint(_Raio o) => o.t != t || o.u != u || o.y != y || o.forca != forca;
}

/// A lupa dourada ao lado de "PROCURANDO".
class _Lupa extends CustomPainter {
  const _Lupa();

  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 100, m = Offset(42 * k, 42 * k), cabo = (Offset(67 * k, 67 * k), Offset(88 * k, 88 * k)), lente = Rect.fromCircle(center: m, radius: 30 * k);
    Paint traco(double larg) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = larg * k;
    final luz = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFEDB0), Color(0xFFF4C64F), Color(0xFFB87A1E)]).createShader(Offset.zero & s);
    c.drawLine(cabo.$1, cabo.$2, traco(22)..color = const Color(0xFF2A1C05));
    c.drawCircle(m, 30 * k, traco(17)..color = const Color(0xFF2A1C05));
    c.drawLine(cabo.$1, cabo.$2, traco(14)..shader = luz);
    c.drawCircle(m, 30 * k, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.5), colors: [Color(0xCCBFE9FF), Color(0x665AB4F0), Color(0x99245E9E)]).createShader(lente));
    c.drawCircle(m, 30 * k, traco(9)..shader = luz);
    c.drawArc(lente.deflate(11 * k), 3.4, 1.1, false, traco(5)..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Lupa o) => false;
}

/// Os risquinhos de luz em volta da lâmpada (centro 37 pontos à direita).
class _RaiosLampada extends CustomPainter {
  const _RaiosLampada(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    for (var i = 0; i < 7; i++) {
      final d = Offset.fromDirection(-pi + pi * i / 6), o = Offset(37 * u, -6 * u);
      c.drawLine(o + d * 37 * u, o + d * 48 * u, Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5 * u
        ..color = const Color(0xFFFFC949));
    }
  }

  @override
  bool shouldRepaint(_RaiosLampada o) => o.u != u;
}

/// A dica do dia, na faixa com a lâmpada.
class FaixaDica extends StatelessWidget {
  const FaixaDica({super.key, required this.u, required this.texto, this.erro = false});
  final double u;
  final String texto;
  final bool erro;

  @override
  Widget build(BuildContext context) => PainelResultado(
        u: u,
        alt: 164,
        child: Padding(
          padding: EdgeInsets.fromLTRB(44 * u, 14 * u, 40 * u, 14 * u),
          child: Row(children: [
            if (!erro) CustomPaint(painter: _RaiosLampada(u)),
            Icon(erro ? Icons.wifi_off_rounded : Icons.lightbulb_rounded, size: 74 * u, color: erro ? const Color(0xFFFF8F8F) : const Color(0xFFFFC949), shadows: [Shadow(color: erro ? const Color(0x99FF5050) : const Color(0xCCFFB01F), blurRadius: 26 * u)]),
            SizedBox(width: 34 * u),
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: SizedBox(width: c.maxWidth, child: Text(texto, key: erro ? const Key('busca_erro') : const Key('portal_dica'), textScaler: TextScaler.noScaling, style: barlow(44 * u, cor: const Color(0xFFE9EEF6))))),
              ),
            ),
          ]),
        ),
      );
}
