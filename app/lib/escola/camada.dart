import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tour.dart' show Tour;
import 'controle.dart';
import 'passos.dart';

/// Balão do mascote da Escola (o mesmo urso do tour): título, texto, barra de progresso e os botões Voltar, Repetir, Pular e Próximo.
/// Usado no módulo do gráfico e na partida guiada.
class BalaoEscola extends StatelessWidget {
  const BalaoEscola({
    super.key,
    required this.titulo,
    required this.texto,
    required this.atual,
    required this.total,
    this.aoProximo,
    this.rotuloProximo = 'Próximo',
    this.aoVoltar,
    this.aoRepetir,
    this.aoPular,
    this.destaqueDica = false,
    this.compacto = false,
    this.repeticao = 0,
  });

  final String titulo, texto;
  final int atual, total;
  final VoidCallback? aoProximo, aoVoltar, aoRepetir, aoPular;
  final String rotuloProximo;
  final bool destaqueDica, compacto;
  final int repeticao;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: TweenAnimationBuilder<double>(
        key: ValueKey('$titulo$repeticao'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (ctx, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: 0.85 + 0.15 * v, child: child)),
        child: Container(
          padding: EdgeInsets.fromLTRB(12, compacto ? 8 : 12, 12, 6),
          decoration: decoracaoBalaoEscola(destaqueDica),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            // progresso
            Row(children: [
              Text('Passo $atual de $total', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFBFD3FF))),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: total == 0 ? 0 : atual / total),
                    duration: const Duration(milliseconds: 500),
                    builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 7, backgroundColor: const Color(0x553A6FD8), color: const Color(0xFFF7C84A)),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!compacto) ...[Image.asset('assets/home/urso_joinha.webp', height: 58), const SizedBox(width: 8)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFF7C84A))),
                  const SizedBox(height: 4),
                  Text(texto, style: TextStyle(fontSize: compacto ? 13 : 14, height: 1.3, color: Colors.white)),
                ]),
              ),
            ]),
            Row(children: [
              if (aoVoltar != null) IconButton(tooltip: 'Voltar', onPressed: aoVoltar, icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFFBFD3FF))),
              if (aoRepetir != null) IconButton(tooltip: 'Repetir explicação', onPressed: aoRepetir, icon: const Icon(Icons.replay_rounded, color: Color(0xFFBFD3FF))),
              const Spacer(),
              if (aoPular != null) TextButton(onPressed: aoPular, child: const Text('Pular', style: TextStyle(color: Color(0xFFBFD3FF)))),
              if (aoProximo != null)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF5A623), foregroundColor: const Color(0xFF3B2600)),
                  onPressed: aoProximo,
                  child: Text(rotuloProximo, style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

BoxDecoration decoracaoBalaoEscola([bool dica = false]) => BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A3A80), Color(0xFF0B1A47)]),
      border: Border.all(color: dica ? const Color(0xFF7DFFAE) : const Color(0xFFF7C84A), width: 2),
      boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 18, offset: Offset(0, 6))],
    );

/// Mãozinha apontando (sobe e desce; maior quando o jogador está com dificuldade).
class MaoEscola extends StatelessWidget {
  const MaoEscola({super.key, required this.t, this.grande = false});
  final double t;
  final bool grande;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Transform.translate(
          offset: Offset(0, t * 12),
          child: Text('👆', style: TextStyle(fontSize: grande ? 54 : 40, shadows: const [Shadow(color: Colors.black87, blurRadius: 6)])),
        ),
      );
}

/// A camada da partida guiada: escurece tudo, acende só o que é da vez (com borda dourada pulsando), aponta com a mão e
/// bloqueia o resto. Nos passos "soltos" (o mercado andando) vira só um lembrete no topo, sem bloquear nada.
class CamadaEscola extends StatefulWidget {
  const CamadaEscola({super.key, required this.controle, required this.aoPular});
  final ControleEscola controle;
  final VoidCallback aoPular;

  @override
  State<CamadaEscola> createState() => _CamadaEscolaState();
}

