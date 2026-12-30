import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;

import 'idioma/pecas.dart';

import 'personagem/aro_vip.dart';
import 'grafico/modelo.dart' show Vela;
import 'pecas_ouro.dart';
import 'perfil.dart' show imagemAvatar;
import 'perfil_pecas.dart' show rubik;
import 'replay_video.dart';
import 'som.dart';
import 'visual_batalha.dart';
import 'toque.dart';

/// Uma entrada ou saída no replay (de você ou de um adversário).
class EventoReplay {
  const EventoReplay({required this.indice, required this.preco, required this.quem, required this.entrada, required this.alta, this.pct, this.eu = false});
  final int indice;
  final double preco;
  final String quem;
  final bool entrada, alta, eu;
  final double? pct;

  String get texto {
    final p = preco.toStringAsFixed(2).replaceAll('.', ',');
    if (entrada) return '$quem ${alta ? 'comprou' : 'vendeu'} a $p';
    final r = pct == null ? '' : ' (${pct! >= 0 ? '+' : ''}${pct!.toStringAsFixed(2).replaceAll('.', ',')}%)';
    return '$quem saiu a $p$r';
  }
}

/// Monta os eventos do replay com o que a mesa já tinha no fim da partida: as suas operações (`mesa.operacoes`)
/// e as entradas e saídas dos adversários (`adversarios[].ops`). Os índices são das velas de `candles`.
List<EventoReplay> eventosDoReplay(Map tela, {String eu = 'Você'}) {
  final ev = <EventoReplay>[];
  void add(Map o, String quem, bool eu) {
    final alta = '${o['direcao']}' != 'baixa';
    final ie = (o['indice_entrada'] as num?)?.toInt(), pe = (o['preco_entrada'] as num?)?.toDouble();
    if (ie != null && pe != null) ev.add(EventoReplay(indice: ie, preco: pe, quem: quem, entrada: true, alta: alta, eu: eu));
    final isd = (o['indice_saida'] as num?)?.toInt(), ps = (o['preco_saida'] as num?)?.toDouble();
    // o retorno vem do servidor; se ainda não veio (a última tela pode ser de antes do fim), sai dos preços de entrada e saída
    final pct = (o['pct'] as num?)?.toDouble() ?? (pe == null || pe == 0 || ps == null ? null : (alta ? 1 : -1) * (ps / pe - 1) * 100);
    if (isd != null && ps != null) ev.add(EventoReplay(indice: isd, preco: ps, quem: quem, entrada: false, alta: alta, pct: pct, eu: eu));
  }
  for (final o in ((tela['mesa'] as Map?)?['operacoes'] as List?) ?? const []) {
    if (o is Map) add(o, eu, true);
  }
  for (final a in (tela['adversarios'] as List?) ?? const []) {
    if (a is! Map) continue;
    final nome = '${a['rotulo'] ?? 'Adversário'}';
    for (final o in (a['ops'] as List?) ?? const []) {
      if (o is Map) add(o, nome, false);
    }
  }
  ev.sort((a, b) => a.indice != b.indice ? a.indice.compareTo(b.indice) : (a.entrada ? 1 : 0).compareTo(b.entrada ? 1 : 0));
  return ev;
}

/// [noCla]: manda este duelo, que é meu, no chat do clã. [dono]: o replay é de outra pessoa (o nome dela no lugar de "Você", sem compartilhar).
/// Quem aparece no replay: o rosto (e o nome, quando se sabe) de cada adversário, na ordem de `tela['adversarios']`.
Future<void> abrirReplay(BuildContext context, Map tela, {String titulo = '', String estado = '', Object? eu, List<Map> pessoas = const [], Future<void> Function()? noCla, String? dono}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => ReplayTela(tela: tela, titulo: titulo, estado: estado, eu: eu, pessoas: pessoas, noCla: noCla, dono: dono)));

/// Cor de cada jogador: aro claro, aro escuro e fundo do rosto.
const _azul = (Color(0xFF5DB4EC), Color(0xFF2969B4), Color(0xFF1E52A2)), _laranja = (Color(0xFFFCA35D), Color(0xFFC2552C), Color(0xFFC25A28));
const _outros = [_laranja, (Color(0xFFC79BFF), Color(0xFF7343C4), Color(0xFF5B38A8)), (Color(0xFFFF9CC4), Color(0xFFC23F78), Color(0xFFA83768))];
const _verde = Color(0xFF45C07C), _vermelho = Color(0xFFEF5350), _velaAlta = Color(0xFF45B786), _velaBaixa = Color(0xFFEA4F4D);

String _pct(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2).replaceAll('.', ',')}%';

