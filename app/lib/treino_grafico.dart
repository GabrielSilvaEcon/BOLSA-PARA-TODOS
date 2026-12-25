import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'aprender.dart' show LicaoTela;
import 'api.dart';
import 'ativo_mercado.dart' show AtivoMercado, DiscoAtivo;
import 'aviso.dart';
import 'idioma/idioma.dart' show tr;
import 'grafico/modelo.dart' show Vela;
import 'grafico_analise.dart';

Route<void> rotaTreino(Api api) => MaterialPageRoute(builder: (_) => TreinoGraficoTela(api: api));

enum Nota { bom, quase, ruim, info }

/// Uma linha da correção.
typedef ItemCorrecao = ({IconData icone, String texto, Nota nota});

const rotulosDesfecho = {'cima': 'Rompe para cima', 'lado': 'Fica entre as linhas', 'baixo': 'Rompe para baixo'};

/// Um exercício vindo do servidor: velas reais antigas (sem data; a data só aparece na correção, quando a pessoa escolheu o ativo) e a correção (teto, piso, toques e o que veio depois).
class Exercicio {
  Exercicio(Map m)
      : velas = [for (final v in (m['velas'] as List).cast<Map>()) Vela.de(v)],
        corte = (m['corte'] as num).toInt(),
        tol = (m['tol'] as num).toDouble(),
        res = ((m['resistencia'] as Map)['nivel'] as num).toDouble(),
        sup = ((m['suporte'] as Map)['nivel'] as num).toDouble(),
        toquesRes = [for (final i in (m['resistencia'] as Map)['toques'] as List) (i as num).toInt()],
        toquesSup = [for (final i in (m['suporte'] as Map)['toques'] as List) (i as num).toInt()],
        desfecho = '${m['desfecho']}',
        rompeu = (m['rompeu_em'] as num?)?.toInt(),
        volumeAlto = m['volume_alto'] == true,
        quando = m['quando'] as String?,
        porque = '${m['porque'] ?? ''}';
  final List<Vela> velas;
  final int corte;
  final double tol, res, sup;
  final List<int> toquesRes, toquesSup;
  final String desfecho, porque;
  final int? rompeu;

  /// Dia em que o trecho começa (AAAA-MM-DD). Nulo no ativo misterioso.
  final String? quando;
  final bool volumeAlto;

  /// Quão perto a linha do jogador ficou do teto (ou piso) mais tocado.
  Nota notaNivel(LinhaAnalise? l) {
    if (l == null) return Nota.ruim;
    final d = (l.p1 - (l.tipo == TipoLinha.resistencia ? res : sup)).abs();
    return d <= tol * 1.3 ? Nota.bom : d <= tol * 4 ? Nota.quase : Nota.ruim;
  }

  ItemCorrecao _nivel(LinhaAnalise? l, TipoLinha t) {
    final r = t == TipoLinha.resistencia, n = notaNivel(l);
    final toques = (r ? toquesRes : toquesSup).length;
    final acima = l != null && l.p1 > (r ? res : sup);
    return (
      icone: r ? Icons.vertical_align_top_rounded : Icons.vertical_align_bottom_rounded,
      nota: n,
      texto: '${t.rotulo}: ${switch (n) {
        Nota.bom => '$toques toques, bem marcad${r ? 'a' : 'o'}',
        Nota.quase => 'um pouco ${acima ? 'acima' : 'abaixo'} do ideal',
        _ => 'longe dos ${r ? 'topos' : 'fundos'}',
      }}',
    );
  }

  /// Quantos topos ou fundos encostam na linha de tendência.
  int _toquesTendencia(LinhaAnalise l) {
    var n = 0, ultimo = -9;
    for (var i = max(0, min(l.i1, l.i2).floor()); i <= min(corte - 1, max(l.i1, l.i2).ceil()); i++) {
      final p = l.em(i);
      if (i - ultimo >= 3 && min((velas[i].h - p).abs(), (velas[i].l - p).abs()) <= tol * 0.8) {
        n++;
        ultimo = i;
      }
    }
    return n;
  }

  List<ItemCorrecao> corrigir(QuadroLinhas q, String escolha) {
    final t = q.de(TipoLinha.tendencia);
    final tt = t == null ? 0 : _toquesTendencia(t);
    return [
      _nivel(q.de(TipoLinha.resistencia), TipoLinha.resistencia),
      _nivel(q.de(TipoLinha.suporte), TipoLinha.suporte),
      if (t != null) (icone: Icons.show_chart_rounded, texto: tt >= 2 ? 'Tendência: encosta em $tt velas' : 'Tendência: quase não encosta nas velas', nota: tt >= 2 ? Nota.bom : Nota.quase),
      (icone: Icons.track_changes_rounded, texto: 'Você escolheu: ${rotulosDesfecho[escolha]}', nota: escolha == desfecho ? Nota.bom : Nota.ruim),
      if (escolha != desfecho) (icone: Icons.flag_rounded, texto: 'O que veio: ${rotulosDesfecho[desfecho]}', nota: Nota.info),
      (icone: Icons.bar_chart_rounded, texto: rompeu == null ? 'Volume: não houve rompimento' : 'Volume: ${volumeAlto ? 'subiu' : 'não subiu'} no rompimento', nota: Nota.info),
    ];
  }
}

