import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../pecas_ouro.dart';
import '../som.dart';
import '../velas_ouro.dart';
import 'escola.dart';

String _n(num v) => v.abs().toStringAsFixed(2).replaceAll('.', ',').replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
String _sinal(num v) => v > 0 ? '+' : (v < 0 ? '-' : '');
String _acoes(num q) => q == 1 ? '1 ação' : '${q.toInt()} ações';

/// Onde a operação fechou, em palavras simples.
String fechouOnde(Object? motivo) => switch ('$motivo') { 'alvo' => 'no seu alvo', 'stop' => 'no seu stop', 'fim' => 'quando o tempo acabou', _ => 'quando você zerou' };

/// Treino concluído: o resultado, as operações sobre o gráfico, o saldo de treino e o que ficou de lição. Nada disso mexe na conta.
class ResultadoTreinoTela extends StatefulWidget {
  const ResultadoTreinoTela({super.key, required this.fim, required this.api});
  final Map<String, dynamic> fim;
  final Api api;

  @override
  State<ResultadoTreinoTela> createState() => _ResultadoTreinoTelaState();
}

class _ResultadoTreinoTelaState extends State<ResultadoTreinoTela> {
  Map<String, dynamic> get f => widget.fim;
  double get _total => (f['total'] as num?)?.toDouble() ?? 0;
  late final List<Map> _ops = ((f['operacoes'] as List?) ?? const []).whereType<Map>().toList();
  late final (List<Vela>, List<MarcaVelas>) _grafico = _montarGrafico();

  @override
  void initState() {
    super.initState();
    Som.tocar(_total > 0 ? 'vitoria' : 'empate');
    HapticFeedback.mediumImpact();
  }

  /// O trecho do gráfico em volta das operações (ou o final dele, se não houve nenhuma).
  (List<Vela>, List<MarcaVelas>) _montarGrafico() {
    final todas = lerVelas((f['velas'] as List?) ?? const [], maximo: 1000), com = [for (final o in _ops) if (o['de'] is int && o['ate'] is int) o];
    if (todas.length < 2) return (const [], const []);
    var de = max(0, todas.length - 40), ate = todas.length;
    if (com.isNotEmpty) {
      de = max(0, com.map((o) => o['de'] as int).reduce(min) - 6);
      ate = min(todas.length, com.map((o) => o['ate'] as int).reduce(max) + 4);
      if (ate - de < 28) de = max(0, ate - 28);
    }
    return (
      todas.sublist(de, ate),
      [for (final o in com) (de: (o['de'] as int) - de, ate: (o['ate'] as int) - de, entrada: (o['entrada'] as num).toDouble(), saida: (o['saida'] as num).toDouble())],
    );
  }

