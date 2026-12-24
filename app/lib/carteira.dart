import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'personagem/aro_vip.dart';
import 'animacoes.dart' show Conta, Entrada;
import 'api.dart';
import 'tour.dart';
import 'historico_carteira.dart';
import 'ativo_carteira.dart';
import 'compra.dart';
import 'grafico_tela.dart' show rotaTelaCheia;
import 'navegacao.dart' show abrirAba, perfilPedido;
import 'perfil.dart' show imagemAvatar;
import 'ranking.dart';

/// Carteira igual à do app antigo (carteira_game.py + carteira_visual.py), com as mesmas medidas e cores:
///   1. cartão "Carteira" com o valor total e a variação desde o último fechamento
///   2. Disponível · Investido · Resultado
///   3. Comprar (verde) e Vender (vermelho)
///   4. abas por categoria com o número de ativos (a fileira rola de lado)
///   5. "Meus Ativos" + ordenação
///   6. grade de cartões dos ativos (logo, código, nome, quantidade, valor, resultado e peso), com o desenho de fundo de cada categoria
///   7. Os atalhos "Mais da sua carteira"
/// Dados do servidor (`GET /carteira`). O cabeçalho (nível, moedas, ranking, sino) é o fixo do app.
class CarteiraTela extends StatefulWidget {
  const CarteiraTela({super.key, required this.api, this.cabecalho = false});
  final Api api;

  /// true na aba Mercado: o cabeçalho geral do app some e a própria tela mostra avatar, nível e saldo.
  final bool cabecalho;

  @override
  State<CarteiraTela> createState() => _CarteiraTelaState();
}

// ------------------------------------------------------------------ cores e textos do app antigo
const _branco = Color(0xFFF4F6FF);
const _lila = Color(0xFFC2D5F2);
const _verde = Color(0xFF3DDC97);
const _vermelho = Color(0xFFFF5B6E);




