import 'dart:math';

import 'package:flutter/material.dart';

import 'grafico/modelo.dart' show Vela;
import 'som.dart';

/// Uma entrada ou saída no replay (de você ou de um adversário).
class EventoReplay {
  const EventoReplay({required this.indice, required this.preco, required this.quem, required this.entrada, required this.alta, this.pct, this.eu = false});
  final int indice;
  final double preco;
  final String quem;
  final bool entrada, alta, eu;
  final double? pct;

  String get texto {
    final p = preco.toStringAsFixed(2).replaceAll('.', ',');
    if (entrada) return '$quem ${alta ? 'comprou' : 'vendeu'} a $p';
    final r = pct == null ? '' : ' (${pct! >= 0 ? '+' : ''}${pct!.toStringAsFixed(2).replaceAll('.', ',')}%)';
    return '$quem saiu a $p$r';
  }
}

/// Monta os eventos do replay com o que a mesa já tinha no fim da partida: as suas operações (`mesa.operacoes`)
/// e as entradas e saídas dos adversários (`adversarios[].ops`). Os índices são das velas de `candles`.
List<EventoReplay> eventosDoReplay(Map tela) {
  final ev = <EventoReplay>[];
  void add(Map o, String quem, bool eu) {
    final alta = '${o['direcao']}' != 'baixa';
    final ie = (o['indice_entrada'] as num?)?.toInt(), pe = (o['preco_entrada'] as num?)?.toDouble();
    if (ie != null && pe != null) ev.add(EventoReplay(indice: ie, preco: pe, quem: quem, entrada: true, alta: alta, eu: eu));
    final isd = (o['indice_saida'] as num?)?.toInt(), ps = (o['preco_saida'] as num?)?.toDouble();
    // o retorno vem do servidor; se ainda não veio (a última tela pode ser de antes do fim), sai dos preços de entrada e saída
    final pct = (o['pct'] as num?)?.toDouble() ?? (pe == null || pe == 0 || ps == null ? null : (alta ? 1 : -1) * (ps / pe - 1) * 100);
    if (isd != null && ps != null) ev.add(EventoReplay(indice: isd, preco: ps, quem: quem, entrada: false, alta: alta, pct: pct, eu: eu));
  }
  for (final o in ((tela['mesa'] as Map?)?['operacoes'] as List?) ?? const []) {
    if (o is Map) add(o, 'Você', true);
  }
  for (final a in (tela['adversarios'] as List?) ?? const []) {
    if (a is! Map) continue;
    final nome = '${a['rotulo'] ?? 'Adversário'}';
    for (final o in (a['ops'] as List?) ?? const []) {
      if (o is Map) add(o, nome, false);
    }
  }
  ev.sort((a, b) => a.indice != b.indice ? a.indice.compareTo(b.indice) : (a.entrada ? 1 : 0).compareTo(b.entrada ? 1 : 0));
  return ev;
}

Future<void> abrirReplay(BuildContext context, Map tela, {String titulo = ''}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => ReplayTela(tela: tela, titulo: titulo)));

/// Replay da partida: o gráfico anda vela a vela, do começo ao fim, com as suas entradas e saídas e as do adversário
/// aparecendo na hora em que aconteceram. Dá para pausar, mudar a velocidade e arrastar a barra.
class ReplayTela extends StatefulWidget {
  const ReplayTela({super.key, required this.tela, this.titulo = ''});
  final Map tela;
  final String titulo;

  @override
  State<ReplayTela> createState() => _ReplayTelaState();
}

class _ReplayTelaState extends State<ReplayTela> with SingleTickerProviderStateMixin {
  static const _msPorVela = 260;
  late final List<Vela> _velas = [for (final c in (widget.tela['candles'] as List? ?? const [])) if (c is Map) Vela.de(c)];
  late final int _ini = (_velas.length - ((widget.tela['revelados'] as num?)?.toInt() ?? _velas.length)).clamp(0, max(0, _velas.length - 1));
  late final List<EventoReplay> _ev = eventosDoReplay(widget.tela);
  late final AnimationController _a = AnimationController(vsync: this, duration: Duration(milliseconds: max(1, (_velas.length - _ini) * _msPorVela)));
  int _vel = 1;
  int _ultimo = -1;                                        // última vela já "tocada" (sons e aviso dos eventos)
  String? _aviso;
  bool _avisoEu = false;

  int get _k => _ini + ((_velas.length - 1 - _ini) * _a.value).round();

