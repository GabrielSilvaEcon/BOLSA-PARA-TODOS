import 'dart:math' show max;

import 'aviso.dart';
import 'som.dart';
import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'cofres.dart' show arteCofre;

import 'replay.dart';

import 'package:flutter/services.dart';

import 'cla/cla_replay.dart';
import 'compartilhar.dart';
import 'confete.dart';
import 'escudo.dart';
import 'api.dart' show Api;
import 'mentor_tela.dart';
import 'perfil_jogador.dart' show TocarPerfil;
import 'subida_liga.dart' show celebrarSubida;
import 'comemoracao.dart' show comemoracaoDe;
import 'mesa/mesa_nativa.dart' show confrontoPartida;
import 'pecas_ouro.dart' show barlow;
import 'relatorio.dart' show AnaliseDesenhos;
import 'resultado_paineis.dart';
import 'resultado_palco.dart';

const _ouro = Color(0xFFFFC429);
const _azulEmpate = Color(0xFF5CC8FF);
const _vermelho = Color(0xFFFF4D6D);
const _verde = Color(0xFF26D07C);
const _lilas = Color(0xFFC8D6EE);

/// Tudo o que a tela de resultado mostra, calculado dos dados REAIS da partida (nada digitado à mão):
/// o veredito vem dos pontos contra o adversário (ou dos troféus, que o servidor já calculou com a mesma regra).
class ResultadoPartida {
  ResultadoPartida({
    required this.estado, required this.pnl, required this.pct, required this.pontos, required this.placar, required this.operacoes, required this.vitorias,
    required this.derrotas, required this.empates, required this.compras, required this.vendas, required this.ticker, required this.nome, required this.periodo,
    required this.variacao, required this.precoFinal, required this.velas, required this.trofeus, required this.xp, this.xpDobro = false, this.bruto, this.bonusPct, this.cartas = const [], this.retaFinal = false,
  });

  final String estado; // vitoria | empate | derrota
  final double? pnl, pct, pontos, variacao, precoFinal;

  /// Lucro das operações antes do bônus das linhas confirmadas e o bônus (%). Placar da partida = bruto + bônus = pnl.
  final double? bruto, bonusPct;

  /// Bônus de nível das cartas (já somado em [pnl]): [{setup, nome, nivel, pct, pnl, extra}], uma linha por operação aberta pelo sinal de uma carta.
  final List<Map<String, dynamic>> cartas;
  final List<Map<String, dynamic>> placar, operacoes;
  final int vitorias, derrotas, empates, compras, vendas;
  final String ticker, nome, periodo;
  final List<Map<String, dynamic>> velas;
  final Map? trofeus;
  final int? xp;

  /// Primeira vitória do dia: o XP veio em dobro.
  final bool xpDobro;

  /// O placar contou em dobro o lucro dos últimos 30 s (o dinheiro que entra no saldo não).
  final bool retaFinal;

  /// Só há tela de duelo quando existe adversário no placar (treino solo continua com o relatório de sempre).
  static bool temAdversario(Map<String, dynamic> fim) {
    final l = [for (final x in (fim['placar'] as List? ?? const [])) if (x is Map) x];
    return l.any((x) => x['voce'] == true) && l.any((x) => x['voce'] != true);
  }

  static String _estadoDe(List<Map<String, dynamic>> placar, Map? trofeus) {
    final r = trofeus?['resultado'];
    if (r == 'vitoria' || r == 'empate' || r == 'derrota') return '$r';
    double pt(Map x) => (x['pontos'] as num?)?.toDouble() ?? 0;
    final eu = placar.where((x) => x['voce'] == true).firstOrNull;
    final outros = placar.where((x) => x['voce'] != true).toList();
    if (eu == null || outros.isEmpty) return 'empate';
    final rival = outros.map(pt).reduce((a, b) => a > b ? a : b);
    if ((pt(eu) - rival).abs() < 0.05) return 'empate';
    return pt(eu) > rival ? 'vitoria' : 'derrota';
  }

  factory ResultadoPartida.de(Map<String, dynamic> fim, Map<String, dynamic> tela) {
    final res = (fim['resultado'] as Map?)?.cast<String, dynamic>() ?? const {};
    final fin = (res['fin'] as Map?) ?? const {};
    final placar = [for (final x in (fim['placar'] as List? ?? const [])) if (x is Map) x.cast<String, dynamic>()];
    final trofeus = fim['trofeus'] is Map ? fim['trofeus'] as Map : null;
    final meu = placar.where((x) => x['voce'] == true).firstOrNull;
    // operações: as do painel da mesa (já com quantidade e valor); se faltarem, as do resultado
    final doPainel = ((tela['mesa'] as Map?)?['operacoes'] as List?) ?? const [];
    final bruto = doPainel.isNotEmpty ? doPainel : ((res['operacoes'] as List?) ?? const []);
    final ops = <Map<String, dynamic>>[];
    for (final o in bruto) {
      if (o is! Map) continue;
      final val = (o['val'] ?? o['pnl']) as num?;
      ops.add({'direcao': '${o['direcao']}', 'q': o['q'], 'val': val?.toDouble() ?? 0.0});
    }
    final velas = [for (final c in (tela['candles'] as List? ?? const [])) if (c is Map) c.cast<String, dynamic>()];
    final rev = (fim['revelado'] as Map?) ?? const {};
    final reveladas = (tela['revelados'] as num?)?.toInt() ?? 0;
    final ini = (velas.length - reveladas).clamp(0, velas.length);
    double? variacao, preco;
    if (velas.isNotEmpty) {
      preco = (velas.last['c'] as num?)?.toDouble();
      final base = ini > 0 ? (velas[ini - 1]['c'] as num?)?.toDouble() : (velas.first['o'] as num?)?.toDouble();
      if (preco != null && base != null && base != 0) variacao = (preco / base - 1) * 100;
    }
    return ResultadoPartida(
      estado: _estadoDe(placar, trofeus),
      pnl: (fin['pnl'] as num?)?.toDouble(),
      bruto: (fin['pnl_bruto'] as num?)?.toDouble(),
      bonusPct: (fin['bonus_pct'] as num?)?.toDouble(),
      cartas: [for (final b in (fin['bonus_cartas'] as List? ?? const [])) if (b is Map) b.cast<String, dynamic>()],
      pct: (fin['pct_aposta'] as num?)?.toDouble(),
      pontos: (meu?['pontos'] as num?)?.toDouble() ?? (res['pontos'] as num?)?.toDouble(),
      placar: placar,
      operacoes: ops,
      vitorias: ops.where((o) => (o['val'] as double) > 0).length,
      derrotas: ops.where((o) => (o['val'] as double) < 0).length,
      empates: ops.where((o) => (o['val'] as double) == 0).length,
      compras: ops.where((o) => o['direcao'] == 'alta').length,
      vendas: ops.where((o) => o['direcao'] == 'baixa').length,
      ticker: '${rev['ticker'] ?? '—'}',
      nome: '${rev['nome'] ?? ''}',
      periodo: [if ('${rev['de'] ?? ''}'.isNotEmpty) '${rev['de']} a ${rev['ate']}', if ('${rev['tf_nome'] ?? ''}'.isNotEmpty) '${rev['tf_nome']}', if (rev['demo'] == true) tr('gráfico simulado')].join(' · '),
      variacao: variacao,
      precoFinal: preco,
      velas: velas.sublist(ini > 0 ? ini : 0),
      trofeus: trofeus,
      xp: ((fim['xp'] as Map?)?['xp'] as num?)?.toInt(),
      xpDobro: (fim['xp'] as Map?)?['dobro'] == true,
      retaFinal: res['reta_final'] is Map,
    );
  }