/// Replay da partida: o gráfico anda barra a barra, do começo ao fim, com as suas entradas e saídas e as do adversário
/// aparecendo na hora em que aconteceram. Dá para pausar, mudar a velocidade e arrastar a barra do tempo.
class ReplayTela extends StatefulWidget {
  const ReplayTela({super.key, required this.tela, this.titulo = '', this.estado = '', this.eu, this.pessoas = const [], this.noCla, this.dono});
  final Map tela;
  final Future<void> Function()? noCla;
  final String? dono;

  /// O ativo da partida e o resultado (vitoria, empate ou derrota; vazio quando não se sabe).
  final String titulo, estado;
  final Object? eu;
  final List<Map> pessoas;

  @override
  State<ReplayTela> createState() => _ReplayTelaState();
}

class _ReplayTelaState extends State<ReplayTela> with SingleTickerProviderStateMixin {
  /// Perto de 30 segundos para uma partida inteira: dá para acompanhar cada barra e cada operação.
  static const _msPorVela = 800;
  late final DadosReplay _d = DadosReplay(widget.tela, eu: widget.eu, pessoas: widget.pessoas, dono: widget.dono);
  List<Vela> get _velas => _d.velas;
  List<EventoReplay> get _ev => _d.ev;
  int get _ini => _d.ini;
  late final AnimationController _a = AnimationController(vsync: this, duration: Duration(milliseconds: max(1, (_velas.length - _ini) * _msPorVela)));
  int _vel = 1;
  int _ultimo = -1;                                        // última vela já "tocada" (sons dos eventos)

  double get _pos => _d.pos(_a.value);
  int get _k => _pos.floor();

  @override
  void initState() {
    super.initState();
    _ultimo = _ini - 1;
    _a.addListener(_passo);
    _a.addStatusListener((_) => setState(() {}));           // chegou ao fim: o botão vira "ver de novo"
    if (_velas.isNotEmpty) _a.forward();
  }

