import 'som.dart';
import 'package:flutter/material.dart';

import 'replay.dart';

import 'package:flutter/services.dart';

import 'animacoes.dart';
import 'compartilhar.dart';
import 'confete.dart';
import 'escudo.dart';
import 'api.dart' show Api;
import 'escola/controle.dart' show ProgressoEscola;
import 'escola/escola.dart' show ModuloGraficoTela, PartidaGuiadaTela;
import 'mentor_tela.dart';
import 'relatorio.dart' show AnaliseDesenhos;

const _ouro = Color(0xFFFFC93C);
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
    required this.variacao, required this.precoFinal, required this.velas, required this.trofeus, required this.xp, this.bruto, this.bonusPct, this.cartas = const [],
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
      periodo: [if ('${rev['de'] ?? ''}'.isNotEmpty) '${rev['de']} a ${rev['ate']}', if ('${rev['tf_nome'] ?? ''}'.isNotEmpty) '${rev['tf_nome']}'].join(' · '),
      variacao: variacao,
      precoFinal: preco,
      velas: velas.sublist(ini > 0 ? ini : 0),
      trofeus: trofeus,
      xp: ((fim['xp'] as Map?)?['xp'] as num?)?.toInt(),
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
    if (operacoes.isEmpty) {
      m.add('Você não abriu nenhuma operação: sem operar, o placar fica em zero.');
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
/// Operações (ativo, rosca, gráfico e sequência) e Análise (o gráfico real com os desenhos ✔/✖). O botão Continuar fica sempre à vista.
class ResultadoPartidaTela extends StatefulWidget {
  const ResultadoPartidaTela({super.key, required this.r, required this.continuar, this.fim, this.tela, this.jogarNovamente, this.voltarAoMenu, this.api});
  final ResultadoPartida r;

  /// Para o botão do Mentor "Treinar isso na Escola". Sem ela, o botão não aparece.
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
  final _pc = PageController(viewportFraction: 0.93);
  final _chaveTela = GlobalKey();
  List<(String, List<Widget>)> _paginasAtuais = const [];

  /// Compartilha a tela do carrossel INTEIRA (também a parte de baixo, que não cabe na tela) com um texto próprio para cada tela.
  Future<void> _compartilharPagina(BuildContext context) {
    final (tipo, filhos) = _paginasAtuais[_pag.clamp(0, _paginasAtuais.length - 1)];
    return compartilharConteudo(context, filhos, textoDaTela(tipo, r));
  }
  // Os números sobem até o valor final (lucro, pontos, troféus) e a barra da divisão anda de onde estava até onde chegou.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  int _pag = 0;
  bool _iniciou = false;
  bool _animar = true;
  ResultadoPartida get r => widget.r;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciou) return;
    _iniciou = true;
    _animar = !MediaQuery.of(context).disableAnimations;          // quem desligou as animações no aparelho vê tudo pronto, sem confete
    if (!_animar) {
      _c.value = 1;
      return;
    }
    _c.forward();
    _vibrar();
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
    _pc.dispose();
    _c.dispose();
    super.dispose();
  }

  Color get _cor => switch (r.estado) { 'vitoria' => _ouro, 'empate' => _azulEmpate, _ => _vermelho };

  /// Painel no visual da referência: cantos chanfrados, fundo azul-noite e borda neon com brilho.
  static ShapeDecoration _neon(Color borda, {double canto = 14, double brilho = 0.55}) => ShapeDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xEE0D1E4A), Color(0xF2071233)]),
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

  Widget _numero(IconData ic, String rot, String valor, Color c, {String? nota}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: _neon(c, canto: 12),
          child: Column(children: [
            Icon(ic, color: c, size: 26),
            const SizedBox(height: 4),
            FittedBox(child: Text(rot, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white))),
            Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 8), color: Colors.white12),
            FittedBox(child: Text(valor, style: TextStyle(fontFamily: 'Baloo2', fontSize: 24, fontWeight: FontWeight.w900, color: c, shadows: [Shadow(color: c.withValues(alpha: 0.6), blurRadius: 8)]))),
            if (nota != null) FittedBox(child: Text(nota, style: const TextStyle(fontSize: 11, color: Colors.white))),
          ]),
        ),
      );

  /// Bônus de nível das cartas: cada operação aberta pelo sinal de uma carta ganhou (ou deixou de perder) nível × 1%.
  Widget _bonusCartas() {
    const ouro = Color(0xFFFFD76A);
    return Container(
      key: const Key('bonus_cartas'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0x33FFD76A), Color(0x11FFD76A)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ouro.withValues(alpha: 0.7)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🃏 BÔNUS DAS CARTAS', style: TextStyle(color: ouro, fontWeight: FontWeight.w900, letterSpacing: 1)),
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
    final lista = [...r.placar]..sort((a, b) => ((b['pontos'] as num?) ?? 0).compareTo((a['pontos'] as num?) ?? 0));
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
              SizedBox(width: 26, child: Text('${i + 1}º', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white))),
              Expanded(child: Text(x['voce'] == true ? 'Você' : '${x['rotulo'] ?? 'Adversário'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white))),
              if (x['ret_pct'] is num) Padding(padding: const EdgeInsets.only(right: 10), child: Text('${ResultadoPartida.num1(x['ret_pct'] as num)}%', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: (x['ret_pct'] as num) >= 0 ? _verde : _vermelho))),
              Text(ResultadoPartida.moeda((x['pontos'] as num?) ?? 0), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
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
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x5522C5A0), Color(0x330B3A4A)]),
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
                  onPressed: () => abrirReplay(context, widget.tela!, titulo: r.ticker == '—' ? '' : r.ticker),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFC93C), foregroundColor: const Color(0xFF2A1400), padding: const EdgeInsets.symmetric(vertical: 12)),
                  icon: const Icon(Icons.play_circle_fill_rounded),
                  label: const Text('VER REPLAY DA PARTIDA', style: TextStyle(fontWeight: FontWeight.w900)),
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
      borda: const Color(0xFFF2B84B),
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
            Text(prox == null ? 'Lenda: sem teto!' : 'Faltam ${dv['falta'] ?? 0} 🏆 para ${prox['nome']}', style: const TextStyle(fontSize: 11.5, color: Colors.white)),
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
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: agora, minHeight: 9, backgroundColor: Colors.white12, color: const Color(0xFFF2B84B))),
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

  Widget _pagina(List<Widget> filhos) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.fromLTRB(4, 0, 4, 12), children: filhos),
        ),
      );

  List<Widget> _filhosResultado(BuildContext context) {
    final trofeus = r.trofeus;
    final delta = (trofeus?['delta'] as num?)?.toInt();
    final topo = switch (r.estado) { 'vitoria' => 'titulo_vitoria', 'empate' => 'titulo_empate', _ => 'titulo_derrota' };
    var ordem = 0;
    final topoTela = MediaQuery.sizeOf(context).height;
    return [
      SizedBox(height: (topoTela * 0.13).clamp(40.0, 140.0)),   // o touro e o urso do fundo ficam à mostra em cima da faixa
      Entrada(
        ordem: ordem++,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Image.asset('assets/resultado/$topo.webp', width: double.infinity, fit: BoxFit.fitWidth)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(r.subtitulo, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontStyle: FontStyle.italic, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
      ),
      const SizedBox(height: 12),
      Entrada(
        ordem: ordem++,
        child: Moldura(
          roxa: false,
          child: AnimatedBuilder(
            animation: _c,
            builder: (ctx, _) {
              final lucro = r.pnl ?? r.bruto;
              final cl = (lucro ?? 0) < 0 ? _vermelho : _verde;
              return Column(children: [
                const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('🏆', style: TextStyle(fontSize: 22)),
                  SizedBox(width: 8),
                  Text('RESULTADO', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1, color: Color(0xFFBFD8FF))),
                ]),
                const SizedBox(height: 8),
                Text((lucro ?? 0) < 0 ? 'Seu prejuízo' : 'Seu lucro', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                FittedBox(
                  child: Text(lucro == null ? '—' : ResultadoPartida.moeda(lucro * _fase(0.0, 0.6)),
                      key: const Key('resultado_lucro'),
                      style: TextStyle(fontFamily: 'Baloo2', fontSize: 44, height: 1.1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: cl, shadows: [Shadow(color: cl.withValues(alpha: 0.7), blurRadius: 14)])),
                ),
                const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _numero(Icons.star_rounded, 'BÔNUS DA ESTRATÉGIA', r.bonusPct == null ? '—' : '+${ResultadoPartida.num1(r.bonusPct! * _fase(0.15, 0.75), sinal: false)}%', const Color(0xFF4FC3FF),
                        nota: r.bruto == null ? null : 'operações ${ResultadoPartida.moeda(r.bruto!)}'),
                    const SizedBox(width: 8),
                    if (delta != null)
                      _numero(Icons.emoji_events_rounded, 'TROFÉUS', () {
                        final v = (delta * _fase(0.3, 0.9)).round();
                        return '${v >= 0 ? '+' : ''}$v';
                      }(), delta >= 0 ? const Color(0xFFF2B84B) : const Color(0xFFFF8FA3))
                    else
                      _numero(Icons.bolt_rounded, 'XP', r.xp == null ? '—' : '+${(r.xp! * _fase(0.3, 0.9)).round()}', const Color(0xFFF2B84B), nota: r.xp == 0 ? 'limite do dia' : null),
                  ]),
                ),
              ]);
            },
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (r.cartas.isNotEmpty) ...[Entrada(ordem: ordem++, child: _bonusCartas()), const SizedBox(height: 12)],
      if (r.placar.length > 1) ...[Entrada(ordem: ordem++, child: _adversarios()), const SizedBox(height: 12)],
      if (trofeus != null) ...[Entrada(ordem: ordem++, child: _divisao()), const SizedBox(height: 12)],
      MolduraMentor(
        child: r.motivos.isEmpty
            ? Text(r.rodape, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white))
            : Column(key: const Key('resultado_motivos'), crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                const Text('💡 MENTOR', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1, color: Color(0xFFFFD34A))),
                for (final t in r.motivos) Text('• $t', style: const TextStyle(fontSize: 12.5, height: 1.3, color: Colors.white)),
              ]),
      ),
    ];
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

  void _treinar(BuildContext context, Map e) {
    final api = widget.api!;
    final prog = ProgressoEscola(api);
    final nav = Navigator.of(context, rootNavigator: true);
    if (e['modulo'] == 'grafico') {
      nav.push(MaterialPageRoute<bool>(builder: (_) => ModuloGraficoTela(progresso: prog, comecaEm: '${e['passo']}')));
    } else {
      nav.push(MaterialPageRoute<void>(builder: (_) => PartidaGuiadaTela(api: api, progresso: prog, foco: '${e['passo']}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final temAnalise = widget.fim != null && widget.tela != null;
    final mentor = widget.fim?['mentor'] is Map ? widget.fim!['mentor'] as Map : null;   // servidor novo: Mentor no lugar do Raio-X
    final raiox = mentor == null ? _linhasRaiox() : const <(String, String)>[];
    // cada tela do carrossel: o tipo (para o texto do compartilhar) e o conteúdo (o mesmo vai inteiro na imagem compartilhada)
    final paginas = <(String, List<Widget>)>[
      ('resultado', _filhosResultado(context)),
      ('operacoes', [const SizedBox(height: 10), Moldura(child: _operacoes(context))]),
      if (temAnalise) ('analise', [const SizedBox(height: 10), Moldura(child: AnaliseDesenhos(fim: widget.fim!, tela: widget.tela!))]),
      if (mentor != null) ('mentor', [const SizedBox(height: 10), MentorPartida(dados: mentor, aoTreinar: widget.api == null ? null : (e) => _treinar(context, e))])
      else if (raiox.isNotEmpty) ('raiox', [const SizedBox(height: 10), _raiox(raiox)]),
    ];
    _paginasAtuais = paginas;
    final nomes = ['Resultado', 'Operações', if (temAnalise) 'Análise', if (mentor != null) 'Mentor' else if (raiox.isNotEmpty) 'Raio-X'];
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A1638),
        body: Stack(children: [
          const Positioned.fill(child: Image(image: AssetImage('assets/resultado/arena.webp'), fit: BoxFit.cover, alignment: Alignment.topCenter)),
          SafeArea(
          child: Column(children: [
            Expanded(
              child: RepaintBoundary(
                key: _chaveTela,
                child: DecoratedBox(
                decoration: const BoxDecoration(color: Color(0x00000000)),
                child: PageView(
                controller: _pc,
                onPageChanged: (i) => setState(() => _pag = i),
                children: [for (final (_, f) in paginas) _pagina(f)],
              ),
              ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      for (final (i, n) in nomes.indexed)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _pc.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOut),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
                              child: Column(children: [
                                Text(n, style: TextStyle(fontSize: 12.5, fontWeight: _pag == i ? FontWeight.w900 : FontWeight.w600, color: _pag == i ? _cor : _lilas)),
                                const SizedBox(height: 4),
                                AnimatedContainer(duration: const Duration(milliseconds: 200), height: 4, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: _pag == i ? _cor : Colors.white24)),
                              ]),
                            ),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 6),
                    if (widget.jogarNovamente != null && widget.voltarAoMenu != null)
                      Row(children: [
                        Expanded(
                          child: SizedBox(
                            height: 54,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, backgroundColor: const Color(0xCC0A1F47), side: const BorderSide(color: Color(0xFF5C9AFF), width: 2), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
                              onPressed: widget.voltarAoMenu,
                              icon: const Icon(Icons.home_rounded),
                              label: const FittedBox(child: Text('Voltar ao menu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 54,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF12A83C), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
                              onPressed: widget.jogarNovamente,
                              icon: const Icon(Icons.replay_rounded),
                              label: const FittedBox(child: Text('Jogar novamente', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                            ),
                          ),
                        ),
                      ])
                    else
                      Semantics(
                        button: true,
                        label: 'CONTINUAR',
                        child: GestureDetector(
                          key: const Key('resultado_continuar'),
                          onTap: () {
                            Som.tocar('toque');
                            widget.continuar();
                          },
                          child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 74), child: Image.asset('assets/resultado/botao_continuar.webp', fit: BoxFit.contain)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
          if ((r.estado == 'vitoria' || (r.bruto ?? r.pnl ?? 0) > 0) && _animar) const Positioned.fill(child: ConfeteLeve()),   // ganhou dinheiro: a festa é aqui, no resultado
          Positioned(
            left: 10,
            top: 8,
            child: SafeArea(
              child: Material(
                color: const Color(0x66000000),
                shape: const CircleBorder(),
                child: IconButton(tooltip: 'Compartilhar o resultado', onPressed: () => _pag == 0 ? abrirCompartilhar(context, r) : _compartilharPagina(context), icon: const Icon(Icons.ios_share_rounded, color: Colors.white)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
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
  const Moldura({super.key, required this.child, this.roxa = true});
  final Widget child;
  final bool roxa;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(roxa ? 'assets/resultado/moldura_roxa.webp' : 'assets/resultado/moldura_azul.webp'),
            centerSlice: roxa ? const Rect.fromLTRB(150, 150, 830, 1252) : const Rect.fromLTRB(150, 150, 797, 1228),
            scale: 3.2,
          ),
        ),
        child: child,
      );
}

/// Caixa do Mentor (arte): o mascote no círculo à esquerda e o texto ao lado.
class MolduraMentor extends StatelessWidget {
  const MolduraMentor({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1938 / 608,
        child: LayoutBuilder(builder: (ctx, c) {
          final w = c.maxWidth, h = c.maxHeight;
          return Stack(children: [
            Positioned.fill(child: Image.asset('assets/resultado/moldura_mentor.webp', fit: BoxFit.fill)),
            Positioned(
              left: w * 0.075,
              top: h * 0.2,
              width: h * 0.6,
              height: h * 0.6,
              child: ClipOval(child: Image.asset('assets/home/mascote_principal.webp', fit: BoxFit.cover)),
            ),
            Positioned(
              left: w * 0.355,
              right: w * 0.05,
              top: h * 0.14,
              bottom: h * 0.14,
              child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: SizedBox(width: w * 0.595, child: child))),
            ),
          ]);
        }),
      );
}
