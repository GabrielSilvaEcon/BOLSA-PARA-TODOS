import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'cena_arte.dart' show LetraRelevo;
import 'efeitos_home.dart' show Efeitos;
import 'pecas_ouro.dart' show barlow;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'treino/foco.dart' show FalaMentor;

/// Sem conexão: ocupa o lugar da tela que não carregou, tenta de novo pelo botão e também sozinha (8 s, 15 s e depois a cada 30 s).
/// A contagem para quando a tela não está à vista. Medidas em pontos da tela aprovada (1189 x 2576).
class SemConexao extends StatefulWidget {
  const SemConexao({super.key, required this.aoTentar, this.motivo, this.aoSair, this.sair = 'Sair da conta'});

  /// Busca de novo. Se der certo, quem chamou troca esta tela pela de verdade; se não, a contagem recomeça.
  final Future<void> Function() aoTentar;

  /// O recado do servidor, quando ele respondeu e recusou (ver motivoDoServidor): aí não é a internet.
  final String? motivo;

  /// Sair da conta (só na tela inicial).
  final VoidCallback? aoSair;
  final String sair;

  static const esperas = [8, 15, 30];

  @override
  State<SemConexao> createState() => _SemConexaoState();
}

class _SemConexaoState extends State<SemConexao> with SingleTickerProviderStateMixin {
  static const _pasta = 'assets/sem_conexao/';

  /// Segundos com a tela à vista.
  final _t = ValueNotifier<double>(0);
  Duration _antes = Duration.zero;
  late final _relogio = createTicker((d) {
    final passo = (d - _antes).inMicroseconds / 1e6;
    _antes = d;
    _t.value += min(passo, 1); // depois de ficar escondida, não desconta o tempo que passou
    if (!_tentando && _t.value >= _proxima) unawaited(_tentar());
  });
  late double _proxima = SemConexao.esperas.first.toDouble();
  int _falhas = 0;
  bool _tentando = false;

  @override
  void initState() {
    super.initState();
    _relogio.start();
  }

  @override
  void dispose() {
    _relogio.dispose();
    _t.dispose();
    super.dispose();
  }

