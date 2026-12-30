import 'package:flutter/material.dart' hide Semantics, Text;

import 'grafico_velas.dart' show numBr;
import 'idioma/idioma.dart' show tr;
import 'idioma/pecas.dart';
import 'pecas_ouro.dart';

/// Verde a partir de 70, amarelo a partir de 40, vermelho abaixo; cinza quando não deu para concluir.
Color corNota(num? v) => v == null ? cinzaLetra : (v >= 70 ? verdeNum : (v >= 40 ? amareloNum : vermelhoNum));

const _qualidades = {'boa': ('BOA DECISÃO', verdeNum), 'regular': ('DECISÃO REGULAR', amareloNum), 'ruim': ('DECISÃO RUIM', vermelhoNum)};
const _saidas = {'manual': 'Você encerrou', 'stop': 'Stop', 'stop_movel': 'Stop móvel', 'alvo': 'Alvo', 'fim': 'Fim da partida', 'limite': 'Limite de perda'};
const _curtos = {'leitura': 'Leitura', 'entrada': 'Entrada', 'risco': 'Risco', 'execucao': 'Execução'};

/// Uma operação analisada pelo Mentor. Fechada: lado, resultado, qualidade da decisão e as quatro notas. Aberta: o gráfico como estava na hora da
/// entrada, os números medidos e os fatos de cada dimensão, cada um com o candle em que dá para conferir. A tela só desenha o que o servidor mandou.
class OperacaoMentor extends StatefulWidget {
  const OperacaoMentor({super.key, required this.u, required this.op, this.aberta = false});
  final double u;
  final Map op;
  final bool aberta;
  @override
  State<OperacaoMentor> createState() => _OperacaoMentorState();
}

class _OperacaoMentorState extends State<OperacaoMentor> {
  late bool _aberta = widget.aberta;
  double get u => widget.u;
  Map get op => widget.op;
  Map get med => op['med'] is Map ? op['med'] as Map : const {};