class _CarteiraTelaState extends State<CarteiraTela> {
  Map<String, dynamic>? _cart;
  Map<String, dynamic>? _eu; // avatar e nível (o mesmo /eu do cabeçalho geral)
  String? _erro;
  bool _carregando = true;
  final _apelido = TextEditingController();
  bool _aceito = false;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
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
    widget.api.get('/eu').then((r) {
      if (mounted) setState(() => _eu = r);
    }).catchError((_) {}); // sem o /eu a tela só fica sem avatar e nível
    try {
      final r = await widget.api.get('/carteira');
      if (mounted) setState(() => _cart = r);
    } catch (e) {
      if (!mounted) return;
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



  // ------------------------------------------------------------------ dados
  List<Map<String, dynamic>> get _todas => ((_cart?['posicoes'] as List?) ?? const []).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _visiveis {
    final lista = [..._todas];
    num valor(Map<String, dynamic> p) => (p['valor'] as num?) ?? 0;
    lista.sort((a, b) => valor(b).compareTo(valor(a)));
    return lista;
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
                  padding: EdgeInsets.symmetric(horizontal: math.max(18, (caixa.maxWidth - largura) / 2 + 18), vertical: 10),
                  children: [
                    if (_carregando && _cart == null)
                      const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                    else if (_erro != null && _cart == null) ...[
                      Text(_erro!, textAlign: TextAlign.center, style: TextStyle(color: tema.colorScheme.error)),
                      const SizedBox(height: 8),
                      OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                    ] else
                      // desenhada numa largura fixa e reduzida para a do celular: letras, margens e cartões ficam na proporção da arte
                      FittedBox(
                        fit: BoxFit.fitWidth,
                        child: SizedBox(width: 432, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _conteudo(tema))),
                      ),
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

  List<Widget> _conteudo(ThemeData tema) {
    final comecou = _cart?['comecou'] == true;
    return [
      _cabecalho(),
      const SizedBox(height: 18),
      Entrada(ordem: 0, child: _cartaoPatrimonio()),
      const SizedBox(height: 14),
      Entrada(ordem: 1, child: _metricas()),
      const SizedBox(height: 12),
      if (!comecou) ...[TourAlvo(id: 'cart_comprar', child: _comecarCartao(tema)), const SizedBox(height: 12)],
      Entrada(ordem: 2, child: _caixaInvestido()),
      const SizedBox(height: 14),
      Entrada(ordem: 3, child: _posicoes()),
      const SizedBox(height: 14),
      Entrada(ordem: 4, child: _suaPosicao()),
      const SizedBox(height: 14),
      _acoes(),
    ];
  }

  static const _ouroTom = Color(0xFFEFC25A);

  static Image _ic(String nome, double tam) => Image.asset('assets/carteira/ic_$nome.webp', width: tam, height: tam, fit: BoxFit.contain, filterQuality: FilterQuality.medium);

  Widget _avatar(double tam, String? selo, {double fonte = 10}) => SizedBox(
        width: tam,
        height: tam,
        child: Stack(clipBehavior: Clip.none, children: [
          AroVip(
              de: _eu?['avatar_img'],
              child: Container(
            width: tam,
            height: tam,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF2C6FA8), border: Border.all(color: _ouroTom, width: 2.5), boxShadow: const [BoxShadow(color: Color(0x55FFC93C), blurRadius: 8)]),
            child: ClipOval(child: imagemAvatar(_eu?['avatar_img'])),
          )),
          if (selo != null)
            Positioned(
              right: -6,
              bottom: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFD9982A)]),
                  border: Border.all(color: const Color(0xFF7A4E0C)),
                ),
                child: Text(selo, style: TextStyle(fontSize: fonte, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, color: const Color(0xFF3A2405), height: 1.15)),
              ),
            ),
        ]),
      );

  // ---- cabeça: avatar com o nível, título com o cofrinho, barra de XP e saldo T$ do Trade
  Widget _cabecalho() {
    final saldo = _cart?['saldo_trade'];
    final nivel = _eu?['nivel'] as Map?;
    final pct = ((nivel?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final titulo = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(children: [
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Color(0xFFE9A92F)]).createShader(r),
          child: const Text('CARTEIRA', key: Key('cart_titulo'), style: TextStyle(fontFamily: 'Baloo2', fontSize: 27, fontWeight: FontWeight.w900, height: 1.05)),
        ),
        const SizedBox(width: 6),
        _ic('cofrinho', 28),
      ]),
    );
    if (!widget.cabecalho) return titulo;
    return Row(children: [
      GestureDetector(key: const Key('cart_avatar'), onTap: () => perfilPedido.value++, child: _avatar(54, nivel?['nivel'] is num ? 'Nv ${nivel!['nivel']}' : null)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          titulo,
          const SizedBox(height: 3),
          Container(
            key: const Key('cart_xp'),
            width: double.infinity,
            alignment: Alignment.centerLeft,
            height: 9,
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF081230), border: Border.all(color: const Color(0xFF3A5490))),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: pct,
              heightFactor: 1,
              child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), gradient: const LinearGradient(colors: [Color(0xFF2F7BE8), Color(0xFF5CC0FF)]))),
            ),
          ),
        ]),
      ),
      const SizedBox(width: 12),
      if (saldo is num)
        Container(
            key: const Key('cart_saldo'),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF14244C), border: Border.all(color: const Color(0xFF3A5490), width: 1.3)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text.rich(TextSpan(children: [
                const TextSpan(text: 'T\$ ', style: TextStyle(color: Color(0xFF9BE15D))),
                TextSpan(text: _moeda(saldo, semCentavos: saldo >= 100000).replaceFirst('T\$ ', '')),
              ]), style: const TextStyle(fontSize: 13.5, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _branco)),
            ]),
          ),
    ]);
  }

  // ---- patrimônio (moldura dourada) com o gráfico de 30 dias
  Widget _cartaoPatrimonio() {
    final pat = _cart?['patrimonio'];
    final varDia = _cart?['var_dia'] as num?;
    final serie = ((_cart?['serie'] as List?) ?? const []).map((e) => ((e as Map)['v'] as num).toDouble()).toList();
    final ult = serie.length > 30 ? serie.sublist(serie.length - 30) : serie;
    final difDia = serie.length >= 2 ? serie.last - serie[serie.length - 2] : null;
    final cor = _corPct(varDia);
    return Stack(key: const Key('cart_patrimonio'), children: [
      Positioned.fill(child: Image.asset('assets/carteira/moldura_patrimonio.webp', fit: BoxFit.fill, centerSlice: const Rect.fromLTRB(100 / 4.6, 100 / 4.6, 1100 / 4.6, 409 / 4.6), scale: 4.6, filterQuality: FilterQuality.medium)),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Row(children: [
        Expanded(
          flex: 11,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('PATRIMÔNIO', style: TextStyle(fontFamily: 'Baloo2', fontSize: 14, fontWeight: FontWeight.w800, height: 1.25, color: _ouroTom)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _dinheiro(pat, const Key('cart_pat_valor'), const TextStyle(fontSize: 35, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _branco))),
            const SizedBox(height: 6),
            if (varDia != null)
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: cor.withValues(alpha: 0.18), border: Border.all(color: cor.withValues(alpha: 0.7))),
                  child: Text('${_seta(varDia)}${_pct1(varDia)} hoje', key: const Key('cart_hoje'), style: TextStyle(fontSize: 13, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: cor)),
                ),
                if (difDia != null) Text('${difDia >= 0 ? '+' : '−'}${_moeda(difDia.abs())}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cor)),
              ])
            else
              const Text('variação após o 1º fechamento', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _lila)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 9,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFF3A5AA8))),
              child: const Text('30 dias', style: TextStyle(fontSize: 11, color: _lila)),
            ),
            const SizedBox(height: 6),
            SizedBox(height: 70, width: double.infinity, child: Conta(1, tempo: const Duration(milliseconds: 1400), builder: (t) => CustomPaint(painter: _Linha(ult, cor == _lila ? _verde : cor, t)))),
          ]),
        ),
      ]),
      ),
    ]);
  }

  /// Valor contando até chegar no saldo de verdade.
  Widget _dinheiro(Object? v, Key chave, TextStyle estilo) => v is num ? Conta(v, builder: (x) => Text(_moeda(x), key: chave, style: estilo)) : Text(_moeda(v), key: chave, style: estilo);

  // ---- 4 métricas: hoje, semana, total, queda máxima
  Widget _metricas() {
    Widget m(String rotulo, num? v, {bool queda = false}) {
      final cor = v == null ? _lila : (queda ? _vermelho : _corPct(v));
      return Expanded(
        child: Container(
          height: 54,
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          decoration: _painel,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(rotulo, style: const TextStyle(fontSize: 11.5, color: _lila))),
            Row(children: [
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v == null ? '—' : _pct1(v), style: TextStyle(fontSize: 16, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: cor)))),
              Icon(queda || (v != null && v < 0) ? Icons.trending_down_rounded : Icons.trending_up_rounded, size: 15, color: cor),
            ]),
          ]),
        ),
      );
    }

    return Row(key: const Key('cart_metricas'), children: [
      m('Hoje', _cart?['var_dia'] as num?),
      const SizedBox(width: 10),
      m('Semana', _cart?['var_semana'] as num?),
      const SizedBox(width: 10),
      m('Total', _cart?['retorno_total'] as num?),
      const SizedBox(width: 10),
      m('Queda máxima', _cart?['queda_maxima'] as num?, queda: true),
    ]);
  }

  /// "+1,2%" com 1 casa decimal.
  String _pct1(num v) => '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(1).replaceAll('.', ',')}%';

  // ---- caixa e investido, com a barra de proporção
  Widget _caixaInvestido() {
    final caixa = ((_cart?['disponivel'] as num?) ?? 0).toDouble();
    final inv = ((_cart?['investido'] as num?) ?? 0).toDouble();
    final total = caixa + inv;
    final fCaixa = total <= 0 ? 1.0 : (caixa / total).clamp(0.0, 1.0);
    Widget lado(String ic, String rotulo, double v, String chave) => Expanded(
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0xFF223662), border: Border.all(color: ic == 'ts' ? const Color(0xFF3F8A5E) : const Color(0xFF2F6E9E))),
              child: ic == 'ts' ? Image.asset('assets/moedas/ts_monte.webp', width: 28, height: 28, fit: BoxFit.contain, filterQuality: FilterQuality.medium) : _ic(ic, 25),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rotulo, style: const TextStyle(fontSize: 12, color: _lila)),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _dinheiro(v, Key(chave), const TextStyle(fontSize: 17, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _branco))),
              ]),
            ),
          ]),
        );
    return Container(
      key: const Key('cart_caixa'),
      padding: const EdgeInsets.all(12),
      decoration: _painel,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('CAIXA E INVESTIDO', style: TextStyle(fontSize: 13, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _ouroTom)),
        const SizedBox(height: 8),
        Row(children: [lado('ts', 'Em caixa', caixa, 'cart_v_caixa'), lado('grafico', 'Investido', inv, 'cart_v_investido')]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 10,
            child: Conta(
              1,
              builder: (t) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: t,
                child: Row(children: [
                  Expanded(flex: (fCaixa * 1000).round(), child: Container(color: _ouroTom)),
                  if (fCaixa > 0 && fCaixa < 1) const SizedBox(width: 2),
                  Expanded(flex: ((1 - fCaixa) * 1000).round(), child: Container(color: const Color(0xFF3FA2FF))),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  // ---- posições: uma linha por ativo
  Widget _posicoes() {
    final lista = _visiveis;
    return Container(
      key: const Key('cart_posicoes'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      decoration: _painel,
      child: Column(children: [
        Row(children: [
          const Expanded(child: Text('MINHAS POSIÇÕES', style: TextStyle(fontSize: 13, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _ouroTom))),
          Text('${lista.length} ${lista.length == 1 ? 'ativo' : 'ativos'}', style: const TextStyle(fontSize: 12, color: _lila)),
        ]),
        if (lista.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Nenhum ativo ainda. Todo o seu capital está em caixa: toque em Comprar para começar.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _lila)),
          )
        else
          for (final (i, p) in lista.indexed) ...[
            if (i > 0) const Divider(height: 1, color: Color(0x33FFFFFF)),
            _linhaAtivo(p),
          ],
      ]),
    );
  }

  Widget _linhaAtivo(Map<String, dynamic> p) {
    final classe = (p['classe'] as String?) ?? 'acao';
    final rot = (p['nome'] as String?) ?? (p['id'] as String?) ?? '—';
    final codigo = rot.contains(' · ') ? rot.split(' · ').last : rot;
    final nome = rot.contains(' · ') ? rot.split(' · ').first : (classe == 'rf' ? 'Renda fixa' : '');
    final res = p['pct'] is num ? (p['pct'] as num) * 100 : null;
    final cor = _corPct(res);
    final logo = p['logo'];
    return GestureDetector(
      key: Key('cart_ativo_${p['id']}'),
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        final ok = await abrirAtivoCarteira(context, widget.api, p);
        if (ok == true) {
          _carregar();
          Tour.evento('compra'); // tour guiado: primeira compra
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFF0A1838), shape: BoxShape.circle, border: Border.all(color: cor.withValues(alpha: 0.7))),
            child: logo is String ? Image.asset('assets/logos/$logo', width: 22, height: 22, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _iconeClasse(classe)) : _iconeClasse(classe),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: codigo, style: const TextStyle(fontSize: 14, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _branco)),
                if (nome.isNotEmpty) TextSpan(text: ' · $nome', style: const TextStyle(fontSize: 12.5, color: _lila)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(flex: 3, child: Text('${_qtd(p['qtd'])} ${classe == 'cripto' ? codigo : 'un.'}', textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _branco))),
          const SizedBox(width: 8),
          Expanded(flex: 4, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(_moeda(p['valor']), style: const TextStyle(fontSize: 14, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _branco)))),
          const SizedBox(width: 8),
          Container(
            width: 56,
            padding: const EdgeInsets.symmetric(vertical: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(7), color: cor.withValues(alpha: 0.16), border: Border.all(color: cor.withValues(alpha: 0.8))),
            child: Text(res == null ? '—' : _pct1(res), style: TextStyle(fontSize: 12, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: cor)),
          ),
        ]),
      ),
    );
  }

  // ---- sua posição na temporada
  Widget _suaPosicao() {
    final temp = _cart?['temporada'] as Map?; // posição e retorno do MÊS (o mesmo ranking da aba Ranking)
    final pos = temp?['pos'];
    final tot = temp?['ret'] as num?;
    final agora = DateTime.now().toUtc().subtract(const Duration(hours: 3));
    final faltam = DateTime(agora.year, agora.month + 1, 0).day - agora.day;
    final cor = _corPct(tot);
    return Container(
      key: const Key('cart_sua_posicao'),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: const Color(0xFF14244C), border: Border.all(color: _ouroTom, width: 1.6), boxShadow: const [BoxShadow(color: Color(0x44FFC93C), blurRadius: 8)]),
      child: Row(children: [
        _avatar(42, pos is num ? '#$pos' : null, fonte: 10),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const FittedBox(fit: BoxFit.scaleDown, child: Text('SUA POSIÇÃO NA TEMPORADA', style: TextStyle(fontSize: 13, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _ouroTom))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(faltam == 0 ? 'Ranking da temporada · último dia' : 'Ranking da temporada · ${faltam == 1 ? 'falta 1 dia' : 'faltam $faltam dias'}', style: const TextStyle(fontSize: 11.5, color: _lila))),
          ]),
        ),
        const SizedBox(width: 8),
        if (tot != null) Text(_pct1(tot), key: const Key('cart_ret_temporada'), style: TextStyle(fontSize: 17, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: cor)),
        const SizedBox(width: 8),
        GestureDetector(
          key: const Key('cart_ver_ranking'),
          onTap: () {
            rankingPedido.value = 'carteira'; // a aba Ranking já abre na Carteira
            abrirAba(3);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), gradient: const LinearGradient(colors: [Color(0xFF7B4FD6), Color(0xFF4B2A9A)]), border: Border.all(color: _ouroTom)),
            child: const Text('Ver ranking', style: TextStyle(fontSize: 12, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, height: 1.25, color: _branco)),
          ),
        ),
      ]),
    );
  }

  // ---- botões de ação
  Widget _acoes() {
    Widget b(String chave, String rotulo, String ic, List<Color> cores, VoidCallback acao) => Expanded(
          child: GestureDetector(
            key: Key(chave),
            onTap: acao,
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores), boxShadow: [BoxShadow(color: Color.lerp(cores.last, Colors.black, 0.35)!, offset: const Offset(0, 3))]),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _ic(ic, 20),
                const SizedBox(width: 4),
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontFamily: 'Baloo2', fontWeight: FontWeight.w900, color: Colors.white, height: 1.05)))),
              ]),
            ),
          ),
        );
    void compra(String lado) async {
      await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => CompraTela(api: widget.api, ladoInicial: lado)));
      if (mounted) _carregar();
    }

    return Row(children: [
      b('cart_btn_comprar', 'Comprar', 'comprar', const [Color(0xFF45D483), Color(0xFF22AE5E)], () => compra('C')),
      const SizedBox(width: 10),
      b('cart_btn_vender', 'Vender', 'vender', const [Color(0xFFFF7585), Color(0xFFE84A60)], () => compra('V')),
      const SizedBox(width: 10),
      b('cart_btn_extrato', 'Extrato', 'extrato', const [Color(0xFF35A9DC), Color(0xFF1C7DB5)], () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => HistoricoCarteiraTela(api: widget.api)))),
    ]);
  }

  /// Painel da tela: azul fechado com borda fina, sem brilho.
  static final _painel = BoxDecoration(
    borderRadius: BorderRadius.circular(12),
    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF01C2B52), Color(0xF0162445)]),
    border: Border.all(color: const Color(0xFF2F4778), width: 1.2),
  );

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

