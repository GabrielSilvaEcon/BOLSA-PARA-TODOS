
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'perfil.dart' show imagemAvatar;

import 'animacoes.dart';
import 'api.dart';
import 'escudo.dart';
import 'navegacao.dart' show abrirAba, perfilPedido, saldoMudou;
import 'procurar.dart';

/// Central de rankings (aba Ranking): abas grandes TRADE, CARTEIRA e TICKER BATTLE.
/// No Trade: critérios Troféus, Lucro, Retorno, Melhor Trade, Pior Trade e Top 5, o card "Seu desempenho no Trade" e a classificação.
/// Ticker por troféus da temporada; Carteira pelo retorno da temporada. Sempre geral: o ranking dos amigos fica na tela Amigos.
/// Troféus e números do Trade só mudam em partidas online.
class RankingTela extends StatefulWidget {
  const RankingTela({super.key, required this.api, this.unico, this.amigos = false});
  final Api api;

  /// Abre só um ranking, sem as abas e com o botão de voltar (o Torneio, que mora na tela inicial).
  final String? unico;

  /// Só você e seus amigos: é a aba Ranking da tela Amigos (sem o topo e o título, que são da aba Ranking do menu).
  final bool amigos;
  bool get _doMenu => unico == null && !amigos;

  @override
  State<RankingTela> createState() => _RankingTelaState();
}

/// Outras telas pedem um ranking específico (ex.: "Ver classificação" da Carteira abre a aba Ranking já na Carteira).
final rankingPedido = ValueNotifier<String?>(null);

const _ouro = Color(0xFFF2B84B);
const _lila = Color(0xFFB5C8E6);

class _RankingTelaState extends State<RankingTela> {
  String _jogo = 'trade';
  String _periodo = 'geral';
  String _metrica = 'trofeus'; // Trade: troféus (a liga), retorno, melhor ou pior trade
  Map<String, dynamic>? _d, _t, _tor;
  bool _carregando = true;
  bool _falhou = false;
  Map<String, dynamic>? _eu; // cabeçalho: avatar, nível e TC
  Object? _saldo; // T$ do Trade

  /// Medidas: tudo é dado em pixels da arte aprovada (1125 de largura) e convertido para a largura do celular.
  double _u = 393 / 1125;
  double _p(num px) => px * _u;

  /// Letra dos títulos, nomes e números, como na arte.
  TextStyle _tt(double px, Color cor, {bool sombra = true}) => TextStyle(
      fontFamily: 'Lilita', fontWeight: FontWeight.w400, fontSize: _p(px), height: 1.15, color: cor, shadows: sombra ? const [Shadow(color: Color(0x88000820), offset: Offset(0, 1.2), blurRadius: 1.5)] : null);

  /// Letra fina (explicações e detalhes).
  TextStyle _tf(double px, Color cor) => TextStyle(fontSize: _p(px), height: 1.2, fontWeight: FontWeight.w500, color: cor);