  String get _licao {
    if (_ops.isEmpty) return 'Ficar de fora também é uma decisão. Na próxima, entre depois do rompimento e use o stop.';
    final o = _ops.last;
    if (_total > 0) {
      return o['motivo'] == 'alvo' && o['stop'] == true && o['direcao'] == 'alta'
          ? 'Você entrou depois do rompimento, protegeu com o stop e saiu no alvo.'
          : 'Você entrou na direção do movimento e saiu com lucro. Repita o plano, sempre com stop.';
    }
    if (o['motivo'] == 'stop') return 'O stop fez o trabalho dele: limitou a perda. É por isso que ele nasce junto com a entrada.';
    return 'Treino é para isso: errar sem perder nada. Siga a direção do rompimento e use o stop.';
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width), barra = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: fundoNoite,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.78), radius: 1.1, colors: [Color(0xFF153653), Color(0xFF0E1E38), Color(0xFF0A1626)], stops: [0, .45, 1])),
        child: LayoutBuilder(
          builder: (_, cs) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: cs.maxHeight),
              child: Center(
                child: SizedBox(
                  width: 1449 * u,
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Padding(padding: EdgeInsets.only(top: barra.top), child: _topo(u)),
                    _aconteceu(u),
                    SizedBox(height: 36 * u),
                    _saldo(u),
                    SizedBox(height: 36 * u),
                    _aprendeu(u),
                    SizedBox(height: 50 * u),
                    BotaoOuro('IR PARA O JOGO', key: const Key('treino_ir'), u: u, larg: 1309, alt: 121, tam: 55, aoTocar: () => Navigator.of(context).popUntil((r) => r.isFirst)),
                    SizedBox(height: 27 * u),
                    BotaoOuro('TREINAR DE NOVO',
                        key: const Key('treino_de_novo'),
                        u: u,
                        larg: 1309,
                        alt: 121,
                        tam: 55,
                        azul: true,
                        aoTocar: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => EscolaTela(api: widget.api)))),
                    SizedBox(height: 26 * u),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('assets/treino/cadeado.webp', width: 58 * u),
                      SizedBox(width: 6 * u),
                      Flexible(child: Text('Treino não muda seu saldo nem o ranking.', style: barlow(40.5 * u, cor: cinzaLetra))),
                    ]),
                    SizedBox(height: 28 * u + barra.bottom),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topo(double u) {
    final cor = _total < 0 ? vermelhoNum : (_total > 0 ? const Color(0xFF5BD982) : Colors.white);
    return SizedBox(
      width: 1449 * u,
      height: 656 * u,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CustomPaint(painter: _Papeizinhos(u))),
        Positioned(left: 174 * u, right: 174 * u, top: 150 * u, height: 142 * u, child: Semantics(label: 'Treino concluído', header: true, child: Image.asset('assets/treino/titulo.webp', filterQuality: FilterQuality.medium))),
        Positioned(
          left: 60 * u,
          right: 60 * u,
          top: 330 * u,
          height: 210 * u,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _total),
              duration: const Duration(milliseconds: 1400),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Text('${_sinal(_total)}T\$ ${_n(v)}',
                  key: const Key('treino_total'),
                  maxLines: 1,
                  style: barlow(175 * u, forte: true, cor: cor).copyWith(shadows: [Shadow(color: Color.lerp(cor, Colors.black, .55)!, offset: Offset(0, 6 * u)), Shadow(color: cor.withValues(alpha: .5), blurRadius: 40 * u)])),
            ),
          ),
        ),
        textoArte(u, 'resultado do treino', 50, cy: 559, al: Alignment.center, cor: cinzaLetra),
      ]),
    );
  }

  Widget _aconteceu(double u) {
    final (velas, marcas) = _grafico;
    final linhas = <Widget>[];
    if (_ops.length == 1) {
      final o = _ops.first, compra = o['direcao'] == 'alta', q = o['q'] as num, val = o['val'] as num, cada = val / q;
      linhas.addAll([
        _linha(u, 1, 'Você ${compra ? 'comprou' : 'vendeu'} ${_acoes(q)}', _n(o['entrada'] as num), _azul),
        _linha(u, 2, 'Fechou ${fechouOnde(o['motivo'])}', _n(o['saida'] as num), _ouro),
        _linha(u, 3, '${val >= 0 ? 'Ganho' : 'Perda'} de ${_n(cada)} em cada ação', '${_sinal(val)}${_n(val)}', val >= 0 ? _verde : _verm, cor: val >= 0 ? verdeNum : vermelhoNum),
      ]);
    } else {
      for (final (i, o) in _ops.indexed) {
        final val = o['val'] as num;
        linhas.add(_linha(u, i + 1, '${o['direcao'] == 'alta' ? 'Comprou' : 'Vendeu'} ${_acoes(o['q'] as num)}, fechou ${fechouOnde(o['motivo'])}', '${_sinal(val)}${_n(val)}', val >= 0 ? _verde : _verm,
            cor: val >= 0 ? verdeNum : vermelhoNum));
      }
    }
    return SizedBox(
      width: 1309 * u,
      child: PainelOuro(
        u: u,
        child: Padding(
          padding: EdgeInsets.fromLTRB(58 * u, 0, 58 * u, 18 * u),
          child: Column(children: [
            SizedBox(height: 124 * u, child: Stack(children: [textoArte(u, 'COMO ACONTECEU', 57.5, cy: 63, al: Alignment.center, forte: true, cor: ouroLetra)])),
            SizedBox(
              height: 400 * u,
              width: double.infinity,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1300),
                builder: (_, t, __) => CustomPaint(key: const Key('treino_grafico'), painter: PintorVelasOuro(velas, u, colunas: 12, linhas: 6, eixo: true, marcas: marcas, rotulos: marcas.length == 1, t: t, folga: .09)),
              ),
            ),
            SizedBox(height: 16 * u),
            if (linhas.isEmpty)
              SizedBox(height: 214 * u, child: Center(child: Text('Você não fez nenhuma operação.\nSem operar, não há lucro nem prejuízo.', textAlign: TextAlign.center, style: barlow(46.5 * u))))
            else
              for (final (i, l) in linhas.indexed) ...[if (i > 0) Container(height: 3.5 * u, color: const Color(0xFF284B72)), l],
          ]),
        ),
      ),
    );
  }

  static const _azul = (Color(0xFF3F86D0), Color(0xFF1E3F66), Color(0xFF6FB0F2)), _ouro = (Color(0xFFD9A94A), Color(0xFF8A6A33), Color(0xFFF6D68A));
  static const _verde = (Color(0xFF3FA76A), Color(0xFF2B6A4C), Color(0xFF86DDA6)), _verm = (Color(0xFFD9504C), Color(0xFF6E2E38), Color(0xFFFFA09A));

  Widget _linha(double u, int i, String texto, String valor, (Color, Color, Color) c, {Color cor = Colors.white}) => SizedBox(
        height: 104 * u,
        child: Row(children: [
          Container(
            width: 66 * u,
            height: 66 * u,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.$2, border: Border.all(color: c.$1, width: 5 * u)),
            child: Text('$i', textScaler: TextScaler.noScaling, style: barlow(44 * u, forte: true, cor: c.$3)),
          ),
          SizedBox(width: 27 * u),
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(texto, style: barlow(47 * u)))),
          SizedBox(width: 20 * u),
          Text(valor, style: barlow(52 * u, forte: true, cor: cor)),
        ]),
      );

  Widget _saldo(double u) {
    final ini = (f['saldo_inicial'] as num?)?.toDouble() ?? 10000, fin = (f['saldo_final'] as num?)?.toDouble() ?? ini;
    return SizedBox(
      width: 1309 * u,
      child: PainelOuro(
        u: u,
        alt: 260 * u,
        child: Stack(children: [
          textoArte(u, 'SALDO DO TREINO', 57.5, cy: 63, al: Alignment.center, forte: true, cor: ouroLetra),
          textoArte(u, 'Começou com', 43, cy: 131, l: 58, r: 720, cor: cinzaLetra),
          textoArte(u, 'T\$ ${_n(ini)}', 60, cy: 194, l: 58, r: 720, forte: true),
          Positioned(left: 596 * u, top: 120 * u, width: 116 * u, child: Image.asset('assets/treino/seta.webp', filterQuality: FilterQuality.medium)),
          textoArte(u, 'Terminou com', 43, cy: 131, l: 720, r: 58, al: Alignment.centerRight, cor: cinzaLetra),
          textoArte(u, 'T\$ ${_n(fin)}', 60, cy: 194, l: 720, r: 58, al: Alignment.centerRight, forte: true, cor: ouroLetra),
        ]),
      ),
    );
  }

  Widget _aprendeu(double u) => SizedBox(
        width: 1309 * u,
        child: PainelOuro(
          u: u,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 249 * u),
            child: Stack(children: [
              textoArte(u, 'O QUE VOCÊ APRENDEU', 57.5, cy: 63, al: Alignment.center, forte: true, cor: ouroLetra),
              Positioned(left: 48 * u, top: 48 * u, width: 140 * u, child: Image.asset('assets/treino/lampada.webp', filterQuality: FilterQuality.medium)),
              Padding(padding: EdgeInsets.fromLTRB(215 * u, 102 * u, 48 * u, 24 * u), child: Text(_licao, style: barlow(46.5 * u))),
            ]),
          ),
        ),
      );
}