  static String _preco(num v) => numBr(v, v != 0 && v.abs() < 1 ? 4 : 2);
  static String _pct(num v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${numBr(v.abs(), 2)}%';

  List<Map> _mapas(Object? l) => [for (final x in l is List ? l : const []) if (x is Map) x];

  @override
  Widget build(BuildContext context) {
    final compra = med['direcao'] == 'alta', pct = ((med['peso_pct'] ?? med['pct']) as num?) ?? 0, q = _qualidades[op['qualidade']], dims = _mapas(op['dims']);
    return PainelOuro(
      u: u,
      child: Padding(
        padding: EdgeInsets.fromLTRB(44 * u, 30 * u, 44 * u, 30 * u),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            button: true,
            child: InkWell(
              key: Key('mentor_op_${op['n']}'),
              onTap: () => setState(() => _aberta = !_aberta),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(children: [
                        Text('OPERAÇÃO ${op['n']}', style: barlow(54 * u, forte: true, cor: ouroLetra)),
                        SizedBox(width: 24 * u),
                        Text(compra ? 'COMPRA' : 'VENDA', style: barlow(46 * u, forte: true, cor: compra ? verdeNum : vermelhoNum)),
                        SizedBox(width: 24 * u),
                        Text(_pct(pct), style: barlow(46 * u, forte: true, cor: pct > 0 ? verdeNum : pct < 0 ? vermelhoNum : cinzaLetra)),
                      ]),
                    ),
                  ),
                  SizedBox(width: 16 * u),
                  Icon(_aberta ? Icons.expand_less : Icons.expand_more, size: 84 * u, color: ouroLetra),
                ]),
                SizedBox(height: 8 * u),
                if (q != null) Text(q.$1, style: barlow(46 * u, forte: true, cor: q.$2)),
                Text('${op['veredito'] ?? ''}', style: barlow(46 * u)),
                SizedBox(height: 22 * u),
                Row(children: [for (final d in dims) Expanded(child: _nota(d))]),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            alignment: Alignment.topCenter,
            child: _aberta ? _detalhes(dims) : const SizedBox(width: double.infinity),
          ),
        ]),
      ),
    );
  }

  Widget _nota(Map d) {
    final v = d['nota'] as num?;
    return Column(children: [
      Text(v == null ? '—' : '${v.round()}', textScaler: TextScaler.noScaling, style: barlow(66 * u, forte: true, cor: corNota(v))),
      FittedBox(fit: BoxFit.scaleDown, child: Text(_curtos[d['id']] ?? '${d['nome']}', style: barlow(40 * u, cor: cinzaLetra))),
    ]);
  }

  Widget _detalhes(List<Map> dims) {
    final mini = op['mini'], cen = [for (final x in op['cenario'] is List ? op['cenario'] as List : const []) '$x'], depois = op['depois'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (mini is Map && mini['velas'] is List && (mini['velas'] as List).length > 1) ...[
        _titulo('O GRÁFICO NA HORA DA ENTRADA'),
        SizedBox(height: 14 * u),
        SizedBox(height: 420 * u, width: double.infinity, child: CustomPaint(key: Key('mentor_mini_${op['n']}'), painter: PintorMini(mini, u))),
        SizedBox(height: 14 * u),
        Wrap(spacing: 28 * u, children: [
          _legenda('Entrada', Colors.white),
          if (mini['stop'] is num) _legenda('Stop', vermelhoNum),
          if (mini['alvo'] is num) _legenda('Alvo', verdeNum),
          if (mini['media'] is num) _legenda('Média', amareloNum),
        ]),
        if (cen.isNotEmpty) ...[SizedBox(height: 10 * u), TextoLivre([for (final x in cen) tr(x)].join(' · '), style: barlow(42 * u, cor: cinzaLetra))],
      ],
      _titulo('OS NÚMEROS'),
      SizedBox(height: 8 * u),
      for (final (n, v) in _numeros()) _linha(n, v),
      for (final d in dims) ...[
        _titulo('${d['nome']}'.toUpperCase()),
        for (final f in _mapas(d['fatos'])) _fato(f),
      ],
      if (depois != null) ...[_titulo('O QUE VEIO DEPOIS'), SizedBox(height: 8 * u), Text('$depois', style: barlow(44 * u, cor: cinzaLetra))],
    ]);
  }

  List<(String, String)> _numeros() {
    num? n(String k) => med[k] as num?;
    String seg(num s) => s >= 60 ? '${s ~/ 60} min ${(s % 60).round()} s' : '${s.round()} s';
    return [
      if (n('entrada') != null && n('saida') != null) ...[('Preço de entrada', _preco(n('entrada')!)), ('Preço de saída', _preco(n('saida')!))],
      if (n('stop_ini') != null || n('alvo_ini') != null) ('Stop e alvo do plano', '${n('stop_ini') == null ? '—' : _preco(n('stop_ini')!)} / ${n('alvo_ini') == null ? '—' : _preco(n('alvo_ini')!)}'),
      if (n('rr_plano') != null) ('Retorno planejado para cada 1 de risco', numBr(n('rr_plano')!, 1)),
      if (n('r_real') != null) ('Retorno realizado para cada 1 de risco', '${n('r_real')! < 0 ? '−' : ''}${numBr(n('r_real')!.abs(), 1)}'),
      if (n('risco') != null) ('Saldo em risco', '${numBr(n('risco')! * 100, 1)}%'),
      if (n('favor_pct') != null) ('Máximo a favor', _pct(n('favor_pct')!)),
      if (n('contra_pct') != null) ('Máximo contra', _pct(-n('contra_pct')!)),
      if (n('queda') != null) ('Maior queda durante a operação', r'T$ ' + numBr(n('queda')!, 2)),
      if (n('duracao_s') != null) ('Duração', seg(n('duracao_s')!)),
      if (_saidas[med['motivo']] != null) ('Como terminou', _saidas[med['motivo']]!),
    ];
  }

  Widget _titulo(String t) => Padding(padding: EdgeInsets.only(top: 34 * u), child: Text(t, style: barlow(48 * u, forte: true, cor: ouroLetra)));

  Widget _legenda(String t, Color cor) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 34 * u, height: 8 * u, color: cor),
        SizedBox(width: 12 * u),
        Text(t, style: barlow(40 * u, cor: cinzaLetra)),
      ]);

  Widget _linha(String nome, String valor) => Padding(
        padding: EdgeInsets.symmetric(vertical: 5 * u),
        child: Row(children: [
          Expanded(child: Text(nome, style: barlow(44 * u, cor: cinzaLetra))),
          SizedBox(width: 20 * u),
          Text(valor, style: barlow(44 * u, forte: true)),
        ]),
      );

  Widget _fato(Map f) {
    final (icone, cor) = switch (f['s']) { '+' => (Icons.check_circle, verdeNum), '-' => (Icons.cancel, vermelhoNum), _ => (Icons.info, cinzaLetra) };
    return Padding(
      padding: EdgeInsets.only(top: 14 * u),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icone, size: 56 * u, color: cor),
        SizedBox(width: 18 * u),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${f['texto']}', style: barlow(46 * u)),
            if (f['vela'] is num && f['vela'] as num > 0) Text('Confira no candle ${f['vela']}', style: barlow(38 * u, cor: cinzaLetra)),
          ]),
        ),
      ]),
    );
  }
}