  Future<void> _lerCabecalho() async {
    final r = await Future.wait<Object?>([
      widget.api.get('/eu').then<Object?>((r) => r).catchError((_) => null),
      widget.api.get('/trade/saldo').then<Object?>((r) => r['saldo']).catchError((_) => null),
    ]);
    if (!mounted) return;
    setState(() {
      _eu = r[0] as Map<String, dynamic>? ?? _eu;
      _saldo = r[1] ?? _saldo;
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.unico != null) _jogo = widget.unico!;
    final p = widget._doMenu ? rankingPedido.value : null;
    if (p != null) {
      _jogo = p;
      rankingPedido.value = null;
    }
    if (widget._doMenu) {
      rankingPedido.addListener(_pedido);
      saldoMudou.addListener(_lerCabecalho);
      _lerCabecalho();
    }
    _carregar();
  }

  @override
  void dispose() {
    rankingPedido.removeListener(_pedido);
    saldoMudou.removeListener(_lerCabecalho);
    super.dispose();
  }

  void _pedido() {
    final p = rankingPedido.value;
    if (p == null) return;
    rankingPedido.value = null;
    _trocar(jogo: p);
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _falhou = false;
    });
    try {
      final rs = await Future.wait([
        widget.api.get(_jogo == 'desafio' ? '/desafio/ranking?filtro=geral' : '/ranking/$_jogo/tela?filtro=${widget.amigos ? 'amigos' : 'geral'}&periodo=$_periodo&metrica=${_jogo == 'ticker' ? 'vitorias' : _metrica}'),
        if (_t == null) widget.api.get('/trofeus'),
      ]);
      if (_jogo == 'torneio') _tor = await widget.api.get('/torneio');
      if (!mounted) return;
      setState(() {
        _d = rs[0];
        if (rs.length > 1) _t = rs[1];
      });
      final fim = _t?['fim_temporada'];
      if (fim is Map) {
        _t!['fim_temporada'] = null;
        WidgetsBinding.instance.addPostFrameCallback((_) => _mostrarFimTemporada(fim));
      }
    } catch (_) {
      if (mounted) setState(() => _falhou = true);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _trocar({String? jogo, String? periodo, String? metrica}) {
    setState(() {
      _jogo = jogo ?? _jogo;
      _metrica = metrica ?? _metrica;
      _periodo = periodo ?? _periodo;
      _d = null;
    });
    _carregar();
  }

  String _valor(Object? v) {
    if (v is! num) return '—';
    if (_jogo == 'desafio') return v.toStringAsFixed(1).replaceAll('.', ',');
    if (_jogo == 'trade') {
      return switch (_metrica) {
        'lucro' => _ts(v),
        'top5' => '${v.toInt()}',
        'trofeus' => _milhar(v),
        _ => _pct(v),
      };
    }
    if (_jogo == 'carteira') {
            return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2).replaceAll('.', ',')}%';
    }
    if (_jogo == 'estudo') return '${_milhar(v)} pontos';
    return '${v.toInt()}';
  }

  /// "T$ 1.234,56" (moeda do jogo), com sinal.
  String _ts(num v, {bool sinal = true}) {
    final c = (v.abs() * 100).round();
    final i = (c ~/ 100).toString();
    final b = StringBuffer();
    for (var k = 0; k < i.length; k++) {
      if (k > 0 && (i.length - k) % 3 == 0) b.write('.');
      b.write(i[k]);
    }
    return '${v < 0 ? '- ' : (sinal ? '+ ' : '')}T\$ $b,${(c % 100).toString().padLeft(2, '0')}';
  }

  String _pct(num v) => '${v >= 0 ? '+' : '-'}${v.abs().toStringAsFixed(2).replaceAll('.', ',')}%';

  @override
  Widget build(BuildContext context) {
    final linhas = ((_d?['linhas'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final total = (_d?['total'] as num?)?.toInt() ?? 0;
    final eu = _d?['eu'] as Map<String, dynamic>?;
    _u = math.min(MediaQuery.sizeOf(context).width, 520) / 1125;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0D1B3E), Color(0xFF0A1230), Color(0xFF080E26)])),
          ),
          Column(children: [
            if (widget._doMenu) _topo(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ListView(
                      padding: widget.unico != null ? const EdgeInsets.fromLTRB(12, 10, 12, 12) : EdgeInsets.fromLTRB(_p(52), 0, _p(52), _p(40)),
                      children: [
                        if (widget.unico != null)
                          Row(children: [
                            IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                            const Text('Torneio de fim de semana', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
                          ]),
                        if (widget.unico == null) ...[
                          if (widget._doMenu) ...[_barraXp(), _titulo()],
                          SizedBox(height: _p(widget._doMenu ? 34 : 20)),
                          Entrada(ordem: 0, child: _seletor()),
                          SizedBox(height: _p(12)),
                        ],
                        if (_jogo == 'desafio') Entrada(ordem: 0, child: Image.asset('assets/ranking/desafio_titulo.webp', height: 150)),
                        if (_jogo == 'torneio') Entrada(ordem: 0, child: _torneio()),
                        if (_jogo == 'semana')
                          Entrada(
                            ordem: 0,
                            child: _card('Semana dos amigos: troféus ganhos nesta semana, nos dois jogos, entre você e seus amigos. Zera na segunda '
                                '(daqui a ${_d?['zera_em_dias'] ?? '—'} dias). O 1º da semana passada usa a coroa 👑 por 7 dias.'),
                          ),
                        if (_jogo == 'trade') ...[
                          SizedBox(height: _p(12)),
                          Entrada(ordem: 1, child: _metricasTrade()),
                        ],
                        if (widget.unico == null) _linhaExplicacao(),
                        if (!_carregando && eu != null && (eu['pos'] != null || eu['valor'] != null) && total > 0) _minhaPosicao(eu),
                        if (_carregando && _d == null)
                          const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: EsqueletoLista(linhas: 6, altura: 58))
                        else if (_falhou && _d == null)
                          _vazio('O ranking não carregou agora. Tente de novo em instantes.')
                        else if (total == 0) ...[
                          _vazio(widget.amigos
                              ? 'Nem você nem seus amigos apareceram neste ranking ainda.'
                              : _jogo == 'torneio'
                              ? 'Ninguém pontuou no torneio deste fim de semana ainda. Inscreva-se e jogue online!'
                              : _jogo == 'semana'
                                  ? 'Adicione amigos para disputar a semana com eles.'
                                  : _jogo == 'estudo'
                                      ? 'Ninguém concluiu uma lição nova nesta semana ainda. Vá ao Aprender e seja o primeiro!'
                                      : _jogo == 'desafio'
                                          ? 'Ninguém terminou o Desafio do dia de hoje ainda. Seja o primeiro!'
                                          : _jogo == 'carteira'
                                              ? 'Ainda não há participantes neste ranking. Ele mostra quem tem a carteira ativa há alguns pregões.'
                                              : _jogo == 'trade'
                                                  ? (_metrica == 'retorno' ? 'O retorno médio aparece a partir de 3 partidas online. Jogue online para entrar!' : 'Ninguém tem partidas online com esse número ainda. Jogue online para entrar!')
                                                  : 'Ninguém venceu um duelo online do Ticker Battle ainda. Seja o primeiro!'),
                          const SizedBox(height: 8),
                          if (_jogo == 'trade' || _jogo == 'ticker') FilledButton.icon(onPressed: () => procurarAdversario(context, widget.api), icon: const Icon(Icons.play_arrow_rounded), label: Text('Jogar ${_d?['nome'] ?? ''} online')),
                        ] else ...[
                          _classificacao(linhas, total),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  String _explicacao() => switch (_jogo) {
        'carteira' => 'Retorno da carteira virtual nesta temporada',
        'torneio' => 'Soma das suas 5 melhores partidas online do fim de semana',
        'semana' => 'Saldo de troféus nesta semana',
        'estudo' => 'Pontos por lição nova concluída nesta semana (refazer não conta). Zera toda segunda',
        'desafio' => 'O mesmo gráfico para todos, uma tentativa por dia',
        'trade' => switch (_metrica) {
            'trofeus' => 'Troféus ganhos nesta temporada em partidas online',
            'lucro' => 'Lucro somado (T\$) nas partidas online',
            'retorno' => 'Retorno médio por partida online (mín. 3 partidas)',
            'melhor' => 'O maior retorno numa partida online',
            'pior' => 'A pior partida online: quem perde menos fica na frente',
            _ => 'Vitórias nas suas últimas 5 partidas online',
          },
        _ => 'Vitórias nos duelos online do Ticker Battle',
      };

  void _mostrarFimTemporada(Map fim) {
    final jogos = (fim['jogos'] as Map?) ?? const {};
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF143362),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: _ouro, width: 2)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Fim da temporada!', style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: _ouro)),
            const SizedBox(height: 10),
            for (final e in jogos.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Escudo(id: '${(e.value as Map)['id']}', cor: Colors.amber, tamanho: 40),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${e.key == 'trade' ? 'Trade Battle' : 'Ticker Battle'}: ${(e.value as Map)['divisao']} (recorde: ${(e.value as Map)['max']} 🏆)', style: const TextStyle(color: Colors.white))),
                ]),
              ),
            const SizedBox(height: 8),
            Text('Você ganhou +${fim['premio']} TC pela maior divisão alcançada.', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 4),
            const Text('Quem passou do Ouro volta metade do caminho até ele. Boa temporada!', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: _lila)),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Continuar')),
          ]),
        ),
      ),
    );
  }

  // ---- torneio de fim de semana: estado, inscrição, seus pontos e prêmios
  Widget _torneio() {
    final t = _tor;
    if (t == null) return const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()));
    final aberto = t['aberto'] == true, inscrito = t['inscrito'] == true;
    final s = (t['segundos'] as num?)?.toInt() ?? 0;
    final tempo = s >= 86400 ? '${s ~/ 86400}d ${(s % 86400) ~/ 3600}h' : '${s ~/ 3600}h ${(s % 3600) ~/ 60}min';
    final premios = ((t['premios'] as List?) ?? const []).cast<num>();
    final ant = t['premio_anterior'] as Map?;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _ouro, width: 2),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6B3A12), Color(0xFF102046)]),
        boxShadow: const [BoxShadow(color: Color(0x66F2B84B), blurRadius: 18)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('🏆', style: TextStyle(fontFamily: 'Baloo2', fontSize: 34)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('TORNEIO DE FIM DE SEMANA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
              Text(aberto ? 'Aberto! Termina em $tempo' : 'Abre na sexta · faltam $tempo', style: TextStyle(fontWeight: FontWeight.w800, color: aberto ? const Color(0xFF6BFF8A) : _lila)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Text(
            'De sexta a domingo, valem as suas ${t['conta']} melhores partidas online (os troféus ganhos em cada uma; perder não tira pontos). '
            '${t['inscritos'] ?? 0} inscritos.',
            style: const TextStyle(fontSize: 12.5, color: Colors.white)),
        const SizedBox(height: 8),
        Row(children: [
          for (final (i, p) in premios.indexed)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0x55082450), border: Border.all(color: const Color(0x88F2B84B))),
                child: Column(children: [
                  Text(['🥇', '🥈', '🥉'][i], style: const TextStyle(fontSize: 20)),
                  Text('$p TC', style: const TextStyle(fontWeight: FontWeight.w900, color: _ouro)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        if (inscrito)
          Text('Você está inscrito · ${t['pontos'] ?? 0} pontos em ${t['partidas'] ?? 0} partidas', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF6BFF8A)))
        else if (aberto)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF12A83C), minimumSize: const Size.fromHeight(48)),
              onPressed: () async {
                try {
                  await widget.api.post('/torneio/inscrever');
                  _tor = null;
                  _carregar();
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              },
              icon: const Icon(Icons.how_to_reg_rounded),
              label: const Text('Inscrever-me no torneio'),
            ),
          )
        else
          const Text('As inscrições abrem na sexta-feira.', style: TextStyle(color: _lila)),
        if (ant != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Fim de semana passado: ${ant['pos']}º lugar, +${ant['tc']} TC!', style: const TextStyle(fontWeight: FontWeight.w900, color: _ouro))),
      ]),
    );
  }

  // ---- abas e filtros
  // ---- seletor de ranking (um por vez) e métricas do Trade, como na arte
  static const _jogosMenu = [
    ('trade', 'Trade', Icons.bar_chart_rounded),
    ('estudo', 'Aprender', Icons.menu_book_rounded),
    ('carteira', 'Carteira', Icons.account_balance_wallet_rounded),
  ];
  static const _metricasMenu = [
    ('trofeus', 'Troféus', Icons.emoji_events_rounded),
    ('retorno', 'Retorno', Icons.trending_up_rounded),
    ('melhor', 'Melhor trade', Icons.star_rounded),
    ('pior', 'Pior trade', Icons.trending_down_rounded),
  ];
  static const _verde = Color(0xFF3DDC84), _verm = Color(0xFFFF5C7A);

  // ---- faixa de cima: avatar com o nível, T$ e TC
  Widget _topo() {
    final nivel = _eu?['nivel'] as Map?;
    Widget pilula(String chave, String img, Object? v, VoidCallback aoTocar) => GestureDetector(
          key: Key(chave),
          onTap: aoTocar,
          child: SizedBox(
            width: _p(272),
            height: _p(76),
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
              Container(
                margin: EdgeInsets.only(left: _p(36)),
                height: _p(64),
                padding: EdgeInsets.only(left: _p(42), right: _p(7)),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(_p(18)), color: const Color(0xFF182B54), border: Border.all(color: const Color(0xFF2C4A82), width: 1.2)),
                child: Row(children: [
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(v is num ? _milhar(v) : '—', style: _tt(38.7, Colors.white)))),
                  SizedBox(width: _p(8)),
                  Container(
                    width: _p(48),
                    height: _p(48),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(_p(12)),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3CCB78), Color(0xFF138A48)]),
                      border: Border.all(color: const Color(0xFF0B5E33)),
                    ),
                    child: Icon(Icons.add_rounded, color: Colors.white, size: _p(42)),
                  ),
                ]),
              ),
              Image.asset('assets/ranking/$img.webp', width: _p(74), height: _p(76), fit: BoxFit.contain, filterQuality: FilterQuality.medium),
            ]),
          ),
        );
    final alto = MediaQuery.paddingOf(context).top;
    return Container(
      height: alto + _p(222),
      padding: EdgeInsets.only(top: alto, left: _p(48), right: _p(34)),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF14264E), Color(0xFF1E3B6E)]),
        border: Border(bottom: BorderSide(color: Color(0xFF2F5590), width: 1.6)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        GestureDetector(
          key: const Key('rk_avatar'),
          onTap: () => perfilPedido.value++,
          child: SizedBox(
            width: _p(222),
            height: _p(200),
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: _p(200),
                height: _p(200),
                padding: EdgeInsets.all(_p(16)),
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE08A), Color(0xFFC98A1E)])),
                child: ClipOval(child: ColoredBox(color: const Color(0xFF3F86B8), child: imagemAvatar(_eu?['avatar_img']))),
              ),
              if (nivel?['nivel'] is num)
                Positioned(
                  right: 0,
                  bottom: -_p(6),
                  child: CustomPaint(
                    painter: const _EscudoNivel(),
                    child: SizedBox(
                      width: _p(72),
                      height: _p(84),
                      child: Column(children: [SizedBox(height: _p(8)), Text('Nv', style: _tt(20, Colors.white)), Text('${nivel!['nivel']}', style: _tt(33, Colors.white).copyWith(height: 0.95))]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        const Spacer(),
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          pilula('rk_ts', 'moeda_ts', _saldo, () => abrirAba(6)),
          SizedBox(height: _p(20)),
          pilula('rk_tc', 'gema_tc', _eu?['moedas'], () => abrirAba(4)),
        ]),
      ]),
    );
  }

  Widget _barraXp() {
    final pct = (((_eu?['nivel'] as Map?)?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: _p(208),
        height: _p(28),
        margin: EdgeInsets.only(top: _p(22)),
        padding: EdgeInsets.all(_p(5)),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF0A1636), border: Border.all(color: const Color(0xFF2F5590), width: 1.2)),
        child: FractionallySizedBox(
          widthFactor: pct,
          heightFactor: 1,
          child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF55B8FF), Color(0xFF2B7FE0)]))),
        ),
      ),
    );
  }

  Widget _titulo() => CustomPaint(
        painter: const _Estrelas(),
        child: Padding(
          padding: EdgeInsets.only(top: _p(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Stack(children: [
              Text('RANKING', style: _tt(91.4, const Color(0xFF7A4A08), sombra: false).copyWith(height: 1.05, shadows: [Shadow(color: const Color(0xFF8A560E), offset: Offset(0, _p(6))), const Shadow(color: Color(0x66F2B84B), blurRadius: 14)])),
              ExcludeSemantics(
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.15, 0.5, 0.52, 0.9], colors: [Color(0xFFFFE9A6), Color(0xFFF7CF62), Color(0xFFEDB53F), Color(0xFFF6C95A)]).createShader(r),
                  child: Text('RANKING', key: const Key('rk_titulo'), style: _tt(91.4, Colors.white, sombra: false).copyWith(height: 1.05)),
                ),
              ),
            ]),
            SizedBox(width: _p(20)),
            _imgIcone('icone_trofeu', _p(88)),
          ]),
        ),
      );

  Widget _iconeJogo(String id, double t) => switch (id) {
        'trade' => Image.asset('assets/home3/nav_mercado.webp', height: t, fit: BoxFit.contain),
        'estudo' => _imgIcone('icone_livro', t),
        _ => Icon(Icons.account_balance_wallet_rounded, size: t, color: const Color(0xFFE9BE62)),
      };

  Widget _seletor() {
    final atual = _jogosMenu.firstWhere((j) => j.$1 == _jogo, orElse: () => _jogosMenu.first);
    return Center(
      child: PopupMenuButton<String>(
        key: const Key('rk_seletor'),
        onSelected: (j) => _trocar(jogo: j),
        color: const Color(0xFF1B3564),
        offset: Offset(0, _p(114)),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_p(26)), side: const BorderSide(color: _ouro, width: 1.5)),
        itemBuilder: (_) => [
          for (final j in _jogosMenu)
            PopupMenuItem(
              value: j.$1,
              height: 44,
              child: Row(children: [
                Expanded(child: Text(j.$2, style: _tt(44, j.$1 == _jogo ? _ouro : Colors.white))),
                SizedBox(width: _p(24)),
                _iconeJogo(j.$1, _p(46)),
              ]),
            ),
        ],
        child: Container(
          height: _p(110),
          padding: EdgeInsets.all(_p(7)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFC98A1E), Color(0xFFF2C458)]),
            boxShadow: const [BoxShadow(color: Color(0x55F2B84B), blurRadius: 8)],
          ),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: _p(42)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2C5290), Color(0xFF17305F)]),
              border: Border.all(color: const Color(0xFF4A78BC)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _iconeJogo(atual.$1, _p(60)),
              SizedBox(width: _p(20)),
              Text(atual.$2, style: _tt(60.4, Colors.white)),
              SizedBox(width: _p(20)),
              CustomPaint(size: Size(_p(28), _p(18)), painter: const _Seta(Color(0xFFBFD4F2))),
            ]),
          ),
        ),
      ),
    );
  }

  static const _corAba = Color(0xFF8FAFDB), _corAbaOn = Color(0xFF6B4508);

  Widget _metricasTrade() => Container(
        height: _p(72),
        padding: EdgeInsets.all(_p(7)),
        decoration: _capsula,
        child: Row(children: [
          for (final (i, m) in _metricasMenu.indexed) ...[
            if (i > 0) SizedBox(width: _p(14)),
            Expanded(
              flex: m.$1 == 'melhor' ? 253 : 236,
              child: GestureDetector(
                key: Key('rk_metrica_${m.$1}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _trocar(metrica: m.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: _p(8)),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    gradient: _metrica == m.$1 ? _douradoGrad : null,
                    color: _metrica == m.$1 ? null : const Color(0xFF182F5C),
                    border: Border.all(color: _metrica == m.$1 ? const Color(0xFFFFE9A6) : const Color(0xFF2C4A82)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (m.$1 == 'trofeus')
                        _imgIcone('icone_trofeu', _p(34))
                      else
                        Icon(m.$3, size: _p(36), color: m.$1 == 'retorno' ? _verde : m.$1 == 'pior' ? _verm : (_metrica == m.$1 ? const Color(0xFFFFF3C4) : _ouro)),
                      SizedBox(width: _p(8)),
                      Text(m.$2, style: _tt(30.7, _metrica == m.$1 ? _corAbaOn : _corAba, sombra: false)),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );

  /// Uma linha logo abaixo dos filtros: o que o ranking mede. Na Carteira, leva a etiqueta da temporada (dias que faltam até o fim do mês).
  Widget _linhaExplicacao() {
    final agora = DateTime.now();
    final faltam = DateTime(agora.year, agora.month + 1, 1).difference(DateTime(agora.year, agora.month, agora.day)).inDays;
    const cor = Color(0xFFEBCB86);
    return Padding(
      padding: EdgeInsets.only(top: _p(16), bottom: _p(8)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (_jogo == 'estudo') _imgIcone('icone_livro', _p(34)) else if (_jogo == 'trade' && _metrica == 'trofeus') _imgIcone('icone_trofeu', _p(34)) else Icon(_jogo == 'carteira' ? Icons.account_balance_wallet_rounded : Icons.auto_awesome_rounded, size: _p(34), color: _ouro),
        SizedBox(width: _p(10)),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(_explicacao(), key: const Key('rk_explicacao'), style: _tf(30.6, cor)))),
        if (_jogo == 'carteira')
          ConstrainedBox(constraints: BoxConstraints(maxWidth: _p(380)), child: FittedBox(fit: BoxFit.scaleDown, child: Container(
            key: const Key('rk_temporada'),
            margin: EdgeInsets.only(left: _p(16)),
            padding: EdgeInsets.symmetric(horizontal: _p(14), vertical: _p(7)),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(_p(8)), gradient: _douradoGrad),
            child: Text('TEMPORADA · falta${faltam == 1 ? '' : 'm'} $faltam dia${faltam == 1 ? '' : 's'}', style: _tt(23, _corAbaOn, sombra: false)),
          ))),
      ]),
    );
  }

  /// "Sua posição": cartão de destaque no topo da classificação.
  Widget _minhaPosicao(Map<String, dynamic> eu) {
    final v = eu['valor'];
    final dv = eu['divisao'] as Map?;
    final trof = _jogo == 'trade' && _metrica == 'trofeus';
    final neg = v is num && v < 0;
    final corValor = _jogo == 'carteira' || (_jogo == 'trade' && !trof) ? (neg ? _verm : _verde) : _ouro;
    final falta = eu['falta'];
    final sub = _jogo == 'carteira'
        ? [if (eu['dd'] is num) 'Queda máxima: ${(eu['dd'] as num).toStringAsFixed(1).replaceAll('.', ',')}%', if (eu['dias'] != null) 'Dias na temporada: ${eu['dias']}'].join('  •  ')
        : falta is num
            ? 'Faltam $falta pontos para subir de posição'
            : '';
    final ativo = '${eu['ativo'] ?? ''}', bonus = _bonusTxt(eu);
    Widget etiqueta(String t, bool verde) => Container(
          padding: EdgeInsets.symmetric(horizontal: _p(10), vertical: _p(5)),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(_p(8)), color: verde ? const Color(0x553DDC84) : const Color(0xFF2B4677)),
          child: Text(t, style: _tf(20, verde ? const Color(0xFF7BE8AC) : Colors.white)),
        );
    return Padding(
      key: const Key('rk_sua_posicao'),
      padding: EdgeInsets.only(top: _p(14), bottom: _p(38)),
      child: CustomPaint(
        painter: _Moldura(_u),
        child: Container(
          constraints: BoxConstraints(minHeight: _p(182)),
          padding: EdgeInsets.fromLTRB(_p(38), _p(18), _p(36), _p(18)),
          child: Row(children: [
            SizedBox(
              width: _p(118),
              height: _p(134),
              child: Stack(alignment: Alignment.topCenter, children: [
                _avatar(eu['avatar_img'], _p(112), _ouro, _p(5)),
                Positioned(
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: _p(14), vertical: _p(1)),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF7A5A22), border: Border.all(color: _ouro, width: 1.2)),
                    child: Text(eu['pos'] == null ? '—' : '#${eu['pos']}', style: _tt(26, Colors.white)),
                  ),
                ),
              ]),
            ),
            SizedBox(width: _p(26)),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('SUA POSIÇÃO', style: _tt(34.3, const Color(0xFFE9BE62))),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${eu['nome'] ?? ''}', style: _tt(51.6, Colors.white))),
                if (sub.isNotEmpty) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(sub, style: _tf(25, const Color(0xFF8FAFDB)))),
              ]),
            ),
            SizedBox(width: _p(14)),
            if (dv != null && trof) ...[
              Column(mainAxisSize: MainAxisSize.min, children: [
                Escudo.de(dv, tamanho: _p(92)),
                Text('${dv['nome']}', style: _tt(30, _corDivisao(dv['nome']))),
              ]),
              SizedBox(width: _p(26)),
            ],
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: _p(trof ? 260 : 480)),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(_valor(v), key: const Key('rk_meu_valor'), style: _tt(_jogo == 'estudo' ? 40 : 61, corValor)),
                  SizedBox(width: _p(12)),
                  if (trof || _jogo == 'estudo') _icone(t: _p(46)) else Icon(neg ? Icons.trending_down_rounded : Icons.trending_up_rounded, size: _p(56), color: corValor),
                ])),
                if (_jogo != 'trade' || trof || _metrica == 'retorno') _hoje(eu, tam: _p(27)),
                if (_jogo == 'trade' && !trof && (ativo.isNotEmpty || bonus.isNotEmpty))
                  Padding(
                    padding: EdgeInsets.only(top: _p(4)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (bonus.isNotEmpty) etiqueta('Bônus de linhas $bonus', false),
                        if (bonus.isNotEmpty && ativo.isNotEmpty) SizedBox(width: _p(10)),
                        if (ativo.isNotEmpty) etiqueta('Ativo: $ativo', true),
                      ]),
                    ),
                  ),
                if (_jogo == 'estudo' && falta is num && v is num)
                  Container(
                    width: _p(300),
                    height: _p(14),
                    margin: EdgeInsets.only(top: _p(8)),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF0A1636)),
                    child: FractionallySizedBox(widthFactor: (v / (v + falta)).clamp(0.0, 1.0).toDouble(), heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF45A5FF)))),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  static Color _corDivisao(Object? nome) => switch ('$nome') {
        'Diamante' || 'Lenda' => const Color(0xFF6CC8FF),
        'Platina' => const Color(0xFFB9C8E0),
        'Ouro' => _ouro,
        'Prata' => const Color(0xFFC9D2E6),
        _ => const Color(0xFFE08A4A),
      };

  /// 1284 -> "1.284"
  /// "BTC · bônus +12%" (o bônus das linhas da partida, quando o servidor sabe).
  String _bonusTxt(Map x) {
    final b = x['bonus'];
    return b is num && b != 0 ? '${b > 0 ? '+' : '-'}${b.abs().toStringAsFixed(b == b.roundToDouble() ? 0 : 1).replaceAll('.', ',')}%' : '';
  }

  String _ativoBonus(Map x) {
    final at = '${x['ativo'] ?? ''}', bn = _bonusTxt(x);
    return [if (at.isNotEmpty) at, if (bn.isNotEmpty) 'bônus $bn'].join(' · ');
  }

  Widget _hoje(Map x, {double tam = 12}) {
    final h = x['hoje'];
    if (h is! num || h == 0) return const SizedBox.shrink();
    final pct = _jogo == 'carteira' || (_jogo == 'trade' && _metrica == 'retorno');
    final txt = pct ? '${h.abs().toStringAsFixed(1).replaceAll('.', ',')}%' : _milhar(h.abs());
    return FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(h > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: tam + 2, color: h > 0 ? _verde : _verm),
      Text('${h > 0 ? '+' : '-'}$txt hoje', key: const Key('rk_hoje'), style: TextStyle(fontSize: tam, fontWeight: FontWeight.w800, color: h > 0 ? _verde : _verm)),
    ]));
  }

  String _milhar(num v) {
    final i = v.abs().round().toString();
    final b = StringBuffer(v < 0 ? '-' : '');
    for (var k = 0; k < i.length; k++) {
      if (k > 0 && (i.length - k) % 3 == 0) b.write('.');
      b.write(i[k]);
    }
    return b.toString();
  }

  BoxDecoration get _capsula => BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0xFF2C4A82), width: 1.2),
        color: const Color(0xFF0D1B3E),
      );

  static const _douradoGrad = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFDE86), Color(0xFFE3A93A)]);

  static const _bordaPainel = Color(0xFF2B4C86);

  Widget _classificacao(List<Map<String, dynamic>> linhas, int total) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_p(26)),
        border: Border.all(color: _bordaPainel, width: 1.6),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF14284F), Color(0xFF101F42)]),
      ),
      child: Column(children: [
        Container(
          height: _p(76),
          padding: EdgeInsets.symmetric(horizontal: _p(35)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(_p(24))),
            color: const Color(0xFF1C3664),
          ),
          child: Row(children: [
            Flexible(flex: 0, child: Text('CLASSIFICAÇÃO', style: _tt(34.2, const Color(0xFF8FB4EA)))),
            Expanded(child: Text('${_milhar(total)} jogador${total == 1 ? '' : 'es'}', textAlign: TextAlign.right, style: _tf(29.4, const Color(0xFF8FAFDB)))),
          ]),
        ),
        for (final x in linhas) _linha(x),
        SizedBox(height: _p(16)),
      ]),
    );
  }

  Widget _linha(Map<String, dynamic> x) {
    final eu = x['eu'] == true;
    final v = x['valor'];
    final dv = x['divisao'] as Map?;
    final pos = x['pos'];
    final trof = _jogo == 'trade' && _metrica == 'trofeus';
    final colorido = _jogo == 'carteira' || (_jogo == 'trade' && !trof);
    final cor = colorido && v is num ? (v < 0 ? _verm : _verde) : Colors.white;
    final sub = _jogo == 'trade' && !trof ? _ativoBonus(x) : '';
    final medalha = pos is num && pos >= 1 && pos <= 3 ? [const Color(0xFFFFC83A), const Color(0xFF8FAFDB), const Color(0xFFE08A4A)][pos.toInt() - 1] : null;
    return Container(
      height: _p(95),
      padding: EdgeInsets.symmetric(horizontal: _p(eu ? 32 : 35)),
      decoration: eu
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(_p(22)),
              border: Border.all(color: _ouro, width: 1.8),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2F609C), Color(0xFF264F86)]),
              boxShadow: const [BoxShadow(color: Color(0x66F2B84B), blurRadius: 8)])
          : const BoxDecoration(border: Border(top: BorderSide(color: _bordaPainel, width: 1.3))),
      child: Row(children: [
        SizedBox(
          width: _p(92),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: medalha != null ? Alignment.centerLeft : Alignment.center,
            child: medalha != null
                ? Row(children: [
                    Image.asset('assets/ranking/medalha_${(pos as num).toInt()}.webp', height: _p(64), errorBuilder: (_, __, ___) => Icon(Icons.military_tech_rounded, size: _p(50), color: medalha)),
                    SizedBox(width: _p(10)),
                    Text('$posº', style: _tt(36.3, medalha)),
                  ])
                : Text(pos == null ? '—' : '#$pos', style: _tt(34.3, Colors.white)),
          ),
        ),
        SizedBox(width: _p(16)),
        _avatar(x['avatar_img'], _p(60), eu ? _ouro : const Color(0xFF6FA8E0), _p(3)),
        SizedBox(width: _p(20)),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '${x['coroa'] == true ? '👑 ' : ''}${x['nome'] ?? ''}'),
              if (eu) const TextSpan(text: ' (Você)', style: TextStyle(color: Color(0xFFE9BE62))),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _tt(35.8, Colors.white),
          ),
        ),
        if (trof && dv != null) ...[
          Escudo.de(dv, tamanho: _p(56)),
          SizedBox(width: _p(8)),
          Text('${dv['nome']}', style: _tt(28, _corDivisao(dv['nome']))),
          SizedBox(width: _p(22)),
        ],
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_valor(v) + (_jogo == 'trade' && _metrica == 'top5' && x['n'] != null ? '/${x['n']}' : ''), style: _tt(35.8, cor)),
          if (sub.isNotEmpty) Text(sub, style: _tf(21.2, v is num && v < 0 ? const Color(0xFF8FAFDB) : const Color(0xFF7FC9A6))),
          if (eu && sub.isEmpty) _hoje(x, tam: _p(23)),
        ]),
        if (_jogo == 'carteira' && v is num) ...[
          SizedBox(width: _p(20)),
          CustomPaint(size: Size(_p(32), _p(24)), painter: _Seta(cor, sobe: v >= 0)),
        ] else if (!colorido) ...[
          SizedBox(width: _p(12)),
          _icone(t: _p(44)),
        ],
      ]),
    );
  }

  /// Classificação completa num painel com título e número de jogadores (sem pódio, como na arte).
  Widget _card(String texto) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF4B82D6), width: 2),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1B1470), Color(0xFF081E40)]),
          boxShadow: const [BoxShadow(color: Color(0x664B82D6), blurRadius: 12)],
        ),
        child: Text(texto, style: const TextStyle(fontSize: 12.8, height: 1.35, color: Color(0xFFD4E2F7))),
      );

  Widget _vazio(String texto) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x8C6CA3FF), width: 1.5)),
        child: Text(texto, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.8, color: Color(0xFFD4E2F7))),
      );

  Widget _imgIcone(String nome, double t) => Image.asset('assets/ranking/$nome.webp', height: t, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(nome == 'icone_livro' ? Icons.menu_book_rounded : Icons.emoji_events_rounded, size: t, color: _ouro));

  Widget _icone({double t = 15}) => _jogo == 'carteira'
      ? Icon(Icons.trending_up_rounded, size: t, color: const Color(0xFF6BFF8A))
      : _jogo == 'estudo'
          ? _imgIcone('icone_livro', t)
          : _jogo == 'trade' && _metrica == 'trofeus'
              ? _imgIcone('icone_trofeu', t)
      : _jogo == 'trade'
          ? Icon(
              switch (_metrica) {
                'lucro' => Icons.bar_chart_rounded,
                'retorno' => Icons.autorenew_rounded,
                'melhor' => Icons.workspace_premium_rounded,
                'pior' => Icons.arrow_circle_down_rounded,
                'trofeus' => Icons.emoji_events_rounded,
                _ => Icons.star_rounded,
              },
              size: t,
              color: _metrica == 'pior' ? const Color(0xFFFF5C7A) : _ouro)
          : _jogo == 'ticker'
              ? Icon(Icons.military_tech_rounded, size: t, color: _ouro)
              : _imgIcone('icone_trofeu', t);

  Widget _avatar(Object? img, double tam, Color cor, double aro) {
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF152845),
        boxShadow: [BoxShadow(color: cor, spreadRadius: aro), if (aro > 2) BoxShadow(color: cor, blurRadius: 14)],
      ),
      child: ClipOval(
        child: imagemAvatar(img),
      ),
    );
  }
}