/// Treino Gráfico: o jogador marca suporte e resistência num trecho antigo de gráfico real, escolhe o que vem depois e o app corrige.
/// O ativo é misterioso ou o que ele escolher. Não tem fim: sempre vem outro gráfico. Sem prêmio.
class TreinoGraficoTela extends StatefulWidget {
  const TreinoGraficoTela({super.key, required this.api});
  final Api api;

  @override
  State<TreinoGraficoTela> createState() => _TreinoGraficoTelaState();
}

class _TreinoGraficoTelaState extends State<TreinoGraficoTela> {
  List<Exercicio>? _ex;
  String? _erro;
  int _n = 0;
  QuadroLinhas _q = QuadroLinhas(umaPorTipo: true);
  TipoLinha? _ferramenta = TipoLinha.resistencia;
  String? _escolha;
  bool _corrigido = false, _buscando = false;
  AtivoMercado? _ativo; // nulo = misterioso
  final _vistos = <String>{}; // trechos que já apareceram
  int _linhasBoas = 0, _escolhasBoas = 0;
  final _rolagem = ScrollController();

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _q.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    setState(() {
      _erro = null;
      _ex = null;
      _n = _linhasBoas = _escolhasBoas = 0;
      _limpar();
    });
    final a = _ativo;
    try {
      final l = await _pedir();
      if (mounted && a == _ativo) setState(() => _ex = l);
    } catch (e) {
      if (mounted && a == _ativo) setState(() => _erro = e.toString());
    }
  }

  /// Mais gráficos, deixando de fora os que já apareceram (até acabarem os inéditos).
  Future<List<Exercicio>> _pedir() async {
    final a = _ativo, r = await widget.api.get('/treino/grafico${a == null ? '' : '?ativo=${Uri.encodeQueryComponent(a.caminho.replaceFirst('/mercado/', ''))}'}');
    final todos = [for (final m in (r['graficos'] as List).cast<Map>()) Exercicio(m)];
    if (todos.isEmpty) throw 'Não consegui os gráficos do treino agora.';
    String chave(Exercicio e) => [for (final v in e.velas.take(12)) v.c].join('|');
    final novos = [for (final e in todos) if (_vistos.add(chave(e))) e];
    return novos.isEmpty ? todos : novos;
  }

  Future<void> _trocar() async {
    final r = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: gFundo,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24)), side: BorderSide(color: gOuro, width: 1.5)),
      builder: (_) => _EscolhaAtivo(api: widget.api),
    );
    if (r == null || !mounted) return;
    _ativo = r is AtivoMercado ? r : null;
    _vistos.clear();
    _buscar();
  }

  void _limpar() {
    _q.dispose();
    _q = QuadroLinhas(umaPorTipo: true);
    _ferramenta = TipoLinha.resistencia;
    _escolha = null;
    _corrigido = false;
  }

  bool get _marcou => _q.de(TipoLinha.resistencia) != null && _q.de(TipoLinha.suporte) != null;

  void _conferir() {
    final e = _ex![_n];
    setState(() {
      _corrigido = true;
      _ferramenta = null;
      _linhasBoas += [TipoLinha.resistencia, TipoLinha.suporte].where((t) => e.notaNivel(_q.de(t)) == Nota.bom).length;
      if (_escolha == e.desfecho) _escolhasBoas++;
    });
    if (_rolagem.hasClients) _rolagem.jumpTo(0);
  }

  Future<void> _proximo() async {
    if (_buscando) return;
    if (_n + 1 >= _ex!.length) {
      setState(() => _buscando = true);
      try {
        final a = _ativo, mais = await _pedir();
        if (!mounted || a != _ativo) return;
        _ex!.addAll(mais);
      } catch (_) {
        if (mounted) avisar(context, 'Não consegui o próximo gráfico agora. Tente de novo.', tom: TomAviso.erro, embaixo: 130);
        return;
      } finally {
        if (mounted) setState(() => _buscando = false);
      }
    }
    setState(() {
      _n++;
      _limpar();
    });
    if (_rolagem.hasClients) _rolagem.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final m = Medida(context), ex = _ex;
    return Scaffold(
      backgroundColor: gFundo,
      body: Column(children: [
        TopoAnalise(
          titulo: 'TREINO GRÁFICO',
          icone: Icons.track_changes_rounded,
          direita: Container(
            padding: EdgeInsets.symmetric(horizontal: m(24), vertical: m(14)),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF1C3158), border: Border.all(color: const Color(0xFF3A5C94), width: 1.3)),
            child: Text('Gráfico ${_n + 1}', key: const Key('treino_numero'), style: m.tf(33, const Color(0xFFB9D0F2)).copyWith(fontWeight: FontWeight.w700)),
          ),
        ),
        Expanded(
          child: ex == null
              ? Center(
                  child: _erro == null
                      ? const CircularProgressIndicator(color: gOuro)
                      : Padding(
                          padding: EdgeInsets.all(m(60)),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(_erro!, textAlign: TextAlign.center, style: m.tf(36, Colors.white)),
                            TextButton(onPressed: _buscar, child: const Text('Tentar de novo', style: TextStyle(color: gOuro))),
                            TextButton(onPressed: _trocar, child: const Text('Escolher outro ativo', style: TextStyle(color: gOuro))),
                          ]),
                        ),
                )
              : LayoutBuilder(
                  builder: (_, c) => ListenableBuilder(
                    listenable: _q,
                    builder: (_, __) => ListView(
                      controller: _rolagem,
                      padding: EdgeInsets.fromLTRB(max(m(48), (c.maxWidth - 520) / 2 + m(48)), m(40), max(m(48), (c.maxWidth - 520) / 2 + m(48)), m(30)),
                      children: [_etapas(m), SizedBox(height: m(44)), ...(_corrigido ? _correcao(m, ex[_n], c.maxHeight / m.u) : _marcar(m, ex[_n], c.maxHeight / m.u))],
                    ),
                  ),
                ),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------- etapas
  Widget _etapas(Medida m) {
    final atual = _corrigido ? 2 : _marcou ? 1 : 0;
    const nomes = ['Marcar', 'Escolher', 'Correção'];
    Widget bola(int i) {
      final feita = i < atual, agora = i == atual;
      return Container(
        width: m(78),
        height: m(78),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: feita ? gVerde : agora ? null : const Color(0xFF1A2947),
          gradient: agora ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF7DC8E), Color(0xFFCB9C3C)]) : null,
          border: feita || agora ? null : Border.all(color: gBorda, width: 1.5),
          boxShadow: agora ? const [BoxShadow(color: Color(0x88E9BE62), blurRadius: 12)] : null,
        ),
        child: feita ? Icon(Icons.check_rounded, color: const Color(0xFF07231A), size: m(52)) : Text('${i + 1}', style: m.tf(40, agora ? const Color(0xFF4A350A) : const Color(0xFF4F6798)).copyWith(fontWeight: FontWeight.w800)),
      );
    }

    return Column(children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: m(126)),
        child: Row(children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) Expanded(child: Container(height: m(12), color: i <= atual ? gVerde : const Color(0xFF1F3158))),
            bola(i),
          ],
        ]),
      ),
      SizedBox(height: m(12)),
      Row(children: [
        for (final (i, n) in nomes.indexed)
          Expanded(
            child: Text(n, textAlign: TextAlign.center, style: m.tf(35, i < atual ? gVerde : i == atual ? gOuro : const Color(0xFF5C74A3)).copyWith(fontWeight: FontWeight.w700)),
          ),
      ]),
    ]);
  }

  // ---------------------------------------------------------------- 1 e 2: marcar e escolher
  List<Widget> _marcar(Medida m, Exercicio e, double altura) {
    final falta = !_marcou
        ? 'Falta marcar ${_q.de(TipoLinha.resistencia) == null ? 'a resistência' : 'o suporte'}.'
        : _escolha == null
            ? 'Agora escolha o que acontece depois.'
            : 'Trecho antigo de gráfico real. Conteúdo educativo.';
    return [
      PainelG(
        ouro: true,
        padding: EdgeInsets.symmetric(horizontal: m(44), vertical: m(30)),
        child: Row(children: [
          _ativo == null ? Icon(Icons.search_rounded, color: gOuro, size: m(100)) : DiscoAtivo(logo: _ativo!.logo, codigo: _ativo!.codigo, tam: m(110)),
          SizedBox(width: m(28)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_ativo?.codigo ?? 'Ativo misterioso', key: const Key('treino_ativo'), style: m.tt(48, Colors.white)),
              Text('Marque o suporte e a resistência deste gráfico.', style: m.tf(35, gTexto)),
            ]),
          ),
          SizedBox(width: m(20)),
          SizedBox(width: m(270), child: BotaoGrandeG(key: const Key('treino_trocar'), rotulo: 'ESCOLHER', azul: true, alto: 96, letra: 36, aoTocar: _trocar)),
        ]),
      ),
      SizedBox(height: m(38)),
      PainelG(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: m((altura - 1530).clamp(430, 700)),
            child: Stack(children: [
              Positioned.fill(
                child: GraficoAnalise(
                  key: ValueKey('t$_n'),
                  velas: e.velas.sublist(0, e.corte),
                  vagas: e.velas.length,
                  quadro: _q,
                  ferramenta: _ferramenta,
                  escala: false,
                  treino: MarcasTreino(corte: e.corte),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Row(children: [
                    Spacer(flex: e.corte),
                    Expanded(
                      flex: e.velas.length - e.corte,
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: const Color(0xFF0D1526), borderRadius: BorderRadius.horizontal(right: Radius.circular(m(20))), border: Border.all(color: gBorda, width: 1.3)),
                        child: CustomPaint(
                          painter: const _Listras(),
                          child: Center(
                            child: FittedBox(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.lock_rounded, color: const Color(0xFF7F97C4), size: m(86)),
                                Text('?', style: m.tt(120, const Color(0xFF7F97C4))),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
          SizedBox(height: m(36)),
          Row(children: [
            Icon(Icons.design_services_rounded, color: gTexto, size: m(46)),
            SizedBox(width: m(12)),
            Text('DESENHAR', style: m.tt(38, gTexto)),
          ]),
          SizedBox(height: m(16)),
          Row(children: [
            for (final t in TipoLinha.values) ...[
              Expanded(child: BotaoFerramenta(key: Key('treino_${t.name}'), rotulo: t.rotulo, tipo: t, alto: 150, ligado: _ferramenta == t, aoTocar: () => setState(() => _ferramenta = t))),
              SizedBox(width: m(26)),
            ],
            Expanded(child: BotaoFerramenta(key: const Key('treino_desfazer'), rotulo: 'Desfazer', icone: Icons.undo_rounded, alto: 150, aoTocar: _q.podeDesfazer ? _q.desfazer : null)),
          ]),
        ]),
      ),
      SizedBox(height: m(38)),
      PainelG(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('O QUE ACONTECE DEPOIS?', style: m.tt(38, gTexto)),
          SizedBox(height: m(20)),
          Row(children: [
            for (final (i, id) in rotulosDesfecho.keys.indexed) ...[
              if (i > 0) SizedBox(width: m(26)),
              Expanded(
                child: BotaoFerramenta(
                  key: Key('treino_$id'),
                  rotulo: rotulosDesfecho[id]!,
                  alto: 170,
                  ligado: _escolha == id,
                  desenho: CustomPaint(size: Size(m(104), m(70)), painter: _Desfecho(id, _escolha == id ? gOuro : gTexto)),
                  aoTocar: () => setState(() => _escolha = id),
                ),
              ),
            ],
          ]),
        ]),
      ),
      SizedBox(height: m(44)),
      BotaoGrandeG(key: const Key('treino_conferir'), rotulo: 'CONFERIR ANÁLISE', alto: 112, letra: 46, aoTocar: _marcou && _escolha != null ? _conferir : null),
      SizedBox(height: m(32)),
      Text(falta, key: const Key('treino_dica'), textAlign: TextAlign.center, style: m.tf(29, _marcou && _escolha != null ? gTexto : gOuro)),
    ];
  }

  // ---------------------------------------------------------------- 3: correção
  List<Widget> _correcao(Medida m, Exercicio e, double altura) {
    final itens = e.corrigir(_q, _escolha!);
    Widget selo(Nota n) => switch (n) {
          Nota.bom => Icon(Icons.check_rounded, color: gVerde, size: m(50)),
          Nota.quase => Icon(Icons.warning_rounded, color: const Color(0xFFF2B335), size: m(46)),
          Nota.ruim => Icon(Icons.close_rounded, color: gVermelho, size: m(50)),
          Nota.info => Icon(Icons.info_rounded, color: const Color(0xFF6E9BD6), size: m(44)),
        };
    return [
      PainelG(
        padding: EdgeInsets.all(m(30)),
        child: SizedBox(
          height: m((altura - 1290).clamp(520, 820)),
          child: Stack(children: [
            Positioned.fill(
              child: GraficoAnalise(
                key: ValueKey('c$_n'),
                velas: e.velas,
                quadro: _q,
                escala: false,
                treino: MarcasTreino(
                  corte: e.corte,
                  revelado: true,
                  toquesRes: e.toquesRes,
                  toquesSup: e.toquesSup,
                  nivelRes: e.res,
                  nivelSup: e.sup,
                  idealRes: e.notaNivel(_q.de(TipoLinha.resistencia)) != Nota.bom,
                  idealSup: e.notaNivel(_q.de(TipoLinha.suporte)) != Nota.bom,
                  rompeu: e.rompeu,
                ),
              ),
            ),
            Positioned(
              right: m(6),
              top: 0,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: m(16), vertical: m(8)),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(12)), color: const Color(0xEE1B2C4E), border: Border.all(color: const Color(0xFF3A5C94))),
                child: Text(e.quando == null || _ativo == null ? 'O que aconteceu' : '${_ativo!.codigo} · ${e.quando!.substring(5, 7)}/${e.quando!.substring(0, 4)}', key: const Key('treino_quando'), style: m.tf(28, const Color(0xFFB9CBEA))),
              ),
            ),
          ]),
        ),
      ),
      SizedBox(height: m(38)),
      PainelG(
        key: const Key('treino_correcao'),
        ouro: true,
        cor: const Color(0xFF2E2A26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.verified_rounded, color: gOuro, size: m(54)),
            SizedBox(width: m(16)),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('CORREÇÃO DA SUA ANÁLISE', style: m.tt(39, Colors.white)))),
          ]),
          for (final (i, x) in itens.indexed)
            Container(
              padding: EdgeInsets.symmetric(vertical: m(13)),
              decoration: i == 0 ? null : const BoxDecoration(border: Border(top: BorderSide(color: Color(0x33FFFFFF)))),
              child: Row(children: [
                Icon(x.icone, color: const Color(0xFFC9A35A), size: m(44)),
                SizedBox(width: m(20)),
                Expanded(child: Text(x.texto, style: m.tf(36, Colors.white))),
                selo(x.nota),
              ]),
            ),
        ]),
      ),
      SizedBox(height: m(38)),
      PainelG(
        child: Row(children: [
          Icon(Icons.lightbulb_rounded, color: const Color(0xFFF5C44E), size: m(88)),
          SizedBox(width: m(30)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('POR QUE ACONTECEU?', style: m.tt(38, const Color(0xFFA9C4EE))),
              SizedBox(height: m(6)),
              Text(e.porque, style: m.tf(33, gTexto)),
            ]),
          ),
        ]),
      ),
      SizedBox(height: m(38)),
      _andamento(m),
      SizedBox(height: m(42)),
      Row(children: [
        Expanded(
          child: BotaoGrandeG(
            key: const Key('treino_licao'),
            rotulo: 'VER LIÇÃO',
            icone: Icons.menu_book_rounded,
            azul: true,
            alto: 108,
            letra: 40,
            aoTocar: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => LicaoTela(api: widget.api, licao: 'lt_suporte'))),
          ),
        ),
        SizedBox(width: m(36)),
        Expanded(child: BotaoGrandeG(key: const Key('treino_proximo'), rotulo: _buscando ? 'BUSCANDO...' : 'PRÓXIMO GRÁFICO', alto: 108, letra: 40, aoTocar: _buscando ? null : _proximo)),
      ]),
      SizedBox(height: m(32)),
      Text('O passado não garante o futuro. Conteúdo educativo.', textAlign: TextAlign.center, style: m.tf(29, gTexto)),
    ];
  }

  /// Como a pessoa está indo desde que abriu o treino (ele não tem fim).
  Widget _andamento(Medida m) {
    Widget um(String t, int bons, int de) => Expanded(
          child: Column(children: [
            Text('$bons de $de', style: m.tt(52, gOuro)),
            Text(t, textAlign: TextAlign.center, style: m.tf(31, gTexto)),
          ]),
        );
    return PainelG(key: const Key('treino_andamento'), child: Row(children: [um('Linhas bem marcadas', _linhasBoas, (_n + 1) * 2), um('Escolhas certas', _escolhasBoas, _n + 1)]));
  }
}

