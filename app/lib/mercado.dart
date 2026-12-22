import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'grafico_tela.dart' show rotaGrafico;
import 'tour.dart';

/// Mercado (botão Mercado da Home; a área Analisar do app antigo): Mercado hoje, busca de empresas, tipos de ativo e ações
/// populares. Ações, FIIs, ETFs e criptomoedas abrem a GraficoTela, onde o jogador faz a própria análise.
/// As contas vêm do servidor (mercado_api.py, as mesmas do app antigo). Leitura educativa, sem recomendação.
class MercadoTela extends StatefulWidget {
  const MercadoTela({super.key, required this.api});
  final Api api;

  @override
  State<MercadoTela> createState() => _MercadoTelaState();
}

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

String _brl(Object? v) => v is num ? 'R\$ ${_num(v, 2)}' : '—';

/// Logo do ativo (ícone do setor) num disco; sem logo, as iniciais.
Widget logoAtivo(Object? logo, String tk, {double tam = 44}) => Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(colors: [Color(0xFF2A579E), Color(0xFF143362)]),
        border: Border.all(color: const Color(0xFF6CA3FF), width: 1.5),
      ),
      alignment: Alignment.center,
      padding: EdgeInsets.all(tam * 0.16),
      child: logo is String && logo.isNotEmpty ? Image.asset('assets/logos/$logo', fit: BoxFit.contain, errorBuilder: (_, __, ___) => _iniciais(tk, tam)) : _iniciais(tk, tam),
    );

Widget _iniciais(String tk, double tam) => Text(tk.length >= 2 ? tk.substring(0, 2) : tk, style: TextStyle(fontSize: tam * 0.32, fontWeight: FontWeight.w900, color: Colors.white));

// ===================================================================================== visual da referência
// Azul-noite com bordas neon (as artes e os ícones são recortes da referência, em assets/mercado/).
const _neon = Color(0xFF2F6BFF);
const _ciano = Color(0xFF3FC8FF);
const _painel = Color(0xE60A1446);

Widget _ic(String nome, double tam) => Image.asset('assets/mercado/$nome.webp', width: tam, height: tam, fit: BoxFit.contain, errorBuilder: (_, __, ___) => SizedBox(width: tam, height: tam));

/// Painel com borda neon (as caixas da referência).
BoxDecoration _neonBox([Color cor = _neon, double raio = 18]) => BoxDecoration(
      borderRadius: BorderRadius.circular(raio),
      color: _painel,
      border: Border.all(color: cor, width: 1.6),
      boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.45), blurRadius: 12)],
    );

/// Botão quadrado de voltar (canto da referência).
Widget _voltar(BuildContext context) => Pressionavel(
      aoTocar: () => Navigator.of(context).maybePop(),
      child: Container(
        width: 46,
        height: 40,
        decoration: _neonBox(_neon, 12),
        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26),
      ),
    );

/// ▲ verde / ▼ vermelho + valor.
Widget _var(Object? v, {double tam = 13}) {
  if (v is! num) return const SizedBox.shrink();
  final cor = v >= 0 ? _verde : _vermelho;
  return FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(v >= 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: cor, size: tam + 8),
    Text('${v >= 0 ? '+' : ''}${_num(v, 2)}%', style: TextStyle(fontSize: tam, fontWeight: FontWeight.w900, color: cor)),
  ]));
}

/// Ondinha de tendência no pé dos cartões de destaque.
class _Tendencia extends CustomPainter {
  _Tendencia(this.cor, this.sobe);
  final Color cor;
  final bool sobe;

  @override
  void paint(Canvas c, Size s) {
    final p = Path();
    for (var i = 0; i <= 24; i++) {
      final x = s.width * i / 24;
      final y = s.height * (sobe ? 0.85 - 0.55 * i / 24 : 0.35 + 0.45 * i / 24) + sin(i * 1.3) * s.height * 0.12;
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    final area = Path.from(p)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: 0.35), cor.withValues(alpha: 0)]).createShader(Offset.zero & s));
    c.drawPath(
        p,
        Paint()
          ..color = cor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2);
  }

  @override
  bool shouldRepaint(_Tendencia o) => o.cor != cor || o.sobe != sobe;
}