/// Triângulo cheio (seletor e altas/baixas).
class _Seta extends CustomPainter {
  const _Seta(this.cor, {this.sobe = false});
  final Color cor;
  final bool sobe;
  @override
  void paint(Canvas c, Size t) {
    final p = Path();
    if (sobe) {
      p..moveTo(0, t.height)..lineTo(t.width / 2, 0)..lineTo(t.width, t.height);
    } else {
      p..moveTo(0, 0)..lineTo(t.width / 2, t.height)..lineTo(t.width, 0);
    }
    c.drawPath(p..close(), Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_Seta o) => o.cor != cor || o.sobe != sobe;
}

/// Escudinho dourado do nível, no canto do avatar.
class _EscudoNivel extends CustomPainter {
  const _EscudoNivel();
  @override
  void paint(Canvas c, Size t) {
    final w = t.width, h = t.height;
    final p = Path()
      ..moveTo(w / 2, 0)
      ..quadraticBezierTo(w * 0.72, h * 0.12, w, h * 0.1)
      ..lineTo(w, h * 0.58)
      ..quadraticBezierTo(w * 0.94, h * 0.82, w / 2, h)
      ..quadraticBezierTo(w * 0.06, h * 0.82, 0, h * 0.58)
      ..lineTo(0, h * 0.1)
      ..quadraticBezierTo(w * 0.28, h * 0.12, w / 2, 0)
      ..close();
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD9A542), Color(0xFF9A6716)]).createShader(Offset.zero & t));
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.06..color = const Color(0xFFFFDC84));
  }

  @override
  bool shouldRepaint(_EscudoNivel o) => false;
}

