import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'planos.dart' show PlanosTela;

import 'animacoes.dart';
import 'api.dart';
import 'arte_cartao.dart';
import 'carteira.dart';
import 'compra.dart';
import 'grafico_velas.dart';
import 'tour.dart';

/// Mercado (botão Mercado da Home; a área Analisar do app antigo): Mercado hoje, busca de empresas, tipos de ativo e ações
/// populares. Cada ação abre a AcaoTela com preço, gráfico, resumo em palavras simples, preço justo e indicadores.
/// As contas vêm do servidor (mercado_api.py, as mesmas do app antigo). Leitura educativa, sem recomendação.
class MercadoTela extends StatefulWidget {
  const MercadoTela({super.key, required this.api});
  final Api api;

  @override
  State<MercadoTela> createState() => _MercadoTelaState();
}

const _lilas = Color(0xFFD9CCF5);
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
String _pct(Object? v, {bool sinal = false}) => v is num ? '${sinal && v >= 0 ? '+' : ''}${_num(v, 2)}%' : '—';

Color _corFaixa(String? f) => switch (f) { 'bom' => _verde, 'medio' => _ouro, 'ruim' => _vermelho, _ => const Color(0xFF869AB8) };

BoxDecoration _caixa([Color borda = const Color(0xFF4F88E6), String? arte]) => BoxDecoration(
      image: arte == null ? null : arteCartao(arte),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: borda, width: 1.6),
      // o fundo puxa a cor da borda: cada assunto com a sua cor, para a tela não ficar toda azul
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(borda.withValues(alpha: 1), const Color(0xFF2A1458), 0.6)!.withValues(alpha: 0.96),
          Color.lerp(borda.withValues(alpha: 1), const Color(0xFF140A33), 0.85)!.withValues(alpha: 0.96)
        ],
      ),
      boxShadow: [BoxShadow(color: borda.withValues(alpha: 0.3), blurRadius: 12)],
    );

Widget _titulo(String t, {IconData? ic}) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(children: [
        if (ic != null) ...[Icon(ic, color: const Color(0xFFFFD36B), size: 20), const SizedBox(width: 6)],
        Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
      ]),
    );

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

/// Fundo das telas: céu e cidade da referência, desfocados.
class _FundoMercado extends StatelessWidget {
  const _FundoMercado();

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Image.asset('assets/fundo_app.webp', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF070B2E))),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x55070B2E), Color(0xCC070B2E)]),
          ),
        ),
      ]);
}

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

/// Moedas do jogador (saldo T$ da Carteira) com o "+" verde que abre a Carteira.
Widget _moedas(BuildContext context, Api api, Object? saldo) => Pressionavel(
      aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CarteiraTela(api: api))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(2, 2, 4, 2),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0xEE0A0F35), border: Border.all(color: const Color(0xFF3A4A9A))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _ic('moeda', 30),
          const SizedBox(width: 6),
          Text(saldo is num ? _num(saldo, 0) : '—', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(width: 6),
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(colors: [Color(0xFF5BEA5B), Color(0xFF1FA82A)])),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
          ),
        ]),
      ),
    );

Widget _cabecalho(BuildContext context, Api api, String titulo, Object? saldo) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        _voltar(context),
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (titulo == 'Pesquisar Ativos') ...[_ic('ic_titulo', 28), const SizedBox(width: 8)],
              Text(titulo, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              if (titulo != 'Pesquisar Ativos') ...[const SizedBox(width: 8), _ic('ic_titulo', 26)],
            ]),
          ),
        ),
        const SizedBox(width: 8),
        _moedas(context, api, saldo),
      ]),
    );

/// Título de painel: ícone recortado + texto.
Widget _tituloPainel(String ic, String t, {Widget? direita, double tam = 17}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        _ic(ic, 26),
        const SizedBox(width: 8),
        Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t, maxLines: 1, style: TextStyle(fontSize: tam, fontWeight: FontWeight.w900, color: Colors.white)))),
        if (direita != null) direita,
      ]),
    );

