import 'cla/cla_inicio.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'cenario.dart';
import 'escudo.dart';
import 'mercado.dart';
import 'missoes.dart';
import 'navegacao.dart';
import 'ranking.dart' show Pulso2, RankingTela, rankingPedido;
import 'setups.dart';
import 'tour.dart';
import 'partida.dart';
import 'ticker_online.dart' show BuscaTela;
import 'trade.dart';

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

const _verde = Color(0xFF2EE88A);
const _ouro = Color(0xFFF7C84A);
const _azulBorda = Color(0xFF2E5AB0);
const _texto2 = Color(0xFFC9D8FF);

/// Painel azul-marinho (o "vidro" dos blocos).
BoxDecoration _painel({Color borda = _azulBorda, double raio = 18, List<Color>? cores}) => BoxDecoration(
      borderRadius: BorderRadius.circular(raio),
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores ?? const [Color(0xF0173372), Color(0xF50B1A47)]),
      border: Border.all(color: borda, width: 1.6),
      boxShadow: const [BoxShadow(color: Color(0x99000814), offset: Offset(0, 4), blurRadius: 8)],
    );

/// Título de jogo: letras grossas em itálico com degradê, contorno escuro e sombra.
Widget _tituloJogo(String t, double tam, {List<Color> cores = const [Color(0xFFFFF3B0), Color(0xFFFFD34A), Color(0xFFF5A623)]}) {
  final estilo = TextStyle(fontSize: tam, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, height: 1.02, letterSpacing: 0.3);
  return Stack(children: [
    Text(t,
        style: estilo.copyWith(
            shadows: const [Shadow(color: Color(0xCC000000), offset: Offset(0, 3), blurRadius: 2)],
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = tam / 5.5
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFF14102E))),
    ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(r),
      child: Text(t, style: estilo.copyWith(color: Colors.white)),
    ),
  ]);
}

