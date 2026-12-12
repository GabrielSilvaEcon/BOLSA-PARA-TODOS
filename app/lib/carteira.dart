import 'dart:math' as math;
import 'ds.dart';

import 'package:flutter/material.dart';

import 'api.dart';
import 'tour.dart';
import 'carteira_extra.dart';
import 'compra.dart';
import 'ativo_carteira.dart';
import 'missoes.dart';
import 'navegacao.dart';
import 'ranking.dart';

/// Carteira igual à do app antigo (carteira_game.py + carteira_visual.py), com as mesmas medidas e cores:
///   1. cartão "Carteira" com o valor total e a variação desde o último fechamento
///   2. Disponível · Investido · Resultado
///   3. Comprar (verde) e Vender (vermelho)
///   4. abas por categoria com o número de ativos (a fileira rola de lado)
///   5. "Meus Ativos" + ordenação
///   6. grade de cartões dos ativos (logo, código, nome, quantidade, valor, resultado e peso), com o desenho de fundo de cada categoria
///   7. Ranking e Minhas Missões lado a lado, e os atalhos "Mais da sua carteira"
/// Dados do servidor (`GET /carteira`). O cabeçalho (nível, moedas, ranking, sino) é o fixo do app.
class CarteiraTela extends StatefulWidget {
  const CarteiraTela({super.key, required this.api});
  final Api api;

  @override
  State<CarteiraTela> createState() => _CarteiraTelaState();
}

// ------------------------------------------------------------------ cores e textos do app antigo
const _branco = Color(0xFFF4F6FF);
const _lila = Color(0xFFC2D5F2);
const _verde = Color(0xFF3DDC97);
const _vermelho = Color(0xFFFF5B6E);


/// Unidade da quantidade por categoria.
const _unidade = {'acao': 'ações', 'fii': 'cotas', 'etf': 'cotas', 'fundo': 'cotas', 'rf': 'títulos', 'cripto': 'un.'};

/// Abas: (classe, rótulo, ícone). Classe nula = todos.
const _abas = <(String?, String, String)>[
  (null, 'Todos', 'assets/carteira/valor.webp'),
  ('acao', 'Ações', 'assets/carteira/acoes.webp'),
  ('fii', 'FIIs', '🏢'),
  ('cripto', 'Cripto', 'assets/carteira/cripto.webp'),
  ('etf', 'ETFs', 'assets/carteira/etf.webp'),
  ('fundo', 'Fundos', 'assets/fundo_app.webp'),
  ('rf', 'Renda fixa', '🏦'),
];

const _ordens = ['Maior valor', 'Melhor resultado', 'Pior resultado', 'Nome'];