/// Escolha do ativo do treino: o misterioso, os mais procurados ou qualquer um pela busca. Devolve o ativo, `false` (misterioso) ou nulo (fechou).
class _EscolhaAtivo extends StatefulWidget {
  const _EscolhaAtivo({required this.api});
  final Api api;
  @override
  State<_EscolhaAtivo> createState() => _EscolhaAtivoState();
}

class _EscolhaAtivoState extends State<_EscolhaAtivo> {
  static const _procurados = ['PETR4', 'VALE3', 'ITUB4', 'BBAS3', 'WEGE3', 'BOVA11', 'HGLG11', 'BTC', 'ETH', 'SOL'];
  final _texto = TextEditingController();
  Timer? _espera;
  List<AtivoMercado>? _achados;
  bool _ocupado = false;

  @override
  void dispose() {
    _espera?.cancel();
    _texto.dispose();
    super.dispose();
  }

  void _digitou(String t) {
    _espera?.cancel();
    if (t.trim().length < 2) return setState(() => _achados = null);
    _espera = Timer(const Duration(milliseconds: 350), () async {
      List<AtivoMercado> r;
      try {
        r = await AtivoMercado.buscar(widget.api, t);
      } catch (_) {
        r = const [];
      }
      if (mounted && _texto.text == t) setState(() => _achados = r);
    });
  }