/// Estrelinhas em volta do título.
class _Estrelas extends CustomPainter {
  const _Estrelas();
  @override
  void paint(Canvas c, Size t) {
    // brilho dourado atrás do título
    final centro = Offset(t.width / 2, t.height * 0.4);
    c.drawRect(Rect.fromCenter(center: centro, width: t.width, height: t.width * 0.6), Paint()..shader = const RadialGradient(colors: [Color(0x40B8862E), Color(0x00B8862E)]).createShader(Rect.fromCenter(center: centro, width: t.width * 0.95, height: t.width * 0.6)));
    for (final (x, y, r) in const [(0.24, 1.6, 0.017), (0.2, 1.0, 0.007), (0.265, 1.95, 0.004), (0.755, 1.65, 0.017), (0.805, 1.05, 0.011), (0.84, 0.7, 0.005), (0.725, 2.0, 0.005), (0.65, -0.05, 0.005), (0.42, -0.2, 0.004)]) {
      final o = Offset(t.width * x, t.height * y), a = t.width * r, b = a * 0.18;
      final p = Path()..moveTo(o.dx, o.dy - a);
      for (var k = 1; k < 8; k++) {
        final ang = -math.pi / 2 + k * math.pi / 4, d = k.isEven ? a : b * 1.4;
        p.lineTo(o.dx + d * math.cos(ang), o.dy + d * math.sin(ang));
      }
      c.drawPath(p..close(), Paint()..color = const Color(0xFFFFDC84));
    }
  }

