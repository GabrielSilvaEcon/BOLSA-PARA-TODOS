import 'package:flutter/material.dart';

import 'animacoes.dart' show Conta, Flutua, Respira, Salta;
import 'api.dart';
import 'confete.dart';
import 'efeitos_home.dart' show Brilhos, Efeitos, PassaLuz, RaiosLuz;
import 'navegacao.dart' show abrirAba, saldoMudou;
import 'pecas_ouro.dart' show BotaoOuro, cinzaLetra, janelaOuro;
import 'perfil.dart' show imagemAvatar;
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'personagem/aro_vip.dart';
import 'revelacao.dart' show Premio, revelarPremios;
import 'som.dart';

/// Passe de temporada: barra de nível e 50 níveis com prêmio grátis e premium. Os pontos vêm das partidas online.
class PasseTela extends StatefulWidget {
  const PasseTela({super.key, required this.api});
  final Api api;

  @override
  State<PasseTela> createState() => _PasseTelaState();
}

const _ouro = Color(0xFFFFC83C);

class _PasseTelaState extends State<PasseTela> with SingleTickerProviderStateMixin {
  /// O relógio de todos os brilhos da tela.
  late final _luz = AnimationController(vsync: this, duration: const Duration(seconds: 8));

  Map<String, dynamic>? _d;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Efeitos.ligados(context)) {
      _luz.stop();
    } else if (!_luz.isAnimating) {
      _luz.repeat();
    }
  }

  @override
  void dispose() {
    _luz.dispose();
    super.dispose();
  }

  /// Um efeito por cima (ou por trás) de uma peça, sem atrapalhar o toque. Some com os efeitos reduzidos.
  Widget _efeito(CustomPainter p) => Efeitos.ligados(context) ? IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: p))) : const SizedBox.shrink();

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
        saldoMudou.value++;
        await revelarPremios(context, Premio.da(r), abrirMesa: _irMesa, api: widget.api);
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _irMesa() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    abrirAba(5);
  }

  Future<void> _premium() async {
    final preco = _d?['preco_premium'];
    final ok = await janelaOuro<bool>(
        context,
        (c, u) => [
              TextoOuro('PASSE PREMIUM', tam: 96 * u),
              SizedBox(height: 130 * u),
              _rostoVip(400 * u), // como o rosto do jogador fica com a borda exclusiva
              SizedBox(height: 146 * u),
              Text('Borda exclusiva no seu avatar em todo o jogo, até o fim da temporada', textAlign: TextAlign.center, style: rubik(52 * u, p: FontWeight.w600, cor: const Color(0xFFF1D88C))),
              SizedBox(height: 34 * u),
              Text('Libera os prêmios premium da temporada: mais setups, visuais, avatares e 150 TC de volta. Não dá vantagem na batalha.', textAlign: TextAlign.center, style: rubik(44 * u, cor: cinzaLetra)),
              SizedBox(height: 56 * u),
              BotaoOuro('ATIVAR POR $preco TC', key: const Key('passe_confirmar'), u: u, larg: 1000, alt: 156, tam: 64, aoTocar: () => Navigator.pop(c, true)),
              SizedBox(height: 26 * u),
              BotaoOuro('AGORA NÃO', key: const Key('passe_agora_nao'), u: u, larg: 1000, alt: 138, tam: 54, azul: true, aoTocar: () => Navigator.pop(c, false)),
            ]);
    if (ok != true) return;
    try {
      final r = await widget.api.post('/passe/premium');
      if (mounted) {
        setState(() => _d = {...?_d, ...?(r['passe'] as Map<String, dynamic>?)});
        Som.tocar('recorde');
        await _festa();
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    }
  }

  Widget _rostoVip(double tam) => SizedBox.square(
        dimension: tam,
        child: AroVip(de: const {'vip': '1'}, rosto: .9, furo: .97, child: ClipOval(child: ColoredBox(color: const Color(0xFF7CC8F5), child: imagemAvatar(_d?['avatar_img'])))),
      );

  /// A comemoração de quem ativou: o rosto já com a borda exclusiva, raios e confete, com o que acabou de abrir.
  Future<void> _festa() {
    final prontos = [for (final l in (_d!['linhas'] as List).cast<Map>()) if ((l['p'] as Map)['pode'] == true) l].length;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0xE6070B1E),
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (c, _, __) => Material(
        type: MaterialType.transparency,
        child: Stack(alignment: Alignment.center, children: [
          const Positioned.fill(child: ConfeteLeve(quantidade: 60)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox.square(
              dimension: 300,
              child: Stack(alignment: Alignment.center, children: [
                Positioned.fill(child: _efeito(RaiosLuz(_luz))),
                Salta(child: Flutua(altura: 8, child: _rostoVip(150))),
                SizedBox.square(dimension: 270, child: _efeito(Brilhos(_luz, quantos: 12, tam: 16))),
              ]),
            ),
            Salta(atraso: 250, child: _contorno('PREMIUM ATIVADO!', 34, cor: _ouro)),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Text(prontos == 0 ? 'Jogue e ganhe os prêmios dos dois lados.' : prontos == 1 ? '1 prêmio premium já está esperando você.' : '$prontos prêmios premium já estão esperando você.',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              key: const Key('passe_festa_ok'),
              onTap: () => Navigator.of(c).pop(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 13),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFDD9A24)]),
                  border: Border.all(color: const Color(0xFF8A5A08), width: 2),
                ),
                child: const Text('VER PRÊMIOS', style: TextStyle(fontFamily: 'Baloo2', fontSize: 20, height: 1.1, fontWeight: FontWeight.w900, color: Color(0xFF54300E))),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  String _rotulo(Map p) => switch (p['tipo']) {
        'ts' => 'T\$ ${p['valor']}',
        'tc' => '${p['valor']} TC',
        'fragmentos' => '${p['valor']} setups',
        'item' => (p['id'] as String).startsWith('velas') ? 'Candles' : 'Fundo',
        'avatar' => 'Avatar ${const {'comum': 'Comum', 'raro': 'Raro', 'epico': 'Épico', 'lendario': 'Lendário'}['${p['raridade']}'] ?? p['raridade']}',
        _ => '?',
      };

  String _arte(Map p) => switch (p['tipo']) {
        'ts' => 'assets/passe/ic_ts.webp',
        'tc' => 'assets/passe/ic_tc.webp',
        'fragmentos' => 'assets/passe/ic_cartas.webp',
        'item' => (p['id'] as String).startsWith('velas') ? 'assets/passe/ic_velas.webp' : 'assets/passe/ic_fundo.webp',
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
                Respira(
                  child: Container(
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BE36B), Color(0xFF1E9E3A)]),
                    border: Border.all(color: const Color(0xFF0E5A22), width: 1.4),
                  ),
                  child: _contorno('PEGAR', 13),
                )),
              ],
            ]),
          ),
          if (travado && !pego) Padding(padding: const EdgeInsets.only(left: 2), child: Image.asset('assets/passe/ic_cadeado.webp', width: 20, height: 20, errorBuilder: (_, __, ___) => const Icon(Icons.lock_rounded, size: 18, color: Color(0xFFFFD36B)))),
        ]),
      ),
    );
    return Expanded(
      child: GestureDetector(
        onTap: pode ? () => _resgatar(n, t) : null,
        child: Stack(clipBehavior: Clip.none, children: [
          caixa,
          // o lado premium acende em cascata, de cima para baixo
          if (prem && !pego) Positioned.fill(child: _efeito(PassaLuz(_luz, atraso: n % 6 * .06, cor: const Color(0xFFFFEFB8)))),
          if (pode) Positioned.fill(child: _efeito(Brilhos(_luz, quantos: 6, tam: 8, voltas: 4))),
          if (prem)
            Positioned(
              left: -4,
              top: -6,
              child: Image.asset('assets/passe/ic_coroa.webp', width: 26, height: 26, errorBuilder: (_, __, ___) => const Icon(Icons.workspace_premium_rounded, size: 18, color: _ouro)),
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
                Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                  if ('${p['raridade']}'.startsWith('lend')) Positioned(left: -26, right: -26, top: -26, bottom: -26, child: _efeito(RaiosLuz(_luz))),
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
                  Positioned.fill(child: _efeito(Brilhos(_luz, quantos: 5, tam: 9))),
                ]),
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
              Flutua(child: Image.asset('assets/passe/premium.webp', width: 40, height: 40)),
              const SizedBox(width: 8),
              const Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('👑 Passe Premium ativo', style: TextStyle(color: _ouro, fontWeight: FontWeight.w900, fontSize: 16)))),
            ])
          : Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                key: const Key('passe_premium'),
                onTap: _premium,
                child: Respira(
                  ate: 1.035,
                  child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA35BEB), Color(0xFF6224B0)]),
                    border: Border.all(color: _ouro, width: 2.6),
                    boxShadow: const [BoxShadow(color: Color(0xB3FFC83C), blurRadius: 20, spreadRadius: 1), BoxShadow(color: Color(0x88000000), offset: Offset(0, 4), blurRadius: 3)],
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
                  Positioned.fill(child: _efeito(PassaLuz(_luz, raio: 16, vezes: 3))),
                  Positioned.fill(child: _efeito(Brilhos(_luz, quantos: 10, tam: 11, voltas: 4))),
                ])),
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
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Positioned(left: 0, right: 0, top: -84, bottom: -84, child: _efeito(RaiosLuz(_luz, forca: .7))),
                Flutua(child: Image.asset('assets/passe/logo_ticker_pass.webp', key: const Key('passe_logo'), height: 88, errorBuilder: (_, __, ___) => _contorno('TICKER PASS', 30, cor: _ouro))),
                SizedBox(width: 150, height: 70, child: _efeito(Brilhos(_luz, quantos: 9, tam: 11, voltas: 4))),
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
                        Conta(
                          frac,
                          builder: (v) => FractionallySizedBox(
                            widthFactor: v,
                            child: Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF55C8FF), Color(0xFF1E78D6)]))),
                          ),
                        ),
                        Positioned.fill(child: _efeito(PassaLuz(_luz, raio: 12, vezes: 3, atraso: .4))),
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
              Expanded(
                child: Stack(children: [
                  Center(child: Image.asset('assets/passe/faixa_premium.webp', height: 40, semanticLabel: 'PREMIUM')),
                  Positioned.fill(left: 12, right: 12, child: _efeito(Brilhos(_luz, quantos: 7, tam: 9, voltas: 4))),
                ]),
              ),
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