  /// Frase de apoio: depende do que aconteceu DE VERDADE (a derrota pode vir com lucro, a vitória com prejuízo).
  String get subtitulo {
    final lucro = (pnl ?? 0) > 0, prejuizo = (pnl ?? 0) < 0;
    switch (estado) {
      case 'vitoria':
        return prejuizo ? 'Você venceu no placar, mesmo com prejuízo: boa leitura!' : 'Você mostrou que entende do mercado!';
      case 'empate':
        return 'Duelo equilibrado. Na próxima, você leva!';
      default:
        return lucro ? 'Você lucrou, mas o adversário fez um placar maior. A próxima é sua!' : 'O mercado é assim… nem todo dia é de lucro!';
    }
  }

  /// "Por quê?": até 2 frases curtas tiradas dos dados reais da partida (placar, operações, movimento do ativo).
  /// Só explica: não muda pontos, troféus nem nada da partida.
  List<String> get motivos {
    final m = <String>[];
    final eu = placar.where((x) => x['voce'] == true).firstOrNull;
    final outros = [for (final x in placar) if (x['voce'] != true) (x['pontos'] as num?)?.toDouble() ?? 0.0];
    final meus = (eu?['pontos'] as num?)?.toDouble() ?? pontos;
    if (trofeus?['em_analise'] == true) m.add('Esta vitória está em análise de segurança. O prêmio fica guardado até a resposta.');
    if (trofeus?['sem_premio'] is num) m.add('Vocês já fizeram ${trofeus!['sem_premio']} duelos hoje. Os próximos entre vocês são só por diversão, sem prêmio.');
    final rivalParado = placar.any((x) => x['voce'] != true && x['operou'] == false);
    if (operacoes.isEmpty) {
      m.add('Você não abriu nenhuma operação: quem fica parado não vence.');
    } else if (rivalParado) {
      m.add('O adversário não abriu nenhuma operação: quem fica parado não vence.');
    } else if (meus != null && outros.isNotEmpty) {
      final rival = outros.reduce((a, b) => a > b ? a : b);
      final dif = (meus - rival).abs();
      if (dif >= 0.05) {
        m.add(meus > rival
            ? 'Seu placar (${moeda(meus)}) ficou ${moeda(dif, sinal: false)} acima do adversário. O placar é o lucro final em T\$.'
            : 'O adversário fez ${moeda(dif, sinal: false)} a mais que você. O placar é o lucro final em T\$.');
      }
    }
    final v = variacao;
    if (v != null && operacoes.isNotEmpty && v.abs() >= 0.3) {
      if (v > 0 && compras == 0) {
        m.add('O ativo subiu ${num1(v, sinal: false)}% e você só apostou na queda.');
      } else if (v < 0 && vendas == 0) {
        m.add('O ativo caiu ${num1(v, sinal: false)}% e você só apostou na alta.');
      }
    }
    if (m.length < 2 && operacoes.length >= 2) {
      final vals = [for (final o in operacoes) o['val'] as double];
      final pior = vals.reduce((a, b) => a < b ? a : b), melhor = vals.reduce((a, b) => a > b ? a : b);
      if (pior < 0 && pior.abs() > melhor.abs()) {
        m.add('A pior operação (${moeda(pior)}) pesou mais que a melhor: o stop ajuda a cortar a perda cedo.');
      } else if (melhor > 0) {
        m.add('Acertou $vitorias de ${operacoes.length} operações; a melhor rendeu ${moeda(melhor)}.');
      }
    }
    return m.take(2).toList();
  }

  String get rodape => switch (estado) {
        'vitoria' => 'Excelente desempenho! Continue evoluindo e conquiste novas recompensas!',
        'empate' => 'O equilíbrio também é parte da estratégia! Analise suas operações e volte ainda mais forte!',
        _ => 'Tudo bem! Isso faz parte do jogo. Aprenda com suas decisões e volte mais forte!',
      };

  static String moeda(num v, {bool sinal = true}) {
    final s = v.abs().toStringAsFixed(2).split('.');
    final b = StringBuffer();
    for (var i = 0; i < s[0].length; i++) {
      if (i > 0 && (s[0].length - i) % 3 == 0) b.write('.');
      b.write(s[0][i]);
    }
    final sg = v < 0 ? '−' : (sinal ? '+' : '');
    return '${sg}T\$ $b,${s[1]}';
  }

  static String num1(num v, {bool sinal = true}) => '${v > 0 && sinal ? '+' : (v < 0 ? '−' : '')}${v.abs().toStringAsFixed(1).replaceAll('.', ',')}';
}

/// Tela de resultado de um duelo em três páginas que se deslizam: Resultado (VITÓRIA / EMPATE / DERROTA, lucro, pontos, troféus, placar, divisão),
/// Operações (ativo, rosca, gráfico e sequência) e Análise (o gráfico com os desenhos ✔/✖). O botão Continuar fica sempre à vista.
class ResultadoPartidaTela extends StatefulWidget {
  const ResultadoPartidaTela({super.key, required this.r, required this.continuar, this.fim, this.tela, this.jogarNovamente, this.voltarAoMenu, this.api, this.salaId});
  final ResultadoPartida r;

  /// O duelo online, para mandar o replay no chat do clã.
  final String? salaId;

  /// Para os botões do Mentor (Aprender e Treino Gráfico). Sem ela, eles não aparecem.
  final Api? api;
  final VoidCallback continuar;

