import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'grafico_carta.dart';
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'pecas_ouro.dart' show barlow;
import 'evoluiu.dart';
import 'liga_tela.dart' show milharLiga;
import 'mesa_pecas.dart';
import 'monitor_setup.dart';
import 'sem_conexao.dart';
import 'som.dart';
import 'treino/alvos.dart';
import 'mesa_incompleta.dart' show MesaIncompletaTela;

/// Os dados da mesa (GET /setups): as cartas, os 3 planos e o que está em cada monitor. As 4 telas usam o mesmo objeto.
class MesaDados extends ChangeNotifier {
  MesaDados(this.api);
  final Api api;
  Map<String, dynamic>? d;
  bool caiu = false;
  String? motivo;
  bool ocupado = false, _fim = false;

  List<Map<String, dynamic>> _lista(String k) => ((d?[k] as List?) ?? const []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
  List<Map<String, dynamic>> get cartas => _lista('itens');
  List<Map<String, dynamic>> get bloqueadas => _lista('bloqueados');
  int get total => d?['total'] == null ? cartas.length + bloqueadas.length : numMesa(d!['total']);
  int get plano => numMesa(d?['deck_ativo']);
  List<List<String>> get planos => [for (final x in (d?['decks'] as List?) ?? const []) [for (final i in (x as List? ?? const [])) '$i']];
  Map<String, dynamic>? carta(String id) => [...cartas, ...bloqueadas].where((c) => '${c['id']}' == id).firstOrNull;

  /// As cartas dos monitores, na ordem (cima, esquerda, direita). Lugar vazio = null.
  List<Map<String, dynamic>?> get mesa {
    final ids = ((d?['equipados'] as List?) ?? const []).map((e) => '$e').toList();
    return [for (var i = 0; i < 3; i++) i < ids.length ? carta(ids[i]) : null];
  }

  /// T$ ganho em prêmios, que paga a evolução (não é o saldo das batalhas). O servidor manda ao abrir a mesa e depois de evoluir.
  int? saldoTs;

  void _saldo() {
    saldoTs = (d?['saldo_ts'] as num?)?.toInt() ?? saldoTs;
    MesaIncompletaTela.anotar(api, d);
  }

  int get prontas => cartas.where((c) => c.pronta).length;

  Future<void> carregar() async {
    try {
      d = await api.get('/setups');
      _saldo();
      caiu = false;
    } catch (e) {
      caiu = true;
      motivo = motivoDoServidor(e);
    }
    if (!_fim) notifyListeners();
  }

  /// Manda uma mudança; o servidor devolve a mesa nova. Erro vira aviso na tela.
  Future<bool> enviar(BuildContext context, String rota, Map<String, dynamic> corpo) async {
    if (ocupado) return false;
    ocupado = true;
    notifyListeners();
    final aviso = ScaffoldMessenger.maybeOf(context);
    var ok = false;
    try {
      d = await api.post(rota, corpo);
      _saldo();
      ok = true;
    } catch (e) {
      avisarEm(aviso, e is ApiErro ? e.mensagem : 'Não foi possível salvar agora. Tente de novo.', tom: TomAviso.erro);
    }
    ocupado = false;
    if (!_fim) notifyListeners();
    return ok;
  }

  @override
  void dispose() {
    _fim = true;
    super.dispose();
  }
}

/// Fundo e escala das telas da mesa. Em telas largas (tablet) o conteúdo fica no meio.
class _Quadro extends StatelessWidget {
  const _Quadro({required this.filho});
  final Widget Function(double u, double alt) filho;

  @override
  Widget build(BuildContext context) => Material(
        color: fundoMesa,
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(builder: (_, c) {
            final larg = min(c.maxWidth, max(360.0, c.maxHeight * 0.6));
            return Align(alignment: Alignment.topCenter, child: SizedBox(width: larg, height: c.maxHeight, child: filho(larg / 1125, c.maxHeight)));
          }),
        ),
      );
}

Route<void> _rota(Widget tela) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => tela,
      transitionsBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: f)),
    );

/// A lista some aos poucos na borda de baixo.
class _Some extends StatelessWidget {
  const _Some({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.95, 1], colors: [Colors.white, Colors.white, Color(0x00FFFFFF)]).createShader(r),
        child: child,
      );
}

const nomesPlano = ['PLANO A', 'PLANO B', 'PLANO C'];

/// MINHA MESA: os 3 monitores são as 3 cartas que vão para a partida.
class MesaTradeTela extends StatefulWidget {
  const MesaTradeTela({super.key, required this.api, this.aoMudar});
  final Api api;

  /// Avisa a cada mesa nova que o servidor manda (o começo de jogo acompanha por aqui).
  final void Function(Map<String, dynamic>)? aoMudar;

  @override
  State<MesaTradeTela> createState() => _MesaTradeTelaState();
}

class _MesaTradeTelaState extends State<MesaTradeTela> {
  late final _m = MesaDados(widget.api);
  bool _visivel = false;

