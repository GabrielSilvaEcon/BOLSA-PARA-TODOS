import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_inicio.dart' show paraCentavos;
import 'cla_tema.dart';

const _verde = Color(0xFF45B86B), _vermelho = Color(0xFFE24B47), _apagado = Color(0xFF8FA6B8), _claro = Color(0xFFF4F7F9);

/// "+1,20%" com vírgula e sinal.
String pctGuerra(num? v) {
  final n = (v ?? 0).toDouble();
  return '${n > 0 ? '+' : (n < 0 ? '−' : '')}${n.abs().toStringAsFixed(2).replaceAll('.', ',')}%';
}

Color _corDe(num? v) => (v ?? 0) > 0 ? _verde : ((v ?? 0) < 0 ? _vermelho : _claro);

/// Preço em dólar no jeito brasileiro: 100.250,00 (moedas baratas levam mais casas).
String precoGuerra(num p) {
  final s = p.toStringAsFixed(p >= 100 ? 2 : (p >= 1 ? 3 : 5)).split('.');
  return '${s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')},${s[1]}';
}

/// Uma barra do gráfico: abertura, máxima, mínima e fechamento.
typedef BarraPreco = ({double a, double max, double min, double f});

/// Guerra de Clãs AO VIVO (a aba GUERRA da tela do clã): 48 horas, todos os clãs contra todos, nos preços reais de cripto.
/// NENHUMA regra aqui: preço, lucro, placar e prêmio vêm prontos do servidor; o app só pede a ordem e mostra a resposta.
class ClaGuerraViva extends StatefulWidget {
  const ClaGuerraViva({super.key, required this.api, required this.clanId, this.eu = '', this.fotos = const {}});
  final ClaApi api;
  final String clanId, eu;
  final Map<String, Object?> fotos; // e-mail → avatar
  @override
  State<ClaGuerraViva> createState() => _ClaGuerraVivaState();
}

class _ClaGuerraVivaState extends State<ClaGuerraViva> {
  Map<String, dynamic>? _e;
  String? _erro;
  String? _ocupado; // 'compra', 'venda' ou o id da posição que está fechando
  bool _placar = false;
  String _moeda = 'BTC';
  List<BarraPreco> _barras = const [];
  final _valor = TextEditingController();
  String _chave = chaveOp();
  Timer? _consulta, _relogio, _some;
  (String, bool)? _aviso; // texto e se é erro: aparece logo acima dos botões, sem cobrir COMPRAR e VENDER
  final _desdeCarga = Stopwatch();
  DateTime? _agoraServidor;

  bool get _aoVivo => _e?['guerra']?['estado'] == 'ao_vivo';