/// Os candles que estavam na tela na hora da decisão, com a entrada, o stop, o alvo e a média.
class PintorMini extends CustomPainter {
  PintorMini(this.m, this.u);
  final Map m;
  final double u;

  @override
  void paint(Canvas c, Size s) {
    final velas = [for (final v in m['velas'] as List) [for (final x in v as List) (x as num).toDouble()]];
    final linhas = [(m['media'], amareloNum), (m['alvo'], verdeNum), (m['stop'], vermelhoNum), (m['entrada'], Colors.white)];
    var hi = velas.map((v) => v[1]).reduce((a, b) => a > b ? a : b), lo = velas.map((v) => v[2]).reduce((a, b) => a < b ? a : b);
    final faixa = hi - lo;
    // stop ou alvo muito longe não pode espremer os candles: a linha some da miniatura (o preço está nos números)
    for (final (p, _) in linhas) {
      if (p is num && p <= hi + faixa && p >= lo - faixa) {
        hi = p > hi ? p.toDouble() : hi;
        lo = p < lo ? p.toDouble() : lo;
      }
    }
    if (hi <= lo) hi = lo + 1;
    double y(num p) => s.height * (.04 + .92 * (hi - p) / (hi - lo));
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(22 * u)), Paint()..color = const Color(0xFF0E2450));
    final dx = s.width / (velas.length + 1);
    for (final (i, v) in velas.indexed) {
      final x = dx * (i + .75), tinta = Paint()..color = v[3] >= v[0] ? verdeNum : vermelhoNum;
      c.drawLine(Offset(x, y(v[1])), Offset(x, y(v[2])), tinta..strokeWidth = 4 * u);
      final a = y(v[0]), b = y(v[3]);
      c.drawRect(Rect.fromLTRB(x - dx * .32, a < b ? a : b, x + dx * .32, (a - b).abs() < 3 * u ? (a < b ? a : b) + 3 * u : (a > b ? a : b)), tinta);
    }
    for (final (p, cor) in linhas) {
      if (p is! num || p > hi || p < lo) continue;
      final t = Paint()
        ..color = cor
        ..strokeWidth = 5 * u;
      for (var x = 0.0; x < s.width; x += 34 * u) {
        c.drawLine(Offset(x, y(p)), Offset((x + 20 * u).clamp(0, s.width), y(p)), t);
      }
    }
  }

  @override
  bool shouldRepaint(PintorMini o) => o.m != m || o.u != u;
}
