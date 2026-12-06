import 'dart:convert';

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'aprender.dart' show FundoCidade;
import 'api.dart';
import 'cenario.dart';
import 'escudo.dart';
import 'navegacao.dart';

/// Central de rankings (aba Ranking): abas grandes TRADE, CARTEIRA e TICKER BATTLE.
/// No Trade: critérios Troféus, Lucro, Retorno, Melhor Trade, Pior Trade e Top 5, o card "Seu desempenho no Trade" e a classificação.
/// Ticker por troféus da temporada; Carteira pelo retorno (geral, mês, semana ou risco). Geral ou Amigos em todos.
/// No pé, a faixa com IBOV e Dólar do dia. Troféus e números do Trade só mudam em partidas online.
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
  String _metrica = 'lucro';     // troféus não fazem ranking: são da liga (divisões)
  Map<String, dynamic>? _d, _t, _tor;
  List<Map> _cot = const [];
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
    widget.api.get('/home/cotacoes').then((c) {
      if (mounted) setState(() => _cot = ((c['hoje'] as List?) ?? const []).cast<Map>());
    }).catchError((_) {});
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
      backgroundColor: const Color(0xFF0C192E),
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
                          Entrada(ordem: 1, child: _metricas()),
                          const SizedBox(height: 8),
                          if (_d?['desempenho'] is Map) Entrada(ordem: 2, child: _desempenho(_d!['desempenho'] as Map)),
                          if (_d?['desempenho'] is Map) const SizedBox(height: 8),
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
                                  : _jogo == 'desafio'
                                      ? 'Ninguém terminou o Desafio do dia de hoje ainda. Seja o primeiro!'
                                      : _jogo == 'carteira'
                                          ? 'Ainda não há participantes neste ranking. Ele mostra quem tem a carteira ativa há alguns pregões.'
                                          : _jogo == 'trade'
                                              ? (_metrica == 'retorno'
                                                  ? 'O retorno médio aparece a partir de 3 partidas online. Jogue online para entrar!'
                                                  : 'Ninguém tem partidas online com esse número ainda. Jogue online para entrar!')
                                              : _filtro == 'amigos'
                                                  ? 'Nenhum amigo seu jogou o Ticker Battle online ainda. Desafie alguém!'
                                                  : 'Ninguém venceu um duelo online do Ticker Battle ainda. Seja o primeiro!'),
                          const SizedBox(height: 8),
                          if (_jogo == 'trade' || _jogo == 'ticker')
                            FilledButton.icon(onPressed: () => abrirAba(1), icon: const Icon(Icons.play_arrow_rounded), label: Text('Jogar ${_d?['nome'] ?? ''} online')),
                        ] else ...[
                          _classificacao(linhas, total),
                          if (euFora) ...[
                            _sec('Sua posição', null),
                            _lista([eu]),
                          ],
                          const SizedBox(height: 8),
                          Text('${_explicacao()} · ${_d?['rotulo'] ?? 'Atualizado'} às ${_d?['hora'] ?? '--:--'}', style: const TextStyle(fontSize: 11.5, color: _lila)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.unico == null)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: _faixaCotacoes()),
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
                  Expanded(
                      child: Text('${e.key == 'trade' ? 'Trade Battle' : 'Ticker Battle'}: ${(e.value as Map)['divisao']} (degrau mais alto: ${(e.value as Map)['max'] + 1})',
                          style: const TextStyle(color: Colors.white))),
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
        if (ant != null)
          Padding(
              padding: const EdgeInsets.only(top: 8), child: Text('Fim de semana passado: ${ant['pos']}º lugar, +${ant['tc']} TC!', style: const TextStyle(fontWeight: FontWeight.w900, color: _ouro))),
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
                Text(rot, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: on ? Colors.white : const Color(0xFFD4E2F7))),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(children: [
      Row(children: [
        aba('trade', Icons.bar_chart_rounded, 'TRADE', const [Color(0xFFF7B733), Color(0xFFB86A0C)], const Color(0xFFFFD25A), 10),
        const SizedBox(width: 6),
        aba('carteira', Icons.account_balance_wallet_rounded, 'CARTEIRA', const [Color(0xFF2E7BFF), Color(0xFF173F9E)], const Color(0xFF6CA8FF), 10),
        const SizedBox(width: 6),
        aba('ticker', Icons.style_rounded, 'TICKER BATTLE', const [Color(0xFF8A4DE0), Color(0xFF4A1E8A)], const Color(0xFFC59BFF), 12),
      ]),
    ]);
  }

  /// Critérios do ranking do Trade (Troféus, Lucro, Retorno, Melhor Trade, Pior Trade, Top 5), numa faixa que rola de lado.
  Widget _metricas() {
    const itens = [
      ('lucro', Icons.bar_chart_rounded, 'Lucro', Color(0xFF3DDC84)),
      ('retorno', Icons.autorenew_rounded, 'Retorno', Color(0xFF6CC8FF)),
      ('melhor', Icons.workspace_premium_rounded, 'Melhor Trade', Color(0xFFFFC83A)),
      ('pior', Icons.arrow_circle_down_rounded, 'Pior Trade', Color(0xFFFF5C7A)),
      ('top5', Icons.star_rounded, 'Top 5', Color(0xFFFFD84A)),
    ];
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: const Color(0xCC0A1838), border: Border.all(color: const Color(0xFF2E5AB0))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (i, (id, ic, rot, cor)) in itens.indexed) ...[
            if (i > 0) const SizedBox(width: 5),
            Pressionavel(
              aoTocar: () => _trocar(metrica: id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  gradient: _metrica == id ? const LinearGradient(colors: [Color(0xFF2E7BFF), Color(0xFF1F5FD8)]) : null,
                  color: _metrica == id ? null : const Color(0xFF10224A),
                  border: Border.all(color: _metrica == id ? const Color(0xFF8FC0FF) : const Color(0x556CA3FF)),
                ),
                child: Row(children: [
                  Icon(ic, size: 20, color: _metrica == id ? Colors.white : cor),
                  const SizedBox(width: 6),
                  Text(rot, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white)),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  /// Card "Seu desempenho no Trade": lucro total, retorno médio, melhor e pior partida e Top 5 (só partidas online).
  Widget _desempenho(Map d) {
    const verde = Color(0xFF3DDC84), vermelho = Color(0xFFFF5C7A);
    Color cor(Object? v) => v is num ? (v >= 0 ? verde : vermelho) : Colors.white;
    Widget col(IconData ic, Color ci, String rot, String val, Color cv, String? sub) => Expanded(
          child: Column(children: [
            Icon(ic, size: 26, color: ci),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(rot, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white))),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: Text(val, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: cv))),
            if (sub != null && sub.isNotEmpty) FittedBox(fit: BoxFit.scaleDown, child: Text(sub, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: cv == Colors.white ? _lila : cv))),
          ]),
        );
    Widget div() => Container(width: 1, height: 64, margin: const EdgeInsets.symmetric(horizontal: 3), color: const Color(0x446CA3FF));
    final lucro = d['lucro'], rt = d['ret_total'], rm = d['ret_medio'];
    final mel = d['melhor'] as Map?, pio = d['pior'] as Map?, t5 = d['top5'] as Map?;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2E6BE0), width: 1.6),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0132A5A), Color(0xF00A1838)]),
      ),
      child: Column(children: [
        const Row(children: [
          Text('👑', style: TextStyle(fontSize: 18)),
          SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('Seu Desempenho no Trade', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (d['partidas'] == null || d['partidas'] == 0)
          const Text('Jogue partidas online do Trade Battle para ver seu lucro, retorno e melhores trades aqui.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: _lila))
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            col(Icons.bar_chart_rounded, verde, 'Lucro Total', lucro is num ? _ts(lucro) : '—', cor(lucro), rt is num ? '(${_pct(rt)})' : null),
            div(),
            col(Icons.autorenew_rounded, const Color(0xFF6CC8FF), 'Retorno Médio', rm is num ? _pct(rm) : '—', cor(rm), null),
            div(),
            col(Icons.workspace_premium_rounded, const Color(0xFFFFC83A), 'Melhor Trade', mel == null ? '—' : _pct(mel['ret'] as num), cor(mel?['ret']), '${mel?['ativo'] ?? ''}'),
            div(),
            col(Icons.arrow_circle_down_rounded, vermelho, 'Pior Trade', pio == null ? '—' : _pct(pio['ret'] as num), cor(pio?['ret']), '${pio?['ativo'] ?? ''}'),
            div(),
            col(Icons.star_rounded, const Color(0xFFFFD84A), 'Top 5', t5 == null ? '—' : '${t5['vitorias']} / ${t5['partidas']}', const Color(0xFF6CC8FF), 'vitórias'),
          ]),
      ]),
    );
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
        if ((_jogo == 'trade' || _jogo == 'ticker') && _t != null) ...[
          const SizedBox(width: 6),
          _chip('🛡 Divisões', false, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DivisoesTela(t: _t!, jogo: _jogo))), altura: 32),
        ],
      ]);

  /// Classificação completa num painel com título e número de jogadores (sem pódio, como na arte).
  Widget _classificacao(List<Map<String, dynamic>> linhas, int total) {
    final nome = switch (_jogo) { 'trade' => 'Trade', 'ticker' => 'Ticker Battle', 'carteira' => 'Carteira', 'desafio' => 'Desafio do dia', 'semana' => 'Semana', _ => 'Torneio' };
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
            const Icon(Icons.groups_rounded, color: _ouro, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text('Classificação - $nome', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: Colors.white))),
            Text('$total jogador${total == 1 ? '' : 'es'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _lila)),
          ]),
        ),
        for (final x in linhas) _linha(x),
      ]),
    );
  }

  /// Faixa do pé (como a arte): o urso com o celular e IBOV e Dólar do dia; tocar abre o Cenário.
  Widget _faixaCotacoes() {
    Widget linha(Map it, String rot) {
      final v = it['var'];
      final cor = v is num ? (v >= 0 ? const Color(0xFF3DDC84) : const Color(0xFFFF5C7A)) : _ouro;
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(children: [
          Text('$rot  ${it['valor']}  ', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
          if (v is num) Icon(v >= 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: cor, size: 24),
          Text(v is num ? '${v >= 0 ? '+' : '-'}${v.abs().toStringAsFixed(2).replaceAll('.', ',')}%' : '', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cor)),
        ]),
      );
    }

    final ibov = _cot.where((x) => x['rotulo'] == 'Ibovespa').firstOrNull;
    final dolar = _cot.where((x) => x['rotulo'] == 'Dólar').firstOrNull;
    return Pressionavel(
      aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CenarioTela(api: widget.api))),
      child: Container(
        height: 66,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFC83A), width: 2),
          gradient: const LinearGradient(colors: [Color(0xFF5A2BC0), Color(0xFF1B2F7A), Color(0xFF0E1E52)], stops: [0, 0.35, 1]),
          boxShadow: const [BoxShadow(color: Color(0x66FFC83A), blurRadius: 10)],
        ),
        child: Row(children: [
          Image.asset('assets/home/banner_urso.webp', fit: BoxFit.cover, height: 66, width: 110, alignment: Alignment.centerLeft),
          const SizedBox(width: 8),
          Expanded(
            child: ibov == null && dolar == null
                ? const Text('Cotações já voltam', style: TextStyle(fontSize: 13, color: _lila))
                : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (ibov != null) linha(ibov, 'IBOV'),
                    if (dolar != null) linha(dolar, 'Dólar'),
                  ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 30),
          const SizedBox(width: 6),
        ]),
      ),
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
    final sub = _jogo == 'carteira'
        ? [if (x['dd'] is num) 'queda máx. ${(x['dd'] as num).toStringAsFixed(1).replaceAll('.', ',')}%', if (x['dias'] != null) '${x['dias']} pregões'].join(' · ')
        : [if (dv != null) '${dv['nome']}', if ('${x['usuario'] ?? ''}'.isNotEmpty) '@${x['usuario']}'].join(' · ');
    return Container(
      margin: eu ? const EdgeInsets.symmetric(vertical: 2) : EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: eu
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _ouro, width: 2),
              gradient: const LinearGradient(colors: [Color(0x47F2B84B), Color(0x0FF2B84B)]),
              boxShadow: const [BoxShadow(color: Color(0x59F2B84B), blurRadius: 12)],
            )
          : BoxDecoration(border: primeira ? null : const Border(top: BorderSide(color: Color(0x14FFFFFF)))),
      child: Row(children: [
        SizedBox(
          width: 30,
          child: Text(x['pos'] == null ? '—' : '${x['pos']}',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: switch (x['pos']) { 1 => const Color(0xFFFFD25A), 2 => const Color(0xFFD7DDF0), 3 => const Color(0xFFE09A5A), _ => Colors.white })),
        ),
        _avatar(x['avatar_img'], 32, const Color(0xFF5C9DFF), 1.5),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['coroa'] == true ? '👑 ' : ''}${x['nome'] ?? ''}${eu ? ' (você)' : ''}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
            if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.6, fontWeight: FontWeight.w600, color: _lila)),
          ]),
        ),
        if (dv != null) Padding(padding: const EdgeInsets.only(right: 6), child: Escudo.de(dv, tamanho: 28)),
        Container(
          padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0x55082450)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _icone(),
            const SizedBox(width: 3),
            Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              Text(_valor(v) + (_jogo == 'trade' && _metrica == 'top5' && x['n'] != null ? '/${x['n']}' : ''),
                  style: TextStyle(fontWeight: FontWeight.w900, color: (_jogo == 'carteira' || (_jogo == 'trade' && _metrica != 'top5')) && v is num && v < 0 ? const Color(0xFFFF6B87) : Colors.white)),
              if ('${x['ativo'] ?? ''}'.isNotEmpty) Text('${x['ativo']}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _lila)),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _avatar(Object? img, double tam, Color cor, double aro) {
    final texto = img is String && img.isNotEmpty ? img : null;
    final reserva = Image.asset('assets/home/mascote_principal.webp', fit: BoxFit.cover);
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF152845),
        boxShadow: [BoxShadow(color: cor, spreadRadius: aro), if (aro > 2) BoxShadow(color: cor, blurRadius: 14)],
      ),
      child: ClipOval(
        child: texto == null
            ? reserva
            : texto.startsWith('data:')
                ? Image.memory(base64Decode(texto.substring(texto.indexOf(',') + 1)), fit: BoxFit.cover, errorBuilder: (_, __, ___) => reserva)
                : Image.asset('assets/$texto', fit: BoxFit.cover, errorBuilder: (_, __, ___) => reserva),
      ),
    );
  }
}

