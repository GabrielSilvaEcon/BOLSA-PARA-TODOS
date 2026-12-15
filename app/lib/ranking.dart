import 'como_funciona.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import 'perfil.dart' show imagemAvatar;

import 'animacoes.dart';
import 'aprender.dart' show FundoCidade;
import 'api.dart';
import 'escudo.dart';
import 'procurar.dart';

/// Central de rankings (aba Ranking): abas grandes TRADE, CARTEIRA e TICKER BATTLE.
/// No Trade: critérios Troféus, Lucro, Retorno, Melhor Trade, Pior Trade e Top 5, o card "Seu desempenho no Trade" e a classificação.
/// Ticker por troféus da temporada; Carteira pelo retorno (geral, mês, semana ou risco). Geral ou Amigos em todos.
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
  String _metrica = 'lucro'; // troféus não fazem ranking: são da liga (divisões)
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
        widget.api.get(_jogo == 'desafio' ? '/desafio/ranking?filtro=$_filtro' : '/ranking/$_jogo/tela?filtro=$_filtro&periodo=$_periodo&metrica=${_jogo == 'ticker' ? 'vitorias' : _metrica}'),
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
        _ => _pct(v),
      };
    }
    if (_jogo == 'carteira') {
      if (_periodo == 'risco') return v.toStringAsFixed(2).replaceAll('.', ',');
      return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2).replaceAll('.', ',')}%';
    }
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
    final euFora = eu != null && (eu['pos'] == null || (eu['pos'] as num) > linhas.length);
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
                          Entrada(ordem: 0, child: _abas()),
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
                        if (_jogo == 'trade') ...[
                          Entrada(ordem: 1, child: _temporadaOrdem()),
                          const SizedBox(height: 8),
                        ],
                        if (_jogo != 'semana') _filtros(),
                        const SizedBox(height: 8),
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
                          if (_jogo == 'trade') ...[
                            _tabelaTrade(linhas),
                            if (euFora) ...[
                              _sec('Sua posição', null),
                              _linhaTrade(eu),
                            ],
                          ] else ...[
                            _classificacao(linhas, total),
                            if (euFora) ...[
                              _sec('Sua posição', null),
                              _lista([eu]),
                            ],
                          ],
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFF2E6BE0), width: 1.4),
                              color: const Color(0xE60A1838),
                            ),
                            child: Row(children: [
                              Icon(_jogo == 'carteira' ? Icons.info_rounded : Icons.schedule_rounded, size: 20, color: const Color(0xFF9FC2FF)),
                              const SizedBox(width: 10),
                              Expanded(child: Text('${_explicacao()} · ${_d?['rotulo'] ?? 'Atualizado'} às ${_d?['hora'] ?? '--:--'}', style: const TextStyle(fontSize: 11.5, color: Color(0xFFD4E2F7)))),
                              const SizedBox(width: 6),
                              const Icon(Icons.bar_chart_rounded, size: 22, color: Color(0xFF3FA2FF)),
                            ]),
                          ),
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
        'carteira' => switch (_periodo) {
            'risco' => 'Retorno por unidade de risco (Sharpe) desde o início',
            'mes' => 'Retorno da carteira virtual neste mês',
            'semana' => 'Retorno da carteira virtual nesta semana',
            _ => 'Retorno da carteira virtual desde o início',
          },
        'torneio' => 'Soma das suas 5 melhores partidas online do fim de semana',
        'semana' => 'Saldo de degraus nesta semana',
        'estudo' => 'Pontos por lição nova concluída nesta semana (refazer não conta). Zera toda segunda',
        'desafio' => 'O mesmo gráfico para todos, uma tentativa por dia',
        'trade' => switch (_metrica) {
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
            const Text('Fim da temporada!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _ouro)),
            const SizedBox(height: 10),
            for (final e in jogos.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Escudo(id: '${(e.value as Map)['id']}', cor: Colors.amber, tamanho: 40),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${e.key == 'trade' ? 'Trade Battle' : 'Ticker Battle'}: ${(e.value as Map)['divisao']} (degrau mais alto: ${(e.value as Map)['max'] + 1})', style: const TextStyle(color: Colors.white))),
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
          const Text('🏆', style: TextStyle(fontSize: 34)),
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
  Widget _chip(String rot, bool on, VoidCallback f, {double altura = 40}) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: altura,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: on ? const LinearGradient(colors: [Color(0xFF2E7BFF), Color(0xFF1F5FD8)]) : null,
              color: on ? null : const Color(0xCC10224A),
              border: Border.all(color: on ? const Color(0xFF8FC0FF) : const Color(0x556CA3FF), width: on ? 1.6 : 1),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(rot, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white))),
            ),
          ),
        ),
      );

  /// Abas grandes dos três rankings (como a arte): TRADE dourado, CARTEIRA azul e TICKER BATTLE roxo.
  Widget _abas() {
    Widget aba(String id, IconData ic, String rot, List<Color> cores, Color borda, int flex) {
      final on = _jogo == id;
      return Expanded(
        flex: flex,
        child: Pressionavel(
          aoTocar: () => _trocar(jogo: id),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? cores : const [Color(0xE0132A5A), Color(0xE00A1838)]),
              border: Border.all(color: on ? borda : const Color(0xFF2E5AB0), width: on ? 2.4 : 1.4),
              boxShadow: on ? [BoxShadow(color: borda.withValues(alpha: 0.55), blurRadius: 14)] : const [],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(ic, size: 24, color: on ? Colors.white : borda),
                const SizedBox(width: 6),
                Text(rot, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: on ? Colors.white : const Color(0xFFD4E2F7))),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(children: [
      Row(children: [
        aba('trade', Icons.bar_chart_rounded, 'Trade Game', const [Color(0xFF2E8BFF), Color(0xFF1356D8)], const Color(0xFF6CC8FF), 10),
        const SizedBox(width: 6),
        aba('carteira', Icons.account_balance_wallet_rounded, 'Carteira', const [Color(0xFF2E8BFF), Color(0xFF1356D8)], const Color(0xFF6CC8FF), 10),
        const SizedBox(width: 6),
        aba('estudo', Icons.menu_book_rounded, 'Estudo', const [Color(0xFF2E8BFF), Color(0xFF1356D8)], const Color(0xFF6CC8FF), 9),
      ]),
    ]);
  }

  // ---- Trade Game: tabela com as 4 colunas (toque numa coluna = ordenar por ela)
  static const _cols = [
    ('lucro', Icons.monetization_on_rounded, 'Lucro', Color(0xFF3DDC84)),
    ('retorno', Icons.percent_rounded, 'Retorno', Color(0xFF6CC8FF)),
    ('melhor', Icons.star_rounded, 'Melhor Trade', Color(0xFF6CC8FF)),
    ('pior', Icons.trending_down_rounded, 'Pior Trade', Color(0xFFFF5C7A)),
  ];
  static const _verde = Color(0xFF3DDC84), _verm = Color(0xFFFF5C7A);
  static const _wNome = 0.40; // fração da largura para posição + jogador

  BoxDecoration _painel({Color borda = const Color(0xFF2E5AB0), double w = 1.2}) => BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borda, width: w),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE6122A5C), Color(0xE60A1A3E)]),
      );

  Widget _titulo() => Row(children: [
        const Icon(Icons.emoji_events_rounded, color: _ouro, size: 44, shadows: [Shadow(color: Color(0x99F2B84B), blurRadius: 12)]),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ranking', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
            Text('Veja quem são os melhores traders do jogo.', style: TextStyle(fontSize: 13, color: Color(0xFF9FC2FF))),
          ]),
        ),
        const BotaoInfo(titulo: 'Como funciona o ranking', itens: [
          'Só partidas online contam para o ranking do Trade Game.',
          'Lucro: o lucro somado (T\$) em todas as suas partidas online.',
          'Retorno: o retorno médio por partida online (a partir de 3 partidas).',
          'Melhor Trade: o maior retorno que você fez numa partida online.',
          'Pior Trade: a sua pior partida. Quem perde menos fica na frente.',
          'Toque no nome de uma coluna para ordenar o ranking por ela.',
          'Carteira: o retorno da sua carteira virtual (tudo, mês, semana ou ajustado ao risco).',
        ]),
      ]);

  Widget _temporadaOrdem() {
    final (_, ic, rot, cor) = _cols.firstWhere((c) => c.$1 == _metrica, orElse: () => _cols.first);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: _painel(),
      child: Row(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Temporada', style: TextStyle(fontSize: 12, color: _lila)),
          Text('${DateTime.now().year}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
        ]),
        const Spacer(),
        PopupMenuButton<String>(
          onSelected: (m) => _trocar(metrica: m),
          color: const Color(0xFF10224A),
          itemBuilder: (_) => [
            for (final c in _cols) PopupMenuItem(value: c.$1, child: Row(children: [Icon(c.$2, color: c.$4, size: 20), const SizedBox(width: 8), Text(c.$3, style: const TextStyle(color: Colors.white))]))
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF2E6BE0)), color: const Color(0xCC0A1838)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ic, color: cor, size: 24),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Ordenar por', style: TextStyle(fontSize: 11, color: _lila)),
                Text(rot, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF6CC8FF))),
              ]),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _tabelaTrade(List<Map<String, dynamic>> linhas) => LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        return Container(
            clipBehavior: Clip.antiAlias,
            decoration: _painel().copyWith(borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Container(
                height: 62,
                decoration: const BoxDecoration(color: Color(0x40102A60), border: Border(bottom: BorderSide(color: Color(0xFF2E5AB0), width: 1.2))),
                child: Row(children: [
                  SizedBox(
                    width: w * _wNome,
                    child: const Row(children: [
                      SizedBox(width: 16),
                      Text('#', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _lila)),
                      SizedBox(width: 18),
                      Flexible(child: Text('Jogador', maxLines: 1, style: TextStyle(fontSize: 14, color: Colors.white))),
                    ]),
                  ),
                  for (final (id, ic, rot, cor) in _cols)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _trocar(metrica: id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: _metrica == id ? const Color(0x332E7BFF) : null,
                            border: Border(bottom: BorderSide(color: _metrica == id ? const Color(0xFF3FA2FF) : Colors.transparent, width: 3)),
                          ),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(ic, color: cor, size: 22),
                            FittedBox(fit: BoxFit.scaleDown, child: Text(rot, style: TextStyle(fontSize: 11.5, fontWeight: _metrica == id ? FontWeight.w900 : FontWeight.w600, color: _metrica == id ? Colors.white : _lila))),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
              for (final x in linhas) _linhaTrade(x, largura: w),
            ]));
      });

  Widget _selo(Object? pos) {
    final n = pos is num ? pos.toInt() : null;
    final cor = switch (n) { 1 => const Color(0xFFFFC83A), 2 => const Color(0xFFC9D2E6), 3 => const Color(0xFFE08A4A), _ => null };
    final txt = Text(n == null ? '—' : '$n', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: cor == null ? Colors.white : const Color(0xFF1A1030)));
    if (cor == null) return SizedBox(width: 30, child: Center(child: txt));
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      Container(
        width: 30,
        height: 34,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .35)!, cor]),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(9), side: BorderSide(color: Color.lerp(cor, Colors.black, .35)!, width: 1.4)),
          shadows: [BoxShadow(color: cor.withValues(alpha: .5), blurRadius: 8)],
        ),
        child: txt,
      ),
      if (n == 1) const Positioned(top: -12, child: Text('👑', style: TextStyle(fontSize: 13))),
    ]);
  }

  String _ts2(Object? v) => v is num ? '${v < 0 ? '-' : ''}T\$ ${_ts(v.abs(), sinal: false).replaceFirst('T\$ ', '')}' : '—';
  String _pc(Object? v) => v is num ? '${v.toStringAsFixed(1).replaceAll('.', ',')}%' : '—';

  Widget _linhaTrade(Map<String, dynamic> x, {double? largura}) {
    final eu = x['eu'] == true, primeiro = x['pos'] == 1;
    final dv = x['divisao'] as Map?;
    final col = (x['colunas'] as Map?) ?? {_metrica: x['valor']};
    Color corDe(Object? v, {bool dinheiro = false}) => v is! num ? Colors.white : (v < 0 ? _verm : (dinheiro ? _verde : Colors.white));
    Widget cel(String t, Color c, bool on) => Expanded(
          child: Container(
            decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0x332E6BE0)))),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: TextStyle(fontSize: 14, fontWeight: on ? FontWeight.w900 : FontWeight.w700, color: c))),
          ),
        );
    return LayoutBuilder(builder: (_, c) {
      final w = largura ?? c.maxWidth;
      return Container(
        height: 62,
        decoration: BoxDecoration(
          color: primeiro
              ? const Color(0x33F2B84B)
              : eu
                  ? const Color(0x333FA2FF)
                  : null,
          border: Border(
            top: const BorderSide(color: Color(0x332E6BE0)),
            left: BorderSide(
                color: primeiro
                    ? _ouro
                    : eu
                        ? const Color(0xFF3FA2FF)
                        : Colors.transparent,
                width: 3),
          ),
        ),
        child: Row(children: [
          SizedBox(
            width: w * _wNome,
            child: Row(children: [
              const SizedBox(width: 8),
              _selo(x['pos']),
              const SizedBox(width: 6),
              _avatar(x['avatar_img'], 32, const Color(0xFF3FA2FF), 2),
              const SizedBox(width: 6),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${x['nome'] ?? ''}${eu ? ' (você)' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                  if (dv != null)
                    Row(children: [
                      Escudo.de(dv, tamanho: 16),
                      const SizedBox(width: 3),
                      Flexible(child: Text('${dv['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: _lila))),
                    ]),
                ]),
              ),
            ]),
          ),
          cel(_ts2(col['lucro']), corDe(col['lucro'], dinheiro: true), _metrica == 'lucro'),
          cel(_pc(col['retorno']), corDe(col['retorno']), _metrica == 'retorno'),
          cel(_pc(col['melhor']), corDe(col['melhor'], dinheiro: true), _metrica == 'melhor'),
          cel(_pc(col['pior']), (col['pior'] is num && (col['pior'] as num) < 0) ? _verm : Colors.white, _metrica == 'pior'),
        ]),
      );
    });
  }

  Widget _filtros() => Row(children: [
        _chip('Geral', _filtro == 'geral', () => _trocar(filtro: 'geral'), altura: 32),
        const SizedBox(width: 6),
        _chip('Amigos', _filtro == 'amigos', () => _trocar(filtro: 'amigos'), altura: 32),
        if (_jogo == 'carteira') ...[
          const SizedBox(width: 12),
          for (final (id, rot) in const [('geral', 'Tudo'), ('mes', 'Mês'), ('semana', 'Semana'), ('risco', 'Risco')]) ...[
            const SizedBox(width: 4),
            _chip(rot, _periodo == id, () => _trocar(periodo: id), altura: 32),
          ],
        ],
      ]);

  /// Classificação completa num painel com título e número de jogadores (sem pódio, como na arte).
  Widget _classificacao(List<Map<String, dynamic>> linhas, int total) {
    final nome = switch (_jogo) { 'trade' => 'Trade', 'ticker' => 'Ticker Battle', 'carteira' => 'Carteira', 'desafio' => 'Desafio do dia', 'semana' => 'Semana', 'estudo' => 'Estudo', _ => 'Torneio' };
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2E6BE0), width: 1.6),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0132A5A), Color(0xF00A1838)]),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Row(children: [
            Icon(_jogo == 'carteira' ? Icons.account_balance_wallet_rounded : Icons.emoji_events_rounded, color: _jogo == 'carteira' ? const Color(0xFF5CC8FF) : _ouro, size: 26),
            const SizedBox(width: 10),
            Expanded(child: Text('Classificação - $nome', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white))),
            Text('$total jogador${total == 1 ? '' : 'es'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _lila)),
            const SizedBox(width: 6),
            const Icon(Icons.people_alt_rounded, size: 18, color: Color(0xFF9FC2FF)),
          ]),
        ),
        for (final x in linhas) _linha(x),
      ]),
    );
  }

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

  Widget _sec(String t, String? extra) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 12, 2, 4),
        child: Row(children: [
          Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
          const Spacer(),
          if (extra != null) Text(extra, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _lila)),
        ]),
      );

  Widget _icone({double t = 15}) => _jogo == 'carteira'
      ? Icon(_periodo == 'risco' ? Icons.shield_rounded : Icons.trending_up_rounded, size: t, color: const Color(0xFF6BFF8A))
      : _jogo == 'trade'
          ? Icon(
              switch (_metrica) {
                'lucro' => Icons.bar_chart_rounded,
                'retorno' => Icons.autorenew_rounded,
                'melhor' => Icons.workspace_premium_rounded,
                'pior' => Icons.arrow_circle_down_rounded,
                _ => Icons.star_rounded,
              },
              size: t,
              color: _metrica == 'pior' ? const Color(0xFFFF5C7A) : _ouro)
          : _jogo == 'ticker'
              ? Icon(Icons.military_tech_rounded, size: t, color: _ouro)
              : Icon(Icons.emoji_events_rounded, size: t, color: _ouro);

  // ---- lista da classificação
  Widget _lista(List<Map<String, dynamic>> linhas) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF4B82D6), width: 2),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF11284A), Color(0xFF071120)], stops: [0, 0.9]),
        ),
        child: Column(children: [for (final (i, x) in linhas.indexed) _linha(x, primeira: i == 0)]),
      );

  Widget _linha(Map<String, dynamic> x, {bool primeira = false}) {
    final eu = x['eu'] == true;
    final v = x['valor'];
    final dv = x['divisao'] as Map?;
    final sub = _jogo == 'carteira' ? [if (x['dd'] is num) 'queda máx. ${(x['dd'] as num).toStringAsFixed(1).replaceAll('.', ',')}%', if (x['dias'] != null) '${x['dias']} pregões'].join(' · ') : [if (dv != null) '${dv['nome']}', if ('${x['usuario'] ?? ''}'.isNotEmpty) '@${x['usuario']}'].join(' · ');
    final ouro = (eu && _jogo != 'trade') || (x['pos'] == 1 && _jogo == 'trade');
    final azul = eu && !ouro;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: ouro
                ? _ouro
                : azul
                    ? const Color(0xFF3FA2FF)
                    : const Color(0xFF26457F),
            width: ouro || azul ? 2 : 1.2),
        gradient: LinearGradient(
            colors: ouro
                ? const [Color(0x47F2B84B), Color(0x14F2B84B)]
                : azul
                    ? const [Color(0x553FA2FF), Color(0x1A3FA2FF)]
                    : const [Color(0xE6122A5C), Color(0xE60A1A3E)]),
        boxShadow: [if (ouro) const BoxShadow(color: Color(0x59F2B84B), blurRadius: 12), if (azul) const BoxShadow(color: Color(0x593FA2FF), blurRadius: 12)],
      ),
      child: Row(children: [
        SizedBox(
          width: 30,
          child: Text(x['pos'] == null ? '—' : '${x['pos']}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: switch (x['pos']) { 1 => const Color(0xFFFFD25A), 2 => const Color(0xFFD7DDF0), 3 => const Color(0xFFE09A5A), _ => Colors.white })),
        ),
        _avatar(x['avatar_img'], 40, const Color(0xFF5C9DFF), 2),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['coroa'] == true ? '👑 ' : ''}${x['nome'] ?? ''}${eu ? ' (você)' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
            if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.6, fontWeight: FontWeight.w600, color: _lila)),
          ]),
        ),
        if (dv != null) Padding(padding: const EdgeInsets.only(right: 6), child: Escudo.de(dv, tamanho: 28)),
        ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 3, 2, 3),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _jogo == 'carteira' && _periodo != 'risco' && v is num ? Icon(Icons.trending_up_rounded, size: 18, color: v < 0 ? const Color(0xFFFF4D6D) : const Color(0xFF3DDC84)) : _icone(),
                    const SizedBox(width: 3),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                      Text(_valor(v) + (_jogo == 'trade' && _metrica == 'top5' && x['n'] != null ? '/${x['n']}' : ''), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: (_jogo == 'carteira' || (_jogo == 'trade' && _metrica != 'top5')) && v is num && v < 0 ? const Color(0xFFFF6B87) : Colors.white)),
                      if ('${x['ativo'] ?? ''}'.isNotEmpty) Text('${x['ativo']}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _lila)),
                    ]),
                  ]),
                ))),
      ]),
    );
  }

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

