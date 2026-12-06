import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'arte_cartao.dart';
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
const _fundo = Color(0xFF120A2C);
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

/// Fundo das telas do Mercado: roxo noturno com brilho dourado no alto (mesma família do Trade Battle).
class _FundoJogo extends StatelessWidget {
  const _FundoJogo();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -1.1), radius: 1.3, colors: [Color(0xFF3A1D78), Color(0xFF1A0E3E), _fundo], stops: [0, 0.45, 1]),
        ),
      );
}

/// Abas de tipo de ativo (Ações, FIIs, ETFs, Cripto, Tesouro): botões de jogo, o escolhido em dourado.
Widget abasAtivo(List<(String, String, IconData)> abas, String atual, void Function(String) trocar) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (id, rot, ic) in abas)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Pressionavel(
              aoTocar: () => trocar(id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: atual == id
                      ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD36B), Color(0xFFE09A1E)])
                      : const LinearGradient(colors: [Color(0xFF2E1A5E), Color(0xFF1E1042)]),
                  border: Border.all(color: atual == id ? const Color(0xFFFFE7A3) : const Color(0xFF5A3FA0), width: 1.4),
                  boxShadow: atual == id ? const [BoxShadow(color: Color(0x77F2B84B), blurRadius: 10)] : null,
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(ic, size: 17, color: atual == id ? const Color(0xFF2A1600) : Colors.white),
                  const SizedBox(width: 5),
                  Text(rot, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: atual == id ? const Color(0xFF2A1600) : Colors.white)),
                ]),
              ),
            ),
          ),
      ]),
    );

/// Saldo da Carteira simulada (T$) no canto da tela, como as moedas de um jogo.
Widget _chipSaldo(num v) => Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: const Color(0xFF221447),
        border: Border.all(color: _ouro, width: 1.4),
        boxShadow: const [BoxShadow(color: Color(0x55F2B84B), blurRadius: 8)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.monetization_on_rounded, color: _ouro, size: 18),
        const SizedBox(width: 4),
        Text('T\$ ${_num(v, 0)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _ouro)),
      ]),
    );

/// Cor de cada setor nas linhas das empresas.
Color _corSetor(String s) {
  const cores = [Color(0xFF6CA3FF), Color(0xFF2BA7C9), Color(0xFF26D07C), Color(0xFFF2B84B), Color(0xFFFF6B8A), Color(0xFFFF8A3D), Color(0xFF4B7DFF), Color(0xFF4F9BFF)];
  return cores[s.codeUnits.fold<int>(0, (a, b) => a + b) % cores.length];
}

/// Ondinha decorativa no pé dos cartões do Mercado hoje (sobe no dia de alta, desce no de queda).
class _Onda extends CustomPainter {
  _Onda(this.cor, this.sobe);
  final Color cor;
  final bool sobe;