  @override
  void initState() {
    super.initState();
    _ultimo = _ini - 1;
    _a.addListener(_passo);
    if (_velas.isNotEmpty) _a.forward();
  }

  void _passo() {
    final k = _k;
    if (k > _ultimo) {
      for (final e in _ev.where((e) => e.indice > _ultimo && e.indice <= k)) {
        _aviso = e.texto;
        _avisoEu = e.eu;
        Som.tocar(e.entrada ? 'ordem_entrada' : ((e.pct ?? 0) >= 0 ? 'op_lucro' : 'op_prejuizo'));
      }
      _ultimo = k;
    } else if (k < _ultimo) {
      _ultimo = k;                                         // voltou na barra: os eventos tocam de novo quando passar por eles
    }
    setState(() {});
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _playPause() {
    if (_a.isAnimating) {
      _a.stop();
    } else {
      if (_a.value >= 1) {
        _a.value = 0;
        _ultimo = _ini - 1;
      }
      _a.forward();
    }
    setState(() {});
  }

  void _trocarVelocidade() {
    _vel = _vel == 4 ? 1 : _vel * 2;
    final rodando = _a.isAnimating;
    _a.duration = Duration(milliseconds: max(1, (_velas.length - _ini) * _msPorVela ~/ _vel));
    if (rodando) _a.forward();
    setState(() {});
  }

  /// Resultado de quem já saiu até a vela k (soma das operações encerradas).
  double _placar(bool eu, String? quem) =>
      _ev.where((e) => !e.entrada && e.indice <= _k && e.eu == eu && (quem == null || e.quem == quem)).fold(0.0, (a, e) => a + (e.pct ?? 0));

  @override
  Widget build(BuildContext context) {
    final advs = {for (final e in _ev.where((e) => !e.eu)) e.quem}.toList();
    return Scaffold(
      backgroundColor: const Color(0xFF070B22),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1A44),
        foregroundColor: Colors.white,
        title: Text(widget.titulo.isEmpty ? 'Replay da partida' : 'Replay · ${widget.titulo}', style: const TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: _velas.isEmpty
          ? const Center(child: Text('Sem gráfico desta partida.', style: TextStyle(color: Colors.white70)))
          : SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Row(children: [
                    _placa('Você', _placar(true, null), const Color(0xFF3DDC84), const Key('replay_eu')),
                    const SizedBox(width: 8),
                    for (final q in advs) ...[_placa(q, _placar(false, q), const Color(0xFFFF6B8A), Key('replay_adv_$q')), const SizedBox(width: 8)],
                  ]),
                ),
                SizedBox(
                  height: 40,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _aviso == null
                        ? const SizedBox.shrink()
                        : Container(
                            key: ValueKey(_aviso),
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: (_avisoEu ? const Color(0xFF3DDC84) : const Color(0xFFFF6B8A)).withValues(alpha: .18),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _avisoEu ? const Color(0xFF3DDC84) : const Color(0xFFFF6B8A)),
                            ),
                            child: Text(_aviso!, key: const Key('replay_aviso'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                    child: CustomPaint(key: const Key('replay_grafico'), painter: _PintorReplay(_velas, _ini, _k, _ev), size: Size.infinite),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: Row(children: [
                    IconButton.filled(
                      key: const Key('replay_play'),
                      onPressed: _playPause,
                      style: IconButton.styleFrom(backgroundColor: const Color(0xFFFFC93C), foregroundColor: const Color(0xFF2A1400)),
                      icon: Icon(_a.isAnimating ? Icons.pause_rounded : (_a.value >= 1 ? Icons.replay_rounded : Icons.play_arrow_rounded)),
                    ),
                    Expanded(
                      child: Slider(
                        key: const Key('replay_barra'),
                        value: _a.value,
                        activeColor: const Color(0xFFFFC93C),
                        onChanged: (v) {
                          _a.stop();
                          _a.value = v;
                        },
                      ),
                    ),
                    TextButton(
                      key: const Key('replay_vel'),
                      onPressed: _trocarVelocidade,
                      child: Text('${_vel}x', style: const TextStyle(color: Color(0xFFFFC93C), fontWeight: FontWeight.w900, fontSize: 16)),
                    ),
                  ]),
                ),
              ]),
            ),
    );
  }

  Widget _placa(String nome, double pct, Color cor, Key k) => Expanded(
        child: Container(
          key: k,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: cor.withValues(alpha: .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: cor.withValues(alpha: .7))),
          child: Row(children: [
            Expanded(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cor, fontWeight: FontWeight.w900))),
            Text('${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(2).replaceAll('.', ',')}%',
                style: TextStyle(color: pct >= 0 ? const Color(0xFF3DDC84) : const Color(0xFFFF6B6B), fontWeight: FontWeight.w900)),
          ]),
        ),
      );
}