  @override
  bool shouldRepaint(_Estrelas o) => false;
}

/// Moldura fina de "Sua posição": linha dourada com os cantos chanfrados, filete azul por dentro e abas nos cantos e nas laterais.
class _Moldura extends CustomPainter {
  const _Moldura(this.u);
  final double u;
  Path _chanfro(Rect r, double k) => Path()
    ..moveTo(r.left + k, r.top)
    ..lineTo(r.right - k, r.top)
    ..lineTo(r.right - k, r.top + k * 0.4)
    ..lineTo(r.right - k * 0.4, r.top + k)
    ..lineTo(r.right, r.top + k)
    ..lineTo(r.right, r.bottom - k)
    ..lineTo(r.right - k * 0.4, r.bottom - k)
    ..lineTo(r.right - k, r.bottom - k * 0.4)
    ..lineTo(r.right - k, r.bottom)
    ..lineTo(r.left + k, r.bottom)
    ..lineTo(r.left + k, r.bottom - k * 0.4)
    ..lineTo(r.left + k * 0.4, r.bottom - k)
    ..lineTo(r.left, r.bottom - k)
    ..lineTo(r.left, r.top + k)
    ..lineTo(r.left + k * 0.4, r.top + k)
    ..lineTo(r.left + k, r.top + k * 0.4)
    ..close();