  void _passo() {
    final k = _k;
    if (k > _ultimo) {
      for (final e in _ev.where((e) => e.indice > _ultimo && e.indice <= k)) {
        Som.tocar(e.entrada ? 'ordem_entrada' : ((e.pct ?? 0) >= 0 ? 'op_lucro' : 'op_prejuizo'));
      }
    }
    _ultimo = k;                                           // voltou na barra: os eventos tocam de novo quando passar por eles
    setState(() {});
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _playPause() {
    if (_a.isAnimating) {
      _a.stop();
    } else {
      if (_a.value >= 1) {
        _a.value = 0;
        _ultimo = _ini - 1;
      }
      _a.forward();
    }
    setState(() {});
  }

  void _trocarVelocidade() {
    _vel = _vel == 4 ? 1 : _vel * 2;
    final rodando = _a.isAnimating;
    _a.duration = Duration(milliseconds: max(1, (_velas.length - _ini) * _msPorVela ~/ _vel));
    if (rodando) _a.forward();
    setState(() {});
  }

  void _compartilhar() {
    _a.stop();
    abrirVideoReplay(context, _d, titulo: widget.titulo, estado: widget.estado, noCla: widget.noCla);
    setState(() {});
  }

  void _irPara(double v) {
    _a.stop();
    _a.value = v.clamp(0, 1).toDouble();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: fundoNoite,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth), topo = MediaQuery.paddingOf(context).top, pe = MediaQuery.paddingOf(context).bottom;
            // o gráfico fica com quase tudo: cabeçalho, placar e botões só ocupam o que precisam
            final cabeca = 236 * u + topo, rodape = 337 * u + pe, resto = z.maxHeight - cabeca - rodape - (CenaReplay.altPlacar + 26 * 3 + 16) * u;
            final meio = Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(40 * u, 26 * u, 40 * u, 26 * u),
                child: SizedBox(
                  width: 1369 * u,
                  child: CenaReplay(_d, _pos, u: u, altGrafico: max(resto, 700 * u)),
                ),
              ),
            );
            return Column(children: [
              _topo(u, cabeca),
              Expanded(child: resto >= 700 * u ? meio : SingleChildScrollView(child: meio)), // tela baixa (celular deitado): o meio rola
              _rodape(u, pe),
            ]);
          }),
        ),
      );

  Widget _topo(double u, double alt) => Column(children: [
        Container(
          height: alt - 6 * u,
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF193876), Color(0xFF214A8B)])),
          child: Center(
            child: SizedBox(
              width: 1449 * u,
              child: Stack(children: [
                Positioned(left: 50 * u, bottom: 42 * u, child: VoltarOuro(u: u, tam: 126)),
                Positioned(left: 562 * u, bottom: 98 * u, child: Semantics(label: 'Replay', header: true, child: Image.asset('assets/replay/titulo.webp', width: 325 * u, filterQuality: FilterQuality.medium))),
                Positioned(left: 230 * u, right: 230 * u, bottom: 18 * u, child: Center(child: Text(widget.titulo.isEmpty ? 'Sua partida' : widget.titulo, maxLines: 1, style: rubik(56 * u, p: FontWeight.w500)))),
              ]),
            ),
          ),
        ),
        Container(height: 4 * u, color: const Color(0xFF3B5C9D)),
        Container(height: 2 * u, color: const Color(0xFF2C4673)),
        LinhaLuz(u: u, alt: 16),
      ]);

  // ------------------------------------------------------------------ rodapé

  Widget _rodape(double u, double pe) => Column(mainAxisSize: MainAxisSize.min, children: [
        LinhaLuz(u: u, alt: 16),
        Container(height: 4 * u, color: const Color(0xFF384F72)),
        Container(height: 5 * u, color: const Color(0xFF3A5D9C)),
        Container(
          height: 312 * u + pe,
          padding: EdgeInsets.only(bottom: pe),
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF224B8B), Color(0xFF1C3975)])),
          child: Center(
            child: SizedBox(
              width: 1449 * u,
              child: Stack(children: [
                Positioned(left: 40 * u, top: 8 * u, child: _barraTempo(u)),
                Positioned(
                  left: 638 * u,
                  top: 118 * u,
                  child: Semantics(
                    button: true,
                    label: _a.isAnimating ? 'Pausar' : (_a.value >= 1 ? 'Ver de novo' : 'Continuar'),
                    child: Toque(
                      key: const Key('replay_play'),
                      onTap: _velas.isEmpty ? null : _playPause,
                      child: DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x80040A14), blurRadius: 14 * u, offset: Offset(0, 8 * u))]),
                        child: Stack(alignment: Alignment.center, children: [
                          Image.asset('assets/replay/disco.webp', width: 174 * u, filterQuality: FilterQuality.medium),
                          CustomPaint(size: Size.square(60 * u), painter: _PintorPlay(_a.isAnimating ? 0 : (_a.value >= 1 ? 2 : 1), u)),
                        ]),
                      ),
                    ),
                  ),
                ),
                if (_velas.isNotEmpty && widget.dono == null)
                  Positioned(
                    left: 73 * u,
                    top: 138 * u,
                    child: Semantics(
                      button: true,
                      label: 'Compartilhar o replay',
                      child: Toque(
                        key: const Key('replay_compartilhar'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _compartilhar,
                        child: DiscoOuro(u: u, tam: 134, child: CustomPaint(painter: PintorCompartilhar(u))),
                      ),
                    ),
                  ),
                Positioned(left: 1190 * u, top: 149 * u, child: BotaoOuro('${_vel}x', key: const Key('replay_vel'), u: u, larg: 186, alt: 112, tam: 61, azul: true, aoTocar: _trocarVelocidade)),
              ]),
            ),
          ),
        ),
      ]);

  String _porcento(double mais) => '${((_a.value + mais).clamp(0, 1) * 100).round()}%';

  Widget _barraTempo(double u) => Semantics(
        slider: true,
        label: 'Tempo da partida',
        value: _porcento(0),
        increasedValue: _porcento(.1),
        decreasedValue: _porcento(-.1),
        onIncrease: () => _irPara(_a.value + .1),
        onDecrease: () => _irPara(_a.value - .1),
        child: GestureDetector(
          key: const Key('replay_barra'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _irPara((d.localPosition.dx - 36 * u) / (1300 * u)),
          onHorizontalDragUpdate: (d) => _irPara((d.localPosition.dx - 36 * u) / (1300 * u)),
          child: CustomPaint(
            size: Size(1372 * u, 110 * u),
            painter: _PintorTempo(u, _a.value, [for (final e in [..._ev.where((e) => !e.eu), ..._ev.where((e) => e.eu)]) if (e.indice >= _ini) (((e.indice - _ini) / max(1, _velas.length - 1 - _ini)).clamp(0, 1).toDouble(), _d.cor(e))]),
          ),
        ),
      );
}

/// O que o replay mostra: as velas, as entradas e saídas e quem jogou.
class DadosReplay {
  DadosReplay(this.tela, {this.eu, this.pessoas = const [], this.dono});
  final Map tela;
  final Object? eu;

  /// De quem é o replay, quando não é meu.
  final String? dono;
  final List<Map> pessoas;
  late final List<Vela> velas = [for (final c in (tela['candles'] as List? ?? const [])) if (c is Map) Vela.de(c)];
  late final int ini = (velas.length - ((tela['revelados'] as num?)?.toInt() ?? velas.length)).clamp(0, max(0, velas.length - 1));
  late final List<EventoReplay> ev = eventosDoReplay(tela, eu: dono ?? 'Você');
  late final List<String> advs = [for (final a in ((tela['adversarios'] as List?) ?? const []).whereType<Map>()) '${a['rotulo'] ?? 'Adversário'}'];