Widget _pilula(String t, VoidCallback aoTocar) => Pressionavel(
      aoTocar: aoTocar,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0xFF0A1446), border: Border.all(color: _neon, width: 1.4)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(t, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
          const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
        ]),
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
  bool _todosDestaques = false;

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

  void _abrir(Map e) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => e['tipo'] == 'cripto'
          ? CriptoTela(api: widget.api, id: '${e['id']}', nome: '${e['nome']}', simbolo: '${e['ticker']}', logo: e['logo'])
          : e['tipo'] == 'fii' || e['tipo'] == 'etf'
              ? FundoTela(api: widget.api, ticker: '${e['ticker']}', nome: '${e['nome']}', logo: e['logo'])
              : e['tipo'] == 'tesouro'
                  ? TesouroTela(api: widget.api, id: '${e['id']}', nome: '${e['nome']}')
                  : AcaoTela(api: widget.api, ticker: '${e['ticker']}', nome: '${e['nome']}', logo: e['logo'])));

  // abas: (id, rótulo, ícone recortado da referência ou null = ícone do app)
  static const _abas = [('acoes', 'Ações', null), ('fii', 'FIIs', 'ic_fii'), ('cripto', 'Cripto', 'ic_cripto'), ('etf', 'ETFs', 'ic_etf'), ('tesouro', 'Tesouro', 'ic_tesouro')];
  String _aba = 'acoes';
  List<Map>? _tesouro;
  bool _tesouroFalhou = false;

  void _trocarAba(String a) {
    setState(() => _aba = a);
    if (a == 'tesouro' && _tesouro == null) _carregarTesouro();
  }

  Future<void> _carregarTesouro() async {
    setState(() => _tesouroFalhou = false);
    try {
      final r = await widget.api.get('/mercado/tesouro');
      if (mounted) setState(() => _tesouro = ((r['itens'] as List?) ?? const []).cast<Map>());
    } catch (_) {
      if (mounted) setState(() => _tesouroFalhou = true);
    }
  }

  String _descAba(Map d) {
    for (final t in ((d['tipos'] as List?) ?? const []).cast<Map>()) {
      if (t['id'] == _aba) return '${t['descricao']}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(fit: StackFit.expand, children: [
        const _FundoMercado(),
        SafeArea(
          child: RefreshIndicator(
            onRefresh: _carregar,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(controller: _rolagem, padding: const EdgeInsets.fromLTRB(12, 8, 12, 30), children: [
                  Entrada(ordem: 0, child: _fileiraAbas()),
                  const SizedBox(height: 6),
                  Entrada(ordem: 1, child: _heroi()),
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
                      const SizedBox(height: 10),
                      Entrada(ordem: 2, child: _destaques(((d['hoje'] as List?) ?? const []).cast<Map>())),
                    ],
                    const SizedBox(height: 12),
                    Entrada(ordem: 3, child: _populares(d)),
                    const SizedBox(height: 12),
                    Entrada(ordem: 4, child: _dica()),
                    const SizedBox(height: 14),
                    Text('${d['aviso'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFFB9C6F0))),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _campoBusca() => Row(children: [
        Expanded(
          child: Container(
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
          ),
        ),
      ]);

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

  Widget _fileiraAbas() => Row(children: [
        for (final (i, (id, rot, ic)) in _abas.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Pressionavel(
              aoTocar: () => _trocarAba(id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 64,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: _aba == id
                      ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFCF4A), Color(0xFFC98A0C)])
                      : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF13205E), Color(0xFF0A1240)]),
                  border: Border.all(color: _aba == id ? const Color(0xFFFFE9A0) : const Color(0xFF2B3C8C), width: 1.6),
                  boxShadow: [BoxShadow(color: (_aba == id ? _ouro : _neon).withValues(alpha: 0.45), blurRadius: 10)],
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  ic == null ? const Icon(Icons.bar_chart_rounded, color: Colors.white, size: 28) : _ic(ic, 28),
                  const SizedBox(height: 2),
                  FittedBox(child: Text(rot, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white))),
                ]),
              ),
            ),
          ),
        ],
      ]);

  /// Herói da referência: touro x urso, "Comece sua análise!" e o campo de busca logo abaixo, sumindo no fundo.
  Widget _heroi() => Column(children: [
        SizedBox(
          height: 190,
          child: Stack(children: [
            // a lupa sobre o gráfico, à direita, sumindo para a esquerda
            Positioned(
              right: -8,
              top: 0,
              bottom: 0,
              width: 280,
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.white, Colors.white], stops: [0, 0.35, 1]).createShader(r),
                blendMode: BlendMode.dstIn,
                child: Image.asset('assets/mercado/heroi_lupa.webp', fit: BoxFit.cover, alignment: const Alignment(0.4, 0)),
              ),
            ),
            const Positioned(
              left: 14,
              bottom: 18,
              width: 200,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Comece sua análise!', style: TextStyle(fontFamily: 'Baloo2', fontSize: 26, height: 1.05, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black87, blurRadius: 8)])),
                SizedBox(height: 6),
                Text('Pesquise, estude e evolua no mercado financeiro.', style: TextStyle(fontSize: 13.5, color: Color(0xFFC9D6F5), shadows: [Shadow(color: Colors.black87, blurRadius: 4)])),
              ]),
            ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 6), child: _campoBusca()),
      ]);

  static const _visualDestaque = {
    'Ibovespa': ('ic_ibov', Color(0xFF22D36B)),
    'Bitcoin': ('ic_btc', Color(0xFFFF9F1C)),
    'Ethereum': ('ic_eth', Color(0xFFA35BFF)),
    'Dólar': ('ic_dolar', Color(0xFFFF3B5C)),
    'Índice do medo': ('ic_alerta', Color(0xFFFF6BB5)),
  };

  Widget _cartaoDestaque(Map it, double w) {
    final (ic, cor) = _visualDestaque['${it['rotulo']}'] ?? ('ic_ibov', _ciano);
    final v = it['var'];
    final nota = '${it['nota'] ?? ''}';
    final sobe = v is num ? v >= 0 : !nota.contains('alto');
    return Container(
      width: w,
      height: 128,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0142146), Color(0xF00B1433)]),
        border: Border.all(color: (v is num ? (v >= 0 ? _verde : _vermelho) : const Color(0xFF34467A)).withValues(alpha: 0.45), width: 1.4),
        boxShadow: [BoxShadow(color: (v is num ? (v >= 0 ? _verde : _vermelho) : const Color(0xFF000814)).withValues(alpha: 0.18), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Stack(children: [
        Positioned(left: 0, right: 0, bottom: 0, height: 40, child: CustomPaint(painter: _Tendencia(v is num ? (v >= 0 ? _verde : _vermelho) : cor, sobe))),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _ic(ic, 26),
              const SizedBox(width: 6),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${it['rotulo']}'.toUpperCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)))),
            ]),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, child: Text('${it['valor']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white))),
            if (v is num) _var(v) else if (nota.isNotEmpty) Text(nota, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: sobe ? _verde : _vermelho)),
          ]),
        ),
      ]),
    );
  }

  Widget _destaques(List<Map> itens) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 0, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _tituloPainel('ic_estrela', 'Destaques do Mercado',
              direita: _pilula(_todosDestaques ? 'Ver menos' : 'Ver todos', () => setState(() => _todosDestaques = !_todosDestaques))),
          LayoutBuilder(builder: (ctx, c) {
            final w = (c.maxWidth - 3 * 8) / 4;
            if (_todosDestaques) {
              final w2 = (c.maxWidth - 8) / 2;
              return Wrap(spacing: 8, runSpacing: 8, children: [for (final it in itens) _cartaoDestaque(it, w2)]);
            }
            return SizedBox(
              height: 140,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(vertical: 6),
                clipBehavior: Clip.none,
                itemCount: itens.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _cartaoDestaque(itens[i], max(104.0, w)),
              ),
            );
          }),
        ]),
      );

  static const _tituloAba = {'acoes': 'Ações Populares', 'fii': 'FIIs Populares', 'cripto': 'Criptomoedas', 'etf': 'ETFs Populares', 'tesouro': 'Tesouro Direto'};

  Widget _populares(Map d) {
    final List<Map> itens;
    if (_aba == 'tesouro') {
      itens = _tesouro ?? const [];
    } else {
      final chave = const {'acoes': 'populares', 'fii': 'fiis', 'etf': 'etfs', 'cripto': 'criptos'}[_aba]!;
      itens = ((d[chave] as List?) ?? const []).cast<Map>();
    }
    final rolar = ScrollController();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _tituloPainel('ic_fogo', _tituloAba[_aba]!),
        Padding(padding: const EdgeInsets.only(bottom: 8, left: 2), child: Text(_descAba(d), style: const TextStyle(fontSize: 12, color: Color(0xFFB9C6F0)))),
        if (_aba == 'tesouro' && _tesouroFalhou)
          Center(child: TextButton(onPressed: _carregarTesouro, child: const Text('Não consegui os títulos agora. Tentar de novo', style: TextStyle(color: _ciano))))
        else if (_aba == 'tesouro' && _tesouro == null)
          const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: _ciano)))
        else
          SizedBox(
            height: 132,
            child: Row(children: [
              Expanded(
                child: ListView.separated(
                  controller: rolar,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: itens.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => i == 0 && _aba == 'acoes' ? TourAlvo(id: 'mercado_acao', child: _ficha(itens[i])) : _ficha(itens[i]),
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: 'Mais ativos',
                child: Pressionavel(
                  aoTocar: () => rolar.hasClients ? rolar.animateTo(min(rolar.offset + 260, rolar.position.maxScrollExtent), duration: const Duration(milliseconds: 400), curve: Curves.easeOut) : null,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0A1446), border: Border.all(color: _neon, width: 1.4)),
                    child: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ),
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  /// Ficha de um ativo no mesmo formato dos cartões da Carteira (borda verde/vermelha, logo, código, setor, minigráfico e variação).
  Widget _ficha(Map e) {
    final tesouro = e['tipo'] == 'tesouro';
    final v = e['var'];
    final codigo = tesouro ? '${e['titulo']}'.replaceFirst('Tesouro ', '') : '${e['ticker']}';
    final sobe = v is num ? v >= 0 : true;
    final cor = tesouro ? const Color(0xFF3FA2FF) : (sobe ? const Color(0xFF2BE36A) : const Color(0xFFFF3B55));
    final preco = e['preco'];
    return Pressionavel(
      aoTocar: () => _abrir(e),
      child: Container(
        width: 168,
        decoration: ShapeDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, const Color(0xFF07122A), 0.78)!, const Color(0xF007122A)]),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: cor, width: 1.6)),
          shadows: [BoxShadow(color: cor.withValues(alpha: .5), blurRadius: 12)],
        ),
        child: Stack(children: [
          if (!tesouro) Positioned(right: 6, top: 8, width: 56, height: 30, child: CustomPaint(painter: Faisca(sobe, cor, codigo.hashCode))),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFF0A1838), borderRadius: BorderRadius.circular(9), border: Border.all(color: cor.withValues(alpha: 0.7))),
                  child: tesouro ? _ic('ic_tesouro', 28) : logoAtivo(e['logo'], '${e['ticker']}', tam: 32),
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(tesouro ? '$codigo ${'${e['vencimento']}'.substring(0, 4)}' : codigo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white))),
                if (!tesouro) const SizedBox(width: 52),
              ]),
              const SizedBox(height: 4),
              Text(tesouro ? 'vence ${dataVela('${e['vencimento']}')}' : '${e['setor'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFFD4E2F7))),
              const Spacer(),
              if (preco is num)
                Row(children: [
                  const Expanded(child: Text('Preço Atual', style: TextStyle(fontSize: 11, color: Color(0xFF9FB4E8)))),
                  Text(_brl(preco), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white)),
                ]),
              const SizedBox(height: 3),
              if (tesouro)
                Text(e['taxa'] is num ? '${_num(e['taxa'] as num, 2)}% a.a.' : '—', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _ouro))
              else if (v is num)
                FittedBox(fit: BoxFit.scaleDown, child: _var(v, tam: 13)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _dica() => Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: _neonBox(),
        child: Row(children: [
          _ic('dica', 44),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Dica do TickerHunters:', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFFFFD84A))),
              SizedBox(height: 2),
              Text('Analise os indicadores e acompanhe a tendência do ativo antes de investir!', style: TextStyle(fontSize: 12.5, color: Colors.white)),
            ]),
          ),
          _ic('dica_graf', 40),
        ]),
      );
}

