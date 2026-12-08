import 'dart:async';

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'partida.dart';

/// Torneio da hora (o modo Ao vivo do Trade Battle): começa a cada hora cheia e termina às hh:59:59, com ou sem jogadores.
/// Entrada de 10 TC por hora; dentro da hora, quantas partidas ao vivo quiser — o lucro delas soma. Vence quem tiver mais lucro.
class TorneioHoraTela extends StatefulWidget {
  const TorneioHoraTela({super.key, required this.api});
  final Api api;

  @override
  State<TorneioHoraTela> createState() => _TorneioHoraTelaState();
}

class _TorneioHoraTelaState extends State<TorneioHoraTela> {
  static const _ouro = Color(0xFFF7C84A);
  static const _verde = Color(0xFF2EE88A);
  static const _moedas = [('BTC', 'Bitcoin'), ('ETH', 'Ethereum'), ('SOL', 'Solana')];

  Map<String, dynamic>? _d;
  String? _erro;
  bool _ocupado = false;
  int _rest = 0;
  String _moeda = 'BTC';
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _carregar();
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_rest <= 1) {
        _carregar(); // virou a hora: começa outro torneio
      } else {
        setState(() => _rest--);
      }
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/torneio/hora');
      if (mounted) {
        setState(() {
          _d = r;
          _erro = null;
          _rest = (r['restante_s'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<void> _entrar() async {
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post('/torneio/hora/entrar', {});
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _jogar() async {
    await Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute(builder: (_) => PartidaTela(api: widget.api, inicio: '/trade/vivo', corpoInicio: {'moeda': _moeda})));
    _carregar();
  }

  String _relogioTxt(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  String _ts(Object? v) {
    if (v is! num) return '—';
    final c = (v.abs() * 100).round();
    final i = (c ~/ 100).toString();
    final b = StringBuffer();
    for (var k = 0; k < i.length; k++) {
      if (k > 0 && (i.length - k) % 3 == 0) b.write('.');
      b.write(i[k]);
    }
    return '${v < 0 ? '−' : '+'}T\$ $b,${(c % 100).toString().padLeft(2, '0')}';
  }

  BoxDecoration _painel({Color borda = const Color(0xFF2B4F9E)}) => BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF15306E), Color(0xFF0B1A45)]),
        border: Border.all(color: borda, width: 1.5),
      );

  Widget _linha(Map l) {
    final pos = (l['pos'] as num?)?.toInt();
    final eu = l['eu'] == true;
    final medalha = switch (pos) { 1 => const Color(0xFFFFD34A), 2 => const Color(0xFFD7E0EE), 3 => const Color(0xFFE59A55), _ => const Color(0xFF3A5BA8) };
    final v = l['valor'];
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: eu ? const Color(0x553FA9FF) : const Color(0x33091A44),
        border: Border.all(color: eu ? _ouro : const Color(0x332B4F9E)),
      ),
      child: Row(children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: medalha),
          child: Text(pos == null ? '—' : '$pos', style: TextStyle(fontWeight: FontWeight.w900, color: (pos ?? 9) <= 3 ? const Color(0xFF3B2600) : Colors.white)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${l['nome'] ?? 'Jogador'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
            Text('${l['partidas'] ?? 0} partida(s)', style: const TextStyle(fontSize: 11, color: Color(0xFFB5C8E6))),
          ]),
        ),
        Text(_ts(v), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: (v is num && v < 0) ? const Color(0xFFFF6B6B) : _verde)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final linhas = ((d?['linhas'] as List?) ?? const []).cast<Map>();
    final eu = d?['eu'] as Map?;
    final inscrito = d?['inscrito'] == true;
    final ant = d?['anterior'] as Map?;
    final aberto = d?['aberto'] != false;           // entradas até hh:49:59
    final emBreve = !inscrito && !aberto;           // depois disso: "começa em breve" com o tempo até a próxima hora
    return Scaffold(
      backgroundColor: const Color(0xFF081233),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A1A45),
        foregroundColor: Colors.white,
        title: const Text('Torneio da Hora', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: d == null
          ? Center(child: _erro != null ? Text(_erro!, style: const TextStyle(color: Colors.white)) : const CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(padding: const EdgeInsets.all(14), children: [
                // relógio do torneio
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: _painel(borda: _ouro),
                  child: Column(children: [
                    Text(emBreve ? 'O torneio começará em breve' : 'Torneio das ${d['inicio']} às ${d['fim']}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 6),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.timer_rounded, color: _ouro, size: 30),
                      const SizedBox(width: 8),
                      Text(_relogioTxt(_rest), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: _ouro)),
                    ]),
                    Text(
                        emBreve
                            ? 'Falta isso para o próximo torneio começar. As entradas abrem na hora cheia.'
                            : 'Entradas até ${d['limite'] ?? ''}. Quem tiver o maior lucro na hora vence. Jogue quantas partidas ao vivo quiser: o lucro soma.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, color: Color(0xFFB5C8E6))),
                  ]),
                ),
                const SizedBox(height: 12),
                if (emBreve)
                  _botao('COMEÇA EM BREVE', Icons.hourglass_top_rounded, const [Color(0xFF4A5A80), Color(0xFF2A3658)], Colors.white70)
                else if (!inscrito)
                  Pressionavel(
                    aoTocar: _ocupado ? null : _entrar,
                    child: _botao('ENTRAR · ${d['entrada'] ?? 10} TC', Icons.login_rounded, const [Color(0xFFFFD34A), Color(0xFFE08A0B)], const Color(0xFF3B2600)),
                  )
                else ...[
                  Row(children: [
                    for (final (id, nome) in _moedas)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            label: SizedBox(width: double.infinity, child: Text(nome, textAlign: TextAlign.center)),
                            selected: _moeda == id,
                            onSelected: (_) => setState(() => _moeda = id),
                          ),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Pressionavel(
                    aoTocar: _jogar,
                    child: _botao('JOGAR AO VIVO', Icons.sensors_rounded, const [Color(0xFF4BE37A), Color(0xFF14A044)], Colors.white),
                  ),
                ],
                const SizedBox(height: 16),
                Row(children: [
                  const Icon(Icons.emoji_events_rounded, color: _ouro),
                  const SizedBox(width: 6),
                  Text('Classificação · ${d['total'] ?? 0} jogador(es)', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
                if (linhas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text('Ninguém entrou neste torneio ainda. Seja o primeiro!', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                  ),
                for (final l in linhas.take(50)) _linha(l),
                if (eu != null && !linhas.take(50).any((l) => l['eu'] == true)) _linha(eu),
                if (ant != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: _painel(),
                    child: Row(children: [
                      const Icon(Icons.workspace_premium_rounded, color: _ouro, size: 30),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Vencedor da hora anterior: ${ant['nome']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                      Text(_ts(ant['valor']), style: const TextStyle(color: _verde, fontWeight: FontWeight.w900)),
                    ]),
                  ),
                ],
              ]),
            ),
    );
  }

  Widget _botao(String t, IconData ic, List<Color> cores, Color texto) => Container(
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores),
          boxShadow: const [BoxShadow(color: Color(0x99000814), offset: Offset(0, 4), blurRadius: 6)],
        ),
        child: Center(
          child: _ocupado
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(ic, color: texto, size: 26),
                  const SizedBox(width: 8),
                  Text(t, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: texto)),
                ]),
        ),
      );
}
