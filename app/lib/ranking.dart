
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/idioma.dart';
import 'idioma/pecas.dart';

import 'perfil.dart' show imagemAvatar;

import 'animacoes.dart';
import 'api.dart';
import 'cla/cla_api.dart';
import 'cla/cla_arte.dart' show BrasaoClan;
import 'cla/cla_busca.dart' show FichaCla;
import 'cla/cla_casa.dart' show escalaCla;
import 'cla/cla_pecas.dart' show RecadoCla;
import 'escudo.dart';
import 'perfil_jogador.dart' show TocarPerfil;
import 'procurar.dart';
import 'ranking_amigos.dart';
import 'recursos.dart';
import 'toque.dart';

/// Central de rankings (aba Ranking), um por vez: Trade (troféus, retorno, melhor e pior trade), Aprender e Clãs (lucro nas guerras).
/// Sempre geral: o ranking dos amigos fica na tela Amigos. Troféus e números do Trade só mudam em partidas online.
class RankingTela extends StatefulWidget {
  const RankingTela({super.key, required this.api, this.amigos = false, this.aoDesafiar, this.aoPerfil, this.aoConvidar});
  final Api api;

  /// Só você e seus amigos: é a aba Ranking da tela Amigos (sem o topo e o título, que são da aba Ranking do menu).
  final bool amigos;
  final void Function(Map)? aoDesafiar, aoPerfil; // na tela Amigos
  final VoidCallback? aoConvidar;
  bool get _doMenu => !amigos;

  @override
  State<RankingTela> createState() => _RankingTelaState();
}

/// Outras telas pedem um ranking específico (ex.: "Ver classificação" da Carteira abre a aba Ranking já na Carteira).
final rankingPedido = ValueNotifier<String?>(null);

const _ouro = Color(0xFFF7B334);

class _RankingTelaState extends State<RankingTela> {
  String _jogo = 'trade';
  String _periodo = 'geral';
  String _metrica = 'trofeus'; // Trade: troféus (a liga), retorno, melhor ou pior trade
  Map<String, dynamic>? _d, _t;
  bool _carregando = true, _leuLigas = false;
  bool _falhou = false;
  bool _todos = false; // a classificação mostra o top 10 até a pessoa pedir o resto

  /// Medidas: tudo é dado em pixels da arte aprovada (1125 de largura) e convertido para a largura do celular.
  double _u = 393 / 1125;
  double _p(num px) => px * _u;

  /// Letra dos títulos, nomes e números, como na arte.
  TextStyle _tt(double px, Color cor, {bool sombra = true}) => TextStyle(
      fontFamily: 'Lilita', fontWeight: FontWeight.w400, fontSize: _p(px), height: 1.15, color: cor, shadows: sombra ? const [Shadow(color: Color(0x88000820), offset: Offset(0, 1.2), blurRadius: 1.5)] : null);

  /// Letra fina (explicações e detalhes).
  TextStyle _tf(double px, Color cor) => TextStyle(fontSize: _p(px), height: 1.2, fontWeight: FontWeight.w500, color: cor);

  @override
  void initState() {
    super.initState();
    final p = widget._doMenu ? rankingPedido.value : null;
    if (p != null) {
      _jogo = p;
      rankingPedido.value = null;
    }
    if (widget._doMenu) {
      rankingPedido.addListener(_pedido);
    }
    _carregar();
  }

  @override
  void dispose() {
    rankingPedido.removeListener(_pedido);
    super.dispose();
  }

  void _pedido() {
    final p = rankingPedido.value;
    if (p == null) return;
    rankingPedido.value = null;
    _trocar(jogo: p);
  }

  String get _caminho => '/ranking/$_jogo/tela?filtro=${widget.amigos ? 'amigos' : 'geral'}&periodo=$_periodo&metrica=$_metrica';

