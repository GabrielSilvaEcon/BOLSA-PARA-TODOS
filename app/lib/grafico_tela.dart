import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'animacoes.dart';
import 'api.dart';
import 'arte_cartao.dart';
import 'compra.dart';
import 'grafico/modelo.dart' show Vela;
import 'grafico_analise.dart';
import 'grafico_velas.dart' show GraficoVelas, dataVela, numBr;
import 'mercado.dart' show logoAtivo;
import 'tour.dart';
import 'treino_grafico.dart';

/// Nome das rotas que têm topo próprio: a navegação esconde o cabeçalho geral enquanto uma delas está na frente.
const rotaTelaCheia = 'tela_cheia';

Route<void> rotaGrafico(Api api, {required String caminho, required String codigo, String? nome, Object? logo, String moeda = 'R\$'}) => MaterialPageRoute(
    settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => GraficoTela(api: api, caminho: caminho, codigo: codigo, nome: nome, logo: logo, moeda: moeda));

/// Gráfico de um ativo (ação, FII, ETF ou cripto): dado real, ferramentas de desenho e indicadores para o JOGADOR analisar.
/// De propósito não há nota, preço justo, conclusão nem sinal de compra. As linhas ficam guardadas no aparelho.
class GraficoTela extends StatefulWidget {
  const GraficoTela({super.key, required this.api, required this.caminho, required this.codigo, this.nome, this.logo, this.moeda = 'R\$'});
  final Api api;
  final String caminho; // ex.: /mercado/acao/PETR4
  final String codigo;
  final String? nome;
  final Object? logo;
  final String moeda;

  @override
  State<GraficoTela> createState() => _GraficoTelaState();
}

class _GraficoTelaState extends State<GraficoTela> {
  Map? _d;
  String? _erro;
  Object? _saldo;
  String _p = '1a';
  final Map<String, List<Vela>> _series = {};
  final Set<String> _falhou = {};
  final Map<String, QuadroLinhas> _quadros = {};
  TipoLinha? _ferramenta;
  bool _emLinha = false;
  final Set<String> _ligados = {'medias', 'volume'};
  Vela? _vela;

  @override
  void initState() {
    super.initState();
    Tour.evento('tela_acao');
    _lerLinhas();
    _carregar();
  }

  @override
  void dispose() {
    if (_espera?.isActive ?? false) {
      _espera!.cancel();
      _enviarLinhas(); // saiu da tela logo depois de desenhar
    }
    for (final q in _quadros.values) {
      q.dispose();
    }
    super.dispose();
  }

  QuadroLinhas get _quadro => _quadros.putIfAbsent(_p, QuadroLinhas.new);
  String get _chave => 'linhas_grafico_${widget.codigo}';

  /// As linhas são guardadas pela DATA da vela (não pela posição): amanhã, com uma vela a mais, continuam no lugar.
  Map<String, dynamic>? _guardadas;
  Future<void> _lerLinhas() async {
    try {
      final sp = await SharedPreferences.getInstance();
      _guardadas = (jsonDecode(sp.getString(_chave) ?? '{}') as Map).cast<String, dynamic>();
    } catch (_) {
      _guardadas = {};
    }
    try {
      _avisar = (await SharedPreferences.getInstance()).getBool('aviso_${widget.codigo}') ?? true;
    } catch (_) {}
    if (mounted) setState(_montarLinhas);
  }

  void _montarLinhas() {
    final v = _series[_p], g = _guardadas?[_p];
    if (v == null || g is! List || _quadro.linhas.isNotEmpty || _quadro.podeDesfazer) return;
    double? ix(Object? t) {
      final i = v.indexWhere((x) => x.t.compareTo('$t') >= 0);
      return i < 0 ? null : i.toDouble();
    }

    final ls = <LinhaAnalise>[];
    for (final x in g.whereType<List>().where((x) => x.length == 5)) {
      final a = ix(x[1]), b = ix(x[3]);
      final l = a == null || b == null ? null : LinhaAnalise.de([x[0], a, x[2], b, x[4]]);
      if (l != null) ls.add(l);
    }
    _quadro.linhas = ls;
  }

  // ---- aviso no sino quando o preço chegar num suporte ou resistência que a pessoa marcou (de qualquer período)
  bool _avisar = true;
  Timer? _espera;

