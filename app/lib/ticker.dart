import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'aprender.dart' show FundoCidade;
import 'cartas.dart';
import 'colecao.dart';
import 'setups.dart' show revelarSetup;
import 'ticker_duelo.dart';
import 'ticker_online.dart';

export 'cartas.dart' show CartaTk, tkBase, valoresDoDuelo, dadosDoDuelo, CatalogoCartas, revelarCartas;

/// Ticker Battle (como no app antigo, battle_app.py): cartas de ações com os indicadores REAIS (dividendos, ROE, P/L…).
/// Central (arte do Modo Multiplayer): DESAFIAR (duelo online), treinar contra o sistema, EDITAR DECK (Coleção) e Como funciona.
/// Duelo contra o Sistema: 3 rodadas, você escolhe quais cartas entram → Resultado com o Raio-X.
/// Quem decide tudo é o servidor (mesmas regras de battle.py): o app só manda "qual carta" e "qual indicador".
class TickerTela extends StatefulWidget {
  const TickerTela({super.key, required this.api});
  final Api api;

  @override
  State<TickerTela> createState() => _TickerTelaState();
}

const lilas = Color(0xFFD4E2F7);

/// Ícone do indicador (os mesmos nomes do app antigo).
const iconesInd = {
  'paid': Icons.paid_rounded,
  'show_chart': Icons.show_chart_rounded,
  'swap_vert': Icons.swap_vert_rounded,
  'trending_down': Icons.trending_down_rounded,
  'savings': Icons.savings_rounded,
  'percent': Icons.percent_rounded,
  'calculate': Icons.calculate_rounded,
  'balance': Icons.balance_rounded,
  'shield': Icons.shield_rounded,
};