  @override
  void initState() {
    super.initState();
    _carregar();
    _consulta = Timer.periodic(const Duration(seconds: 6), (_) => _carregar(silencioso: true));
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _aoVivo) setState(() {});
    });
  }

  @override
  void dispose() {
    _consulta?.cancel();
    _relogio?.cancel();
    _some?.cancel();
    _valor.dispose();
    super.dispose();
  }

  Future<void> _carregar({bool silencioso = false}) async {
    try {
      final r = await widget.api.guerraViva(widget.clanId);
      if (!mounted) return;
      _agoraServidor = DateTime.tryParse('${r['guerra']?['agora']}');
      _desdeCarga
        ..reset()
        ..start();
      setState(() {
        _e = r;
        _erro = null;
      });
      _grafico();
    } catch (e) {
      if (mounted && !silencioso) setState(() => _erro = e.toString());
    }
  }

  Future<void> _grafico() async {
    if (!_aoVivo) return;
    final moeda = _moeda;
    try {
      final r = await widget.api.graficoViva(widget.clanId, moeda);
      double n(Map x, String k) => ((x[k] ?? x['f']) as num).toDouble();
      final v = [for (final x in ((r['velas'] as List?) ?? const []).whereType<Map>()) (a: n(x, 'a'), max: n(x, 'max'), min: n(x, 'min'), f: n(x, 'f'))];
      if (mounted && moeda == _moeda) setState(() => _barras = v); // a pessoa pode ter trocado de moeda enquanto carregava
    } catch (_) {}      // o gráfico é enfeite: sem ele a ordem continua valendo
  }

  Future<void> _pedir(String quem, Future<String?> Function() acao) async {
    if (_ocupado != null) return;
    setState(() => _ocupado = quem);
    try {
      final msg = await acao();
      await _carregar(silencioso: true);
      if (msg != null) _dizer(msg);
    } catch (e) {
      _dizer(e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  void _dizer(String t, {bool erro = false}) {
    if (!mounted) return;
    _some?.cancel();
    _some = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _aviso = null);
    });
    setState(() => _aviso = (t, erro));
  }

  void _ordem(String lado) {
    final v = paraCentavos(_valor.text);
    if (v == null || v <= 0) {
      _dizer('Informe quanto da banca usar.', erro: true);
      return;
    }
    FocusScope.of(context).unfocus();
    _pedir(lado, () async {
      await widget.api.abrirOrdem(widget.clanId, _moeda, lado, v, _chave);
      _chave = chaveOp();
      _valor.clear();
      return lado == 'compra' ? 'Compra aberta.' : 'Venda aberta.';
    });
  }

  void _fechar(String id) => _pedir(id, () async {
        final r = await widget.api.fecharPosicao(widget.clanId, id);
        return r['pnl'] == null ? null : 'Posição fechada: ${tcentavos(r['pnl'] as num, sinal: true)}';
      });

  String _contagem() {
    final fim = DateTime.tryParse('${(_e?['guerra'] as Map?)?['fim']}');
    if (fim == null || _agoraServidor == null) return '--:--:--';
    final falta = fim.difference(_agoraServidor!.add(_desdeCarga.elapsed));
    if (falta.isNegative) return '00:00:00';
    String d(int n) => n.toString().padLeft(2, '0');
    return '${d(falta.inHours)}:${d(falta.inMinutes % 60)}:${d(falta.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    if (e == null) return ClaEstado(carregando: _erro == null, erro: _erro, aoTentar: _carregar);
    final operar = _aoVivo && !_placar;
    return MediaQuery.withNoTextScaling(
      child: LayoutBuilder(builder: (context, z) {
        final u = escalaCla(z.maxWidth), lado = (z.maxWidth - 1189 * u) / 2 + 46 * u;
        return Column(children: [
          Expanded(
            child: Stack(children: [
             LayoutBuilder(
              builder: (_, c) => RefreshIndicator(
                onRefresh: _carregar,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(lado, 45 * u, lado, 34 * u + (operar ? 0 : MediaQuery.paddingOf(context).bottom)),
                  children: [
                    _cabeca(e, u),
                    if (_aoVivo) ...[
                      SizedBox(height: 38 * u),
                      Row(children: [
                        for (final (i, t) in const [(false, 'OPERAR'), (true, 'PLACAR')]) ...[
                          if (i) SizedBox(width: 37 * u),
                          Expanded(child: BotaoGuerra(t, key: Key('gv_${t.toLowerCase()}'), alt: 103 * u, cor: i == _placar ? CorBotao.ouro : CorBotao.azul, tam: 39.5 * u, aceso: i == _placar, aoTocar: () => setState(() => _placar = i))),
                        ],
                      ]),
                    ],
                    if (operar) ..._operar(e, u, c.maxHeight) else ..._classificacao(e, u),
                  ],
                ),
              ),
             ),
              if (_aviso != null)
                Positioned(
                  left: lado,
                  right: lado,
                  bottom: 16 * u,
                  child: IgnorePointer(
                    child: Semantics(
                      liveRegion: true,
                      child: Container(
                        key: const Key('gv_aviso'),
                        padding: EdgeInsets.symmetric(horizontal: 34 * u, vertical: 26 * u),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24 * u),
                          color: _aviso!.$2 ? const Color(0xFF5A1F26) : const Color(0xFF1C5A38),
                          border: Border.all(color: _aviso!.$2 ? _vermelho : _verde, width: 3.5 * u),
                          boxShadow: [BoxShadow(color: const Color(0x99050B16), blurRadius: 20 * u, offset: Offset(0, 6 * u))],
                        ),
                        child: Text(_aviso!.$1, textAlign: TextAlign.center, style: rubik(36 * u, p: FontWeight.w500, cor: _claro)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          if (operar) _rodape(e, u),
        ]);
      }),
    );
  }

  Widget _cabeca(Map<String, dynamic> e, double u) {
    final premio = tcentavos((e['regras'] as Map)['premio'] as num?);
    final res = e['resultado'] as Map?, vencedor = res?['vencedor'] as String?;
    final euGanhei = vencedor != null && vencedor == widget.clanId;
    Widget rotulo(String t) => Text(t, maxLines: 1, style: rubik(33.5 * u, cor: _apagado));
    Widget cabe(Widget w) => Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: w));
    final dado = Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      cabe(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        rotulo(_aoVivo ? 'TERMINA EM' : 'GUERRA ENCERRADA'),
        SizedBox(height: 4 * u),
        if (_aoVivo) TextoOuro(_contagem(), key: const Key('gv_contagem'), tam: 59 * u) else Text('Próxima: sábado, 00h', style: rubik(38 * u, p: FontWeight.w500)),
      ])),
      SizedBox(width: 30 * u),
      cabe(Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [Image.asset('assets/ranking/icone_trofeu.webp', width: 40 * u, height: 40 * u, filterQuality: FilterQuality.medium), SizedBox(width: 14 * u), rotulo('PRÊMIO DO CLÃ')]),
        SizedBox(height: 4 * u),
        TextoOuro(premio, key: const Key('gv_premio'), tam: 59 * u),
      ])),
    ]);
    return PainelGuerra(
      u: u,
      ouro: true,
      padding: EdgeInsets.symmetric(horizontal: 43 * u),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: 182 * u, child: dado),
        if (!_aoVivo)
          Padding(
            padding: EdgeInsets.only(bottom: 30 * u),
            child: Text(
              res == null ? 'Apurando…' : (vencedor == null ? 'Sem vencedor: nenhum clã reuniu jogadores suficientes.' : (euGanhei ? 'SEU CLÃ VENCEU!' : 'Vencedor: ${_nomeDe(res, vencedor)}')),
              key: const Key('gv_resultado'),
              textAlign: TextAlign.center,
              style: rubik(46 * u, p: FontWeight.w600, cor: euGanhei ? _verde : _claro),
            ),
          ),
      ]),
    );
  }

  String _nomeDe(Map res, String id) {
    final c = ((res['clas'] as List?) ?? const []).whereType<Map>().where((x) => x['clan_id'] == id);
    return c.isEmpty ? '—' : '${c.first['nome']}';
  }

  // ------------------------------------------------------------------ OPERAR
  List<Widget> _operar(Map<String, dynamic> e, double u, double altura) {
    final pos = ((e['eu'] as Map)['posicoes'] as List).whereType<Map>().toList();
    final faixas = math.max(1, pos.length) * 131 - 14;
    // o gráfico fica com o que sobra da tela; em tela baixa a parte de cima rola
    final grafico = (altura / u - (45 + 190 + 38 + 103 + 37 + 160 + 36 + 172 + 40 + 37 + 34) - faixas).clamp(470.0, 760.0) * u;
    return [
      SizedBox(height: 37 * u),
      _banca(e['eu'] as Map, u),
      SizedBox(height: 36 * u),
      _moedas(e, u),
      SizedBox(height: 40 * u),
      _painelGrafico(e, u, grafico),
      SizedBox(height: 37 * u),
      if (pos.isEmpty)
        PainelGuerra(
          u: u,
          alt: 117 * u,
          padding: EdgeInsets.symmetric(horizontal: 36 * u),
          child: Center(child: Text('Nenhuma posição aberta. No fim da guerra elas fecham sozinhas.', key: const Key('gv_sem_posicoes'), textAlign: TextAlign.center, style: rubik(30 * u, cor: _apagado))),
        ),
      for (final (i, p) in pos.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 14 * u), child: _posicao(p, u)),
    ];
  }

  Widget _banca(Map eu, double u) {
    Widget dado(String t, String v, {Color cor = _claro, Key? key}) => Expanded(
          flex: math.max(t.length, v.length) + 2,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 9 * u),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(t, style: rubik(33 * u, cor: _apagado)),
                SizedBox(height: 7 * u),
                Text(v, key: key, style: rubik(38 * u, p: FontWeight.w600, cor: cor)),
              ]),
            ),
          ),
        );
    final risco = Container(width: 3 * u, height: 92 * u, color: const Color(0xFF2D4D66));
    final ret = eu['retorno_pct'] as num?;
    return PainelGuerra(
      u: u,
      alt: 160 * u,
      padding: EdgeInsets.symmetric(horizontal: 18 * u),
      cores: const [Color(0xFF173046), Color(0xFF192E41)],
      child: Row(children: [
        dado('Patrimônio', tcentavos(eu['patrimonio'] as num?), key: const Key('gv_patrimonio')),
        risco,
        dado('Retorno', pctGuerra(ret), cor: _corDe(ret), key: const Key('gv_retorno')),
        risco,
        dado('Livre', tcentavos(eu['caixa'] as num?)),
        risco,
        dado('Operações', '${eu['ops']}'),
      ]),
    );
  }

  Widget _moedas(Map<String, dynamic> e, double u) {
    final moedas = ((e['regras'] as Map)['moedas'] as List).whereType<Map>().toList();
    Widget moeda(String s, String nome) {
      final on = s == _moeda;
      return Semantics(
        button: true,
        selected: on,
        label: nome,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('gv_moeda_$s'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (on) return;
            setState(() {
              _moeda = s;
              _barras = const [];
            });
            _grafico();
          },
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 124 * u,
              height: 124 * u,
              padding: EdgeInsets.all((on ? 8 : 6) * u),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? const [Color(0xFFFFE08A), Color(0xFFE5A83C)] : const [Color(0xFFDDBB78), Color(0xFF8E6C38)]),
                boxShadow: [if (on) BoxShadow(color: const Color(0xB3F0B54A), blurRadius: 26 * u, spreadRadius: 2 * u) else BoxShadow(color: const Color(0x80060E1A), blurRadius: 8 * u, offset: Offset(0, 4 * u))],
              ),
              child: ClipOval(child: ColoredBox(color: const Color(0xFF17334D), child: _arteMoeda(s, u))),
            ),
            SizedBox(height: 10 * u),
            SizedBox(height: 38 * u, child: Text(s, maxLines: 1, style: rubik(32 * u, p: on ? FontWeight.w500 : FontWeight.w400, cor: on ? const Color(0xFFF0C465) : const Color(0xFFA9BAC7)))),
          ]),
        ),
      );
    }

    final fila = [for (final m in moedas) moeda('${m['simbolo']}', '${m['nome']}')];
    return SizedBox(
      height: 172 * u,
      child: fila.length <= 6
          ? Padding(padding: EdgeInsets.symmetric(horizontal: 37 * u), child: Row(mainAxisAlignment: fila.length == 6 ? MainAxisAlignment.spaceBetween : MainAxisAlignment.spaceEvenly, children: fila))
          : ListView.separated(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, itemCount: fila.length, separatorBuilder: (_, __) => SizedBox(width: 50 * u), itemBuilder: (_, i) => fila[i]),
    );
  }

  Widget _arteMoeda(String s, double u) => Image.asset(
        'assets/cla/moeda_${s.toLowerCase()}.webp',
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        // moeda ligada depois pelo servidor: usa o logo comum e, sem ele, a primeira letra
        errorBuilder: (_, __, ___) => Padding(padding: EdgeInsets.all(20 * u), child: Image.asset('assets/logos/cripto/${s.toLowerCase()}.webp', errorBuilder: (_, __, ___) => Center(child: Text(s.substring(0, 1), style: rubik(48 * u, p: FontWeight.w600))))),
      );

  Widget _painelGrafico(Map<String, dynamic> e, double u, double altura) {
    final preco = ((e['precos'] as Map?) ?? const {})[_moeda] as num?;
    final nome = ((e['regras'] as Map)['moedas'] as List).whereType<Map>().where((m) => m['simbolo'] == _moeda).map((m) => '${m['nome']}').firstOrNull ?? _moeda;
    final barras = _barras.length > PintorBarras.maximo ? _barras.sublist(_barras.length - PintorBarras.maximo) : _barras;
    final ultimo = preco?.toDouble() ?? barras.lastOrNull?.f;
    final varia = barras.isEmpty || barras.first.a <= 0 || ultimo == null ? null : (ultimo / barras.first.a - 1) * 100;
    return PainelGuerra(
      u: u,
      ouro: true,
      alt: altura,
      padding: EdgeInsets.fromLTRB(37 * u, 32 * u, 36 * u, 34 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nome, style: rubik(33 * u, cor: const Color(0xFFA3B7C4))),
              SizedBox(height: 4 * u),
              FittedBox(fit: BoxFit.scaleDown, child: Text(preco == null ? 'Preço indisponível' : 'US\$ ${precoGuerra(preco)}', key: const Key('gv_preco'), style: rubik((preco == null ? 42 : 58.5) * u, p: FontWeight.w600))),
            ]),
          ),
          if (varia != null)
            Semantics(
              label: 'Variação no gráfico',
              child: Container(
                key: const Key('gv_variacao'),
                height: 61 * u,
                padding: EdgeInsets.symmetric(horizontal: 19 * u),
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(13 * u), color: varia < 0 ? const Color(0xFFC23B39) : const Color(0xFF3BA85F)),
                child: Text(pctGuerra(varia), style: rubik(34 * u, p: FontWeight.w500)),
              ),
            ),
        ]),
        SizedBox(height: 26 * u),
        Expanded(child: SizedBox(width: double.infinity, child: CustomPaint(key: const Key('gv_grafico'), painter: PintorBarras(barras, ultimo, u)))),
      ]),
    );
  }

  Widget _posicao(Map p, double u) {
    final compra = p['lado'] == 'compra', pnl = p['pnl'] as num?, id = '${p['id']}';
    return PainelGuerra(
      u: u,
      alt: 117 * u,
      padding: EdgeInsets.only(left: 38 * u, right: 34 * u),
      child: Row(children: [
        CustomPaint(size: Size(33 * u, 24 * u), painter: _Seta(compra, compra ? _verde : _vermelho)),
        SizedBox(width: 22 * u),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(children: [
              Text('${compra ? 'Compra' : 'Venda'} ${p['moeda']} · ${tcentavos(p['valor'] as num?)}', style: rubik(33.7 * u, cor: _claro)),
              SizedBox(width: 50 * u),
              Text('${tcentavos(pnl, sinal: true)} (${pctGuerra(p['pnl_pct'] as num?)})', style: rubik(33.7 * u, cor: _corDe(pnl))),
            ]),
          ),
        ),
        SizedBox(width: 30 * u),
        SizedBox(width: 158 * u, child: BotaoGuerra('FECHAR', key: ValueKey('gv_fechar_$id'), alt: 67 * u, cor: CorBotao.ceu, tam: 27 * u, ocupado: _ocupado == id, aoTocar: _ocupado != null ? null : () => _fechar(id))),
      ]),
    );
  }

  Widget _rodape(Map<String, dynamic> e, double u) {
    final caixa = ((e['eu'] as Map)['caixa'] as num?)?.toInt() ?? 0;
    final custo = ((e['regras'] as Map)['custo_pct'] as num?) ?? 0;
    OutlineInputBorder borda(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(16 * u), borderSide: BorderSide(color: c, width: 3 * u));
    Widget pct(int p, double larg) => Semantics(
          button: true,
          child: GestureDetector(
            key: ValueKey('gv_pct_$p'),
            behavior: HitTestBehavior.opaque,
            // 100% deixa uma folga para o custo de abertura
            onTap: () => setState(() => _valor.text = tcentavos((caixa * p / 100 * (p == 100 ? 1 - custo * 2 / 100 : 1)).floor()).replaceAll('T\$ ', '')),
            child: Container(
              width: larg * u,
              height: 78 * u,
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * u), border: Border.all(color: const Color(0xFF35596F), width: 3 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF264C63), Color(0xFF1B3A50)])),
              child: Text('$p%', style: rubik(34.5 * u, cor: _claro)),
            ),
          ),
        );
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B3248), Color(0xFF182A40)])),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        LinhaCla(alt: 10 * u),
        SafeArea(
          top: false,
          child: SizedBox(
            width: 1189 * u,
            child: Padding(
              padding: EdgeInsets.fromLTRB(46 * u, 32 * u, 46 * u, 46 * u),
              child: Column(children: [
                Row(children: [
                  Text('Usar da banca', style: rubik(33.5 * u, cor: const Color(0xFFA9BAC7))),
                  SizedBox(width: 26 * u),
                  Expanded(
                    child: SizedBox(
                      height: 78 * u,
                      child: TextField(
                        key: const Key('gv_valor'),
                        controller: _valor,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        expands: true,
                        maxLines: null,
                        textAlignVertical: TextAlignVertical.center,
                        cursorColor: ClaCores.ouro,
                        style: rubik(37.5 * u, cor: _claro),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xFF122131),
                          hintText: '0,00',
                          hintStyle: rubik(37.5 * u, cor: const Color(0xFF5F7588)),
                          prefixIcon: Padding(padding: EdgeInsets.only(left: 24 * u, right: 8 * u), child: Text('T\$', style: rubik(37.5 * u, cor: _claro))),
                          prefixIconConstraints: const BoxConstraints(),
                          contentPadding: EdgeInsets.only(right: 14 * u),
                          enabledBorder: borda(const Color(0xFF2B4A61)),
                          focusedBorder: borda(const Color(0xFFB08B4E)),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 25 * u),
                  pct(25, 122),
                  SizedBox(width: 25 * u),
                  pct(50, 122),
                  SizedBox(width: 25 * u),
                  pct(100, 135),
                ]),
                SizedBox(height: 32 * u),
                Row(children: [
                  for (final (i, lado, t, k) in const [(0, 'compra', 'COMPRAR', 'gv_comprar'), (1, 'venda', 'VENDER', 'gv_vender')]) ...[
                    if (i == 1) SizedBox(width: 35 * u),
                    Expanded(child: BotaoGuerra(t, key: Key(k), alt: 113 * u, cor: i == 0 ? CorBotao.verde : CorBotao.vermelho, tam: 43.5 * u, seta: i == 0, ocupado: _ocupado == lado, aoTocar: _ocupado != null ? null : () => _ordem(lado))),
                  ],
                ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  // ------------------------------------------------------------------ PLACAR
  List<Widget> _classificacao(Map<String, dynamic> e, double u) {
    final rk = ((e['ranking'] as List?) ?? const []).whereType<Map>().toList();
    final meus = (((e['meu_cla'] as Map?)?['membros'] as List?) ?? const []).whereType<Map>().toList();
    final minimo = (e['regras'] as Map)['min_jogadores'];
    Widget titulo(String t) => Padding(padding: EdgeInsets.fromLTRB(6 * u, 42 * u, 0, 22 * u), child: Align(alignment: Alignment.centerLeft, child: TextoOuro(t, tam: 41 * u)));
    return [
      titulo('PLACAR DOS CLÃS'),
      if (rk.isEmpty) PainelGuerra(u: u, alt: 117 * u, child: Center(child: Text('Ninguém operou ainda. Seja o primeiro!', key: const Key('gv_ranking_vazio'), style: rubik(33 * u, cor: _apagado)))),
      for (final c in rk) Padding(padding: EdgeInsets.only(bottom: 16 * u), child: _linhaCla(c, minimo, u)),
      if (meus.isNotEmpty) ...[
        titulo('MEU CLÃ NA GUERRA'),
        PainelGuerra(
          u: u,
          padding: EdgeInsets.symmetric(vertical: 8 * u),
          child: Column(children: [
            for (final (i, x) in meus.indexed) ...[
              if (i > 0) Container(height: 2 * u, margin: EdgeInsets.symmetric(horizontal: 34 * u), color: const Color(0xFF2D4D66)),
              _linhaJogador(x, u),
            ],
          ]),
        ),
      ],
      SizedBox(height: 36 * u),
      BotaoGuerra('COMO FUNCIONA', key: const Key('gv_regras'), alt: 103 * u, cor: CorBotao.azul, tam: 38 * u, icone: Icons.help_rounded, aoTocar: () => _regras(e)),
    ];
  }

  Widget _linhaCla(Map c, Object? minimo, double u) {
    final meu = c['clan_id'] == widget.clanId, pos = (c['posicao'] as num?)?.toInt() ?? 0, n = (c['jogadores'] as num?)?.toInt() ?? 0, nota = c['pontuacao'] as num?;
    return PainelGuerra(
      key: ValueKey('gv_rank_${c['clan_id']}'),
      u: u,
      ouro: meu,
      alt: 132 * u,
      padding: EdgeInsets.only(left: 22 * u, right: 34 * u),
      cores: meu ? const [Color(0xFF2A5670), Color(0xFF1D3B58)] : null,
      child: Row(children: [
        SizedBox(
          width: 82 * u,
          child: Center(child: pos >= 1 && pos <= 3 ? Image.asset('assets/cla/medalha_$pos.webp', height: 84 * u, filterQuality: FilterQuality.medium, semanticLabel: '$posº') : Text('$posº', style: rubik(42 * u, p: FontWeight.w600, cor: _apagado))),
        ),
        SizedBox(width: 16 * u),
        SizedBox(width: 78 * u, height: 98 * u, child: FittedBox(child: BrasaoClan(brasao: c['brasao'] as String?, tamanho: 78 * u))),
        SizedBox(width: 24 * u),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text('${c['nome']}'.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(36 * u, p: FontWeight.w600))),
              if (meu) ...[SizedBox(width: 16 * u), EtiquetaOuro('SEU CLÃ', u: u, alt: 40, tam: 25)],
            ]),
            SizedBox(height: 5 * u),
            Text('$n jogador${n == 1 ? '' : 'es'}${c['qualificado'] == true ? '' : ' · precisa de $minimo para valer'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(30 * u, cor: _apagado)),
          ]),
        ),
        SizedBox(width: 16 * u),
        Text(pctGuerra(nota), style: rubik(44 * u, p: FontWeight.w600, cor: _corDe(nota))),
      ]),
    );
  }

  Widget _linhaJogador(Map x, double u) {
    final eu = widget.eu.isNotEmpty && x['email'] == widget.eu, ops = (x['ops'] as num?)?.toInt() ?? 0, ret = x['retorno_pct'] as num?;
    return Container(
      height: 112 * u,
      padding: EdgeInsets.symmetric(horizontal: 34 * u),
      color: eu ? const Color(0x33E3BF78) : null,
      child: Row(children: [
        FotoMembro(widget.fotos[x['email']], tam: 84 * u),
        SizedBox(width: 24 * u),
        Expanded(child: Text(eu ? 'Você' : '${x['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(37 * u, p: FontWeight.w500))),
        Text('$ops operaç${ops == 1 ? 'ão' : 'ões'}', style: rubik(30 * u, cor: _apagado)),
        SizedBox(width: 178 * u, child: Text(pctGuerra(ret), textAlign: TextAlign.right, style: rubik(38 * u, p: FontWeight.w600, cor: _corDe(ret)))),
      ]),
    );
  }

  void _regras(Map<String, dynamic> e) {
    final r = e['regras'] as Map;
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF17324A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.6)),
        title: Text('Como funciona', textAlign: TextAlign.center, style: rubik(20, p: FontWeight.w600, cor: claOuroLetra)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final t in [
              'Todos os clãs disputam juntos, por 48 horas, nos preços reais de cripto.',
              'Cada jogador recebe a mesma banca de ${tcentavos(r['banca'] as num?)}, só para a guerra. Seu saldo da Carteira não é usado.',
              'Comprar ganha se o preço subir; vender ganha se cair. Cada abertura e cada fechamento custa ${'${r['custo_pct'] ?? 0}'.replaceAll('.', ',')}%.',
              'A nota do clã é a média do retorno dos ${r['melhores']} melhores jogadores. Vale a partir de ${r['min_jogadores']} jogador${r['min_jogadores'] == 1 ? '' : 'es'}.',
              'No fim, as posições abertas fecham sozinhas. O clã de maior nota leva ${tcentavos(r['premio'] as num?)}, dividido entre quem jogou.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.only(top: 6, right: 10), child: Icon(Icons.circle, size: 7, color: claOuroLetra)),
                  Expanded(child: Text(t, style: rubik(14.5, cor: const Color(0xFFD3DEE6)))),
                ]),
              ),
          ]),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [SizedBox(width: 160, child: BotaoGuerra('ENTENDI', alt: 44, cor: CorBotao.ouro, tam: 16, aoTocar: () => Navigator.pop(c)))],
      ),
    );
  }
}