/// Caminho das divisões (como a arte de referência): o urso no topo, a trilha Lenda → Bronze com o escudo, os troféus de cada
/// divisão e o prêmio de fim de temporada, a seta "Você está aqui" e o botão para ir jogar.
/// A torre de degraus da liga: vitória sobe 1 degrau, derrota desce 1; degraus 5 e 10 são de ouro (dali a pessoa não desce de liga).
class DivisoesTela extends StatelessWidget {
  const DivisoesTela({super.key, required this.t, required this.jogo});
  final Map<String, dynamic> t;
  final String jogo;

  static String _restante(num? seg) {
    final s = (seg ?? 0).toInt().clamp(0, 99999999);
    final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
    return d > 0 ? '${d}d ${h}h' : '${h}h ${m.toString().padLeft(2, '0')}min';
  }

  @override
  Widget build(BuildContext context) {
    final divs = ((t['divisoes'] as List?) ?? const []).cast<Map>();
    final dv = ((((t['jogos'] as Map?)?[jogo] as Map?)?['divisao']) as Map?) ?? const {};
    final nivel = (dv['nivel'] as num?)?.toInt() ?? 0;
    final deg = (dv['degrau'] as num?)?.toInt() ?? 1;
    final nDeg = (dv['degraus'] as num?)?.toInt() ?? 10;
    final cor = Escudo.corDe(dv['cor'] ?? '#E0803A');
    final prox = nivel + 1 < divs.length ? divs[nivel + 1] : null;
    final premio = (dv['premio'] as num?)?.toInt() ?? 0;
    final restante = _restante((t['temporada'] as Map?)?['restante_s'] as num?);
    return Scaffold(
      backgroundColor: const Color(0xFF080828),
      body: Stack(fit: StackFit.expand, children: [
        // o cenário da arte: arena em cima, mascotes no meio e o pódio embaixo
        Image.asset('assets/ranking/torre_cenario.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
        SafeArea(
          child: LayoutBuilder(builder: (ctx, c) {
            final h = c.maxHeight;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(children: [
                    SizedBox(
                      height: 40,
                      child: Row(children: [
                        IconButton(visualDensity: VisualDensity.compact, onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                        const Spacer(),
                        Text(jogo == 'trade' ? 'Trade Battle' : 'Ticker Battle', style: const TextStyle(fontWeight: FontWeight.w800, color: _lila)),
                      ]),
                    ),
                    // próxima liga, no topo da torre
                    _placa(prox == null ? 'Topo da torre' : 'Liga ${nivel + 2}', prox == null ? 'Lenda' : '${prox['nome']}', Escudo.corDe(prox?['cor'] ?? '#FFC93C'), topo: true),
                    const SizedBox(height: 6),
                    // os degraus, do 10 (em cima) ao 1 (embaixo)
                    SizedBox(height: h * 0.45, child: Column(children: [for (var n = nDeg; n >= 1; n--) Expanded(child: _degrau(n, deg, n % 5 == 0, cor))])),
                    const Spacer(),
                    _placa('Liga ${nivel + 1}', '${dv['nome'] ?? ''}', cor),
                    const SizedBox(height: 12),
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      _painel(Image.asset('assets/ranking/torre_relogio.webp', height: 32), restante, 'Fim da temporada'),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD34D), Color(0xFFF2A50B)]),
                              border: Border.all(color: const Color(0xFF8A4E00), width: 2),
                              boxShadow: const [BoxShadow(color: Color(0x88F2A50B), blurRadius: 14)],
                            ),
                            child: const Text('OK', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFF4A2A00))),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Prêmio da liga: $premio TC no fim da temporada, pela maior liga que você alcançar. Baús nos degraus de ouro chegam em breve.'))),
                        child: _painel(Image.asset('assets/ranking/torre_bau.webp', height: 32), 'Prêmio da Liga', '$premio TC', topo: true),
                      ),
                    ]),
                    const SizedBox(height: 10),
                  ]),
                ),
              ),
            );
          }),
        ),
      ]),
    );
  }

  Widget _placa(String liga, String nome, Color cor, {bool topo = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2250), Color(0xFF0B1030)]),
          border: Border.all(color: _ouro, width: 2.5),
          boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.5), blurRadius: 16)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(liga, style: TextStyle(fontSize: topo ? 12 : 15, fontWeight: FontWeight.w800, color: _ouro)),
          Text(nome, style: TextStyle(fontSize: topo ? 22 : 28, fontWeight: FontWeight.w900, color: Colors.white)),
        ]),
      );

  Widget _painel(Widget icone, String linha, String legenda, {bool topo = false}) => Container(
        width: 96,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0xE6101A45),
          border: Border.all(color: const Color(0xFF4F88E6), width: 1.6),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (topo) Text(linha, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white)),
          icone,
          Text(topo ? legenda : linha, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
          if (!topo) Text(legenda, style: const TextStyle(fontSize: 9.5, color: _lila)),
        ]),
      );

  Widget _degrau(int n, int atual, bool ouro, Color corLiga) {
    final aqui = n == atual;
    Widget lado() => Container(
          width: 46,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFB9B6CC), Color(0xFF6E6A8C)]),
            border: Border.all(color: const Color(0xFFD9D6EA), width: 1.2),
          ),
          child: const Icon(Icons.bar_chart_rounded, color: Color(0xFF2E2A4A), size: 22),
        );
    final centro = ouro
        ? Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFE09A0B)]),
              border: Border.all(color: aqui ? Colors.white : const Color(0xFFFFF2B0), width: aqui ? 2.5 : 1.6),
              boxShadow: [BoxShadow(color: const Color(0xFFF2B84B).withValues(alpha: aqui ? 0.95 : 0.6), blurRadius: aqui ? 20 : 12)],
            ),
            child: FittedBox(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.eco_rounded, color: Color(0xFF8A4E00), size: 20),
                const SizedBox(width: 12),
                Text('$n', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF3B2600))),
                const SizedBox(width: 12),
                const Icon(Icons.eco_rounded, color: Color(0xFF8A4E00), size: 20),
              ]),
            ),
          )
        : Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: aqui ? [Color.lerp(corLiga, const Color(0xFF6A3CE0), 0.5)!, const Color(0xFF3A1A8C)] : const [Color(0xFF5B2DC9), Color(0xFF2E1070)]),
              border: Border.all(color: aqui ? Colors.white : const Color(0xFF8E66F0), width: aqui ? 2.5 : 1.4),
              boxShadow: aqui ? const [BoxShadow(color: Color(0xCCB48CFF), blurRadius: 16)] : null,
            ),
            alignment: Alignment.center,
            child: FittedBox(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$n', style: const TextStyle(fontSize: 22, height: 1, fontWeight: FontWeight.w900, color: Colors.white)),
                Icon(Icons.keyboard_double_arrow_up_rounded, color: Colors.white.withValues(alpha: 0.6), size: 12),
              ]),
            ),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Row(children: [
          if (!ouro) lado() else const SizedBox(width: 30),
          Expanded(child: centro),
          if (!ouro) lado() else const SizedBox(width: 30),
        ]),
        if (aqui)
          Positioned(
            left: -10,
            top: 0,
            bottom: 0,
            child: Center(
              child: Pulso2(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: _ouro, border: Border.all(color: const Color(0xFF8A4E00))),
                  child: const Text('VOCÊ', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF3B2600))),
                ),
              ),
            ),
          ),
        if (ouro)
          Positioned(
            right: -14,
            top: -10,
            bottom: -10,
            width: 96,
            child: FittedBox(
              child: Container(
                width: 92,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xF0FFF6D6), border: Border.all(color: const Color(0xFFE09A0B), width: 1.6)),
                child: const Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Degrau de Ouro!', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF8A4E00))),
                  Text('Aqui você não desce de liga!', textAlign: TextAlign.center, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: Color(0xFF3B2600))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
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