  @override
  void initState() {
    super.initState();
    _m.addListener(() {
      if (_m.d != null) widget.aoMudar?.call(_m.d!);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // a aba fica guardada: cada vez que volta a aparecer, confere as cartas que chegaram
    final v = TickerMode.valuesOf(context).enabled;
    if (v && !_visivel) unawaited(_m.carregar());
    _visivel = v;
  }

  @override
  void dispose() {
    _m.dispose();
    super.dispose();
  }

  void _abrir(Widget t) => Navigator.of(context).push(_rota(t));
  void _trocar(int lugar) => _abrir(TrocarCartaTela(m: _m, lugar: lugar));
  void _detalhe(Map s) => _abrir(CartaDetalheTela(m: _m, id: '${s['id']}'));

  Future<void> _plano(int n) async {
    if (n != _m.plano) await _m.enviar(context, '/setups/deck', {'n': n});
  }

  Future<void> _montar() async {
    final antes = '${_m.d?['equipados']}';
    if (await _m.enviar(context, '/setups/montar', {}) && mounted) {
      Som.tocar('ativar');
      if ('${_m.d?['equipados']}' == antes) avisar(context, 'Sua mesa já está com os melhores setups.', tom: TomAviso.bom);
    }
  }

  @override
  Widget build(BuildContext context) => _Quadro(
        filho: (u, alt) => ListenableBuilder(
          listenable: _m,
          builder: (_, __) {
            if (_m.d == null) return _m.caiu ? SemConexao(aoTentar: _m.carregar, motivo: _m.motivo) : const Center(child: CircularProgressIndicator(color: ouroMesa));
            final sobra = max(0.0, alt - 1934 * u);
            return SingleChildScrollView(child: Column(children: [SizedBox(height: min(sobra * 0.35, 60 * u)), _corpo(u), SizedBox(height: 24 * u)]));
          },
        ),
      );

  /// Tudo na posição da arte; [y0] é o que sobra em cima dela (a barra do celular já fica fora).
  Widget _corpo(double u) {
    const y0 = 66.0;
    final mesa = _m.mesa, plano = _m.plano;
    final usadas = mesa.whereType<Map<String, dynamic>>().toList();
    final alta = usadas.where((c) => c.avisaAlta).length, queda = usadas.where((c) => c.avisaQueda).length;
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: (y - y0) * u, width: w * u, height: h * u, child: f);

    Widget monitor(int i, double w, double h) => TelaMonitor(
          u: u,
          carta: mesa[i],
          larg: w,
          alt: h,
          aoTrocar: () => _trocar(i),
          aoAbrir: mesa[i] == null ? null : () => _detalhe(mesa[i]!),
          aoEvoluir: mesa[i] == null || !mesa[i]!.pronta ? null : () => evoluirCarta(context, _m, mesa[i]!),
        );
    Widget torto(int i, double w, double h, List<Offset> q) => Positioned(
          left: 0,
          top: 0,
          child: Transform(transform: perspectiva(w * u, h * u, [for (final o in q) Offset(o.dx * u, (o.dy - y0) * u)]), child: monitor(i, w, h)),
        );

    return SizedBox(
      width: 1125 * u,
      height: (1779 - y0) * u,
      child: Stack(clipBehavior: Clip.none, children: [
        em(0, 366, 1125, 890, _cena(MediaQuery.sizeOf(context).width > 1125 * u + 1)),
        em(110, 415, 905, 600, const Alvo(id: 'mesa_monitores', child: SizedBox.expand())),
        Positioned(left: 78 * u, top: (126 - y0 - 0.199 * 70) * u, child: TituloMesa('MINHA MESA', u: u)),
        em(
            655,
            105,
            394,
            90,
            Pressionavel(
              key: const Key('mesa_biblioteca'),
              aoTocar: () => _abrir(BibliotecaTela(m: _m)),
              child: CaixaMesa(
                u: u,
                raio: 45,
                ouro: true,
                larg: 7,
                linha: true,
                child: Center(child: Text('SETUPS ${_m.cartas.length}/${_m.total}', textScaler: TextScaler.noScaling, style: letraMesa(38 * u, brancoMesa))),
              ),
            )),
        if (_m.prontas > 0)
          em(1015, 94, 46, 46,
              IgnorePointer(child: Container(decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE5484D)), alignment: Alignment.center, child: Text('${_m.prontas}', key: const Key('mesa_prontas'), textScaler: TextScaler.noScaling, style: letraMesa(30 * u, brancoMesa))))),
        for (var i = 0; i < 3; i++)
          em(const [76.0, 408.0, 741.0][i], 260, 308, 88,
              Semantics(button: true, selected: i == plano, child: Pressionavel(key: Key('plano_$i'), aoTocar: () => _plano(i), child: AbaMesa(u: u, texto: nomesPlano[i], ativa: i == plano, altura: 88, raio: 24, tam: 40)))),
        em(
            76,
            362,
            973,
            42,
            Center(
              child: FittedBox(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 15 * u, height: 15 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: usadas.length == 3 ? const Color(0xFF3CCB7F) : const Color(0xFFEEA02B))),
                  SizedBox(width: 11 * u),
                  Text(usadas.length == 3 ? '${nomesPlano[plano]} VAI PARA A PARTIDA' : 'FALTA${usadas.length == 2 ? '' : 'M'} ${3 - usadas.length} SETUP${usadas.length == 2 ? '' : 'S'} NO ${nomesPlano[plano]}',
                      textScaler: TextScaler.noScaling, style: letraMesa(28 * u, const Color(0xFFA4B2CD), FontWeight.w400)),
                ]),
              ),
            )),
        torto(1, 417, 258, const [Offset(125, 732), Offset(542, 742), Offset(542, 979), Offset(125, 1000)]),
        torto(2, 417, 258, const [Offset(582, 741), Offset(1000, 733), Offset(1000, 1001), Offset(582, 979)]),
        em(327, 429, 471, 266, Alvo(id: 'mesa_monitor_0', child: monitor(0, 471, 266))),
        em(76, 1253, 973, 311, _leitura(u, alta, queda, usadas.length)),
        em(250, 1633, 625, 140, Alvo(id: 'mesa_montar', child: BotaoOuroMesa('MONTAR PARA MIM', key: const Key('mesa_montar'), u: u, aoTocar: _montar, ocupado: _m.ocupado))),
      ]),
    );
  }

  /// No tablet a sala não vai até a borda da tela: os lados somem aos poucos.
  Widget _cena(bool solta) {
    final i = Image.asset('${pastaMesa}cena.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    if (!solta) return i;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(stops: [0, 0.1, 0.9, 1], colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)]).createShader(r),
      child: i,
    );
  }

  Widget _leitura(double u, int alta, int queda, int n) {
    final (ok, frase) = n == 0
        ? (false, 'Sua mesa está vazia. Escolha 3 setups.')
        : alta > 0 && queda > 0
            ? (true, 'Mesa equilibrada: cobre alta e queda.')
            : (false, alta > 0 ? 'Sua mesa não avisa quedas.' : 'Sua mesa não avisa altas.');
    Widget lado(double x, String t, int q, Color cor, List<Color> cheia) => Positioned(
          left: x * u,
          top: 0,
          width: 428 * u,
          bottom: 0,
          child: Stack(children: [
            TextoMesa('$t: $q SETUP${q == 1 ? '' : 'S'}', u: u, x: 0, cap: 116, tam: 31.2, cor: cor, larg: 428),
            Positioned(left: 0, top: 157 * u, child: CustomPaint(size: Size(428 * u, 40 * u), painter: _BarraLeitura(q / 3, u, cheia))),
          ]),
        );
    return CaixaMesa(
      u: u,
      child: Stack(children: [
        TextoMesa('LEITURA DA MESA', u: u, x: 0, cap: 40, tam: 38.5, cor: ouroMesa, larg: 973, alinha: Alignment.center),
        lado(38, 'AVISA ALTA', alta, verdeMesa, const [Color(0xFF3DBE7C), Color(0xFF2B9A60)]),
        lado(507, 'AVISA QUEDA', queda, vermelhoMesa, const [Color(0xFFF06A66), Color(0xFFD64542)]),
        Positioned(
          left: 30 * u,
          right: 30 * u,
          top: 222 * u,
          height: 56 * u,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [
              if (ok) Confere(tam: 38 * u, cor: const Color(0xFF35B871)) else Icon(Icons.warning_amber_rounded, size: 46 * u, color: const Color(0xFFEEA02B)),
              SizedBox(width: 17 * u),
              Text(frase, textScaler: TextScaler.noScaling, style: letraMesa(38.5 * u, brancoMesa)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _BarraLeitura extends CustomPainter {
  const _BarraLeitura(this.v, this.u, this.cores);
  final double v, u;
  final List<Color> cores;

  @override
  void paint(Canvas c, Size z) {
    final r = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(z.height / 2));
    c.drawRRect(r, Paint()..color = const Color(0xFF1E326A));
    c.drawRRect(r.deflate(1.8 * u), Paint()..style = PaintingStyle.stroke..strokeWidth = 3.6 * u..color = const Color(0xFF314E97));
    if (v <= 0) return;
    final f = Rect.fromLTWH(7 * u, 7 * u, (z.width - 14 * u) * v, z.height - 14 * u);
    c.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(f.height / 2)), Paint()..color = cores.last);
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTRB(f.left, f.top, f.right, f.center.dy), topLeft: Radius.circular(f.height / 2), topRight: Radius.circular(f.height / 2)), Paint()..color = cores.first);
  }

  @override
  bool shouldRepaint(_BarraLeitura o) => o.v != v || o.u != u || o.cores != cores;
}

/// TROCAR CARTA: quem sai do monitor, as cartas que podem entrar e como a mesa fica.
class TrocarCartaTela extends StatefulWidget {
  const TrocarCartaTela({super.key, required this.m, required this.lugar});
  final MesaDados m;
  final int lugar;

  @override
  State<TrocarCartaTela> createState() => _TrocarCartaTelaState();
}

class _TrocarCartaTelaState extends State<TrocarCartaTela> {
  String _filtro = 'todas';
  String? _sel;
  late final _sai = widget.m.mesa[widget.lugar];

  List<Map<String, dynamic>> get _opcoes => ordenarCartas(widget.m.cartas.where((c) => c['equipado'] != true).toList());

  @override
  void initState() {
    super.initState();
    _sel = _opcoes.isEmpty ? null : '${_opcoes.first['id']}';
  }

  Future<void> _colocar() async {
    final nav = Navigator.of(context);
    if (await widget.m.enviar(context, '/setups/equipar', {'id': _sel, 'lugar': widget.lugar})) {
      Som.tocar('ativar');
      if (mounted) nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) => _Quadro(
        filho: (u, alt) => ListenableBuilder(
          listenable: widget.m,
          builder: (_, __) {
            final todas = _opcoes, lista = todas.where((c) => FiltrosLado.passa(_filtro, c)).toList();
            final sel = _sel == null ? null : widget.m.carta(_sel!);
            final atuais = widget.m.mesa.whereType<Map<String, dynamic>>().toList();
            final novas = [for (final c in atuais) if (c['id'] != _sai?['id']) c, if (sel != null) sel];
            int alta(List<Map<String, dynamic>> l) => l.where((c) => c.avisaAlta).length;
            int queda(List<Map<String, dynamic>> l) => l.where((c) => c.avisaQueda).length;
            return Column(children: [
              SizedBox(height: 14 * u),
              TopoMesa(u: u, titulo: _sai == null ? 'ESCOLHER SETUP' : 'TROCAR SETUP'),
              Expanded(
                child: _Some(
                child: ListView(padding: EdgeInsets.only(bottom: 20 * u), children: [
                  if (_sai != null)
                    SizedBox(
                      height: 485 * u,
                      child: Stack(clipBehavior: Clip.none, children: [
                        // a luz do monitor passa por trás do título: 220 é onde esta parte começa na arte
                        Positioned(left: 150 * u, top: (284 - 220) * u, width: 825 * u, height: 418 * u, child: Image.asset('${pastaMesa}monitor_troca.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                        TextoMesa('SAI DA MESA', u: u, x: 76, cap: 251 - 220, tam: 37.5, cor: cinzaAzul, larg: 973, alinha: Alignment.center),
                        Positioned(left: 308 * u, top: (316 - 220) * u, child: TelaMonitor(u: u * 1.1, carta: _sai, larg: 462, alt: 270)),
                      ]),
                    ),
                  FiltrosLado(u: u, atual: _filtro, aoTocar: (f) => setState(() => _filtro = f)),
                  SizedBox(height: 37 * u),
                  if (lista.isEmpty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(110 * u, 60 * u, 110 * u, 60 * u),
                      child: Text(todas.isEmpty ? 'Todos os seus setups já estão na mesa. Abra cofres e vença partidas para descobrir outros.' : 'Nenhum setup deste tipo fora da mesa.',
                          textAlign: TextAlign.center, style: letraMesa(38 * u, cinzaAzul, FontWeight.w400)),
                    ),
                  for (final s in lista)
                    Padding(
                      padding: EdgeInsets.fromLTRB(76 * u, 0, 76 * u, 20 * u),
                      child: _LinhaTroca(key: Key('troca_${s['id']}'), u: u, s: s, marcada: '${s['id']}' == _sel, aoTocar: () => setState(() => _sel = '${s['id']}')),
                    ),
                ])),
              ),
              if (sel != null) ...[
                SizedBox(height: 12 * u),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 76 * u),
                  child: CaixaMesa(
                    u: u,
                    child: SizedBox(
                      height: 166 * u,
                      width: 973 * u,
                      child: Stack(children: [
                        TextoMesa('COMO FICA A MESA', u: u, x: 0, cap: 39, tam: 39, cor: ouroMesa, larg: 973, alinha: Alignment.center),
                        Positioned(
                          left: 40 * u,
                          right: 40 * u,
                          top: 92 * u,
                          height: 48 * u,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(children: [
                              _muda(u, 'AVISA ALTA', alta(atuais), alta(novas), verdeMesa),
                              SizedBox(width: 80 * u),
                              _muda(u, 'AVISA QUEDA', queda(atuais), queda(novas), vermelhoMesa),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
                SizedBox(height: 44 * u),
                Alvo(id: 'troca_colocar', child: BotaoOuroMesa('COLOCAR NA MESA', key: const Key('troca_colocar'), u: u, aoTocar: _colocar, ocupado: widget.m.ocupado)),
                SizedBox(height: 30 * u),
              ],
            ]);
          },
        ),
      );

  Widget _muda(double u, String t, int a, int b, Color cor) => Row(children: [
        Text('$t: $a', textScaler: TextScaler.noScaling, style: letraMesa(34 * u, cor)),
        SizedBox(width: 11 * u),
        SetaFina(tam: 32 * u, cor: cor, esp: 0.11),
        SizedBox(width: 11 * u),
        Text('$b', textScaler: TextScaler.noScaling, style: letraMesa(34 * u, cor)),
      ]);
}

/// Maior nível primeiro; no empate, quem acerta mais.
List<Map<String, dynamic>> ordenarCartas(List<Map<String, dynamic>> l) => l
  ..sort((a, b) {
    final n = b.nivelMesa.compareTo(a.nivelMesa);
    if (n != 0) return n;
    final t = (b.acerto ?? -1).compareTo(a.acerto ?? -1);
    return t != 0 ? t : a.nomeMesa.compareTo(b.nomeMesa);
  });

class _LinhaTroca extends StatelessWidget {
  const _LinhaTroca({super.key, required this.u, required this.s, required this.marcada, required this.aoTocar});
  final double u;
  final Map<String, dynamic> s;
  final bool marcada;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: marcada,
        button: true,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: CaixaMesa(
            u: u,
            acesa: marcada,
            child: SizedBox(
              height: 143 * u,
              child: Row(children: [
                SizedBox(width: 24 * u),
                MonitorSetup(s: s, larg: 160 * u),
                SizedBox(width: 27 * u),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Text(s.nomeMesa, textScaler: TextScaler.noScaling, style: letraMesa(41 * u, brancoMesa))),
                    SizedBox(height: 3 * u),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(children: [
                        Text('NÍVEL ${s.nivelMesa}', textScaler: TextScaler.noScaling, style: letraMesa(32.5 * u, const Color(0xFFA6B2C9), FontWeight.w400)),
                        SizedBox(width: 35 * u),
                        Text(s.textoAcerto, textScaler: TextScaler.noScaling, style: letraMesa(32.5 * u, const Color(0xFFA6B2C9), FontWeight.w400)),
                      ]),
                    ),
                  ]),
                ),
                SizedBox(width: 14 * u),
                EtiquetaLado(s['direcao'] ?? 'compra', u: u),
                if (marcada) ...[SizedBox(width: 29 * u), Confere(tam: 43 * u, cor: ouroMesa)],
                SizedBox(width: 37 * u),
              ]),
            ),
          ),
        ),
      );
}

/// SETUPS: todos os setups do jogo, com os que podem evoluir na frente.
class BibliotecaTela extends StatefulWidget {
  const BibliotecaTela({super.key, required this.m});
  final MesaDados m;

  @override
  State<BibliotecaTela> createState() => _BibliotecaTelaState();
}

class _BibliotecaTelaState extends State<BibliotecaTela> {
  String _filtro = 'todas';

  @override
  Widget build(BuildContext context) => _Quadro(
        filho: (u, alt) => ListenableBuilder(
          listenable: widget.m,
          builder: (_, __) {
            final m = widget.m;
            final naMesa = m.mesa.whereType<Map<String, dynamic>>().map((c) => c['id']).toList();
            final minhas = m.cartas.where((c) => FiltrosLado.passa(_filtro, c)).toList();
            final prontas = ordenarCartas(minhas.where((c) => c.pronta).toList());
            final outras = [
              for (final id in naMesa) ...minhas.where((c) => c['id'] == id && !c.pronta),
              ...ordenarCartas(minhas.where((c) => !c.pronta && !naMesa.contains(c['id'])).toList()),
            ];
            final descobrir = m.bloqueadas.where((c) => FiltrosLado.passa(_filtro, c)).toList();
            Widget secao(String t, Color cor, double antes) => Padding(padding: EdgeInsets.fromLTRB(77 * u, antes * u, 77 * u, 24 * u), child: Text(t, textScaler: TextScaler.noScaling, style: letraMesa(36 * u, cor)));
            Widget linha(Map<String, dynamic> s, {double vao = 20}) => Padding(padding: EdgeInsets.fromLTRB(76 * u, 0, 76 * u, vao * u), child: LinhaBiblioteca(key: Key('bib_${s['id']}'), u: u, s: s, m: m));
            return Column(children: [
              SizedBox(height: 14 * u),
              TopoMesa(u: u, titulo: 'SETUPS', direita: TituloMesa('${m.cartas.length}/${m.total}', u: u, tam: 58)),
              Padding(padding: EdgeInsets.fromLTRB(76 * u, 16 * u, 76 * u, 54 * u), child: BarraCopiasMesa(u: u, frac: m.total == 0 ? 0 : m.cartas.length / m.total, larg: 973, altura: 28, cheia: true)),
              FiltrosLado(u: u, atual: _filtro, aoTocar: (f) => setState(() => _filtro = f)),
              SizedBox(height: 22 * u),
              Expanded(
                child: ListView(padding: EdgeInsets.only(bottom: 40 * u), children: [
                  if (prontas.isNotEmpty) ...[secao('PRONTO${prontas.length == 1 ? '' : 'S'} PARA EVOLUIR', ouroMesa, 26), for (final s in prontas) linha(s, vao: 22)],
                  if (outras.isNotEmpty) ...[secao('MEUS SETUPS', const Color(0xFFC5CDDC), 26), for (final s in outras) linha(s)],
                  if (descobrir.isNotEmpty) ...[secao('PARA DESCOBRIR', const Color(0xFF94A2BE), 28), for (final s in descobrir) linha(s)],
                ]),
              ),
            ]);
          },
        ),
      );
}

class LinhaBiblioteca extends StatelessWidget {
  const LinhaBiblioteca({super.key, required this.u, required this.s, required this.m});
  final double u;
  final Map<String, dynamic> s;
  final MesaDados m;

  @override
  Widget build(BuildContext context) {
    final trancada = s['nivel'] == null, pronta = !trancada && s.pronta;
    final cinza = const Color(0xFFA6B2C9);
    Text t(String x, double tam, Color cor, [FontWeight p = FontWeight.w400]) => Text(x, textScaler: TextScaler.noScaling, style: letraMesa(tam * u, cor, p));
    return Pressionavel(
      aoTocar: () => Navigator.of(context).push(_rota(CartaDetalheTela(m: m, id: '${s['id']}'))),
      child: CaixaMesa(
        u: u,
        acesa: pronta,
        borda: trancada ? const [Color(0xFF3C5388), Color(0xFF3B5084)] : azulBorda,
        fundo: trancada ? const [Color(0xFF2F436F), Color(0xFF31446D)] : const [Color(0xFF203876), Color(0xFF1D3673)],
        child: SizedBox(
          height: (trancada ? 160 : (pronta ? 175 : 171)) * u,
          child: Row(children: [
            SizedBox(width: 24 * u),
            MonitorSetup(s: s, larg: 184 * u, trancado: trancada, acesa: pronta),
            SizedBox(width: 27 * u),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: t(s.nomeMesa, 41, trancada ? const Color(0xFF9FA9BD) : brancoMesa, FontWeight.w700)),
                if (trancada)
                  FittedBox(fit: BoxFit.scaleDown, child: t(comoLibera(s), 32.5, const Color(0xFF99A4B9)))
                else ...[
                  t('NÍVEL ${s.nivelMesa}', 32.5, cinza),
                  SizedBox(height: 7 * u),
                  FittedBox(fit: BoxFit.scaleDown, child: Row(children: [
                    BarraCopiasMesa(u: u, frac: s.fracCopias, larg: 328, altura: 16, cheia: pronta || s.noMaximo),
                    SizedBox(width: 16 * u),
                    t(s.textoCopias, 27, pronta || s.noMaximo ? const Color(0xFFF5C050) : cinza, pronta ? FontWeight.w700 : FontWeight.w400),
                  ])),
                ],
              ]),
            ),
            SizedBox(width: 12 * u),
            if (!trancada)
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                EtiquetaLado(s['direcao'] ?? 'compra', u: u),
                if (pronta) ...[SizedBox(height: 15 * u), BotaoEvoluir(key: Key('bib_evoluir_${s['id']}'), u: u, aoTocar: () => evoluirCarta(context, m, s))] else if (s['equipado'] == true) ...[SizedBox(height: 16 * u), SeloNaMesa(u: u)],
              ]),
            SizedBox(width: 37 * u),
          ]),
        ),
      ),
    );
  }
}

