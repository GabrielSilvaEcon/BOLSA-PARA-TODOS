import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'cenario.dart';
import 'mensagens.dart';
import 'navegacao.dart';
import 'perfil.dart';
import 'portal.dart';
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
  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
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
    final k = w / 841; // tamanho dos botões (o mesmo de antes)
    Positioned em(double cx, double cy, double ww, double hh, Widget filho) => Positioned(left: cx - ww * k / 2, top: cy - hh * k / 2, width: ww * k, height: hh * k, child: filho);
    Widget botao(String arte, VoidCallback f, {String? tour}) {
      Widget img = Image.asset(arte, fit: BoxFit.contain);
      if (tour != null) img = TourAlvo(id: tour, child: img);
      return Pressionavel(aoTocar: f, child: img);
    }

    final baixo = h - 26 - 88 * k; // centro da fileira de baixo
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
          // Cenário e Carteira ao lado da ilha
          em(762 * k, p.porta.dy - 90 * k, 128, 128, botao('assets/home/n_btn_cenario.webp', () => _abrir(CenarioTela(api: widget.api)))),
          em(762 * k, p.porta.dy - 90 * k + 140 * k, 128, 128, botao('assets/home/n_btn_carteira.webp', () => _abrir(CarteiraTela(api: widget.api)))),
          // os três botões de baixo
          em(122 * k, baixo, 210, 166, botao('assets/home/n_btn_setups.webp', () => _abrir(SetupsTela(api: widget.api)))),
          em(420 * k, baixo, 340, 174, botao('assets/home/n_btn_procurar.webp', () => procurarAdversario(context, widget.api), tour: 'home_rank')),
          em(720 * k, baixo - 9 * k, 205, 190, botao('assets/home/n_btn_torneio.webp', () => _abrir(TorneioHoraTela(api: widget.api)), tour: 'home_trade')),
          // topo: XP e moedas; embaixo, o cartão do jogador e os três botões
          Positioned(left: 10, right: 10, top: topo + 6, child: _topo(w)),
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

  Widget _topo(double w) {
    final bt = math.min(44.0, (w - 20 - w * 0.6 - 8) / 3); // os três botões do canto (Perfil, Notícias, Mais): o maior que cabe ao lado do cartão
    final nivel = _eu?['nivel'] as Map?;
    final pct = ((nivel?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final noNivel = nivel?['xp_no_nivel'], faixa = nivel?['xp_faixa'];
    final moedas = _eu?['moedas'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 34,
        child: Row(children: [
          // nível + XP (sem foto)
          Expanded(
            flex: 10,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
              Container(
                margin: const EdgeInsets.only(left: 18),
                height: 24,
                decoration: BoxDecoration(color: const Color(0xCC071233), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0x663F8CFF))),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Stack(fit: StackFit.expand, children: [
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: pct,
                      child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7FD3FF), Color(0xFF2F8BFF)]))),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 24, right: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          child: Text(noNivel is num && faixa is num ? '${_inteiro(noNivel)}/${_inteiro(faixa)}' : '',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white, shadows: _contorno)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              _selo('${nivel?['nivel'] ?? '—'}'),
            ]),
          ),
          const SizedBox(width: 6),
          // saldo total da Carteira (T\$)
          Expanded(
            flex: 8,
            child: GestureDetector(
              onTap: () => _abrir(CarteiraTela(api: widget.api)),
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(color: const Color(0xCC071233), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0x663F8CFF))),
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
          ),
          const SizedBox(width: 6),
          // moedas: valor, moeda e "+"
          Expanded(
            flex: 7,
            child: TourAlvo(
              id: 'cab_moedas',
              child: GestureDetector(
                onTap: () => abrirAba(4),
                child: Container(
                  height: 28,
                  padding: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(color: const Color(0xCC071233), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0x663F8CFF))),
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
          ),
        ]),
      ),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // cartão menor, encostado no canto esquerdo da tela (passa por cima da margem)
        Transform.translate(offset: const Offset(-10, 0), child: SizedBox(width: w * 0.6, child: _cartaoJogador())),
        const Spacer(),
        Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [
          _botaoArte('assets/home/n_btn_perfil.webp', 'Perfil', _perfil, tam: bt),
          const SizedBox(width: 4),
          _botaoArte('assets/home/n_btn_noticias.webp', 'Notícias', () => _abrir(const EmBreveTela(titulo: 'Notícias', icone: Icons.newspaper_rounded)), tam: bt),
          const SizedBox(width: 4),
          _botaoArte('assets/home/n_btn_mais.webp', 'Mais', _mais, aviso: _nMensagens, tam: bt),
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
  Widget _botaoArte(String arte, String rotulo, VoidCallback f, {int aviso = 0, double tam = 34}) => Semantics(
        button: true,
        label: rotulo,
        child: Pressionavel(
          aoTocar: f,
          child: Stack(clipBehavior: Clip.none, children: [
            Image.asset(arte, width: tam, height: tam, fit: BoxFit.contain),
            if (aviso > 0)
              Positioned(
                top: -5,
                right: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: const Color(0xFFE5243B), borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 1.5)),
                  child: Text(aviso > 9 ? '9+' : '$aviso', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
                ),
              ),
          ]),
        ),
      );

  /// Menu "...": Mensagens e Configurações.
  Future<void> _mais() async {
    final escolha = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF0E2560),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.mail_rounded, color: Colors.white),
            title: const Text('Mensagens', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            trailing: _nMensagens > 0 ? Text('$_nMensagens', style: const TextStyle(color: Color(0xFFFF6B7D), fontWeight: FontWeight.w900)) : null,
            onTap: () => Navigator.pop(ctx, 'msg'),
          ),
          ListTile(
            leading: const Icon(Icons.settings_rounded, color: Colors.white),
            title: const Text('Configurações', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            onTap: () => Navigator.pop(ctx, 'cfg'),
          ),
        ]),
      ),
    );
    if (!mounted) return;
    if (escolha == 'msg') await _abrir(MensagensTela(api: widget.api));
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