/// Análise de um ativo (Análise de Ativos): cabeçalho com logo, nome, setor, variação e preço; gráfico de velas real;
/// Análise do sistema (nota dos indicadores); Indicadores principais e A empresa é saudável?; Preço justo e Conclusão;
/// Ela paga dividendos?; Sobre os dados e o botão de comprar na Carteira simulada. O mesmo padrão para qualquer empresa:
/// muda só o que é dela (logo, nome, setor, arte do setor e os números).
class AcaoTela extends StatefulWidget {
  const AcaoTela({super.key, required this.api, required this.ticker, this.nome, this.logo});
  final Api api;
  final String ticker;
  final String? nome;
  final Object? logo;

  @override
  State<AcaoTela> createState() => _AcaoTelaState();
}

class _AcaoTelaState extends State<AcaoTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  Object? _saldo;
  final _chaveIndicadores = GlobalKey();

  @override
  void initState() {
    super.initState();
    Tour.evento('tela_acao');
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    widget.api.get('/carteira').then((c) {
      if (mounted) setState(() => _saldo = c['patrimonio']);
    }).catchError((_) {});
    try {
      final r = await widget.api.get('/mercado/acao/${widget.ticker}');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  /// Plano que libera esta parte da análise (null = liberada). Vem do servidor; com o bloqueio desligado, nada vem.
  String? _bloq(String parte) {
    final p = (_d?['bloqueios'] as Map?)?[parte];
    return p == null ? null : '$p';
  }

  /// Parte da análise bloqueada pelo plano: cadeado com o plano que libera e o caminho para os Planos.
  Widget _cadeado(String titulo, String plano) => GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanosTela(api: widget.api))),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: const Color(0xCC0C1A3A),
            border: Border.all(color: _ouro, width: 1.6),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_rounded, color: _ouro, size: 30),
            const SizedBox(height: 6),
            Text(titulo, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 4),
            Text('Desbloqueie no ${plano == 'premium' ? 'Premium' : 'Plus'}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _ouro)),
          ]),
        ),
      );

  Map? _resumo(String id) {
    for (final c in ((_d?['resumo'] as List?) ?? const []).cast<Map>()) {
      if (c['id'] == id) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(fit: StackFit.expand, children: [
        const _FundoMercado(),
        SafeArea(
          child: RefreshIndicator(
            onRefresh: _carregar,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
                  _cabecalho(context, widget.api, 'Análise de Ativos', _saldo),
                  Entrada(ordem: 0, child: _topo(d)),
                  if (d == null && _erro == null)
                    const Padding(
                      padding: EdgeInsets.all(36),
                      child: Column(children: [
                        CircularProgressIndicator(color: _ciano),
                        SizedBox(height: 12),
                        Text('Buscando os dados da empresa…', style: TextStyle(color: Colors.white)),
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
                    const SizedBox(height: 10),
                    Entrada(
                      ordem: 1,
                      child: GraficoVelas(
                        inicial: ((d['serie'] as List?) ?? const []).cast<Map>(),
                        carregar: (p) => widget.api.get('/mercado/acao/${widget.ticker}/historico?periodo=$p'),
                      ),
                    ),
                    if (d['nota'] is Map) ...[
                      const SizedBox(height: 10),
                      Entrada(ordem: 2, child: CartaoNota(nota: d['nota'] as Map, aoDetalhes: _verDetalhes)),
                    ] else if (_bloq('nota') != null) ...[
                      const SizedBox(height: 10),
                      _cadeado('Análise do Sistema', _bloq('nota')!),
                    ],
                    const SizedBox(height: 10),
                    Entrada(
                      ordem: 3,
                      child: IntrinsicHeight(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(
                              flex: 53,
                              child: KeyedSubtree(
                                  key: _chaveIndicadores,
                                  child: _bloq('indicadores') == null
                                      ? _indicadores(((d['indicadores'] as List?) ?? const []).cast<Map>())
                                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                          _indicadores(((d['indicadores'] as List?) ?? const []).cast<Map>()),
                                          const SizedBox(height: 6),
                                          _cadeado('Todos os indicadores', _bloq('indicadores')!),
                                        ]))),
                          const SizedBox(width: 8),
                          Expanded(flex: 47, child: TourAlvo(id: 'acao_saude', child: _saude(_resumo('saude')))),
                        ]),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
                      child: Text('Cor do ponto: faixa geral de referência (verde, amarelo, vermelho). Cada setor tem seus próprios patamares. Toque num indicador para ver o que ele quer dizer.',
                          style: TextStyle(fontSize: 11, color: Color(0xFFB9C6F0))),
                    ),
                    const SizedBox(height: 10),
                    Entrada(
                      ordem: 4,
                      child: IntrinsicHeight(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(flex: 50, child: _bloq('preco_justo') != null ? _cadeado('Preço justo (Graham e Bazin)', _bloq('preco_justo')!) : _precoJusto((d['preco_justo'] as Map?) ?? const {})),
                          const SizedBox(width: 8),
                          Expanded(
                              flex: 50,
                              child: TourAlvo(
                                  id: 'acao_preco',
                                  child: _bloq('conclusao') != null ? _cadeado('Conclusão', _bloq('conclusao')!) : _conclusao((d['preco_justo'] as Map?) ?? const {}))),
                        ]),
                      ),
                    ),
                    if (_resumo('dividendos') != null) ...[
                      const SizedBox(height: 10),
                      Entrada(ordem: 5, child: _dividendos(_resumo('dividendos')!)),
                    ],
                    if (((d['alertas'] as List?) ?? const []).isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: _neonBox(_ouro),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            _ic('ic_alerta', 22),
                            const SizedBox(width: 6),
                            const Text('Sobre os dados', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                          ]),
                          for (final a in (d['alertas'] as List)) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $a', style: const TextStyle(fontSize: 12, color: Color(0xFFDCE3FF)))),
                        ]),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text('${d['aviso'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFFB9C6F0))),
                    const SizedBox(height: 12),
                    _botaoComprar(),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  void _verDetalhes() {
    final c = _chaveIndicadores.currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
  }

  /// Arte do cartão de cada empresa: a plataforma para Petróleo e Gás; as demais, a arte do seu setor.
  DecorationImage _arteSetor(String setor, {double opacidade = 0.9}) => setor.startsWith('Petróleo')
      ? const DecorationImage(image: AssetImage('assets/mercado/plataforma.webp'), fit: BoxFit.fitHeight, alignment: Alignment.center)
      : arteCartao(arteDe(setor), opacidade: opacidade * 0.7);

  Widget _topo(Map? d) {
    final v = d?['var_dia'];
    final setor = '${d?['setor'] ?? ''}';
    return Container(
      height: 150,
      clipBehavior: Clip.antiAlias,
      decoration: _neonBox(_neon, 20),
      child: Stack(children: [
        Positioned(left: 150, right: 90, top: 0, bottom: 0, child: DecoratedBox(decoration: BoxDecoration(image: _arteSetor(setor)))),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E3C9A), Color(0xFF0C1A5A)]),
                border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
                boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(0, 3))],
              ),
              padding: const EdgeInsets.all(10),
              child: Hero(tag: 'logo-${widget.ticker}', child: logoAtivo(d?['logo'] ?? widget.logo, widget.ticker, tam: 70)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(widget.ticker, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 32, height: 1, fontWeight: FontWeight.w900, color: Colors.white))),
                const SizedBox(height: 4),
                Row(children: [
                  Flexible(
                    child: Text('${d?['nome'] ?? widget.nome ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF8FB4FF))),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.verified_rounded, color: Color(0xFF3FA2FF), size: 18),
                ]),
                if (setor.isNotEmpty) Text('Empresa do setor de $setor.', maxLines: 2, style: const TextStyle(fontSize: 12.5, color: Colors.white)),
              ]),
            ),
            if (d != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: const Color(0xEE070B2E),
                  border: Border.all(color: v is num && v < 0 ? _vermelho : const Color(0xFF6B5BFF), width: 1.4),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    _ic('ic_ibov', 22),
                    const SizedBox(width: 4),
                    Text(v is num ? '${v >= 0 ? '+' : ''}${_num(v, 2)}%' : '—', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: v is num && v < 0 ? _vermelho : _verde)),
                  ]),
                  Text(_brl(d['preco']), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                  const Text('hoje', style: TextStyle(fontSize: 10, color: Color(0xFFB9C6F0))),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }

  static const _iconeInd = {'pl': 'ic_pl', 'pvp': 'ic_pvp', 'dy': 'ic_dy', 'roe': 'ic_roe', 'margem': 'ic_margem', 'div_pl': 'ic_divida'};
  static const _corInd = {
    'pl': Color(0xFF2F6BFF),
    'pvp': Color(0xFFE0892B),
    'dy': Color(0xFF22C55E),
    'roe': Color(0xFF8B5CF6),
    'margem': Color(0xFFF07A1A),
    'div_pl': Color(0xFF14B8D4)
  };

  void _explicar(Map i) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 56),
          titlePadding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
          contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          actionsPadding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          backgroundColor: const Color(0xFF0A1446),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: _neon, width: 1.5)),
          title: Text('${i['nome']}', style: const TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w900)),
          content: Text('${i['explica']}', style: const TextStyle(fontSize: 14, height: 1.3, color: Colors.white)),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Entendi', style: TextStyle(color: _ciano)))],
        ),
      );

  Widget _indicadores(List<Map> ind) => Container(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
        decoration: _neonBox(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _tituloPainel('ic_ind', 'Indicadores Principais', tam: 14),
          for (var k = 0; k < ind.length; k += 2)
            Padding(
              padding: EdgeInsets.only(top: k == 0 ? 0 : 6),
              child: Row(children: [
                Expanded(child: _ind(ind[k])),
                const SizedBox(width: 6),
                Expanded(child: k + 1 < ind.length ? _ind(ind[k + 1]) : const SizedBox.shrink()),
              ]),
            ),
        ]),
      );

  Widget _ind(Map i) => Pressionavel(
                    aoTocar: () => _explicar(i),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: Color.lerp(_corInd[i['id']] ?? _neon, const Color(0xFF0A1240), 0.72),
                        border: Border.all(color: _corInd[i['id']] ?? _neon, width: 1.3),
                      ),
                      child: Row(children: [
                        _ic(_iconeInd['${i['id']}'] ?? 'ic_ind', 26),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: _corFaixa('${i['faixa']}'))),
                              const SizedBox(width: 3),
                              Expanded(child: Text('${i['nome']}', maxLines: 2, style: const TextStyle(fontSize: 10, height: 1.1, color: Colors.white))),
                              const Icon(Icons.info_outline_rounded, size: 11, color: Color(0xFFB9C6F0)),
                            ]),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(i['valor'] is num ? (i['pct'] == true ? _pct(i['valor']) : _num(i['valor'] as num, 2)) : '—',
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                  );

  Widget _saude(Map? c) {
    final st = '${c?['status'] ?? 'na'}';
    final cor = _corFaixa(st);
    final linhas = ((c?['linhas'] as List?) ?? const []).cast<List>();
    Widget linha(String t, String? valor) => Padding(
          padding: const EdgeInsets.only(top: 5, right: 40),
          child: Row(children: [
            _ic('ic_check', 18),
            const SizedBox(width: 5),
            Expanded(
              child: Text.rich(TextSpan(style: const TextStyle(fontSize: 11, color: Colors.white), children: [
                TextSpan(text: t),
                if (valor != null) TextSpan(text: ': $valor', style: const TextStyle(fontWeight: FontWeight.w900)),
              ])),
            ),
          ]),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _neonBox(),
      child: Stack(children: [
        const Positioned(right: -6, top: 30, width: 70, height: 96, child: Opacity(opacity: 0.55, child: Image(image: AssetImage('assets/mercado/predio.webp'), fit: BoxFit.cover))),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _tituloPainel('ic_coracao', 'A empresa é saudável?', tam: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(colors: [Color.lerp(cor, Colors.white, 0.15)!, Color.lerp(cor, Colors.black, 0.3)!]),
                border: Border.all(color: Color.lerp(cor, Colors.white, 0.4)!),
              ),
              child: Text('${c?['texto'] ?? 'Sem dados'}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
            const SizedBox(height: 4),
            for (final l in linhas) linha('${l[0]}', l[1] is num ? 'R\$ ${_num(l[1] as num, 2)}' : null),
            if (c?['nivel_divida'] != null) linha('Nível de dívida', '${c!['nivel_divida']}'),
            const Spacer(),
            if ('${c?['nota'] ?? ''}'.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0xCC070B2E)),
                child: Text('${c!['nota']}', style: const TextStyle(fontSize: 10.5, color: Colors.white)),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _precoJusto(Map pj) {
    Widget metodo(String nome, Map m) {
      final margem = m['margem'];
      final cor = _corFaixa('${m['status']}');
      return Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nome, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: nome == 'Graham' ? Colors.white : const Color(0xFF8FB4FF))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(m['justo'] is num ? _brl(m['justo']) : 'Sem dados', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white))),
          if (margem is num) ...[
            Text(margem >= 0 ? 'Margem de ${_num(margem, 0)}%' : '${_num(-margem, 0)}% acima', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cor)),
            const SizedBox(height: 4),
            _BarraMargem(margem: margem.toDouble(), alvo: ((pj['margem_alvo'] as num?) ?? 20).toDouble(), cor: cor),
          ],
          const SizedBox(height: 4),
          Text('${m['aviso'] ?? m['como'] ?? ''}', style: const TextStyle(fontSize: 9.5, color: Color(0xFFB9C6F0))),
        ]),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: _neonBox(const Color(0xFF8B5CF6)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _tituloPainel('ic_balanca', 'Preço justo', tam: 15),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          metodo('Graham', (pj['graham'] as Map?) ?? const {}),
          Container(width: 1, height: 70, margin: const EdgeInsets.symmetric(horizontal: 6), color: const Color(0xFF3A4A9A)),
          metodo('Bazin', (pj['bazin'] as Map?) ?? const {}),
        ]),
      ]),
    );
  }

  /// Conclusão: preço de hoje, valor estimado, margem de referência e a leitura em palavras simples (do servidor).
  Widget _conclusao(Map pj) {
    final c = _resumo('preco');
    final linhas = ((c?['linhas'] as List?) ?? const []).cast<List>();
    final estimado = linhas.length > 1 ? linhas[1][1] : null;
    final cor = _corFaixa('${c?['status'] ?? 'na'}');
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 8, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A2A0A), Color(0xFF1A1230)]),
        border: Border.all(color: _ouro, width: 1.8),
        boxShadow: const [BoxShadow(color: Color(0x66F2B84B), blurRadius: 12)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _tituloPainel('ic_lampada', 'Conclusão', tam: 15),
        Text('Preço hoje: ${_brl(_d?['preco'])}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
        if (estimado is num) Text('Valor estimado: ${_brl(estimado)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
        Text('Margem de segurança: ${pj['margem_alvo'] ?? 20}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _ic('ic_alerta', 22),
          const SizedBox(width: 6),
          Expanded(child: Text('${c?['texto'] ?? 'Sem dados'}.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c?['status'] == 'na' ? _ouro : cor))),
        ]),
        const SizedBox(height: 4),
        Text('${c?['nota'] ?? ''} Margem de segurança é quanto o preço está abaixo do valor estimado.', style: const TextStyle(fontSize: 9.5, color: Color(0xFFE5DCC0))),
      ]),
    );
  }

  Widget _dividendos(Map c) {
    final cor = _corFaixa('${c['status']}');
    final linhas = ((c['linhas'] as List?) ?? const []).cast<List>();
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: _neonBox(const Color(0xFF22C55E)),
      child: Row(children: [
        _ic('ic_pvp', 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text('${c['titulo']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white))),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.2), border: Border.all(color: cor)),
                child: Text('${c['texto']}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: cor)),
              ),
            ]),
            for (final l in linhas)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  Expanded(child: Text('${l[0]}', style: const TextStyle(fontSize: 12, color: Colors.white))),
                  Text(l[1] is num ? 'R\$ ${_num(l[1] as num, 2)}' : '—', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
              ),
            if ('${c['nota'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${c['nota']}', style: const TextStyle(fontSize: 10.5, color: Color(0xFFB9C6F0)))),
          ]),
        ),
      ]),
    );
  }

  /// Comprar Ativo: abre a compra da Carteira simulada (T$, dinheiro do jogo) já com este código.
  Widget _botaoComprar() => Semantics(
        button: true,
        label: 'Comprar ativo na Carteira simulada',
        child: Pressionavel(
          aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompraTela(api: widget.api, ativoInicial: widget.ticker))),
          child: Container(
            height: 62,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7BFF4A), Color(0xFF1FB52B)]),
              border: Border.all(color: const Color(0xFFC9FFB0), width: 2),
              boxShadow: const [BoxShadow(color: Color(0xAA22D36B), blurRadius: 16), BoxShadow(color: Color(0xFF0B6B16), offset: Offset(0, 4))],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.keyboard_double_arrow_left_rounded, color: Color(0x88FFFFFF), size: 30),
                SizedBox(width: 24),
                Icon(Icons.shopping_cart_rounded, color: Colors.white, size: 32),
                SizedBox(width: 10),
                Text('Comprar Ativo', style: TextStyle(fontFamily: 'Baloo2', fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFF0B6B16), offset: Offset(0, 2))])),
                SizedBox(width: 24),
                Icon(Icons.keyboard_double_arrow_right_rounded, color: Color(0x88FFFFFF), size: 30),
              ]),
            ),
          ),
        ),
      );
}