  /// Onde o replay está (v de 0 a 1): a parte inteira é a última vela pronta, e o resto é quanto a próxima já cresceu.
  double pos(double v) => ini + max(0, velas.length - 1 - ini) * v;

  /// O placar com que a partida terminou, já com a Reta Final 2x: `tela['finais']` = [{voce, rotulo, pct_total}]. Nulo nas partidas antigas.
  double? _final(bool eu, String? quem) {
    final l = ((tela['finais'] as List?) ?? const []).whereType<Map>().where((x) => (x['voce'] == true) == eu && x['pct_total'] is num).toList();
    final x = eu || advs.length == 1 ? l.firstOrNull : l.where((x) => '${x['rotulo']}' == quem).firstOrNull;
    return (x?['pct_total'] as num?)?.toDouble();
  }

  /// Resultado de quem já saiu até a vela k (soma das operações encerradas). Na última vela, é a mesma % da tela de resultado.
  double placar(int k, bool eu, String? quem) => (k >= velas.length - 1 ? _final(eu, quem) : null) ??
      ev.where((e) => !e.entrada && e.indice <= k && e.eu == eu && (quem == null || e.quem == quem)).fold(0.0, (a, e) => a + (e.pct ?? 0));

  Map? pessoa(int i) => i >= 0 && i < pessoas.length ? pessoas[i] : null;
  (Color, Color, Color) cor(EventoReplay e) => e.eu ? _azul : _outros[max(0, advs.indexOf(e.quem)) % _outros.length];
  Object? foto(EventoReplay e) => e.eu ? eu : pessoa(advs.indexOf(e.quem))?['avatar_img'];
}

/// O placar e o gráfico do replay parados em [pos]. A tela e o vídeo de compartilhar usam a mesma cena.
class CenaReplay extends StatelessWidget {
  const CenaReplay(this.d, this.pos, {super.key, required this.u, required this.altGrafico, this.anonimo = false});
  final DadosReplay d;
  final double pos, u, altGrafico;

  /// Para as redes: "Eu" e "Rival", sem o nome de ninguém.
  final bool anonimo;

  /// Altura do placar, em pontos da arte.
  static const altPlacar = 208.0;
  int get _k => pos.floor();
  String _nome(int i) => anonimo ? (d.advs.length == 1 ? 'Rival' : 'Rival ${i + 1}') : '${d.pessoa(i)?['nome'] ?? d.advs[i]}';

