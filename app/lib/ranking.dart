
import 'package:flutter/material.dart';

import 'perfil.dart' show imagemAvatar;

import 'animacoes.dart';
import 'aprender.dart' show FundoCidade;
import 'api.dart';
import 'escudo.dart';
import 'procurar.dart';

/// Central de rankings (aba Ranking): abas grandes TRADE, CARTEIRA e TICKER BATTLE.
/// No Trade: critérios Troféus, Lucro, Retorno, Melhor Trade, Pior Trade e Top 5, o card "Seu desempenho no Trade" e a classificação.
/// Ticker por troféus da temporada; Carteira pelo retorno da temporada. Geral ou Amigos em todos.
/// Troféus e números do Trade só mudam em partidas online.
class RankingTela extends StatefulWidget {
  const RankingTela({super.key, required this.api, this.unico});
  final Api api;

  /// Abre só um ranking, sem as abas e com o botão de voltar (o Torneio, que mora na tela inicial).
  final String? unico;

  @override
  State<RankingTela> createState() => _RankingTelaState();
}

/// Outras telas pedem um ranking específico (ex.: "Ver classificação" da Carteira abre a aba Ranking já na Carteira).
final rankingPedido = ValueNotifier<String?>(null);

const _ouro = Color(0xFFF2B84B);
const _lila = Color(0xFFB5C8E6);

