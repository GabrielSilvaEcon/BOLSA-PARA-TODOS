import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'ds.dart';
import 'cenario.dart';
import 'mensagens.dart';
import 'cabecalho.dart';
import 'navegacao.dart';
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
      backgroundColor: const Color(0xFF000B70),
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
    Widget botao(String arte, VoidCallback f, {String? tour}) {
      Widget img = Image.asset(arte, fit: BoxFit.contain);
      if (tour != null) img = TourAlvo(id: tour, child: img);
      return Pressionavel(aoTocar: f, child: img);
    }

    // fileira de baixo: mesma altura, larguras pela proporção de cada arte, centralizada com 8 entre eles
    final hb = g.alturaBaixo;
    final larguras = [hb * 1.26, hb * 1.96, hb * 1.08];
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
          // tocar na arena abre a torre de degraus da liga (Divisões)
          Positioned(left: p.x, top: p.y, width: p.larg, height: p.alt, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tocarArena)),
          // Cenário e Carteira na lateral esquerda; Aprender na direita
          Positioned(left: Ds.margem / 2, top: yAt(0.41), width: at, height: at, child: botao('assets/home/n_btn_cenario.webp', () => _abrir(CenarioTela(api: widget.api), janela: true))),
          Positioned(left: Ds.margem / 2, top: yAt(0.58), width: at, height: at, child: botao('assets/home/n_btn_carteira.webp', () => _abrir(CarteiraTela(api: widget.api), janela: true))),
          Positioned(left: Ds.margem / 2, top: yAt(0.75), width: at, height: at, child: _botaoArte('assets/home/n_btn_noticias.webp', 'Notícias', () => _abrir(const EmBreveTela(titulo: 'Notícias', icone: Icons.newspaper_rounded), janela: true), tam: at)),
          // lateral direita: Mensagens em cima, Amigos embaixo
          Positioned(right: Ds.margem / 2, top: yAt(0.43), width: at, height: at, child: _botaoArte('assets/home/n_btn_mais.webp', 'Mensagens', () => _abrir(MensagensTela(api: widget.api), janela: true), aviso: _nMensagens, tam: at)),
          Positioned(right: Ds.margem / 2, top: yAt(0.60), width: at, height: at, child: _botaoArte('assets/home/n_btn_perfil.webp', 'Amigos', () => _abrir(SocialTela(api: widget.api)), tam: at)),
          // os três botões de baixo (16 acima do menu fixo)
          Positioned(left: xs[0], top: g.topoBaixo, width: larguras[0], height: hb, child: botao('assets/home/n_btn_setups.webp', () => _abrir(SetupsTela(api: widget.api), janela: true))),
          Positioned(left: xs[1], top: g.topoBaixo, width: larguras[1], height: hb, child: botao('assets/home/n_btn_procurar.webp', () => procurarAdversario(context, widget.api), tour: 'home_rank')),
          Positioned(left: xs[2], top: g.topoBaixo, width: larguras[2], height: hb, child: botao('assets/home/n_btn_torneio.webp', () => _abrir(TorneioHoraTela(api: widget.api), janela: true), tour: 'home_trade')),
          // topo: XP e moedas; embaixo, o cartão do jogador e os três botões
          Positioned(left: Ds.margem, right: Ds.margem, top: topo + Ds.e8, child: _topo(g)),
        ]),
      ),
    );
  }

  Widget _topo(DsHome g) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HudRecursos(nivel: _eu?['nivel'] as Map?, patrimonio: _cart['patrimonio'], moedas: _eu?['moedas'], aoCarteira: () => _abrir(CarteiraTela(api: widget.api), janela: true)),
      const SizedBox(height: Ds.e8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // cartão do jogador, encostado no canto esquerdo da tela (passa por cima da margem)
        Transform.translate(offset: const Offset(-Ds.margem, 0), child: SizedBox(width: g.larguraCartao, child: _cartaoJogador())),
      ]),
    ]);
  }

  /// Botão pequeno com arte (Perfil, Notícias, "Mais"), com o número de mensagens não lidas no "Mais".
  Widget _botaoArte(String arte, String rotulo, VoidCallback f, {int aviso = 0, double tam = Ds.botaoIcone}) =>
      DsBotaoArte(arte: arte, rotulo: rotulo, aoTocar: f, tamanho: tam, aviso: aviso);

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