  Future<void> _carregar() async {
    final caminho = _caminho, ligas = !_leuLigas;
    setState(() {
      _d ??= widget.api.lembrar(caminho);
      _t ??= widget.api.lembrar('/trofeus');
      _carregando = true;
      _falhou = false;
    });
    try {
      final rs = await Future.wait([
        widget.api.get(caminho),
        if (ligas) widget.api.get('/trofeus'),
      ]);
      if (!mounted || caminho != _caminho) return; // trocou de ranking antes de esta resposta chegar
      setState(() {
        _d = rs[0];
        if (rs.length > 1) (_t = rs[1], _leuLigas = true);
      });
    } catch (_) {
      if (mounted && caminho == _caminho) setState(() => _falhou = true);
    } finally {
      if (mounted && caminho == _caminho) setState(() => _carregando = false);
    }
  }

  void _trocar({String? jogo, String? periodo, String? metrica}) {
    setState(() {
      _jogo = jogo ?? _jogo;
      _metrica = metrica ?? _metrica;
      _periodo = periodo ?? _periodo;
      _todos = false;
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
    if (_jogo == 'clas') return '${v < 0 ? '-' : '+'} T\$ ${_milhar(v.abs())}';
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
    if (widget.amigos) return MediaQuery.withNoTextScaling(child: _entreAmigos(linhas, eu));
    _u = math.min(MediaQuery.sizeOf(context).width, 520) / 1125;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF122D75), Color(0xFF102669), Color(0xFF0F2260)])),
          ),
          Column(children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(_p(32), MediaQuery.paddingOf(context).top + _p(30), _p(32), _p(40)),
                      children: [
                        _titulo(),
                        SizedBox(height: _p(34)),
                        Entrada(ordem: 0, child: _seletor()),
                        SizedBox(height: _p(12)),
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
                        _linhaExplicacao(),
                        if (eu != null && (eu['pos'] != null || eu['valor'] != null) && total > 0) _minhaPosicao(eu),
                        if (_carregando && _d == null)
                          const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: EsqueletoLista(linhas: 6, altura: 58))
                        else if (_falhou && _d == null)
                          _vazio('O ranking não carregou agora. Tente de novo em instantes.')
                        else if (total == 0) ...[
                          _vazio(_jogo == 'semana'
                                  ? 'Adicione amigos para disputar a semana com eles.'
                                  : _jogo == 'estudo'
                                      ? 'Ninguém concluiu uma lição nova nesta semana ainda. Vá ao Aprender e seja o primeiro!'
                                      : _jogo == 'clas'
                                          ? 'Nenhuma guerra de clãs terminou ainda. O lucro de cada clã aparece aqui quando a próxima acabar.'
                                      : _jogo == 'carteira'
                                              ? 'Ainda não há participantes neste ranking. Ele mostra quem tem a carteira ativa há alguns pregões.'
                                              : (_metrica == 'retorno' ? 'O retorno médio aparece a partir de 3 partidas online. Jogue online para entrar!' : 'Ninguém tem partidas online com esse número ainda. Jogue online para entrar!')),
                          const SizedBox(height: 8),
                          if (_jogo == 'trade') FilledButton.icon(onPressed: () => procurarAdversario(context, widget.api), icon: const Icon(Icons.play_arrow_rounded), label: Text('Jogar ${_d?['nome'] ?? ''} online')),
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

  // ---- a aba Ranking da tela Amigos: pódio, quanto falta para passar o da frente, os outros e a sua posição
  Widget _entreAmigos(List<Map<String, dynamic>> linhas, Map<String, dynamic>? eu) {
    final u = escalaCla(MediaQuery.sizeOf(context).width);
    _u = u * 1189 / 1125;
    final resto = linhas.length > 3 ? linhas.sublist(3) : const <Map<String, dynamic>>[], esperando = _carregando && _d == null, caiu = _falhou && _d == null;
    return Column(children: [
      Expanded(
        child: RefreshIndicator(
          onRefresh: _carregar,
          child: ListView(
            padding: EdgeInsets.only(bottom: 10 * u),
            children: [
              SizedBox(height: 22 * u),
              Center(child: SizedBox(width: 1077 * u, child: _seletor())),
              if (_jogo == 'trade') ...[SizedBox(height: 26 * u), Center(child: SizedBox(width: 1077 * u, child: _metricasTrade()))],
              if (caiu)
                RecadoCla(u: u, texto: 'O ranking não carregou agora.', aoTentar: _carregar)
              else if (esperando)
                RecadoCla(u: u)
              else ...[
                Center(child: PodioAmigos(u: u, linhas: linhas.take(3).toList(), valor: _valorAmigo, aoTocar: _abrirAmigo, aoConvidar: widget.aoConvidar)),
                FaixaFalta(u: u, texto: _fraseFalta(linhas, eu), seta: ((eu?['pos'] as num?) ?? 0) > 1),
                SizedBox(height: 28 * u),
                for (final x in resto)
                  Center(
                    child: SizedBox(
                      width: 1077 * u,
                      child: CartaoRanking(u: u, x: x, valor: _valorAmigo(x), aoTocar: () => _abrirAmigo(x), aoDesafiar: x['h'] == null || widget.aoDesafiar == null ? null : () => widget.aoDesafiar!(x)),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      if (eu != null) RodapePosicao(u: u, eu: eu, valor: _valorAmigo(eu), hoje: _hojeAmigo(eu)),
    ]);
  }

  void _abrirAmigo(Map x) {
    if (x['eu'] != true && x['h'] != null) widget.aoPerfil?.call(x);
  }

  ValorRanking _valorAmigo(Map x) {
    final v = x['valor'], neg = v is num && v < 0;
    if (_jogo == 'estudo') return (texto: v is num ? _milhar(v) : '—', icone: (t) => _imgIcone('icone_livro', t), cor: null);
    if (_jogo == 'trade' && _metrica == 'trofeus') return (texto: _valor(v), icone: (t) => _imgIcone('icone_trofeu', t), cor: null);
    final cor = v is! num ? null : (neg ? _verm : _verde);
    return (texto: _valor(v), icone: (t) => v is! num ? const SizedBox.shrink() : Icon(neg ? Icons.trending_down_rounded : Icons.trending_up_rounded, size: t, color: cor), cor: cor);
  }

  ({String texto, bool sobe})? _hojeAmigo(Map x) {
    final h = x['hoje'];
    if (h is! num || h == 0) return null;
    final pct = _jogo == 'carteira' || (_jogo == 'trade' && _metrica == 'retorno');
    return (texto: '${h > 0 ? '+' : '-'}${pct ? '${h.abs().toStringAsFixed(1).replaceAll('.', ',')}%' : _milhar(h.abs())} HOJE', sobe: h > 0);
  }

  String _fraseFalta(List<Map<String, dynamic>> linhas, Map<String, dynamic>? eu) {
    final i = linhas.indexWhere((x) => x['eu'] == true);
    if (linhas.length < 2 && i >= 0) return 'CHAME AMIGOS PARA DISPUTAR COM VOCÊ';
    if (i < 0) {
      return switch (_jogo) { 'estudo' => 'FAÇA UMA LIÇÃO PARA ENTRAR NA DISPUTA', 'carteira' => 'INVISTA NA CARTEIRA PARA ENTRAR NA DISPUTA', _ => 'JOGUE ONLINE PARA ENTRAR NA DISPUTA' };
    }
    if (i == 0) return 'VOCÊ ESTÁ NA FRENTE DOS SEUS AMIGOS!';
    final outro = linhas[i - 1], nome = '${outro['nome']}'.toUpperCase(), a = outro['valor'], b = linhas[i]['valor'];
    if (a is! num || b is! num) return '$nome ESTÁ LOGO À SUA FRENTE';
    if (_jogo == 'estudo' || (_jogo == 'trade' && _metrica == 'trofeus')) {
      final f = math.max(1, (a - b).round()), t = _jogo == 'estudo' ? 'PONTO' : 'TROFÉU';
      return f == 1 ? 'FALTA 1 $t PARA PASSAR $nome' : 'FALTAM ${_milhar(f)} ${t}S PARA PASSAR $nome';
    }
    return '$nome ESTÁ LOGO À FRENTE: ${_valor(a)}';
  }

  String _explicacao() => switch (_jogo) {
        'carteira' => 'Retorno da carteira virtual nesta temporada',
        'semana' => 'Saldo de troféus nesta semana',
        'clas' => 'Lucro somado de cada clã em todas as guerras já encerradas',
        'estudo' => 'Pontos por lição nova concluída nesta semana (refazer não conta). Zera toda segunda',
        _ => switch (_metrica) {
            'trofeus' => 'Troféus ganhos nesta temporada em partidas online',
            'lucro' => 'Lucro somado (T\$) nas partidas online',
            'retorno' => 'Retorno médio por partida online (mín. 3 partidas)',
            'melhor' => 'O maior retorno numa partida online',
            'pior' => 'A pior partida online: quem perde menos fica na frente',
            _ => 'Vitórias nas suas últimas 5 partidas online',
          },
      };

  // ---- abas e filtros
  // ---- seletor de ranking (um por vez) e métricas do Trade, como na arte
  static const _jogosMenu = [
    ('trade', 'Trade', Icons.bar_chart_rounded),
    ('estudo', 'Aprender', Icons.menu_book_rounded),
    if (carteiraLigada) ('carteira', 'Carteira', Icons.account_balance_wallet_rounded),
    ('clas', 'Clãs', Icons.shield_rounded), // não entra na aba Ranking da tela Amigos
  ];
  static const _metricasMenu = [
    ('trofeus', 'Troféus', Icons.emoji_events_rounded),
    ('retorno', 'Retorno', Icons.trending_up_rounded),
    ('melhor', 'Melhor trade', Icons.star_rounded),
    ('pior', 'Pior trade', Icons.trending_down_rounded),
  ];
  static const _verde = Color(0xFF3DDC84), _verm = Color(0xFFFF5C7A);

  Widget _titulo() => CustomPaint(
        painter: const _Estrelas(),
        child: Padding(
          padding: EdgeInsets.only(top: _p(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Stack(children: [
              Text('RANKING', style: _tt(91.4, const Color(0xFF955A08), sombra: false).copyWith(height: 1.05, shadows: [Shadow(color: const Color(0xFFAC690D), offset: Offset(0, _p(6))), const Shadow(color: Color(0x66F7B334), blurRadius: 14)])),
              ExcludeSemantics(
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.15, 0.5, 0.52, 0.9], colors: [Color(0xFFFFE79E), Color(0xFFFAC943), Color(0xFFF3B32C), Color(0xFFF9C33E)]).createShader(r),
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
        'clas' => Icon(Icons.shield_rounded, size: t, color: const Color(0xFF6CC8FF)),
        _ => Icon(Icons.account_balance_wallet_rounded, size: t, color: const Color(0xFFF1BA45)),
      };

  Widget _seletor() {
    final atual = _jogosMenu.firstWhere((j) => j.$1 == _jogo, orElse: () => _jogosMenu.first);
    return Center(
      child: PopupMenuButton<String>(
        key: const Key('rk_seletor'),
        onSelected: (j) => _trocar(jogo: j),
        color: const Color(0xFF1D4090),
        offset: Offset(0, _p(114)),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_p(26)), side: const BorderSide(color: _ouro, width: 1.5)),
        itemBuilder: (_) => [
          for (final j in _jogosMenu)
            if (j.$1 != 'clas' || !widget.amigos)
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
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD663), Color(0xFFDC9316), Color(0xFFF7BF3D)]),
            boxShadow: const [BoxShadow(color: Color(0x55F7B334), blurRadius: 8)],
          ),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: _p(42)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF274EA1), Color(0xFF193C8D)]),
              border: Border.all(color: const Color(0xFF4976BC)),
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

  static const _corAba = Color(0xFF8FAFDB), _corAbaOn = Color(0xFF7D5008);

  Widget _metricasTrade() => Container(
        height: _p(98),
        padding: EdgeInsets.all(_p(8)),
        decoration: _capsula,
        child: Row(children: [
          for (final (i, m) in _metricasMenu.indexed) ...[
            if (i > 0) SizedBox(width: _p(10)),
            Expanded(
              flex: m.$1 == 'melhor' ? 253 : 236,
              child: Toque(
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
                    color: _metrica == m.$1 ? null : const Color(0xFF1B3C8B),
                    border: Border.all(color: _metrica == m.$1 ? const Color(0xFFFFE79E) : const Color(0xFF2B4E9F)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (m.$1 == 'trofeus')
                        _imgIcone('icone_trofeu', _p(42))
                      else
                        Icon(m.$3, size: _p(44), color: m.$1 == 'retorno' ? _verde : m.$1 == 'pior' ? _verm : (_metrica == m.$1 ? const Color(0xFFFFF3C4) : _ouro)),
                      SizedBox(width: _p(8)),
                      Text(m.$2, style: _tt(39, _metrica == m.$1 ? _corAbaOn : _corAba, sombra: false)),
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
    const cor = Color(0xFFF0C569);
    return Padding(
      padding: EdgeInsets.only(top: _p(16), bottom: _p(8)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (_jogo == 'estudo') _imgIcone('icone_livro', _p(34)) else if (_jogo == 'trade' && _metrica == 'trofeus') _imgIcone('icone_trofeu', _p(34)) else Icon(_jogo == 'clas' ? Icons.shield_rounded : _jogo == 'carteira' ? Icons.account_balance_wallet_rounded : Icons.auto_awesome_rounded, size: _p(34), color: _ouro),
        SizedBox(width: _p(10)),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(_explicacao(), key: const Key('rk_explicacao'), style: _tf(36, cor)))),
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
    final cla = _jogo == 'clas';
    final corValor = cla || _jogo == 'carteira' || (_jogo == 'trade' && !trof) ? (neg ? _verm : _verde) : _ouro;
    final falta = eu['falta'];
    final sub = _jogo == 'carteira'
        ? [if (eu['dd'] is num) 'Queda máxima: ${(eu['dd'] as num).toStringAsFixed(1).replaceAll('.', ',')}%', if (eu['dias'] != null) 'Dias na temporada: ${eu['dias']}'].join('  •  ')
        : cla
            ? _guerras(eu)
        : falta is num
            ? 'Faltam $falta pontos para subir de posição'
            : '';
    final ativo = '${eu['ativo'] ?? ''}', bonus = _bonusTxt(eu);
    Widget etiqueta(String t, bool verde) => Container(
          padding: EdgeInsets.symmetric(horizontal: _p(10), vertical: _p(5)),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(_p(8)), color: verde ? const Color(0x553DDC84) : const Color(0xFF2E4E9A)),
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
                cla ? BrasaoClan(brasao: eu['brasao'] as String?, tamanho: _p(96)) : _avatar(eu['avatar_img'], _p(112), _ouro, _p(5)),
                Positioned(
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: _p(14), vertical: _p(1)),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF986D22), border: Border.all(color: _ouro, width: 1.2)),
                    child: Text(eu['pos'] == null ? '—' : '#${eu['pos']}', style: _tt(26, Colors.white)),
                  ),
                ),
              ]),
            ),
            SizedBox(width: _p(26)),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cla ? 'SEU CLÃ' : 'SUA POSIÇÃO', style: _tt(34.3, const Color(0xFFF1BA45))),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${eu['nome'] ?? ''}', style: _tt(51.6, Colors.white))),
                if (sub.isNotEmpty) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(sub, style: _tf(25, const Color(0xFF8FAFDB)))),
              ]),
            ),
            SizedBox(width: _p(14)),
            if (dv != null && trof) ...[
              Escudo.de(dv, tamanho: _p(116)),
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
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF0F296F)),
                    child: FractionallySizedBox(widthFactor: (v / (v + falta)).clamp(0.0, 1.0).toDouble(), heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF45A5FF)))),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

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
        border: Border.all(color: const Color(0xFF2B4E9F), width: 1.2),
        color: const Color(0xFF122D75),
      );

  static const _douradoGrad = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD35D), Color(0xFFEDAA29)]);

  static const _bordaPainel = Color(0xFF294DA0);

  Widget _classificacao(List<Map<String, dynamic>> linhas, int total) {
    final vistas = _todos ? linhas : linhas.take(10).toList();
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_p(26)),
        border: Border.all(color: _bordaPainel, width: 1.6),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF183883), Color(0xFF153179)]),
      ),
      child: Column(children: [
        Container(
          height: _p(92),
          padding: EdgeInsets.symmetric(horizontal: _p(35)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(_p(24))),
            color: const Color(0xFF1E4190),
          ),
          child: Row(children: [
            Flexible(flex: 0, child: Text(linhas.length > 10 && !_todos ? 'TOP 10' : 'CLASSIFICAÇÃO', style: _tt(43, const Color(0xFF8FB4EA)))),
            Expanded(child: Text(_jogo == 'clas' ? '${_milhar(total)} clã${total == 1 ? '' : 's'}' : '${_milhar(total)} jogador${total == 1 ? '' : 'es'}', textAlign: TextAlign.right, style: _tf(36, const Color(0xFF8FAFDB)))),
          ]),
        ),
        for (final x in vistas) _linha(x),
        if (linhas.length > 10) _maisOuMenos(linhas.length) else SizedBox(height: _p(16)),
      ]),
    );
  }

  Widget _maisOuMenos(int n) => Semantics(
        button: true,
        child: Toque(
          key: const Key('rk_todos'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _todos = !_todos),
          child: Container(
            height: _p(128),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: _bordaPainel, width: 1.3))),
            child: Center(
              child: Container(
                height: _p(88),
                padding: EdgeInsets.symmetric(horizontal: _p(44)),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF1B3C8B), border: Border.all(color: _ouro, width: 1.6)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(_todos ? 'VER SÓ O TOP 10' : 'VER TODOS ($n)', style: _tt(41, _ouro, sombra: false)),
                  SizedBox(width: _p(10)),
                  Icon(_todos ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: _p(56), color: _ouro),
                ]),
              ),
            ),
          ),
        ),
      );

  /// Uma pessoa: posição, rosto, nome, brasão da liga (sem escrever o nome dela) e o valor. Tudo grande, para ler de longe.
  Widget _linha(Map<String, dynamic> x) {
    final eu = x['eu'] == true;
    final v = x['valor'];
    final dv = x['divisao'] as Map?;
    final pos = x['pos'];
    final trof = _jogo == 'trade' && _metrica == 'trofeus';
    final cla = _jogo == 'clas';
    final colorido = cla || _jogo == 'carteira' || (_jogo == 'trade' && !trof);
    final cor = colorido && v is num ? (v < 0 ? _verm : _verde) : Colors.white;
    final sub = cla ? _guerras(x) : _jogo == 'trade' && !trof ? _ativoBonus(x) : '';
    final medalha = pos is num && pos >= 1 && pos <= 3;
    final cartao = Container(
      height: _p(150),
      padding: EdgeInsets.symmetric(horizontal: _p(eu ? 25 : 28)),
      decoration: eu
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(_p(22)),
              border: Border.all(color: _ouro, width: 1.8),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2957A3), Color(0xFF224CA0)]),
              boxShadow: const [BoxShadow(color: Color(0x66F7B334), blurRadius: 8)])
          : const BoxDecoration(border: Border(top: BorderSide(color: _bordaPainel, width: 1.3))),
      child: Row(children: [
        SizedBox(
          width: _p(104),
          child: Center(
            child: medalha
                ? Semantics(label: '$posº', child: Image.asset('assets/ranking/medalha_${pos.toInt()}.webp', height: _p(112), filterQuality: FilterQuality.medium))
                : FittedBox(fit: BoxFit.scaleDown, child: Text(pos == null ? '—' : '#$pos', style: _tt(47, Colors.white))),
          ),
        ),
        SizedBox(width: _p(20)),
        if (cla) SizedBox(width: _p(104), child: Center(child: BrasaoClan(brasao: x['brasao'] as String?, tamanho: _p(96)))) else TocarPerfil(api: widget.api, h: eu ? null : x['h'], child: _avatar(x['avatar_img'], _p(104), eu ? _ouro : const Color(0xFF6FA8E0), _p(4))),
        SizedBox(width: _p(26)),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['coroa'] == true ? '👑 ' : ''}${x['nome'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: _tt(48, eu ? const Color(0xFFFFDE91) : Colors.white)),
            if (sub.isNotEmpty)
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _tf(32, v is num && v < 0 ? const Color(0xFF8FAFDB) : const Color(0xFF7FC9A6))),
          ]),
        ),
        SizedBox(width: _p(16)),
        if (trof && dv != null) ...[Escudo.de(dv, tamanho: _p(96)), SizedBox(width: _p(20))],
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_valor(v) + (_jogo == 'trade' && _metrica == 'top5' && x['n'] != null ? '/${x['n']}' : ''), style: _tt(50, cor)),
          if (eu && sub.isEmpty) _hoje(x, tam: _p(32)),
        ]),
        if (colorido && _jogo != 'trade' && v is num) ...[
          SizedBox(width: _p(20)),
          CustomPaint(size: Size(_p(40), _p(30)), painter: _Seta(cor, sobe: v >= 0)),
        ] else if (!colorido) ...[
          SizedBox(width: _p(14)),
          _icone(t: _p(58)),
        ],
      ]),
    );
    if (!cla) return cartao;
    return Semantics(button: true, child: Toque(key: Key('rk_cla_${x['id']}'), behavior: HitTestBehavior.opaque, onTap: () => _abrirCla(x), child: cartao));
  }

  String _guerras(Map x) {
    final g = (x['guerras'] as num?)?.toInt() ?? 0, w = (x['vitorias'] as num?)?.toInt() ?? 0;
    if (g == 0) return 'Ainda não lutou numa guerra';
    return [g == 1 ? '1 guerra' : '$g guerras', if (w > 0) w == 1 ? '1 vitória' : '$w vitórias'].map(tr).join(' · ');
  }

  /// A ficha do clã. Quem ainda não tem clã pode entrar por ela.
  Future<void> _abrirCla(Map<String, dynamic> x) async {
    final r = await showDialog<String>(context: context, builder: (_) => FichaCla(api: ClaApi(widget.api), clan: x, membro: _d?['eu'] != null));
    if (r == 'entrou' && mounted) _carregar();
  }

  /// Classificação completa num painel com título e número de jogadores (sem pódio, como na arte).
  Widget _card(String texto) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF4B82D6), width: 2),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF142697), Color(0xFF0D2E77)]),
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
          : _imgIcone('icone_trofeu', t);

  Widget _avatar(Object? img, double tam, Color cor, double aro) {
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1D3B7B),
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