/// Painel azul-petróleo da guerra; [ouro] = borda dourada.
class PainelGuerra extends StatelessWidget {
  const PainelGuerra({super.key, required this.u, required this.child, this.ouro = false, this.alt, this.padding, this.cores});
  final double u;
  final double? alt;
  final bool ouro;
  final EdgeInsets? padding;
  final List<Color>? cores;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final l = (ouro ? 5 : 3.5) * u;
    return Container(
      height: alt,
      padding: EdgeInsets.all(l),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28 * u),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ouro ? const [Color(0xFFC9A766), Color(0xFF8F713F)] : const [Color(0xFF34596C), Color(0xFF2B4960)]),
        boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 14 * u, offset: Offset(0, 6 * u))],
      ),
      child: Container(
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u - l), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores ?? (ouro ? const [Color(0xFF1B4358), Color(0xFF14253C)] : const [Color(0xFF173B4E), Color(0xFF162B40)]))),
        child: child,
      ),
    );
  }
}

enum CorBotao {
  ouro([Color(0xFFF7D983), Color(0xFFCB9445)], Color(0xFFF9E3A4), Color(0xFF4F390C)),
  azul([Color(0xFF274F6B), Color(0xFF17314A)], Color(0xFF2F5F83), Color(0xFFF4F7F9)),
  ceu([Color(0xFF34729B), Color(0xFF25517A)], Color(0xFF4C8AB4), Color(0xFFF4F7F9)),
  verde([Color(0xFF3FB062), Color(0xFF237A3C)], Color(0xFF63D184), Color(0xFFF4F7F9)),
  vermelho([Color(0xFFE04A43), Color(0xFFA82624)], Color(0xFFF2716A), Color(0xFFF4F7F9));

