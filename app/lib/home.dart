import 'dart:ui' as ui;
import 'conquistas_batalha.dart' show abrirConquistasBatalha;
import 'passe_tela.dart';
import 'visual_batalha.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'conta.dart' show ContaTela;
import 'ds.dart';
import 'efeitos_home.dart';
import 'cla/cla_inicio.dart' show ClaInicio;
import 'mensagens.dart';
import 'cabecalho.dart';
import 'navegacao.dart';
import 'perfil_meu.dart' show rotaPerfil;
import 'personagem/personagem.dart';
import 'social.dart';
import 'cofres.dart';
import 'portal.dart';
import 'tour.dart';
import 'procurar.dart';
import 'liga_tela.dart';
import 'semana_resumo.dart';
import 'escola/escola.dart';

/// Tela inicial (a "capa" do jogo), igual à arte de referência, sem rolagem:
///   1. placa do jogador (escudo, nome e divisão) e quadro com o saldo da Carteira em T$
///   2. o urso do joinha e a placa do Desafio do dia (contagem e se você já jogou)
///   3. os botões grandes do Trade Battle e do Ticker Battle
///   4. lista (Cenário, Torneio, Carteira, Missões, Loja), a liga no centro (escudo com louros, faixa da divisão, troféus e barra)
///      e, à direita, Mercado em Alta/Baixa e a melhor nota do Desafio
/// Dados: `GET /eu` e `GET /home` (indicadores, missões, cenário, desafio, troféus, torneio e pedidos de amizade).
/// Nível em que o Clã abre (o jogador novo conhece primeiro o treino, a batalha e as lições).
const nivelCla = 5;

/// Clã liberado para este nível? Sem nível conhecido (carregando), libera.
bool claLiberado(int? nivel) => nivel == null || nivel >= nivelCla;

class HomeTela extends StatefulWidget {
  const HomeTela({super.key, required this.api});
  final Api api;

  @override
  State<HomeTela> createState() => _HomeTelaState();
}