/// Barra da margem de segurança: de -50% a +60%, com a marca da margem de referência.
class _BarraMargem extends StatelessWidget {
  const _BarraMargem({required this.margem, required this.alvo, required this.cor});
  final double margem, alvo;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    double pos(double m) => ((m + 50) / 110).clamp(0.0, 1.0);
    // sem LayoutBuilder: a barra fica dentro de um IntrinsicHeight (Graham ao lado do Bazin), que não aceita LayoutBuilder
    return SizedBox(
      height: 12,
      child: Stack(children: [
        Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0x334B82D6))),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: pos(margem)),
          duration: const Duration(milliseconds: 1000),
          curve: Curves.easeOutCubic,
          builder: (ctx, v, _) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: v,
            child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor)),
          ),
        ),
        Align(alignment: Alignment(pos(alvo) * 2 - 1, 0), child: Container(width: 2, color: Colors.white)),
      ]),
    );
  }
}

/// Linha de preço com área degradê, desenhada da esquerda para a direita (t de 0 a 1).
class _Linha extends CustomPainter {
  _Linha(this.v, this.cor, this.t);
  final List<double> v;
  final Color cor;
  final double t;

  @override
  void paint(Canvas c, Size s) {
    final lo = v.reduce(min), hi = v.reduce(max);
    final faixa = hi - lo == 0 ? 1.0 : hi - lo;
    Offset p(int i) => Offset(s.width * i / (v.length - 1), s.height - 6 - (v[i] - lo) / faixa * (s.height - 12));
    final n = max(2, (v.length * t).ceil());
    for (var k = 1; k <= 3; k++) {
      final y = s.height * k / 4;
      c.drawLine(Offset(0, y), Offset(s.width, y), Paint()..color = const Color(0x22FFFFFF));
    }
    final linha = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < n; i++) {
      linha.lineTo(p(i).dx, p(i).dy);
    }
    final area = Path.from(linha)
      ..lineTo(p(n - 1).dx, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(
        area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: 0.35), cor.withValues(alpha: 0)]).createShader(Offset.zero & s));
    c.drawPath(
        linha,
        Paint()
          ..color = cor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeJoin = StrokeJoin.round);
    final fim = p(n - 1);
    c.drawCircle(fim, 7, Paint()..color = cor.withValues(alpha: 0.3));
    c.drawCircle(fim, 4, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_Linha o) => o.t != t || o.v != v;
}