  /// Fim da partida: com os dois, o rodapé mostra "Voltar ao menu" e "Jogar novamente" no lugar de CONTINUAR.
  final VoidCallback? jogarNovamente, voltarAoMenu;

  /// Dados da partida para a página de análise (gráfico com os desenhos). Sem eles, a tela fica com duas páginas.
  final Map<String, dynamic>? fim, tela;

  @override
  State<ResultadoPartidaTela> createState() => _ResultadoPartidaTelaState();
}

class _ResultadoPartidaTelaState extends State<ResultadoPartidaTela> with SingleTickerProviderStateMixin {
  // Os números sobem até o valor final (lucro, pontos, troféus) e a barra da divisão anda de onde estava até onde chegou.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  bool _iniciou = false;
  bool _animar = true;
  ResultadoPartida get r => widget.r;

  /// Pontos de tela por ponto da tela aprovada: [_u] nos painéis e [_r] no palco (menor em telas baixas). Acertados a cada desenho.
  double _u = 1, _r = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciou) return;
    _iniciou = true;
    _animar = !MediaQuery.of(context).disableAnimations;          // quem desligou as animações no aparelho vê tudo pronto, sem confete
    if (!_animar) {
      _c.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _festaLiga());
      return;
    }
    _c.forward().whenComplete(_festaLiga);
    _vibrar();
  }

  /// Subiu de liga: os troféus terminam de contar e a festa toma a tela. Até ela aparecer, os botões esperam.
  late bool _esperaFesta = r.trofeus?['subiu'] == true;
  Future<void> _festaLiga() async {
    if (!_esperaFesta || !mounted) return;
    await celebrarSubida(context, r.trofeus!);
    if (mounted) setState(() => _esperaFesta = false);
  }

  /// O toque do resultado: vitória é forte e em dois tempos; empate e derrota são leves (a derrota não é castigo).
  Future<void> _vibrar() async {
    Som.tocar(r.estado == 'vitoria' ? 'vitoria' : (r.estado == 'empate' ? 'empate' : 'derrota'));
    if (r.estado == 'vitoria') {
      HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 260));
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  /// 0 a 1, com saída suave, dentro da janela [a, b] da animação (cada número entra um pouco depois do anterior).
  double _fase(double a, double b) => Curves.easeOutCubic.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Color get _cor => switch (r.estado) { 'vitoria' => _ouro, 'empate' => _azulEmpate, _ => _vermelho };

  /// Painel no visual da referência: cantos chanfrados, fundo azul-noite e borda neon com brilho.
  static ShapeDecoration _neon(Color borda, {double canto = 14, double brilho = 0.55}) => ShapeDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xEE112F7F), Color(0xF20C256C)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(canto), side: BorderSide(color: borda, width: 2)),
        shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: 14, spreadRadius: 0.5)],
      );

  Widget _caixa({required Widget child, Color? borda, EdgeInsets padding = const EdgeInsets.all(14)}) => Container(
        padding: padding,
        decoration: _neon(borda ?? const Color(0xFF2E8BFF)),
        child: child,
      );

  /// Título de seção com ícone (como "A PARTIDA NO GRÁFICO").
  Widget _secao(IconData ic, String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Row(children: [
          Icon(ic, color: const Color(0xFF4FC3FF), size: 22),
          const SizedBox(width: 8),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Colors.white)))),
        ]),
      );

  /// Bônus de nível das cartas: cada operação aberta pelo sinal de uma carta ganhou (ou deixou de perder) nível × 1%.
  Widget _bonusCartas() {
    const ouro = Color(0xFFFFCE48);
    return Container(
      key: const Key('bonus_cartas'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0x33FFCE48), Color(0x11FFCE48)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ouro.withValues(alpha: 0.7)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🃏 BÔNUS DOS SETUPS', style: TextStyle(color: ouro, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 4),
        for (final b in widget.r.cartas)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: Text('${b['nome'] ?? b['setup']} · nível ${b['nivel']} (${ResultadoPartida.num1((b['pct'] as num?)?.toDouble() ?? 0, sinal: false)}%)',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(((b['pnl'] as num?) ?? 0) >= 0 ? '+${ResultadoPartida.moeda((b['extra'] as num?) ?? 0, sinal: false)}' : '${ResultadoPartida.moeda((b['extra'] as num?) ?? 0, sinal: false)} a menos de prejuízo',
                    textAlign: TextAlign.right, style: const TextStyle(color: ouro, fontWeight: FontWeight.w900, fontSize: 13)),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _adversarios() {
    final lista = [...r.placar]..sort((a, b) => a['pos'] is num && b['pos'] is num ? (a['pos'] as num).compareTo(b['pos'] as num) : ((b['pontos'] as num?) ?? 0).compareTo((a['pontos'] as num?) ?? 0));
    return _caixa(
      borda: _cor,
      child: Column(children: [
        const Align(alignment: Alignment.centerLeft, child: Text('PLACAR DO DUELO', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white))),
        const SizedBox(height: 6),
        for (final (i, x) in lista.indexed)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: ShapeDecoration(
              color: x['voce'] == true ? _cor.withValues(alpha: 0.14) : const Color(0x66061433),
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: x['voce'] == true ? _cor : const Color(0x553F78D8), width: x['voce'] == true ? 1.8 : 1)),
              shadows: x['voce'] == true ? [BoxShadow(color: _cor.withValues(alpha: 0.4), blurRadius: 10)] : null,
            ),
            child: Row(children: [
              SizedBox(width: 26, child: Text('${x['pos'] ?? i + 1}º', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white))),
              Expanded(child: Text(x['voce'] == true ? 'Você' : '${x['rotulo'] ?? 'Adversário'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white))),
              if (x['ret_pct'] is num) Padding(padding: const EdgeInsets.only(right: 10), child: Text('${ResultadoPartida.num1(x['ret_pct'] as num)}%', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: (x['ret_pct'] as num) >= 0 ? _verde : _vermelho))),
              Text(ResultadoPartida.moeda(((_temLucro ? x['pnl'] : x['pontos']) as num?) ?? 0), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
            ]),
          ),
      ]),
    );
  }

  Widget _operacoes(BuildContext context) {
    final total = r.operacoes.length;
    Widget item(String rot, String v, Color c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Container(width: 13, height: 13, decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 6)])),
            const SizedBox(width: 10),
            Expanded(child: Text(rot, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white))),
            Text(v, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF6CC8FF))),
          ]),
        );
    return _caixa(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.trending_up_rounded, color: Color(0xFF4FC3FF), size: 26),
          const SizedBox(width: 8),
          const Expanded(child: Text('OPERAÇÕES REALIZADAS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white))),
        ]),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x5522C5A0), Color(0x330F417F)]),
            shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0xFF2EC6B0), width: 1.4)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.ticker, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white)),
            if (r.nome.isNotEmpty && r.nome.toUpperCase() != r.ticker.toUpperCase()) Text(r.nome, style: const TextStyle(fontSize: 12.5, color: _lilas)),
            if (r.periodo.isNotEmpty) Text(r.periodo, style: const TextStyle(fontSize: 14, color: _lilas)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: _mini('Variação no jogo', r.variacao == null ? '—' : '${ResultadoPartida.num1(r.variacao!)}%', (r.variacao ?? 0) >= 0 ? _verde : _vermelho)),
              const SizedBox(width: 8),
              Expanded(child: _mini('Preço final', r.precoFinal == null ? '—' : 'T\$ ${r.precoFinal!.toStringAsFixed(2).replaceAll('.', ',')}', Colors.white)),
            ]),
            if (r.operacoes.isNotEmpty) ...[
              const SizedBox(height: 8),
              _mini('Melhor operação', ResultadoPartida.moeda([for (final o in r.operacoes) o['val'] as double].reduce(max)), r.vitorias > 0 ? _verde : _vermelho),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(
            width: 112,
            height: 112,
            child: CustomPaint(
              painter: _Rosca(r.vitorias, r.derrotas, r.empates),
              child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$total', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white)),
                const Text('Operações', style: TextStyle(fontSize: 12, color: Colors.white)),
              ])),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: const Color(0x55061433), borderRadius: BorderRadius.circular(10)), child: Column(children: [item('Vitórias', '${r.vitorias}', _verde), item('Derrotas', '${r.derrotas}', _vermelho), item('Empates', '${r.empates}', const Color(0xFF8FA3D6))]))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _mini('Compras', '${r.compras}', const Color(0xFF4FE3FF), icone: Icons.shopping_cart_outlined)),
          const SizedBox(width: 8),
          Expanded(child: _mini('Vendas', '${r.vendas}', const Color(0xFFFF8FA3), icone: Icons.arrow_downward_rounded)),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: Row(children: [
            Icon(Icons.info_rounded, color: Color(0xFF4FC3FF), size: 22),
            SizedBox(width: 8),
            Expanded(child: Text('Placar = lucro das operações + bônus (linhas confirmadas e direção certa). Vence o maior placar.', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.white))),
          ]),
        ),
        if (r.velas.length > 2) ...[
          _secao(Icons.bar_chart_rounded, 'A PARTIDA NO GRÁFICO'),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: _neon(const Color(0xFF2E8BFF), canto: 10, brilho: 0.35),
            child: ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(height: 130, width: double.infinity, child: CustomPaint(painter: _Velas(r.velas)))),
          ),
          if (widget.tela != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('abrir_replay'),
                  onPressed: _replay,
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFC429), foregroundColor: const Color(0xFF2A1400), padding: const EdgeInsets.symmetric(vertical: 12)),
                  icon: const Icon(Icons.play_circle_fill_rounded),
                  label: const Text('VER REPLAY DA PARTIDA', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ),
          if (widget.fim != null && widget.tela != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('resultado_grafico'),
                  onPressed: () => _detalhe(context, 'Análise', [AnaliseDesenhos(fim: widget.fim!, tela: widget.tela!)]),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF7393C4)), padding: const EdgeInsets.symmetric(vertical: 12)),
                  icon: const Icon(Icons.draw_rounded),
                  label: const Text('VER ANÁLISE DOS DESENHOS', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ),
        ],
        if (total > 0) ...[
          _secao(Icons.format_list_bulleted_rounded, 'SEQUÊNCIA DAS OPERAÇÕES'),
          _Sequencia(ops: r.operacoes),
        ],
      ]),
    );
  }

  Widget _mini(String rot, String v, Color c, {IconData? icone}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: ShapeDecoration(color: const Color(0x66061433), shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Color(0x553F78D8)))),
        child: Row(children: [
          if (icone != null) Padding(padding: const EdgeInsets.only(right: 8), child: Icon(icone, color: c, size: 22)),
          Expanded(flex: 3, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(rot, style: const TextStyle(fontSize: 14, color: Colors.white)))),
          const SizedBox(width: 4),
          Flexible(flex: 2, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(v, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: c)))),
        ]),
      );

  Widget _divisao() {
    final t = r.trofeus!;
    final dv = (t['dv'] as Map?) ?? const {};
    final prox = dv['prox'] as Map?;
    final pct = ((dv['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final cor = Escudo.corDe(dv['cor']);
    return _caixa(
      borda: const Color(0xFFF7B334),
      child: Row(children: [
        Escudo.de(dv, tamanho: 58),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('SUA LIGA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _lilas)),
            Text('${dv['nome'] ?? t['divisao'] ?? ''}', style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Color.lerp(cor, Colors.white, 0.25))),
            if (t['subiu'] == true) const Text('Você subiu de liga!', style: TextStyle(fontWeight: FontWeight.w900, color: _ouro)),
            if (t['caiu'] == true) const Text('Você caiu de liga.', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFFF8FA3))),
          ]),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(prox == null ? 'Baleia: sem teto!' : 'Faltam ${dv['falta'] ?? 0} 🏆 para ${prox['nome']}', style: const TextStyle(fontSize: 11.5, color: Colors.white)),
            const SizedBox(height: 6),
            AnimatedBuilder(
              animation: _c,
              builder: (ctx, _) {
                final f = _fase(0.4, 1.0);
                final delta = (t['delta'] as num?)?.toInt() ?? 0;
                final total = ((t['t'] as num?) ?? 0).toInt();
                final ini = ((dv['min'] as num?) ?? 0).toInt();
                final larg = prox == null ? 1200 : (((prox['min'] as num?) ?? (ini + 1)).toInt() - ini);
                final antes = ((total - delta - ini) / larg).clamp(0.0, 1.0); // onde a barra estava antes da partida
                final agora = (antes + (pct - antes) * f).clamp(0.0, 1.0);
                final tro = (total - delta + delta * f).round();
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: agora, minHeight: 9, backgroundColor: Colors.white12, color: const Color(0xFFF7B334))),
                  const SizedBox(height: 3),
                  Text('🏆 $tro  (${delta >= 0 ? '+' : ''}$delta)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                ]);
              },
            ),
          ]),
        ),
      ]),
    );
  }

  /// Detalhes de um card (tocar no card abre): a mesma arena ao fundo e o conteúdo completo rolando dentro da moldura.
  void _detalhe(BuildContext context, String titulo, List<Widget> filhos) {
    Som.tocar('toque');
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => Scaffold(
        backgroundColor: const Color(0xFF0F2970),
        body: Stack(children: [
          const Positioned.fill(child: Image(image: AssetImage('assets/resultado/palco.webp'), fit: BoxFit.cover, alignment: Alignment.topCenter)),
          Positioned.fill(child: Container(color: const Color(0x99060B22))),
          SafeArea(
            child: Column(children: [
              Row(children: [
                IconButton(key: const Key('detalhe_voltar'), onPressed: () => Navigator.of(ctx).pop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                Text(titulo, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              ]),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(padding: const EdgeInsets.fromLTRB(4, 4, 4, 16), children: [Moldura(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: filhos))]),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    ));
  }

  // ------------------------------------------------------------------ tela única (como a referência)

  /// Avatares do duelo: o confronto da partida (global da mesa) e, na falta dele, a revanche que o servidor mandou.
  Object? get _avatarVoce => (confrontoPartida?['voce'] as Map?)?['avatar_img'];
  Object? get _avatarAdv => ((confrontoPartida?['adversarios'] as List?)?.whereType<Map>().firstOrNull)?['avatar_img'] ?? (r.trofeus?['revanche'] as Map?)?['avatar_img'];

  /// A comemoração de quem venceu esta partida.
  String get _comemoracao {
    final c = confrontoPartida, adv = (c?['adversarios'] as List?)?.whereType<Map>().firstOrNull;
    final Object? eu = c?['voce'], quem = r.estado == 'vitoria' ? eu : adv;
    return comemoracaoDe(quem is Map ? quem['comemoracao'] : null);
  }

  void _replay() {
    final advs = ((confrontoPartida?['adversarios'] as List?) ?? const []).whereType<Map>().toList(), rev = r.trofeus?['revanche'];
    abrirReplay(context, widget.tela!, titulo: r.ticker == '—' ? '' : r.ticker, estado: r.estado, eu: _avatarVoce, pessoas: advs.isEmpty && rev is Map ? [rev] : advs, noCla: widget.api == null || widget.salaId == null ? null : mandarReplayNoCla(widget.api!, widget.salaId!));
  }

  String get _nomeAdv {
    final c = ((confrontoPartida?['adversarios'] as List?)?.whereType<Map>().firstOrNull)?['nome'];
    if (c != null) return '$c';
    final o = r.placar.where((x) => x['voce'] != true).firstOrNull;
    return '${o?['rotulo'] ?? 'Adversário'}';
  }

  double _pontos(bool voce) {
    double pt(Map x) => (x['pontos'] as num?)?.toDouble() ?? 0;
    final l = [for (final x in r.placar) if ((x['voce'] == true) == voce) pt(x)];
    return l.isEmpty ? (voce ? r.pontos ?? 0 : 0) : l.reduce((a, b) => a > b ? a : b);
  }

  /// O servidor manda o lucro de verdade de todos? (o antigo só manda os pontos, em que a Reta Final conta em dobro)
  bool get _temLucro => r.placar.isNotEmpty && r.placar.every((x) => x['pnl'] is num);

  /// Embaixo do nome, o dinheiro que cada um ganhou ou perdeu de verdade. Quem vence é decidido pelos pontos, que dobram os últimos 30 s:
  /// eles aparecem na linha de baixo ([_avisoRetaFinal]).
  Widget _lucro(bool voce) {
    var v = _pontos(voce);
    if (_temLucro) {
      final deste = [for (final x in r.placar) if ((x['voce'] == true) == voce) x]..sort((a, b) => ((b['pontos'] as num?) ?? 0).compareTo((a['pontos'] as num?) ?? 0));
      v = (deste.firstOrNull?['pnl'] as num?)?.toDouble() ?? v;
    }
    final venceu = r.estado == (voce ? 'vitoria' : 'derrota');
    return Text(
      ResultadoPartida.moeda(v),
      key: Key(voce ? 'placar_voce' : 'placar_adv'),
      textScaler: TextScaler.noScaling,
      style: barlow((venceu ? 84 : (r.estado == 'empate' ? 76 : 74)) * _r, forte: true, cor: r.estado == 'empate' ? Colors.white : (venceu ? (v < 0 ? Colors.white : const Color(0xFF45D37C)) : const Color(0xFFB7C1CF)))
          .copyWith(shadows: [Shadow(color: const Color(0xB3000000), blurRadius: 5 * _r, offset: Offset(0, 4 * _r))]),
    );
  }

  String get _avisoRetaFinal => _temLucro
      ? 'Placar com Reta Final 2x: ${ResultadoPartida.num1(_pontos(true), sinal: false)} a ${ResultadoPartida.num1(_pontos(false), sinal: false)}'
      : 'inclui Reta Final 2x';

  void _abrirResultado() => _detalhe(context, 'Resultado', [
    if (r.cartas.isNotEmpty) ...[_bonusCartas(), const SizedBox(height: 12)],
    if (r.placar.length > 1) ...[_adversarios(), const SizedBox(height: 12)],
    _divisao(),
    const SizedBox(height: 12),
    for (final m in [...r.motivos, if ((r.xp ?? 0) > 0) '+${r.xp} XP${r.xpDobro ? ' (primeira vitória do dia: em dobro)' : ''}']) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $m', style: const TextStyle(fontSize: 13.5, height: 1.3, color: Colors.white))),
  ]);

  Widget _blocoLiga() {
    final u = _u, t = r.trofeus;
    if (t == null) {
      return PainelResultado(
        u: u,
        alt: 233,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Icon(Icons.bolt_rounded, color: _ouro, size: 96 * u),
          SizedBox(width: 18 * u),
          Text('XP', textScaler: TextScaler.noScaling, style: barlow(56 * u, forte: true, cor: const Color(0xFFE8B441))),
          SizedBox(width: 26 * u),
          Text(r.xp == null ? '—' : '+${(r.xp! * _fase(0.3, 0.9)).round()}', textScaler: TextScaler.noScaling, style: barlow(72 * u, forte: true, cor: Colors.white)),
        ]),
      );
    }
    final dv = (t['dv'] as Map?) ?? const {}, prox = dv['prox'] as Map?, f = _fase(0.4, 1.0);
    final pct = ((dv['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final delta = (t['delta'] as num?)?.toInt() ?? 0, total = ((t['t'] as num?) ?? 0).toInt(), ini = ((dv['min'] as num?) ?? 0).toInt();
    final larg = prox == null ? 1200 : (((prox['min'] as num?) ?? (ini + 1)).toInt() - ini);
    final antes = ((total - delta - ini) / larg).clamp(0.0, 1.0), d = (delta * f).round();
    final (nota, cor) = t['subiu'] == true
        ? ('Você subiu de liga!', _ouro)
        : (t['caiu'] == true ? ('Você caiu de liga.', const Color(0xFFFF8FA3)) : (prox == null ? 'Você está na maior liga!' : 'Faltam ${dv['falta'] ?? 0} para ${prox['nome']}', const Color(0xFFBAC4D1)));
    return PainelResultado(
      key: const Key('resultado_liga'),
      u: u,
      alt: 233,
      aoTocar: _abrirResultado,
      child: Stack(children: [
        Positioned(left: 32 * u, top: 20 * u, width: 194 * u, height: 194 * u, child: Escudo.de(dv, tamanho: 194 * u)),
        Positioned(left: 255 * u, right: 305 * u, top: 24 * u, height: 70 * u, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${dv['nome'] ?? t['divisao'] ?? ''}'.toUpperCase(), textScaler: TextScaler.noScaling, style: barlow(56 * u, forte: true, cor: const Color(0xFFEBB846))))),
        Positioned(
          right: 122 * u,
          top: 24 * u,
          height: 70 * u,
          child: Row(children: [
            Text('${d > 0 ? '+' : (d < 0 ? '−' : '')}${d.abs()}', key: const Key('resultado_trofeus'), textScaler: TextScaler.noScaling, style: barlow(56 * u, forte: true, cor: delta > 0 ? verdeResultado : (delta < 0 ? const Color(0xFFFF6B70) : Colors.white))),
            SizedBox(width: 12 * u),
            Image.asset('assets/ranking/icone_trofeu.webp', height: 58 * u, width: 58 * u, fit: BoxFit.contain),
          ]),
        ),
        Positioned(left: 254 * u, right: 122 * u, top: 105 * u, height: 42 * u, child: BarraLiga(u: u, antes: antes, agora: (antes + (pct - antes) * f).clamp(0.0, 1.0))),
        Positioned(left: 255 * u, right: 122 * u, top: 151 * u, height: 50 * u, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(nota, textScaler: TextScaler.noScaling, style: barlow(39 * u, cor: cor)))),
        Positioned(right: 32 * u, top: 0, bottom: 0, child: Center(child: DiscoAbrir(u: u, tam: 66))),
      ]),
    );
  }

  /// A última fileira: cofre, pontos do Pass, bônus dos setups e as operações. Sem cofre (derrota, empate ou espaços cheios), o lugar dele conta o que decidiu.
  Widget _blocoPremios(BuildContext context) {
    final u = _u, t = r.trofeus, cofre = t?['cofre'] is String ? '${t!['cofre']}' : null, pts = ((t?['passe'] as Map?)?['pts'] as num?)?.toInt(), motivo = r.motivos.firstOrNull;
    final bonus = r.cartas.fold<double>(0, (a, b) => a + (((b['extra'] as num?) ?? 0).toDouble()));
    final l = [
      if (cofre != null)
        (2, CartaoPremio(key: const Key('resultado_cofre'), u: u, arte: arteCofre(cofre), brilho: const Color(0xFF2F8DFF), valor: '+1', rotulo: 'COFRE'))
      else if (motivo != null)
        (3, CartaoDecidiu(key: const Key('resultado_decidiu'), u: u, texto: motivo, aoTocar: t == null ? null : _abrirResultado)),
      if (pts != null) (2, CartaoPremio(key: const Key('premio_passe'), u: u, arte: 'assets/resultado/bilhete.webp', brilho: const Color(0xFFEBA221), valor: '+$pts PTS', rotulo: 'PASS')),
      if (r.cartas.isNotEmpty)
        (2, CartaoPremio(key: const Key('premio_cartas'), u: u, arte: 'assets/resultado/monitor.webp', brilho: const Color(0xFF1FAE6E), valor: '+${ResultadoPartida.moeda(bonus, sinal: false)}', rotulo: 'SETUPS', aoTocar: () => _detalhe(context, 'Setups', [_bonusCartas()]))),
      (2, CartaoOperacoes(key: const Key('resultado_operacoes'), u: u, total: r.operacoes.length, acertos: r.vitorias, aoTocar: () => _detalhe(context, 'Operações', [_operacoes(context)]))),
    ];
    return Row(children: [
      for (final (i, (flex, w)) in l.indexed) ...[
        if (i > 0) SizedBox(width: 24 * u),
        Expanded(flex: flex, child: Transform.scale(scale: .6 + .4 * Curves.easeOutBack.transform(((_c.value - .45 - i * .1) / .3).clamp(0.0, 1.0)), child: w)),
      ],
    ]);
  }

  /// Linhas do Raio-X (como o resultado virou pontos), vindas do servidor em `fim.final.raiox`: [[rodada, [[título, texto], ...]], ...].
  /// As linhas de cada operação ficam de fora (elas já estão na página Operações).
  List<(String, String)> _linhasRaiox() {
    final out = <(String, String)>[];
    final rx = (widget.fim?['final'] as Map?)?['raiox'];
    if (rx is! List) return out;
    for (final rod in rx) {
      if (rod is! List || rod.length < 2 || rod[1] is! List) continue;
      for (final l in rod[1] as List) {
        if (l is! List || l.length < 2) continue;
        final k = '${l[0]}', v = '${l[1]}';
        if (k.startsWith('Operação ')) continue;
        out.add((k, v));
      }
    }
    return out;
  }

  Widget _raiox(List<(String, String)> linhas) => _caixa(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.manage_search_rounded, color: Color(0xFF4FC3FF), size: 26),
            SizedBox(width: 8),
            Expanded(child: Text('RAIO-X DA PARTIDA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white))),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 6),
            child: Text('Como o seu resultado virou o placar.', style: TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: _lilas)),
          ),
          for (final (k, v) in linhas)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: ShapeDecoration(color: const Color(0x66061433), shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Color(0x553F78D8)))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF4FC3FF), letterSpacing: .4)),
                const SizedBox(height: 4),
                Text(v, style: const TextStyle(fontSize: 14, height: 1.35, color: Colors.white)),
              ]),
            ),
        ]),
      );

  Map? _consultado;              // análise já consultada nesta tela: abre de novo sem perguntar ao servidor
  bool _consultando = false;

  Future<void> _abrirMentor(BuildContext context, Map mentor) async {
    Som.tocar('toque');
    if (mentor['bloqueado'] != true || _consultado != null) return abrirMentor(context, _consultado ?? mentor, api: widget.api);
    if (_consultando || widget.api == null) return;
    _consultando = true;
    try {
      final r = await consultarMentor(context, widget.api!, '${mentor['pid']}');
      if (r == null || !context.mounted) return;
      _consultado = r.dados;
      await abrirMentor(context, r.dados, api: widget.api, gratis: r.gratis);
    } catch (e) {
      if (context.mounted) avisar(context, '$e', tom: TomAviso.erro);
    } finally {
      _consultando = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mentor = widget.fim?['mentor'] is Map ? widget.fim!['mentor'] as Map : null;   // servidor novo: Mentor no lugar do Raio-X
    final raiox = mentor == null ? _linhasRaiox() : const <(String, String)>[];
    final abrirMentor = mentor != null
        ? () => _abrirMentor(context, mentor)
        : raiox.isNotEmpty
            ? () => _detalhe(context, 'Raio-X', [_raiox(raiox)])
            : null;
    const fundo = Color(0xFF112C6D);
    final duelo = widget.jogarNovamente != null && widget.voltarAoMenu != null, notas = ((mentor?['notas'] as List?) ?? const []).whereType<Map>().where((n) => n['valor'] is num).take(3).toList();
    final h = (r.trofeus?['revanche'] as Map?)?['h'];
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: fundo,
        body: AbsorbPointer(
          absorbing: _esperaFesta,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: LayoutBuilder(builder: (context, bc) {
                final u = _u = bc.maxWidth / 1189, topo = MediaQuery.paddingOf(context).top, base = MediaQuery.paddingOf(context).bottom * .6;
                final paineis = (1007 + (r.retaFinal ? 27 : 0)) * u, botoes = 190 * u + base;
                // o palco encolhe em tela baixa (até 2/3); se nem assim couber, a tela rola. Em tela alta, a sobra vira respiro entre os painéis
                final livre = bc.maxHeight - botoes - paineis, r0 = _r = (livre / PalcoResultado.altura).clamp(u * .66, u * 1.06);
                final folga = ((livre - PalcoResultado.altura * r0) / 4).clamp(0.0, 26 * u), desce = (topo - 118 * r0).clamp(0.0, 60.0);
                final adv = widget.api == null ? null : (Widget f) => TocarPerfil(api: widget.api!, h: h, child: f);
                return Stack(children: [
                  Column(children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Stack(children: [
                          // o chão da arena acompanha o tamanho do palco
                          Positioned(left: 0, right: 0, top: desce + 1153 * (r0 - u), child: const Image(image: AssetImage('assets/resultado/palco.webp'), fit: BoxFit.fitWidth, alignment: Alignment.topCenter)),
                          Positioned(left: 0, right: 0, top: desce + 1180 * r0, height: 330 * r0, child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000B1934), fundo])))),
                          Positioned(left: 0, right: 0, top: desce + 1508 * r0, bottom: 0, child: const ColoredBox(color: fundo)),
                          Padding(
                            padding: EdgeInsets.only(top: desce, bottom: 14 * u),
                            child: Column(children: [
                              PalcoResultado(estado: r.estado, avatarVoce: _avatarVoce, avatarAdv: _avatarAdv, nomeAdv: _nomeAdv, placar: _lucro, r: r0, animar: _animar, aoTocarAdv: adv, comemoracao: _comemoracao),
                              SizedBox(
                                height: (r.retaFinal ? 54 : 27) * u,
                                child: r.retaFinal ? Align(alignment: const Alignment(0, -.6), child: Text(_avisoRetaFinal, key: const Key('placar_reta_final'), textScaler: TextScaler.noScaling, style: barlow(33 * u, forte: true, cor: const Color(0xFFFFD663)))) : null,
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 64 * u),
                                child: AnimatedBuilder(
                                  animation: _c,
                                  builder: (context, _) => Column(children: [
                                    SizedBox(height: folga),
                                    PainelMentor(
                                      key: const Key('resultado_motivos'),
                                      u: u,
                                      notas: notas,
                                      fase: _fase(.5, 1),
                                      frase: abrirMentor == null ? 'Faça uma operação para o Mentor avaliar' : 'Veja o que decidiu a sua partida',
                                      gratis: mentor?['bloqueado'] == true && _consultado == null ? (mentor?['gratis'] as num?)?.toInt() : null,
                                      aoTocar: abrirMentor,
                                    ),
                                    SizedBox(height: 32 * u + folga),
                                    _blocoLiga(),
                                    SizedBox(height: 32 * u + folga),
                                    _blocoPremios(context),
                                  ]),
                                ),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(64 * u, 20 * u, 64 * u, 46 * u + base),
                      child: Row(children: [
                        if (duelo) ...[Expanded(flex: 243, child: _botao('Menu', Icons.home_rounded, widget.voltarAoMenu, key: const Key('resultado_menu'))), SizedBox(width: 32 * u)],
                        if (widget.tela != null) ...[Expanded(flex: 245, child: _botao('Replay', Icons.play_arrow_rounded, _replay, key: const Key('resultado_replay'))), SizedBox(width: 31 * u)],
                        Expanded(
                          flex: 511,
                          child: BotaoResultado(
                            key: Key(duelo ? 'resultado_jogar' : 'resultado_continuar'),
                            u: u,
                            cor: CorResultado.verde,
                            aoTocar: duelo ? widget.jogarNovamente : widget.continuar,
                            child: Text(duelo ? 'JOGAR DE NOVO' : 'CONTINUAR', textScaler: TextScaler.noScaling, style: barlow(53 * u, forte: true).copyWith(shadows: [Shadow(color: const Color(0x99003300), offset: Offset(0, 3 * u), blurRadius: 4 * u)])),
                          ),
                        ),
                      ]),
                    ),
                  ]),
                  if ((r.estado == 'vitoria' || (r.bruto ?? r.pnl ?? 0) > 0) && _animar) const Positioned.fill(child: IgnorePointer(child: ConfeteLeve())), // ganhou dinheiro: a festa é aqui, no resultado
                  Positioned(
                    right: 45 * u,
                    top: topo + 6 > 47 * u ? topo + 6 : 47 * u,
                    width: 110 * u,
                    child: Tooltip(message: 'Compartilhar o resultado', child: BotaoResultado(u: u, alt: 110, aoTocar: () => abrirCompartilhar(context, r, avatar: _avatarVoce, comemoracao: _comemoracao), child: Icon(Icons.share_rounded, color: const Color(0xFFDCE6F2), size: 62 * u))),
                  ),
                ]);
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _botao(String t, IconData ic, VoidCallback? f, {Key? key}) => BotaoResultado(
        key: key,
        u: _u,
        aoTocar: f,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, color: const Color(0xFFDCE6F2), size: 62 * _u),
          SizedBox(width: 10 * _u),
          Text(t, textScaler: TextScaler.noScaling, style: barlow(41 * _u, forte: true, cor: const Color(0xFFE8EEF6))),
        ]),
      );
}