/// Como conseguir a carta que ainda falta.
String comoLibera(Map s) {
  if (s['aberto'] != true) return 'LIBERA COM ${milharLiga(numMesa(s['trofeus']))} TROFÉUS';
  final custo = numMesa(s['custo']);
  return custo > 1 ? 'SAI NOS COFRES · ${numMesa(s['frag'])}/$custo SETUPS' : 'SAI NOS COFRES E NAS VITÓRIAS';
}

/// O detalhe de uma carta: o gráfico com stop e alvo, os números, como ela funciona e a evolução.
class CartaDetalheTela extends StatelessWidget {
  const CartaDetalheTela({super.key, required this.m, required this.id});
  final MesaDados m;
  final String id;

  Future<void> _colocar(BuildContext context) async {
    final mesa = m.mesa;
    var lugar = mesa.indexOf(null);
    if (lugar < 0) {
      final e = await showDialog<int>(context: context, barrierColor: const Color(0xCC050914), builder: (_) => _QualMonitor(mesa: mesa));
      if (e == null) return;
      lugar = e;
    }
    if (context.mounted && await m.enviar(context, '/setups/equipar', {'id': id, 'lugar': lugar})) Som.tocar('ativar');
  }

  @override
  Widget build(BuildContext context) => _Quadro(
        filho: (u, alt) => ListenableBuilder(
          listenable: m,
          builder: (_, __) {
            final s = m.carta(id);
            if (s == null) return const SizedBox.shrink();
            final trancada = s['nivel'] == null;
            final est = (s['estatisticas'] as Map?) ?? const {};
            final onde = [for (final (i, p) in m.planos.indexed) if (p.contains(id)) 'ABC'[i]];
            return Column(children: [
              SizedBox(height: 14 * u),
              TopoMesa(u: u, titulo: s.nomeMesa, direita: EtiquetaLado(s['direcao'] ?? 'compra', u: u, altura: 63, tam: 37)),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(children: [
                    SizedBox(
                      height: 574 * u,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned(left: 80 * u, top: -30 * u, width: 965 * u, height: 600 * u, child: Image.asset('${pastaMesa}monitor_det.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                        Positioned(left: 217 * u, top: 50 * u, width: 691 * u, height: 394 * u, child: CustomPaint(key: const Key('det_grafico'), painter: GraficoCarta(id, tela: TelaGrafico.detalhe))),
                      ]),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 76 * u),
                      child: Column(children: [
                        Row(children: [
                          for (final (i, (t, v)) in (trancada
                                  ? [('SETUPS', '${numMesa(s['frag'])}/${numMesa(s['custo'])}'), ('TROFÉUS', milharLiga(numMesa(s['trofeus']))), ('NA MESA', '—')]
                                  : [('ACERTO', s.acerto == null ? '—' : '${s.acerto!.round()}%'), ('AVISOS', '${numMesa(est['ativacoes'])}'), ('NA MESA', onde.isEmpty ? '—' : (onde.length == 1 ? 'PLANO ${onde.first}' : onde.join(', ')))])
                              .indexed) ...[
                            if (i > 0) SizedBox(width: 26 * u),
                            Expanded(
                              child: CaixaMesa(
                                u: u,
                                ouro: true,
                                child: SizedBox(
                                  height: 154 * u,
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Text(t, textScaler: TextScaler.noScaling, style: letraMesa(36 * u, const Color(0xFFE6B24C), FontWeight.w400)),
                                    SizedBox(height: 2 * u),
                                    Padding(padding: EdgeInsets.symmetric(horizontal: 18 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text(v, textScaler: TextScaler.noScaling, style: letraMesa(56 * u, brancoMesa)))),
                                  ]),
                                ),
                              ),
                            ),
                          ],
                        ]),
                        SizedBox(height: 37 * u),
                        _comoFunciona(u, s),
                        SizedBox(height: 37 * u),
                        trancada ? _comoLiberar(u, s) : PainelEvolucao(u: u, s: s),
                      ]),
                    ),
                    if (!trancada) ...[
                      SizedBox(height: 48 * u),
                      if (s.pronta) BotaoOuroMesa('EVOLUIR', key: const Key('det_evoluir'), u: u, seta: true, ocupado: m.ocupado, aoTocar: () => evoluirCarta(context, m, s)),
                      if (s['equipado'] != true)
                        s.pronta
                            ? TextButton(key: const Key('det_colocar'), onPressed: () => _colocar(context), child: Text('COLOCAR NA MESA', textScaler: TextScaler.noScaling, style: letraMesa(38 * u, ouroMesa)))
                            : BotaoOuroMesa('COLOCAR NA MESA', key: const Key('det_colocar'), u: u, ocupado: m.ocupado, aoTocar: () => _colocar(context)),
                    ],
                    SizedBox(height: 40 * u),
                  ]),
                ),
              ),
            ]);
          },
        ),
      );

  /// Os textos das cartas, encurtados: aqui não precisa repetir "do padrão" nem "em qualquer ponto do gráfico". Nos outros idiomas eles já vêm curtos.
  static String _frase(Object? t) {
    final s = tr('${t ?? ''}')
        .replaceFirst(RegExp(r'\.$'), '')
        .replaceFirst(RegExp(r',? (formad[oa] )?em qualquer ponto do gráfico'), '')
        .replaceFirst(' do padrão', '')
        .replaceFirst(RegExp(r' \(\d:1\)$'), '')
        .replaceFirst('Martelo (sombra inferior longa)', 'candle com sombra longa embaixo')
        .replaceFirst('Estrela cadente (sombra superior longa)', 'candle com sombra longa em cima')
        .trim();
    return s.isEmpty ? '' : s[0].toLowerCase() + s.substring(1);
  }

  Widget _comoFunciona(double u, Map s) {
    final c = (s['carta'] as Map?) ?? const {};
    final linhas = [
      ('ic_candle', 40.0, 52.0, 'Avisa: ', _frase(c['gatilho'] ?? s['resumo'])),
      ('ic_escudo', 48.0, 52.0, 'Stop: ', _frase(c['stop'])),
      ('ic_alvo', 52.0, 53.0, 'Alvo: ', _frase(c['alvo'])),
    ];
    return CaixaMesa(
      u: u,
      fundo: const [Color(0xFF1B3576), Color(0xFF19316F)],
      child: Padding(
        padding: EdgeInsets.fromLTRB(38 * u, 28 * u, 34 * u, 24 * u),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('COMO FUNCIONA', textScaler: TextScaler.noScaling, style: letraMesa(37.5 * u, ouroMesa)),
          SizedBox(height: 14 * u),
          for (final (ic, w, h, t, v) in linhas)
            if (v.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: 67.5 * u),
                child: Row(children: [
                  SizedBox(width: 48 * u, child: Center(child: Image.asset('$pastaMesa$ic.webp', width: w * u, height: h * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium))),
                  SizedBox(width: 18 * u),
                  Expanded(child: Text('$t$v', textScaler: TextScaler.noScaling, style: letraMesa((v.length > 62 ? 34 : 38.5) * u, brancoMesa, FontWeight.w400))),
                ]),
              ),
        ]),
      ),
    );
  }

  Widget _comoLiberar(double u, Map<String, dynamic> s) => CaixaMesa(
        u: u,
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: EdgeInsets.all(38 * u),
            child: Row(children: [
              Image.asset('${pastaMesa}cadeado.webp', width: 56 * u, height: 68 * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
              SizedBox(width: 30 * u),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('COMO LIBERAR', textScaler: TextScaler.noScaling, style: letraMesa(37.5 * u, ouroMesa)),
                  SizedBox(height: 8 * u),
                  Text(s['aberto'] == true ? 'Ele já pode sair nos cofres e nas suas vitórias.' : 'Chegue a ${milharLiga(numMesa(s['trofeus']))} troféus. A partir daí, o setup sai nos cofres. O que já abriu não fecha quando a temporada vira.',
                      textScaler: TextScaler.noScaling, style: letraMesa(38 * u, brancoMesa, FontWeight.w400)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// EVOLUÇÃO: as 5 luzes, o nível de agora e o próximo, o que muda no lucro e as cartas.
class PainelEvolucao extends StatelessWidget {
  const PainelEvolucao({super.key, required this.u, required this.s});
  final double u;
  final Map<String, dynamic> s;

  @override
  Widget build(BuildContext context) {
    final nv = s.nivelMesa, max = s.noMaximo;
    return CaixaMesa(
      u: u,
      acesa: s.pronta || max,
      child: SizedBox(
        height: 378 * u,
        width: 973 * u,
        child: Stack(children: [
          TextoMesa('EVOLUÇÃO', u: u, x: 38, cap: 40, tam: 38, cor: ouroMesa),
          Positioned(left: 326 * u, top: 43 * u, child: LuzesNivel(u: u, nivel: nv, total: s.nivelMaxMesa)),
          if (max) ...[
            TextoMesa('NÍVEL MÁXIMO', u: u, x: 40, cap: 144, tam: 57, larg: 893, alinha: Alignment.center, brilho: const Color(0xFFEEA92A)),
            TextoMesa('+$nv% no lucro', u: u, x: 40, cap: 216, tam: 39.5, peso: FontWeight.w400, cor: const Color(0xFF45BE7F), larg: 893, alinha: Alignment.center),
          ] else ...[
            TextoMesa('NÍVEL $nv', u: u, x: 116, cap: 144, tam: 57, larg: 300, alinha: Alignment.center),
            Positioned(left: 440 * u, top: 132 * u, child: Image.asset('${pastaMesa}seta.webp', width: 96 * u, height: 66 * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
            TextoMesa('NÍVEL ${nv + 1}', u: u, x: 555, cap: 144, tam: 57, larg: 300, alinha: Alignment.center, brilho: const Color(0xFFEEA92A)),
            TextoMesa('+$nv% no lucro', u: u, x: 116, cap: 216, tam: 39.5, peso: FontWeight.w400, cor: cinzaAzul, larg: 300, alinha: Alignment.center),
            Positioned(left: 470 * u, top: 213 * u, child: SetaFina(tam: 34 * u, cor: cinzaAzul, esp: 0.11)),
            TextoMesa('+${nv + 1}% no lucro', u: u, x: 554, cap: 216, tam: 39.5, peso: FontWeight.w400, cor: const Color(0xFF45BE7F), larg: 300, alinha: Alignment.center),
          ],
          Positioned(
            left: 38 * u,
            top: 283 * u,
            child: Stack(alignment: Alignment.center, children: [
              BarraCopiasMesa(u: u, frac: s.fracCopias, larg: 897, altura: 60, cheia: s.pronta || max),
              Text(max ? 'SETUP COMPLETO' : (s.tsMesa > 0 ? '${s.textoCopias} SETUPS + T\$ ${milharLiga(s.tsMesa)}' : '${s.textoCopias} SETUPS'), textScaler: TextScaler.noScaling, style: letraMesa(34 * u, s.pronta || max ? const Color(0xFF65400C) : brancoMesa, s.pronta || max ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// As luzes do nível: uma acesa para cada nível. [nova] (0 a 1) acende a última aos poucos.
class LuzesNivel extends StatelessWidget {
  const LuzesNivel({super.key, required this.u, required this.nivel, this.total = 5, this.nova = 1});
  final double u, nova;
  final int nivel, total;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size((total * 68 - 20) * u, 48 * u), painter: _PintorLuzes(u, nivel, total, nova));
}

class _PintorLuzes extends CustomPainter {
  const _PintorLuzes(this.u, this.nivel, this.total, this.nova);
  final double u, nova;
  final int nivel, total;

  @override
  void paint(Canvas c, Size z) {
    for (var i = 0; i < total; i++) {
      final o = Offset((24 + i * 68.2) * u, 24 * u), luz = i < nivel - 1 ? 1.0 : (i == nivel - 1 ? nova : 0.0);
      c.drawCircle(o, 22 * u, Paint()..color = const Color(0xFF293F7B));
      c.drawCircle(o, 22.5 * u, Paint()..style = PaintingStyle.stroke..strokeWidth = 4 * u..color = const Color(0xFF3E5896));
      if (luz <= 0) continue;
      c.drawCircle(o, 25 * u, Paint()..color = const Color(0xFFEEA529).withValues(alpha: 0.55 * luz)..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u));
      c.drawCircle(o, 22 * u, Paint()..color = const Color(0xFFBD7C1E).withValues(alpha: luz));
      c.drawCircle(o, 22.5 * u, Paint()..style = PaintingStyle.stroke..strokeWidth = 4 * u..color = const Color(0xFFF1BA46).withValues(alpha: luz));
      c.drawCircle(o, 16.5 * u, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFFBE0), const Color(0xFFFCD052), const Color(0xFFEFAA31)].map((x) => x.withValues(alpha: luz)).toList(), stops: const [0, 0.6, 1]).createShader(Rect.fromCircle(center: o, radius: 16.5 * u)));
    }
  }

  @override
  bool shouldRepaint(_PintorLuzes o) => o.nivel != nivel || o.nova != nova || o.u != u;
}

/// A mesa está cheia: em qual monitor a carta entra?
class _QualMonitor extends StatelessWidget {
  const _QualMonitor({required this.mesa});
  final List<Map<String, dynamic>?> mesa;

  @override
  Widget build(BuildContext context) {
    final u = min(MediaQuery.sizeOf(context).width, 460.0) / 1125;
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: 973 * u,
          child: CaixaMesa(
            u: u,
            ouro: true,
            child: Padding(
              padding: EdgeInsets.fromLTRB(34 * u, 40 * u, 34 * u, 20 * u),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('QUAL SETUP SAI DA MESA?', textScaler: TextScaler.noScaling, style: letraMesa(42 * u, ouroMesa)),
                SizedBox(height: 28 * u),
                for (final (i, s) in mesa.indexed)
                  if (s != null) Padding(padding: EdgeInsets.only(bottom: 20 * u), child: _LinhaTroca(key: Key('sai_$i'), u: u, s: s, marcada: false, aoTocar: () => Navigator.of(context).pop(i))),
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('CANCELAR', textScaler: TextScaler.noScaling, style: letraMesa(36 * u, cinzaAzul))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Toque em EVOLUIR: mostra o preço (setups repetidos + T$ de prêmios) e, confirmado, o servidor cobra, sobe o nível e a festa aparece.
/// Só se evolui jogando: nunca custa Ticker Coins.
Future<void> evoluirCarta(BuildContext context, MesaDados m, Map<String, dynamic> s) async {
  final ts = s.tsMesa;
  if (ts > 0) {
    final ok = await showDialog<bool>(context: context, barrierColor: const Color(0xCC050914), builder: (_) => _PrecoEvoluir(s: s, saldo: m.saldoTs));
    if (ok != true || !context.mounted) return;
  }
  if (!await m.enviar(context, '/setups/evoluir', {'id': s['id'], if (ts > 0) 'ts': ts}) || !context.mounted) return;
  final nova = m.carta('${s['id']}') ?? s;
  await showGeneralDialog<void>(
    context: context,
    barrierColor: const Color(0xFC122251),
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, __, ___) => EvoluiuTela(carta: nova),
  );
}

/// Quanto custa evoluir. Devolve true (evoluir) ou null/false (desistiu, ou ainda falta T$).
class _PrecoEvoluir extends StatelessWidget {
  const _PrecoEvoluir({required this.s, required this.saldo});
  final Map<String, dynamic> s;
  final int? saldo;

  @override
  Widget build(BuildContext context) {
    final u = min(MediaQuery.sizeOf(context).width, 460.0) / 1125, ts = s.tsMesa, falta = saldo == null ? 0 : max(0, ts - saldo!);
    Widget custo(String arte, String valor, String nome) => Expanded(
          child: Column(children: [
            Image.asset(arte, width: 170 * u, height: 150 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
            SizedBox(height: 10 * u),
            FittedBox(fit: BoxFit.scaleDown, child: Text(valor, textScaler: TextScaler.noScaling, style: letraMesa(64 * u, brancoMesa))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(nome, textScaler: TextScaler.noScaling, style: letraMesa(34 * u, cinzaAzul, FontWeight.w400))),
          ]),
        );
    Widget linha(String t, double tam, Color cor, {Key? key}) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(t, key: key, textScaler: TextScaler.noScaling, style: letraMesa(tam * u, cor, FontWeight.w500)));
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          key: const Key('evoluir_preco'),
          width: 973 * u,
          child: CaixaMesa(
            u: u,
            ouro: true,
            child: Padding(
              padding: EdgeInsets.fromLTRB(44 * u, 48 * u, 44 * u, 24 * u),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(s.nomeMesa, textScaler: TextScaler.noScaling, style: letraMesa(52 * u, ouroMesa))),
                linha('Nível ${s.nivelMesa} para ${s.nivelMesa + 1}   ·   +${s.nivelMesa + 1}% no lucro', 38, const Color(0xFF45BE7F)),
                SizedBox(height: 40 * u),
                Row(children: [custo('assets/passe/ic_cartas.webp', '${s.custoMesa}', 'setups repetidos'), SizedBox(width: 24 * u), custo('assets/moedas/ts.webp', milharLiga(ts), 'T\$ de prêmios')]),
                SizedBox(height: 34 * u),
                if (saldo != null)
                  linha(falta > 0 ? 'Você tem T\$ ${milharLiga(saldo!)} de prêmios. Faltam ${milharLiga(falta)}.' : 'Você tem T\$ ${milharLiga(saldo!)} de prêmios', 38, falta > 0 ? vermelhoMesa : brancoMesa, key: const Key('evoluir_saldo')),
                SizedBox(height: 8 * u),
                linha(falta > 0 ? 'Ganhe T\$ nos cofres, na liga e no Passe.' : 'O saldo das batalhas não muda.', 32, cinzaAzul),
                SizedBox(height: 34 * u),
                BotaoOuroMesa(falta > 0 ? 'ENTENDI' : 'EVOLUIR', key: const Key('evoluir_ok'), u: u, seta: falta == 0, aoTocar: () => Navigator.of(context).pop(falta == 0)),
                if (falta == 0) TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('AGORA NÃO', textScaler: TextScaler.noScaling, style: letraMesa(36 * u, cinzaAzul))) else SizedBox(height: 24 * u),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// PLANO A / B / C na tela de procurar adversário: as cartas só são travadas quando a partida começa.
class TrocaPlano extends StatefulWidget {
  const TrocaPlano({super.key, required this.api, required this.u});
  final Api api;
  final double u; // pontos de tela por ponto da arte

  @override
  State<TrocaPlano> createState() => _TrocaPlanoState();
}

class _TrocaPlanoState extends State<TrocaPlano> {
  late final _m = MesaDados(widget.api)..carregar();

  @override
  void dispose() {
    _m.dispose();
    super.dispose();
  }

  void _escolher(int i) {
    if (i == _m.plano) return;
    if (i >= _m.planos.length || _m.planos[i].length < 3) {
      avisar(context, 'O ${nomesPlano[i]} ainda não tem 3 setups. Monte em Minha Mesa.', tom: TomAviso.trancado);
      return;
    }
    _m.enviar(context, '/setups/deck', {'n': i});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _m,
        builder: (_, __) {
          if (_m.d == null) return const SizedBox.shrink();
          final u = widget.u;
          return SizedBox(
            width: 1061 * u,
            child: Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) SizedBox(width: 37 * u),
                Expanded(
                  child: BotaoResultado(
                    key: Key('busca_plano_$i'),
                    u: u,
                    alt: 108,
                    cor: i == _m.plano ? CorResultado.ouro : CorResultado.noite,
                    aoTocar: () => _escolher(i),
                    child: Text(nomesPlano[i], textScaler: TextScaler.noScaling, style: barlow(46 * u, forte: true, cor: i == _m.plano ? const Color(0xFF56360F) : (i < _m.planos.length && _m.planos[i].length >= 3 ? const Color(0xFFF0F3F8) : const Color(0xFF97A7BF)))),
                  ),
                ),
              ],
            ]),
          );
        },
      );
}