  void _mandarLinhas() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 900), _enviarLinhas); // junta os ajustes seguidos num envio só
  }

  Future<void> _enviarLinhas() async {
    _espera = null;
    final ls = [
      if (_avisar)
        for (final p in (_guardadas ?? const {}).values.whereType<List>())
          for (final l in p.whereType<List>())
            if (l.length == 5 && l[0] != TipoLinha.tendencia.name) {'tipo': l[0], 'preco': l[2]}
    ];
    try {
      final r = await widget.api.post('${widget.caminho}/linhas', {'linhas': ls});
      if (!mounted || r['vigiando'] is! int || r['vigiando'] == 0) return;
      final sp = await SharedPreferences.getInstance();
      if (sp.getBool('aviso_linha_explicado') ?? false) return;
      await sp.setBool('aviso_linha_explicado', true);
      if (mounted) _dizer('🔔 Quando o preço chegar na sua linha, o aviso aparece no sino do app.');
    } catch (_) {} // sem internet ou servidor antigo: as linhas continuam no aparelho e vão no próximo desenho
  }

  void _dizer(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _trocarAviso() async {
    setState(() => _avisar = !_avisar);
    _dizer(_avisar ? '🔔 Aviso ligado para ${widget.codigo}: suporte e resistência.' : 'Aviso desligado para ${widget.codigo}.');
    _mandarLinhas();
    try {
      await (await SharedPreferences.getInstance()).setBool('aviso_${widget.codigo}', _avisar);
    } catch (_) {}
  }

  Future<void> _guardarLinhas() async {
    final v = _series[_p];
    if (v == null) return;
    String t(double i) => v[i.round().clamp(0, v.length - 1)].t;
    (_guardadas ??= {})[_p] = [for (final l in _quadro.linhas) [l.tipo.name, t(l.i1), l.p1, t(l.i2), l.p2]];
    _mandarLinhas();
    try {
      await (await SharedPreferences.getInstance()).setString(_chave, jsonEncode(_guardadas));
    } catch (_) {} // sem espaço no aparelho: as linhas valem só até sair da tela
  }

  List<Vela> _velas(Object? serie, String p) {
    final v = [for (final x in (serie as List? ?? const []).cast<Map>()) if (x['c'] is num) Vela.de({'o': x['c'], 'h': x['c'], 'l': x['c'], ...x})];
    return switch (p) { '1a' => juntarVelas(v, 's'), '5a' => juntarVelas(v, 'm'), _ => v };
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    widget.api.get('/carteira').then((c) {
      if (mounted) setState(() => _saldo = c['patrimonio']);
    }).catchError((_) {});
    try {
      final r = await widget.api.get(widget.caminho);
      if (!mounted) return;
      setState(() {
        _d = r;
        _series['1a'] = _velas(r['serie'], '1a');
        _montarLinhas();
      });
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  Future<void> _trocar(String p) async {
    setState(() {
      _p = p;
      _vela = null;
      _montarLinhas();
    });
    if (_series.containsKey(p)) return;
    _falhou.remove(p);
    try {
      final r = await widget.api.get('${widget.caminho}/historico?periodo=$p');
      if (mounted) {
        setState(() {
          _series[p] = _velas(r['serie'], p);
          _montarLinhas();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _falhou.add(p));
    }
  }

  String get _cadaVela {
    final cripto = widget.moeda != 'R\$';
    return 'cada vela: ${switch (_p) { '1d' => cripto ? '15 min' : '5 min', '1s' => cripto ? '1 hora' : '30 min', '1a' => '1 semana', '5a' => '1 mês', _ => '1 dia' }}';
  }

  void _explicar() {
    final m = Medida(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: gPainel,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(m(54)),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('O QUE CADA UM MEDE', style: m.tt(46, gOuro)),
            for (final (t, x) in const [
              ('Médias', 'O preço médio das últimas 9 velas (azul) e 21 velas (dourada). Suaviza o vai e vem.'),
              ('Volume', 'Quanto foi negociado em cada vela.'),
              ('IFR', 'Compara a força das altas e das quedas nas últimas 14 velas, de 0 a 100. A faixa vai de 30 a 70.'),
              ('Bollinger', 'Duas bandas em volta da média de 20 velas. Abrem quando o preço oscila mais e fecham quando oscila menos.'),
              ('Suporte e resistência', 'Preços em que a queda ou a alta já parou outras vezes. É você quem marca.'),
              ('Aviso no sino', 'Com o sino ligado, o app avisa quando o preço chegar num suporte ou resistência que você marcou. Linha de tendência não tem aviso.'),
              ('Tendência', 'Linha que liga fundos cada vez mais altos ou topos cada vez mais baixos.'),
            ]) ...[
              SizedBox(height: m(26)),
              Text(t, style: m.tt(36, Colors.white)),
              Text(x, style: m.tf(34, gTexto)),
            ],
            SizedBox(height: m(30)),
            Text('Nenhum deles garante o que vem depois.', style: m.tf(32, gOuro)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = Medida(context), d = _d;
    return Scaffold(
      backgroundColor: gFundo,
      body: Column(children: [
        TopoAnalise(
          titulo: 'GRÁFICO',
          icone: Icons.candlestick_chart_rounded,
          direita: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Container(
              height: m(72),
              padding: EdgeInsets.symmetric(horizontal: m(18)),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(22)), color: const Color(0xFF0F1B36), border: Border.all(color: gBorda, width: 1.3)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Image.asset('assets/ranking/moeda_ts.webp', width: m(52)),
                SizedBox(width: m(12)),
                Text(_saldo is num ? 'T\$ ${numBr(_saldo as num, 0)}' : 'T\$ —', style: m.tt(38, Colors.white)),
              ]),
            ),
            Padding(padding: EdgeInsets.only(right: m(20), top: m(2)), child: Text('saldo fictício', style: m.tf(25, gTexto))),
          ]),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, c) => RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: max(m(56), (c.maxWidth - 520) / 2 + m(56)), vertical: m(36)),
                children: [
                  _cartao(d, m),
                  SizedBox(height: m(32)),
                  if (d == null && _erro != null)
                    PainelG(
                      child: Column(children: [
                        Text(_erro!, textAlign: TextAlign.center, style: m.tf(36, Colors.white)),
                        TextButton(onPressed: _carregar, child: const Text('Tentar de novo', style: TextStyle(color: gOuro))),
                      ]),
                    )
                  else
                    // o que sobra da tela vai para o gráfico, que é o que importa aqui
                    _painel(m, (c.maxHeight / m.u - 1424).clamp(400, 760).toDouble()),
                  SizedBox(height: m(30)),
                  Row(children: [
                    Expanded(
                      child: TourAlvo(
                        id: 'graf_treinar',
                        child: BotaoGrandeG(
                            key: const Key('graf_treinar'),
                            rotulo: 'TREINAR ANÁLISE',
                            icone: Icons.track_changes_rounded,
                            aoTocar: () => Navigator.of(context).push(rotaTreino(widget.api))),
                      ),
                    ),
                    SizedBox(width: m(28)),
                    Expanded(
                      child: BotaoGrandeG(
                          key: const Key('graf_simular'),
                          rotulo: 'SIMULAR COMPRA (T\$)',
                          icone: Icons.shopping_bag_outlined,
                          azul: true,
                          aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompraTela(api: widget.api, ativoInicial: widget.codigo)))),
                    ),
                  ]),
                  SizedBox(height: m(34)),
                  Text(
                    '${[
                      'Fonte: ${d?['fonte'] ?? 'dados públicos'}',
                      if ('${d?['lido_em'] ?? ''}'.length == 16) '${dataVela('${d!['lido_em']}'.substring(0, 10))} às ${'${d['lido_em']}'.substring(11)}',
                      'Pode haver atraso',
                    ].join(' · ')}\nConteúdo educativo. Não é recomendação de investimento.',
                    key: const Key('graf_fonte'),
                    textAlign: TextAlign.center,
                    style: m.tf(27, gTexto),
                  ),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _cartao(Map? d, Medida m) {
    final v = d?['var_dia'], preco = d?['preco'], setor = '${d?['setor'] ?? ''}';
    final cor = v is num && v < 0 ? gVermelho : gVerde;
    final arte = setor.startsWith('Petróleo') ? 'assets/mercado/plataforma.webp' : 'assets/cards/${widget.moeda == 'R\$' ? arteDe(setor) : 'moedas'}.webp';
    return Container(
      height: m(424),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(40)), color: gPainel),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(m(40)), border: Border.all(color: const Color(0xFFD9AE55), width: 2.4)),
      child: Stack(fit: StackFit.expand, children: [
        Image.asset(arte, fit: BoxFit.cover, alignment: const Alignment(0, -0.2)),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(stops: [0.05, 0.3, 0.62], colors: [Color(0xFF0B1226), Color(0xCC0B1226), Color(0x000B1226)]))),
        Padding(
          padding: EdgeInsets.fromLTRB(m(38), m(34), m(38), m(30)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: m(134),
              height: m(134),
              padding: EdgeInsets.all(m(8)),
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: const Color(0xFF101A33), border: Border.all(color: gOuro, width: 2.2), boxShadow: const [BoxShadow(color: Color(0x55E9BE62), blurRadius: 8)]),
              child: ClipOval(child: Hero(tag: 'logo-${widget.codigo}', child: logoAtivo(d?['logo'] ?? widget.logo, widget.codigo, tam: m(114)))),
            ),
                const Spacer(),
                FittedBox(fit: BoxFit.scaleDown, child: Text(widget.codigo, style: m.tt(84, Colors.white))),
                Text('${d?['nome'] ?? widget.nome ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: m.tf(40, const Color(0xFFB9CBEA))),
                if (setor.isNotEmpty)
                  Container(
                    margin: EdgeInsets.only(top: m(12)),
                    padding: EdgeInsets.symmetric(horizontal: m(20), vertical: m(7)),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xDD1C2D50), border: Border.all(color: const Color(0xFF3A5484))),
                    child: Text(setor, maxLines: 1, overflow: TextOverflow.ellipsis, style: m.tf(29, const Color(0xFFB9CBEA))),
                  ),
              ]),
            ),
            SizedBox(width: m(16)),
            if (preco is num)
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${widget.moeda} ${precoG(preco.toDouble())}', style: m.tt(64, Colors.white)),
                SizedBox(height: m(8)),
                if (v is num)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: m(18), vertical: m(8)),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(12)), color: Color.lerp(cor, const Color(0xFF14060A), 0.62)!.withValues(alpha: 0.92)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(v < 0 ? Icons.arrow_drop_down_rounded : Icons.arrow_drop_up_rounded, color: Color.lerp(cor, Colors.white, 0.2), size: m(46)),
                      Text('${v > 0 ? '+' : ''}${numBr(v, 2)}% hoje', style: m.tf(35, Color.lerp(cor, Colors.white, 0.25)!).copyWith(fontWeight: FontWeight.w700)),
                    ]),
                  ),
              ]),
          ]),
        ),
      ]),
    );
  }

  Widget _painel(Medida m, double altoGrafico) {
    final v = _series[_p];
    final ok = v != null && v.length >= 2;
    final sel = _vela;
    Widget ferramenta(TipoLinha t) =>
        BotaoFerramenta(key: Key('graf_${t.name}'), rotulo: t.rotulo, tipo: t, ligado: _ferramenta == t, aoTocar: () => setState(() => _ferramenta = _ferramenta == t ? null : t));
    Widget chave(String id, String rot) {
      final on = _ligados.contains(id);
      return Pressionavel(
        key: Key('graf_ind_$id'),
        aoTocar: () => setState(() => on ? _ligados.remove(id) : _ligados.add(id)),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: m(66),
          padding: EdgeInsets.fromLTRB(m(14), 0, m(24), 0),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: on ? const Color(0xFF173A5E) : const Color(0xFF16233F), border: Border.all(color: on ? const Color(0xFF3D94D6) : gBorda, width: on ? 1.8 : 1.3)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: m(40),
              height: m(40),
              decoration: BoxDecoration(shape: BoxShape.circle, color: on ? const Color(0xFF4AA3E0) : const Color(0xFF33466F)),
              child: on ? Icon(Icons.check_rounded, size: m(32), color: Colors.white) : null,
            ),
            SizedBox(width: m(12)),
            Text(rot, style: m.tf(33, on ? Colors.white : gTexto)),
          ]),
        ),
      );
    }

    return PainelG(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Container(
              height: m(76),
              padding: EdgeInsets.all(m(7)),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(20)), border: Border.all(color: gBorda, width: 1.3)),
              child: Row(children: [
                for (final (id, rot) in GraficoVelas.periodos)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _trocar(id),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: _p == id
                            ? BoxDecoration(borderRadius: BorderRadius.circular(m(14)), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF0CE70), Color(0xFFCB9C3C)]))
                            : null,
                        child: Text(rot, style: m.tf(35, _p == id ? const Color(0xFF2A1D05) : gTexto).copyWith(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          SizedBox(width: m(26)),
          Semantics(
            button: true,
            label: _emLinha ? 'Ver em velas' : 'Ver em linha',
            child: Pressionavel(
              aoTocar: () => setState(() => _emLinha = !_emLinha),
              child: Container(
                width: m(84),
                height: m(76),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(20)), color: gBotao, border: Border.all(color: gBorda, width: 1.3)),
                child: Icon(_emLinha ? Icons.candlestick_chart_rounded : Icons.show_chart_rounded, color: gTexto, size: m(48)),
              ),
            ),
          ),
        ]),
        SizedBox(height: m(16)),
        SizedBox(
          height: m(36),
          child: sel == null
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('${dataVela(sel.t)}   Abr ${precoG(sel.o)}   Máx ${precoG(sel.h)}   Mín ${precoG(sel.l)}   Fech ${precoG(sel.c)}', style: m.tf(29, Colors.white))),
        ),
        TourAlvo(
          id: 'graf_desenhar',
          child: SizedBox(
            height: m(altoGrafico),
            child: ok
                ? GraficoAnalise(
                    key: ValueKey(_p),
                    velas: v,
                    quadro: _quadro,
                    ferramenta: _ferramenta,
                    emLinha: _emLinha,
                    medias: _ligados.contains('medias'),
                    volume: _ligados.contains('volume'),
                    ifr: _ligados.contains('ifr'),
                    bollinger: _ligados.contains('bollinger'),
                    aoTocarVela: (x) => setState(() => _vela = x),
                    aoTerminar: _guardarLinhas,
                  )
                : v == null && !_falhou.contains(_p)
                    ? const Center(child: CircularProgressIndicator(color: gOuro))
                    : Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_p == '1d' ? 'Sem negócios hoje ainda.' : 'Gráfico indisponível agora.', style: m.tf(34, gTexto)),
                          TextButton(
                              onPressed: () {
                                _series.remove(_p);
                                _trocar(_p);
                              },
                              child: const Text('Tentar de novo', style: TextStyle(color: gOuro))),
                        ]),
                      ),
          ),
        ),
        SizedBox(height: m(10)),
        if (ok)
          Row(children: [
            Text(dataVela(v.first.t), style: m.tf(29, gTexto)),
            Expanded(child: Text(_cadaVela, textAlign: TextAlign.center, style: m.tf(26, const Color(0xFF6F86B0)))),
            Padding(padding: const EdgeInsets.only(right: 46), child: Text(dataVela(v.last.t), style: m.tf(29, gTexto))),
          ]),
        SizedBox(height: m(26)),
        Row(children: [
          Icon(Icons.design_services_rounded, color: gTexto, size: m(42)),
          SizedBox(width: m(12)),
          Text('DESENHAR', style: m.tt(36, gTexto)),
          SizedBox(width: m(20)),
          Expanded(
            child: Text(_ferramenta == null ? '' : _ferramenta == TipoLinha.tendencia ? 'arraste de um ponto ao outro' : 'toque no preço ou arraste',
                textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: m.tf(27, gOuro)),
          ),
          SizedBox(width: m(16)),
          Semantics(
            button: true,
            toggled: _avisar,
            label: 'Avisar quando o preço chegar nas minhas linhas',
            child: Pressionavel(
              aoTocar: _trocarAviso,
              child: Container(
                key: const Key('graf_aviso'),
                width: m(76),
                height: m(60),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(18)), color: _avisar ? const Color(0xFF4A4030) : gBotao, border: Border.all(color: _avisar ? gOuro : gBorda, width: 1.3)),
                child: Icon(_avisar ? Icons.notifications_active_rounded : Icons.notifications_off_rounded, color: _avisar ? gOuro : gTexto, size: m(40)),
              ),
            ),
          ),
        ]),
        SizedBox(height: m(14)),
        ListenableBuilder(
          listenable: _quadro,
          builder: (_, __) => Row(children: [
            for (final t in TipoLinha.values) ...[Expanded(child: ferramenta(t)), SizedBox(width: m(20))],
            Expanded(
              child: BotaoFerramenta(
                key: const Key('graf_desfazer'),
                rotulo: 'Desfazer',
                icone: Icons.undo_rounded,
                aoTocar: _quadro.podeDesfazer
                    ? () {
                        _quadro.desfazer();
                        _guardarLinhas();
                      }
                    : null,
              ),
            ),
            SizedBox(width: m(20)),
            Expanded(
              child: BotaoFerramenta(
                key: const Key('graf_limpar'),
                rotulo: 'Limpar',
                icone: Icons.cleaning_services_rounded,
                aoTocar: _quadro.linhas.isNotEmpty
                    ? () {
                        _quadro.limpar();
                        _guardarLinhas();
                      }
                    : null,
              ),
            ),
          ]),
        ),
        SizedBox(height: m(30)),
        Text('INDICADORES', style: m.tt(36, gTexto)),
        SizedBox(height: m(14)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            chave('medias', 'Médias'),
            SizedBox(width: m(20)),
            chave('volume', 'Volume'),
            SizedBox(width: m(20)),
            chave('ifr', 'IFR'),
            SizedBox(width: m(20)),
            chave('bollinger', 'Bollinger'),
            SizedBox(width: m(26)),
            Semantics(
              button: true,
              label: 'O que cada um mede',
              child: Pressionavel(
                aoTocar: _explicar,
                child: Container(
                  key: const Key('graf_ajuda'),
                  width: m(60),
                  height: m(60),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: gBorda, width: 1.5)),
                  child: Text('?', style: m.tf(36, gTexto)),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