  Future<void> _codigo(String c) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    AtivoMercado? a;
    try {
      a = await AtivoMercado.doCodigo(widget.api, c);
    } catch (_) {}
    if (!mounted) return;
    if (a != null) return Navigator.pop(context, a);
    setState(() => _ocupado = false);
    avisar(context, 'Não consegui abrir esse ativo agora. Tente de novo.', tom: TomAviso.erro);
  }

  @override
  Widget build(BuildContext context) {
    final m = Medida(context), a = _achados;
    return Padding(
      padding: EdgeInsets.fromLTRB(m(48), m(40), m(48), m(40) + max(MediaQuery.viewInsetsOf(context).bottom, MediaQuery.paddingOf(context).bottom)),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ESCOLHA O ATIVO', textAlign: TextAlign.center, style: m.tt(54, gOuro)),
          SizedBox(height: m(30)),
          TextField(
            key: const Key('treino_busca'),
            controller: _texto,
            onChanged: _digitou,
            cursorColor: gOuro,
            style: m.tf(42, Colors.white),
            decoration: InputDecoration(
              hintText: tr('Nome ou código'),
              hintStyle: m.tf(42, const Color(0xFF7F97C4)),
              prefixIcon: Icon(Icons.search_rounded, color: gOuro, size: m(62)),
              filled: true,
              fillColor: const Color(0xFF0D1526),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(m(30)), borderSide: const BorderSide(color: gBorda)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(m(30)), borderSide: const BorderSide(color: gOuro, width: 1.5)),
            ),
          ),
          SizedBox(height: m(34)),
          if (a == null) ...[
            Wrap(spacing: m(24), runSpacing: m(24), alignment: WrapAlignment.center, children: [
              for (final c in _procurados)
                GestureDetector(
                  key: Key('treino_ativo_$c'),
                  onTap: () => _codigo(c),
                  child: Container(
                    width: m(236),
                    height: m(100),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(28)), color: const Color(0xFF1C3158), border: Border.all(color: const Color(0xFF3A5C94), width: 1.3)),
                    child: Text(c, style: m.tt(42, Colors.white)),
                  ),
                ),
            ]),
            SizedBox(height: m(40)),
            BotaoGrandeG(key: const Key('treino_misterioso'), rotulo: 'ATIVO MISTERIOSO', icone: Icons.search_rounded, azul: true, alto: 112, letra: 44, aoTocar: () => Navigator.pop(context, false)),
          ] else if (a.isEmpty)
            Padding(padding: EdgeInsets.symmetric(vertical: m(60)), child: Text('Não achei esse ativo no jogo.', textAlign: TextAlign.center, style: m.tf(38, gTexto)))
          else
            for (final x in a.take(7))
              InkWell(
                key: Key('treino_achado_${x.codigo}'),
                onTap: () => Navigator.pop(context, x),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: m(16)),
                  child: Row(children: [
                    DiscoAtivo(logo: x.logo, codigo: x.codigo, tam: m(96)),
                    SizedBox(width: m(28)),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.codigo, style: m.tt(42, Colors.white)),
                        Text(x.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: m.tf(33, gTexto)),
                      ]),
                    ),
                    Text(x.rotuloTipo, style: m.tf(33, gTexto)),
                  ]),
                ),
              ),
        ]),
      ),
    );
  }
}