class _CarteiraTelaState extends State<CarteiraTela> {
  Map<String, dynamic>? _cart;
  String? _erro;
  bool _carregando = true;
  String? _aba;
  String _ordem = _ordens.first;
  final _apelido = TextEditingController();
  bool _aceito = false;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    Tour.evento('tela_carteira');
    _carregar();
  }

  @override
  void dispose() {
    _apelido.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final r = await widget.api.get('/carteira');
      setState(() => _cart = r);
    } catch (e) {
      setState(() => _erro = 'Não consegui carregar a sua carteira agora.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _comecar() async {
    setState(() => _enviando = true);
    try {
      await widget.api.post('/carteira/comecar', {'apelido': _apelido.text.trim(), 'aceito': _aceito});
      await _carregar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _abrirCompra(String lado) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => CompraTela(api: widget.api, ladoInicial: lado)));
    if (ok == true) _carregar();
    if (ok == true && lado == 'C') Tour.evento('compra'); // tour guiado: primeira compra
  }

  void _emBreve(String nome) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$nome: em breve no app novo')));

  // ------------------------------------------------------------------ dados
  List<Map<String, dynamic>> get _todas => ((_cart?['posicoes'] as List?) ?? const []).cast<Map<String, dynamic>>();

  int _contar(String? classe) => classe == null ? _todas.length : _todas.where((p) => p['classe'] == classe).length;

  List<Map<String, dynamic>> get _visiveis {
    final lista = _aba == null ? [..._todas] : _todas.where((p) => p['classe'] == _aba).toList();
    num valor(Map<String, dynamic> p) => (p['valor'] as num?) ?? 0;
    num res(Map<String, dynamic> p) => (p['pct'] as num?) ?? 0;
    switch (_ordem) {
      case 'Melhor resultado':
        lista.sort((a, b) => res(b).compareTo(res(a)));
        break;
      case 'Pior resultado':
        lista.sort((a, b) => res(a).compareTo(res(b)));
        break;
      case 'Nome':
        lista.sort((a, b) => _codigo(a).compareTo(_codigo(b)));
        break;
      default:
        lista.sort((a, b) => valor(b).compareTo(valor(a)));
    }
    return lista;
  }

  String _codigo(Map<String, dynamic> p) {
    final rot = (p['nome'] as String?) ?? (p['id'] as String?) ?? '';
    return rot.contains(' · ') ? rot.split(' · ').last : rot;
  }

  // ------------------------------------------------------------------ formatos (iguais aos do app antigo)
  /// "T$ 1.234,56"; com `semCentavos`, "T$ 1.234".
  String _moeda(Object? v, {bool semCentavos = false}) {
    if (v is! num) return '—';
    final neg = v < 0;
    final cents = (v.abs() * 100).round();
    final inteiro = (cents ~/ 100).toString();
    final buf = StringBuffer();
    for (var i = 0; i < inteiro.length; i++) {
      if (i > 0 && (inteiro.length - i) % 3 == 0) buf.write('.');
      buf.write(inteiro[i]);
    }
    final centavos = semCentavos ? '' : ',${(cents % 100).toString().padLeft(2, '0')}';
    return '${neg ? '−' : ''}T\$ $buf$centavos';
  }

  /// 1.2345 (já em %) vira "+1,23%"; negativo com o sinal de menos tipográfico.
  String _pct(num? v) {
    if (v == null) return '—';
    final s = '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(2).replaceAll('.', ',')}%';
    return s;
  }

  Color _corPct(num? v) => (v == null || v.abs() < 0.005) ? _lila : (v > 0 ? _verde : _vermelho);

  String _seta(num? v) => (v == null || v.abs() < 0.005) ? '' : (v > 0 ? '▲ ' : '▼ ');

  /// Quantidade como no app antigo: inteira sem casas; fracionária com até 4 casas.
  String _qtd(Object? v) {
    if (v is! num) return '—';
    if (v == v.roundToDouble()) return v.toInt().toString();
    var s = v.toStringAsFixed(4);
    s = s.replaceFirst(RegExp(r'0+$'), '');
    return s.replaceAll('.', ',');
  }

  // ------------------------------------------------------------------ tela
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          RefreshIndicator(
            onRefresh: _carregar,
            child: LayoutBuilder(
              builder: (context, caixa) {
                final largura = math.min(caixa.maxWidth, 520.0);
                return ListView(
                  padding: EdgeInsets.symmetric(horizontal: math.max(8, (caixa.maxWidth - largura) / 2 + 8), vertical: 10),
                  children: [
                    if (_carregando && _cart == null)
                      const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                    else if (_erro != null && _cart == null) ...[
                      Text(_erro!, textAlign: TextAlign.center, style: TextStyle(color: tema.colorScheme.error)),
                      const SizedBox(height: 8),
                      OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                    ] else
                      ..._conteudo(tema, largura - 16),
                    const SizedBox(height: 16),
                    const Text(
                      'Jogo educativo. Sem recomendação de compra ou venda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: _lila),
                    ),
                    const SizedBox(height: 8),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _conteudo(ThemeData tema, double largura) {
    final comecou = _cart?['comecou'] == true;
    final temPos = _todas.isNotEmpty;
    final colunas = largura >= 544 ? 3 : 2;
    final visiveis = _visiveis;
    return [
      _cabecalhoCarteira(),
      const SizedBox(height: 8),
      _resumo(),
      const SizedBox(height: 12),
      if (!comecou)
        TourAlvo(id: 'cart_comprar', child: _comecarCartao(tema)) // tour guiado: primeiro ativar a carteira, depois comprar
      else
        Row(
          children: [
            Expanded(child: TourAlvo(id: 'cart_comprar', child: _botaoJogo('Comprar', Icons.shopping_cart_outlined, const [Color(0xFF38E26B), Color(0xFF12A83C)], const Color(0xFF0B7A2B), () => _abrirCompra('C')))),
            const SizedBox(width: 12),
            Expanded(
              child: _botaoJogo('Vender', Icons.north_east, const [Color(0xFFFF5B5B), Color(0xFFD61F2C)], const Color(0xFFA0121D), temPos ? () => _abrirCompra('V') : null),
            ),
          ],
        ),
      const SizedBox(height: 10),
      _fileiraAbas(largura),
      const SizedBox(height: 8),
      _barraOrdem(),
      const SizedBox(height: 8),
      if (visiveis.isEmpty)
        _vazio()
      else
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: colunas,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            mainAxisExtent: 156,
          ),
          itemCount: visiveis.length,
          itemBuilder: (_, i) => GestureDetector(
            onTap: () async {
              final ok = await abrirAtivoCarteira(context, widget.api, visiveis[i]);
              if (ok == true) _carregar();
            },
            child: _cartaoAtivo(visiveis[i]),
          ),
        ),
      const SizedBox(height: 12),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _cartaoRanking()),
            const SizedBox(width: 10),
            Expanded(child: _cartaoMissao()),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _atalhos(),
    ];
  }

  // ---- 1. cartão Carteira
  static ShapeDecoration _neon({Color borda = const Color(0xFF3FA2FF), double brilho = 0.4, List<Color>? cores}) => ShapeDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores ?? const [Color(0xF0132A5E), Color(0xF00A1838)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borda, width: 1.6)),
        shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: 12)],
      );

  Widget _cabecalhoCarteira() {
    final pat = _cart?['patrimonio'];
    final varDia = _cart?['var_dia'] as num?;
    final frase = _todas.isNotEmpty ? 'Seus ativos, seu poder!' : 'Monte sua carteira: toque em Comprar!';
    return Row(children: [
      Expanded(
        flex: 11,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
          decoration: _neon(),
          child: Row(children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF14361C),
                border: Border.all(color: const Color(0xFFF2B84B), width: 2.5),
                boxShadow: const [BoxShadow(color: Color(0x88F2B84B), blurRadius: 10)],
              ),
              child: ClipOval(child: Image.asset('assets/carteira/touro_avatar.webp', fit: BoxFit.cover)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Carteira', style: TextStyle(fontSize: 24, height: 1.1, fontWeight: FontWeight.w900, color: _branco))),
                Text(frase, maxLines: 2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFB7CCFF))),
              ]),
            ),
          ]),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        flex: 9,
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: _neon(),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Text('Valor total', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB7CCFF))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(_moeda(pat), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _branco))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: varDia != null
                  ? Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '${_seta(varDia)}${_pct(varDia)} '),
                        const TextSpan(text: '(último fechamento)', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFB7CCFF))),
                      ]),
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: _corPct(varDia)),
                    )
                  : const Text('variação após o 1º fechamento', style: TextStyle(fontSize: 10.2, fontWeight: FontWeight.w700, color: _lila)),
            ),
          ]),
        ),
      ),
    ]);
  }

  // ---- 2. resumo
  Widget _resumo() {
    final caixa = (_cart?['disponivel'] as num?) ?? 0;
    final inv = (_cart?['investido'] as num?) ?? 0;
    final rent = _cart?['rent_nao_realizada'] as num?;
    final ret = rent == null ? null : rent * 100;
    Widget item(String rotulo, String valor, {Color cor = _branco}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
            decoration: _neon(brilho: 0.25),
            child: Column(
              children: [
                Text(rotulo, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB7CCFF))),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(valor, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: cor)),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        item('Disponível', _moeda(caixa, semCentavos: caixa >= 1000)),
        const SizedBox(width: 6),
        item('Investido', _moeda(inv, semCentavos: inv >= 1000)),
        const SizedBox(width: 6),
        item('Resultado', _pct(ret), cor: ret == null || ret.abs() < 0.005 ? _branco : _corPct(ret)),
      ],
    );
  }

  // ---- 3. Comprar / Vender (botão de jogo: degradê, sombra embaixo e afunda ao tocar)
  Widget _botaoJogo(String rotulo, IconData icone, List<Color> cores, Color base, VoidCallback? acao) {
    return _BotaoJogo(rotulo: rotulo, icone: icone, cores: cores, base: base, acao: acao);
  }

  // ---- 4. abas (4 por tela; a fileira rola de lado)
  static const _icAba = {null: Icons.layers_rounded, 'acao': Icons.insights_rounded, 'fii': Icons.account_balance_rounded, 'cripto': Icons.currency_bitcoin_rounded, 'etf': Icons.shopping_basket_rounded, 'fundo': Icons.work_rounded, 'rf': Icons.savings_rounded};

  Widget _fileiraAbas(double largura) {
    final w = (largura - 18) / 4;
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: _abas.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final (classe, rotulo, _) = _abas[i];
          return SizedBox(width: math.max(80, w), child: _aba1(classe, rotulo, _contar(classe)));
        },
      ),
    );
  }

  Widget _aba1(String? classe, String rotulo, int n) {
    final on = _aba == classe;
    return GestureDetector(
      onTap: () => setState(() => _aba = classe),
      child: Container(
        decoration: _neon(
          borda: on ? const Color(0xFF8FD0FF) : const Color(0xFF2E6BE0),
          brilho: on ? 0.7 : 0.2,
          cores: on ? const [Color(0xFF2F7BFF), Color(0xFF1546C0)] : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(_icAba[classe] ?? Icons.circle, color: Colors.white, size: 22),
          const SizedBox(width: 6),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(n > 0 ? '$rotulo ($n)' : rotulo, maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _branco)))),
        ]),
      ),
    );
  }

  // ---- 5. Meus Ativos + ordenar
  Widget _barraOrdem() {
    final caixa = _neon(brilho: 0.25);
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            decoration: caixa,
            child: const Row(children: [Icon(Icons.format_list_bulleted_rounded, color: _branco, size: 22), SizedBox(width: 8), Text('Meus Ativos', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _branco))]),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: caixa,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _ordem,
                isExpanded: true,
                dropdownColor: const Color(0xFF0A1838),
                iconEnabledColor: _branco,
                style: const TextStyle(fontSize: 13.8, color: _branco),
                items: [for (final o in _ordens) DropdownMenuItem(value: o, child: Text(o))],
                onChanged: (v) => setState(() => _ordem = v ?? _ordem),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _vazio() {
    final rotulo = _abas.firstWhere((a) => a.$1 == _aba).$2;
    final texto = _aba == null ? 'Nenhum ativo ainda. Todo o seu capital está disponível: toque em Comprar para começar.' : 'Você ainda não tem $rotulo. Toque em Comprar para escolher.';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3A4FB0), width: 1.5),
      ),
      child: Text(texto, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _lila)),
    );
  }

  // ---- 6. cartão de um ativo: verde se está no lucro, vermelho se no prejuízo
  Widget _cartaoAtivo(Map<String, dynamic> p) {
    final classe = (p['classe'] as String?) ?? 'acao';
    final rot = (p['nome'] as String?) ?? (p['id'] as String?) ?? '—';
    final codigo = rot.contains(' · ') ? rot.split(' · ').last : rot;
    final nome = rot.contains(' · ') ? rot.split(' · ').first : (classe == 'rf' ? 'Renda fixa' : '');
    final res = p['pct'] is num ? (p['pct'] as num) * 100 : null;
    final lucro = p['lucro_nao_realizado'] as num?;
    final sobe = (res ?? 0) >= 0;
    final cor = sobe ? const Color(0xFF2BE36A) : const Color(0xFFFF3B55);
    final logo = p['logo'];
    String rs(Object? v) => v is num ? 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}' : '—';
    String lucroTxt() => lucro == null ? '' : '${lucro >= 0 ? '+' : '-'}R\$ ${lucro.abs().toStringAsFixed(2).replaceAll('.', ',')}';
    Widget linha(String a, String b) => Row(children: [
          Expanded(child: Text(a, maxLines: 1, style: const TextStyle(fontSize: 11, color: Color(0xFF9FB4E8)))),
          Text(b, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _branco)),
        ]);
    return Container(
      decoration: _neon(borda: cor, brilho: 0.5, cores: [Color.lerp(cor, const Color(0xFF07122A), 0.78)!, const Color(0xF007122A)]),
      child: Stack(children: [
        Positioned(right: 6, top: 8, width: 64, height: 34, child: CustomPaint(painter: _Faisca(sobe, cor, codigo.hashCode))),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0xFF0A1838), borderRadius: BorderRadius.circular(9), border: Border.all(color: cor.withValues(alpha: 0.7))),
                child: logo is String ? Image.asset('assets/logos/$logo', width: 28, height: 28, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _iconeClasse(classe)) : _iconeClasse(classe),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(codigo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _branco)),
                  Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFFD4E2F7))),
                ]),
              ),
              const SizedBox(width: 60),
            ]),
            const Spacer(),
            linha('Qtd.', '${_qtd(p['qtd'])} ${_unidade[classe] ?? 'un.'}'),
            linha('Preço Médio', rs(p['pm'])),
            linha('Preço Atual', rs(p['preco'])),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${_seta(res)}${_pct(res)}${lucro == null ? '' : '  |  ${lucroTxt()}'}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: _corPct(res))),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _iconeClasse(String classe) {
    const emo = {'acao': '📈', 'fii': '🏢', 'etf': '🧺', 'cripto': '🪙', 'fundo': '💼', 'rf': '🏦'};
    return Text(emo[classe] ?? '•', style: const TextStyle(fontSize: 17));
  }

  // ---- 7. Ranking e Missões (cartões do app antigo)
  BoxDecoration get _cvCard => BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment(0.6, 1), colors: [Color(0xFF10204A), Color(0xFF0A1433)]),
        border: Border.all(color: const Color(0xFF2B4A8C)),
        boxShadow: const [BoxShadow(color: Color(0x73020617), blurRadius: 22, offset: Offset(0, 8))],
      );

  Widget _tituloCartao(String titulo) => Row(
        children: [
          Image.asset('assets/carteira/trofeu.webp', width: 24, height: 24),
          const SizedBox(width: 6),
          Expanded(child: Text(titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _branco))),
        ],
      );

  Widget _link(String texto, VoidCallback acao) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: GestureDetector(
          onTap: acao,
          child: Text(texto, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF9DB8FF))),
        ),
      );

  Widget _cartaoRanking() {
    final pos = _cart?['ranking'];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cvCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _tituloCartao('Ranking'),
          const SizedBox(height: 10),
          if (pos is num)
            Text('${pos.toInt()}º', style: const TextStyle(fontSize: 30, height: 1, fontWeight: FontWeight.w900, color: _branco))
          else
            const Text('Você entra no ranking no próximo fechamento.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _lila)),
          const Spacer(),
          _link('Ver classificação →', () {
            rankingPedido.value = 'carteira';
            Navigator.of(context).popUntil((r) => r.isFirst);
            abrirAba(3);
          }),
        ],
      ),
    );
  }

  Widget _cartaoMissao() {
    final m = _cart?['missao'] as Map?;
    final prog = (m?['progresso'] as num?) ?? 0;
    final meta = ((m?['meta'] as num?) ?? 1) == 0 ? 1 : ((m?['meta'] as num?) ?? 1);
    final rec = (m?['recompensa'] as Map?) ?? const {};
    String premio() {
      if (rec['tc'] is num) return '+${(rec['tc'] as num).round()} TC';
      if (rec['xp'] is num) return '+${(rec['xp'] as num).round()} XP';
      if (rec['capital'] is num) return '+${_moeda(rec['capital'], semCentavos: true)}';
      return '';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cvCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _tituloCartao('Minhas Missões'),
          const SizedBox(height: 10),
          if (m == null) ...[
            const Text('Tudo em dia!', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _branco)),
            const Text('Nenhuma missão pendente agora.', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _lila)),
          ] else ...[
            Text('${m['nome'] ?? ''}', maxLines: 2, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _branco)),
            const SizedBox(height: 2),
            Text('${prog.round()} / ${meta.round()}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _lila)),
            const SizedBox(height: 5),
            Container(
              height: 7,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(99)),
              child: FractionallySizedBox(
                widthFactor: (prog / meta).clamp(0, 1).toDouble(),
                child: Container(decoration: BoxDecoration(color: const Color(0xFFFFD76A), borderRadius: BorderRadius.circular(99))),
              ),
            ),
            if (premio().isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(premio(), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFFFFD76A))),
            ],
          ],
          const Spacer(),
          _link('Ver todas as missões →', () => abrirJanela(context, MissoesTela(api: widget.api), telaInteira: true)),
        ],
      ),
    );
  }

  Widget _atalhos() {
    const itens = [
      ('Conquistas', Icons.workspace_premium),
      ('Histórico', Icons.newspaper),
      ('Gestão', Icons.shield_outlined),
      ('Simulador', Icons.rocket_launch_outlined),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Mais da sua carteira', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _branco)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (i, (rotulo, icone)) in itens.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  onTap: () => switch (rotulo) {
                    'Histórico' => abrirJanela(context, HistoricoCarteiraTela(api: widget.api), telaInteira: true),
                    'Conquistas' => abrirJanela(context, ConquistasCarteiraTela(api: widget.api), telaInteira: true),
                    _ => _emBreve(rotulo),
                  },
                  child: Container(
                    height: 70,
                    decoration: _cvCard.copyWith(borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icone, color: const Color(0xFF9AD8FF), size: 26),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(rotulo, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _branco)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  // ---- começar a carteira (quem ainda não participa)
  Widget _comecarCartao(ThemeData tema) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cvCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Comece a sua carteira', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _branco)),
          const SizedBox(height: 6),
          const Text(
            'Monte sua carteira com ativos da bolsa. Escolha um apelido público: ele aparece no ranking, com o seu retorno em %.',
            style: TextStyle(fontSize: 12, color: _lila),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _apelido,
            maxLength: 20,
            decoration: const InputDecoration(labelText: 'Apelido público (ex.: investidor_sp)'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _aceito,
            onChanged: (v) => setState(() => _aceito = v ?? false),
            title: const Text(
              'Entendo que meu apelido e meu retorno em % aparecem no ranking. Valores em reais nunca aparecem. É uma simulação educacional, sem dinheiro real.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          FilledButton(onPressed: _enviando ? null : _comecar, child: const Text('Participar')),
        ],
      ),
    );
  }
}