  Future<void> _tentar() async {
    if (_tentando) return;
    setState(() => _tentando = true);
    try {
      await widget.aoTentar();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _tentando = false;
      _falhas++;
      _proxima = _t.value + SemConexao.esperas[min(_falhas, SemConexao.esperas.length - 1)];
    });
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF122962),
        child: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, bc) {
            // nos espaços baixos (dentro das abas) a sobra de cima e de baixo da arte sai da tela, e a cena segue do tamanho dos textos
            const alto = 340.0;
            final w = bc.maxWidth, h = bc.maxHeight, baixo = widget.aoSair == null ? 2440.0 : 2540.0, u = min(w / 1189, h / (baixo - alto)), folga = h - 2576 * u;
            final y0 = folga >= 0 ? folga / 2 : (h - (baixo - alto) * u) / 2 - alto * u, inteira = w <= 1189 * u + 1 && folga <= 1;
            final sala = _arte('fundo');
            return ClipRect(
              child: Stack(fit: StackFit.expand, children: [
                if (!inteira) RepaintBoundary(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10), child: Image.asset('${_pasta}fundo.webp', fit: BoxFit.cover, gaplessPlayback: true))),
                Positioned(
                  left: (w - 1189 * u) / 2,
                  top: y0,
                  width: 1189 * u,
                  height: 2576 * u,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(child: RepaintBoundary(child: inteira ? sala : _apaga(sala, lados: w > 1189 * u + 1, pontas: folga > 1))),
                    Positioned.fill(child: ValueListenableBuilder<double>(valueListenable: _t, builder: (_, t, __) => Stack(clipBehavior: Clip.none, children: _pecas(u, t, Efeitos.ligados(context) ? t : 0)))),
                  ]),
                ),
              ]),
            );
          }),
        ),
      );

  /// Some aos poucos nas beiradas, para emendar com o fundo desfocado.
  Widget _apaga(Widget f, {required bool lados, required bool pontas}) {
    Widget faixa(Widget x, Alignment a, Alignment b) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(begin: a, end: b, colors: const [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], stops: const [0, .09, .91, 1]).createShader(r),
          child: x,
        );
    if (lados) f = faixa(f, Alignment.centerLeft, Alignment.centerRight);
    return pontas ? faixa(f, Alignment.topCenter, Alignment.bottomCenter) : f;
  }

  Widget _arte(String a) => Image.asset('$_pasta$a.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true);

  /// [t] = segundos na tela; [s] = o tempo das animações (parado quando estão desligadas no aparelho).
  List<Widget> _pecas(double u, double t, double s) {
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
    final sombra = [Shadow(color: const Color(0x99000000), offset: Offset(0, 3 * u), blurRadius: 6 * u)], queda = widget.motivo == null;
    // as faíscas saltam em rajadas curtas; o símbolo no monitor pulsa e às vezes falha
    final rajada = s % 1.7, faisca = s == 0 ? 1.0 : (rajada < .9 ? .35 + .65 * (sin(s * 31) * sin(s * 17)).abs() : .12), falha = s % 4.3 > 4.05 && sin(s * 60) > 0, falta = max(1, (_proxima - t).ceil());
    return [
      em(338, 787, 510, 296, IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(8 * u), color: Color.fromRGBO(8, 11, 18, falha ? .75 : .14 - .14 * cos(s * 2.4)))))),
      em(541, 1466, 137, 224, Opacity(opacity: faisca, child: _arte('faiscas'))),
      if (queda)
        em(181, 396, 827, 127, Semantics(label: 'Sem conexão', header: true, child: _arte('titulo')))
      else
        em(120, 396, 949, 130, Semantics(label: 'Algo deu errado', header: true, child: const ExcludeSemantics(child: FittedBox(child: LetraRelevo('ALGO DEU ERRADO', tam: 110, u: 1))))),
      em(150, 552, 889, 134, FittedBox(fit: BoxFit.scaleDown, child: Text(queda ? 'O mercado não para,\nmas a internet caiu' : 'Não deu para abrir\nesta tela agora', textAlign: TextAlign.center, style: barlow(56 * u).copyWith(height: 1.18, shadows: sombra)))),
      em(
        146,
        1690,
        896,
        400,
        FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 896 * u,
            child: FalaMentor(
              u: u * .93,
              letra: 56,
              texto: widget.motivo ?? (_falhas < 2 ? 'Calma, seu saldo está seguro. Vamos tentar de novo?' : 'O servidor pode estar acordando. Às vezes leva 1 minuto.'),
            ),
          ),
        ),
      ),
      em(236, 2126, 716, 148, BotaoResultado(key: const Key('sem_conexao_tentar'), u: u, alt: 148, cor: CorResultado.verde, aoTocar: _tentando ? null : _tentar, child: FittedBox(fit: BoxFit.scaleDown, child: Text('TENTAR DE NOVO', style: barlow(66 * u, forte: true).copyWith(shadows: sombra))))),
      em(
        150,
        2326,
        889,
        74,
        FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(_tentando ? 'Tentando agora…' : 'Tentando sozinho em $falta s', key: const Key('sem_conexao_conta'), style: barlow(46 * u, cor: const Color(0xFF6FA6DC))),
          SizedBox(width: 18 * u),
          SizedBox.square(dimension: 62 * u, child: CustomPaint(painter: _Roda(s * (_tentando ? 1.4 : .7)))),
        ])),
      ),
      if (widget.aoSair != null)
        em(394, 2424, 400, 90, TextButton(key: const Key('sem_conexao_sair'), onPressed: widget.aoSair, style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap), child: Text(widget.sair, style: barlow(42 * u, cor: const Color(0xFF9DB4D2))))),
    ];
  }
}

/// A rodinha de carregar, de doze riscos.
class _Roda extends CustomPainter {
  const _Roda(this.volta);
  final double volta;

  @override
  void paint(Canvas c, Size z) {
    final r = z.width / 2, passo = (volta * 12).floor();
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6, d = Offset(sin(a), -cos(a)), forca = 1 - ((passo - i) % 12) / 12;
      c.drawLine(Offset(r, r) + d * r * .55, Offset(r, r) + d * r * .95, Paint()
        ..strokeWidth = r * .15
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF7DB4EA).withValues(alpha: .2 + .8 * forca));
    }
  }

  @override
  bool shouldRepaint(_Roda o) => o.volta != volta;
}