class _Listras extends CustomPainter {
  const _Listras();
  @override
  void paint(Canvas c, Size z) {
    final p = Paint()..color = const Color(0xFF16213A)..strokeWidth = 9;
    for (var x = -z.height; x < z.width; x += 24) {
      c.drawLine(Offset(x, z.height), Offset(x + z.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Listras o) => false;
}

/// Desenho simples de cada opção: rompe para cima, fica entre as linhas, rompe para baixo.
class _Desfecho extends CustomPainter {
  const _Desfecho(this.id, this.cor);
  final String id;
  final Color cor;
  @override
  void paint(Canvas c, Size z) {
    final p = Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = z.height * .075..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    Offset o(double x, double y) => Offset(z.width * x, z.height * (id == 'baixo' ? 1 - y : y));
    if (id == 'lado') {
      c.drawLine(o(0, .08), o(1, .08), p);
      c.drawLine(o(0, .92), o(1, .92), p);
      final q = Path()..moveTo(o(.05, .72).dx, o(.05, .72).dy);
      for (var k = 0; k <= 60; k++) {
        final x = .05 + .9 * k / 60, a = o(x, .5 + .22 * cos(k / 60 * 3 * 2 * pi));
        q.lineTo(a.dx, a.dy);
      }
      c.drawPath(q, p);
      return;
    }
    c.drawLine(o(0, .52), o(.32, .52), p);
    c.drawLine(o(.7, .52), o(1, .52), p);
    final q = Path();
    for (final (i, (x, y)) in const [(.05, .95), (.3, .5), (.45, .68), (.9, .06)].indexed) {
      i == 0 ? q.moveTo(o(x, y).dx, o(x, y).dy) : q.lineTo(o(x, y).dx, o(x, y).dy);
    }
    q
      ..moveTo(o(.66, .06).dx, o(.66, .06).dy)
      ..lineTo(o(.9, .06).dx, o(.9, .06).dy)
      ..lineTo(o(.9, .4).dx, o(.9, .4).dy);
    c.drawPath(q, p);
  }

  @override
  bool shouldRepaint(_Desfecho o) => o.cor != cor || o.id != id;
}
