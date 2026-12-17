import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../som.dart';
import 'guerra_neon.dart';

/// Tema "bolsa" da guerra de clãs: o SINO DO PREGÃO abre cada dia de guerra e o GRÁFICO DA GUERRA mostra os pontos dos dois clãs como duas linhas de cotação.

bool _semAnimacao(BuildContext c) => MediaQuery.maybeOf(c)?.disableAnimations ?? false;

/// Mostra o sino uma vez por dia de guerra (guarda no aparelho que já mostrou). Falha ao ler/gravar a preferência: não mostra (nunca trava a tela).
Future<void> sinoSeNovo(BuildContext context, {required String guerraId, required String dia, required String meu, required String adv, num placarMeu = 0, num placarAdv = 0}) async {
  final chave = 'sino_guerra_${guerraId}_$dia';
  try {
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool(chave) == true) return;
    await sp.setBool(chave, true);
  } catch (_) {
    return;
  }
  if (!context.mounted) return;
  await abrirSinoPregao(context, dia: dia, meu: meu, adv: adv, placarMeu: placarMeu, placarAdv: placarAdv);
}

Future<void> abrirSinoPregao(BuildContext context, {required String dia, required String meu, required String adv, num placarMeu = 0, num placarAdv = 0}) {
  Som.tocar('sino');
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: const Color(0xF2020818),
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (ctx, _, __) => SinoPregao(dia: dia, meu: meu, adv: adv, placarMeu: placarMeu, placarAdv: placarAdv),
  );
}

class SinoPregao extends StatefulWidget {
  const SinoPregao({super.key, required this.dia, required this.meu, required this.adv, this.placarMeu = 0, this.placarAdv = 0});
  final String dia, meu, adv;
  final num placarMeu, placarAdv;

  @override
  State<SinoPregao> createState() => _SinoPregaoState();
}