String _usd(Object? v) {
  if (v is! num) return '—';
  final casas = v.abs() >= 1 ? 2 : (v.abs() >= 0.01 ? 4 : 8);
  return 'US\$ ${_num(v, casas)}';
}

String _usdCurto(Object? v) {
  if (v is! num) return '—';
  for (final (lim, suf) in const [(1e12, ' tri'), (1e9, ' bi'), (1e6, ' mi')]) {
    if (v.abs() >= lim) return 'US\$ ${_num(v / lim, 2)}$suf';
  }
  return _usd(v);
}

/// Uma criptomoeda: preço em dólar, variações, gráfico de 1 ano e os seis quadros do app antigo (tendência, desempenho,
/// volatilidade, queda desde a máxima, diluição do token e porte). Dados da CoinGecko, contas do servidor (cripto.py).
class CriptoTela extends StatefulWidget {
  const CriptoTela({super.key, required this.api, required this.id, this.nome, this.simbolo, this.logo});
  final Api api;
  final String id;
  final String? nome, simbolo;
  final Object? logo;

  @override
  State<CriptoTela> createState() => _CriptoTelaState();
}

class _CriptoTelaState extends State<CriptoTela> {
  Map<String, dynamic>? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/mercado/cripto/${widget.id}');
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
        const _FundoMercado(),
        RefreshIndicator(
          onRefresh: _carregar,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
                Row(children: [
                  IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                  Expanded(child: Text(widget.simbolo ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
                ]),
                Entrada(ordem: 0, child: _topo(d)),
                if (d == null && _erro == null)
                  const Padding(
                    padding: EdgeInsets.all(36),
                    child: Column(children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Buscando os dados da moeda…', style: TextStyle(color: _lilas)),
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
                  const SizedBox(height: 10),
                  Entrada(ordem: 1, child: _variacoes(d)),
                  const SizedBox(height: 10),
                  Entrada(ordem: 2, child: _grafico(((d['serie'] as List?) ?? const []).cast<Map>())),
                  _titulo('Em palavras simples', ic: Icons.lightbulb_rounded),
                  for (final (i, c) in ((d['indicadores'] as List?) ?? const []).cast<Map>().indexed) Entrada(ordem: 3 + i, child: _quadro(c)),
                  if (((d['alertas'] as List?) ?? const []).isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.all(12),
                      decoration: _caixa(_ouro, 'moedas'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final a in (d['alertas'] as List)) Text('• $a', style: const TextStyle(fontSize: 12, color: Colors.white)),
                      ]),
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

  Widget _topo(Map? d) {
    final v = d?['var7'];
    final cor = v is num ? (v >= 0 ? _verde : _vermelho) : _lilas;
    final cats = ((d?['categorias'] as List?) ?? const []).join(' · ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF7931A), width: 2),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A3B6E), Color(0xFF0A2755)]),
        image: arteCartao('moedas', opacidade: 0.5),
        boxShadow: const [BoxShadow(color: Color(0x66F7931A), blurRadius: 16)],
      ),
      child: Row(children: [
        Hero(tag: 'logo-${widget.simbolo}', child: logoAtivo(d?['logo'] ?? widget.logo, widget.simbolo ?? '?', tam: 58)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d?['nome'] ?? widget.nome ?? widget.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
            Text([widget.simbolo ?? '', if (d?['rank'] != null) '#${d!['rank']} no ranking', if (cats.isNotEmpty) cats].join(' · '),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: _lilas)),
            const SizedBox(height: 6),
            if (d != null)
              Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
                Text(_usd(d['preco']), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
                if (v is num)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.18), border: Border.all(color: cor)),
                    child: Text('${_pct(v, sinal: true)} em 7 dias', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cor)),
                  ),
              ]),
          ]),
        ),
      ]),
    );
  }

  Widget _variacoes(Map d) {
    Widget item(String t, Object? v, {bool dinheiro = false}) {
      final cor = dinheiro ? const Color(0xFF6CA3FF) : (v is num ? (v >= 0 ? _verde : _vermelho) : const Color(0xFF869AB8));
      return Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: 0.4), cor.withValues(alpha: 0.12)]),
            border: Border.all(color: cor.withValues(alpha: 0.85), width: 1.5),
          ),
          child: Column(children: [
            FittedBox(child: Text(dinheiro ? _usdCurto(v) : _pct(v, sinal: true), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white))),
            Text(t, style: const TextStyle(fontSize: 11, color: Colors.white)),
          ]),
        ),
      );
    }

    return Row(children: [item('7 dias', d['var7']), item('30 dias', d['var30']), item('1 ano', d['var1a']), item('Valor de mercado', d['mcap'], dinheiro: true)]);
  }

  Widget _grafico(List<Map> s) {
    final pts = [for (final p in s) ((p['c'] as num?) ?? 0).toDouble()];
    final sobe = pts.length >= 2 && pts.last >= pts.first;
    final cor = sobe ? _verde : _vermelho;
    String data(String t) => t.length >= 10 ? '${t.substring(8, 10)}/${t.substring(5, 7)}/${t.substring(0, 4)}' : t;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: _caixa(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('Último ano (em dólar)', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
          const Spacer(),
          if (pts.length >= 2 && pts.first > 0) Text(_pct((pts.last / pts.first - 1) * 100, sinal: true), style: TextStyle(fontWeight: FontWeight.w900, color: cor)),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 170,
          child: pts.length < 2
              ? const Center(child: Text('Gráfico indisponível agora.', style: TextStyle(color: _lilas)))
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (ctx, t, _) => CustomPaint(size: Size.infinite, painter: _Linha(pts, cor, t)),
                ),
        ),
        if (s.length >= 2)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Text(data('${s.first['t']}'), style: const TextStyle(fontSize: 11, color: _lilas)),
              const Spacer(),
              Text(data('${s.last['t']}'), style: const TextStyle(fontSize: 11, color: _lilas)),
            ]),
          ),
      ]),
    );
  }

  Widget _quadro(Map c) {
    final cor = _corFaixa('${c['status']}');
    final linhas = ((c['linhas'] as List?) ?? const []).cast<List>();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: _caixa(cor.withValues(alpha: 0.85), arteDe('${c['titulo']}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: cor.withValues(alpha: 0.2), border: Border.all(color: cor)),
            child: Text('${c['icone'] ?? ''}', style: const TextStyle(fontSize: 17)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c['titulo']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.2), border: Border.all(color: cor)),
                child: Text('${c['selo']}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: cor)),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${c['texto']}', style: const TextStyle(fontSize: 13, color: Colors.white, height: 1.3)),
        for (final l in linhas)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(children: [
              Expanded(child: Text('${l[0]}', style: const TextStyle(fontSize: 12.5, color: _lilas))),
              Text('${l[1]}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white)),
            ]),
          ),
        if ('${c['nota'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${c['nota']}', style: const TextStyle(fontSize: 11, color: Color(0xFFB0C6E8)))),
      ]),
    );
  }
}

