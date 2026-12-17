import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'som.dart';

/// Fechamento do pregão na partida (só visual: não muda nada do jogo).
/// - faltando 60 s e 30 s: faixa grande "60 SEGUNDOS PARA O FECHAMENTO";
/// - dos 30 s em diante: selo dourado "LEILÃO DE FECHAMENTO" piscando;
/// - 10…1: números grandes caindo com tique;
/// - quando o replay acaba: "MERCADO FECHADO!" com o sino.
/// A tela chama [AvisoFechamentoState.atualizar] com o retrato da mesa a cada consulta.
class AvisoFechamento extends StatefulWidget {
  const AvisoFechamento({super.key});

  @override
  State<AvisoFechamento> createState() => AvisoFechamentoState();
}

class AvisoFechamentoState extends State<AvisoFechamento> {
  int? _segAnt; // segundos da consulta anterior (no replay)
  String? _fase; // fase_key do replay em curso
  String? _faixa;
  int _idFaixa = 0, _idNum = 0;
  int? _num;
  bool _leilao = false, _fechado = false;
  final _timers = <Timer>[];

  void _depois(int ms, VoidCallback f) => _timers.add(Timer(Duration(milliseconds: ms), () {
        if (mounted) setState(f);
      }));

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _mostraFaixa(String txt) {
    final id = ++_idFaixa;
    setState(() => _faixa = txt);
    Som.tocar('toque');
    HapticFeedback.mediumImpact();
    _depois(2200, () {
      if (_idFaixa == id) _faixa = null;
    });
  }

  void atualizar(Map<String, dynamic> tela) {
    if (!mounted) return;
    final modo = tela['modo'];
    final seg = (tela['seg'] as num?)?.toInt() ?? 0;
    final fase = '${tela['fase_key'] ?? ''}';
    if (modo != 'replay') {
      // o replay acabou agora: mercado fechado
      if (_segAnt != null && _fase != null && !_fechado) {
        setState(() {
          _fechado = true;
          _leilao = false;
          _num = null;
          _faixa = null;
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
    if (tela['pausada'] == true) return; // setup aberto: o relógio do servidor está parado
    final ant = _segAnt;
    _segAnt = seg;
    if (seg <= 0) return;
    final leilao = seg <= 30 && (ant ?? 0) > 0;
    if (leilao != _leilao) setState(() => _leilao = leilao);
    if (ant == null || seg >= ant) return;
    if (ant > 60 && seg <= 60 && seg > 30) {
      _mostraFaixa('60 SEGUNDOS\nPARA O FECHAMENTO');
    } else if (ant > 30 && seg <= 30 && seg > 10) {
      _mostraFaixa('30 SEGUNDOS\nLEILÃO DE FECHAMENTO');
    } else if (seg <= 10) {
      final id = ++_idNum;
      setState(() {
        _faixa = null;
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
    return IgnorePointer(
      child: Stack(children: [
        if (_leilao && !_fechado) const Positioned(left: 0, right: 0, top: 100, child: Center(child: _SeloLeilao())),
        if (_faixa != null) Center(child: _Faixa(key: ValueKey(_idFaixa), texto: _faixa!)),
        if (_num != null && !_fechado) Center(child: _Numero(key: ValueKey('n$_idNum'), n: _num!)),
        if (_fechado) const Center(child: _Fechado()),
      ]),
    );
  }
}

const _ouro = Color(0xFFFFD76A);

TextStyle _estilo(double tam, {Color cor = Colors.white}) => TextStyle(
      fontFamily: 'Baloo2',
      fontWeight: FontWeight.w800,
      fontSize: tam,
      height: 1.0,
      color: cor,
      shadows: const [Shadow(color: Color(0xFF2A1A00), offset: Offset(0, 3)), Shadow(color: Color(0x99000000), blurRadius: 12)],
    );

/// Faixa que atravessa a tela: entra pela direita, para no meio e sai pela esquerda.
class _Faixa extends StatelessWidget {
  const _Faixa({super.key, required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 2100),
      builder: (_, t, c) {
        final entra = Curves.easeOutBack.transform((t / 0.18).clamp(0.0, 1.0));
        final sai = Curves.easeIn.transform(((t - 0.85) / 0.15).clamp(0.0, 1.0));
        final w = MediaQuery.of(context).size.width;
        return Transform.translate(offset: Offset((1 - entra) * w - sai * w, 0), child: c);
      },
      child: Container(
        key: const Key('aviso_fechamento'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0x00B3261E), Color(0xEEB3261E), Color(0xEEB3261E), Color(0x00B3261E)], stops: [0, 0.15, 0.85, 1]),
          border: Border.symmetric(horizontal: BorderSide(color: _ouro, width: 2)),
        ),
        child: Text(texto, textAlign: TextAlign.center, style: _estilo(26)),
      ),
    );
  }
}

/// Número grande da contagem final: cai grande e encolhe, com brilho vermelho nos 3 últimos.
class _Numero extends StatelessWidget {
  const _Numero({super.key, required this.n});
  final int n;

  @override
  Widget build(BuildContext context) {
    final cor = n <= 3 ? const Color(0xFFFF5A5A) : _ouro;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 850),
      builder: (_, t, c) {
        final esc = 1.8 - 0.8 * Curves.easeOutBack.transform((t / 0.35).clamp(0.0, 1.0));
        final op = t < 0.75 ? 1.0 : 1 - (t - 0.75) / 0.25;
        return Opacity(opacity: op.clamp(0.0, 1.0), child: Transform.scale(scale: esc, child: c));
      },
      child: Text('$n', key: const Key('contagem_fechamento'), style: _estilo(110, cor: cor).copyWith(shadows: [Shadow(color: cor.withValues(alpha: 0.8), blurRadius: 30), const Shadow(color: Color(0xFF2A1A00), offset: Offset(0, 5))])),
    );
  }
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
      child: Container(
        key: const Key('selo_leilao'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFE0A21B)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFF7A4B00), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x88FFC83C), blurRadius: 12)],
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.gavel_rounded, size: 15, color: Color(0xFF4A2A00)),
          SizedBox(width: 5),
          Text('LEILÃO DE FECHAMENTO', style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 11.5, letterSpacing: 0.6, color: Color(0xFF4A2A00))),
        ]),
      ),
    );
  }
}

/// "MERCADO FECHADO!" com o sino balançando.
class _Fechado extends StatelessWidget {
  const _Fechado();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 2300),
      builder: (_, t, c) {
        final entra = Curves.elasticOut.transform((t / 0.3).clamp(0.0, 1.0));
        final op = t < 0.85 ? 1.0 : 1 - (t - 0.85) / 0.15;
        return Opacity(
          opacity: op.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.4 + 0.6 * entra,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Transform.rotate(angle: 0.35 * sin(t * 6 * pi) * (1 - t), child: const Icon(Icons.notifications_active_rounded, size: 64, color: _ouro)),
              c!,
            ]),
          ),
        );
      },
      child: Text('MERCADO\nFECHADO!', key: const Key('mercado_fechado'), textAlign: TextAlign.center, style: _estilo(46, cor: _ouro)),
    );
  }
}