/// Caminho das divisões (como a arte de referência): o urso no topo, a trilha Lenda → Bronze com o escudo, os troféus de cada
/// divisão e o prêmio de fim de temporada, a seta "Você está aqui" e o botão para ir jogar.
/// A torre de degraus da liga (réplica da arte de referência): vitória sobe 1 degrau, derrota desce 1; os degraus 5 e 10 são de ouro
/// (dali a pessoa não desce de liga). Tela cheia, sem cabeçalho nem barra de baixo; o OK fecha.
/// Tudo é desenhado nas coordenadas da arte (900 x 1600) e escalado para a tela; o rodapé (tempo, OK, prêmio) acompanha a largura.
class DivisoesTela extends StatelessWidget {
  const DivisoesTela({super.key, required this.t, required this.jogo});
  final Map<String, dynamic> t;
  final String jogo;

  static const _w = 900.0, _h = 1600.0;
  // a torre na arte: posição e escala das peças (topo 288, degrau roxo 131 e dourado 116 de altura na arte original)
  static const _tx = 193.0, _ty = 22.0, _tw = 514.5, _th = 953.0;
  static const _k = _th / 1568.0;

  static String _restante(num? seg) {
    final s = (seg ?? 0).toInt().clamp(0, 99999999);
    final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
    return d > 0 ? '${d}d ${h}h' : '${h}h ${m.toString().padLeft(2, '0')}min';
  }