  @override
  Widget build(BuildContext context) => Column(children: [
        _cartaz(u),
        SizedBox(height: 26 * u),
        SizedBox(
          height: altGrafico,
          child: PainelOuro(
            u: u,
            cores: const [Color(0xFF1D4887), Color(0xFF1D4183), Color(0xFF203A75)],
            child: ValueListenableBuilder(
              valueListenable: visualBatalha, // cada um vê o replay com o fundo e as cores de candle que está usando
              builder: (_, vis, __) {
                final g = SizedBox.expand(child: d.velas.isEmpty ? Center(child: Text('Sem gráfico desta partida.', style: rubik(46 * u, cor: cinzaLetra))) : _grafico(u, vis));
                if (vis.fundo == null) return g;
                return Stack(children: [
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.all(6 * u),
                      child: ClipRRect(borderRadius: BorderRadius.circular(34 * u), child: DecoratedBox(key: const Key('replay_fundo'), decoration: vis.fundo!)),
                    ),
                  ),
                  g,
                ]);
              },
            ),
          ),
        ),
      ]);

  // ------------------------------------------------------------------ placar

  Widget _cartaz(double u) {
    final um = d.advs.length == 1;
    return PainelOuro(
      u: u,
      alt: altPlacar * u,
      cores: const [Color(0xFF1C4889), Color(0xFF1F3974)],
      child: Stack(children: [
        Positioned(left: 34 * u, top: 27 * u, child: _Rosto(d.eu, _azul, u: u, tam: 154)),
        Positioned(key: const Key('replay_eu'), left: 214 * u, top: 32 * u, child: _quem(anonimo ? 'Eu' : d.dono ?? 'Você', d.placar(_k, true, null), u, CrossAxisAlignment.start)),
        if (d.advs.isNotEmpty) Positioned(left: (um ? 641 : 545) * u, top: 61 * u, child: Image.asset('assets/replay/xis.webp', width: 86 * u, filterQuality: FilterQuality.medium)),
        if (um) ...[
          Positioned(right: 34 * u, top: 27 * u, child: _Rosto(d.pessoa(0)?['avatar_img'], _laranja, u: u, tam: 154)),
          Positioned(key: Key('replay_adv_${d.advs[0]}'), right: 214 * u, top: 32 * u, child: _quem(_nome(0), d.placar(_k, false, d.advs[0]), u, CrossAxisAlignment.end)),
        ] else if (d.advs.isNotEmpty)
          Positioned(
            left: 690 * u,
            right: 44 * u,
            top: 12 * u,
            bottom: 12 * u,
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final (i, q) in d.advs.indexed)
                Row(key: Key('replay_adv_$q'), children: [
                  _Rosto(d.pessoa(i)?['avatar_img'], _outros[i % _outros.length], u: u, tam: 54),
                  SizedBox(width: 20 * u),
                  Expanded(child: Text(_nome(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(36 * u, p: FontWeight.w500))),
                  _valor(d.placar(_k, false, q), 38 * u),
                ]),
            ]),
          ),
      ]),
    );
  }

  Widget _valor(double v, double tam) => Text(_pct(v), maxLines: 1, style: rubik(tam, p: FontWeight.w500, cor: v == 0 ? const Color(0xFFC3D0DC) : (v > 0 ? _verde : _vermelho)));

  Widget _quem(String nome, double v, double u, CrossAxisAlignment lado) => SizedBox(
        width: 400 * u,
        child: Column(crossAxisAlignment: lado, children: [
          SizedBox(height: 62 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: rubik(50 * u, p: FontWeight.w500)))),
          SizedBox(height: 82 * u, child: FittedBox(fit: BoxFit.scaleDown, child: _valor(v, 70 * u))),
        ]),
      );

  // ------------------------------------------------------------------ gráfico

  Widget _grafico(double u, VisualBatalha vis) => LayoutBuilder(
        key: const Key('replay_grafico'),
        builder: (context, z) {
          final e = _Escala(d.velas, d.ini, z.biggest, u);
          return Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _PintorReplay(e, pos, d.ev, vis))),
            ..._marcas(e, u),
          ]);
        },
      );

  /// Os rostos nas entradas e saídas. As suas têm prioridade; depois, as mais novas. Quando dois caem no mesmo lugar, o outro sobe (ou desce)
  /// preso por um fio ao seu preço; só sem espaço nenhum ele vira uma bolinha.
  List<Widget> _marcas(_Escala e, double u) {
    final ocupado = <Rect>[], etiquetas = <Widget>[], out = <Widget>[], fios = <Widget>[];
    final visiveis = [for (final ev in d.ev.reversed) if (ev.indice <= _k && ev.indice < d.velas.length) ev];
    // primeiro o lugar de cada rosto, para nenhuma etiqueta cobrir um deles
    final lugares = <EventoReplay, Offset>{};
    for (final ev in [...visiveis.where((x) => x.eu), ...visiveis.where((x) => !x.eu)]) {
      final ponta = e.ponta(ev), baixo = e.embaixo(ev);
      for (final dist in const [64.0, 158.0, 252.0, 346.0]) {
        final centro = ponta.translate(0, (baixo ? dist : -dist) * u), circulo = Rect.fromCircle(center: centro, radius: 46 * u);
        if (dist > 64 && (circulo.top < 8 * u || circulo.bottom > e.s.height - 8 * u)) break;
        if (ocupado.any((r) => r.overlaps(circulo.deflate(8 * u)))) continue;
        ocupado.add(circulo);
        lugares[ev] = centro;
        if (dist > 64) {
          fios.add(Positioned(left: ponta.dx - 2 * u, top: min(ponta.dy, centro.dy), width: 4 * u, height: (centro.dy - ponta.dy).abs(), child: ColoredBox(color: d.cor(ev).$1)));
        }
        break;
      }
    }
    for (final ev in [...visiveis.where((x) => x.eu), ...visiveis.where((x) => !x.eu)]) {
      final cor = d.cor(ev), ponta = e.ponta(ev), baixo = e.embaixo(ev), centro = lugares[ev];
      if (centro == null) {
        out.add(Positioned(left: ponta.dx - 11 * u, top: ponta.dy - 11 * u, child: Semantics(label: ev.texto, child: Container(width: 22 * u, height: 22 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: cor.$1, border: Border.all(color: const Color(0xFF1B3974), width: 3 * u))))));
        continue;
      }
      final circulo = Rect.fromCircle(center: centro, radius: 46 * u);
      final larg = (ev.entrada ? 262.0 : ev.pct == null ? 222.0 : 304.0 + (_pct(ev.pct!).length - 6) * 20) * u;
      Rect caixa(bool direita) => Rect.fromLTWH(direita ? centro.dx : centro.dx - larg, centro.dy - 32 * u, larg, 64 * u);
      final lado = [ev.entrada, !ev.entrada].where((d) => caixa(d).left >= 10 * u && caixa(d).right <= e.direita + 6 * u && !ocupado.where((r) => r != circulo).any((r) => r.overlaps(caixa(d)))).firstOrNull;
      if (lado != null) {
        final r = caixa(lado);
        ocupado.add(r);
        etiquetas.add(Positioned.fromRect(
          rect: r,
          child: Container(
            key: Key('replay_marca_${ev.eu ? 'eu' : ev.quem}_${ev.entrada ? 'entrou' : 'saiu'}_${ev.indice}'),
            padding: EdgeInsets.only(left: (lado ? 58 : 18) * u, right: (lado ? 18 : 58) * u),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15 * u),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.$3, Color.lerp(cor.$3, Colors.black, .16)!]),
              border: Border.all(color: cor.$1, width: 3.6 * u),
              boxShadow: [BoxShadow(color: const Color(0x80050B16), blurRadius: 8 * u, offset: Offset(0, 5 * u))],
            ),
            child: FittedBox(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: !ev.entrada ? 'SAIU' : ev.alta ? 'COMPROU' : 'VENDEU', style: rubik(38 * u, p: FontWeight.w500)),
                if (!ev.entrada && ev.pct != null) TextSpan(text: ' ${_pct(ev.pct!)}', style: rubik(38 * u, p: FontWeight.w500, cor: ev.eu || ev.pct! >= 0 ? (ev.pct! >= 0 ? const Color(0xFF55D08C) : const Color(0xFFFF8A84)) : Colors.white)),
              ])),
            ),
          ),
        ));
      }
      out.add(Positioned(
        left: centro.dx - 46 * u,
        top: centro.dy - (baixo ? 64 : 46) * u,
        child: Semantics(label: ev.texto, child: CustomPaint(painter: _PintorPino(u, cor.$1, baixo), child: Padding(padding: EdgeInsets.only(top: (baixo ? 18 : 0) * u, bottom: (baixo ? 0 : 18) * u), child: _Rosto(d.foto(ev), cor, u: u, tam: 92, fio: 6)))),
      ));
    }
    return [...fios, ...etiquetas.reversed, ...out.reversed];
  }
}