class _TickerTelaState extends State<TickerTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  bool _comoAberto = false;
  bool _iniciando = false;

  @override
  void initState() {
    super.initState();
    CatalogoCartas.carregar(widget.api);
    _carregar();
  }

  String? _ativa; // duelo online ainda aberto (para voltar a ele)

  Future<void> _online() async {
    final d = _d;
    if (d == null) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OnlineTela(api: widget.api, baralhoValido: d['valido'] == true)));
    _carregar();
  }

  Future<void> _voltarOnline() async {
    final id = _ativa;
    if (id == null) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PartidaOnlineTela(api: widget.api, pid: id)));
    _carregar();
  }

  Future<void> _carregar() async {
    widget.api.get('/ticker/online/ativa').then((r) {
      if (mounted) setState(() => _ativa = r['id'] as String?);
    }).catchError((_) {});
    try {
      final r = await widget.api.get('/ticker/central');
      if (!mounted) return;
      setState(() { _d = r; _erro = null; });
      if (r['tutorial_pendente'] == true && mounted) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TutorialBattleTela(api: widget.api)));
        if (mounted) _carregar();
      }
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  Future<void> _baralho() async {
    final d = _d;
    if (d == null) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ColecaoTela(api: widget.api)));
    _carregar();
  }

  Future<void> _jogar() async {
    final d = _d;
    if (d == null || _iniciando) return;
    if (d['valido'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${d['msg'] ?? 'Equipe suas cartas na Coleção primeiro.'}')));
      return _baralho();
    }
    setState(() => _iniciando = true);
    try {
      final r = await widget.api.post('/ticker/duelo');
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DueloTela(api: widget.api, inicio: r, indicadores: (d['indicadores'] as Map).cast())));
      _carregar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _iniciando = false);
    }
  }

  static const _fundo = Color(0xFF020014);   // a cor das bordas da arte (roxo-noite quase preto): arte e fundo se emendam

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _carregar,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Entrada(ordem: 0, child: _heroi()),
                if (d == null && _erro == null) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
                if (_erro != null && d == null) Padding(padding: const EdgeInsets.all(12), child: _caixa(child: Text(_erro!, style: const TextStyle(color: Colors.white)))),
                if (d != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Entrada(ordem: 1, child: _deck(d)),
                      const SizedBox(height: 10),
                      Entrada(ordem: 2, child: _como(d)),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Topo: a arte do Modo Multiplayer (urso de coroa, castelo e o botão DESAFIAR da própria arte, que abre o duelo online).
  /// Embaixo do botão, no lugar do "procurando adversário" da arte: treinar contra o sistema (ou voltar ao duelo online aberto).
  Widget _heroi() {
    return LayoutBuilder(builder: (ctx, c) {
      final w = c.maxWidth, h = w * 845 / 1008;
      final topo = MediaQuery.of(ctx).padding.top;
      return SizedBox(
        width: w,
        height: h,
        child: Stack(children: [
          Positioned.fill(child: Image.asset('assets/ticker/tk_heroi.webp', fit: BoxFit.cover, alignment: Alignment.topCenter)),
          Positioned(                                         // o pé da arte se dissolve no fundo da tela (sem faixa)
            left: 0,
            right: 0,
            bottom: 0,
            height: h * 0.1,
            child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00020014), _fundo]))),
          ),
          Positioned(
            left: 4,
            top: topo + 2,
            child: IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
          ),
          // o botão DESAFIAR é o da arte: a área de toque fica exatamente sobre ele
          Positioned(
            left: w * 0.228,
            width: w * 0.544,
            top: h * 0.712,
            height: h * 0.142,
            child: Semantics(
              button: true,
              label: _ativa != null ? 'Voltar para o duelo online' : 'Desafiar',
              child: Pressionavel(aoTocar: _ativa != null ? _voltarOnline : _online, child: const SizedBox.expand()),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: h * 0.88,
            child: Center(
              child: Pressionavel(
                aoTocar: _ativa != null ? _voltarOnline : _jogar,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: _ativa != null ? const Color(0xFFFFC83A) : const Color(0xFF2EE86B))),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _ativa != null ? 'Você tem um duelo online aberto · voltar' : (_iniciando ? 'Preparando o treino...' : 'Treinar contra o sistema'),
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFFD9E4FF)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right_rounded, size: 20, color: Color(0xFF8FB4F0)),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      );
    });
  }

  /// Card EDITAR DECK (a arte inteira, com o botão VER DECKS): abre a Coleção. Embaixo, como está o baralho.
  Widget _deck(Map d) {
    final deck = ((d['deck'] as List?) ?? const []).cast<String>();
    final ok = d['valido'] == true;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        button: true,
        label: 'Editar deck',
        child: Pressionavel(aoTocar: _baralho, child: Reflexo(raio: 16, intervalo: const Duration(milliseconds: 5200), child: Image.asset('assets/ticker/tk_deck.webp'))),
      ),
      const SizedBox(height: 6),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(ok ? Icons.check_circle_rounded : Icons.info_rounded, size: 16, color: ok ? const Color(0xFF8DF5C1) : const Color(0xFFFFD66B)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(ok ? '${deck.length} cartas equipadas · pronto para o duelo' : '${d['msg'] ?? 'Equipe suas cartas na Coleção'}',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: ok ? const Color(0xFF8DF5C1) : const Color(0xFFFFD66B))),
        ),
      ]),
    ]);
  }

  // ---- Como funciona (roxo com borda, no tom da arte)
  Widget _como(Map d) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF5B3FB0), width: 1.4), color: const Color(0xE0160B3A)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => setState(() => _comoAberto = !_comoAberto),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                const Icon(Icons.help_outline, size: 22, color: Color(0xFFC59BFF)),
                const SizedBox(width: 8),
                const Expanded(child: Text('Como funciona', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white))),
                Icon(_comoAberto ? Icons.expand_less : Icons.expand_more, color: Colors.white),
              ]),
            ),
          ),
          if (_comoAberto)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Text(
                'Cada carta é uma ação real da B3 com 3 indicadores de verdade: P/L, DY (dividendos) e ROE. O seu baralho são as cartas '
                'equipadas na Coleção (1 de cada raridade). Ao evoluir uma carta você melhora um desses atributos só no jogo: o dado real não muda. '
                'No Duelo Clássico são ${d['rodadas'] ?? 3} rodadas: você escolhe a carta e o indicador; o sistema escolhe a carta dele por uma '
                'regra fixa e pública, sem olhar os seus valores. Cada indicador tem a sua regra (maior vence, menor vence ou menor positivo vence). '
                'Valores iguais empatam a rodada. Cada carta joga uma vez. Vence quem ganhar mais rodadas.\n\n'
                'Jogo educativo: dados reais, nenhuma recomendação de investimento. Duelos contra o sistema não pagam XP nem moedas.',
                style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFE9F1FF)),
              ),
            ),
        ]),
      );
}

Widget _caixa({required Widget child, Color borda = const Color(0xFF4F88E6)}) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borda, width: 2),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF134188), Color(0xFF0B2C5E)]),
        boxShadow: [BoxShadow(color: borda.withValues(alpha: 0.35), blurRadius: 12)],
      ),
      child: child,
    );

// ===================================================================================== Tutorial de Boas-Vindas

/// Fluxo de onboarding do Ticker Battle: aparece uma única vez quando o jogador entra pela primeira vez.
/// Passo 0 → introdução + abertura do Baú Iniciante → revelarCartas (animação existente).
/// Passo 1 → instrução para equipar cartas na Coleção.
/// Passo 2 → confirmação e botão "Batalhar!".
class TutorialBattleTela extends StatefulWidget {
  const TutorialBattleTela({super.key, required this.api});
  final Api api;

  @override
  State<TutorialBattleTela> createState() => _TutorialBattleTelaState();
}

