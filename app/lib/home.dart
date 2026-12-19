import 'dart:ui' as ui;
import 'escudo.dart' show Escudo;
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
import 'ds.dart';
import 'efeitos_home.dart';
import 'cla/cla_inicio.dart' show ClaInicio;
import 'mensagens.dart';
import 'cabecalho.dart';
import 'navegacao.dart';
import 'perfil.dart';
import 'social.dart';
import 'ponte_trade.dart';
import 'cofres.dart';
import 'portal.dart';
import 'setups.dart';
import 'tour.dart';
import 'procurar.dart';
import 'ranking.dart' show DivisoesTela;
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
    final g = DsHome.de(w, h, topo); // a grade do design system (ds.dart): tudo do mesmo tamanho em qualquer aparelho

    // fileira de baixo (modelo "Mercado em Confronto"): Aprender e Negociar quadrados, BATALHA larga no meio (o maior botão da tela)
    final hb = g.alturaBaixo;
    // como nas artes escolhidas: Aprender e Negociar largos, BATALHA no meio com as espadas ao lado do nome
    final lq = (g.util - 2 * Ds.e8) * 0.28;
    final lb = g.util - 2 * Ds.e8 - 2 * lq;
    final larguras = [lq, lb, lq];
    var x = (w - larguras.reduce((a, b) => a + b) - 2 * Ds.e8) / 2;
    final xs = <double>[];
    for (final l in larguras) {
      xs.add(x);
      x += l + Ds.e8;
    }
    // atalhos laterais: 3 de cada lado, empilhados logo acima dos cofres (o de baixo é o último da lista)
    final at = g.atalho;
    double yLat(int i, int n) => g.topoCofres - Ds.e16 - (n - i) * at - (n - 1 - i) * Ds.e8;
    final esquerda = <Widget>[
      TourAlvo(id: 'home_treino', child: _lateral('assets/home2/treino.webp', 'Treino', () => abrirEscola(context, widget.api))),
      if (_home?['semana'] is Map) _lateral('assets/home2/semana.webp', 'Semana', () => abrirResumoSemana(context, _home!['semana'] as Map)),
      KeyedSubtree(key: const Key('home_conquistas'), child: _lateral('assets/home2/conquistas.webp', 'Conquistas', () => abrirConquistasBatalha(context, widget.api))),
      KeyedSubtree(key: const Key('home_deck'), child: _lateral('assets/home2/deck.webp', 'Deck', () => abrirAba(5))),
    ];
    final direita = <Widget>[
      KeyedSubtree(key: _chaveMais, child: _lateral('assets/home2/mais_novo.webp', 'Mais', _mais, aviso: _nMensagens)),
      KeyedSubtree(key: const Key('home_cla'), child: _lateral('assets/home2/cla.webp', claLiberado(_nivelAtual) ? 'Clã' : 'Clã 🔒', _tocarCla)),
      KeyedSubtree(key: const Key('home_liga_atalho'), child: _lateral('assets/home2/liga.webp', 'Liga', _divisoes)),
    ];
    final ga = g.util;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        width: w,
        height: hTotal,
        child: Stack(children: [
          // fundo: o touro e o urso frente a frente no palco, com o gráfico atrás; o palco fica logo acima dos cofres
          const Positioned.fill(child: ColoredBox(color: Color(0xFF0A1430))),
          Positioned.fromRect(
            rect: Arena.fundo(w, h, topo),
            child: IgnorePointer(child: Image.asset('assets/home2/fundo_touro_urso.webp', fit: BoxFit.fill)),
          ),
          // véu escuro embaixo: os cofres e os botões ficam legíveis sobre o palco
          Positioned(
            left: 0,
            right: 0,
            top: g.topoCofres - Ds.e16,
            bottom: 0,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000A1430), Color(0xCC0A1430), Color(0xEE0A1430)], stops: [0, 0.3, 1]),
                ),
              ),
            ),
          ),
          for (var i = 0; i < esquerda.length; i++)
            Positioned(left: Ds.margem / 2, top: yLat(i, esquerda.length), width: at, height: at, child: esquerda[i]),
          for (var i = 0; i < direita.length; i++)
            Positioned(right: Ds.margem / 2, top: yLat(i, direita.length), width: at, height: at, child: direita[i]),
          // liga (emblema da liga + barra de troféus) e, ao lado, o Ticker Pass, na mesma linha logo abaixo do topo
          Positioned(left: Ds.margem, right: Ds.margem, top: topo + Ds.e8 + Ds.alturaRecurso + Ds.e16, child: Center(child: _linhaLigaPasse(w - 2 * Ds.margem))),
          // os cofres (o "baú" do jogo), logo acima dos botões
          Positioned(left: (w - ga) / 2, width: ga, top: g.topoCofres, height: g.alturaCofres, child: FilaCofres(api: widget.api, altura: g.alturaCofres)),
          Positioned(left: xs[0], top: g.topoBaixo, width: larguras[0], height: hb, child: TourAlvo(id: 'nav_2', child: Reflexo(raio: 24, intervalo: const Duration(milliseconds: 5000), child: _grande('assets/home2/livro.webp', 'Aprender', const [Color(0xFF1E57C8), Color(0xFF0C2B7A)], const Color(0xFF3D8BFF), () => abrirAba(2))))),
          Positioned(left: xs[1], top: g.topoBaixo - hb * 0.08, width: larguras[1], height: hb * 1.08, child: TourAlvo(id: 'home_trade', child: TourAlvo(id: 'home_rank', child: BrilhoPulsante(t: _pulso, cor: const Color(0xFFFFC93C), child: _grande('assets/home2/espadas.webp', 'BATALHA', const [Color(0xFFFFC233), Color(0xFFE08A0C)], const Color(0xFFFFE680), () => procurarAdversario(context, widget.api), escuro: true, largo: true))))),
          Positioned(left: xs[2], top: g.topoBaixo, width: larguras[2], height: hb, child: TourAlvo(id: 'home_mercado', child: Faiscas(t: _pulso, child: _grande('assets/home2/negociar.webp', 'Mercado', const [Color(0xFF13804A), Color(0xFF0A4A2C)], const Color(0xFF2BD26E), () => abrirMercado(1))))),
          // topo: XP e moedas; embaixo, o cartão do jogador e os três botões
          Positioned(left: Ds.margem, right: Ds.margem, top: topo + Ds.e8, child: _topo(g)),
        ]),
      ),
    );
  }

  Widget _topo(DsHome g) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // tocar no avatar abre o perfil (o cartão de liga saiu da tela; a liga fica no perfil)
      TourAlvo(
        id: 'home_liga',
        child: HudRecursos(nivel: _eu?['nivel'] as Map?, patrimonio: _cart['patrimonio'] ?? patrimonioConhecido, moedas: _eu?['moedas'], personagem: (_eu?['perfil'] as Map?)?['personagem'], aoCarteira: () => _abrir(CarteiraTela(api: widget.api)), aoNivel: _perfil),
      ),
    ]);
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
                    : icone.startsWith('emoji:') ? FittedBox(child: Text(icone.substring(6), style: const TextStyle(fontSize: 40))) : IconeRelevo(icone)),
            Text(rotulo,
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, shadows: [
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(1.2, 1.2)),
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(-1.2, 1.2)),
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(1.2, -1.2)),
                  Shadow(color: Color(0xFF06122E), blurRadius: 0, offset: Offset(-1.2, -1.2)),
                  Shadow(color: Color(0xCC000000), blurRadius: 6, offset: Offset(0, 2)),
                ])),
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

  /// Botão grande da fileira de baixo (Aprender, Batalha, Carteira).
  Widget _grande(String icone, String rotulo, List<Color> cores, Color borda, VoidCallback f, {bool escuro = false, bool largo = false}) => Pressionavel(
        aoTocar: f,
        brilho: borda,
        child: Container(
          width: double.infinity,                    // o botão ocupa o espaço reservado (mesmo tamanho para todos), o ícone se ajusta dentro
          height: double.infinity,
          decoration: ShapeDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: borda, width: 3)),
            shadows: [BoxShadow(color: borda.withValues(alpha: 0.55), blurRadius: 18)],
          ),
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
          child: largo
              // BATALHA: as espadas à esquerda e o nome grande ao lado
              ? Row(children: [
                  Expanded(flex: 3, child: Image.asset(icone, fit: BoxFit.contain)),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 7,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(rotulo, style: TextStyle(fontFamily: 'Baloo2', fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: escuro ? const Color(0xFF7A4300) : Colors.black54, blurRadius: 4, offset: const Offset(0, 2))])),
                    ),
                  ),
                ])
              : Column(children: [
                  Expanded(flex: 6, child: Image.asset(icone, fit: BoxFit.contain)),
                  const SizedBox(height: 4),
                  Expanded(
                    flex: 4,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(rotulo, style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white, shadows: [Shadow(color: escuro ? const Color(0xFF7A4300) : Colors.black54, blurRadius: 4, offset: const Offset(0, 1.5))])),
                    ),
                  ),
                ]),
        ),
      );

  final _chaveMais = GlobalKey();

  /// Menu "Mais": balão neon logo abaixo do botão, com o fundo desfocado: Editar Setups, Trazer da Carteira, Mensagens e Amigos.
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
                    item('passe', Icons.workspace_premium_rounded, const Color(0xFFFFC83C), 'Ticker Pass'),
                    item('setups', Icons.settings_rounded, const Color(0xFF3FC8FF), 'Editar Setups'),
                    if (_home?['saldo_trade'] is num) item('ponte', Icons.account_balance_wallet_rounded, const Color(0xFF2BD26E), 'Trazer da Carteira'),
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
      case 'passe':
        await _abrir(PasseTela(api: widget.api));
      case 'setups':
        await escolherSetups(context, widget.api);   // o mesmo pop-up de cartas do "Adicionar setups"
      case 'ponte':
        if (await abrirPonteTrade(context, widget.api) && mounted) _carregar();
      case 'mensagens':
        await _abrir(MensagensTela(api: widget.api), janela: true);
      case 'amigos':
        await _abrir(SocialTela(api: widget.api));
    }
  }


  Future<void> _divisoes() async {
    try {
      final t = await widget.api.get('/trofeus');
      if (!mounted) return;
      await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (ctx) => DivisoesTela(t: t, jogo: 'trade', aoJogar: () {
        Navigator.of(ctx).pop();
        procurarAdversario(context, widget.api);
      })));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível abrir as divisões. Tente de novo.')));
    }
  }

  Map get _div => ((_home?['competicao'] as Map?)?['divisao'] as Map?) ?? const {};

  /// Quanto falta para a temporada (o mês, no horário de Brasília) acabar, como "27d 12h".
  static String fimTemporada([DateTime? agora]) {
    final brt = (agora ?? DateTime.now()).toUtc().subtract(const Duration(hours: 3));
    final fim = DateTime.utc(brt.year, brt.month + 1, 1);
    final d = fim.difference(DateTime.utc(brt.year, brt.month, brt.day, brt.hour, brt.minute));
    return d.inDays > 0 ? '${d.inDays}d ${d.inHours % 24}h' : '${d.inHours}h ${d.inMinutes % 60}m';
  }

  /// Linha do topo: a liga (arte com o emblema da liga do jogador e a barra) e o Ticker Pass ao lado, da mesma altura.
  Widget _linhaLigaPasse(double largura) {
    final total = largura.clamp(0.0, 560.0);
    const gap = 6.0;
    final wBarra = (total - gap) / 2.08;
    final h = wBarra / (1337 / 678);
    return SizedBox(
      width: total,
      height: h,
      child: Row(children: [
        Expanded(child: _div['nome'] != null ? _proximoPremio(wBarra, h) : const SizedBox()),
        const SizedBox(width: gap),
        SizedBox(
          width: h * 720 / 472,
          height: h,
          child: Pressionavel(
            key: const Key('home_ticker_pass'),
            aoTocar: () => _abrir(PasseTela(api: widget.api)),
            brilho: const Color(0xFFFFC83C),
            child: Image.asset('assets/home2/ticker_pass.webp', fit: BoxFit.contain),
          ),
        ),
      ]),
    );
  }

  /// Cartão da liga (arte): o emblema da liga do jogador à esquerda e, na barra, troféus, quanto falta para a próxima liga,
  /// a barra de progresso, o prêmio da temporada e o tempo até ela acabar. Toque abre a liga.
  Widget _proximoPremio(double wBarra, double h) {
    final d = _div;
    final prox = d['prox'] as Map?;
    final tro = ((_home?['competicao'] as Map?)?['t'] as num?)?.toInt() ?? ((d['trofeus'] as num?)?.toInt() ?? 0);
    final pct = ((d['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final esc = h * 1.1;
    return Pressionavel(
      aoTocar: _divisoes,
      brilho: const Color(0xFFFFC93C),
      child: LayoutBuilder(builder: (ctx, c) {
        final wb = c.maxWidth - esc * 0.55;   // a barra encolhe se a linha ficar apertada
        return Stack(key: const Key('home_proximo_premio'), clipBehavior: Clip.none, children: [
          Positioned(
            left: esc * 0.55,
            top: 0,
            width: wb,
            height: h,
            child: Stack(children: [
              Positioned.fill(child: Image.asset('assets/home2/liga_barra.webp', fit: BoxFit.fill)),
              // textos na área escura de cima
              Positioned(
                left: esc * 0.5,
                right: wb * 0.09,
                top: h * 0.27,
                height: h * 0.34,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(prox == null ? '🏆 $tro · ${d['nome']}: sem teto!' : '🏆 $tro · faltam ${d['falta']} p/ ${prox['nome']}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
                    ),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(children: [
                        Text('${d['premio']} TC', key: const Key('home_premio_temporada'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFFFD66B))),
                        const Text('  ·  ⏱ ', style: TextStyle(fontSize: 12, color: Colors.white70)),
                        Text(fimTemporada(), key: const Key('home_fim_temporada'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                      ]),
                    ),
                  ),
                ]),
              ),
              // a barra de verdade por cima da barra desenhada na arte
              Positioned(
                left: wb * 0.086,
                width: wb * (0.902 - 0.086),
                top: h * 0.667,
                height: h * (0.779 - 0.667),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(h),
                  child: ColoredBox(
                    color: const Color(0xFF0A1F5A),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: pct),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOut,
                      builder: (_, v, __) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: v,
                          heightFactor: 1,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE066), Color(0xFFFFB300)])),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          // o emblema da liga do jogador, por cima da ponta da barra
          Positioned(left: 0, top: (h - esc) / 2, width: esc, height: esc, child: Escudo.de(d, tamanho: esc)),
        ]);
      }),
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