/// Botão de jogo (Comprar / Vender): degradê de cima para baixo, "degrau" escuro embaixo e afunda ao tocar.
class _BotaoJogo extends StatefulWidget {
  const _BotaoJogo({required this.rotulo, required this.icone, required this.cores, required this.base, required this.acao});
  final String rotulo;
  final IconData icone;
  final List<Color> cores;
  final Color base;
  final VoidCallback? acao;

  @override
  State<_BotaoJogo> createState() => _BotaoJogoState();
}

class _BotaoJogoState extends State<_BotaoJogo> {
  bool _apertado = false;

  @override
  Widget build(BuildContext context) {
    final ativo = widget.acao != null;
    return Opacity(
      opacity: ativo ? 1 : 0.5,
      child: GestureDetector(
        onTapDown: ativo ? (_) => setState(() => _apertado = true) : null,
        onTapCancel: () => setState(() => _apertado = false),
        onTapUp: ativo
            ? (_) {
                setState(() => _apertado = false);
                widget.acao!();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          height: 58,
          margin: EdgeInsets.only(top: _apertado ? 4 : 0, bottom: _apertado ? 1 : 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: widget.cores),
            boxShadow: [
              BoxShadow(color: widget.base, offset: Offset(0, _apertado ? 1 : 5)),
              BoxShadow(color: widget.cores.first.withValues(alpha: 0.38), blurRadius: 20, offset: const Offset(0, 8)),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(widget.icone, color: Colors.white, size: 26),
                const SizedBox(width: 8),
                Text(widget.rotulo, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha de preço decorativa no canto do cartão (sobe se o ativo está no lucro, desce se no prejuízo).
class _Faisca extends CustomPainter {
  _Faisca(this.sobe, this.cor, this.semente);
  final bool sobe;
  final Color cor;
  final int semente;

  @override
  void paint(Canvas c, Size s) {
    final r = math.Random(semente);
    final pts = <Offset>[];
    for (var i = 0; i <= 10; i++) {
      final t = i / 10;
      final base = sobe ? 1 - t : t;
      pts.add(Offset(s.width * t, (s.height * (0.15 + 0.7 * base) + (r.nextDouble() - 0.5) * s.height * 0.3).clamp(0, s.height)));
    }
    final linha = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final o in pts.skip(1)) {
      linha.lineTo(o.dx, o.dy);
    }
    final area = Path.from(linha)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: 0.35), cor.withValues(alpha: 0)]).createShader(Offset.zero & s));
    c.drawPath(linha, Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8);
  }

  @override
  bool shouldRepaint(_Faisca o) => o.sobe != sobe || o.cor != cor || o.semente != semente;
}