  static const _contorno = [
    Shadow(color: Color(0xFF1A0B3D), offset: Offset(2, 2)),
    Shadow(color: Color(0xFF1A0B3D), offset: Offset(-2, 2)),
    Shadow(color: Color(0xFF1A0B3D), offset: Offset(2, -2)),
    Shadow(color: Color(0xFF1A0B3D), offset: Offset(-2, -2)),
  ];

  @override
  Widget build(BuildContext context) {
    final divs = ((t['divisoes'] as List?) ?? const []).cast<Map>();
    final dv = ((((t['jogos'] as Map?)?[jogo] as Map?)?['divisao']) as Map?) ?? const {};
    final nivel = (dv['nivel'] as num?)?.toInt() ?? 0;
    final deg = (dv['degrau'] as num?)?.toInt() ?? 1;
    final nDeg = (dv['degraus'] as num?)?.toInt() ?? 10;
    final prox = nivel + 1 < divs.length ? divs[nivel + 1] : null;
    final premio = (dv['premio'] as num?)?.toInt() ?? 0;
    final restante = _restante((t['temporada'] as Map?)?['restante_s'] as num?);
    final pad = MediaQuery.paddingOf(context);

    // alturas e posições dos degraus (do 10, em cima, ao 1)
    final ys = <int, double>{};
    var y = _ty + 288 * _k;
    for (var n = nDeg; n >= 1; n--) {
      final h = (n % 5 == 0 ? 116 : 131) * _k;
      ys[n] = y + h / 2;
      y += h;
    }
    final ouroAlvo = deg <= 5 ? 5 : nDeg; // o balão aponta o próximo degrau de ouro (ou o que já protege)

    final arte = SizedBox(
      width: _w,
      height: _h,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: Image.asset('assets/ranking/torre_fundo.webp', fit: BoxFit.fill)),
        // a torre
        Positioned(
          left: _tx,
          top: _ty,
          width: _tw,
          height: _th,
          child: Column(children: [
            _topo(prox == null ? null : nivel + 2, prox?['nome']),
            for (var n = nDeg; n >= 1; n--) _degrau(n, n % 5 == 0, apagado: n > deg),
          ]),
        ),
        // o balão do degrau de ouro
        Positioned(left: 649, top: ys[ouroAlvo]! - 170, width: 189, height: 172, child: Image.asset('assets/ranking/torre_balao.webp', fit: BoxFit.fill)),
        // você está aqui
        Positioned(
          left: 146,
          top: ys[deg]! - 24,
          height: 48,
          child: Pulso2(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFF2A50B)]),
                border: Border.all(color: const Color(0xFF7A4300), width: 3),
                boxShadow: const [BoxShadow(color: Color(0xAAF2B84B), blurRadius: 14)],
              ),
              child: const Text('VOCÊ', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF3B2600))),
            ),
          ),
        ),
        // a liga atual, na placa sobre o pódio
        Positioned(
          left: 380,
          width: 140,
          top: 1156,
          height: 44,
          child: FittedBox(child: Text('Liga ${nivel + 1}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFFFFD54A), shadows: [Shadow(color: Color(0xAA000000), blurRadius: 4, offset: Offset(0, 2))]))),
        ),
        Positioned(
          left: 236,
          width: 428,
          top: 1201,
          height: 58,
          child: FittedBox(child: Text('${dv['nome'] ?? ''}', style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xCC000000), blurRadius: 6, offset: Offset(0, 3))]))),
        ),
      ]),
    );

    // as ligas de cima, apagadas, para a pessoa rolar e ver o caminho (a mais alta no topo)
    final secaoH = 288 * _k + 8 * 131 * _k + 2 * 116 * _k;
    final acima = [for (var l = divs.length - 1; l > nivel; l--) l];
    final hCima = acima.length * secaoH + (acima.isEmpty ? 0 : 60.0);
    final cima = SizedBox(
      width: _w,
      height: hCima,
      child: Stack(children: [
        // o céu da arte, espelhado em faixas para emendar sem costura com o fundo
        Positioned.fill(
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.bottomCenter,
              maxHeight: double.infinity,
              child: Column(mainAxisSize: MainAxisSize.min, verticalDirection: VerticalDirection.up, children: [
                for (var i = 0; i * 400 < hCima; i++) SizedBox(height: 400, width: _w, child: Transform.flip(flipY: i.isEven, child: Image.asset('assets/ranking/torre_ceu.webp', fit: BoxFit.fill))),
              ]),
            ),
          ),
        ),
        Positioned(
          left: _tx,
          width: _tw,
          bottom: 0,
          child: Column(children: [
            for (final l in acima) ...[
              _topo(l + 1 < divs.length ? l + 2 : null, l + 1 < divs.length ? divs[l + 1]['nome'] : null, apagado: true),
              for (var n = 10; n >= 1; n--) _degrau(n, n % 5 == 0, apagado: true),
            ],
          ]),
        ),
      ]),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(builder: (ctx, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final disp = h - pad.top - pad.bottom;
        final s = max(w / _w, disp / _h); // a arte cobre a tela (corta um pouco dos lados em celular alto)
        final sr = min(w / _w, s); // o rodapé cabe inteiro na largura
        final total = (hCima + _h) * s;
        return Stack(children: [
          // rola para cima: começa embaixo (na sua liga) e sobe mostrando as ligas acima
          Positioned.fill(
            top: pad.top,
            bottom: pad.bottom,
            child: SingleChildScrollView(
              reverse: true,
              child: ClipRect(
                child: SizedBox(
                  width: w,
                  height: total,
                  child: OverflowBox(
                    maxWidth: _w * s,
                    minWidth: _w * s,
                    maxHeight: total,
                    minHeight: total,
                    child: FittedBox(
                      fit: BoxFit.fill,
                      child: SizedBox(width: _w, height: hCima + _h, child: Column(children: [cima, arte])),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // rodapé da arte: tempo da temporada, OK e prêmio da liga
          Positioned(
            left: (w - _w * sr) / 2,
            width: _w * sr,
            bottom: pad.bottom,
            height: 249 * sr,
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: _w,
                height: 249,
                child: Stack(children: [
                  Positioned.fill(
                    child: ShaderMask(
                      shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.white], stops: [0, 0.14]).createShader(r),
                      blendMode: BlendMode.dstIn,
                      child: Image.asset('assets/ranking/torre_rodape.webp', fit: BoxFit.fill),
                    ),
                  ),
                  Positioned(
                    left: 45,
                    width: 167,
                    top: 108,
                    height: 46,
                    child: FittedBox(child: Text(restante, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white))),
                  ),
                  Positioned(
                    left: 318,
                    top: 58,
                    width: 266,
                    height: 114,
                    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.of(context).maybePop(), child: const SizedBox.expand()),
                  ),
                  Positioned(
                    left: 650,
                    top: 22,
                    width: 234,
                    height: 166,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Prêmio da liga: $premio TC no fim da temporada, pela maior liga que você alcançar. Baús nos degraus de ouro chegam em breve.'))),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]);
      }),
    );
  }

  /// Esmaece o que ainda não foi alcançado (como na referência: os degraus acima ficam meio apagados).
  static Widget _apaga(bool apagado, Widget w) => apagado
      ? ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.30,
            0.25,
            0.10,
            0,
            30,
            0.20,
            0.30,
            0.10,
            0,
            22,
            0.25,
            0.25,
            0.30,
            0,
            55,
            0,
            0,
            0,
            1,
            0,
          ]),
          child: w,
        )
      : w;

  /// O topo da torre, com a liga seguinte (null = topo do jogo).
  Widget _topo(int? liga, Object? nome, {bool apagado = false}) => SizedBox(
        height: 288 * _k,
        child: _apaga(
          apagado,
          Stack(fit: StackFit.expand, children: [
            Image.asset('assets/ranking/torre_topo.webp', fit: BoxFit.fill),
            Positioned(
              left: 282 * 0.7,
              width: 172 * 0.7,
              top: 146 * _k,
              height: 84 * _k,
              child: FittedBox(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(liga == null ? 'Topo' : 'Liga $liga', style: const TextStyle(fontSize: 20, height: 1.05, fontWeight: FontWeight.w800, color: Colors.white)),
                  Text(liga == null ? 'Lenda' : '${nome ?? ''}', style: const TextStyle(fontSize: 34, height: 1.0, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
              ),
            ),
          ]),
        ),
      );

  Widget _degrau(int n, bool ouro, {bool apagado = false}) => SizedBox(
        height: (ouro ? 116 : 131) * _k,
        child: _apaga(
          apagado,
          Stack(fit: StackFit.expand, alignment: Alignment.center, children: [
            Image.asset(ouro ? 'assets/ranking/torre_ouro.webp' : 'assets/ranking/torre_roxo.webp', fit: BoxFit.fill),
            Center(
              child: FittedBox(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$n', style: TextStyle(fontSize: 46, height: 1.0, fontWeight: FontWeight.w900, color: Colors.white, shadows: ouro ? _contorno : const [Shadow(color: Color(0xFF12003A), blurRadius: 4, offset: Offset(0, 2))])),
                  if (!ouro) const Icon(Icons.keyboard_double_arrow_up_rounded, color: Color(0xFFE48CFF), size: 22),
                ]),
              ),
            ),
          ]),
        ),
      );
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
