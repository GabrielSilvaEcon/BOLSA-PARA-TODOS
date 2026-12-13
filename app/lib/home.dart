import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'ds.dart';
import 'efeitos_home.dart';
import 'cenario.dart';
import 'cla/cla_inicio.dart' show ClaInicio;
import 'mensagens.dart';
import 'cabecalho.dart';
import 'navegacao.dart';
import 'noticias.dart';
import 'planos.dart';
import 'perfil.dart';
import 'social.dart';
import 'portal.dart';
import 'setups.dart';
import 'tour.dart';
import 'procurar.dart';
import 'ranking.dart' show DivisoesTela;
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

class _HomeTelaState extends State<HomeTela> with TickerProviderStateMixin {
  late final AnimationController _toque = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
    Efeitos.reduzidos.removeListener(_efeitosMudaram);
    _pulso.dispose();
    _toque.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _eu, _home;
  int _nMensagens = 0;
  Map _cart = const {}; // /carteira: patrimônio em T\$
  String? _erro;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
    Efeitos.reduzidos.addListener(_efeitosMudaram);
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
      widget.api.get('/carteira').then((r) {
        if (mounted) setState(() => _cart = r);
      }).catchError((_) {});
      widget.api.get('/home').then((r) {
        if (mounted) setState(() => _home = r);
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
  /// [janela]: abre por cima da Home (a Home continua ao fundo, escurecida), como nos jogos mobile.
  Future<void> _abrir(Widget t, {bool janela = false}) async {
    if (janela) {
      await abrirJanela<void>(context, t, telaInteira: true);
    } else {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    }
    if (mounted) _carregar();
  }

  /// Abre o Meu Perfil (o cartão com nome e liga).
  Future<void> _perfil() => _abrir(PerfilTela(
      api: widget.api,
      aoSair: () async {
        try {
          await Supabase.instance.client.auth.signOut();
        } catch (_) {}
      }));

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
  // embaixo Editar Setups, Procurar Adversário e Torneio. Medidas em pixels da arte (841 x 1170).

  Widget _cena(double w, double hTotal) {
    final topo = MediaQuery.paddingOf(context).top;
    // o céu vai até a borda de baixo (passa por trás do menu); os botões e a arena ficam acima do menu
    final h = hTotal - dsAlturaMenu(context, w);
    final liga = '${_div['id'] ?? 'bronze'}';
    ligaArena.value = liga; // o portal da batalha usa a mesma arena
    final p = Arena.posicao(liga, w, h, topo); // a mesma posição da tela do portal: a arena não pula ao tocar em BATALHAR
    final g = DsHome.de(w, h, topo); // a grade do design system (ds.dart): tudo do mesmo tamanho em qualquer aparelho

    // fileira de baixo: Aprender, Batalha (maior, no meio) e Carteira, 16 acima do menu fixo
    final hb = g.alturaBaixo;
    final larguras = [hb * 1.5, hb * 1.75, hb * 1.5];
    var x = (w - larguras.reduce((a, b) => a + b) - 2 * Ds.e8) / 2;
    final xs = <double>[];
    for (final l in larguras) {
      xs.add(x);
      x += l + Ds.e8;
    }
    // atalhos laterais: coluna à direita, centrada na porta da arena
    // atalhos laterais nos pontos combinados: Cenário e Carteira à esquerda, Clã à direita (fração da área entre o topo e os botões)
    final at = g.atalho;
    double yAt(double f) => topo + f * (g.topoBaixo - topo) - at / 2;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        width: w,
        height: hTotal,
        child: Stack(children: [
          // a arena da liga do jogador, com a porta fechada e a luz discreta de quem está do outro lado
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(animation: Listenable.merge([_pulso, _toque]), builder: (_, __) => ArenaCena(liga: liga, energia: 0.22, tempo: _pulso.value * 10, toque: _toque.value,
                  // brilho dourado suave pulsando (a cada ~3 s) e forte no toque
                  dourado: math.max(0.28 * math.pow(math.sin(_pulso.value * math.pi * 3.3), 8).toDouble(), math.sin(_toque.value * math.pi)))),
            ),
          ),
          // partículas, luz ambiente e reflexos (somem no modo de efeitos reduzidos)
          if (Efeitos.ligados(context))
            Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: ParticulasHome(t: _pulso, arena: Rect.fromLTWH(p.x, p.y, p.larg, p.alt), repaint: _pulso))))),
          // tocar na arena abre a torre de degraus da liga (Divisões)
          Positioned(left: p.x, top: p.y, width: p.larg, height: p.alt, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tocarArena)),
          // lateral esquerda: Notícias; direita: Mais (Setups, Cenário, Mensagens, Amigos, Torneio) e Perfil
          Positioned(left: Ds.margem / 2, top: yAt(0.50), width: at, height: at, child: _lateral('assets/home2/noticias.webp', 'Notícias', () => _abrir(NoticiasTela(api: widget.api)))),
          Positioned(right: Ds.margem / 2, top: yAt(0.43), width: at, height: at, child: KeyedSubtree(key: _chaveMais, child: _lateral('assets/home2/mais.webp', 'Mais', _mais, aviso: _nMensagens))),
          Positioned(right: Ds.margem / 2, top: yAt(0.60), width: at, height: at, child: _lateral('assets/cla/kit_icone_escudo.webp', 'Clã', () => _abrir(ClaInicio(api: widget.api)))),
          Positioned(left: xs[0], top: g.topoBaixo, width: larguras[0], height: hb, child: TourAlvo(id: 'nav_2', child: Reflexo(raio: 16, intervalo: const Duration(milliseconds: 5000), child: _grande('assets/home2/livro.webp', 'Aprender', const [Color(0xFF1F5FD6), Color(0xFF0B2A78)], const Color(0xFF5CB6FF), () => abrirAba(2))))),
          Positioned(left: xs[1], top: g.topoBaixo - hb * 0.08, width: larguras[1], height: hb * 1.08, child: TourAlvo(id: 'home_trade', child: TourAlvo(id: 'home_rank', child: BrilhoPulsante(t: _pulso, cor: const Color(0xFFFFC93C), child: _grande('assets/home2/espadas.webp', 'Batalha', const [Color(0xFFFFD34D), Color(0xFFF29A12)], const Color(0xFFFFF1A8), () => procurarAdversario(context, widget.api), escuro: true))))),
          Positioned(left: xs[2], top: g.topoBaixo, width: larguras[2], height: hb, child: TourAlvo(id: 'home_mercado', child: Faiscas(t: _pulso, child: _grande('assets/home2/negociar.webp', 'Negociar', const [Color(0xFF1FA84A), Color(0xFF0B5A26)], const Color(0xFF8CFFB0), () => abrirAba(1))))),
          // topo: XP e moedas; embaixo, o cartão do jogador e os três botões
          Positioned(left: Ds.margem, right: Ds.margem, top: topo + Ds.e8, child: _topo(g)),
        ]),
      ),
    );
  }

  Widget _topo(DsHome g) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HudRecursos(nivel: _eu?['nivel'] as Map?, patrimonio: _cart['patrimonio'], moedas: _eu?['moedas'], aoCarteira: () => _abrir(CarteiraTela(api: widget.api))),
      const SizedBox(height: Ds.e8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // cartão do jogador, encostado no canto esquerdo da tela (passa por cima da margem)
        Transform.translate(offset: const Offset(-Ds.margem, 0), child: SizedBox(width: g.larguraCartao, child: _cartaoJogador())),
      ]),
    ]);
  }

  /// Botão quadrado da lateral: moldura neon, ícone e nome embaixo.
  Widget _lateral(String icone, String rotulo, VoidCallback f, {int aviso = 0}) => Pressionavel(
        aoTocar: f,
        brilho: const Color(0xFF8FE3FF),
        child: Stack(clipBehavior: Clip.none, children: [
          Reflexo(raio: 12, intervalo: const Duration(milliseconds: 6500), atraso: Duration(milliseconds: rotulo.length * 300), child: Container(
            decoration: ShapeDecoration(
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0153A8A), Color(0xF00A1C4A)]),
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFF3FA2FF), width: 2)),
              shadows: const [BoxShadow(color: Color(0x883FA2FF), blurRadius: 12)],
            ),
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
            child: Column(children: [
              Expanded(child: Image.asset(icone, fit: BoxFit.contain)),
              FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud))),
            ]),
          )),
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

  /// Botão grande da fileira de baixo (Aprender, Batalha, Carteira).
  Widget _grande(String icone, String rotulo, List<Color> cores, Color borda, VoidCallback f, {bool escuro = false}) => Pressionavel(
        aoTocar: f,
        brilho: borda,
        child: Container(
          decoration: ShapeDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores),
            shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: borda, width: 2.5)),
            shadows: [BoxShadow(color: cores.first.withValues(alpha: 0.7), blurRadius: 16)],
          ),
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 5),
          child: Column(children: [
            Expanded(child: Image.asset(icone, fit: BoxFit.contain)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(rotulo, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white, shadows: escuro ? const [Shadow(color: Color(0xFF5A3200), blurRadius: 4, offset: Offset(0, 1.5))] : contornoHud)),
            ),
          ]),
        ),
      );

  final _chaveMais = GlobalKey();

  /// Menu "Mais": balão neon logo abaixo do botão, com o fundo desfocado: Editar Setups, Cenário Econômico, Mensagens, Amigos e Torneio.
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
            top: alvo.bottom + 2,
            width: larg,
            child: Material(
              type: MaterialType.transparency,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                // a pontinha do balão, apontando para o botão Mais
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
                    item('setups', Icons.settings_rounded, const Color(0xFF3FC8FF), 'Editar Setups'),
                    item('cenario', Icons.insights_rounded, const Color(0xFF3DDC5A), 'Cenário Econômico'),
                    item('mensagens', Icons.chat_rounded, const Color(0xFF5CD6FF), 'Mensagens', aviso: _nMensagens),
                    item('amigos', Icons.group_rounded, const Color(0xFFB57BFF), 'Amigos'),
                    item('torneio', Icons.emoji_events_rounded, const Color(0xFFFFC93C), 'Torneio'),
                    item('planos', Icons.workspace_premium_rounded, const Color(0xFFF2B84B), 'Planos'),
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
      case 'setups':
        await _abrir(SetupsTela(api: widget.api), janela: true);
      case 'cenario':
        await _abrir(CenarioTela(api: widget.api), janela: true);
      case 'mensagens':
        await _abrir(MensagensTela(api: widget.api), janela: true);
      case 'amigos':
        await _abrir(SocialTela(api: widget.api));
      case 'torneio':
        await _abrir(TorneioHoraTela(api: widget.api), janela: true);
      case 'planos':
        await _abrir(PlanosTela(api: widget.api), janela: true);
    }
  }


  /// Cartão do jogador: a faixa da liga com o nome e a liga (toque abre o perfil).
  Widget _cartaoJogador() {
    final dv = _div;
    final id = '${dv['id'] ?? 'bronze'}';
    final lado = _ligas[id] ?? _ligas['bronze']!;
    final deg = (dv['degrau'] as num?)?.toInt() ?? 1;
    final nomeLiga = '${dv['nome'] ?? 'Bronze'}'.toUpperCase();
    final rotuloLiga = id == 'lenda' ? nomeLiga : '$nomeLiga ${_romano(deg)}';
    return GestureDetector(
      onTap: _perfil,
      child: TourAlvo(
        id: 'home_liga',
        child: LayoutBuilder(builder: (ctx, c) {
          final cw = c.maxWidth;
          final barraH = cw / lado.$1;
          return SizedBox(
            height: barraH,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, bottom: 0, height: barraH, child: Image.asset('assets/home/liga_$id.webp', fit: BoxFit.fill)),
              // nome
              Positioned(
                left: cw * lado.$2,
                width: cw * 0.33,
                bottom: barraH * 0.42,
                height: barraH * 0.36,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(_nome, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud)),
                ),
              ),
              // liga
              Positioned(
                left: cw * lado.$3,
                right: cw * 0.06,
                bottom: barraH * 0.2,
                height: barraH * 0.6,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('LIGA', style: TextStyle(fontSize: 11, height: 1, fontWeight: FontWeight.w900, color: lado.$4, shadows: contornoHud)),
                    Text(rotuloLiga, style: TextStyle(fontSize: 20, height: 1.05, fontWeight: FontWeight.w900, color: lado.$4, shadows: contornoHud)),
                  ]),
                ),
              ),
            ]),
          );
        }),
      ),
    );
  }

  /// Por liga: (largura/altura da faixa, onde começa o nome, onde começa o texto da liga, cor do texto).
  static const _ligas = <String, (double, double, double, Color)>{
    'bronze': (771 / 140, 0.08, 0.675, Color(0xFFFFA65C)),
    'prata': (807 / 133, 0.071, 0.61, Color(0xFFE3E8F2)),
    'ouro': (807 / 123, 0.071, 0.61, Color(0xFFFFC93C)),
    'platina': (807 / 125, 0.071, 0.61, Color(0xFF9FF0F0)),
    'diamante': (807 / 121, 0.071, 0.61, Color(0xFF8FC8FF)),
    'lenda': (816 / 134, 0.071, 0.63, Color(0xFFFFC93C)),
  };

  static String _romano(int n) => const ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'][(n.clamp(1, 10)) - 1];

  String get _nome {
    final perfil = (_eu?['perfil'] as Map?) ?? {};
    final conta = (_eu?['conta'] as Map?) ?? {};
    for (final n in [perfil['usuario'], perfil['nome'], conta['nome']]) {
      if (n is String && n.trim().isNotEmpty) return n.contains('@') ? n.split('@').first : n.trim();
    }
    final e = '${conta['email'] ?? ''}';
    return e.contains('@') ? e.split('@').first : 'Jogador';
  }

  /// Toque na arena: brilho dourado + aperto, e abre as ligas.
  Future<void> _tocarArena() async {
    if (_toque.isAnimating) return;
    await _toque.forward(from: 0);
    _toque.value = 0;
    await _divisoes();
  }

  Future<void> _divisoes() async {
    try {
      final t = await widget.api.get('/trofeus');
      if (!mounted) return;
      await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => DivisoesTela(t: t, jogo: 'trade')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível abrir as divisões. Tente de novo.')));
    }
  }

  Map get _div => ((_home?['competicao'] as Map?)?['divisao'] as Map?) ?? const {};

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