/// O rosto no anel da cor do jogador.
class _Rosto extends StatelessWidget {
  const _Rosto(this.img, this.cor, {required this.u, required this.tam, this.fio = 9});
  final Object? img;
  final (Color, Color, Color) cor;
  final double u, tam, fio;
  @override
  Widget build(BuildContext context) => AroVip(de: tam > 150 ? img : null, child: Container(
        width: tam * u,
        height: tam * u,
        padding: EdgeInsets.all(fio * (tam < 100 && fio == 9 ? .7 : 1) * u),
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cor.$1, cor.$2]), boxShadow: [BoxShadow(color: const Color(0x80050B16), blurRadius: 12 * u, offset: Offset(0, 5 * u))]),
        child: Container(
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Color.lerp(cor.$3, Colors.black, .35)!, width: 2 * u), gradient: RadialGradient(colors: [Color.lerp(cor.$3, Colors.white, .12)!, cor.$3])),
          child: ClipOval(child: SizedBox.expand(child: imagemAvatar(img))),
        ),
      ));
}

/// Onde cada barra e cada preço caem no quadro do gráfico.
class _Escala {
  _Escala(this.velas, this.ini, this.s, this.u) {
    for (var i = de; i < velas.length; i++) {
      lo = min(lo, velas[i].l);
      hi = max(hi, velas[i].h);
    }
    if (hi <= lo) hi = lo + (lo.abs() * .001 + .01);
  }
  final List<Vela> velas;
  final int ini;
  final Size s;
  final double u;
  double lo = double.infinity, hi = -double.infinity;

  late final int de = max(0, ini - 12);                    // um pouco do que veio antes da partida, para dar contexto
  double get esquerda => 50 * u;
  double get direita => s.width - 182 * u;
  double get cima => 30 * u;
  double get baixo => s.height - 59 * u;
  double get passo => (direita - esquerda) / (velas.length - de);
  double x(int i) => esquerda + (i - de + .5) * passo;
  double y(double p) => cima + 128 * u + (hi - p) / (hi - lo) * (baixo - cima - 262 * u); // sobra em cima e embaixo para os rostos

  /// Compra entra por baixo do preço e sai por cima; venda, o contrário.
  bool embaixo(EventoReplay e) => e.entrada == e.alta;
  Offset ponta(EventoReplay e) {
    final v = velas[e.indice.clamp(0, velas.length - 1)];
    return Offset(x(e.indice), embaixo(e) ? y(min(v.l, e.preco)) + 8 * u : y(max(v.h, e.preco)) - 8 * u);
  }
}

class _PintorReplay extends CustomPainter {
  _PintorReplay(this.e, this.pos, this.ev, this.vis);
  final VisualBatalha vis;
  final _Escala e;
  final double pos;
  int get k => pos.floor();
  final List<EventoReplay> ev;