  @override
  void paint(Canvas c, Size t) {
    final r = Offset.zero & t, k = 24 * u;
    final fora = _chanfro(r, k);
    final ouro = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFD9982A), Color(0xFFF6C95A)]).createShader(r);
    Paint traco(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..shader = ouro;
    // abas de fora: cantos e laterais
    for (final sx in [1.0, -1.0]) {
      for (final sy in [1.0, -1.0]) {
        final x0 = sx > 0 ? r.left : r.right, y0 = sy > 0 ? r.top : r.bottom;
        c.drawPath(
            Path()
              ..moveTo(x0 + sx * 14 * u, y0 + sy * 8 * u)
              ..lineTo(x0 + sx * 22 * u, y0 - sy * 9 * u)
              ..lineTo(x0 + sx * 56 * u, y0 - sy * 9 * u)
              ..lineTo(x0 + sx * 66 * u, y0),
            traco(2.6 * u));
      }
      final x0 = sx > 0 ? r.left : r.right;
      c.drawPath(
          Path()
            ..moveTo(x0, r.top + 40 * u)
            ..lineTo(x0 - sx * 9 * u, r.top + 50 * u)
            ..lineTo(x0 - sx * 9 * u, r.bottom - 50 * u)
            ..lineTo(x0, r.bottom - 40 * u),
          traco(2.6 * u));
    }
    c.drawPath(fora, Paint()..color = const Color(0x99F2B84B)..style = PaintingStyle.stroke..strokeWidth = 9 * u..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u));
    c.drawPath(fora, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF284E86), Color(0xFF1A3462)]).createShader(r));
    // faixa mais escura do lado do valor
    c.save();
    c.clipPath(fora);
    c.drawPath(
        Path()
          ..moveTo(r.width * 0.5, 0)
          ..lineTo(r.right, 0)
          ..lineTo(r.right, r.bottom)
          ..lineTo(r.width * 0.445, r.bottom)
          ..close(),
        Paint()..color = const Color(0x660D1B3E));
    c.restore();
    c.drawPath(_chanfro(r.deflate(9 * u), k * 0.9), Paint()..style = PaintingStyle.stroke..strokeWidth = 2 * u..color = const Color(0xFF4A74B4));
    c.drawPath(fora, traco(6 * u));
  }

  @override
  bool shouldRepaint(_Moldura o) => o.u != u;
}