  const CorBotao(this.fundo, this.fio, this.letra);
  final List<Color> fundo;
  final Color fio, letra;
}

/// Botão de moldura dourada; [seta] true = para cima, false = para baixo.
class BotaoGuerra extends StatelessWidget {
  const BotaoGuerra(this.t, {super.key, required this.alt, required this.cor, required this.tam, required this.aoTocar, this.seta, this.icone, this.aceso = false, this.ocupado = false});
  final String t;
  final double alt, tam;
  final CorBotao cor;
  final bool? seta;
  final IconData? icone;
  final bool aceso, ocupado;
  final VoidCallback? aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: aoTocar != null,
        selected: aceso,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: Opacity(
            opacity: aoTocar == null && !ocupado ? .55 : 1,
            child: Container(
              height: alt,
              padding: EdgeInsets.all(alt * .055),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(alt * .24),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE5C681), Color(0xFF94713A)]),
                boxShadow: [if (aceso) BoxShadow(color: const Color(0x80EDBB5A), blurRadius: alt * .22) else BoxShadow(color: const Color(0x80060C1A), blurRadius: alt * .1, offset: Offset(0, alt * .05))],
              ),
              child: Container(
                padding: EdgeInsets.all(alt * .028),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(alt * .185), color: Color.lerp(cor.fundo.last, Colors.black, .45)),
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: alt * .1),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(alt * .16), border: Border.all(color: cor.fio, width: alt * .022), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cor.fundo)),
                  child: ocupado
                      ? SizedBox.square(dimension: alt * .42, child: CircularProgressIndicator(strokeWidth: 2.4, color: cor.letra))
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (seta != null) ...[CustomPaint(size: Size(tam * .95, tam * .7), painter: _Seta(seta!, cor.letra)), SizedBox(width: tam * .55)],
                            if (icone != null) ...[Icon(icone, size: tam * 1.25, color: const Color(0xFFE9C674)), SizedBox(width: tam * .4)],
                            Text(t, maxLines: 1, style: rubik(tam, p: FontWeight.w600, cor: cor.letra, sombra: cor == CorBotao.ouro ? null : [Shadow(color: const Color(0x80071226), blurRadius: tam * .1, offset: Offset(0, tam * .06))])),
                          ]),
                        ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Seta extends CustomPainter {
  _Seta(this.cima, this.cor);
  final bool cima;
  final Color cor;
  @override
  void paint(Canvas c, Size s) {
    final y0 = cima ? s.height : 0.0, y1 = cima ? 0.0 : s.height;
    final p = Path()..addPolygon([Offset(0, y0), Offset(s.width / 2, y1), Offset(s.width, y0)], true);
    c.drawPath(p, Paint()..color = cor);
    c.drawPath(p, Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .1
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_Seta o) => o.cima != cima || o.cor != cor;
}

/// O gráfico: grade discreta, barras verdes e vermelhas, os preços à direita e a linha pontilhada no preço atual.
class PintorBarras extends CustomPainter {
  PintorBarras(this.barras, this.atual, this.u);
  static const maximo = 38;
  final List<BarraPreco> barras;
  final double? atual;
  final double u;

  @override
  void paint(Canvas c, Size s) {
    final dir = s.width - 118 * u; // daqui para a direita ficam os preços
    final grade = Paint()
      ..color = const Color(0x5C3F6A82)
      ..strokeWidth = 1.6 * u;
    const linhas = 6;
    double yl(int i) => 10 * u + (s.height - 14 * u) * i / linhas;
    for (var i = 0; i < linhas; i++) {
      c.drawLine(Offset(0, yl(i)), Offset(dir + 10 * u, yl(i)), grade);
    }
    for (var i = 1; i < 8; i++) {
      c.drawLine(Offset(dir * i / 7.5, 4 * u), Offset(dir * i / 7.5, yl(linhas)), grade);
    }
    final eixo = Paint()
      ..color = const Color(0xFF41637A)
      ..strokeWidth = 2.6 * u;
    c.drawLine(Offset(0, yl(linhas)), Offset(dir, yl(linhas)), eixo);
    c.drawLine(Offset(dir, 4 * u), Offset(dir, yl(linhas)), eixo);
    if (barras.isEmpty) return;
    var mn = barras.map((b) => b.min).reduce(math.min), mx = barras.map((b) => b.max).reduce(math.max);
    if (atual != null) {
      mn = math.min(mn, atual!);
      mx = math.max(mx, atual!);
    }
    final folga = mx - mn < 1e-12 ? mx.abs() * .001 + 1e-9 : (mx - mn) * .07;
    mn -= folga;
    mx += folga;
    double y(double p) => yl(0) + (yl(linhas) - yl(0)) * (mx - p) / (mx - mn);

    final casas = mx >= 1000 ? 0 : (mx >= 100 ? 1 : (mx >= 1 ? 3 : 5));
    for (var i = 0; i < linhas; i++) {
      final v = (mx - (mx - mn) * i / linhas).toStringAsFixed(casas).split('.');
      final t = v[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.') + (v.length > 1 ? ',${v[1]}' : '');
      final tp = TextPainter(text: TextSpan(text: t, style: rubik(24 * u, cor: const Color(0xFF8AA3B4))), textDirection: TextDirection.ltr, maxLines: 1)..layout(maxWidth: 104 * u);
      tp.paint(c, Offset(s.width - tp.width, yl(i) - tp.height / 2));
    }
    // poucas barras não ficam gordas: a largura é a de um gráfico com pelo menos 24
    final passo = dir / math.max(barras.length, 24), corpo = passo * .66;
    for (final (i, b) in barras.indexed) {
      final x = passo * (i + .5), sobe = b.f >= b.a;
      final tinta = Paint()..color = sobe ? _verde : _vermelho;
      c.drawLine(Offset(x, y(b.max)), Offset(x, y(b.min)), tinta..strokeWidth = 3 * u);
      final topo = y(math.max(b.a, b.f)), base = math.max(y(math.min(b.a, b.f)), topo + 3 * u);
      c.drawRect(Rect.fromLTRB(x - corpo / 2, topo, x + corpo / 2, base), tinta);
    }
    if (atual != null) {
      final p = Paint()
        ..color = const Color(0xFFEFC25B)
        ..strokeWidth = 2.6 * u;
      for (var x = 0.0; x < dir; x += 11 * u) {
        c.drawLine(Offset(x, y(atual!)), Offset(math.min(x + 6.5 * u, dir), y(atual!)), p);
      }
    }
  }

  @override
  bool shouldRepaint(PintorBarras o) => o.barras.length != barras.length || o.atual != atual || o.u != u || (barras.isNotEmpty && (o.barras.last != barras.last || o.barras.first != barras.first));
}
