import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'main.dart' show FundoApp;

/// Projeção mês a mês com juros compostos. Taxa anual efetiva → mensal por (1 + a)^(1/12) − 1; aporte no fim do mês.
/// Mesma conta do simulador do Streamlit (simulador.valor_futuro_formula). Devolve o saldo no fim de cada mês (índice 0 = início).
List<double> projetarSaldo({required double inicial, required double aporte, required int meses, required double taxaAa}) {
  final i = math.pow(1 + taxaAa, 1 / 12) - 1;
  final s = <double>[inicial];
  var v = inicial;
  for (var m = 0; m < meses; m++) {
    v = v * (1 + i) + aporte;
    s.add(v);
  }
  return s;
}

/// Aporte mensal para chegar em `meta` (fórmula fechada da anuidade). 0 se o inicial já basta.
double aporteParaMeta({required double meta, required double inicial, required int meses, required double taxaAa}) {
  if (meses <= 0) return 0;
  final i = math.pow(1 + taxaAa, 1 / 12) - 1;
  final fv = inicial * math.pow(1 + i, meses);
  final falta = meta - fv;
  if (falta <= 0) return 0;
  final fator = i == 0 ? meses.toDouble() : (math.pow(1 + i, meses) - 1) / i;
  return falta / fator;
}

class SimuladorTela extends StatefulWidget {
  const SimuladorTela({super.key});

  @override
  State<SimuladorTela> createState() => _SimuladorTelaState();
}

class _SimuladorTelaState extends State<SimuladorTela> {
  double _inicial = 1000, _aporte = 200, _anos = 10, _taxa = 10, _inflacao = 4.5, _meta = 100000;

  static const _azul = Color(0xFF3FA2FF);
  static const _verde = Color(0xFF2BE36A);
  static const _ouro = Color(0xFFF2B84B);
  static const _lila = Color(0xFFB7CCFF);

  static ShapeDecoration _neon({Color borda = _azul, double brilho = .4}) => ShapeDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0132A5E), Color(0xF00A1838)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borda, width: 1.6)),
        shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: 12)],
      );

  static String moeda(num v) {
    final s = v.toStringAsFixed(2).split('.');
    final i = s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return 'R\$ $i,${s[1]}';
  }

  Widget _slider(String rot, double v, double min, double max, int div, String Function(double) fmt, ValueChanged<double> on) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(rot, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _lila))),
            Text(fmt(v), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
          ]),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(activeTrackColor: _azul, thumbColor: Colors.white, inactiveTrackColor: const Color(0x33FFFFFF), trackHeight: 4),
            child: Slider(value: v, min: min, max: max, divisions: div, onChanged: (x) => setState(() => on(x))),
          ),
        ],
      );

  Widget _caixa(String rot, String val, Color cor) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: _neon(borda: cor, brilho: .25),
          child: Column(children: [
            Text(rot, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _lila)),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cor))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final meses = (_anos * 12).round();
    final saldo = projetarSaldo(inicial: _inicial, aporte: _aporte, meses: meses, taxaAa: _taxa / 100);
    final investido = List<double>.generate(meses + 1, (m) => _inicial + _aporte * m);
    final fim = saldo.last;
    final juros = fim - investido.last;
    final real = fim / math.pow(1 + _inflacao / 100, _anos);
    final precisa = aporteParaMeta(meta: _meta, inicial: _inicial, meses: meses, taxaAa: _taxa / 100);
    final pct = (v) => '${v.toStringAsFixed(1).replaceAll('.', ',')}%';
    return FundoApp(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          toolbarHeight: 62,
          titleSpacing: 10,
          title: Row(children: [
            Container(width: 52, height: 44, decoration: _neon(), child: const BackButton(color: Colors.white)),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: _neon(),
                child: const Row(children: [
                  Icon(Icons.rocket_launch_outlined, color: Color(0xFF9AD8FF)),
                  SizedBox(width: 8),
                  Text('Simulador', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: Colors.white)),
                ]),
              ),
            ),
          ]),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _neon(),
              child: Column(children: [
                const Text('Em quanto seu dinheiro pode virar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _lila)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(moeda(fim), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 28, fontWeight: FontWeight.w900, color: _verde))),
                Text('em ${_anos.round()} anos', style: const TextStyle(fontSize: 12, color: _lila)),
                const SizedBox(height: 10),
                SizedBox(height: 120, width: double.infinity, child: CustomPaint(painter: _Grafico(saldo, investido))),
                const SizedBox(height: 6),
                const Wrap(alignment: WrapAlignment.center, spacing: 14, children: [
                  _Legenda(cor: _verde, rot: 'Com juros'),
                  _Legenda(cor: _lila, rot: 'Só o que você guardou'),
                ]),
              ]),
            ),
            const SizedBox(height: 8),
            Row(children: [
              _caixa('Você guardou', moeda(investido.last), Colors.white),
              const SizedBox(width: 6),
              _caixa('Os juros renderam', moeda(juros), _verde),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              _caixa('Valendo hoje (sem inflação)', moeda(real), _ouro),
            ]),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: _neon(),
              child: Column(children: [
                _slider('Começo com', _inicial, 0, 50000, 100, moeda, (x) => _inicial = x),
                _slider('Guardo por mês', _aporte, 0, 5000, 100, moeda, (x) => _aporte = x),
                _slider('Por quantos anos', _anos, 1, 40, 39, (x) => '${x.round()} anos', (x) => _anos = x),
                _slider('Rendimento ao ano', _taxa, 0, 20, 40, pct, (x) => _taxa = x),
                _slider('Inflação ao ano', _inflacao, 0, 12, 24, pct, (x) => _inflacao = x),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: _neon(borda: _ouro, brilho: .3),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('🎯 Minha meta', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                _slider('Quero juntar', _meta, 10000, 2000000, 199, moeda, (x) => _meta = x),
                Text(
                  precisa <= 0
                      ? 'Com o que você já tem, chega lá em ${_anos.round()} anos sem guardar mais nada!'
                      : 'Para chegar lá em ${_anos.round()} anos, guarde ${moeda(precisa)} por mês.',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _ouro),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            const Text('É uma simulação, não uma promessa: o rendimento real muda com o tempo e não conta impostos nem taxas.',
                style: TextStyle(fontSize: 11, color: Color(0xFF8FA6D8))),
          ],
        ),
      ),
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda({required this.cor, required this.rot});
  final Color cor;
  final String rot;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(rot, style: const TextStyle(fontSize: 11, color: Color(0xFFB7CCFF))),
      ]);
}

class _Grafico extends CustomPainter {
  _Grafico(this.saldo, this.investido);
  final List<double> saldo, investido;

  @override
  void paint(Canvas c, Size s) {
    final mx = saldo.fold<double>(1, math.max);
    Path linha(List<double> v) {
      final p = Path();
      for (var i = 0; i < v.length; i++) {
        final x = s.width * i / math.max(1, v.length - 1);
        final y = s.height - s.height * v[i] / mx;
        i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      return p;
    }

    final ps = linha(saldo);
    final area = Path.from(ps)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(area, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x662BE36A), Color(0x002BE36A)]).createShader(Offset.zero & s));
    c.drawPath(ps, Paint()..color = const Color(0xFF2BE36A)..style = PaintingStyle.stroke..strokeWidth = 2.5);
    c.drawPath(linha(investido), Paint()..color = const Color(0xFFB7CCFF)..style = PaintingStyle.stroke..strokeWidth = 1.6);
  }

  @override
  bool shouldRepaint(_Grafico o) => true;
}
