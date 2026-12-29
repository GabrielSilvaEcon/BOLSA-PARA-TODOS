import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'avisos_batalha.dart';
import 'mesa/golpe_especial.dart' show duracaoFimGolpe;
import 'som.dart';

/// Fechamento do pregão na partida (só visual: não muda nada do jogo).
/// - aos 30 s: aviso grande "RETA FINAL · LUCRO 2X NO PLACAR";
/// - dos 30 s em diante: selo dourado "RETA FINAL · 2X" piscando (o 2x vale só no placar da batalha, não no ranking);
/// - 10…1: números grandes caindo com tique;
/// - quando o replay acaba: "MERCADO FECHADO!" com o sino.
/// Enquanto o poder de um setup ocupa a tela (partida pausada e o final da animação), nada disto aparece: volta logo depois.
/// A tela chama [AvisoFechamentoState.atualizar] com o retrato da mesa a cada consulta.
class AvisoFechamento extends StatefulWidget {
  const AvisoFechamento({super.key});

  @override
  State<AvisoFechamento> createState() => AvisoFechamentoState();
}

class AvisoFechamentoState extends State<AvisoFechamento> {
  int? _segAnt; // segundos da consulta anterior (no replay)
  String? _fase; // fase_key do replay em curso
  bool _faixa = false; // RETA FINAL passando
  int _idFaixa = 0, _idNum = 0;
  int? _num;
  bool _leilao = false, _fechado = false;
  bool _poder = false, _faixaDepois = false; // o poder do setup está na tela; a faixa da RETA FINAL espera ele acabar
  Timer? _fimPoder;
  final _timers = <Timer>[];

  void _depois(int ms, VoidCallback f) => _timers.add(Timer(Duration(milliseconds: ms), () {
        if (mounted) setState(f);
      }));

  @override
  void dispose() {
    _fimPoder?.cancel();
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _cobre(bool pausada) {
    if (pausada) {
      _fimPoder?.cancel();
      _fimPoder = null;
      if (!_poder) setState(() => _poder = true);
    } else if (_poder && _fimPoder == null) {
      _fimPoder = Timer(duracaoFimGolpe, () {
        _fimPoder = null;
        if (!mounted) return;
        setState(() => _poder = false);
        if (_faixaDepois) _mostraFaixa();
      });
    }
  }

  void _mostraFaixa() {
    _faixaDepois = _poder;
    if (_poder) return;
    final id = ++_idFaixa;
    setState(() => _faixa = true);
    Som.tocar('toque');
    HapticFeedback.mediumImpact();
    _depois(2200, () {
      if (_idFaixa == id) _faixa = false;
    });
  }

  void atualizar(Map<String, dynamic> tela) {
    if (!mounted) return;
    final modo = tela['modo'];
    final seg = (tela['seg'] as num?)?.toInt() ?? 0;
    final fase = '${tela['fase_key'] ?? ''}';
    if (modo != 'replay') {
      _fimPoder?.cancel();
      _fimPoder = null;
      _poder = _faixaDepois = false;
      // o replay acabou agora: mercado fechado
      if (_segAnt != null && _fase != null && !_fechado) {
        setState(() {
          _fechado = true;
          _leilao = false;
          _num = null;
          _faixa = false;
        });
        Som.tocar('sino');
        HapticFeedback.heavyImpact();
        _depois(2400, () => _fechado = false);
      }
      _segAnt = null;
      _fase = null;
      if (_leilao) setState(() => _leilao = false);
      return;
    }
    if (fase != _fase) {
      _fase = fase;
      _segAnt = null;
      _fechado = false;
    }
    _cobre(tela['pausada'] == true);
    if (tela['pausada'] == true) return; // setup aberto: o relógio do servidor está parado
    final ant = _segAnt;
    _segAnt = seg;
    if (seg <= 0) return;
    final leilao = seg <= 30 && (ant ?? 0) > 0;
    if (leilao != _leilao) setState(() => _leilao = leilao);
    if (ant == null || seg >= ant) return;
    if (ant > 30 && seg <= 30 && seg > 10) {
      _mostraFaixa();
    } else if (seg <= 10) {
      final id = ++_idNum;
      setState(() {
        _faixa = _faixaDepois = false;
        _num = seg;
      });
      Som.tocar('tique');
      if (seg <= 3) HapticFeedback.selectionClick();
      _depois(900, () {
        if (_idNum == id) _num = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_poder) return const SizedBox.shrink();
    return IgnorePointer(
      child: Stack(children: [
        if (_leilao && !_fechado) const Positioned(left: 0, right: 0, top: 100, child: Center(child: _SeloLeilao())),
        if (_faixa)
          Center(
            child: FaixaQuePassa(key: ValueKey(_idFaixa), child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: FaixaGrande(AvisoGrande.retaFinal, key: Key('aviso_fechamento')))),
          ),
        if (_num != null && !_fechado) Center(child: _Numero(key: ValueKey('n$_idNum'), n: _num!)),
        if (_fechado)
          const Center(
            child: FaixaQueBate(ms: 2300, child: Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: FaixaGrande(AvisoGrande.fechado, key: Key('mercado_fechado')))),
          ),
      ]),
    );
  }
}

/// Número grande da contagem final: cai grande e encolhe, com brilho vermelho nos 3 últimos.
class _Numero extends StatelessWidget {
  const _Numero({super.key, required this.n});
  final int n;

  @override
  Widget build(BuildContext context) {
    final fim = n <= 3, brilho = fim ? const Color(0xFFFF4040) : const Color(0xFFFFB01F);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 850),
      builder: (_, t, c) {
        final esc = 1.8 - 0.8 * Curves.easeOutBack.transform((t / 0.35).clamp(0.0, 1.0));
        final op = t < 0.75 ? 1.0 : 1 - (t - 0.75) / 0.25;
        return CustomPaint(painter: _Onda(t, brilho), child: Opacity(opacity: op.clamp(0.0, 1.0), child: Transform.scale(scale: esc, child: c)));
      },
      child: fim
          ? LetraDeOuro('$n', key: const Key('contagem_fechamento'), tam: 130, cores: const [Color(0xFFFFD9CF), Color(0xFFFF6A55), Color(0xFFC41F2B)], contorno: const Color(0xFF3A0408), brilho: brilho)
          : LetraDeOuro('$n', key: const Key('contagem_fechamento'), tam: 116),
    );
  }
}

/// O anel de luz que abre a cada batida da contagem.
class _Onda extends CustomPainter {
  const _Onda(this.t, this.cor);
  final double t;
  final Color cor;

  @override
  void paint(Canvas c, Size z) {
    final f = Curves.easeOutCubic.transform(t);
    c.drawCircle(z.center(Offset.zero), 50 + 95 * f, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9 * (1 - f)
      ..color = cor.withValues(alpha: 0.75 * (1 - t)));
  }

  @override
  bool shouldRepaint(_Onda o) => o.t != t;
}

/// Selo dourado do leilão de fechamento (pisca devagar).
class _SeloLeilao extends StatefulWidget {
  const _SeloLeilao();

  @override
  State<_SeloLeilao> createState() => _SeloLeilaoState();
}

class _SeloLeilaoState extends State<_SeloLeilao> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, c) => Opacity(opacity: 0.6 + 0.4 * _c.value, child: c),
      child: Image.asset('assets/batalha/selo_reta_final.webp', key: const Key('selo_leilao'), width: 150, fit: BoxFit.contain),
    );
  }
}