  @override
  void paint(Canvas c, Size s) {
    final p = Path();
    for (var i = 0; i <= 30; i++) {
      final x = s.width * i / 30;
      final tend = (sobe ? -1 : 1) * 18 * i / 30;
      final y = s.height * 0.78 + tend + sin(i * 0.9) * 4;
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    final area = Path.from(p)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(
        area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: 0.3), cor.withValues(alpha: 0)]).createShader(Offset.zero & s));
    c.drawPath(
        p,
        Paint()
          ..color = cor.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_Onda o) => o.cor != cor || o.sobe != sobe;
}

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

  Object? _saldo; // patrimônio da Carteira simulada, em T$

  Future<void> _carregarSaldo() async {
    try {
      final c = await widget.api.get('/carteira');
      if (mounted) setState(() => _saldo = c['patrimonio']);
    } catch (_) {}
  }

  Future<void> _carregar() async {
    _carregarSaldo();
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
          : AcaoTela(api: widget.api, ticker: '${e['ticker']}', nome: '${e['nome']}', logo: e['logo'])));

  static const _abas = [
    ('acoes', 'Ações', Icons.candlestick_chart_rounded),
    ('fii', 'FIIs', Icons.apartment_rounded),
    ('etf', 'ETFs', Icons.pie_chart_rounded),
    ('cripto', 'Cripto', Icons.currency_bitcoin_rounded),
    ('tesouro', 'Tesouro', Icons.account_balance_rounded),
  ];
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

  List<Widget> _listaAba(Map d) {
    if (_aba == 'tesouro') {
      if (_tesouroFalhou) {
        return [Center(child: TextButton(onPressed: _carregarTesouro, child: const Text('Não consegui os títulos agora. Tentar de novo', style: TextStyle(color: _ouro))))];
      }
      if (_tesouro == null) return [const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: _ouro)))];
      return [for (final (i, t) in _tesouro!.indexed) Entrada(ordem: 3 + i, child: _linhaTesouro(t))];
    }
    final chave = const {'acoes': 'populares', 'fii': 'fiis', 'etf': 'etfs', 'cripto': 'criptos'}[_aba]!;
    final itens = ((d[chave] as List?) ?? const []).cast<Map>();
    return [
      for (final (i, e) in itens.indexed)
        Entrada(ordem: 3 + i, child: i == 0 && _aba == 'acoes' ? TourAlvo(id: 'mercado_acao', child: _linhaEmpresa(e)) : _linhaEmpresa(e)),
    ];
  }

  Widget _linhaTesouro(Map t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Pressionavel(
          aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TesouroTela(api: widget.api, id: '${t['id']}', nome: '${t['nome']}'))),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            decoration: _caixa(const Color(0xFF3DDC97), 'cofre'),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x333DDC97), border: Border.all(color: const Color(0xFF3DDC97), width: 1.5)),
                child: const Icon(Icons.account_balance_rounded, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                  Text('Vence em ${dataVela('${t['vencimento']}')} · ${_brl(t['pu'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: _lilas)),
                ]),
              ),
              if (t['taxa'] is num)
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${_num(t['taxa'] as num, 2)}%', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _ouro)),
                  const Text('ao ano', style: TextStyle(fontSize: 10.5, color: _lilas)),
                ]),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: _fundo,
      body: Stack(fit: StackFit.expand, children: [
        const _FundoJogo(),
        RefreshIndicator(
          onRefresh: _carregar,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(controller: _rolagem, padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
                Row(children: [
                  IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                  const Expanded(child: Text('Pesquisar ativos', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
                  if (_saldo is num) _chipSaldo(_saldo as num),
                ]),
                Entrada(ordem: 0, child: _campoBusca()),
                if (_achados != null || _buscando) Entrada(ordem: 0, child: _resultados()),
                if (d == null && _erro == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                if (d == null && _erro != null) Padding(padding: const EdgeInsets.all(20), child: Text(_erro!, style: const TextStyle(color: Colors.white))),
                if (d != null) ...[
                  if (((d['hoje'] as List?) ?? const []).isNotEmpty) ...[
                    _titulo('Mercado hoje', ic: Icons.show_chart_rounded),
                    Entrada(ordem: 1, child: _hoje(((d['hoje'] as List?) ?? const []).cast<Map>())),
                  ],
                  const SizedBox(height: 14),
                  Entrada(ordem: 2, child: abasAtivo(_abas, _aba, _trocarAba)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                    child: Text(_descAba(d), style: const TextStyle(fontSize: 12, color: _lilas)),
                  ),
                  ..._listaAba(d),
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

  Widget _campoBusca() => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: const Color(0xE6221447),
          border: Border.all(color: _ouro, width: 1.6),
          boxShadow: const [BoxShadow(color: Color(0x55F2B84B), blurRadius: 14)],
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
            prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFFFFD36B)),
            suffixIcon: _busca.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, color: _lilas),
                    onPressed: () {
                      _busca.clear();
                      _digitou('');
                    }),
            hintText: 'Busque: Petrobras, VALE3, MXRF11, bitcoin…',
            hintStyle: const TextStyle(color: Color(0xFFA899D4), fontWeight: FontWeight.w500),
          ),
        ),
      );

  Widget _resultados() {
    final r = _achados ?? const [];
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(6),
      decoration: _caixa(const Color(0xFF4F88E6), 'cidade'),
      child: _buscando && r.isEmpty
          ? const Padding(padding: EdgeInsets.all(14), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))))
          : r.isEmpty
              ? const Padding(padding: EdgeInsets.all(14), child: Text('Nenhum ativo encontrado.', style: TextStyle(color: _lilas)))
              : Column(children: [for (final e in r) _linhaEmpresa(e, compacta: true)]),
    );
  }

  static const _arteHoje = {'Ibovespa': 'velas', 'Dólar': 'moedas', 'Bitcoin': 'cofre', 'Índice do medo': 'touro'};

  static const _visualHoje = {
    'Ibovespa': (Icons.show_chart_rounded, Color(0xFF6CA3FF)),
    'Dólar': (Icons.attach_money_rounded, Color(0xFF26D07C)),
    'Bitcoin': (Icons.currency_bitcoin_rounded, Color(0xFFF7931A)),
    'Índice do medo': (Icons.psychology_rounded, Color(0xFFFF6B8A)),
  };

  // Cartões de altura fixa (no tablet não sobra espaço vazio): cor e ícone de cada indicador, a variação em destaque
  // e uma ondinha subindo ou descendo conforme o dia.
  Widget _hoje(List<Map> itens) => LayoutBuilder(builder: (ctx, c) {
        final w = (c.maxWidth - 8) / 2;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final it in itens)
            SizedBox(
              width: w,
              height: 110,
              child: Builder(builder: (ctx) {
                final (ic, cor) = _visualHoje['${it['rotulo']}'] ?? (Icons.insights_rounded, const Color(0xFF6CA3FF));
                final v = it['var'];
                final nota = '${it['nota'] ?? ''}';
                final corVar = v is num
                    ? (v >= 0 ? _verde : _vermelho)
                    : nota.contains('alto')
                        ? _vermelho
                        : nota.contains('aten')
                            ? _ouro
                            : _verde;
                return Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: cor, width: 1.6),
                    gradient:
                        LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(cor, const Color(0xFF0B2C5E), 0.35)!, Color.lerp(cor, const Color(0xFF082450), 0.8)!]),
                    image: arteCartao(_arteHoje['${it['rotulo']}'] ?? 'velas', opacidade: 0.5),
                    boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.4), blurRadius: 14)],
                  ),
                  child: Stack(children: [
                    Positioned.fill(child: CustomPaint(painter: _Onda(corVar, v is num ? v >= 0 : !nota.contains('alto')))),
                    Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: cor.withValues(alpha: 0.35), border: Border.all(color: Colors.white.withValues(alpha: 0.6))),
                          child: Icon(ic, color: Colors.white, size: 20),
                        )),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 50, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${it['rotulo']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
                        FittedBox(child: Text('${it['valor']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0x99082450), border: Border.all(color: corVar)),
                          child: Text(nota.isNotEmpty ? nota : _pct(v, sinal: true), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: corVar)),
                        ),
                      ]),
                    ),
                  ]),
                );
              }),
            ),
        ]);
      });

  Widget _linhaEmpresa(Map e, {bool compacta = false}) => Padding(
        padding: EdgeInsets.only(bottom: compacta ? 2 : 8),
        child: Pressionavel(
          aoTocar: () => _abrir(e),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
            decoration: compacta ? null : _caixa(_corSetor('${e['setor'] ?? ''}'), arteDe('${e['setor'] ?? ''}')),
            child: Row(children: [
              Hero(tag: 'logo-${e['ticker']}', child: logoAtivo(e['logo'], '${e['ticker']}', tam: compacta ? 38 : 44)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${e['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                  Text('${e['ticker']} · ${e['setor'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: _lilas)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ]),
          ),
        ),
      );
}

/// Uma ação: preço e variação, gráfico (6 meses, 1 ano, 5 anos), resumo em palavras simples, preço justo e indicadores.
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
  String? _aberto; // indicador com a explicação aberta

  @override
  void initState() {
    super.initState();
    Tour.evento('tela_acao');
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final r = await widget.api.get('/mercado/acao/${widget.ticker}');
      if (mounted) {
        setState(() {
          _d = r;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: _fundo,
      body: Stack(fit: StackFit.expand, children: [
        const _FundoJogo(),
        RefreshIndicator(
          onRefresh: _carregar,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
                Row(children: [
                  IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                  Expanded(child: Text(widget.ticker, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
                ]),
                Entrada(ordem: 0, child: _topo(d)),
                if (d == null && _erro == null)
                  const Padding(
                    padding: EdgeInsets.all(36),
                    child: Column(children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Buscando os dados da empresa…', style: TextStyle(color: _lilas)),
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
                    _titulo('Análise do sistema', ic: Icons.auto_awesome_rounded),
                    Entrada(ordem: 2, child: CartaoNota(nota: d['nota'] as Map)),
                  ],
                  _titulo('Em palavras simples', ic: Icons.lightbulb_rounded),
                  for (final (i, c) in ((d['resumo'] as List?) ?? const []).cast<Map>().indexed)
                    Entrada(ordem: 2 + i, child: i < 2 ? TourAlvo(id: i == 0 ? 'acao_preco' : 'acao_saude', child: _cartaoResumo(c)) : _cartaoResumo(c)),
                  _titulo('Preço justo', ic: Icons.gps_fixed_rounded),
                  Entrada(ordem: 5, child: _precoJusto((d['preco_justo'] as Map?) ?? const {})),
                  _titulo('Indicadores', ic: Icons.analytics_rounded),
                  Entrada(ordem: 6, child: _indicadores(((d['indicadores'] as List?) ?? const []).cast<Map>())),
                  if (((d['alertas'] as List?) ?? const []).isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: _caixa(_ouro, 'moedas'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Row(children: [
                          Icon(Icons.info_rounded, color: _ouro, size: 18),
                          SizedBox(width: 6),
                          Text('Sobre os dados', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                        ]),
                        for (final a in (d['alertas'] as List)) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $a', style: const TextStyle(fontSize: 12, color: _lilas))),
                      ]),
                    ),
                  ],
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
    final v = d?['var_dia'];
    final cor = v is num ? (v >= 0 ? _verde : _vermelho) : _lilas;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _ouro, width: 2),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1C50A0), Color(0xFF0A2755)]),
        image: arteCartao('touro', opacidade: 0.5),
        boxShadow: const [BoxShadow(color: Color(0x66F2B84B), blurRadius: 16)],
      ),
      child: Row(children: [
        Hero(tag: 'logo-${widget.ticker}', child: logoAtivo(d?['logo'] ?? widget.logo, widget.ticker, tam: 58)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d?['nome'] ?? widget.nome ?? widget.ticker}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
            Text('${widget.ticker}${d?['setor'] != null ? ' · ${d!['setor']}' : ''}', style: const TextStyle(fontSize: 12.5, color: _lilas)),
            const SizedBox(height: 6),
            if (d != null)
              Wrap(crossAxisAlignment: WrapCrossAlignment.end, children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ((d['preco'] as num?) ?? 0).toDouble()),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (ctx, x, _) => Text(_brl(x), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
                const SizedBox(width: 8),
                if (v is num)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.18), border: Border.all(color: cor)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(v >= 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: cor, size: 18),
                      Text('${_pct(v.abs())} hoje', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cor)),
                    ]),
                  ),
              ]),
          ]),
        ),
      ]),
    );
  }

  static const _iconeResumo = {'preco': Icons.gps_fixed_rounded, 'saude': Icons.favorite_rounded, 'dividendos': Icons.payments_rounded};

  Widget _cartaoResumo(Map c) {
    final cor = _corFaixa('${c['status']}');
    final linhas = ((c['linhas'] as List?) ?? const []).cast<List>();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: _caixa(cor.withValues(alpha: 0.85), const {'preco': 'seta', 'saude': 'cidade', 'dividendos': 'moedas'}['${c['id']}']),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(shape: BoxShape.circle, color: cor.withValues(alpha: 0.2), border: Border.all(color: cor)),
            child: Icon(_iconeResumo['${c['id']}'] ?? Icons.info_rounded, color: cor, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c['titulo']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.2), border: Border.all(color: cor)),
                child: Text('${c['texto']}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: cor)),
              ),
            ]),
          ),
        ]),
        for (final l in linhas)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Expanded(child: Text('${l[0]}', style: const TextStyle(fontSize: 13, color: _lilas))),
              Text(c['id'] == 'preco' ? _brl(l[1]) : (l[1] is num ? 'R\$ ${_num(l[1] as num, 2)}' : '—'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
            ]),
          ),
        if (c['nivel_divida'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              const Expanded(child: Text('Nível de dívida', style: TextStyle(fontSize: 13, color: _lilas))),
              Text('${c['nivel_divida']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
            ]),
          ),
        if ('${c['nota'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${c['nota']}', style: const TextStyle(fontSize: 11.5, color: Color(0xFFB0C6E8)))),
      ]),
    );
  }

  Widget _precoJusto(Map pj) {
    final preco = _d?['preco'];
    Widget metodo(String nome, Map m) {
      final cor = _corFaixa('${m['status']}');
      final margem = m['margem'];
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: _caixa(cor.withValues(alpha: 0.85), nome == 'Graham' ? 'loja' : 'cofre'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nome, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 4),
            FittedBox(child: Text(m['justo'] is num ? _brl(m['justo']) : 'Sem dados', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: m['justo'] is num ? Colors.white : _lilas))),
            if (margem is num) ...[
              const SizedBox(height: 4),
              Text(margem >= 0 ? 'Margem de ${_num(margem, 0)}%' : '${_num(-margem, 0)}% acima', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cor)),
              const SizedBox(height: 6),
              _BarraMargem(margem: margem.toDouble(), alvo: ((pj['margem_alvo'] as num?) ?? 20).toDouble(), cor: cor),
            ],
            const SizedBox(height: 6),
            Text('${m['aviso'] ?? m['como'] ?? ''}', style: const TextStyle(fontSize: 11, color: Color(0xFFB0C6E8))),
          ]),
        ),
      );
    }

    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          metodo('Graham', (pj['graham'] as Map?) ?? const {}),
          const SizedBox(width: 8),
          metodo('Bazin', (pj['bazin'] as Map?) ?? const {}),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('Preço hoje: ${_brl(preco)}. Margem de segurança é quanto o preço está abaixo do valor estimado; a referência aqui é ${pj['margem_alvo'] ?? 20}%.',
            style: const TextStyle(fontSize: 11.5, color: _lilas)),
      ),
    ]);
  }

  Widget _indicadores(List<Map> ind) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final i in ind)
          LayoutBuilder(builder: (ctx, c) {
            final w = (MediaQuery.sizeOf(ctx).width.clamp(0, 720) - 32) / 2;
            final cor = _corFaixa('${i['faixa']}');
            final v = i['valor'];
            final aberto = _aberto == i['id'];
            return SizedBox(
              width: aberto ? w * 2 + 8 : w,
              child: Pressionavel(
                aoTocar: () => setState(() => _aberto = aberto ? null : '${i['id']}'),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.all(12),
                  decoration: _caixa(cor.withValues(alpha: 0.8), arteDe('${i['id']}')),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: cor, boxShadow: [BoxShadow(color: cor, blurRadius: 6)])),
                      const SizedBox(width: 6),
                      Expanded(child: Text('${i['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _lilas))),
                      Icon(aberto ? Icons.expand_less_rounded : Icons.info_outline_rounded, size: 16, color: _lilas),
                    ]),
                    const SizedBox(height: 4),
                    Text(v is num ? (i['pct'] == true ? _pct(v) : _num(v, 2)) : '—', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
                    if (aberto) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${i['explica']}', style: const TextStyle(fontSize: 12, color: Colors.white))),
                  ]),
                ),
              ),
            );
          }),
        const Text('Cor do ponto: faixa geral de referência (verde, amarelo, vermelho). Cada setor tem seus próprios patamares.', style: TextStyle(fontSize: 11, color: _lilas)),
      ]);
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
      backgroundColor: _fundo,
      body: Stack(fit: StackFit.expand, children: [
        const _FundoJogo(),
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
                Text(_usd(d['preco']), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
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
  const CartaoNota({super.key, required this.nota});
  final Map nota;

  @override
  Widget build(BuildContext context) {
    final v = ((nota['valor'] as num?) ?? 0).toDouble();
    final cor = _corFaixa('${nota['faixa']}');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _caixa(_ouro, 'touro'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox(
            width: 86,
            height: 86,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: v),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (ctx, x, _) => Stack(alignment: Alignment.center, children: [
                SizedBox.expand(child: CircularProgressIndicator(value: x / 100, strokeWidth: 9, color: cor, backgroundColor: const Color(0x33FFFFFF))),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(x.round().toString(), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
                  const Text('/100', style: TextStyle(fontSize: 11, color: _lilas)),
                ]),
              ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Nota nos indicadores', style: TextStyle(fontSize: 12.5, color: _lilas, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: cor.withValues(alpha: 0.2), border: Border.all(color: cor)),
                child: Text('${nota['rotulo'] ?? ''}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: cor)),
              ),
              const SizedBox(height: 6),
              Text('${nota['texto'] ?? ''}', style: const TextStyle(fontSize: 12.5, color: Colors.white)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 14, color: _lilas),
          const SizedBox(width: 5),
          Expanded(child: Text('${nota['nota'] ?? ''}', style: const TextStyle(fontSize: 11, color: _lilas))),
        ]),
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
            if (preco != null) Text('$moeda ${_num(preco, 2)}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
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
      backgroundColor: _fundo,
      body: Stack(fit: StackFit.expand, children: [
        const _FundoJogo(),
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
                  Text(d['taxa'] is num ? '${_num(d['taxa'] as num, 2)}% ao ano' : '—', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: _ouro)),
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