/// Linha de preço decorativa no canto do cartão (sobe se o ativo está no lucro, desce se no prejuízo).
class Faisca extends CustomPainter {
  Faisca(this.sobe, this.cor, this.semente);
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
  bool shouldRepaint(Faisca o) => o.sobe != sobe || o.cor != cor || o.semente != semente;
}


/// Linha do gráfico de patrimônio (últimos 30 dias), com área preenchida e o ponto final.
class _Linha extends CustomPainter {
  _Linha(this.v, this.cor, this.t);

  /// Quanto da linha já foi desenhado (0 a 1).
  final double t;
  final List<double> v;
  final Color cor;

  @override
  void paint(Canvas c, Size s) {
    if (v.length < 2) return;
    final mn = v.reduce(math.min), mx = v.reduce(math.max);
    final fa = (mx - mn).abs() < 1e-9 ? 1.0 : mx - mn;
    Offset pt(int i) => Offset(s.width * i / (v.length - 1), s.height - 6 - (s.height - 12) * (v[i] - mn) / fa);
    final eixo = Paint()..color = const Color(0xFF3F5C94)..strokeWidth = 1;
    final grade = Paint()..color = const Color(0x553F5C94)..strokeWidth = 1;
    for (var i = 1; i <= 10; i++) {
      c.drawLine(Offset(s.width * i / 10, 0), Offset(s.width * i / 10, s.height), grade);
    }
    c.drawLine(Offset.zero, Offset(0, s.height), eixo);
    c.drawLine(Offset(0, s.height), Offset(s.width, s.height), eixo);
    // curva suave que passa por todos os pontos sem inventar pico: a inclinação zera onde a série vira
    final n = v.length, dx = s.width / (n - 1);
    final d = [for (var i = 0; i < n - 1; i++) (pt(i + 1).dy - pt(i).dy) / dx];
    double m(int i) {
      if (i == 0) return d.first;
      if (i == n - 1) return d.last;
      return d[i - 1] * d[i] <= 0 ? 0 : 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]);
    }

    final linha = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 0; i < n - 1; i++) {
      final a = pt(i), b = pt(i + 1);
      linha.cubicTo(a.dx + dx / 3, a.dy + m(i) * dx / 3, b.dx - dx / 3, b.dy - m(i + 1) * dx / 3, b.dx, b.dy);
    }
    final area = Path.from(linha)..lineTo(s.width, s.height)..lineTo(0, s.height)..close();
    // a linha corre até [t], com o ponto na ponta e a área aparecendo atrás dela
    final m1 = linha.computeMetrics().first, ponta = m1.getTangentForOffset(m1.length * t)!.position;
    c.save();
    c.clipRect(Rect.fromLTRB(0, 0, ponta.dx, s.height));
    c.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.withValues(alpha: 0.35), cor.withValues(alpha: 0)]).createShader(Offset.zero & s));
    c.restore();
    c.drawPath(m1.extractPath(0, m1.length * t), Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeJoin = StrokeJoin.round);
    c.drawCircle(ponta, 3.5, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_Linha o) => o.t != t || o.v != v || o.cor != cor;
}