/// "Análise do sistema": nota de 0 a 100 dos números desta tela (indicadores e resumo), num medidor de jogo.
/// Lê só os números de hoje; não é recomendação e não diz se o preço vai subir.
class CartaoNota extends StatelessWidget {
  const CartaoNota({super.key, required this.nota, this.aoDetalhes});
  final Map nota;
  final VoidCallback? aoDetalhes;

  @override
  Widget build(BuildContext context) {
    final v = ((nota['valor'] as num?) ?? 0).toDouble();
    final cor = _corFaixa('${nota['faixa']}');
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: _neonBox(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _ic('robo', 44),
          const SizedBox(width: 8),
          const Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Análise do Sistema', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white)))),
          if (aoDetalhes != null) _pilula('Ver mais detalhes', aoDetalhes!),
        ]),
        const SizedBox(height: 6),
        IntrinsicHeight(
          child: Row(children: [
            Column(children: [
              SizedBox(
                width: 96,
                height: 96,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: v),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (ctx, x, _) => Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(child: CircularProgressIndicator(value: x / 100, strokeWidth: 10, color: cor, backgroundColor: const Color(0x33FFFFFF), strokeCap: StrokeCap.round)),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(x.round().toString(), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
                      const Text('/100', style: TextStyle(fontSize: 12, color: Colors.white)),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(colors: [Color.lerp(cor, Colors.black, 0.25)!, Color.lerp(cor, Colors.black, 0.5)!]),
                  border: Border.all(color: cor, width: 1.4),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _ic('ic_estrela', 18),
                  const SizedBox(width: 4),
                  Text('${nota['rotulo'] ?? ''}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
              ),
            ]),
            Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), color: const Color(0xFF3A4A9A)),
            Expanded(
              child: Stack(children: [
                Positioned(right: 0, bottom: 0, child: Opacity(opacity: 0.85, child: _ic('seta', 64))),
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Nota nos indicadores', style: TextStyle(fontSize: 12, color: Color(0xFFB9C6F0), fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('${nota['texto'] ?? ''}', style: const TextStyle(fontSize: 14, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text('${nota['nota'] ?? ''}', style: const TextStyle(fontSize: 10.5, color: Color(0xFFB9C6F0))),
                ]),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Topo comum das telas de ativo: logo, nome, código, preço e a variação do dia.
Widget _topoAtivo({required String ticker, required String nome, String? sub, Object? logo, num? preco, num? varDia, String moeda = 'R\$'}) {
  final cor = varDia == null ? _lilas : (varDia >= 0 ? _verde : _vermelho);
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _ouro, width: 2),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A1D78), Color(0xFF160B33)]),
      image: arteCartao('touro', opacidade: 0.45),
      boxShadow: const [BoxShadow(color: Color(0x66F2B84B), blurRadius: 16)],
    ),
    child: Row(children: [
      logoAtivo(logo, ticker, tam: 58),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
          if (sub != null) Text(sub, maxLines: 2, style: const TextStyle(fontSize: 12.5, color: _lilas)),
          const SizedBox(height: 6),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
            if (preco != null) Text('$moeda ${_num(preco, 2)}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
            if (varDia != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.18), border: Border.all(color: cor)),
                child: Text('${_pct(varDia, sinal: true)} hoje', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cor)),
              ),
          ]),
        ]),
      ),
    ]),
  );
}

