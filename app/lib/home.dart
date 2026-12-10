import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'cenario.dart';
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

class _HomeTelaState extends State<HomeTela> {
  Map<String, dynamic>? _eu;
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
      final r = await widget.api.get('/eu');
      if (mounted) setState(() => _eu = r);
    } catch (e) {
      if (mounted) setState(() => _erro = 'Não consegui carregar a sua Home agora.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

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
            bottom: false,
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

  // ---- A tela inicial (réplica da arte): a cidade com a ilha do touro ao fundo; a arte inteira cabe na tela;
  // ao lado da ilha, Cenário e Carteira; embaixo Editar Setups, Procurar Adversário e Torneio. Medidas em pixels da arte (841 x 1170).
  static const _aw = 841.0, _ah = 1170.0;

  Widget _cena(double w, double h) {
    // A arte cobre a tela toda (sem faixas azuis nas laterais nem embaixo), presa embaixo. Para não cortar os botões
    // das pontas, as laterais perdem no máximo 2% cada; se ainda sobrar altura, o céu de cima completa.
    final s = math.min(math.max(w / _aw, h / _ah), w / (_aw * 0.96));
    final altura = h;
    final topoArte = altura - _ah * s;
    final esq = (w - _aw * s) / 2;
    Positioned na(double x, double y, double ww, double hh, Widget filho) =>
        Positioned(left: esq + x * s, top: topoArte + y * s, width: ww * s, height: hh * s, child: filho);
    Widget toque(VoidCallback f) => GestureDetector(behavior: HitTestBehavior.opaque, onTap: f, child: const SizedBox.expand());
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        width: w,
        height: altura,
        child: Stack(children: [
          Positioned(left: esq, width: _aw * s, top: topoArte, height: _ah * s, child: Image.asset('assets/home/n_fundo_home.webp', fit: BoxFit.fill)),
          // celular comprido: o céu da arte esticado até o topo, para não sobrar faixa escura
          if (topoArte > 0)
            Positioned(left: 0, right: 0, top: 0, height: topoArte + 30 * s, child: Image.asset('assets/home/n_ceu_home.webp', fit: BoxFit.fill)),
          // Cenário e Carteira já estão desenhados na arte: só a área de toque
          na(683, 275, 140, 140, toque(() => _abrir(CenarioTela(api: widget.api)))),
          na(683, 440, 140, 140, toque(() => _abrir(CarteiraTela(api: widget.api)))),
          // os três botões de baixo (arte nítida por cima da arte do fundo, com o efeito de apertar)
          na(18, 876, 216, 171, Pressionavel(aoTocar: () => _abrir(SetupsTela(api: widget.api)), child: Image.asset('assets/home/n_btn_setups.webp', fit: BoxFit.fill))),
          na(244, 872, 352, 180, Pressionavel(aoTocar: () => procurarAdversario(context, widget.api), child: TourAlvo(id: 'home_rank', child: Image.asset('assets/home/n_btn_procurar.webp', fit: BoxFit.fill)))),
          na(604, 862, 214, 198, Pressionavel(aoTocar: () => _abrir(TorneioHoraTela(api: widget.api)), child: TourAlvo(id: 'home_trade', child: Image.asset('assets/home/n_btn_torneio.webp', fit: BoxFit.fill)))),
          // os cartões do topo
        ]),
      ),
    );
  }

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