class _RankingTelaState extends State<RankingTela> {
  String _jogo = 'trade';
  String _filtro = 'geral';
  String _periodo = 'geral';
  String _metrica = 'trofeus'; // Trade: troféus (a liga), retorno, melhor ou pior trade
  Map<String, dynamic>? _d, _t, _tor;
  bool _carregando = true;
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    if (widget.unico != null) _jogo = widget.unico!;
    final p = widget.unico != null ? null : rankingPedido.value;
    if (p != null) {
      _jogo = p;
      rankingPedido.value = null;
    }
    if (widget.unico == null) rankingPedido.addListener(_pedido);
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

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _falhou = false;
    });
    try {
      final rs = await Future.wait([
        widget.api.get(_jogo == 'desafio' ? '/desafio/ranking?filtro=$_filtro' : '/ranking/$_jogo/tela?filtro=${_jogo == 'carteira' ? 'geral' : _filtro}&periodo=$_periodo&metrica=${_jogo == 'ticker' ? 'vitorias' : _metrica}'),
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

  void _trocar({String? jogo, String? filtro, String? periodo, String? metrica}) {
    setState(() {
      _jogo = jogo ?? _jogo;
      _metrica = metrica ?? _metrica;
      _filtro = filtro ?? _filtro;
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const FundoCidade(),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x99090722), Color(0xB8090722), Color(0xE0090722)],
                stops: [0, 0.4, 1],
              ),
            ),
          ),
          Column(children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      children: [
                        if (widget.unico != null)
                          Row(children: [
                            IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                            const Text('Torneio de fim de semana', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
                          ]),
                        if (widget.unico == null) ...[
                          _titulo(),
                          const SizedBox(height: 10),
                          Entrada(ordem: 0, child: _seletor()),
                          const SizedBox(height: 8),
                        ],
                        if (_jogo == 'desafio') Entrada(ordem: 0, child: Image.asset('assets/ranking/desafio_titulo.webp', height: 150)),
                        if (_jogo == 'torneio') Entrada(ordem: 0, child: _torneio()),
                        if (_jogo == 'semana')
                          Entrada(
                            ordem: 0,
                            child: _card('Semana dos amigos: troféus ganhos nesta semana, nos dois jogos, entre você e seus amigos. Zera na segunda '
                                '(daqui a ${_d?['zera_em_dias'] ?? '—'} dias). O 1º da semana passada usa a coroa 👑 por 7 dias.'),
                          ),
                        if (_jogo != 'semana' && _jogo != 'carteira') _filtros(),
                        if (_jogo == 'trade') ...[
                          const SizedBox(height: 8),
                          Entrada(ordem: 1, child: _metricasTrade()),
                        ],
                        if (widget.unico == null) _linhaExplicacao(),
                        const SizedBox(height: 4),
                        if (!_carregando && eu != null && (eu['pos'] != null || eu['valor'] != null) && total > 0) _minhaPosicao(eu),
                        if (_carregando && _d == null)
                          const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: EsqueletoLista(linhas: 6, altura: 58))
                        else if (_falhou && _d == null)
                          _vazio('O ranking não carregou agora. Tente de novo em instantes.')
                        else if (total == 0) ...[
                          _vazio(_jogo == 'torneio'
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
                                                  : _filtro == 'amigos'
                                                      ? 'Nenhum amigo seu jogou o Ticker Battle online ainda. Desafie alguém!'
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

  Widget _titulo() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('RANKING', style: TextStyle(fontFamily: 'Baloo2', fontSize: 32, fontWeight: FontWeight.w900, color: Color(0xFFFFD76A), shadows: [Shadow(color: Color(0x99F2B84B), blurRadius: 14)])),
        const SizedBox(width: 8),
        const Icon(Icons.emoji_events_rounded, color: _ouro, size: 34, shadows: [Shadow(color: Color(0x99F2B84B), blurRadius: 12)]),
      ]);

  /// Moldura de imagem que estica só o miolo (os cantos ficam do tamanho certo).
  Widget _nove(String arq, Rect fatia, double escala, EdgeInsets pad, Widget filho) => Stack(children: [
        Positioned.fill(child: Image.asset('assets/ranking/$arq.webp', fit: BoxFit.fill, centerSlice: fatia, scale: escala, filterQuality: FilterQuality.medium)),
        Padding(padding: pad, child: filho),
      ]);

  Widget _seletor() {
    final atual = _jogosMenu.firstWhere((j) => j.$1 == _jogo, orElse: () => _jogosMenu.first);
    return Center(
      child: PopupMenuButton<String>(
        key: const Key('rk_seletor'),
        onSelected: (j) => _trocar(jogo: j),
        color: const Color(0xFF10224A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: _ouro, width: 1.4)),
        itemBuilder: (_) => [
          for (final j in _jogosMenu)
            PopupMenuItem(
              value: j.$1,
              child: Row(children: [
                Icon(j.$3, color: j.$1 == _jogo ? _ouro : const Color(0xFF9FC2FF), size: 22),
                const SizedBox(width: 10),
                Text(j.$2, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: j.$1 == _jogo ? _ouro : Colors.white)),
              ]),
            ),
        ],
        child: _nove(
          'pilula_seletor',
          const Rect.fromLTRB(110, 70, 690, 140),
          3.7,
          const EdgeInsets.symmetric(horizontal: 34, vertical: 11),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(atual.$3, color: _ouro, size: 30),
            const SizedBox(width: 10),
            Text(atual.$2, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(width: 6),
            const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 28),
          ]),
        ),
      ),
    );
  }

  Widget _metricasTrade() => Container(
        padding: const EdgeInsets.all(3),
        decoration: _capsula,
        child: Row(children: [
          for (final m in _metricasMenu)
            Expanded(
              child: GestureDetector(
                key: Key('rk_metrica_${m.$1}'),
                onTap: () => _trocar(metrica: m.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 36,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: _metrica == m.$1 ? _douradoGrad : null),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(m.$3, size: 16, color: _metrica == m.$1 ? const Color(0xFF4A3000) : _ouro),
                      const SizedBox(width: 3),
                      Text(m.$2, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _metrica == m.$1 ? const Color(0xFF4A3000) : const Color(0xFF8FB4F0))),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      );
  /// Uma linha logo abaixo dos filtros: o que o ranking mede. Na Carteira, leva a etiqueta da temporada (dias que faltam até o fim do mês).
  Widget _linhaExplicacao() {
    final agora = DateTime.now();
    final faltam = DateTime(agora.year, agora.month + 1, 1).difference(DateTime(agora.year, agora.month, agora.day)).inDays;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(mainAxisAlignment: _jogo == 'carteira' ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
        (_jogo == 'estudo' ? _imgIcone('icone_livro', 20) : _jogo == 'trade' && _metrica == 'trofeus' ? _imgIcone('icone_trofeu', 20) : Icon(_jogo == 'carteira' ? Icons.account_balance_wallet_rounded : _metrica == 'melhor' ? Icons.auto_awesome_rounded : _metrica == 'pior' ? Icons.trending_down_rounded : Icons.trending_up_rounded, size: 20, color: _ouro)),
        const SizedBox(width: 8),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(_explicacao(), key: const Key('rk_explicacao'), style: const TextStyle(fontSize: 14, color: Color(0xFFD4E2F7))))),
        if (_jogo == 'carteira')
          Container(
            key: const Key('rk_temporada'),
            margin: const EdgeInsets.only(left: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: _ouro), color: const Color(0x33F2B84B)),
            child: Text('TEMPORADA · faltam $faltam dia${faltam == 1 ? '' : 's'}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: _ouro)),
          ),
      ]),
    );
  }

  /// "Sua posição": cartão de destaque no topo da classificação.
  Widget _minhaPosicao(Map<String, dynamic> eu) {
    final v = eu['valor'];
    final dv = eu['divisao'] as Map?;
    final sub = _jogo == 'carteira'
        ? [if (eu['dd'] is num) 'Queda máxima: ${(eu['dd'] as num).toStringAsFixed(1).replaceAll('.', ',')}%', if (eu['dias'] != null) 'Dias na temporada: ${eu['dias']}'].join('  ·  ')
        : [if ('${eu['ativo'] ?? ''}'.isNotEmpty) 'Ativo: ${eu['ativo']}', if (_bonusTxt(eu).isNotEmpty) 'Bônus de linhas ${_bonusTxt(eu)}', if (eu['falta'] is num) 'Faltam ${eu['falta']} pontos para subir de posição'].join(' · ');
    final neg = v is num && v < 0;
    return Container(
      key: const Key('rk_sua_posicao'),
      margin: const EdgeInsets.only(top: 6, bottom: 10),
      child: _nove('moldura_posicao', const Rect.fromLTRB(110, 110, 1090, 234), 3.4, const EdgeInsets.fromLTRB(24, 16, 26, 16),
Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          _avatar(eu['avatar_img'], 54, _ouro, 2),
          Positioned(
            bottom: -6,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: const Color(0xFF3A2A08), border: Border.all(color: _ouro)),
                child: Text(eu['pos'] == null ? '—' : '#${eu['pos']}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: _ouro)),
              ),
            ),
          ),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const FittedBox(fit: BoxFit.scaleDown, child: Text('SUA POSIÇÃO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _ouro))),
            Text('${eu['nome'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
            if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: _lila)),
          ]),
        ),
        if (dv != null && _jogo == 'trade' && _metrica == 'trofeus')
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Escudo.de(dv, tamanho: 38),
              Text('${dv['nome']}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: _corDivisao(dv['nome']))),
            ]),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 120),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(_valor(v), key: const Key('rk_meu_valor'), style: TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: _jogo == 'carteira' || (_jogo == 'trade' && _metrica != 'trofeus') ? (neg ? _verm : _verde) : _ouro))),
            if (_jogo != 'trade' || _metrica == 'trofeus' || _metrica == 'retorno') _hoje(eu),
            if (_jogo == 'trade' && _metrica == 'trofeus') Row(mainAxisSize: MainAxisSize.min, children: [const Text('troféus ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _ouro)), _imgIcone('icone_trofeu', 16)]),
          ]),
        ),
      ]),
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
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0x886CA3FF), width: 1.4),
        color: const Color(0xCC0A1838),
      );

  static const _douradoGrad = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFE0A530)]);

  /// Geral | Amigos: cápsula centralizada, a opção escolhida em dourado.
  Widget _filtros() => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: _capsula,
            child: Row(children: [
              for (final (id, rot) in const [('geral', 'Geral'), ('amigos', 'Amigos')])
                Expanded(
                  child: GestureDetector(
                    key: Key('rk_filtro_$id'),
                    onTap: () => _trocar(filtro: id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: _filtro == id ? _douradoGrad : null),
                      child: Text(rot, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _filtro == id ? const Color(0xFF4A3000) : const Color(0xFF8FB4F0))),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );

  Widget _classificacao(List<Map<String, dynamic>> linhas, int total) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF2E5AB0), width: 1.5),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0132A5C), Color(0xF00A1838)]),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 10),
          child: Row(children: [
            const Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('CLASSIFICAÇÃO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF8FB4F0))))),
            const Spacer(),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('${_milhar(total)} jogador${total == 1 ? '' : 'es'}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: _lila)))),
          ]),
        ),
        for (final x in linhas) _linha(x),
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
    final medalha = pos is num && pos <= 3 ? [const Color(0xFFFFC83A), const Color(0xFFC9D2E6), const Color(0xFFE08A4A)][pos.toInt() - 1] : null;
    return Container(
      margin: eu ? const EdgeInsets.symmetric(horizontal: 4, vertical: 2) : null,
      padding: EdgeInsets.symmetric(horizontal: eu ? 8 : 12, vertical: 8),
      decoration: eu
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _ouro, width: 2),
              gradient: const LinearGradient(colors: [Color(0xAA2E6BE0), Color(0x552E6BE0)]),
              boxShadow: const [BoxShadow(color: Color(0x55F2B84B), blurRadius: 10)])
          : const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFF1B3A72), width: 1))),
      child: Row(children: [
        SizedBox(
          width: 48,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: medalha != null
              ? Row(children: [
                  Image.asset('assets/ranking/medalha_${(pos as num).toInt()}.webp', height: 28, errorBuilder: (_, __, ___) => Icon(Icons.military_tech_rounded, size: 22, color: medalha)),
                  const SizedBox(width: 2),
                  Text('$pos°', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: medalha)),
                ])
              : Text(pos == null ? '—' : '#$pos', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ),
        _avatar(x['avatar_img'], 38, eu ? _ouro : const Color(0xFF5C9DFF), 2),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${x['coroa'] == true ? '👑 ' : ''}${x['nome'] ?? ''}'),
                if (eu) const TextSpan(text: ' (Você)', style: TextStyle(color: _ouro)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Colors.white),
            ),
            if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 11.5, color: _lila)),
          ]),
        ),
        if (trof && dv != null) ...[
          Escudo.de(dv, tamanho: 26),
          const SizedBox(width: 3),
          Text('${dv['nome']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _corDivisao(dv['nome']))),
          const SizedBox(width: 8),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
              Text(_valor(v) + (_jogo == 'trade' && _metrica == 'top5' && x['n'] != null ? '/${x['n']}' : ''), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cor)),
              const SizedBox(width: 3),
              if (_jogo == 'carteira' && v is num) Icon(v < 0 ? Icons.arrow_drop_down_rounded : Icons.arrow_drop_up_rounded, size: 26, color: cor) else if (!colorido) _icone(t: 20),
              ]),
              if (eu) _hoje(x, tam: 11),
            ]),
          ),
        ),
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