Widget _cartaoSimples(Map c) {
  final cor = _corFaixa('${c['status']}');
  return Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: _caixa(c['status'] == 'na' ? const Color(0xFF8E6CE0) : cor.withValues(alpha: 0.85), 'moedas'),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${c['titulo']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
      const SizedBox(height: 4),
      Text('${c['valor'] ?? ''}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: c['status'] == 'na' ? _ouro : cor)),
      const SizedBox(height: 4),
      Text('${c['texto'] ?? ''}', style: const TextStyle(fontSize: 12, color: Color(0xFFE2D8FA))),
    ]),
  );
}

Widget _telaBase(BuildContext context, String titulo, Future<void> Function() recarregar, List<Widget> filhos) => Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(fit: StackFit.expand, children: [
        const _FundoMercado(),
        RefreshIndicator(
          onRefresh: recarregar,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
                SafeArea(
                  bottom: false,
                  child: Row(children: [
                    IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                    Expanded(child: Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
                  ]),
                ),
                ...filhos,
              ]),
            ),
          ),
        ),
      ]),
    );

/// FII ou ETF: preço, gráfico de velas real e os cartões em palavras simples (rendimento do mês, do que vive, o que acompanha).
class FundoTela extends StatefulWidget {
  const FundoTela({super.key, required this.api, required this.ticker, this.nome, this.logo});
  final Api api;
  final String ticker;
  final String? nome;
  final Object? logo;