/// Lista das operações: as 5 primeiras e "Ver todas" para abrir o resto, sem sair da tela.
class _Sequencia extends StatefulWidget {
  const _Sequencia({required this.ops});
  final List<Map<String, dynamic>> ops;

  @override
  State<_Sequencia> createState() => _SequenciaState();
}

class _SequenciaState extends State<_Sequencia> {
  bool _todas = false;

  @override
  Widget build(BuildContext context) {
    final lista = _todas ? widget.ops : widget.ops.take(5).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: const [
          SizedBox(width: 30),
          Expanded(child: Text('TIPO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _lilas))),
          SizedBox(width: 60, child: Text('QTD.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _lilas))),
          SizedBox(width: 96, child: Text('RESULTADO', textAlign: TextAlign.right, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _lilas))),
        ]),
      ),
      for (final o in lista)
        Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(color: const Color(0x55061433), borderRadius: BorderRadius.circular(6)),
          child: Row(children: [
            Icon(o['direcao'] == 'alta' ? Icons.arrow_circle_up_rounded : Icons.arrow_circle_down_rounded, size: 28, color: o['direcao'] == 'alta' ? _verde : _vermelho),
            const SizedBox(width: 8),
            Expanded(child: Text(o['direcao'] == 'alta' ? 'Compra' : 'Venda', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white))),
            SizedBox(width: 60, child: Text('${o['q'] ?? '—'}', style: const TextStyle(fontSize: 15, color: Colors.white))),
            SizedBox(
              width: 96,
              child: Text(ResultadoPartida.moeda(o['val'] as double), textAlign: TextAlign.right, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: (o['val'] as double) < 0 ? _vermelho : ((o['val'] as double) > 0 ? _verde : _lilas))),
            ),
          ]),
        ),
      if (widget.ops.length > 5)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: () => setState(() => _todas = !_todas), child: Text(_todas ? 'Mostrar menos' : 'Ver todas as operações (${widget.ops.length})  →', style: const TextStyle(color: Color(0xFF9BBFFF), fontSize: 12.5))),
        ),
    ]);
  }
}