/// Papeizinhos e brilhos dourados em volta do título, nos lugares da arte.
class _Papeizinhos extends CustomPainter {
  _Papeizinhos(this.u);
  final double u;
  static const _fitas = <(double, double, double, double)>[(172.0, 93.0, 62.0, .5), (328, 94, 44, .9), (895, 74, 44, 1.3), (1322, 172, 62, .8), (1384, 334, 64, -.6), (56, 354, 50, .5), (160, 471, 46, -.5), (476, 65, 20, -.8), (824, 125, 24, -.7)];
  static const _pedacos = <(double, double)>[(722.0, 61.0), (427, 149), (1064, 107), (1166, 137), (1238, 82), (94, 274), (181, 346), (1189, 352), (1273, 438), (1329, 543), (112, 555), (1227, 371)];
  static const _brilhos = <(double, double)>[(87.0, 103.0), (109, 201), (453, 100), (558, 50), (663, 23), (618, 112), (994, 112), (1027, 144), (1140, 41), (1200, 32), (1375, 223), (1294, 258), (253, 349), (1386, 494)];
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF3D98E), Color(0xFFA87C36), Color(0xFFE3BD66)], stops: [0, .55, 1]).createShader(const Rect.fromLTWH(-.5, -.5, 1, 1));
    for (final (x, y, t, g) in _fitas) {
      c.save();
      c.translate(x * u, y * u);
      c.rotate(g);
      c.scale(t * u);
      c.drawPath(
          Path()
            ..moveTo(-.5, -.3)
            ..quadraticBezierTo(0, .08, .5, -.14)
            ..lineTo(.46, .24)
            ..quadraticBezierTo(0, .42, -.5, .1)
            ..close(),
          p);
      c.restore();
    }
    for (final (i, (x, y)) in _pedacos.indexed) {
      c.save();
      c.translate(x * u, y * u);
      c.rotate(i * .9);
      c.scale(14 * u);
      c.drawRect(const Rect.fromLTRB(-.5, -.32, .5, .32), p);
      c.restore();
    }
    final b = Paint()..color = const Color(0xCCE9C77A);
    for (final (x, y) in _brilhos) {
      final o = Offset(x, y) * u;
      c.drawCircle(o, 2.6 * u, b);
      c.drawRect(Rect.fromCenter(center: o, width: 15 * u, height: 1.3 * u), b);
      c.drawRect(Rect.fromCenter(center: o, width: 1.3 * u, height: 15 * u), b);
    }
  }

  @override
  bool shouldRepaint(_Papeizinhos o) => o.u != u;
}
