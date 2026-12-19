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
        'ts' => 'T\$ ${p['valor']}',
        'tc' => '${p['valor']} TC',
        'fragmentos' => '${p['valor']} cartas',
        'item' => (p['id'] as String).startsWith('velas') ? 'Candles' : 'Fundo',
        'avatar' => 'Avatar ${const {'comum': 'Comum', 'raro': 'Raro', 'epico': 'Épico', 'lendario': 'Lendário'}['${p['raridade']}'] ?? p['raridade']}',
        _ => '?',
      };

  String _arte(Map p) => switch (p['tipo']) {
        'ts' => 'assets/passe/ts.webp',
        'tc' => 'assets/home/moeda_tc.webp',
        'fragmentos' => 'assets/efeitos/fragmentos.webp',
        'item' => (p['id'] as String).startsWith('velas') ? 'assets/passe/velas.webp' : 'assets/passe/fundo.webp',
        _ => 'assets/passe/avatar.webp',
      };

  static const _azul1 = Color(0xFF2F6BC4), _azul2 = Color(0xFF1C4A93);
  static const _rox1 = Color(0xFF9A4FE0), _rox2 = Color(0xFF6A2BB8);

  /// Tempo até o fim da temporada (ela vira no começo de cada mês).
  String _faltam(String temp) {
    final p = temp.split('-');
    final a = int.tryParse(p.first) ?? DateTime.now().year, m = int.tryParse(p.length > 1 ? p[1] : '') ?? DateTime.now().month;
    final fim = DateTime.utc(a, m + 1);
    final d = fim.difference(DateTime.now().toUtc());
    if (d.isNegative) return '0h';
    return d.inDays > 0 ? '${d.inDays}d ${d.inHours % 24}h' : '${d.inHours}h ${d.inMinutes % 60}m';
  }

  Widget _contorno(String t, double tam, {Color cor = Colors.white}) => Text(t,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontFamily: 'Baloo2', fontSize: tam, height: 1.05, fontWeight: FontWeight.w900, color: cor, shadows: const [
        Shadow(color: Color(0xDD0A1030), offset: Offset(0, 2), blurRadius: 1),
        Shadow(color: Color(0xAA0A1030), blurRadius: 3),
      ]));

  /// Um prêmio da trilha: grátis em azul (à esquerda), premium em roxo (à direita), com a seta apontando para o nível no meio.
  Widget _celula(int n, String t, Map p, bool premium, bool alcancado) {
    final pego = p['pego'] == true, pode = p['pode'] == true;
    final prem = t == 'p';
    final travado = prem ? !premium : !alcancado;
    final apagado = !prem && !alcancado;
    final cores = prem ? const [_rox1, _rox2] : const [_azul1, _azul2];
    final caixa = Container(
      key: Key('passe_${t}_$n'),
      height: 70,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: apagado ? const [Color(0xFF233552), Color(0xFF1A2842)] : cores),
        border: Border.all(color: pode ? const Color(0xFF7CFF9B) : (prem ? _ouro : const Color(0xFF4F86D6)).withValues(alpha: apagado ? .3 : 1), width: pode ? 2.4 : 1.6),
        boxShadow: [
          if (pode) const BoxShadow(color: Color(0x887CFF9B), blurRadius: 12),
          const BoxShadow(color: Color(0x66000000), offset: Offset(0, 3), blurRadius: 3),
        ],
      ),
      child: Opacity(
        opacity: apagado ? .55 : 1,
        child: Row(children: [
          Image.asset(_arte(p), width: 42, height: 42, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.card_giftcard, color: _ouro)),
          const SizedBox(width: 6),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!pego) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _contorno(_rotulo(p), 17)),
              if (pego) const Icon(Icons.check_rounded, color: Color(0xFF3BE070), size: 34, shadows: [Shadow(color: Color(0xAA000000), blurRadius: 3)]),
              if (pode) ...[
                const SizedBox(height: 3),
                Container(
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BE36B), Color(0xFF1E9E3A)]),
                    border: Border.all(color: const Color(0xFF0E5A22), width: 1.4),
                  ),
                  child: _contorno('PEGAR', 13),
                ),
              ],
            ]),
          ),
          if (travado && !pego) const Padding(padding: EdgeInsets.only(left: 2), child: Icon(Icons.lock_rounded, size: 18, color: Color(0xFFFFD36B))),
        ]),
      ),
    );
    return Expanded(
      child: GestureDetector(
        onTap: pode ? () => _resgatar(n, t) : null,
        child: Stack(clipBehavior: Clip.none, children: [
          caixa,
          if (prem)
            Positioned(
              left: -4,
              top: -6,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(color: _rox2, shape: BoxShape.circle, border: Border.all(color: _ouro, width: 1.4)),
                child: const Icon(Icons.workspace_premium_rounded, size: 14, color: _ouro),
              ),
            ),
        ]),
      ),
    );
  }

  /// Bolinha do nível no meio, ligada às outras por um trilho (dourado até onde o jogador chegou).
  Widget _no(int n, int atual, bool primeiro, bool ultimo) {
    final ok = n <= atual;
    return SizedBox(
      width: 46,
      height: 82,
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          top: primeiro ? 41 : 0,
          bottom: ultimo ? 41 : 0,
          child: Container(width: 7, decoration: BoxDecoration(color: ok ? _ouro : const Color(0xFF26345A), border: Border.all(color: const Color(0x66000000)))),
        ),
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: ok ? const RadialGradient(colors: [Color(0xFFFFE58A), Color(0xFFE0A21E)]) : null,
            color: ok ? null : const Color(0xFF1A2540),
            border: Border.all(color: ok ? const Color(0xFF8A5A08) : const Color(0xFF6B5A30), width: 2.4),
            boxShadow: ok ? const [BoxShadow(color: Color(0x88FFC83C), blurRadius: 10)] : null,
          ),
          child: _contorno('$n', 19, cor: ok ? Colors.white : const Color(0xFFB09A66)),
        ),
      ]),
    );
  }

  Widget _premiosFinais(Map d) {
    final finais = [
      for (final l in (d['linhas'] as List).cast<Map>())
        if ((l['p'] as Map)['tipo'] == 'avatar') (l['nivel'] as int, l['p'] as Map)
    ];
    if (finais.isEmpty) return const SizedBox();
    final ult = finais.length > 2 ? finais.sublist(finais.length - 2) : finais;
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A1C5C), Color(0xFF1A1240)])),
      child: Column(children: [
        Transform.translate(
          offset: const Offset(0, -14),
          child: Image.asset('assets/passe/faixa_premios_finais.webp', key: const Key('passe_premios_finais'), height: 40, errorBuilder: (_, __, ___) => const SizedBox()),
        ),
        Row(children: [
          for (final (n, p) in ult)
            Expanded(
              child: Row(children: [
                Container(
                  width: 58,
                  height: 58,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0xFF3A2380),
                    border: Border.all(color: '${p['raridade']}'.startsWith('lend') ? _ouro : const Color(0xFFC77DFF), width: 2.4),
                    boxShadow: const [BoxShadow(color: Color(0x88B06CFF), blurRadius: 10)],
                  ),
                  child: Image.asset(_arte(p), fit: BoxFit.contain),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _contorno('Nível $n:', 15, cor: _ouro),
                    FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _contorno(_rotulo(p), 15)),
                  ]),
                ),
              ]),
            ),
        ]),
      ]),
    );
  }

  Widget _rodape(Map d) {
    final premium = d['premium'] == true;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(color: Color(0xFF0E1A36), border: Border(top: BorderSide(color: Color(0xFF2B3F70)))),
      child: premium
          ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Image.asset('assets/passe/premium.webp', width: 40, height: 40),
              const SizedBox(width: 8),
              const Text('👑 Passe Premium ativo', style: TextStyle(color: _ouro, fontWeight: FontWeight.w900, fontSize: 16)),
            ])
          : Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                key: const Key('passe_premium'),
                onTap: _premium,
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA35BEB), Color(0xFF6224B0)]),
                    border: Border.all(color: _ouro, width: 2.6),
                    boxShadow: const [BoxShadow(color: Color(0x889B6BFF), blurRadius: 14), BoxShadow(color: Color(0x88000000), offset: Offset(0, 4), blurRadius: 3)],
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('assets/home/moeda_tc.webp', width: 30, height: 30),
                      const SizedBox(width: 8),
                      _contorno('ATIVAR PREMIUM · ', 22),
                      _contorno('${d['preco_premium']} TC', 22, cor: _ouro),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text('Libera todos os prêmios da direita, inclusive os níveis que você já passou',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final topo = MediaQuery.of(context).padding.top;
    if (d == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0B1630),
        appBar: AppBar(backgroundColor: const Color(0xFF0B1630)),
        body: Center(child: _erro == null ? const CircularProgressIndicator() : Text('Não deu para abrir o passe.\n$_erro', textAlign: TextAlign.center)),
      );
    }
    final atual = (d['nivel'] as num).toInt();
    final linhas = (d['linhas'] as List).cast<Map>();
    final premium = d['premium'] == true;
    final frac = ((d['no_nivel'] as num) / (d['pontos_nivel'] as num)).clamp(0.0, 1.0).toDouble();
    return Scaffold(
      backgroundColor: const Color(0xFF0B1630),
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(image: AssetImage('assets/passe/topo.webp'), fit: BoxFit.cover, alignment: Alignment.topCenter, colorFilter: ColorFilter.mode(Color(0xC0081226), BlendMode.darken)),
        ),
        child: Column(children: [
          // topo: voltar, logo e o tempo que falta
          Padding(
            padding: EdgeInsets.fromLTRB(10, topo + 6, 10, 0),
            child: SizedBox(
              height: 92,
              child: Stack(alignment: Alignment.center, children: [
                Image.asset('assets/passe/logo_ticker_pass.webp', key: const Key('passe_logo'), height: 88, errorBuilder: (_, __, ___) => _contorno('TICKER PASS', 30, cor: _ouro)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => Navigator.maybePop(context),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3F86E0), Color(0xFF1D4FA0)]),
                        border: Border.all(color: _ouro, width: 2.4),
                      ),
                      child: const Icon(Icons.arrow_back_rounded, color: _ouro, size: 28),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
                    decoration: BoxDecoration(color: const Color(0xCC0A1430), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF2E4A82), width: 1.4)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.timer_outlined, color: _ouro, size: 20),
                      const SizedBox(width: 4),
                      _contorno(_faltam('${d['temp']}'), 15),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          // escudo do nível + barra de pontos
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 16, 0),
            child: Row(children: [
              SizedBox(
                width: 86,
                height: 70,
                child: Stack(alignment: Alignment.center, children: [
                  Image.asset('assets/passe/escudo_nivel.webp', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                  Semantics(label: 'Nível $atual', child: KeyedSubtree(key: const Key('passe_nivel'), child: _contorno('$atual', 30))),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    height: 28,
                    decoration: BoxDecoration(color: const Color(0xFF0A1430), borderRadius: BorderRadius.circular(14), border: Border.all(color: _ouro, width: 2)),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(children: [
                        FractionallySizedBox(
                          widthFactor: frac,
                          child: Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF55C8FF), Color(0xFF1E78D6)]))),
                        ),
                        Center(child: _contorno('${d['no_nivel']}/${d['pontos_nivel']} pontos', 15)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Vitória +${d['pontos']?['vitoria']} · Empate +${d['pontos']?['empate']} · Derrota +${d['pontos']?['derrota']}',
                        style: const TextStyle(color: Color(0xFFE8D7A0), fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ]),
          ),
          // faixas GRÁTIS e PREMIUM
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
            child: Row(children: [
              Expanded(child: Image.asset('assets/passe/faixa_gratis.webp', height: 40, semanticLabel: 'GRÁTIS')),
              const SizedBox(width: 30),
              Expanded(child: Image.asset('assets/passe/faixa_premium.webp', height: 40, semanticLabel: 'PREMIUM')),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(top: 4), children: [
              for (final (i, l) in linhas.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(children: [
                    _celula(l['nivel'] as int, 'g', l['g'] as Map, premium, (l['nivel'] as int) <= atual),
                    _no(l['nivel'] as int, atual, i == 0, i == linhas.length - 1),
                    _celula(l['nivel'] as int, 'p', l['p'] as Map, premium, (l['nivel'] as int) <= atual),
                  ]),
                ),
              _premiosFinais(d),
            ]),
          ),
          _rodape(d),
        ]),
      ),
    );
  }
}