  @override
  void paint(Canvas c, Size s) {
    final u = e.u, arte = vis.fundo != null; // sobre a arte, a grade é um véu claro e o preço fica mais branco
    final grade = Paint()..color = arte ? const Color(0x1FFFFFFF) : const Color(0xFF30548F)..strokeWidth = 3 * u, eixo = Paint()..color = arte ? const Color(0x40FFFFFF) : const Color(0xFF395D9B)..strokeWidth = 4 * u;
    // preços redondos na lateral
    final faixa = (e.baixo - e.cima) / (e.y(e.lo) - e.y(e.hi)) * (e.hi - e.lo), bruto = faixa / max(2, (e.baixo - e.cima) / (180 * u)), pot = pow(10, (log(bruto) / ln10).floor()).toDouble();
    final d = [1.0, 2.0, 2.5, 4.0, 5.0, 10.0].firstWhere((m) => m * pot >= bruto * .95) * pot;
    final casas = d >= 1 ? (d == d.roundToDouble() ? (e.hi >= 1000 ? 0 : 2) : 2) : max(2, (-log(d) / ln10).ceil() + 1).clamp(2, 6);
    double preco(double y) => e.hi - (y - e.cima - 128 * u) / (e.baixo - e.cima - 262 * u) * (e.hi - e.lo);
    for (var p = (preco(e.baixo) / d).ceil() * d; p <= preco(e.cima); p += d) {
      final y = e.y(p);
      if (y > e.baixo - 20 * u || y < e.cima + 10 * u) continue;
      c.drawLine(Offset(e.esquerda, y), Offset(e.direita, y), grade);
      final t = TextPainter(text: TextSpan(text: p.toStringAsFixed(casas).replaceAll('.', ','), style: rubik(41 * u, cor: arte ? const Color(0xFFE3EAF2) : const Color(0xFF95ABC4))), textDirection: TextDirection.ltr)..layout();
      final cabe = min(1.0, (s.width - e.direita - 36 * u) / t.width);
      c.save();
      c.translate(e.direita + 28 * u * (cabe < 1 ? .5 : 1), y - t.height * cabe / 2);
      c.scale(cabe);
      t.paint(c, Offset.zero);
      c.restore();
    }
    for (var x = e.esquerda + 148 * u; x < e.direita - 40 * u; x += 146 * u) {
      c.drawLine(Offset(x, e.cima), Offset(x, e.baixo), grade);
    }
    c.drawLine(Offset(e.direita, e.cima), Offset(e.direita, e.baixo), eixo);
    c.drawLine(Offset(e.esquerda, e.baixo), Offset(e.direita, e.baixo), eixo);
    // barras até o ponto atual; as de antes da partida, apagadas
    final corpo = min(20 * u, e.passo * .69);
    void barra(int i, double f) {
      // f: quanto a barra já cresceu (1 = pronta)
      final v = e.velas[i], x = e.x(i), c0 = v.o + (v.c - v.o) * f, h = max(v.o, c0) + (v.h - max(v.o, v.c)) * f, l = min(v.o, c0) - (min(v.o, v.c) - v.l) * f;
      final p = Paint()..color = (v.alta ? vis.alta ?? _velaAlta : vis.baixa ?? _velaBaixa).withValues(alpha: i < e.ini ? .42 : 1);
      c.drawRect(Rect.fromLTRB(x - max(1.6 * u, corpo * .085), e.y(h), x + max(1.6 * u, corpo * .085), e.y(l)), p);
      final a = e.y(max(v.o, c0)), b = e.y(min(v.o, c0));
      c.drawRect(Rect.fromLTRB(x - corpo / 2, a, x + corpo / 2, max(b, a + 3 * u)), p);
    }

    for (var i = e.de; i <= min(k, e.velas.length - 1); i++) {
      barra(i, 1);
    }
    if (k + 1 < e.velas.length && pos > k) barra(k + 1, pos - k);
    // operação encerrada: linha tracejada da entrada até a saída, verde no lucro e vermelha no prejuízo
    final abertas = <String, EventoReplay>{};
    for (final x in ev) {
      if (x.indice > k) break;
      final chave = '${x.eu}${x.quem}';
      if (x.entrada) {
        abertas[chave] = x;
      } else if (abertas.remove(chave) case final ent?) {
        final a = e.ponta(ent), b = e.ponta(x), dist = (b - a).distance;
        final p = Paint()
          ..color = (x.pct ?? 0) >= 0 ? _verde : _vermelho
          ..strokeWidth = 5 * u
          ..strokeCap = StrokeCap.round;
        for (var t = 4 * u; t < dist; t += 21 * u) {
          c.drawLine(Offset.lerp(a, b, t / dist)!, Offset.lerp(a, b, min(dist, t + 10 * u) / dist)!, p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PintorReplay o) => o.pos != pos || o.vis != vis || o.e.s != e.s || o.e.velas != e.velas;
}

/// A pontinha que liga o rosto ao preço.
class _PintorPino extends CustomPainter {
  _PintorPino(this.u, this.cor, this.baixo);
  final double u;
  final Color cor;
  final bool baixo;
  @override
  void paint(Canvas c, Size s) {
    final m = s.width / 2, y = baixo ? 0.0 : s.height, d = baixo ? 1 : -1;
    c.drawPath(Path()..addPolygon([Offset(m, y), Offset(m - 17 * u, y + 25 * u * d), Offset(m + 17 * u, y + 25 * u * d)], true), Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_PintorPino o) => o.u != u || o.cor != cor || o.baixo != baixo;
}

/// Pausa (0), continuar (1) ou ver de novo (2), gravado no botão dourado.
class _PintorPlay extends CustomPainter {
  _PintorPlay(this.qual, this.u);
  final int qual;
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), escuro = Paint()..color = const Color(0xFFAF731A), claro = Paint()..color = const Color(0x99FBE69D);
    void figura(Paint p, Offset d) {
      if (qual == 0) {
        for (final x in const [-20.0, 20.0]) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o.translate(x * u, 0) + d, width: 22 * u, height: 76 * u), Radius.circular(8 * u)), p);
        }
      } else if (qual == 1) {
        final t = Path()..addPolygon([o.translate(-22 * u, -34 * u) + d, o.translate(36 * u, 0) + d, o.translate(-22 * u, 34 * u) + d], true);
        c.drawPath(t, p);
        c.drawPath(t, Paint()
          ..color = p.color
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 9 * u);
      } else {
        final r = Rect.fromCircle(center: o + d, radius: 33 * u);
        c.drawArc(r, -.35 * pi, 1.65 * pi, false, Paint()
          ..color = p.color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 13 * u);
        final f = o + d + Offset(cos(-.35 * pi), sin(-.35 * pi)) * 33 * u;
        c.drawPath(Path()..addPolygon([f.translate(-22 * u, -20 * u), f.translate(15 * u, -17 * u), f.translate(-8 * u, 17 * u)], true), p);
      }
    }