/// A liga do jogador por troféus (vitória online ~+30, derrota ~-20; ao entrar numa liga, não se cai mais dela).
/// Mostra os troféus, quanto falta para a próxima liga, as últimas partidas online, o caminho até Lenda e o botão para jogar.
class DivisoesTela extends StatelessWidget {
  const DivisoesTela({super.key, required this.t, required this.jogo, this.aoJogar});
  final Map<String, dynamic> t;
  final String jogo;

  /// Abre a partida online. Sem ele, o botão não aparece.
  final VoidCallback? aoJogar;

  static String _restante(num? seg) {
    final s = (seg ?? 0).toInt().clamp(0, 99999999);
    final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
    return d > 0 ? '${d}d ${h}h' : '${h}h ${m.toString().padLeft(2, '0')}min';
  }

  static Color _cor(Object? hex, [Color padrao = _ouro]) {
    final s = '${hex ?? ''}'.replaceFirst('#', '');
    final v = int.tryParse(s, radix: 16);
    return v == null || s.length != 6 ? padrao : Color(0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final divs = ((t['divisoes'] as List?) ?? const []).cast<Map>();
    final jg = ((t['jogos'] as Map?)?[jogo] as Map?) ?? const {};
    final dv = (jg['divisao'] as Map?) ?? const {};
    final nivel = (dv['nivel'] as num?)?.toInt() ?? 0;
    final tro = (jg['t'] as num?)?.toInt() ?? 0;
    final pct = ((dv['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final falta = (dv['falta'] as num?)?.toInt() ?? 0;
    final cor = _cor(dv['cor'], const Color(0xFFE0803A));
    final seg = (t['temporada'] as Map?)?['restante_s'] as num?;
    final ultimos = [for (final x in (jg['ultimos'] as List? ?? const [])) if (x is num) x.toInt()];
    final ultimaLiga = nivel + 1 >= divs.length || dv['prox'] == null;
    final vitorias = (falta / 30).ceil();
    final String dica;
    if (ultimaLiga) {
      dica = 'Você chegou à Lenda! Aqui não tem teto: cada vitória te leva mais alto no ranking.';
    } else if (vitorias <= 1) {
      dica = 'Mais 1 vitória online e você sobe para a ${(dv['prox'] as Map)['nome']}! 🚀';
    } else {
      dica = 'Faltam $falta 🏆 para a ${(dv['prox'] as Map)['nome']}: umas $vitorias vitórias online. Ao entrar numa liga, você não cai mais dela 🛡️.';
    }

    return Scaffold(
      backgroundColor: const Color(0xFF070B22),
      body: Stack(children: [
        Positioned.fill(
          child: Image.asset('assets/home2/fundo_touro_urso.webp', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xEE070B22), const Color(0xF20B1A44).withValues(alpha: 0.97)]),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
                _cabecalho(nivel, '${dv['nome'] ?? ''}', cor, seg),
                const SizedBox(height: 18),
                _cartaoVoce(tro, pct, falta, ultimaLiga ? null : '${(dv['prox'] as Map?)?['nome'] ?? ''}', dica),
                const SizedBox(height: 18),
                _ultimos(ultimos),
                const SizedBox(height: 18),
                const Text('SEU CAMINHO ATÉ LENDA', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _lila, letterSpacing: .5)),
                const SizedBox(height: 10),
                _caminho(divs, nivel, tro, pct),
                if (aoJogar != null) ...[
                  const SizedBox(height: 22),
                  _botaoJogar(),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _escudo(Color cor, Widget filho, {double w = 74, double h = 84, bool brilho = true}) => Container(
        width: w,
        height: h,
        decoration: ShapeDecoration(
          shape: const _FormaEscudo(),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, 0.25)!, Color.lerp(cor, Colors.black, 0.25)!]),
          shadows: brilho ? [BoxShadow(color: cor.withValues(alpha: 0.6), blurRadius: 14)] : null,
        ),
        alignment: Alignment.center,
        child: filho,
      );

  Widget _cabecalho(int nivel, String nome, Color cor, num? seg) {
    final ultimoDia = (seg ?? 999999) < 86400;
    return Row(children: [
      _escudo(cor, Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('LIGA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF2A1400))),
        Text('${nivel + 1}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26, height: 1, fontWeight: FontWeight.w900, color: Color(0xFF2A1400))),
      ])),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(nome, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white))),
          const Text('Partidas online valem troféus', style: TextStyle(fontSize: 12.5, color: _lila)),
          const SizedBox(height: 6),
          _Pulsa(
            ligado: ultimoDia,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ultimoDia ? const Color(0xFF3D0F1C) : const Color(0xFF2A1A00),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: ultimoDia ? const Color(0xFFFF4D6D) : _ouro),
              ),
              child: Text('⏳ Temporada termina em ${_restante(seg)}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ultimoDia ? const Color(0xFFFF8FA3) : const Color(0xFFFFD66B))),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _cartaoVoce(int tro, double pct, int falta, String? prox, String dica) => Stack(clipBehavior: Clip.none, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF14306E), Color(0xFF0B1A44)]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _ouro, width: 2),
            boxShadow: [BoxShadow(color: _ouro.withValues(alpha: 0.4), blurRadius: 18)],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('SEUS TROFÉUS', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFFFFD66B), letterSpacing: .6)),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: tro.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (_, v, __) => Text('🏆 ${_milhar(v.round())}', key: const Key('liga_trofeus'), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (_, v, __) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(children: [
                  Container(height: 18, color: const Color(0xFF22306A)),
                  FractionallySizedBox(
                    widthFactor: v,
                    child: Container(height: 18, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF7B4DFF), Color(0xFFFFC93C)]))),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 4),
            Text(prox == null ? 'Lenda: sem teto!' : 'Faltam ${_milhar(falta)} 🏆 para $prox',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _lila)),
            const SizedBox(height: 10),
            Text(dica, style: const TextStyle(fontSize: 13.5, height: 1.35, color: Colors.white, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              _etiqueta('Vitória: +30 🏆', const Color(0xFF0F3D2A), const Color(0xFF5CFFA8)),
              _etiqueta('Derrota: −20 🏆', const Color(0xFF3D0F1C), const Color(0xFFFF7A92)),
              _etiqueta('Adversário forte vale mais', const Color(0xFF2A1A00), const Color(0xFFFFD66B)),
            ]),
          ]),
        ),
        Positioned(
          right: -6,
          top: -26,
          child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _ouro, width: 2), boxShadow: [BoxShadow(color: _ouro.withValues(alpha: 0.5), blurRadius: 12)]),
            child: ClipOval(child: Image.asset('assets/home/mascote_principal.webp', width: 62, height: 62, fit: BoxFit.cover)),
          ),
        ),
      ]);

  static String _milhar(int n) {
    final s = n.abs().toString();
    final b = StringBuffer(n < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return b.toString();
  }

  static Widget _etiqueta(String t, Color fundo, Color cor) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: fundo, borderRadius: BorderRadius.circular(10)),
        child: Text(t, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: cor)),
      );

  Widget _ultimos(List<int> r) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(color: const Color(0xCC0E1438), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x554F8FFF))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ÚLTIMAS PARTIDAS ONLINE', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _lila, letterSpacing: .5)),
          const SizedBox(height: 8),
          if (r.isEmpty)
            const Text('Nenhuma ainda. Sua primeira vitória online já vale +30 🏆!', style: TextStyle(fontSize: 13, color: Colors.white))
          else ...[
            Row(children: [
              for (final (k, x) in r.reversed.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 300 + 90 * k),
                    curve: Curves.easeOutBack,
                    builder: (_, v, ch) => Transform.scale(scale: v, child: ch),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: x > 0 ? const Color(0xFF26D07C) : (x < 0 ? const Color(0xFFFF4D6D) : const Color(0xFF55608A)),
                      ),
                      alignment: Alignment.center,
                      child: FittedBox(
                          child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: Text(x > 0 ? '+$x' : (x == 0 ? '=' : '$x'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white)))),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 6),
            Text(_resumoUltimos(r), style: const TextStyle(fontSize: 12.5, color: _lila)),
          ],
        ]),
      );

  static String _resumoUltimos(List<int> r) {
    final v = r.where((x) => x > 0).length, d = r.where((x) => x < 0).length;
    var seq = 0;
    for (final x in r.reversed) {
      if (x > 0) {
        seq++;
      } else {
        break;
      }
    }
    final saldo = r.fold<int>(0, (a, x) => a + x);
    final base = 'Mais recente à esquerda · $v vitória${v == 1 ? '' : 's'}, $d derrota${d == 1 ? '' : 's'} · saldo ${saldo >= 0 ? '+' : ''}$saldo 🏆';
    return seq >= 2 ? '$base · 🔥 $seq seguidas!' : base;
  }

  /// Trilha da liga em pé, de baixo (Bronze) para cima (Lenda): cada degrau com os troféus para entrar e o prêmio da temporada.
  /// A linha fica dourada até onde você chegou, e o degrau atual mostra "VOCÊ" com a barra até o próximo.
  Widget _caminho(List<Map> divs, int nivel, int tro, double pct) {
    final linhas = <Widget>[];
    for (var i = divs.length - 1; i >= 0; i--) {
      final d = divs[i];
      final cor = _cor(d['cor']);
      final atual = i == nivel, feita = i < nivel;
      final ouro = i <= nivel;
      linhas.add(IntrinsicHeight(
        key: Key('trilha_$i'),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 56,
            child: Stack(alignment: Alignment.center, children: [
              // o trilho: em cima do escudo acende se você já passou daqui; embaixo acende se você chegou até aqui
              Column(children: [
                Expanded(child: Container(width: 6, color: i == divs.length - 1 ? Colors.transparent : (i < nivel ? _ouro : const Color(0x553D4F8A)))),
                Expanded(child: Container(width: 6, color: i == 0 ? Colors.transparent : (ouro ? _ouro : const Color(0x553D4F8A)))),
              ]),
              _escudo(
                  cor,
                  feita
                      ? const Icon(Icons.check_rounded, size: 20, color: Color(0xFF1A1030))
                      : (atual ? const Icon(Icons.star_rounded, size: 22, color: Color(0xFF1A1030)) : const Icon(Icons.lock_rounded, size: 17, color: Color(0xFF1A1030))),
                  w: atual ? 48 : 40,
                  h: atual ? 54 : 45,
                  brilho: atual),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Opacity(
                opacity: ouro ? 1 : 0.6,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                  decoration: BoxDecoration(
                    gradient: atual ? const LinearGradient(colors: [Color(0xFF14306E), Color(0xFF0B1A44)]) : null,
                    color: atual ? null : const Color(0xCC0E1438),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: atual ? _ouro : cor.withValues(alpha: .45), width: atual ? 2 : 1),
                    boxShadow: atual ? [BoxShadow(color: _ouro.withValues(alpha: .35), blurRadius: 14)] : null,
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${d['nome']}', style: TextStyle(fontFamily: 'Baloo2', fontSize: atual ? 20 : 17, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFF2A1A00), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x88FFD66B))),
                        child: Text('${d['premio']} TC', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFFFD66B))),
                      ),
                    ]),
                    Text(i == 0 ? 'Começo da trilha' : 'A partir de ${_milhar(((d['min'] as num?) ?? 0).toInt())} 🏆',
                        style: const TextStyle(fontSize: 11.5, color: _lila, fontWeight: FontWeight.w700)),
                    if (atual) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        Container(
                          key: const Key('trilha_voce'),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: _ouro, borderRadius: BorderRadius.circular(10)),
                          child: Text('VOCÊ · ${_milhar(tro)} 🏆', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFF2A1400))),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: const Color(0xFF22306A), valueColor: const AlwaysStoppedAnimation(_ouro)),
                          ),
                        ),
                      ]),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ));
    }
    return Column(children: [
      linhas.first,
      for (final l in linhas.skip(1)) l,
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text('O prêmio sai no fim da temporada, pela maior liga que você alcançou nela.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: _lila)),
      ),
    ]);
  }

  Widget _botaoJogar() => _Pulsa(
        ligado: true,
        leve: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: aoJogar,
            child: Ink(
              padding: const EdgeInsets.symmetric(vertical: 15),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD76A), Color(0xFFE09A1E)]),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: _ouro.withValues(alpha: 0.55), blurRadius: 18)],
              ),
              child: const Center(child: Text('⚔️ Jogar online e subir', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF2A1600)))),
            ),
          ),
        ),
      );
}