class _PintorReplay extends CustomPainter {
  _PintorReplay(this.velas, this.ini, this.k, this.ev);
  final List<Vela> velas;
  final int ini, k;
  final List<EventoReplay> ev;

  @override
  void paint(Canvas c, Size s) {
    final de = max(0, ini - 12);                           // um pouco do que veio antes da partida, para dar contexto
    final n = velas.length - de;
    if (n <= 0) return;
    var lo = double.infinity, hi = -double.infinity;
    for (var i = de; i < velas.length; i++) {
      lo = min(lo, velas[i].l);
      hi = max(hi, velas[i].h);
    }
    if (hi <= lo) hi = lo + 1;
    const pad = 10.0;
    final cw = s.width / n;
    double x(int i) => (i - de + .5) * cw;
    double y(double p) => pad + (hi - p) / (hi - lo) * (s.height - 2 * pad);
    // fundo da parte jogada
    c.drawRect(Rect.fromLTRB(x(ini) - cw / 2, 0, s.width, s.height), Paint()..color = const Color(0x0FFFFFFF));
    for (var i = de; i <= min(k, velas.length - 1); i++) {
      final v = velas[i];
      final cor = i < ini ? const Color(0xFF55608A) : (v.alta ? const Color(0xFF26D07C) : const Color(0xFFFF4D6D));
      final p = Paint()..color = cor;
      c.drawLine(Offset(x(i), y(v.h)), Offset(x(i), y(v.l)), p..strokeWidth = max(1, cw * .12));
      final top = y(max(v.o, v.c)), base = y(min(v.o, v.c));
      c.drawRect(Rect.fromLTRB(x(i) - cw * .35, top, x(i) + cw * .35, max(base, top + 1)), Paint()..color = cor);
    }
    // operações: linha da entrada até a saída (ou até a vela atual) e os marcadores
    final abertas = <String, EventoReplay>{};
    for (final e in ev) {
      if (e.indice > k) break;
      final cor = e.eu ? const Color(0xFF3DDC84) : const Color(0xFFFF6B8A);
      final o = Offset(x(e.indice), y(e.preco));
      if (e.entrada) {
        abertas[e.quem] = e;
        final seta = Path();
        final d = e.alta ? 1.0 : -1.0;                       // compra: seta para cima, embaixo do preço; venda: para baixo
        seta
          ..moveTo(o.dx, o.dy + 4 * d)
          ..lineTo(o.dx - 7, o.dy + 16 * d)
          ..lineTo(o.dx + 7, o.dy + 16 * d)
          ..close();
        c.drawPath(seta, Paint()..color = cor);
        c.drawCircle(o, 3.5, Paint()..color = Colors.white);
      } else {
        final ent = abertas.remove(e.quem);
        if (ent != null) {
          c.drawLine(Offset(x(ent.indice), y(ent.preco)), o, Paint()
            ..color = ((e.pct ?? 0) >= 0 ? const Color(0xFF26D07C) : const Color(0xFFFF4D6D)).withValues(alpha: .8)
            ..strokeWidth = 2);
        }
        c.drawCircle(o, 6, Paint()..color = cor);
        c.drawCircle(o, 6, Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white
          ..strokeWidth = 1.5);
      }
    }
    // operação ainda aberta: linha tracejada até o preço da vela atual
    for (final ent in abertas.values) {
      final a = Offset(x(ent.indice), y(ent.preco)), b = Offset(x(min(k, velas.length - 1)), y(velas[min(k, velas.length - 1)].c));
      final p = Paint()
        ..color = (ent.eu ? const Color(0xFF3DDC84) : const Color(0xFFFF6B8A)).withValues(alpha: .7)
        ..strokeWidth = 1.5;
      final dist = (b - a).distance;
      for (var t = 0.0; t < dist; t += 8) {
        c.drawLine(Offset.lerp(a, b, t / dist)!, Offset.lerp(a, b, min(dist, t + 4) / dist)!, p);
      }
    }
    // cursor na vela atual
    c.drawLine(Offset(x(min(k, velas.length - 1)), 0), Offset(x(min(k, velas.length - 1)), s.height), Paint()
      ..color = const Color(0x66FFC93C)
      ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_PintorReplay old) => old.k != k || old.velas != velas;
}