/// Estrelinhas em volta do título.
class _Estrelas extends CustomPainter {
  const _Estrelas();
  @override
  void paint(Canvas c, Size t) {
    // brilho dourado atrás do título
    final centro = Offset(t.width / 2, t.height * 0.4);
    c.drawRect(Rect.fromCenter(center: centro, width: t.width, height: t.width * 0.6), Paint()..shader = const RadialGradient(colors: [Color(0x40D19224), Color(0x00D19224)]).createShader(Rect.fromCenter(center: centro, width: t.width * 0.95, height: t.width * 0.6)));
    for (final (x, y, r) in const [(0.24, 1.6, 0.017), (0.2, 1.0, 0.007), (0.265, 1.95, 0.004), (0.755, 1.65, 0.017), (0.805, 1.05, 0.011), (0.84, 0.7, 0.005), (0.725, 2.0, 0.005), (0.65, -0.05, 0.005), (0.42, -0.2, 0.004)]) {
      final o = Offset(t.width * x, t.height * y), a = t.width * r, b = a * 0.18;
      final p = Path()..moveTo(o.dx, o.dy - a);
      for (var k = 1; k < 8; k++) {
        final ang = -math.pi / 2 + k * math.pi / 4, d = k.isEven ? a : b * 1.4;
        p.lineTo(o.dx + d * math.cos(ang), o.dy + d * math.sin(ang));
      }
      c.drawPath(p..close(), Paint()..color = const Color(0xFFFFD05B));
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
    final ouro = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD663), Color(0xFFE69C1E), Color(0xFFF9C33E)]).createShader(r);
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
    c.drawPath(fora, Paint()..color = const Color(0x99F7B334)..style = PaintingStyle.stroke..strokeWidth = 9 * u..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u));
    c.drawPath(fora, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF254CA0), Color(0xFF1C3F8F)]).createShader(r));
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
    c.drawPath(_chanfro(r.deflate(9 * u), k * 0.9), Paint()..style = PaintingStyle.stroke..strokeWidth = 2 * u..color = const Color(0xFF4870B4));
    c.drawPath(fora, traco(6 * u));
  }

  @override
  bool shouldRepaint(_Moldura o) => o.u != u;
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