class _Rosca extends CustomPainter {
  _Rosca(this.v, this.d, this.e);
  final int v, d, e;

  @override
  void paint(Canvas c, Size s) {
    final total = v + d + e;
    final rect = Rect.fromLTWH(6, 6, s.width - 12, s.height - 12);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..color = Colors.white12;
    c.drawArc(rect, 0, 6.2832, false, base);
    if (total == 0) return;
    var ang = -1.5708;
    for (final (n, cor) in [(v, _verde), (d, _vermelho), (e, const Color(0xFF8FA3D6))]) {
      if (n == 0) continue;
      final varre = 6.2832 * n / total;
      c.drawArc(rect, ang, varre - (total > n ? 0.06 : 0), false, Paint()..style = PaintingStyle.stroke..strokeWidth = 9..strokeCap = StrokeCap.butt..color = cor);
      ang += varre;
    }
  }

  @override
  bool shouldRepaint(_Rosca o) => o.v != v || o.d != d || o.e != e;
}

/// Mini gráfico de velas da partida (só o trecho jogado), desenhado aqui mesmo: leve e sem depender do gráfico da mesa.
class _Velas extends CustomPainter {
  _Velas(this.velas);
  final List<Map<String, dynamic>> velas;

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0x66061633));
    final lista = velas.length > 90 ? velas.sublist(velas.length - 90) : velas;
    double hi = -1e18, lo = 1e18;
    for (final v in lista) {
      hi = hi > ((v['h'] as num?) ?? 0).toDouble() ? hi : ((v['h'] as num?) ?? 0).toDouble();
      lo = lo < ((v['l'] as num?) ?? 0).toDouble() ? lo : ((v['l'] as num?) ?? 0).toDouble();
    }
    if (hi <= lo) return;
    double y(double p) => 6 + (hi - p) / (hi - lo) * (s.height - 12);
    final w = s.width / lista.length;
    for (final (i, v) in lista.indexed) {
      final o = (v['o'] as num).toDouble(), cl = (v['c'] as num).toDouble(), h = (v['h'] as num).toDouble(), l = (v['l'] as num).toDouble();
      final cor = cl >= o ? _verde : _vermelho;
      final x = i * w + w / 2;
      c.drawLine(Offset(x, y(h)), Offset(x, y(l)), Paint()..color = cor..strokeWidth = 1);
      final top = y(o > cl ? o : cl), base = y(o > cl ? cl : o);
      c.drawRect(Rect.fromLTRB(x - w * 0.33, top, x + w * 0.33, base < top + 1 ? top + 1 : base), Paint()..color = cor);
    }
  }

  @override
  bool shouldRepaint(_Velas o) => o.velas != velas;
}


/// Moldura neon (arte) que estica com o conteúdo: azul no Resultado, roxa nas outras páginas.
class Moldura extends StatelessWidget {
  const Moldura({super.key, required this.child, this.roxa = true, this.card = false});
  final Widget child;
  final bool roxa, card;   // card do carrossel: conteúdo bem dentro do aro

  @override
  Widget build(BuildContext context) => Container(
        padding: card ? const EdgeInsets.fromLTRB(40, 50, 40, 46) : const EdgeInsets.fromLTRB(14, 24, 14, 24),   // card: dentro do aro da arte (~47 px)
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(roxa ? 'assets/resultado/moldura_roxa.webp' : 'assets/resultado/moldura_azul.webp'),
            centerSlice: roxa ? const Rect.fromLTRB(150 / 3.2, 150 / 3.2, 830 / 3.2, 1252 / 3.2) : const Rect.fromLTRB(150 / 3.2, 150 / 3.2, 797 / 3.2, 1228 / 3.2), // em pontos da tela (pixels da arte / escala)
            scale: 3.2,
          ),
        ),
        child: child,
      );
}