/// Contorno de escudo (topo reto com ombros, ponta embaixo).
class _FormaEscudo extends ShapeBorder {
  const _FormaEscudo();
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;
  @override
  Path getInnerPath(Rect r, {TextDirection? textDirection}) => getOuterPath(r);
  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) => Path()
    ..moveTo(r.left + r.width * .5, r.top)
    ..lineTo(r.right, r.top + r.height * .18)
    ..lineTo(r.left + r.width * .92, r.top + r.height * .70)
    ..lineTo(r.left + r.width * .5, r.bottom)
    ..lineTo(r.left + r.width * .08, r.top + r.height * .70)
    ..lineTo(r.left, r.top + r.height * .18)
    ..close();
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => this;
}

/// Pulso suave (relógio no último dia, botão de jogar).
class _Pulsa extends StatefulWidget {
  const _Pulsa({required this.child, required this.ligado, this.leve = false});
  final Widget child;
  final bool ligado, leve;
  @override
  State<_Pulsa> createState() => _PulsaState();
}

class _PulsaState extends State<_Pulsa> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (widget.ligado) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.ligado
      ? ScaleTransition(scale: Tween(begin: 1.0, end: widget.leve ? 1.025 : 1.06).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)), child: widget.child)
      : widget.child;
}

class Pulso2 extends StatefulWidget {
  const Pulso2({super.key, required this.child});
  final Widget child;

  @override
  State<Pulso2> createState() => _Pulso2State();
}

class _Pulso2State extends State<Pulso2> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (ctx, f) => Transform.scale(scale: 1 + 0.08 * _c.value, child: f), child: widget.child);
}