class _CamadaEscolaState extends State<CamadaEscola> with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
  final _chave = GlobalKey();
  Rect? _buraco;

  ControleEscola get c => widget.controle;

  @override
  void initState() {
    super.initState();
    c.addListener(_mudou);
    _pulso.addListener(_medir);
  }

  @override
  void dispose() {
    c.removeListener(_mudou);
    _pulso.dispose();
    super.dispose();
  }

  void _mudou() {
    if (mounted) setState(() {});
  }

  /// Junta os retângulos dos alvos do passo, em coordenadas desta camada.
  void _medir() {
    final caixa = _chave.currentContext?.findRenderObject();
    Rect? r;
    if (caixa is RenderBox && caixa.hasSize) {
      for (final id in c.passo.alvos) {
        final g = Tour.retangulo(id);
        if (g == null) continue;
        final l = Rect.fromPoints(caixa.globalToLocal(g.topLeft), caixa.globalToLocal(g.bottomRight));
        r = r == null ? l : r.expandToInclude(l);
      }
    }
    if (r != _buraco && mounted) setState(() => _buraco = r);
  }

  Future<void> _pular() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF10274A),
        title: const Text('Pular o treino?', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('Você pode refazer a Escola do Caçador quando quiser, pelo botão Treino na tela inicial.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Continuar aprendendo')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Pular')),
        ],
      ),
    );
    if (ok == true) widget.aoPular();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(key: _chave, child: c.terminou ? const SizedBox.shrink() : _conteudo());
  }

  Widget _conteudo() {
    final p = c.passo;
    final total = c.passos.length;
    final balao = BalaoEscola(
      titulo: c.emFoco ? '🎯 ${p.titulo}' : p.titulo,
      texto: c.emFoco ? 'É ISSO que o Mentor pediu para você treinar!\n\n${c.texto}' : c.texto,
      atual: c.i + 1,
      total: total,
      destaqueDica: c.dificuldade,
      repeticao: c.repeticao,
      compacto: p.solto,
      aoVoltar: c.i > 0 ? c.voltar : null,
      aoRepetir: c.repetir,
      aoPular: _pular,
      aoProximo: c.revisao ? c.continuar : (p.espera == null && p.velas == 0 ? c.proximo : null),
      rotuloProximo: c.revisao ? 'Continuar' : 'Próximo',
    );
    final tela = MediaQuery.sizeOf(context);
    final largura = math.min(tela.width - 20, 440.0);
    if (p.solto && !c.revisao) {
      // o mercado está andando: só o lembrete no topo, o resto da tela fica livre
      return Stack(children: [
        Positioned(top: 52, left: (tela.width - largura) / 2, width: largura, child: balao),
      ]);
    }
    final b = _buraco?.inflate(6);
    final acao = p.espera != null && !c.revisao;
    return Stack(children: [
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(animation: _pulso, builder: (_, __) => CustomPaint(painter: _Escuro(b, _pulso.value))),
        ),
      ),
      ..._bloqueios(b, tela, acao),
      if (b != null && acao)
        AnimatedBuilder(
          animation: _pulso,
          builder: (_, __) => Positioned(left: b.center.dx - 10, top: math.min(b.bottom - 8, tela.height - 80), child: MaoEscola(t: _pulso.value, grande: c.dificuldade)),
        ),
      _posicionar(balao, b, tela, largura),
    ]);
  }

  /// Nos passos de ação, só o buraco aceita toque; nos de explicação, nada no jogo responde (só o balão).
  List<Widget> _bloqueios(Rect? b, Size t, bool acao) {
    Widget bloco(Rect r) => Positioned.fromRect(rect: r, child: const AbsorbPointer(child: SizedBox.expand()));
    if (b == null || !acao) return [bloco(Offset.zero & t)];
    return [
      bloco(Rect.fromLTRB(0, 0, t.width, math.max(0, b.top))),
      bloco(Rect.fromLTRB(0, b.bottom, t.width, t.height)),
      bloco(Rect.fromLTRB(0, b.top, math.max(0, b.left), b.bottom)),
      bloco(Rect.fromLTRB(b.right, b.top, t.width, b.bottom)),
    ];
  }

  Widget _posicionar(Widget balao, Rect? b, Size t, double largura) {
    final esq = (t.width - largura) / 2;
    if (b == null) return Positioned(left: esq, width: largura, top: t.height * 0.22, child: balao);
    // o balão vai para o lado com mais espaço (acima ou abaixo do que está aceso)
    final emCima = b.center.dy > t.height / 2;
    return Positioned(
      left: esq,
      width: largura,
      top: emCima ? math.max(8, b.top - 12 - 250) : math.min(b.bottom + 64, t.height - 250),
      child: balao,
    );
  }
}

/// Fundo escuro com o buraco arredondado no que está aceso e a borda dourada pulsando.
class _Escuro extends CustomPainter {
  _Escuro(this.b, this.t);
  final Rect? b;
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final fundo = Path()..addRect(Offset.zero & s);
    const cor = Color(0xC0030A20);
    if (b == null) {
      canvas.drawPath(fundo, Paint()..color = cor);
      return;
    }
    final rr = RRect.fromRectAndRadius(b!, const Radius.circular(16));
    canvas.drawPath(Path.combine(PathOperation.difference, fundo, Path()..addRRect(rr)), Paint()..color = cor);
    canvas.drawRRect(
        rr.inflate(2 + t * 4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Color.lerp(const Color(0xFFF7C84A), const Color(0x00F7C84A), t * 0.7)!
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
  }

  @override
  bool shouldRepaint(covariant _Escuro o) => o.b != b || o.t != t;
}

/// Texto curto de cada módulo (tela de abertura).
String tituloModulo(String m) => switch (m) { 'grafico' => 'Módulo 1 · Lendo o gráfico', _ => 'Módulos 2 e 3 · Decidir e jogar' };

/// Passos do módulo do gráfico, para a barra de progresso.
int get totalGrafico => moduloGrafico.length;