const _branco = [Colors.white, Color(0xFFE4EEFF), Color(0xFFB8CFFF)];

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
      widget.api.get('/carteira').then((c) {
        if (mounted) setState(() => _cart = c);
      }).catchError((_) {});
      widget.api.get('/ranking/trade/tela?filtro=geral&periodo=geral&metrica=lucro').then((c) {
        if (mounted) setState(() => _rank = c);
      }).catchError((_) {
        if (mounted) setState(() => _rank = const {});
      });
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

  String get _nome {
    final perfil = (_eu?['perfil'] as Map?) ?? {};
    final conta = (_eu?['conta'] as Map?) ?? {};
    for (final n in [perfil['nome'], perfil['usuario'], conta['nome']]) {
      if (n is String && n.trim().isNotEmpty) return n.contains('@') ? n.split('@').first : n.trim();
    }
    final e = '${conta['email'] ?? ''}';
    return e.contains('@') ? e.split('@').first : 'Jogador';
  }

  Map get _comp => (_home?['competicao'] as Map?) ?? const {};
  String get _jogo => '${_comp['jogo'] ?? 'trade'}';
  Map get _div => (_comp['divisao'] as Map?) ?? const {};
  Map _cart = const {};   // /carteira: saldo em T\$ mostrado no topo
  Map? _rank;            // /ranking/trade/tela: a classificação geral do Trade Battle no meio da Home

  /// Marca um elemento para o tour guiado (sem id, devolve o próprio elemento).
  Widget _alvo(String? id, Widget w) => id == null ? w : TourAlvo(id: id, child: w);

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
          Image.asset('assets/home/cidade_dia.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x220B1A47), Color(0x000B1A47), Color(0x660B1A47), Color(0xAA0B1A47)],
                stops: [0, 0.3, 0.6, 1],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(builder: (ctx, c) {
              // Telas grandes (tablet) mostram a mesma composição do celular, ampliada: monta numa largura de celular e escala.
              const fixo = 60 + 72 + 232 + 70 + 3 * 8 + 12.0;
              final k = math.max(1.0, math.min(c.maxWidth / 400, c.maxHeight / 700));
              final wl = math.min(c.maxWidth / k, 520.0);
              final hl = math.max(c.maxHeight / k, fixo + 170);
              final conteudo = SizedBox(
                width: wl,
                height: hl,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  child: _carregando && _eu == null
                      ? _esqueleto()
                      : _erro != null && _eu == null
                          ? _erroTela()
                          : Column(children: [
                              Entrada(ordem: 0, child: _topo()),
                              Expanded(child: _heroi()),
                              Entrada(ordem: 1, child: _jogos()),
                              const SizedBox(height: 8),
                              Entrada(ordem: 2, child: _meio()),
                              const SizedBox(height: 8),
                            ]),
                ),
              );
              return RefreshIndicator(
                onRefresh: _carregar,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Center(
                    child: SizedBox(width: wl * k, height: hl * k, child: k == 1 ? conteudo : FittedBox(fit: BoxFit.fill, child: conteudo)),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // ---- 1. placa do jogador e IBOV/Dólar
  Widget _topo() {
    return SizedBox(
      height: 60,
      child: Row(children: [
        Expanded(
          flex: 10,
          child: Pressionavel(
            aoTocar: () {
              rankingPedido.value = _jogo;
              abrirAba(3);
            },
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
              Container(
                margin: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
                padding: const EdgeInsets.fromLTRB(36, 2, 12, 2),
                decoration: _painel(raio: 30),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(_nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                  Row(children: [
                    const Text('👑 ', style: TextStyle(fontSize: 12)),
                    Flexible(child: Text('${_div['nome'] ?? 'Bronze'}', maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _ouro))),
                  ]),
                ]),
              ),
              Escudo.de(_div, tamanho: 58),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 10,
          child: Pressionavel(
            aoTocar: () => _abrir(CarteiraTela(api: widget.api)),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 2),
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              decoration: _painel(raio: 18),
              child: Row(children: [
                Image.asset('assets/home/ic_carteira.webp', width: 34),
                const SizedBox(width: 6),
                Expanded(
                  child: _cart['patrimonio'] is! num
                      ? const Text('Saldo já volta', style: TextStyle(fontSize: 11, color: _texto2))
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(children: [
                              const Text('Saldo ', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white)),
                              Text(_ts(_cart['patrimonio']), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: _ouro)),
                            ]),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text('Livre ${_ts(_cart['disponivel'])}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _texto2)),
                          ),
                        ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  /// "T$ 1.234,56" (a moeda da Carteira do jogo).
  String _ts(Object? v) {
    if (v is! num) return '—';
    final c = (v.abs() * 100).round();
    final int = (c ~/ 100).toString();
    final b = StringBuffer();
    for (var i = 0; i < int.length; i++) {
      if (i > 0 && (int.length - i) % 3 == 0) b.write('.');
      b.write(int[i]);
    }
    return '${v < 0 ? '−' : ''}T\$ $b,${(c % 100).toString().padLeft(2, '0')}';
  }

  // ---- 2. classificação geral do Trade Battle e o botão de procurar adversário
  Widget _heroi() {
    final linhas = ((_rank?['linhas'] as List?) ?? const []).cast<Map>();
    final eu = _rank?['eu'] as Map?;
    final top = linhas.take(5).toList();
    final euNoTop = top.any((l) => l['eu'] == true);
    void verTudo() {
      rankingPedido.value = 'trade';
      abrirAba(3);
    }

    Widget linha(Map l, {bool destaque = false}) {
      final pos = (l['pos'] as num?)?.toInt();
      final medalha = switch (pos) { 1 => const Color(0xFFFFD34A), 2 => const Color(0xFFD7E0EE), 3 => const Color(0xFFE59A55), _ => const Color(0xFF3A5BA8) };
      return Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: destaque || l['eu'] == true ? const Color(0x553FA9FF) : const Color(0x33091A44),
          border: Border.all(color: destaque || l['eu'] == true ? _ouro : const Color(0x332B4F9E)),
        ),
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: medalha),
            child: Text(pos == null ? '—' : '$pos', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: (pos ?? 9) <= 3 ? const Color(0xFF3B2600) : Colors.white)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text('${l['nome'] ?? l['usuario'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white))),
          Text(_ts(l['valor']), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: (l['valor'] as num? ?? 0) < 0 ? const Color(0xFFFF6B6B) : const Color(0xFF3DDC84))),
        ]),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(children: [
        Expanded(
          child: Pressionavel(
            aoTocar: verTudo,
            child: TourAlvo(
              id: 'home_rank',
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: _painel(raio: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const Icon(Icons.emoji_events_rounded, color: _ouro, size: 22),
                    const SizedBox(width: 6),
                    const Expanded(child: FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text('Classificação · Trade Battle', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)))),
                    const Text('Ver tudo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _ouro)),
                    const Icon(Icons.chevron_right_rounded, color: _ouro, size: 20),
                  ]),
                  Expanded(
                    child: _rank == null
                        ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)))
                        : top.isEmpty
                            ? const Center(child: Text('Ninguém no ranking ainda. Seja o primeiro!', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)))
                            : SingleChildScrollView(
                                physics: const NeverScrollableScrollPhysics(),
                                child: Column(children: [
                                  for (final l in top) linha(l),
                                  if (eu != null && !euNoTop) linha({...eu, 'eu': true}, destaque: true),
                                ]),
                              ),
                  ),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Pulso2(
          child: Pressionavel(
            aoTocar: _procurarAdversario,
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4BE37A), Color(0xFF14A044)]),
                border: Border.all(color: const Color(0xFFB8FFC9), width: 2),
                boxShadow: const [BoxShadow(color: Color(0x8822C55E), blurRadius: 14), BoxShadow(color: Color(0x99000814), offset: Offset(0, 4), blurRadius: 6)],
              ),
              child: const Center(
                child: FittedBox(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.person_search_rounded, color: Colors.white, size: 30),
                    SizedBox(width: 8),
                    Text('PROCURAR ADVERSÁRIO', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFF0B5A22), offset: Offset(0, 2), blurRadius: 2)])),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// Vai direto para a busca de adversário do Trade Battle (partida rápida), como o botão da central.
  Future<void> _procurarAdversario() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => BuscaTela(
            api: widget.api,
            rota: '/trade/fila',
            titulo: 'Trade Battle · Online',
            confronto: (id) => '/trade/salas/$id/confronto',
            abrir: (id) => MaterialPageRoute<void>(builder: (_) => PartidaTela(api: widget.api, salaId: id)),
            entrar: () => widget.api.post('/trade/fila', {'corrida': 'rapida'}))));
    if (mounted) _carregar();
  }

  // ---- 3. botões grandes dos dois jogos (arte pronta, 510×192)
  Widget _jogos() => Row(children: [
        Expanded(child: TourAlvo(id: 'home_trade', child: _botaoJogo('assets/home/botao_trade.webp', () => _abrir(TradeTela(api: widget.api)), 0))),
        const SizedBox(width: 8),
        Expanded(
          child: _botaoJogo('assets/home/botao_setup.webp', () => _abrir(SetupsTela(api: widget.api)), 1,
              texto: const SizedBox()
          ),
        ),
      ]);

  Widget _botaoJogo(String arte, VoidCallback f, int i, {Widget? texto}) => Pressionavel(
        aoTocar: f,
        child: Reflexo(
          raio: 18,
          atraso: Duration(milliseconds: 900 * i),
          child: AspectRatio(
            aspectRatio: 510 / 192,
            child: LayoutBuilder(
              builder: (ctx, c) => Stack(fit: StackFit.expand, children: [
                Image.asset(arte, fit: BoxFit.fill),
                if (texto != null)
                  Positioned(
                    left: c.maxWidth * 0.47,
                    right: c.maxWidth * 0.05,
                    top: c.maxHeight * 0.2,
                    bottom: c.maxHeight * 0.2,
                    child: Row(children: [
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            _tituloJogo('ALTERAR', 22, cores: _branco),
                            _tituloJogo('SETUP', 22),
                          ]),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: Color(0xFFE6E9FF), size: 30, shadows: [Shadow(color: Colors.black54, offset: Offset(0, 2))]),
                    ]),
                  ),
              ]),
            ),
          ),
        ),
      );

  // ---- 4. lista, liga e cartões da direita
  Widget _meio() {
    final m = (_home?['missoes'] as Map?) ?? const {};
    final faltam = math.max(0, ((m['total'] as num?)?.toInt() ?? 0) - ((m['feitas'] as num?)?.toInt() ?? 0));
    final trn = (_home?['torneio'] as Map?) ?? const {};
    // Quem ainda não ganhou troféu (não jogou online) vê só o essencial: Cenário e Torneio aparecem depois da primeira conquista.
    final jogosComp = (((_home?['competicao'] as Map?)?['jogos']) as Map?) ?? const {};
    final veterano = jogosComp.values.any((j) => j is Map && (((j['max'] ?? j['t']) as num?) ?? 0) > 0);
    final itens = <(String, String, String?, VoidCallback)>[
      if (veterano) ('assets/home/ic_cenario.webp', 'Cenário', null, () => _abrir(CenarioTela(api: widget.api))),
      if (veterano) ('assets/home/ic_torneio.webp', 'Torneio', trn['aberto'] == true ? (trn['inscrito'] == true ? '✓' : '1') : null, () => _abrir(RankingTela(api: widget.api, unico: 'torneio'))),
      ('assets/home/ic_carteira.webp', 'Carteira', null, () => _abrir(CarteiraTela(api: widget.api))),
      ('assets/home/ic_missoes.webp', 'Missões', faltam > 0 ? '$faltam' : null, () => _abrir(MissoesTela(api: widget.api))),
      ('assets/home/ic_loja.webp', 'Loja', null, () => abrirAba(4)),
      ('assets/ranking/ouro.webp', 'Clãs', null, () => _abrir(ClaInicio(api: widget.api))),
    ];
    return SizedBox(
      height: 232,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          flex: 29,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: _painel(raio: 16),
            child: Column(children: [
              for (final (i, (arte, rot, aviso, f)) in itens.indexed) ...[
                if (i > 0) const SizedBox(height: 4),
                Expanded(
                  child: _alvo(rot == 'Carteira' ? 'home_carteira' : null, Pressionavel(
                    aoTocar: f,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        padding: const EdgeInsets.only(left: 5, right: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C3B80), Color(0xFF12295E)]),
                          border: Border.all(color: const Color(0x663A6FD8)),
                        ),
                        child: Row(children: [
                          Image.asset(arte, width: 30, height: 30),
                          const SizedBox(width: 6),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(rot, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                            ),
                          ),
                        ]),
                      ),
                      if (aviso != null)
                        Positioned(
                          right: -3,
                          top: -3,
                          child: Container(
                            width: 18,
                            height: 18,
                            alignment: Alignment.center,
                            decoration:
                                BoxDecoration(color: aviso == '✓' ? const Color(0xFF16A34A) : const Color(0xFFE5243B), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.2)),
                            child: Text(aviso, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white)),
                          ),
                        ),
                    ]),
                  )),
                ),
              ],
            ]),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(flex: 38, child: TourAlvo(id: 'home_liga', child: _liga())),
        const SizedBox(width: 6),
        Expanded(
          flex: 33,
          child: Column(children: [
            Expanded(flex: 13, child: TourAlvo(id: 'home_mercado', child: _mercado())),
            const SizedBox(height: 6),
            Expanded(flex: 10, child: _melhorNota()),
          ]),
        ),
      ]),
    );
  }

  Widget _liga() {
    final dv = _div;
    final cor = Escudo.corDe(dv['cor']);
    final prox = dv['prox'] as Map?;
    return Pressionavel(
      aoTocar: () {
        rankingPedido.value = _jogo;
        abrirAba(3);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        decoration: _painel(),
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (ctx, c) {
              final e = math.min(c.maxHeight * 0.98, c.maxWidth * 0.62);
              return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                // brilho da divisão atrás do escudo
                Container(width: e * 1.5, height: e * 1.5, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [cor.withValues(alpha: 0.6), cor.withValues(alpha: 0)]))),
                // louros dos dois lados
                Positioned(left: c.maxWidth / 2 - e * 0.78, top: c.maxHeight / 2 - e * 0.38, height: e * 0.92, child: Image.asset('assets/home/louro.webp')),
                Positioned(
                  right: c.maxWidth / 2 - e * 0.78,
                  top: c.maxHeight / 2 - e * 0.38,
                  height: e * 0.92,
                  child: Transform.flip(flipX: true, child: Image.asset('assets/home/louro.webp')),
                ),
                Flutua(altura: 3, child: Escudo.de(dv, tamanho: e)),
              ]);
            }),
          ),
          SizedBox(
            height: 30,
            width: double.infinity,
            child: CustomPaint(
              painter: _Faixa(),
              child: Center(
                child: FittedBox(
                  child: Text('${dv['nome'] ?? 'Bronze'}',
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFFFFF1C9), shadows: [Shadow(color: Color(0xFF5A2A00), offset: Offset(0, 2), blurRadius: 1)])),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            child: Row(children: [
              const Icon(Icons.stairs_rounded, color: _ouro, size: 24),
              const SizedBox(width: 5),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: ((_comp['t'] as num?) ?? 0).toDouble()),
                duration: const Duration(milliseconds: 900),
                builder: (ctx, v, _) => Text('Degrau ${v.round() % 10 + 1}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
            ]),
          ),
          const SizedBox(height: 6),
          _barra(((dv['pct'] as num?) ?? 0).toDouble()),
          const SizedBox(height: 4),
          FittedBox(child: Text(prox == null ? 'Divisão máxima!' : 'Faltam ${dv['falta'] ?? '—'} para ${prox['nome']}', style: const TextStyle(fontSize: 12, color: _texto2))),
        ]),
      ),
    );
  }

  /// Botão para pesquisar ativos e analisar (abre o Mercado). Não afirma alta nem baixa: isso fica no card das cotações.
  Widget _mercado() {
    return Pressionavel(
      aoTocar: () => _abrir(MercadoTela(api: widget.api)),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: _painel(borda: const Color(0xFF2FB874), cores: const [Color(0xFF0D3B44), Color(0xFF082A30)]),
        child: Stack(fit: StackFit.expand, children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: 62,
            child: Image.asset('assets/home/touro_mercado.webp', fit: BoxFit.cover, alignment: Alignment.bottomRight),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(9, 6, 8, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(child: Text('Pesquisar ativos', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white))),
              FittedBox(child: Text('para analisar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _texto2))),
              SizedBox(height: 2),
              FittedBox(
                child: Row(children: [
                  Icon(Icons.search_rounded, color: _verde, size: 30),
                  SizedBox(width: 4),
                  Text('Buscar', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _verde, shadows: [Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 3)])),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _melhorNota() {
    final dv = _div;
    final deg = (dv['degrau'] as num?)?.toInt() ?? 1, nDeg = (dv['degraus'] as num?)?.toInt() ?? 10;
    return Pressionavel(
      aoTocar: () {
        rankingPedido.value = 'trade';
        abrirAba(3);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
        decoration: _painel(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const FittedBox(child: Text('Seu Degrau', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white))),
          Expanded(
            child: Row(children: [
              Image.asset('assets/home/ic_trofeu_grande.webp', height: 40),
              const SizedBox(width: 4),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  FittedBox(
                    child: Text('$deg / $nDeg', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _ouro, shadows: [Shadow(color: Color(0xFF5A2A00), offset: Offset(0, 2))])),
                  ),
                  const FittedBox(child: Text('no Trade Battle', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white))),
                ]),
              ),
              Align(alignment: Alignment.bottomRight, child: Image.asset('assets/home/ic_barras.webp', height: 22)),
            ]),
          ),
        ]),
      ),
    );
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

/// Faixa dourada da divisão: pontas recortadas (hexágono alongado), degradê de cobre e brilhos nos cantos.
class _Faixa extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = s.height * 0.5;
    final caminho = Path()
      ..moveTo(0, s.height / 2)
      ..lineTo(p, 0)
      ..lineTo(s.width - p, 0)
      ..lineTo(s.width, s.height / 2)
      ..lineTo(s.width - p, s.height)
      ..lineTo(p, s.height)
      ..close();
    final r = Offset.zero & s;
    canvas.drawShadow(caminho, Colors.black, 3, false);
    canvas.drawPath(
        caminho, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2A54A), Color(0xFFC26A1E), Color(0xFF9A4F12)]).createShader(r));
    canvas.drawPath(
        caminho,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFFFD27A));
    final brilho = Paint()..color = const Color(0xFFFFF1C9);
    for (final x in [p + 6, s.width - p - 6]) {
      canvas.drawCircle(Offset(x, s.height / 2), 1.6, brilho);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