    figura(claro, Offset(0, 3 * u));
    figura(escuro, Offset.zero);
  }

  @override
  bool shouldRepaint(_PintorPlay o) => o.qual != qual || o.u != u;
}

/// A barra do tempo: dourada até agora, com um ponto da cor do jogador em cada operação (os seus por cima).
class _PintorTempo extends CustomPainter {
  _PintorTempo(this.u, this.v, this.pontos);
  final double u, v;
  final List<(double, (Color, Color, Color))> pontos;
  @override
  void paint(Canvas c, Size s) {
    final y = s.height / 2, x0 = 36 * u, l = 1300 * u;
    Paint deg(Rect r, List<Color> cores) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(r);
    final trilho = RRect.fromLTRBR(x0, y - 20 * u, x0 + l, y + 20 * u, Radius.circular(20 * u));
    c.drawRRect(trilho, deg(trilho.outerRect, const [Color(0xFF1C3A6E), Color(0xFF22427C)]));
    c.drawRRect(trilho, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..color = const Color(0xFF2E5294));
    final t = Offset(x0 + l * v, y), cheio = RRect.fromLTRBR(x0, y - 16 * u, max(x0 + 32 * u, t.dx), y + 16 * u, Radius.circular(16 * u));
    c.drawRRect(cheio, Paint()..color = const Color(0x66EBA72B)..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u));
    c.drawRRect(cheio, deg(cheio.outerRect, const [Color(0xFFEABB55), Color(0xFFF6CB55), Color(0xFFD18D33), Color(0xFFE0A339)]));
    for (final (p, cor) in pontos) {
      final o = Offset(x0 + l * p, y);
      c.drawCircle(o, 22 * u, Paint()..color = const Color(0xFF27457E));
      c.drawCircle(o, 17 * u, Paint()..color = cor.$1);
      c.drawCircle(o, 14 * u, Paint()..color = Color.lerp(cor.$1, cor.$2, .5)!);
    }
    c.drawCircle(t, 38 * u, Paint()..color = const Color(0x80EBA72B)..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u));
    final r = Rect.fromCircle(center: t, radius: 35 * u);
    c.drawCircle(t, 35 * u, deg(r, const [Color(0xFFFCEAA0), Color(0xFFCF9331)]));
    c.drawCircle(t, 28 * u, deg(r, const [Color(0xFFF1C650), Color(0xFFDAA136)]));
  }

  @override
  bool shouldRepaint(_PintorTempo o) => o.v != v || o.u != u || o.pontos.length != pontos.length;
}