class _TutorialBattleTelaState extends State<TutorialBattleTela> {
  int _passo = 0;
  bool _abrindo = false;

  Future<void> _abrirBau() async {
    if (_abrindo) return;
    setState(() => _abrindo = true);
    try {
      final r = await widget.api.post('/ticker/tutorial/bau');
      final cartas = (r['cartas'] as List? ?? []).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();
      if (!mounted) return;
      await revelarCartas(context, cartas, titulo: 'Baú Iniciante aberto!');
      final st = r['setup']; // brinde: a carta do setup básico
      if (mounted && st is Map) await revelarSetup(context, st.cast<String, dynamic>(), titulo: '🎁 PRESENTE DE BOAS-VINDAS!');
      if (mounted) setState(() { _passo = 1; _abrindo = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _abrindo = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _irColecao() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ColecaoTela(api: widget.api)));
    if (mounted) setState(() => _passo = 2);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(fit: StackFit.expand, children: [
          const FundoCidade(),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xCC061730), Color(0xAA061730)],
          ))),
          SafeArea(child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: KeyedSubtree(key: ValueKey(_passo), child: switch (_passo) {
              0 => _passoIntro(),
              1 => _passoDeck(),
              _ => _passoFinal(),
            }),
          )),
        ]),
      ),
    );
  }

  Widget _passoIntro() => _corpo(
    icone: const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFB938), size: 72),
    titulo: 'Bem-vindo ao\nTicker Battle!',
    corpo: 'Colete cartas das maiores empresas do Brasil e dispute duelos com seus indicadores reais de mercado.',
    centro: Reflexo(
      raio: 24,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/loja/bau_raro.webp', width: 150),
        const SizedBox(height: 6),
        const Text('Baú Iniciante', style: TextStyle(color: Color(0xFFFFB938), fontWeight: FontWeight.bold, fontSize: 15)),
      ]),
    ),
    botao: FilledButton.icon(
      onPressed: _abrindo ? null : _abrirBau,
      icon: _abrindo
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
          : const Icon(Icons.lock_open_rounded),
      label: Text(_abrindo ? 'Abrindo...' : 'Abrir meu Baú!'),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFFFB938), foregroundColor: Colors.black87,
        minimumSize: const Size(double.infinity, 52),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );

  Widget _passoDeck() => _corpo(
    icone: const Icon(Icons.style_rounded, color: Color(0xFF6B99FF), size: 72),
    titulo: 'Monte seu Deck!',
    corpo: 'Monte o baralho na Coleção: até 5 cartas, e o duelo usa 3 delas. Toque em cada carta e selecione "Equipar".',
    centro: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (var i = 0; i < 3; i++) ...[
        Container(
          width: 68, height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF1A3A6B), Color(0xFF0A1F45)]),
            border: Border.all(color: const Color(0xFF4DA3FF), width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x554DA3FF), blurRadius: 12)],
          ),
          child: const Icon(Icons.style_rounded, color: Color(0xFF4DA3FF), size: 34),
        ),
        if (i < 2) const SizedBox(width: 10),
      ],
    ]),
    botao: FilledButton.icon(
      onPressed: _irColecao,
      icon: const Icon(Icons.collections_bookmark_rounded),
      label: const Text('Ir para a Coleção'),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF4DA3FF), foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 52),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );

  Widget _passoFinal() => _corpo(
    icone: const Icon(Icons.sports_esports_rounded, color: Color(0xFF26D07C), size: 72),
    titulo: 'Pronto para batalhar!',
    corpo: 'Seu deck está montado. Dispute seu primeiro Ticker Battle e veja quais ações vencem na prática!',
    centro: const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFB938), size: 100),
    botao: FilledButton.icon(
      onPressed: () => Navigator.of(context).pop(),
      icon: const Icon(Icons.play_arrow_rounded),
      label: const Text('Batalhar agora!'),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF26D07C), foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 52),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );

  Widget _corpo({required Widget icone, required String titulo, required String corpo, required Widget centro, required Widget botao}) {
    return Column(children: [
      const SizedBox(height: 24),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [
        const SizedBox(width: 48),
        const Spacer(),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++) ...[
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: _passo == i ? 24 : 8, height: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: _passo == i ? const Color(0xFFFFB938) : const Color(0x44FFFFFF),
              ),
            ),
            if (i < 2) const SizedBox(width: 6),
          ],
        ]),
        const Spacer(),
        const SizedBox(width: 48),
      ])),
      const Spacer(),
      icone,
      const SizedBox(height: 16),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: Text(
        titulo, textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, height: 1.2),
      )),
      const SizedBox(height: 10),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 32), child: Text(
        corpo, textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, color: Color(0xFFB5C8E6), height: 1.45),
      )),
      const Spacer(),
      centro,
      const Spacer(),
      Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), child: botao),
    ]);
  }
}