class _HomeTelaState extends State<HomeTela> with TickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
    Efeitos.reduzidos.removeListener(_efeitosMudaram);
    saldoMudou.removeListener(_saldoMudou);
    _pulso.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _eu, _home;
  Map? _conq; // /batalha/conquistas: a missão do dia
  int _nMensagens = 0;
  Map _cart = const {}; // /carteira: patrimônio em T\$
  String? _erro;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
    Efeitos.reduzidos.addListener(_efeitosMudaram);
    saldoMudou.addListener(_saldoMudou);
  }

  /// Saldo mudou em outra tela (fim de partida, loja, lição): relê o patrimônio sem a tela de carregando.
  void _saldoMudou() {
    if (!mounted) return;
    widget.api.get('/trade/saldo').then((r) {
      if (r['saldo'] != null) patrimonioConhecido = r['saldo'];
      if (mounted) setState(() => _cart = {'patrimonio': r['saldo']});
    }).catchError((_) {});
    carregarVisualBatalha(widget.api);
    widget.api.get('/home').then((r) {
      if (mounted) setState(() => _home = r);
    }).catchError((_) {});
  }

  void _efeitosMudaram() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Efeitos.iniciar(context); // decide sozinho se o celular aguenta os efeitos
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      widget.api.get('/mensagens/contagem').then((r) {
        if (mounted) setState(() => _nMensagens = (r['n'] as num?)?.toInt() ?? 0);
      }).catchError((_) {});
      widget.api.get('/trade/saldo').then((r) {
        if (r['saldo'] != null) patrimonioConhecido = r['saldo'];
        if (mounted) setState(() => _cart = {'patrimonio': r['saldo']});
      }).catchError((_) {});
      widget.api.get('/home').then((r) {
        if (mounted) setState(() => _home = r);
      }).catchError((_) {});
      widget.api.get('/batalha/conquistas').then((r) {
        if (mounted) setState(() => _conq = r);
      }).catchError((_) {});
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

  /// Abre o Meu Perfil (o cartão com nome e liga).
  Future<void> _perfil() async {
    await Navigator.of(context).push(rotaPerfil(widget.api));
    if (mounted) _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _carregando && _eu == null
          ? SafeArea(child: Padding(padding: const EdgeInsets.all(10), child: _esqueleto()))
          : _erro != null && _eu == null
              ? SafeArea(child: _erroTela())
              : RefreshIndicator(onRefresh: _carregar, child: LayoutBuilder(builder: (ctx, c) => _cena(c.maxWidth, c.maxHeight))),
    );
  }

  // ---- A tela inicial: a cidade com a ilha do touro de ponta a ponta (sem cabeçalho); por cima, no topo, a barrinha do XP e
  // das moedas, o cartão do jogador (nome e liga) e os botões Perfil, Notícias e "..."; ao lado da ilha, Cenário e Carteira;
  // embaixo Minha Mesa, Procurar Adversário e Torneio. Medidas em pixels da arte (841 x 1170).

  Widget _cena(double w, double hTotal) {
    final topo = MediaQuery.paddingOf(context).top;
    // o céu vai até a borda de baixo (passa por trás do menu); os botões e a arena ficam acima do menu
    final h = hTotal - dsAlturaMenu(context, w);
    final liga = '${_div['id'] ?? 'bronze'}';
    ligaArena.value = liga; // o portal da batalha usa a mesma arena
    final g = DsHome.de(w, h, topo); // a grade do design system (ds.dart): tudo do mesmo tamanho em qualquer aparelho

    // de baixo para cima (como na arte aprovada): cofres, missão do dia, BATALHAR; acima, o palco do touro x urso entre a liga e o botão
    final ga = g.util;
    final altC = g.alturaCofres * 1.15;
    final topoCof = h - Ds.e8 - altC;
    const hMis = 40.0;
    final topoMis = topoCof - Ds.e8 - hMis;
    final hb = g.alturaBaixo * 0.92;
    final topoBat = topoMis - Ds.e12 - hb;
    final largLiga = math.min(w * 0.84, 460.0);
    final altLiga = largLiga / (1316 / 320);
    final topoLiga = topo + Ds.e8 + _altTopo + altLiga * 0.42;   // o troféu sai por cima da faixa
    final fimLiga = topoLiga + altLiga + 16 + Ds.e8;
    // atalhos laterais: no máximo do tamanho que cabe entre a liga e o BATALHAR (4 de cada lado sem encostar na liga)
    const nLat = 3;
    final at = math.min(g.atalho * 0.92, (topoBat - Ds.e16 - fimLiga - (nLat - 1) * Ds.e8) / nLat);
    // atalhos laterais: empilhados de baixo para cima a partir do palco (o de baixo é o último da lista)
    double yLat(int i, int n) => topoBat - Ds.e16 - (n - i) * at - (n - 1 - i) * Ds.e8;
    final esquerda = <Widget>[
      TourAlvo(id: 'home_treino', child: _lateral('assets/home2/treino.webp', 'Treino', () => abrirEscola(context, widget.api))),
      KeyedSubtree(key: const Key('home_cla'), child: _lateral('assets/home2/cla.webp', claLiberado(_nivelAtual) ? 'Clã' : 'Clã 🔒', _tocarCla)),
      KeyedSubtree(key: const Key('home_deck'), child: _lateral('assets/home2/deck.webp', 'Deck', () => abrirAba(5))),
    ];
    final direita = <Widget>[
      KeyedSubtree(key: const Key('home_conquistas'), child: _lateral('assets/home2/conquistas.webp', 'Conquistas', () => abrirConquistasBatalha(context, widget.api))),
      KeyedSubtree(key: const Key('home_ticker_pass'), child: _lateral('assets/home2/ticker_pass.webp', 'Passe', () => _abrir(PasseTela(api: widget.api)))),
      KeyedSubtree(key: _chaveMais, child: _lateral('assets/home2/mais_novo.webp', 'Mais', _mais, aviso: _nMensagens)),
    ];
    final palcoTopo = fimLiga;
    final palcoAlt = (topoBat - Ds.e8 - palcoTopo).clamp(80.0, 2000.0);
    final palcoLarg = math.min(w - 2 * (at * 0.55), palcoAlt * 1.25);
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        width: w,
        height: hTotal,
        child: Stack(children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFF070D26))),
          Positioned.fill(child: IgnorePointer(child: Image.asset('assets/home3/fundo.webp', fit: BoxFit.cover, alignment: Alignment.topCenter))),
          // o palco: touro x urso, centralizado no espaço livre
          Positioned(
            left: (w - palcoLarg) / 2,
            width: palcoLarg,
            top: palcoTopo,
            height: palcoAlt,
            child: IgnorePointer(child: Image.asset('assets/home3/touro_urso.webp', key: const Key('home_palco'), fit: BoxFit.contain, alignment: Alignment.bottomCenter)),
          ),
          for (var i = 0; i < esquerda.length; i++)
            Positioned(left: Ds.margem / 2, top: yLat(i, esquerda.length), width: at, height: at, child: esquerda[i]),
          for (var i = 0; i < direita.length; i++)
            Positioned(right: Ds.margem / 2, top: yLat(i, direita.length), width: at, height: at, child: direita[i]),
          // liga: troféus e barra até a próxima liga
          if (_div['nome'] != null)
            Positioned(left: (w - largLiga) / 2, width: largLiga, top: topoLiga, height: altLiga, child: _faixaLiga(largLiga, altLiga)),
          // BATALHAR: o maior botão da tela
          Positioned(
            left: (w - ga) / 2 + ga * 0.12,
            width: ga * 0.6,
            top: topoBat,
            height: hb,
            child: TourAlvo(id: 'home_trade', child: TourAlvo(id: 'home_rank', child: BrilhoPulsante(t: _pulso, cor: const Color(0xFF32D27A), child: _batalhar(() => procurarAdversario(context, widget.api))))),
          ),
          Positioned(left: (w - ga) / 2 + ga * 0.75, width: ga * 0.2, top: topoBat + hb * 0.08, height: hb * 0.84, child: _botaoModo()),
          Positioned(left: (w - ga) / 2, width: ga, top: topoMis, height: hMis, child: _missaoDoDia()),
          Positioned(left: (w - ga) / 2, width: ga, top: topoCof, height: altC, child: FilaCofres(api: widget.api, altura: altC)),
          Positioned(left: Ds.margem, right: Ds.margem, top: topo + Ds.e8, child: _topo(g)),
        ]),
      ),
    );
  }

  /// O botão principal: verde, borda dourada, "BATALHAR" grande e "X1 · 2 minutos" embaixo.
  Widget _batalhar(VoidCallback f) => Pressionavel(
        aoTocar: f,
        brilho: const Color(0xFF32D27A),
        child: Container(
          key: const Key('home_batalhar'),
          decoration: ShapeDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BEA6E), Color(0xFF1AA845)]),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFFFFD24A), width: 3.5)),
            shadows: const [BoxShadow(color: Color(0x8832D27A), blurRadius: 18), BoxShadow(color: Color(0xAA000000), blurRadius: 0, offset: Offset(0, 5))],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              flex: 2,
              child: FittedBox(
                child: Text('BATALHAR',
                    style: TextStyle(fontFamily: 'Baloo2', fontSize: 40, height: 1, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFF0B5A24), offset: Offset(0, 3))])),
              ),
            ),
            Flexible(
              child: FittedBox(child: Text(modoBatalha.value == 'rapida' ? 'X1 · 2 minutos' : 'X1 · ${_modos[modoBatalha.value]}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFFFF3B0)))),
            ),
          ]),
        ),
      );

  static const _modos = {'rapida': 'Rápida', 'intermediaria': 'Média', 'longa': 'Longa'};

  /// MODO: escolhe a duração da batalha (vale para o próximo BATALHAR).
  Widget _botaoModo() => ValueListenableBuilder<String>(
        valueListenable: modoBatalha,
        builder: (_, m, __) => Pressionavel(
          key: const Key('home_modo'),
          aoTocar: _escolherModo,
          brilho: const Color(0xFF3FB8FF),
          child: Container(
            decoration: ShapeDecoration(
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4FA8FF), Color(0xFF1A4FC8)]),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF9FD4FF), width: 2.4)),
              shadows: const [BoxShadow(color: Color(0xAA000000), blurRadius: 0, offset: Offset(0, 4))],
            ),
            padding: const EdgeInsets.all(5),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Expanded(child: FittedBox(child: Icon(Icons.sync_alt_rounded, color: Colors.white))),
              FittedBox(child: Text(_modos[m] ?? 'MODO', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud))),
            ]),
          ),
        ),
      );

  Future<void> _escolherModo() async {
    final m = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF101F48),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('Modo da batalha', style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFFFD24A)))),
          for (final (id, nome, desc) in const [('rapida', 'Rápida', 'Candles de 15 min · cerca de 2 min'), ('intermediaria', 'Média', 'Candles de 1 hora'), ('longa', 'Longa', 'Candles de 1 dia')])
            ListTile(
              key: Key('modo_$id'),
              leading: Icon(modoBatalha.value == id ? Icons.radio_button_checked : Icons.radio_button_off, color: const Color(0xFFFFD24A)),
              title: Text(nome, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
              subtitle: Text(desc, style: const TextStyle(color: Color(0xFFB9C6F0))),
              onTap: () => Navigator.of(c).pop(id),
            ),
          const SizedBox(height: 10),
        ]),
      ),
    );
    if (m != null && mounted) setState(() => modoBatalha.value = m);
  }

  /// Tira da missão do dia (a primeira ainda aberta); toque abre as Conquistas.
  Widget _missaoDoDia() {
    final mis = ((_conq?['missoes'] as List?) ?? const []).cast<Map>().where((m) => m['pego'] != true).toList();
    if (mis.isEmpty) return const SizedBox();
    final m = mis.firstWhere((m) => (m['progresso'] as num) < (m['meta'] as num), orElse: () => mis.first);
    final prog = ((m['progresso'] as num?) ?? 0).toDouble(), meta = ((m['meta'] as num?) ?? 1).toDouble();
    return Pressionavel(
      aoTocar: () => abrirConquistasBatalha(context, widget.api),
      child: Container(
        key: const Key('home_missao'),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: const Color(0xE6102452), border: Border.all(color: const Color(0xFF2E5FB0), width: 1.4)),
        child: Row(children: [
          const Text('🎯', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${m['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 3),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LinearProgressIndicator(value: (prog / meta).clamp(0.0, 1.0), minHeight: 6, backgroundColor: const Color(0xFF0A1F5A), color: const Color(0xFF3FA2FF)),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Text('${prog.toInt()}/${meta.toInt()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(width: 10),
          Container(width: 1, height: 26, color: const Color(0x553FA2FF)),
          const SizedBox(width: 8),
          const Text('🎟️', style: TextStyle(fontSize: 16)),
          const SizedBox(width: 4),
          Text(prog >= meta ? 'Resgatar!' : '+${m['pts']} pts do Passe', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: prog >= meta ? const Color(0xFF32D27A) : const Color(0xFFFFD24A))),
        ]),
      ),
    );
  }

  static const _altTopo = 92.0;

  /// Topo como na arte: avatar com o nível e a barra de XP à esquerda, a logo no meio e T$ / TC empilhados à direita.
  Widget _topo(DsHome g) {
    final nivel = _eu?['nivel'] as Map?;
    final pct = ((nivel?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final noNivel = nivel?['xp_no_nivel'], faixa = nivel?['xp_faixa'];
    final patr = _cart['patrimonio'] ?? patrimonioConhecido, moedas = _eu?['moedas'];
    return SizedBox(
      height: _altTopo,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TourAlvo(
          id: 'home_liga',
          child: GestureDetector(
            key: const Key('home_avatar'),
            onTap: _perfil,
            child: SizedBox(
              width: 84,
              child: Column(children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      padding: const EdgeInsets.all(3.5),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE58A), Color(0xFFD98E0A)]),
                        boxShadow: [BoxShadow(color: Color(0x88FFC233), blurRadius: 10)],
                      ),
                      child: ClipOval(child: Container(color: const Color(0xFF13306E), child: PersonagemFigura(cfg: personagemDe((_eu?['perfil'] as Map?)?['personagem']), tamanho: 65, busto: true))),
                    ),
                    Positioned(
                      right: -6,
                      bottom: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(7),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD866), Color(0xFFB8740A)]),
                          border: Border.all(color: const Color(0xFF4A2A00), width: 1.2),
                        ),
                        child: Text('${nivel?['nivel'] ?? '—'}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud)),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 13,
                    color: const Color(0xFF0A1F5A),
                    child: Stack(children: [
                      FractionallySizedBox(widthFactor: pct, child: Container(color: const Color(0xFF3FA2FF))),
                      Center(child: FittedBox(child: Text(noNivel is num && faixa is num ? '${inteiroHud(noNivel)}/${inteiroHud(faixa)}' : '', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud)))),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const Spacer(),                                   // sem logo no topo: o espaço fica livre entre o avatar e as moedas
        // a engrenagem: tudo o que é da conta (o perfil fica só com o jogador)
        Semantics(
          button: true,
          label: 'Configurações',
          child: GestureDetector(
            key: const Key('home_config'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _abrir(ContaTela(api: widget.api)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 8, 8),
              child: Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xE60A1638), border: Border.all(color: const Color(0xFFE8B84A), width: 1.6)),
                child: Image.asset('assets/perfil/ic_engrenagem.webp', filterQuality: FilterQuality.medium),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 128,
          child: Column(children: [
            _moeda(const SizedBox(width: 4), SaldoAnimado(valor: patr is num ? patr : null), () => _abrir(CarteiraTela(api: widget.api)), const Key('home_ts')),
            const SizedBox(height: 8),
            TourAlvo(
              id: 'cab_moedas',
              child: _moeda(Image.asset('assets/home/moeda_tc.webp', width: 26, height: 26),
                  Text(moedas is num ? inteiroHud(moedas) : '—', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud)), () => abrirAba(4), const Key('home_tc')),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _moeda(Widget icone, Widget valor, VoidCallback f, Key k) => GestureDetector(
        key: k,
        onTap: f,
        child: Container(
          height: 34,
          padding: const EdgeInsets.only(left: 4, right: 4),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), color: const Color(0xE60A1638), border: Border.all(color: const Color(0xFF2E5FB0), width: 1.4)),
          child: Row(children: [
            icone,
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: valor)),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BEA6E), Color(0xFF1AA845)])),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
            ),
          ]),
        ),
      );

  /// Faixa da liga como na arte: moldura dourada, troféu em cima do número de troféus, o nome da liga e a barra até a próxima. Toque abre a liga.
  /// Posições em fração da moldura (assets/home3/liga_faixa.webp, 1316 x 320).
  Widget _faixaLiga(double larg, double alt) {
    final d = _div;
    final tro = ((_home?['competicao'] as Map?)?['t'] as num?)?.toInt() ?? ((d['trofeus'] as num?)?.toInt() ?? 0);
    final pct = ((d['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final prox = d['prox'] as Map?;
    final premios = ((_home?['competicao'] as Map?)?['premios'] as num?)?.toInt() ?? 0; // prêmios esperando no caminho da liga
    Rect r(double x0, double y0, double x1, double y1) => Rect.fromLTRB(larg * x0, alt * y0, larg * x1, alt * y1);
    return Pressionavel(
      aoTocar: _divisoes,
      brilho: const Color(0xFFFFC93C),
      child: SizedBox(
        key: const Key('home_proximo_premio'),
        width: larg,
        height: alt,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: Image.asset('assets/home3/liga_faixa.webp', fit: BoxFit.fill)),
          Positioned.fromRect(rect: r(0.13, -0.42, 0.29, 0.56), child: Image.asset('assets/home3/trofeu.webp', fit: BoxFit.contain)),
          if (premios > 0)
            Positioned(
              right: larg * 0.02,
              top: -9,
              child: Container(
                key: const Key('home_liga_premios'),
                constraints: const BoxConstraints(minWidth: 24),
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0xFFFF3B3B), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white, width: 2)),
                child: Text('$premios', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
          Positioned.fromRect(
            rect: r(0.10, 0.55, 0.32, 0.79),
            child: FittedBox(child: Text(inteiroHud(tro), key: const Key('home_trofeus'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFD24A), shadows: contornoHud))),
          ),
          Positioned.fromRect(
            rect: r(0.36, 0.17, 0.80, 0.55),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('Liga ${d['nome'] ?? ''}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud)),
            ),
          ),
          Positioned.fromRect(
            rect: r(0.37, 0.615, 0.785, 0.725),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(alt),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pct),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOut,
                builder: (_, v, __) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: v,
                    heightFactor: 1,
                    child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE066), Color(0xFFFFB300)]))),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: alt * 0.98,
            height: 16,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                Text(prox == null ? 'Sem teto!' : 'faltam ${d['falta']} p/ ${prox['nome']}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white, shadows: contornoHud)),
                const Text('  ·  ', style: TextStyle(fontSize: 11.5, color: Colors.white70)),
                Text('${d['premio']} TC', key: const Key('home_premio_temporada'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFFFFD66B), shadows: contornoHud)),
                const Text('  ·  ⏱ ', style: TextStyle(fontSize: 11.5, color: Colors.white70)),
                Text(fimTemporada(), key: const Key('home_fim_temporada'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white, shadows: contornoHud)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  /// Botão quadrado da lateral: moldura neon, ícone e nome embaixo.
  /// Nível da conta (do `/eu`); sem leitura ainda, null (não bloqueia nada enquanto carrega).
  int? get _nivelAtual => ((_eu?['nivel'] as Map?)?['nivel'] as num?)?.toInt();

  void _tocarCla() {
    final n = _nivelAtual;
    if (claLiberado(n)) {
      _abrir(ClaInicio(api: widget.api));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      key: const Key('cla_bloqueado'),
      content: Text('🔒 O Clã abre no nível $nivelCla. Faltam ${nivelCla - (n ?? 0)}: jogue batalhas e faça lições para subir!'),
    ));
  }

  Widget _lateral(String icone, String rotulo, VoidCallback f, {int aviso = 0, IconData? simbolo}) => Pressionavel(
        aoTocar: f,
        brilho: const Color(0xFF8FE3FF),
        child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
          // sem caixa: o próprio desenho com contorno claro, brilho atrás e sombra embaixo (parece em relevo, fora do fundo)
          Column(children: [
            Expanded(
                child: simbolo != null
                    ? FittedBox(child: Icon(simbolo, color: const Color(0xFFFFC93C), shadows: const [Shadow(color: Color(0xAAFFC93C), blurRadius: 10)]))
                    : AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [Color(0xFF2E6FD8), Color(0xFF12306E)]),
                            border: Border.fromBorderSide(BorderSide(color: Color(0xFFE8B84A), width: 2.5)),
                            boxShadow: [BoxShadow(color: Color(0x883FB8FF), blurRadius: 12), BoxShadow(color: Color(0xAA000000), blurRadius: 0, offset: Offset(0, 3))],
                          ),
                          child: icone.startsWith('emoji:') ? FittedBox(child: Text(icone.substring(6), style: const TextStyle(fontSize: 40))) : Image.asset(icone, fit: BoxFit.contain),
                        ),
                      )),
            FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo,
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, shadows: [
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(1.2, 1.2)),
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(-1.2, 1.2)),
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(1.2, -1.2)),
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(-1.2, -1.2)),
                  Shadow(color: Color(0xCC000000), blurRadius: 6, offset: Offset(0, 2)),
                ]))),
          ]),
          if (aviso > 0)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xFFFF3B55), borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 1.5)),
                child: Text('$aviso', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
        ]),
      );

  final _chaveMais = GlobalKey();

  /// Menu "Mais": balão neon logo abaixo do botão, com o fundo desfocado: Minha Mesa, Mensagens e Amigos.
  Future<void> _mais() async {
    final caixa = _chaveMais.currentContext?.findRenderObject() as RenderBox?;
    final alvo = caixa == null ? Rect.zero : caixa.localToGlobal(Offset.zero) & caixa.size;
    final escolha = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0x55020614),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (ctx, a, _, f) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), alignment: Alignment.topRight, child: f),
      ),
      pageBuilder: (ctx, _, __) {
        final larg = math.min(MediaQuery.sizeOf(ctx).width - 24, 300.0);
        final direita = MediaQuery.sizeOf(ctx).width - alvo.right;
        Widget item(String id, IconData ic, Color cor, String t, {int aviso = 0}) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Pressionavel(
                aoTocar: () => Navigator.of(ctx).pop(id),
                brilho: const Color(0xFF8FE3FF),
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: ShapeDecoration(
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF14306E), Color(0xFF0A1A44)]),
                      shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0xFF3FA2FF), width: 1.5)),
                    ),
                    child: Row(children: [
                      Icon(ic, color: cor, size: 32, shadows: [Shadow(color: cor.withValues(alpha: 0.7), blurRadius: 10)]),
                      const SizedBox(width: 12),
                      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)))),
                      const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
                    ]),
                  ),
                  if (aviso > 0)
                    Positioned(
                      right: 8,
                      top: -8,
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFE5192F), border: Border.all(color: Colors.white, width: 1.5)),
                        child: Text('$aviso', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white)),
                      ),
                    ),
                ]),
              ),
            );
        return Stack(children: [
          Positioned.fill(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4), child: GestureDetector(onTap: () => Navigator.of(ctx).pop()))),
          Positioned(
            right: math.max(10, direita - 6),
            top: alvo.center.dy < MediaQuery.sizeOf(ctx).height / 2 ? alvo.bottom + 2 : null,
            bottom: alvo.center.dy < MediaQuery.sizeOf(ctx).height / 2 ? null : MediaQuery.sizeOf(ctx).height - alvo.top + 2,
            width: larg,
            child: Material(
              type: MaterialType.transparency,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                // a pontinha do balão, apontando para o botão Mais
                if (alvo.center.dy < MediaQuery.sizeOf(ctx).height / 2)
                  Padding(
                    padding: EdgeInsets.only(right: alvo.width / 2 - 8),
                    child: CustomPaint(size: const Size(24, 12), painter: _Ponta()),
                  ),
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 3),
                  decoration: ShapeDecoration(
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF5102660), Color(0xF5071436)]),
                    shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF3FA2FF), width: 2.5)),
                    shadows: const [BoxShadow(color: Color(0xAA3FA2FF), blurRadius: 20)],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (_home?['semana'] is Map) item('semana', Icons.calendar_month_rounded, const Color(0xFFFFC83C), 'Resumo da semana'),
                    item('setups', Icons.desktop_windows_rounded, const Color(0xFF3FC8FF), 'Minha Mesa'),
                    item('mensagens', Icons.chat_rounded, const Color(0xFF5CD6FF), 'Mensagens', aviso: _nMensagens),
                    item('amigos', Icons.group_rounded, const Color(0xFFB57BFF), 'Amigos'),
                  ]),
                ),
              ]),
            ),
          ),
        ]);
      },
    );
    if (!mounted || escolha == null) return;
    switch (escolha) {
      case 'semana':
        abrirResumoSemana(context, _home!['semana'] as Map);
      case 'setups':
        abrirAba(5);
      case 'mensagens':
        await abrirMensagens(context, widget.api);
        if (mounted) _carregar();
      case 'amigos':
        await abrirAmigos(context, widget.api);
        if (mounted) _carregar();
    }
  }


  Future<void> _divisoes() async {
    await abrirLiga(context, widget.api, (_eu?['perfil'] as Map?)?['personagem']);
    if (mounted) _carregar(); // prêmios resgatados: a bolinha da faixa e o patrimônio mudam
  }

  Map get _div => ((_home?['competicao'] as Map?)?['divisao'] as Map?) ?? const {};

  /// Quanto falta para a temporada (o mês, no horário de Brasília) acabar, como "27d 12h".
  static String fimTemporada([DateTime? agora]) {
    final brt = (agora ?? DateTime.now()).toUtc().subtract(const Duration(hours: 3));
    final fim = DateTime.utc(brt.year, brt.month + 1, 1);
    final d = fim.difference(DateTime.utc(brt.year, brt.month, brt.day, brt.hour, brt.minute));
    return d.inDays > 0 ? '${d.inDays}d ${d.inHours % 24}h' : '${d.inHours}h ${d.inMinutes % 60}m';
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


/// Pontinha do balão do menu "Mais".
class _Ponta extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..moveTo(0, s.height)
      ..lineTo(s.width / 2, 0)
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(p, Paint()..color = const Color(0xFF3FA2FF));
  }

  @override
  bool shouldRepaint(_Ponta o) => false;
}


/// Ícone "em relevo": sombra escura deslocada embaixo, brilho azul atrás, contorno claro seguindo o desenho e o desenho por cima.
class IconeRelevo extends StatelessWidget {
  const IconeRelevo(this.arte, {super.key});
  final String arte;

  Widget _silhueta(Color cor, {double escala = 1, double blur = 0, Offset desloc = Offset.zero}) {
    Widget w = ColorFiltered(colorFilter: ColorFilter.mode(cor, BlendMode.srcIn), child: Image.asset(arte, fit: BoxFit.contain));
    if (blur > 0) w = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: w);
    return Transform.translate(offset: desloc, child: Transform.scale(scale: escala, child: w));
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        _silhueta(const Color(0x9000AEEF), escala: 1.12, blur: 7),          // brilho
        _silhueta(const Color(0xCC000000), escala: 1.02, blur: 2, desloc: const Offset(0, 4)),   // sombra (relevo)
        _silhueta(const Color(0xFFE8F6FF), escala: 1.07),                    // contorno claro
        Image.asset(arte, fit: BoxFit.contain),
      ]);
}
