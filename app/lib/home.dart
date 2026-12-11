import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'cla/cla_inicio.dart' show ClaInicio;
import 'ds.dart';
import 'cenario.dart';
import 'mensagens.dart';
import 'navegacao.dart';
import 'perfil.dart';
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

class _HomeTelaState extends State<HomeTela> with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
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

  Widget _cena(double w, double h) {
    final topo = MediaQuery.paddingOf(context).top;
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
        height: h,
        child: Stack(children: [
          // a arena da liga do jogador, com a porta fechada e a luz discreta de quem está do outro lado
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(animation: _pulso, builder: (_, __) => ArenaCena(liga: liga, energia: 0.22, tempo: _pulso.value * 10)),
            ),
          ),
          // tocar na arena abre a torre de degraus da liga (Divisões)
          Positioned(left: p.x, top: p.y, width: p.larg, height: p.alt, child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: _divisoes)),
          // etiqueta pulsando sobre a arena, para mostrar que ela é tocável
          Positioned(
            left: 0,
            right: 0,
            top: p.y + p.alt * 0.9 - 40,
            child: Center(
              child: Pressionavel(
                aoTocar: _divisoes,
                child: AnimatedBuilder(
                  animation: _pulso,
                  builder: (_, c) => Transform.scale(scale: 1 + 0.06 * math.sin(_pulso.value * 2 * math.pi * 10).abs(), child: c),
                  child: Container(
                    height: Ds.alturaRecurso,
                    padding: const EdgeInsets.symmetric(horizontal: Ds.e12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Ds.raioPilula),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFFFB627)]),
                      border: Border.all(color: const Color(0xFF7A4300), width: Ds.contorno),
                      boxShadow: const [BoxShadow(color: Color(0x99FFC93C), blurRadius: 12), BoxShadow(color: Color(0x88000000), blurRadius: 4, offset: Offset(0, 2))],
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: Ds.e4),
                      Text('Ver liga ${_div['nome'] ?? 'Bronze'}', style: Ds.corpoForte.copyWith(fontSize: 14, shadows: Ds.sombraTexto)),
                      const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 20),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          // Cenário e Carteira na lateral esquerda; Clã na direita
          Positioned(left: Ds.margem / 2, top: yAt(0.41), width: at, height: at, child: botao('assets/home/n_btn_cenario.webp', () => _abrir(CenarioTela(api: widget.api), janela: true))),
          Positioned(left: Ds.margem / 2, top: yAt(0.58), width: at, height: at, child: botao('assets/home/n_btn_carteira.webp', () => _abrir(CarteiraTela(api: widget.api), janela: true))),
          Positioned(right: Ds.margem / 2, top: yAt(0.60), width: at, height: at, child: botao('assets/home/n_btn_cla.webp', () => _abrir(ClaInicio(api: widget.api)))),
          // os três botões de baixo (16 acima do menu fixo)
          Positioned(left: xs[0], top: g.topoBaixo, width: larguras[0], height: hb, child: botao('assets/home/n_btn_setups.webp', () => _abrir(SetupsTela(api: widget.api)))),
          Positioned(left: xs[1], top: g.topoBaixo, width: larguras[1], height: hb, child: botao('assets/home/n_btn_procurar.webp', () => procurarAdversario(context, widget.api), tour: 'home_rank')),
          Positioned(left: xs[2], top: g.topoBaixo, width: larguras[2], height: hb, child: botao('assets/home/n_btn_torneio.webp', () => _abrir(TorneioHoraTela(api: widget.api), janela: true), tour: 'home_trade')),
          // topo: XP e moedas; embaixo, o cartão do jogador e os três botões
          Positioned(left: Ds.margem, right: Ds.margem, top: topo + Ds.e8, child: _topo(g)),
        ]),
      ),
    );
  }

  static const _contorno = [
    Shadow(color: Color(0xFF07112E), offset: Offset(1.2, 1.2)),
    Shadow(color: Color(0xFF07112E), offset: Offset(-1.2, 1.2)),
    Shadow(color: Color(0xFF07112E), offset: Offset(1.2, -1.2)),
    Shadow(color: Color(0xFF07112E), offset: Offset(-1.2, -1.2)),
    Shadow(color: Color(0x99000000), offset: Offset(0, 2.5), blurRadius: 2),
  ];

  Widget _topo(DsHome g) {
    final bt = g.botaoCanto; // os três botões do canto (Perfil, Notícias, Mais): mesmo tamanho, o maior que cabe ao lado do cartão
    final nivel = _eu?['nivel'] as Map?;
    final pct = ((nivel?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final noNivel = nivel?['xp_no_nivel'], faixa = nivel?['xp_faixa'];
    final moedas = _eu?['moedas'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: Ds.alturaRecurso,
        child: Row(children: [
          // nível + XP (sem foto)
          Expanded(
            flex: 10,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
              Padding(
                padding: const EdgeInsets.only(left: 18),
                child: DsBarra(
                  valor: pct,
                  child: Padding(
                      padding: const EdgeInsets.only(left: 24, right: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          child: Text(noNivel is num && faixa is num ? '${_inteiro(noNivel)}/${_inteiro(faixa)}' : '',
                            style: Ds.numero.copyWith(fontSize: 14)),
                      ),
                    ),
                  ),
                ),
              ),
              _selo('${nivel?['nivel'] ?? '—'}'),
            ]),
          ),
          const SizedBox(width: Ds.e8),
          // saldo total da Carteira (T\$)
          Expanded(
            flex: 8,
            child: DsPilula(
                aoTocar: () => _abrir(CarteiraTela(api: widget.api), janela: true),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'T\$ ', style: TextStyle(fontSize: 13, color: Color(0xFF7CFFB0))),
                      TextSpan(text: _cart['patrimonio'] is num ? _inteiro(_cart['patrimonio'] as num) : '—', style: const TextStyle(fontSize: 17, color: Colors.white)),
                    ]),
                    style: const TextStyle(fontWeight: FontWeight.w900, shadows: _contorno),
                  ),
                ),
            ),
          ),
          const SizedBox(width: Ds.e8),
          // moedas: valor, moeda e "+"
          Expanded(
            flex: 7,
            child: TourAlvo(
              id: 'cab_moedas',
              child: DsPilula(
                  aoTocar: () => abrirAba(4),
                  padding: const EdgeInsets.only(left: Ds.e4, right: Ds.e4),
                  child: Row(children: [
                    Image.asset('assets/cabecalho/mais.webp', width: 26, height: 26),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(moedas is num ? _inteiro(moedas) : '—', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white, shadows: _contorno)),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Image.asset('assets/home/ic_moeda.webp', width: 28, height: 28),
                  ]),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: Ds.e8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // cartão do jogador, encostado no canto esquerdo da tela (passa por cima da margem)
        Transform.translate(offset: const Offset(-Ds.margem, 0), child: SizedBox(width: g.larguraCartao, child: _cartaoJogador())),
        const Spacer(),
        Padding(padding: const EdgeInsets.only(top: Ds.e8), child: Row(children: [
          _botaoArte('assets/home/n_btn_perfil.webp', 'Perfil', _perfil, tam: bt),
          const SizedBox(width: Ds.e4),
          _botaoArte('assets/home/n_btn_noticias.webp', 'Notícias', () => _abrir(const EmBreveTela(titulo: 'Notícias', icone: Icons.newspaper_rounded), janela: true), tam: bt),
          const SizedBox(width: Ds.e4),
          Builder(builder: (bc) => _botaoArte('assets/home/n_btn_mais.webp', 'Mais', () => _mais(bc), aviso: _nMensagens, tam: bt)),
        ])),
      ]),
    ]);
  }

  /// Selo do nível: estrela azul com o número.
  Widget _selo(String n) => SizedBox(
        width: 38,
        height: 38,
        child: Stack(alignment: Alignment.center, children: [
          Transform.rotate(
            angle: math.pi / 8,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8FD0FF), Color(0xFF2C6FE0)]),
                border: Border.all(color: const Color(0xFF0B2A6B), width: 1.5),
              ),
            ),
          ),
          Transform.rotate(
            angle: -math.pi / 8,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8FD0FF), Color(0xFF2C6FE0)]),
                border: Border.all(color: const Color(0xFF0B2A6B), width: 1.5),
              ),
            ),
          ),
          FittedBox(child: Text(n, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white, shadows: _contorno))),
        ]),
      );

  /// Botão pequeno com arte (Perfil, Notícias, "Mais"), com o número de mensagens não lidas no "Mais".
  Widget _botaoArte(String arte, String rotulo, VoidCallback f, {int aviso = 0, double tam = Ds.botaoIcone}) =>
      DsBotaoArte(arte: arte, rotulo: rotulo, aoTocar: f, tamanho: tam, aviso: aviso);

  /// Menu "...": Mensagens e Configurações.
  Future<void> _mais(BuildContext botao) async {
    final escolha = await abrirMenu<String>(botao, [
      DsItemMenu(valor: 'msg', texto: 'Mensagens', icone: Icons.mail_rounded, aviso: _nMensagens),
      const DsItemMenu(valor: 'cfg', texto: 'Configurações', icone: Icons.settings_rounded),
    ]);
    if (!mounted) return;
    if (escolha == 'msg') await _abrir(MensagensTela(api: widget.api), janela: true);
    if (escolha == 'cfg') await _perfil();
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
                  child: Text(_nome, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, shadows: _contorno)),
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
                    Text('LIGA', style: TextStyle(fontSize: 11, height: 1, fontWeight: FontWeight.w900, color: lado.$4, shadows: _contorno)),
                    Text(rotuloLiga, style: TextStyle(fontSize: 20, height: 1.05, fontWeight: FontWeight.w900, color: lado.$4, shadows: _contorno)),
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

  /// 1234 vira "1.234".
  static String _inteiro(num v) {
    final s = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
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

