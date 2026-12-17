import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'aprender.dart' show FundoCidade;

/// Cenário econômico do Brasil (botão da tela inicial): o veredito geral, os números principais (juros, inflação, juro real,
/// dólar, desemprego e a Selic esperada), os fatores da economia em barras e quem tende a ganhar ou perder.
/// O cálculo é o da página Economia do app antigo (macro_cenario.py), feito no servidor. Educativo: descreve o ambiente.
class CenarioTela extends StatefulWidget {
  const CenarioTela({super.key, required this.api});
  final Api api;

  @override
  State<CenarioTela> createState() => _CenarioTelaState();
}

const _lilas = Color(0xFFD4E2F7);
const _verde = Color(0xFF26D07C);
const _vermelho = Color(0xFFFF5A7A);
const _ouro = Color(0xFFF2B84B);

String _num(num v, int casas) {
  final s = v.abs().toStringAsFixed(casas);
  final p = s.split('.');
  final b = StringBuffer();
  for (var i = 0; i < p[0].length; i++) {
    if (i > 0 && (p[0].length - i) % 3 == 0) b.write('.');
    b.write(p[0][i]);
  }
  return '${v < 0 ? '-' : ''}$b${casas > 0 ? ',${p[1]}' : ''}';
}

class _CenarioTelaState extends State<CenarioTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  String? _aberto;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/cenario');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(fit: StackFit.expand, children: [
        const FundoCidade(),
        RefreshIndicator(
          onRefresh: _carregar,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
                Row(children: [
                  IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                  const Expanded(child: Text('Cenário econômico', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
                ]),
                if (d == null && _erro == null)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Column(children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Lendo os indicadores da economia…', style: TextStyle(color: _lilas)),
                    ]),
                  ),
                if (d == null && _erro != null)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(children: [
                      Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                      const SizedBox(height: 10),
                      FilledButton.icon(onPressed: _carregar, icon: const Icon(Icons.refresh_rounded), label: const Text('Tentar de novo')),
                    ]),
                  ),
                if (d != null) ...[
                  Entrada(ordem: 0, child: _veredito((d['geral'] as Map?) ?? const {}, '${d['dados_ate'] ?? ''}')),
                  const SizedBox(height: 12),
                  Entrada(ordem: 1, child: _painel('Os números de hoje', Icons.query_stats_rounded, const Color(0xFF7FE6F5), _principais(((d['principais'] as List?) ?? const []).cast<Map>()))),
                  if (((d['fatores'] as List?) ?? const []).isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Entrada(ordem: 2, child: _painel('O que está pesando na economia', Icons.balance_rounded, _ouro, _fatores(((d['fatores'] as List?) ?? const []).cast<Map>()))),
                  ],
                  const SizedBox(height: 12),
                  Entrada(
                    ordem: 3,
                    child: _painel(
                        'Quem tende a ganhar ou perder',
                        Icons.emoji_events_rounded,
                        _ouro,
                        IntrinsicHeight(
                          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Expanded(child: _setores('Tende a ganhar', ((d['beneficiados'] as List?) ?? const []).cast<Map>(), _verde, Icons.trending_up_rounded)),
                            const SizedBox(width: 8),
                            Expanded(child: _setores('Tende a sofrer', ((d['pressionados'] as List?) ?? const []).cast<Map>(), _vermelho, Icons.trending_down_rounded)),
                          ]),
                        )),
                  ),
                  const SizedBox(height: 14),
                  Text('${d['aviso'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: _lilas)),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  /// Painel com moldura azul neon e título (referência 6456/6457).
  Widget _painel(String t, IconData ic, Color corIc, Widget filho) => Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xEE0F2350), Color(0xEE081633)]),
          border: Border.all(color: const Color(0xFF2E7CF0), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x662E7CF0), blurRadius: 14)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(children: [
              Icon(ic, color: corIc, size: 26),
              const SizedBox(width: 8),
              Expanded(child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white))),
            ]),
          ),
          filho,
        ]),
      );

  Widget _veredito(Map g, String ate) {
    final v = '${g['veredito'] ?? 'NEUTRO'}';
    final (rot, cor, ic) = switch (v) {
      'BOM' => ('Favorável', _verde, Icons.sentiment_satisfied_alt_rounded),
      'RUIM' => ('Desfavorável', _vermelho, Icons.sentiment_dissatisfied_rounded),
      _ => ('Sinais mistos', _ouro, Icons.sentiment_neutral_rounded),
    };
    String data(String t) => t.length >= 10 ? '${t.substring(8, 10)}/${t.substring(5, 7)}/${t.substring(0, 4)}' : '';
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(cor, const Color(0xFF2A0F45), 0.55)!, const Color(0xFF1A0B38)]),
        border: Border.all(color: cor, width: 2.4),
        boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.55), blurRadius: 18)],
      ),
      child: Stack(children: [
        // arte do Brasil à direita, sumindo para a esquerda
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: 230,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.black], stops: [0, 0.45]).createShader(r),
            child: Opacity(opacity: 0.85, child: Image.asset('assets/cenario_brasil.webp', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Color.lerp(cor, Colors.white, 0.15)!, Color.lerp(cor, Colors.black, 0.35)!]),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [BoxShadow(color: cor, blurRadius: 18)]),
                child: Icon(ic, color: Colors.white, size: 46),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Economia do Brasil', style: TextStyle(fontSize: 14, color: Colors.white)),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(rot, style: TextStyle(fontFamily: 'Baloo2', fontSize: 30, fontWeight: FontWeight.w900, color: Color.lerp(cor, Colors.white, 0.15), shadows: [Shadow(color: cor, blurRadius: 10)]))),
                  if (g['confianca'] != null)
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
                      const Text('Confiança da leitura:', style: TextStyle(fontSize: 13, color: _lilas)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.3), border: Border.all(color: cor)),
                        child: Text('${g['confianca']}'.toLowerCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                      ),
                    ]),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Text('${g['texto'] ?? ''}', style: const TextStyle(fontSize: 13.5, height: 1.35, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
            if (data(ate).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  const Icon(Icons.calendar_month_rounded, size: 18, color: _lilas),
                  const SizedBox(width: 6),
                  Text('Dados até ${data(ate)}', style: const TextStyle(fontSize: 12.5, color: Colors.white)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }

  static const _visual = {
    'selic_meta': (Icons.account_balance_rounded, Color(0xFF3FA2FF), 'cofre'),
    'ipca_12m': (Icons.shopping_cart_rounded, Color(0xFFB15CFF), 'moedas'),
    'juro_real': (Icons.trending_up_rounded, Color(0xFF2BD26E), 'seta'),
    'dolar': (Icons.attach_money_rounded, Color(0xFF2BC8E8), 'moedas'),
    'desemprego': (Icons.work_rounded, Color(0xFF9B5CFF), 'cidade'),
    'focus_selic': (Icons.speed_rounded, Color(0xFF4F7CFF), 'velas'),
  };

  String _fmt(Map p) {
    final v = p['valor'];
    if (v is! num) return '—';
    if (p['id'] == 'dolar') return 'R\$ ${_num(v, 2)}';
    return '${_num(v, p['id'] == 'desemprego' || p['id'] == 'juro_real' ? 1 : 2)}%';
  }

  Widget _principais(List<Map> ps) => LayoutBuilder(builder: (ctx, c) {
        final w = (c.maxWidth - 8) / 2;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in ps)
            Builder(builder: (ctx) {
              final (ic, cor, arte) = _visual['${p['id']}'] ?? (Icons.insights_rounded, const Color(0xFF6CA3FF), 'cidade');
              final aberto = _aberto == p['id'];
              final serie = [for (final x in (p['serie'] as List? ?? const [])) (x as num).toDouble()];
              return SizedBox(
                width: aberto ? c.maxWidth : w,
                child: Pressionavel(
                  aoTocar: () => setState(() => _aberto = aberto ? null : '${p['id']}'),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(cor, const Color(0xFF0A1838), 0.55)!, Color.lerp(cor, const Color(0xFF0A1838), 0.85)!]),
                      border: Border.all(color: Color.lerp(cor, Colors.white, 0.15)!, width: 2.2),
                      boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.5), blurRadius: 12)],
                    ),
                    child: Stack(children: [
                      if (serie.length >= 2)
                        Positioned(right: 0, bottom: 0, width: w * 0.55, height: 40, child: CustomPaint(painter: _Mini(serie, Color.lerp(cor, Colors.white, 0.35)!))),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(ic, color: Colors.white, size: 24),
                          const SizedBox(width: 6),
                          Expanded(child: Text('${p['rotulo']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white))),
                        ]),
                        const SizedBox(height: 2),
                        FittedBox(child: Text(_fmt(p), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white))),
                        Text(p['ref'] != null ? '${p['ref']}' : ' ', style: const TextStyle(fontSize: 11, color: _lilas)),
                        if (aberto) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${p['explica']}', style: const TextStyle(fontSize: 12.5, color: Colors.white))),
                      ]),
                    ]),
                  ),
                ),
              );
            }),
        ]);
      });

  Widget _fatores(List<Map> fs) => Column(children: [
        for (final f in fs) _fator(f),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Alto não é bom nem ruim por si só: depende do setor. Toque numa linha para ler.', style: TextStyle(fontSize: 11, color: _lilas)),
        ),
      ]);

  Widget _fator(Map f) {
    final v = ((f['valor'] as num?) ?? 0).toDouble().clamp(-1.0, 1.0);
    final aberto = _aberto == 'f_${f['id']}';
    final rot = v > 0.15 ? 'alto' : (v < -0.15 ? 'baixo' : 'normal');
    final cor = v > 0.15 ? const Color(0xFFFFA726) : (v < -0.15 ? const Color(0xFFB07CFF) : const Color(0xFF3FC8FF));
    return Pressionavel(
      aoTocar: () => setState(() => _aberto = aberto ? null : 'f_${f['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(flex: 5, child: Text('${f['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white))),
            Expanded(
              flex: 5,
              child: Container(
                height: 12,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0xFF1B2A4E)),
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: (v + 1) / 2),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (ctx, x, _) => FractionallySizedBox(
                    widthFactor: x.clamp(0.04, 1.0),
                    child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor, boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.7), blurRadius: 6)])),
                  ),
                ),
              ),
            ),
            SizedBox(width: 54, child: Text(rot, textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: cor))),
          ]),
          if (aberto && '${f['texto'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${f['texto']}', style: const TextStyle(fontSize: 12, color: Colors.white))),
        ]),
      ),
    );
  }

  Widget _setores(String titulo, List<Map> itens, Color cor, IconData ic) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(cor, const Color(0xFF0A1838), 0.5)!, Color.lerp(cor, const Color(0xFF0A1838), 0.82)!]),
          border: Border.all(color: cor, width: 2),
          boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.45), blurRadius: 12)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(ic, color: cor),
            const SizedBox(width: 6),
            Flexible(child: Text(titulo, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color.lerp(cor, Colors.white, 0.2)))),
          ]),
          const SizedBox(height: 6),
          if (itens.isEmpty) const Text('Nenhum setor com sinal forte agora.', style: TextStyle(color: _lilas)),
          for (final s in itens)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(margin: const EdgeInsets.only(top: 5), width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: cor)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s['nome']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white)),
                    if ('${s['motivo'] ?? ''}'.isNotEmpty) Text('${s['motivo']}', style: const TextStyle(fontSize: 11.5, color: Color(0xFFE1ECFF))),
                  ]),
                ),
              ]),
            ),
        ]),
      );
}

/// Linha pequena do histórico de cada número (últimos 24 pontos).
class _Mini extends CustomPainter {
  _Mini(this.v, this.cor);
  final List<double> v;
  final Color cor;

  @override
  void paint(Canvas c, Size s) {
    final lo = v.reduce(min), hi = v.reduce(max);
    final f = hi - lo == 0 ? 1.0 : hi - lo;
    final p = Path();
    for (var i = 0; i < v.length; i++) {
      final o = Offset(s.width * i / (v.length - 1), s.height - 2 - (v[i] - lo) / f * (s.height - 4));
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    c.drawPath(
        p,
        Paint()
          ..color = cor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_Mini o) => o.v != v;
}