  @override
  State<FundoTela> createState() => _FundoTelaState();
}

class _FundoTelaState extends State<FundoTela> {
  Map? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/mercado/fundo/${widget.ticker}');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final tipo = d?['tipo'] == 'fii' ? 'Fundo imobiliário' : 'ETF';
    return _telaBase(context, widget.ticker, _carregar, [
      Entrada(
        ordem: 0,
        child: _topoAtivo(
            ticker: widget.ticker, nome: '${d?['nome'] ?? widget.nome ?? widget.ticker}', sub: d == null ? null : '$tipo · ${d['setor'] ?? ''}',
            logo: d?['logo'] ?? widget.logo, preco: d?['preco'] as num?, varDia: d?['var_dia'] as num?),
      ),
      if (d == null && _erro == null) const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator(color: _ouro))),
      if (d == null && _erro != null)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
            TextButton(onPressed: _carregar, child: const Text('Tentar de novo', style: TextStyle(color: _ouro))),
          ]),
        ),
      if (d != null) ...[
        const SizedBox(height: 10),
        Entrada(
          ordem: 1,
          child: GraficoVelas(
            inicial: ((d['serie'] as List?) ?? const []).cast<Map>(),
            carregar: (p) => widget.api.get('/mercado/fundo/${widget.ticker}/historico?periodo=$p'),
          ),
        ),
        _titulo('Em palavras simples', ic: Icons.lightbulb_rounded),
        for (final (i, c) in ((d['resumo'] as List?) ?? const []).cast<Map>().indexed) Entrada(ordem: 2 + i, child: _cartaoSimples(c)),
        const SizedBox(height: 14),
        Text('${d['aviso'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: _lilas)),
      ],
    ]);
  }
}

/// Um título do Tesouro Direto: taxa de hoje, preço, gráfico do preço no último ano e o que ele paga.
class TesouroTela extends StatefulWidget {
  const TesouroTela({super.key, required this.api, required this.id, this.nome});
  final Api api;
  final String id;
  final String? nome;

  @override
  State<TesouroTela> createState() => _TesouroTelaState();
}

class _TesouroTelaState extends State<TesouroTela> {
  Map? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/mercado/tesouro/${widget.id}');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final serie = ((d?['serie'] as List?) ?? const []).cast<Map>();
    final varAno = d?['variacao'];
    return _telaBase(context, '${d?['nome'] ?? widget.nome ?? 'Tesouro'}', _carregar, [
      if (d == null && _erro == null) const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator(color: _ouro))),
      if (d == null && _erro != null)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
            TextButton(onPressed: _carregar, child: const Text('Tentar de novo', style: TextStyle(color: _ouro))),
          ]),
        ),
      if (d != null) ...[
        Entrada(
          ordem: 0,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: _caixa(_ouro, 'cofre'),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Taxa de hoje', style: TextStyle(fontSize: 12.5, color: _lilas)),
                  Text(d['taxa'] is num ? '${_num(d['taxa'] as num, 2)}% ao ano' : '—', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 24, fontWeight: FontWeight.w900, color: _ouro)),
                  Text('Vence em ${dataVela('${d['vencimento']}')}', style: const TextStyle(fontSize: 12.5, color: Colors.white)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('Preço de 1 título', style: TextStyle(fontSize: 12, color: _lilas)),
                Text(_brl(d['pu']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                if (varAno is num) Text('${_pct(varAno, sinal: true)} em 1 ano', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: varAno >= 0 ? _verde : _vermelho)),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        if (serie.length >= 2)
          Entrada(
            ordem: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: const Color(0xFF0D0726), border: Border.all(color: _ouro.withValues(alpha: 0.75), width: 1.6)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Preço do título no último ano', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(height: 8),
                SizedBox(height: 180, child: CustomPaint(size: Size.infinite, painter: PintorVelas(serie, velas: false))),
                const SizedBox(height: 4),
                Row(children: [
                  Text(dataVela('${serie.first['t']}'), style: const TextStyle(fontSize: 10.5, color: _lilas)),
                  const Spacer(),
                  Text(dataVela('${serie.last['t']}'), style: const TextStyle(fontSize: 10.5, color: _lilas)),
                ]),
              ]),
            ),
          ),
        _titulo('Em palavras simples', ic: Icons.lightbulb_rounded),
        Entrada(ordem: 2, child: _cartaoSimples({'titulo': 'Como ele rende?', 'status': 'na', 'valor': '${d['titulo']}', 'texto': '${d['explica'] ?? ''}'})),
        Entrada(
          ordem: 3,
          child: _cartaoSimples({
            'titulo': 'E se eu vender antes?',
            'status': 'na',
            'valor': 'Vale o preço do dia',
            'texto': 'A taxa só é garantida levando até o vencimento. Vendendo antes, você recebe o preço do dia, que pode estar acima ou abaixo.'
          }),
        ),
        const SizedBox(height: 14),
        Text('${d['aviso'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: _lilas)),
      ],
    ]);
  }
}