class _SinoPregaoState extends State<SinoPregao> with TickerProviderStateMixin {
  late final _sino = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  late final _fita = AnimationController(vsync: this, duration: const Duration(seconds: 9));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_semAnimacao(context)) {
      _sino.value = 1;
    } else if (!_sino.isAnimating && _sino.value == 0) {
      _sino.forward();
      _fita.repeat();
    }
  }

  @override
  void dispose() {
    _sino.dispose();
    _fita.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dia2 = widget.dia == 'domingo';
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: Column(children: [
            const Spacer(flex: 2),
            SizedBox(
              height: 240,
              child: AnimatedBuilder(
                animation: _sino,
                builder: (_, __) {
                  final t = _sino.value;
                  final angulo = .45 * sin(t * pi * 7) * exp(-3.2 * t);                       // balança forte e vai parando
                  return Stack(alignment: Alignment.center, children: [
                    for (var i = 0; i < 3; i++) _onda(((t * 3 - i * .35) % 1.0).clamp(0.0, 1.0), t < .95),
                    Transform.rotate(
                      angle: angulo,
                      alignment: Alignment.topCenter,
                      child: Icon(Icons.notifications_active_rounded,
                          key: const Key('sino_pregao'), size: 150, color: GCor.ouro, shadows: [Shadow(color: GCor.ouro.withValues(alpha: .8), blurRadius: 30)]),
                    ),
                  ]);
                },
              ),
            ),
            const SizedBox(height: 8),
            const Text('PREGÃO DA GUERRA\nABERTO!',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Baloo2', fontSize: 38, height: 1.0, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: GCor.ouro, blurRadius: 18)])),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: gNeon(borda: dia2 ? GCor.roxo : GCor.verde),
              child: Text(dia2 ? 'DIA 2 · os classificados decidem' : 'DIA 1 · todos os escalados jogam',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            const Spacer(flex: 2),
            _letreiro(),
            const SizedBox(height: 18),
            const Text('Toque para entrar', style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 18),
          ]),
        ),
      ),
    );
  }

  Widget _onda(double p, bool visivel) => IgnorePointer(
        child: Opacity(
          opacity: visivel ? (1 - p) * .7 : 0,
          child: Container(
            width: 120 + 200 * p,
            height: 120 + 200 * p,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: GCor.ouro, width: 3 * (1 - p) + .5)),
          ),
        ),
      );

  /// Letreiro de cotações (como o painel da bolsa) com as siglas e o placar dos dois clãs, passando sem parar.
  Widget _letreiro() {
    Widget cot(String sigla, num v, bool sobe) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('[$sigla]', style: const TextStyle(fontFamily: 'Nunito', color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(width: 6),
            Text(v.toStringAsFixed(v % 1 == 0 ? 0 : 1), style: TextStyle(fontFamily: 'Nunito', color: sobe ? GCor.verde : GCor.vermelho, fontWeight: FontWeight.w900, fontSize: 16)),
            Icon(sobe ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: sobe ? GCor.verde : GCor.vermelho, size: 26),
          ]),
        );
    final lider = widget.placarMeu >= widget.placarAdv;
    final bloco = Row(mainAxisSize: MainAxisSize.min, children: [
      cot(widget.meu, widget.placarMeu, lider),
      const Icon(Icons.circle, size: 5, color: Colors.white38),
      cot(widget.adv, widget.placarAdv, !lider || widget.placarMeu == widget.placarAdv),
      const Icon(Icons.circle, size: 5, color: Colors.white38),
    ]);
    return Container(
      key: const Key('letreiro_pregao'),
      height: 40,
      decoration: const BoxDecoration(
        color: Color(0xFF050C1E),
        border: Border.symmetric(horizontal: BorderSide(color: GCor.ouro, width: 1.5)),
      ),
      child: ClipRect(
        child: LayoutBuilder(builder: (_, c) {
          return AnimatedBuilder(
            animation: _fita,
            builder: (_, __) => OverflowBox(
              alignment: Alignment.centerLeft,
              maxWidth: double.infinity,
              child: Transform.translate(
                offset: Offset(-_fita.value * c.maxWidth, 0),
                child: Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 6; i++) bloco]),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Gráfico da guerra: o placar acumulado de cada clã ao longo do tempo, como duas linhas de cotação (azul = meu clã, vermelho = adversário).
/// `serie` vem do servidor: {clanId: [[iso, total], ...]}. As linhas "nascem" juntas no zero e o líder ganha uma coroa na ponta.
class GraficoGuerra extends StatefulWidget {
  const GraficoGuerra({super.key, required this.serie, required this.meu, required this.adv, required this.siglaMeu, required this.siglaAdv, this.inicio});
  final Map serie;
  final String meu, adv, siglaMeu, siglaAdv;
  final String? inicio;

  @override
  State<GraficoGuerra> createState() => _GraficoGuerraState();
}

class _GraficoGuerraState extends State<GraficoGuerra> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_semAnimacao(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  List<(DateTime, double)> _pontos(String id) {
    final out = <(DateTime, double)>[];
    for (final p in (widget.serie[id] as List?) ?? const []) {
      final l = p as List;
      final d = DateTime.tryParse('${l[0]}');
      if (d != null) out.add((d, (l[1] as num).toDouble()));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final a = _pontos(widget.meu), b = _pontos(widget.adv);
    final vA = a.isEmpty ? 0.0 : a.last.$2, vB = b.isEmpty ? 0.0 : b.last.$2;
    return Container(
      key: const Key('grafico_guerra'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: gNeon(borda: GCor.ouro, brilho: .3),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.candlestick_chart_rounded, color: GCor.ouro, size: 20),
          const SizedBox(width: 6),
          const Expanded(child: Text('PREGÃO DA GUERRA', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1))),
          _legenda(widget.siglaMeu, GCor.azul),
          const SizedBox(width: 10),
          _legenda(widget.siglaAdv, GCor.vermelho),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: 170,
          child: a.isEmpty && b.isEmpty
              ? const Center(
                  child: Text('As linhas começam a andar no primeiro gráfico jogado.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12.5)))
              : AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => CustomPaint(
                    size: Size.infinite,
                    painter: _PintorGuerra(a: a, b: b, inicio: DateTime.tryParse(widget.inicio ?? ''), progresso: Curves.easeOutCubic.transform(_c.value), liderA: vA >= vB, empate: vA == vB),
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _legenda(String sigla, Color cor) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: 4, decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 4),
        Text(sigla, style: TextStyle(color: cor, fontWeight: FontWeight.w900, fontSize: 12.5)),
      ]);
}

class _PintorGuerra extends CustomPainter {
  _PintorGuerra({required this.a, required this.b, required this.inicio, required this.progresso, required this.liderA, required this.empate});
  final List<(DateTime, double)> a, b;
  final DateTime? inicio;
  final double progresso;
  final bool liderA, empate;

  @override
  void paint(Canvas canvas, Size s) {
    final todos = [...a, ...b];
    final t0 = inicio ?? todos.map((p) => p.$1).reduce((x, y) => x.isBefore(y) ? x : y);
    var t1 = todos.map((p) => p.$1).reduce((x, y) => x.isAfter(y) ? x : y);
    if (!t1.isAfter(t0)) t1 = t0.add(const Duration(minutes: 1));
    var lo = 0.0, hi = 0.0;
    for (final p in todos) {
      lo = min(lo, p.$2);
      hi = max(hi, p.$2);
    }
    if (hi - lo < 1) hi = lo + 1;
    final margem = (hi - lo) * .12;
    lo -= margem;
    hi += margem;
    const esq = 4.0, dir = 34.0;
    final w = s.width - esq - dir, h = s.height;
    double x(DateTime d) => esq + w * (d.difference(t0).inSeconds / t1.difference(t0).inSeconds).clamp(0.0, 1.0);
    double y(double v) => h - (v - lo) / (hi - lo) * h;

    final grade = Paint()..color = Colors.white.withValues(alpha: .07)..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(esq, h * i / 4), Offset(esq + w, h * i / 4), grade);
    }
    final zero = Paint()..color = Colors.white.withValues(alpha: .25)..strokeWidth = 1;
    canvas.drawLine(Offset(esq, y(0)), Offset(esq + w, y(0)), zero);

    void linha(List<(DateTime, double)> ps, Color cor, bool lider) {
      final pts = <Offset>[Offset(esq, y(0)), for (final p in ps) Offset(x(p.$1), y(p.$2))];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i - 1].dy);                                                     // degrau, como o placar que só muda a cada gráfico jogado
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      final metrica = path.computeMetrics().toList();
      final parcial = Path();
      Offset? ponta;
      for (final m in metrica) {
        final l = m.length * progresso;
        parcial.addPath(m.extractPath(0, l), Offset.zero);
        ponta = m.getTangentForOffset(l)?.position;
      }
      canvas.drawPath(parcial, Paint()..color = cor.withValues(alpha: .35)..strokeWidth = 7..style = PaintingStyle.stroke..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      canvas.drawPath(parcial, Paint()..color = cor..strokeWidth = 3..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round);
      if (ponta == null) return;
      canvas.drawCircle(ponta, 5.5, Paint()..color = cor);
      canvas.drawCircle(ponta, 2.5, Paint()..color = Colors.white);
      if (lider && !empate && progresso >= .98) {
        final coroa = TextPainter(
          text: TextSpan(text: String.fromCharCode(Icons.workspace_premium_rounded.codePoint), style: TextStyle(fontFamily: Icons.workspace_premium_rounded.fontFamily, package: Icons.workspace_premium_rounded.fontPackage, fontSize: 22, color: GCor.ouro)),
          textDirection: TextDirection.ltr,
        )..layout();
        coroa.paint(canvas, ponta + Offset(-coroa.width / 2, -coroa.height - 6));
      }
    }

    // quem está atrás é desenhado primeiro, o líder por cima
    if (liderA) {
      linha(b, GCor.vermelho, false);
      linha(a, GCor.azul, true);
    } else {
      linha(a, GCor.azul, false);
      linha(b, GCor.vermelho, true);
    }
  }

  @override
  bool shouldRepaint(_PintorGuerra o) => o.progresso != progresso || o.a != a || o.b != b;
}
