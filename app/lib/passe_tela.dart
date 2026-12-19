import 'package:flutter/material.dart';

import 'api.dart';

/// Passe de temporada: barra de nível e 20 níveis com prêmio grátis e premium. Os pontos vêm das partidas online.
class PasseTela extends StatefulWidget {
  const PasseTela({super.key, required this.api});
  final Api api;

  @override
  State<PasseTela> createState() => _PasseTelaState();
}

const _ouro = Color(0xFFFFC83C);
const _roxo = Color(0xFF9B6BFF);

class _PasseTelaState extends State<PasseTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/passe');
      if (mounted) setState(() => (_d = r, _erro = null));
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  void _aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _resgatar(int n, String t) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post('/passe/resgatar', {'nivel': n, 'trilha': t});
      final pass = r['passe'] as Map<String, dynamic>?;
      if (mounted) {
        setState(() => _d = {...?_d, ...?pass});
        _aviso(switch (r['tipo']) {
          'ts' => '+${r['valor']} T\$ no saldo do Trade!',
          'tc' => '+${r['valor']} TC na sua conta!',
          'fragmentos' => '🃏 +${r['valor']} cartas${r['nome'] != null ? ' de ${r['nome']}' : ''}!',
          _ => '🎁 ${r['nome']} liberado!',
        });
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _premium() async {
    final preco = _d?['preco_premium'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ticker Pass Premium'),
        content: Text('Libera a trilha premium desta temporada por $preco TC.\nAvança mais rápido: mais cartas de setup, visuais, avatares e 150 TC de volta. Não dá vantagem na batalha.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Agora não')),
          FilledButton(key: const Key('passe_confirmar'), onPressed: () => Navigator.pop(c, true), child: Text('Ativar · $preco TC')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await widget.api.post('/passe/premium');
      if (mounted) {
        setState(() => _d = {...?_d, ...?(r['passe'] as Map<String, dynamic>?)});
        _aviso('👑 Passe Premium ativado!');
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    }
  }

  String _rotulo(Map p) => switch (p['tipo']) {
        'ts' => '${p['valor']} T\$',
        'tc' => '${p['valor']} TC',
        'fragmentos' => '${p['valor']} cartas',
        'item' => (p['id'] as String).startsWith('velas') ? 'Candles' : 'Fundo',
        'avatar' => 'Avatar ${p['raridade']}',
        _ => '?',
      };

  String _arte(Map p) => switch (p['tipo']) {
        'ts' => 'assets/passe/ts.webp',
        'tc' => 'assets/home/moeda_tc.webp',
        'fragmentos' => 'assets/efeitos/fragmentos.webp',
        'item' => (p['id'] as String).startsWith('velas') ? 'assets/passe/velas.webp' : 'assets/passe/fundo.webp',
        _ => 'assets/passe/avatar.webp',
      };

  Widget _celula(int n, String t, Map p, bool premium) {
    final pego = p['pego'] == true, pode = p['pode'] == true;
    final cor = t == 'p' ? _ouro : const Color(0xFF5CD6FF);
    return Expanded(
      child: GestureDetector(
        onTap: pode ? () => _resgatar(n, t) : null,
        child: Container(
          key: Key('passe_${t}_$n'),
          height: 64,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: pode ? cor.withValues(alpha: 0.25) : const Color(0xFF141A44),
            border: Border.all(color: pode ? cor : Colors.white12, width: pode ? 2 : 1),
            boxShadow: pode ? [BoxShadow(color: cor.withValues(alpha: 0.5), blurRadius: 12)] : null,
          ),
          child: Stack(alignment: Alignment.center, children: [
            Opacity(
              opacity: pego ? 0.35 : 1,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Image.asset(_arte(p), width: 30, height: 30),
                Text(_rotulo(p), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
              ]),
            ),
            if (pego) const Icon(Icons.check_circle_rounded, color: Color(0xFF2BD26E), size: 28),
            if (t == 'p' && !premium) const Positioned(right: 6, top: 4, child: Icon(Icons.lock_rounded, size: 14, color: Colors.white54)),
            if (pode) const Positioned(bottom: 2, child: Text('PEGAR', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white))),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: const Color(0xFF070B22),
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF0E1438),
        title: Image.asset('assets/passe/logo_ticker_pass.webp', key: const Key('passe_logo'), height: 46, errorBuilder: (_, __, ___) => const Text('Ticker Pass')),
      ),
      body: d == null
          ? Center(child: _erro == null ? const CircularProgressIndicator() : Text('Não deu para abrir o passe.\n$_erro', textAlign: TextAlign.center))
          : Column(children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFF0E1438),
                  image: DecorationImage(image: AssetImage('assets/passe/topo.webp'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Color(0x99000000), BlendMode.darken)),
                ),
                child: Column(children: [
                  Row(children: [
                    Text('Nível ${d['nivel']}', key: const Key('passe_nivel'), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
                    const Spacer(),
                    Text('Temporada ${d['temp']}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: ((d['no_nivel'] as num) / (d['pontos_nivel'] as num)).clamp(0.0, 1.0).toDouble(),
                      minHeight: 12, backgroundColor: Colors.white12, color: _roxo,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('${d['no_nivel']} / ${d['pontos_nivel']} pontos · vitória ${d['pontos']?['vitoria']}, empate ${d['pontos']?['empate']}, derrota ${d['pontos']?['derrota']}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  const SizedBox(height: 10),
                  if (d['premium'] != true)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('passe_premium'),
                        style: FilledButton.styleFrom(backgroundColor: _ouro, foregroundColor: Colors.black),
                        onPressed: _premium,
                        icon: const Icon(Icons.workspace_premium_rounded),
                        label: Text('Ativar Premium · ${d['preco_premium']} TC', style: const TextStyle(fontWeight: FontWeight.w900)),
                      ),
                    )
                  else
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Image.asset('assets/passe/premium.webp', width: 44, height: 44),
                      const SizedBox(width: 8),
                      const Text('👑 Passe Premium ativo', style: TextStyle(color: _ouro, fontWeight: FontWeight.w900)),
                    ]),
                ]),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Row(children: [
                  SizedBox(width: 44),
                  Expanded(child: Center(child: Image(image: AssetImage('assets/passe/faixa_gratis.webp'), height: 34, semanticLabel: 'GRÁTIS'))),
                  Expanded(child: Center(child: Image(image: AssetImage('assets/passe/faixa_premium.webp'), height: 34, semanticLabel: 'PREMIUM'))),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 24), children: [
                  for (final l in (d['linhas'] as List).cast<Map>()) ...[
                    if (l['nivel'] == (d['linhas'] as List).length)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 4),
                        child: Image.asset('assets/passe/faixa_premios_finais.webp', key: const Key('passe_premios_finais'), height: 44, errorBuilder: (_, __, ___) => const SizedBox()),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        // escudo dourado com asas e o número do nível; apagado enquanto não chegou nele
                        SizedBox(
                          width: 44,
                          height: 40,
                          child: Stack(alignment: Alignment.center, children: [
                            Opacity(
                              opacity: (l['nivel'] as int) <= (d['nivel'] as int) ? 1 : .4,
                              child: Image.asset('assets/passe/escudo_nivel.webp', width: 44, height: 40, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                            ),
                            Text('${l['nivel']}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xCC3A2200), blurRadius: 3, offset: Offset(0, 1))])),
                          ]),
                        ),
                        _celula(l['nivel'] as int, 'g', l['g'] as Map, d['premium'] == true),
                        _celula(l['nivel'] as int, 'p', l['p'] as Map, d['premium'] == true),
                      ]),
                    ),
                  ],
                ]),
              ),
            ]),
    );
  }
}
