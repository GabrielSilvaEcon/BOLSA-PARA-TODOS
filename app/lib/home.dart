import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'cenario.dart';
import 'missoes.dart';
import 'navegacao.dart';
import 'ranking.dart' show rankingPedido;
import 'setups.dart';
import 'tour.dart';
import 'procurar.dart';
import 'torneio_hora.dart';

/// Tela inicial (a "capa" do jogo), igual à arte de referência, sem rolagem:
///   1. placa do jogador (escudo, nome e divisão) e quadro com o saldo da Carteira em T$
///   2. o urso do joinha e a placa do Desafio do dia (contagem e se você já jogou)
///   3. os botões grandes do Trade Battle e do Ticker Battle
///   4. lista (Cenário, Torneio, Carteira, Missões, Loja), a liga no centro (escudo com louros, faixa da divisão, troféus e barra)
///      e, à direita, Mercado em Alta/Baixa e a melhor nota do Desafio
/// Dados: `GET /eu` e `GET /home` (indicadores, missões, cenário, desafio, troféus, torneio e pedidos de amizade).
class HomeTela extends StatefulWidget {
  const HomeTela({super.key, required this.api});
  final Api api;

  @override
  State<HomeTela> createState() => _HomeTelaState();
}

const _ouro = Color(0xFFF7C84A);
class _HomeTelaState extends State<HomeTela> {
  Map<String, dynamic>? _eu, _home;
  String? _erro;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final r = await Future.wait([widget.api.get('/eu'), widget.api.get('/home').catchError((_) => <String, dynamic>{})]);
      if (mounted) {
        setState(() {
          _eu = r[0];
          _home = r[1];
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = 'Não consegui carregar a sua Home agora.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Map get _comp => (_home?['competicao'] as Map?) ?? const {};
  Map get _div => (_comp['divisao'] as Map?) ?? const {};
  /// Abre uma tela e, na volta, relê a Home (missões, troféus e o desafio podem ter mudado).
  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1A47),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF000A4A), Color(0xFF000B70)]),
            ),
          ),
          SafeArea(
            child: _carregando && _eu == null
                ? Padding(padding: const EdgeInsets.all(10), child: _esqueleto())
                : _erro != null && _eu == null
                    ? _erroTela()
                    : RefreshIndicator(onRefresh: _carregar, child: LayoutBuilder(builder: (ctx, c) => _cena(c.maxWidth, c.maxHeight))),
          ),
        ],
      ),
    );
  }

  // ---- A tela inicial (réplica da arte): a cidade com a ilha do touro ao fundo; em cima os cartões da liga, do XP e das Missões;
  // ao lado da ilha, Cenário e Carteira; embaixo Editar Setups, Procurar Adversário e Torneio. Medidas em pixels da arte (841 x 1170).
  static const _aw = 841.0, _ah = 1170.0;

  Widget _cena(double w, double h) {
    final s = w / _aw;                                   // a arte ocupa a largura toda e fica presa embaixo
    final altura = math.max(h, _ah * s + 150);           // os cartões ficam por cima do céu da arte
    final topoArte = altura - _ah * s;
    Positioned na(double x, double y, double ww, double hh, Widget filho) =>
        Positioned(left: x * s, top: topoArte + y * s, width: ww * s, height: hh * s, child: filho);
    Widget toque(VoidCallback f) => GestureDetector(behavior: HitTestBehavior.opaque, onTap: f, child: const SizedBox.expand());
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        width: w,
        height: altura,
        child: Stack(children: [
          Positioned(left: 0, right: 0, top: topoArte, height: _ah * s, child: Image.asset('assets/home/n_fundo_home.webp', fit: BoxFit.fill)),
          // emenda suave entre o céu de cima e o topo da arte
          Positioned(left: 0, right: 0, top: topoArte - 1, height: 90 * s, child: const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF000B70), Color(0x00000B70)])),
          )),
          // Cenário e Carteira já estão desenhados na arte: só a área de toque
          na(683, 275, 140, 140, toque(() => _abrir(CenarioTela(api: widget.api)))),
          na(683, 440, 140, 140, toque(() => _abrir(CarteiraTela(api: widget.api)))),
          // os três botões de baixo (arte nítida por cima da arte do fundo, com o efeito de apertar)
          na(18, 876, 216, 171, Pressionavel(aoTocar: () => _abrir(SetupsTela(api: widget.api)), child: Image.asset('assets/home/n_btn_setups.webp', fit: BoxFit.fill))),
          na(244, 872, 352, 180, Pressionavel(aoTocar: () => procurarAdversario(context, widget.api), child: TourAlvo(id: 'home_rank', child: Image.asset('assets/home/n_btn_procurar.webp', fit: BoxFit.fill)))),
          na(604, 862, 214, 198, Pressionavel(aoTocar: () => _abrir(TorneioHoraTela(api: widget.api)), child: TourAlvo(id: 'home_trade', child: Image.asset('assets/home/n_btn_torneio.webp', fit: BoxFit.fill)))),
          // os cartões do topo
          Positioned(left: 10, right: 10, top: 8, child: Entrada(ordem: 0, child: _cartoes())),
        ]),
      ),
    );
  }

  BoxDecoration _cartao(List<Color> cores) => BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores),
        border: Border.all(color: const Color(0xFF3F8CFF), width: 2),
        boxShadow: const [BoxShadow(color: Color(0x663F8CFF), blurRadius: 10), BoxShadow(color: Color(0x99000814), offset: Offset(0, 3), blurRadius: 4)],
      );

  Widget _cartoes() {
    final dv = _div;
    final deg = (dv['degrau'] as num?)?.toInt() ?? 1, nDeg = (dv['degraus'] as num?)?.toInt() ?? 10;
    final nivel = _eu?['nivel'] as Map?;
    final noNivel = (nivel?['xp_no_nivel'] as num?)?.toInt() ?? 0, faixa = (nivel?['xp_faixa'] as num?)?.toInt() ?? 0;
    final pct = ((nivel?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final m = (_home?['missoes'] as Map?) ?? const {};
    final total = (m['total'] as num?)?.toInt() ?? 0, feitas = (m['feitas'] as num?)?.toInt() ?? 0;
    const titulo = TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xAA000000), offset: Offset(0, 1.5))]);
    return Column(children: [
      SizedBox(
        height: 76,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Pressionavel(
              aoTocar: () {
                rankingPedido.value = 'trade';
                abrirAba(3);
              },
              child: TourAlvo(
                id: 'home_liga',
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
                  decoration: _cartao(const [Color(0xFF241A7A), Color(0xFF150F52)]),
                  child: Row(children: [
                    Image.asset('assets/home/n_ic_escudo.webp', height: 58),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                        FittedBox(child: Text('Liga ${dv['nome'] ?? 'Bronze'}', style: titulo)),
                        FittedBox(
                          child: Row(children: [
                            const Icon(Icons.stairs_rounded, color: _ouro, size: 20),
                            const SizedBox(width: 4),
                            Text('Degrau $deg/$nDeg', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _ouro, shadows: [Shadow(color: Color(0xFF5A2A00), offset: Offset(0, 2))])),
                          ]),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
              decoration: _cartao(const [Color(0xFF103C9E), Color(0xFF0A2468)]),
              child: Row(children: [
                Image.asset('assets/home/n_ic_estrela.webp', height: 56),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    const FittedBox(child: Text('XP do Nível', style: titulo)),
                    FittedBox(child: Text('$noNivel / $faixa', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white))),
                    const SizedBox(height: 3),
                    _barra(pct),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Pressionavel(
        aoTocar: () => _abrir(MissoesTela(api: widget.api)),
        child: Container(
          height: 66,
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          decoration: _cartao(const [Color(0xFF103C9E), Color(0xFF0A2468)]),
          child: Row(children: [
            Image.asset('assets/home/n_ic_prancheta.webp', height: 54),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Missões', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                Text(total == 0 ? 'Veja suas missões' : feitas >= total ? 'Todas concluídas!' : 'Faltam ${total - feitas} de $total',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFDCE7FF))),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD34A), Color(0xFFF29A0B)]),
                border: Border.all(color: const Color(0xFF8A4A00), width: 1.5),
              ),
              child: Text('$feitas/$total', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFF7A3A00), offset: Offset(0, 1.5))])),
            ),
            const Icon(Icons.chevron_right_rounded, color: _ouro, size: 28),
          ]),
        ),
      ),
    ]);
  }

  /// Barra dourada grossa até a próxima divisão (sempre mostra um pedacinho, como na arte).
  Widget _barra(double v) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: math.max(0.1, v.clamp(0.0, 1.0))),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (ctx, x, _) => Container(
          height: 14,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0xFF07112E), border: Border.all(color: const Color(0xFF2B4F9E))),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: x,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFF5A623), Color(0xFFD9861A)]),
                ),
              ),
            ),
          ),
        ),
      );

  /// Home ainda chegando: os mesmos blocos em cinza, no lugar de um giro no vazio.
  Widget _esqueleto() => const Column(children: [
        Esqueleto(altura: 58, raio: 18),
        SizedBox(height: 8),
        Expanded(child: Esqueleto(raio: 18)),
        SizedBox(height: 8),
        Row(children: [
          Expanded(child: Esqueleto(altura: 74, raio: 18)),
          SizedBox(width: 8),
          Expanded(child: Esqueleto(altura: 74, raio: 18)),
        ]),
        SizedBox(height: 8),
        Esqueleto(altura: 96, raio: 18),
        SizedBox(height: 8),
        Esqueleto(altura: 40, raio: 18),
      ]);

  Widget _erroTela() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
          TextButton(onPressed: () => Supabase.instance.client.auth.signOut(), child: const Text('Sair')),
        ]),
      );
}