class _MercadoTelaState extends State<MercadoTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  final _busca = TextEditingController();
  final _foco = FocusNode();
  final _rolagem = ScrollController();
  Timer? _espera;
  List<Map>? _achados;
  bool _buscando = false;

  @override
  void initState() {
    super.initState();
    Tour.evento('tela_mercado');
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    _foco.dispose();
    _rolagem.dispose();
    _espera?.cancel();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/mercado');
      if (mounted) {
        setState(() {
          _d = r;
          _erro = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  void _digitou(String t) {
    _espera?.cancel();
    if (t.trim().length < 2) {
      setState(() {
        _achados = null;
        _buscando = false;
      });
      return;
    }
    setState(() => _buscando = true);
    _espera = Timer(const Duration(milliseconds: 350), () async {
      try {
        final r = await widget.api.get('/mercado/busca?texto=${Uri.encodeQueryComponent(t.trim())}');
        if (mounted && _busca.text == t) {
          setState(() {
            _achados = ((r['itens'] as List?) ?? const []).cast<Map>();
            _buscando = false;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _buscando = false);
      }
    });
  }

  void _abrir(Map e) {
    final tipo = e['tipo'];
    Navigator.of(context).push(rotaGrafico(
            widget.api,
            caminho: tipo == 'cripto' ? '/mercado/cripto/${e['id']}' : '/mercado/${tipo == 'fii' || tipo == 'etf' ? 'fundo' : 'acao'}/${e['ticker']}',
            codigo: '${e['ticker']}',
            nome: '${e['nome']}',
            logo: e['logo'],
            moeda: tipo == 'cripto' ? 'US\$' : 'R\$',
          ));
  }

  // abas: (id, rótulo, ícone recortado da referência ou null = ícone do app)
  static const _abas = [('acoes', 'Ações', null), ('fii', 'FIIs', 'ic_fii'), ('cripto', 'Cripto', 'ic_cripto'), ('etf', 'ETFs', 'ic_etf')];
  String _aba = 'acoes';

  void _trocarAba(String a) {
    setState(() => _aba = a);
  }

  String _descAba(Map d) {
    for (final t in ((d['tipos'] as List?) ?? const []).cast<Map>()) {
      if (t['id'] == _aba) return '${t['descricao']}';
    }
    return '';
  }

  bool _abrirBusca = false;

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: const Color(0xFF070D26),
      body: Stack(fit: StackFit.expand, children: [
        const _GradeFundo(),
        SafeArea(
          child: RefreshIndicator(
            onRefresh: _carregar,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(controller: _rolagem, padding: const EdgeInsets.fromLTRB(16, 10, 16, 30), children: [
                  Entrada(ordem: 0, child: _topoMercado()),
                  if (_abrirBusca) ...[const SizedBox(height: 10), _campoBusca()],
                  if (_achados != null || _buscando) Entrada(ordem: 0, child: _resultados()),
                  if (d == null && _erro == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: _ciano))),
                  if (d == null && _erro != null)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(children: [
                        Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                        TextButton(onPressed: _carregar, child: const Text('Tentar de novo', style: TextStyle(color: _ciano))),
                      ]),
                    ),
                  if (d != null) ...[
                    if (((d['hoje'] as List?) ?? const []).isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Entrada(ordem: 1, child: _mercadoHoje(((d['hoje'] as List?) ?? const []).cast<Map>())),
                    ],
                    const SizedBox(height: 16),
                    Entrada(ordem: 2, child: _fileiraAbas()),
                    const SizedBox(height: 18),
                    Entrada(ordem: 3, child: _populares(d)),
                    const SizedBox(height: 16),
                    Text('${d['aviso'] ?? 'Leitura educativa: não é recomendação de compra'}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFF9FB0D8))),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// Topo: voltar, "MERCADO" dourado e a lupa redonda (abre o campo de busca).
  Widget _topoMercado() => Row(children: [
        if (Navigator.of(context).canPop()) ...[_voltar(context), const SizedBox(width: 10)],
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('MERCADO',
                key: const Key('mercado_titulo'),
                style: TextStyle(fontFamily: 'Baloo2', fontSize: 38, height: 1.0, fontWeight: FontWeight.w900, foreground: Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE58A), Color(0xFFF2A81C)]).createShader(const Rect.fromLTWH(0, 0, 0, 40)), shadows: const [Shadow(color: Color(0xFF3A2200), offset: Offset(0, 3), blurRadius: 0), Shadow(color: Color(0x88F2B84B), blurRadius: 14)])),
          ),
        ),
        Pressionavel(
          aoTocar: () {
            setState(() => _abrirBusca = !_abrirBusca);
            if (_abrirBusca) _foco.requestFocus();
          },
          child: Container(
            key: const Key('mercado_lupa'),
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4FA8FF), Color(0xFF1A4FC8)]),
              border: Border.all(color: const Color(0xFFFFD36A), width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x884FA8FF), blurRadius: 12), BoxShadow(color: Color(0x99000000), blurRadius: 4, offset: Offset(0, 3))],
            ),
            child: const Icon(Icons.search_rounded, color: Colors.white, size: 30),
          ),
        ),
      ]);

  /// "MERCADO HOJE": card verde com até 3 blocos (índice, valor, variação e a linha de tendência) e o touro no canto.
  Widget _mercadoHoje(List<Map> itens) {
    final alta = itens.isNotEmpty && itens.first['var'] is num && (itens.first['var'] as num) >= 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF145A3A), Color(0xFF0B2E25)]),
        border: Border.all(color: const Color(0xFFE8B84A), width: 2),
        boxShadow: const [BoxShadow(color: Color(0x5532D27A), blurRadius: 16)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('MERCADO HOJE', style: TextStyle(fontFamily: 'Baloo2', fontSize: 21, fontWeight: FontWeight.w900, color: const Color(0xFFFFD36A), shadows: const [Shadow(color: Color(0xFF3A2200), offset: Offset(0, 2))])))),
          const SizedBox(width: 6),
          Icon(alta ? Icons.trending_up_rounded : Icons.trending_down_rounded, color: alta ? _verde : _vermelho, size: 26),
          const Spacer(),
          if (alta) SizedBox(width: 56, height: 44, child: Image.asset('assets/home/touro_mercado.webp', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox())),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          for (final (i, it) in itens.take(3).indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _blocoHoje(it)),
          ],
        ]),
      ]),
    );
  }

  Widget _blocoHoje(Map it) {
    final v = it['var'];
    final nota = '${it['nota'] ?? ''}';
    final sobe = v is num ? v >= 0 : !nota.contains('alto');
    final cor = sobe ? _verde : _vermelho;
    return Container(
      height: 96,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xAA06201A),
        border: Border.all(color: cor.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Stack(children: [
        Positioned(right: 4, bottom: 6, width: 52, height: 26, child: CustomPaint(painter: _Tendencia(cor, sobe))),
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 8, 6, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${it['rotulo']}'.toUpperCase(), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: cor.withValues(alpha: 0.95)))),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${it['valor']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white))),
            const SizedBox(height: 2),
            if (v is num) _var(v) else if (nota.isNotEmpty) FittedBox(fit: BoxFit.scaleDown, child: Text(nota, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: cor))),
          ]),
        ),
      ]),
    );
  }

  Widget _campoBusca() => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xE60A1638),
          border: Border.all(color: const Color(0xFF3FB8FF), width: 1.6),
          boxShadow: const [BoxShadow(color: Color(0x803FB8FF), blurRadius: 14)],
        ),
        child: TextField(
          controller: _busca,
          focusNode: _foco,
          onChanged: _digitou,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF6CD3FF), size: 26),
            suffixIcon: _busca.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () {
                      _busca.clear();
                      _digitou('');
                    }),
            hintText: 'Pesquisar ativo (ex: PETR4, VALE3)',
            hintStyle: const TextStyle(color: Color(0xFFA9B8E8), fontWeight: FontWeight.w500),
          ),
        ),
      );

  Widget _resultados() {
    final r = _achados ?? const [];
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(6),
      decoration: _neonBox(),
      child: _buscando && r.isEmpty
          ? const Padding(padding: EdgeInsets.all(14), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: _ciano))))
          : r.isEmpty
              ? const Padding(padding: EdgeInsets.all(14), child: Text('Nenhum ativo encontrado.', style: TextStyle(color: Colors.white)))
              : Column(children: [for (final e in r) _linhaEmpresa(e)]),
    );
  }

  Widget _linhaEmpresa(Map e) => Pressionavel(
        aoTocar: () => _abrir(e),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(children: [
            logoAtivo(e['logo'], '${e['ticker']}', tam: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                Text('${e['ticker']} · ${e['setor'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFFB9C6F0))),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ]),
        ),
      );

  /// As 5 categorias em botões grandes com relevo: a escolhida fica dourada.
  Widget _fileiraAbas() => Row(children: [
        for (final (i, (id, rot, ic)) in _abas.indexed) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: Pressionavel(
              aoTocar: () => _trocarAba(id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 82,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: _aba == id
                      ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD866), Color(0xFFD98E0A)])
                      : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E5AB8), Color(0xFF16306E)]),
                  border: Border.all(color: _aba == id ? const Color(0xFFFFF1B8) : const Color(0xFF5C86E0), width: 1.6),
                  boxShadow: [
                    BoxShadow(color: (_aba == id ? _ouro : const Color(0xFF2E5AB8)).withValues(alpha: 0.5), blurRadius: 10),
                    const BoxShadow(color: Color(0xAA000000), blurRadius: 0, offset: Offset(0, 4)),
                  ],
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  ic == null ? const Icon(Icons.apartment_rounded, color: Colors.white, size: 34) : _ic(ic, 36),
                  const SizedBox(height: 4),
                  FittedBox(
                      child: Text(rot.toUpperCase(),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xAA000000), offset: Offset(0, 1.5))]))),
                ]),
              ),
            ),
          ),
        ],
      ]);

  static const _tituloAba = {'acoes': 'EM ALTA HOJE', 'fii': 'FIIs POPULARES', 'cripto': 'CRIPTOMOEDAS', 'etf': 'ETFs POPULARES'};

  Widget _populares(Map d) {
    final chave = const {'acoes': 'populares', 'fii': 'fiis', 'etf': 'etfs', 'cripto': 'criptos'}[_aba]!;
    final itens = ((d[chave] as List?) ?? const []).cast<Map>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Text('🔥', style: TextStyle(fontSize: 22)),
        const SizedBox(width: 6),
        Text(_tituloAba[_aba]!, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFFFFB648), shadows: [Shadow(color: Color(0xFF3A1A00), offset: Offset(0, 2))])),
      ]),
      if (_descAba(d).isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8, left: 2), child: Text(_descAba(d), style: const TextStyle(fontSize: 12, color: Color(0xFFB9C6F0)))),
        for (final (i, e) in itens.indexed)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: i == 0 && _aba == 'acoes' ? TourAlvo(id: 'mercado_acao', child: _ficha(e)) : _ficha(e)),
    ]);
  }

  /// Um ativo da lista: logo num círculo branco, código grande e nome, preço, pílula da variação e as mini velas. A borda brilha na cor do dia.
  Widget _ficha(Map e) {
    final v = e['var'];
    final codigo = '${e['ticker']}';
    final sobe = v is num ? v >= 0 : true;
    final cor = sobe ? _verde : _vermelho;
    final preco = e['preco'];
    return Pressionavel(
      aoTocar: () => _abrir(e),
      child: Container(
        height: 84,
        padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16284F), Color(0xFF0C1836)]),
          border: Border.all(color: cor.withValues(alpha: 0.75), width: 1.5),
          boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.25), blurRadius: 10)],
        ),
        child: Row(children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE8B84A), width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: ClipOval(child: FittedBox(child: logoAtivo(e['logo'], '${e['ticker']}', tam: 44))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(codigo, maxLines: 1, style: const TextStyle(fontSize: 22, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
              Text('${e['nome'] ?? e['setor'] ?? ''}'.toUpperCase(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF9FB0D8))),
            ]),
          ),
          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (preco is num) Text(_brl(preco), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 4),
            if (v is num)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: cor.withValues(alpha: 0.16), border: Border.all(color: cor.withValues(alpha: 0.7))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(sobe ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, color: cor, size: 14),
                  Text('${sobe ? '+' : ''}${_num(v, 1)}%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: cor)),
                ]),
              ),
          ]),
          ...[const SizedBox(width: 10), SizedBox(width: 44, height: 40, child: CustomPaint(painter: Faisca(sobe, cor, codigo.hashCode)))],
        ]),
      ),
    );
  }
}

/// Fundo do Mercado: azul-marinho com uma grade digital bem leve.
class _GradeFundo extends StatelessWidget {
  const _GradeFundo();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.6), radius: 1.3, colors: [Color(0xFF13245A), Color(0xFF070D26)])),
        child: CustomPaint(painter: _Grade()),
      );
}

class _Grade extends CustomPainter {
  const _Grade();

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0x143F78D8)
      ..strokeWidth = 1;
    for (double x = 0; x < s.width; x += 32) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), p);
    }
    for (double y = 0; y < s.height; y += 32) {
      c.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grade o) => false;
}
