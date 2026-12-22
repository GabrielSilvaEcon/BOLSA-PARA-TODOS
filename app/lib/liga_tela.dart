import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'cofres.dart' show abrirCofre, arteCofre;
import 'efeitos_home.dart' show Efeitos;
import 'mesa_pecas.dart' show BotaoOuroMesa, Confere, letraMesa;
import 'navegacao.dart' show abrirAba, saldoMudou;
import 'setups.dart' show revelarFragmentos, revelarSetup;
import 'som.dart';

/// Caminho da liga: a linha do gráfico sobe do Bronze até a Lenda e a cada 100 troféus há uma plataforma com prêmio.
/// Tudo medido na arte aprovada (1125 x 2000); `u` é o tamanho na tela de 1 ponto da arte. As regras e a entrega ficam no servidor.
const _pasta = 'assets/liga/';
const _ouro = Color(0xFFEBC264), _branco = Color(0xFFF8FAFD), _rodape = Color(0xFF132033);
const _xEsq = 286.0, _xDir = 842.0, _passo = 248.0;
const _idsLiga = ['bronze', 'prata', 'ouro', 'platina', 'diamante', 'lenda'];
const _nomesLiga = {'comum': 'Cofre comum', 'raro': 'Cofre raro', 'epico': 'Cofre épico', 'lendario': 'Cofre lendário'};

String milharLiga(num n) => '${n.round()}'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');

/// Tempo que falta para a temporada acabar: "9D 4H" ou, no último dia, "5H 20M".
String restanteLiga(num? seg) {
  final s = (seg ?? 0).toInt().clamp(0, 99999999);
  final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
  return d > 0 ? '${d}D ${h}H' : '${h}H ${m}M';
}

/// Um ponto do caminho.
class _No {
  const _No(this.i, this.m, this.liga, this.portal, this.premio, this.pego, this.pode);
  final int i, m, liga;
  final bool portal, pego, pode;
  final Map? premio;
  bool get esq => i.isEven;
  double get x => esq ? _xEsq : _xDir;
}

class LigaTela extends StatefulWidget {
  const LigaTela({super.key, required this.api, required this.t, required this.rosto, this.aoJogar});
  final Api api;
  final Map<String, dynamic> t; // resposta de /trofeus
  final Widget rosto; // o rosto que o jogador escolheu como avatar
  final VoidCallback? aoJogar;

  @override
  State<LigaTela> createState() => _LigaTelaState();
}

class _LigaTelaState extends State<LigaTela> {
  ScrollController? _rol;
  late Map? _caminho = widget.t['caminho'] as Map?;
  int? _ocupado; // marco sendo resgatado

  Map get _jogo => ((widget.t['jogos'] as Map?)?['trade'] as Map?) ?? const {};
  int get _trofeus => ((_jogo['t'] as num?) ?? 0).toInt();
  Map get _divisao => (_jogo['divisao'] as Map?) ?? const {};

  /// Começa no 0 (entrada do Bronze, sem prêmio) e segue os pontos que o servidor manda.
  List<_No> get _nos {
    final p = (_caminho?['passos'] as List?) ?? const [];
    return [
      const _No(0, 0, 0, true, null, false, false),
      for (final (k, x) in p.cast<Map>().indexed)
        _No(k + 1, (x['m'] as num).toInt(), (x['liga'] as num).toInt(), x['portal'] == true, x['premio'] as Map?, x['pego'] == true, x['pode'] == true),
    ];
  }

  @override
  void dispose() {
    _rol?.dispose();
    super.dispose();
  }

  Future<void> _resgatar(_No n) async {
    if (_ocupado != null) return;
    setState(() => _ocupado = n.m);
    Map<String, dynamic>? r;
    try {
      final pedido = widget.api.post('/trofeus/resgatar', {'marco': n.m});
      final pr = n.premio ?? const {};
      if (pr['tipo'] == 'cofre') {
        final rar = '${pr['raridade']}';
        r = await abrirCofre(context, widget.api, raridade: rar, nome: _nomesLiga[rar] ?? 'Cofre', pedido: pedido);
      } else {
        r = await pedido;
        if (!mounted) return;
        if (r['fragmentos'] is Map) {
          await revelarFragmentos(context, r['fragmentos'] as Map);
          if (r['setup'] is Map && mounted) {
            await revelarSetup(context, (r['setup'] as Map).cast<String, dynamic>(), titulo: '🔓 CARTA LIBERADA!', abrirMesa: _irMesa);
          }
        } else {
          Som.tocar('moeda');
          await _mostrarPremio(context, r);
        }
        saldoMudou.value++;
      }
    } catch (e) {
      Som.tocar('erro');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    }
    if (!mounted) return;
    final novo = r?['caminho'];
    setState(() {
      _ocupado = null;
      if (novo is Map) _caminho = novo;
    });
  }

  void _irMesa() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    abrirAba(5);
  }

  void _verPartidas() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (_) => _UltimasPartidas(ultimos: ((_jogo['ultimos'] as List?) ?? const []).cast<num>().map((x) => x.toInt()).toList()),
      );

  @override
  Widget build(BuildContext context) {
    final nos = _nos;
    return Scaffold(
      backgroundColor: _rodape,
      body: LayoutBuilder(builder: (context, c) {
        final u = c.maxWidth / 1125;
        final margem = MediaQuery.paddingOf(context);
        final topo = math.max(97 * u, margem.top + 44 * u); // topo da barra (o escudo passa 32 pontos acima)
        final altRodape = 273 * u + margem.bottom;
        final altura = c.maxHeight - altRodape;
        // o mundo: o ponto 0 fica embaixo; `yDe` dá o centro da placa de cada plataforma, em pontos da arte
        final altMundo = math.max((nos.length + 1) * _passo + 620, altura / u);
        double yDe(num i) => altMundo - 72 - i * _passo;
        final pos = _posicao(nos);
        _rol ??= ScrollController(initialScrollOffset: (yDe(pos.$1 + 0.5) * u - altura * 0.74).clamp(0.0, math.max(0.0, altMundo * u - altura)));
        return Column(children: [
          SizedBox(
            height: altura,
            child: Stack(children: [
              Positioned.fill(child: _Cenarios(rol: _rol!, nos: nos, u: u, yDe: yDe, altura: altura)),
              Positioned.fill(
                child: SingleChildScrollView(
                  key: const Key('liga_caminho'),
                  controller: _rol,
                  physics: const ClampingScrollPhysics(),
                  child: SizedBox(
                    height: altMundo * u,
                    width: c.maxWidth,
                    child: AnimatedBuilder(
                      animation: _rol!,
                      builder: (_, __) {
                        // só desenha o que está perto da tela
                        final off = _rol!.hasClients ? _rol!.offset : _rol!.initialScrollOffset;
                        int idx(double y) => ((altMundo - 72 - y / u) / _passo).floor();
                        final i0 = math.max(0, idx(off + altura) - 2), i1 = math.min(nos.length - 1, idx(off) + 2);
                        return Stack(clipBehavior: Clip.none, children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _Linha(u: u, y0: yDe(0), i0: math.max(0, i0 - 1), i1: i1, aceso: pos.$1 + pos.$2, ultimo: nos.length - 1)),
                          ),
                          for (var i = i1; i >= i0; i--) ..._plataforma(nos[i], nos, u, yDe(i)),
                          _voce(u, pos, yDe),
                        ]);
                      },
                    ),
                  ),
                ),
              ),
              Positioned(left: 55 * u, top: topo - 32 * u, width: 1015 * u, height: 220 * u, child: _barra(u)),
              Positioned(
                left: 55 * u,
                top: topo + 196 * u,
                child: Semantics(
                  button: true,
                  label: 'Voltar',
                  child: Pressionavel(
                    aoTocar: () => Navigator.of(context).maybePop(),
                    child: Container(
                      key: const Key('liga_voltar'),
                      width: 92 * u,
                      height: 92 * u,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xD9162740), border: Border.all(color: const Color(0xFFD0A85B), width: 4 * u)),
                      child: Icon(Icons.arrow_back_rounded, size: 54 * u, color: _branco),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          Container(
            height: altRodape,
            width: double.infinity,
            alignment: Alignment.topCenter,
            decoration: BoxDecoration(color: _rodape, border: Border(top: BorderSide(color: const Color(0xFF354B6D), width: 5 * u))),
            padding: EdgeInsets.only(top: 46 * u),
            child: _botaoJogar(u),
          ),
        ]);
      }),
    );
  }

  /// Onde o jogador está: (ponto de baixo, fração até o próximo). A fração fica longe das pontas para o marcador não cobrir os prêmios.
  (int, double) _posicao(List<_No> nos) {
    var i = 0;
    while (i + 1 < nos.length && nos[i + 1].m <= _trofeus) {
      i++;
    }
    if (i + 1 >= nos.length) return (i, 0.5);
    final f = (_trofeus - nos[i].m) / (nos[i + 1].m - nos[i].m);
    return (i, 0.3 + 0.4 * f.clamp(0.0, 1.0));
  }

  // ---- barra de cima
  Widget _barra(double u) {
    final nivel = ((_divisao['nivel'] as num?) ?? 0).toInt().clamp(0, 5);
    final resta = (widget.t['temporada'] as Map?)?['restante_s'] as num?;
    return Pressionavel(
      aoTocar: _verPartidas,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 0,
          right: 0,
          top: 32 * u,
          height: 160 * u,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22 * u),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF7DC94), Color(0xFFB8803B)]),
              boxShadow: [BoxShadow(color: const Color(0x88000000), blurRadius: 14 * u, offset: Offset(0, 6 * u))],
            ),
            padding: EdgeInsets.all(8 * u),
            child: Container(
              padding: EdgeInsets.all(5 * u),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(15 * u), color: const Color(0xFF17253A)),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11 * u),
                  border: Border.all(color: const Color(0xFF3B5C86), width: 3 * u),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF254166), Color(0xFF182B46)]),
                ),
              ),
            ),
          ),
        ),
        Positioned(left: 12 * u, top: -6 * u, width: 246 * u, height: 222 * u, child: Image.asset('$_pasta''escudo_${_idsLiga[nivel]}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        Positioned(
          left: 268 * u,
          top: 57 * u,
          width: 490 * u,
          height: 50 * u,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('LIGA ${'${_divisao['nome'] ?? 'Bronze'}'.toUpperCase()}', key: const Key('liga_nome'), textScaler: TextScaler.noScaling, style: letraMesa(41 * u, _ouro, FontWeight.w500)),
          ),
        ),
        Positioned(left: 268 * u, top: 113 * u, width: 53 * u, height: 48 * u, child: Image.asset('assets/home3/trofeu.webp', fit: BoxFit.contain)),
        Positioned(
          left: 332 * u,
          top: 106 * u,
          width: 400 * u,
          height: 60 * u,
          child: Align(alignment: Alignment.centerLeft, child: Text(milharLiga(_trofeus), key: const Key('liga_trofeus'), textScaler: TextScaler.noScaling, style: letraMesa(50.5 * u, _branco, FontWeight.w500))),
        ),
        Positioned(
          right: 38 * u,
          top: 81 * u,
          height: 62 * u,
          child: Container(
            padding: EdgeInsets.only(left: 13 * u, right: 26 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(40 * u), color: const Color(0xFF14233A), border: Border.all(color: const Color(0xFF2C4569), width: 2 * u)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(size: Size.square(46 * u), painter: const _Relogio()),
              SizedBox(width: 15 * u),
              Text(restanteLiga(resta), key: const Key('liga_tempo'), textScaler: TextScaler.noScaling, style: letraMesa(38.5 * u, _branco, FontWeight.w500)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _botaoJogar(double u) => Opacity(
        opacity: widget.aoJogar == null ? 0.45 : 1,
        child: Pressionavel(
          aoTocar: widget.aoJogar,
          child: SizedBox(
            key: const Key('liga_jogar'),
            width: 569 * u,
            height: 154 * u,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(child: Image.asset('assets/mesa_trade/botao.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              Text('JOGAR E SUBIR', textScaler: TextScaler.noScaling, style: letraMesa(57 * u, const Color(0xFF14213A))),
            ]),
          ),
        ),
      );

  // ---- uma plataforma com o prêmio
  List<Widget> _plataforma(_No n, List<_No> nos, double u, double cy) {
    final cx = n.x;
    final acesa = n.pego || n.pode || n.m <= _trofeus;
    final travada = !acesa;
    final faltando = travada && (n.i == 0 || nos[n.i - 1].pego || nos[n.i - 1].pode || nos[n.i - 1].m <= _trofeus) ? n.m - _trofeus : 0;
    Widget em(double x, double y, double w, double h, Widget f, {Key? key}) => Positioned(key: key, left: (x - w / 2) * u, top: (y - h / 2) * u, width: w * u, height: h * u, child: f);
    final pr = n.premio;
    final tipo = pr?['tipo'];
    final Widget? arte = switch (tipo) {
      'cofre' => em(cx, cy - 158, 256, 256, Image.asset(arteCofre('${pr!['raridade']}'), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
      'ts' => em(cx, cy - 152, 232, 164, Image.asset('${_pasta}moedas.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
      'fragmentos' => em(cx, cy - 158, 252, 195, Image.asset('assets/passe/ic_cartas.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
      _ => null,
    };
    final escuro = travada ? const ColorFilter.mode(Color(0x26000A1E), BlendMode.srcATop) : null;
    Widget sombra(Widget w) => escuro == null ? w : ColorFiltered(colorFilter: escuro, child: w);
    return [
      em(cx, cy - 43, 405, 193, Image.asset('$_pasta${acesa ? 'plataforma_acesa' : 'plataforma'}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
      if (n.pode)
        em(cx, cy - 165, 470, 470, const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0xCCFFE08A), Color(0x55FFC93C), Color(0x00FFC93C)], stops: [0.2, 0.55, 1])))),
      if (n.portal) ...[
        em(cx, cy - 170, 190, 220, const DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.vertical(top: Radius.circular(200)), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE60C1530), Color(0x000C1530)])))),
        em(cx, cy - 203, 336, 293, sombra(Image.asset('${_pasta}portal.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium))),
        em(cx, cy - 163, 214, 200, sombra(Image.asset('$_pasta''escudo_${_idsLiga[n.liga]}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium))),
        if (tipo == 'avatar' && !n.pego) em(cx - 122, cy - 70, 82, 92, Image.asset('assets/passe/avatar.webp', key: Key('liga_visual_${n.m}'), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
      ],
      if (arte != null) arte,
      if (tipo == 'ts' || tipo == 'fragmentos')
        em(cx, cy - 74, 300, 70, Center(child: _Contornado(tipo == 'ts' ? milharLiga(pr!['valor'] as num) : 'x${pr!['valor']}', u: u, tam: 52, cor: travada ? const Color(0xFFEDEFF3) : Colors.white))),
      // placa com os troféus
      em(
        cx,
        cy,
        176,
        52,
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
          Opacity(opacity: travada ? 0.72 : 1, child: Image.asset('assets/home3/trofeu.webp', width: 43 * u, height: 40 * u, fit: BoxFit.contain)),
          SizedBox(width: 7 * u),
          Text(milharLiga(n.m), key: Key('liga_marco_${n.m}'), textScaler: TextScaler.noScaling, style: letraMesa(38 * u, travada ? const Color(0xFFD9BC83) : const Color(0xFFF9E9BC), FontWeight.w500)),
        ]),
        ),
      ),
      if (travada) em(cx + 126, cy - 62, 47, 62, Image.asset('${_pasta}cadeado.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
      if (n.pego) em(cx + 136, cy - 36, 88, 74, Center(key: Key('liga_pego_${n.m}'), child: _ConfereVerde(tam: 84 * u))),
      if (faltando > 0)
        em(
          cx,
          cy + 61,
          420,
          52,
          Center(
            child: Text.rich(
              TextSpan(children: [const TextSpan(text: 'FALTAM '), TextSpan(text: milharLiga(faltando), style: const TextStyle(color: Color(0xFFF2C355)))]),
              key: const Key('liga_faltam'),
              textScaler: TextScaler.noScaling,
              style: letraMesa(40 * u, Colors.white, FontWeight.w500).copyWith(shadows: [Shadow(color: const Color(0xCC000000), blurRadius: 8 * u), Shadow(color: const Color(0xCC000000), offset: Offset(0, 2 * u), blurRadius: 3 * u)]),
            ),
          ),
        ),
      if (n.pode)
        em(
          cx,
          cy + 92,
          262,
          95,
          _Pulso(
            child: Pressionavel(
              aoTocar: () => _resgatar(n),
              child: Stack(key: Key('liga_resgatar_${n.m}'), alignment: Alignment.center, children: [
                Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(22 * u), boxShadow: [BoxShadow(color: const Color(0x9936D65A), blurRadius: 26 * u)]))),
                Positioned.fill(child: Image.asset('${_pasta}botao_verde.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                if (_ocupado == n.m)
                  SizedBox.square(dimension: 42 * u, child: CircularProgressIndicator(strokeWidth: 5 * u, color: Colors.white))
                else
                  Text('RESGATAR', textScaler: TextScaler.noScaling, style: letraMesa(38.5 * u, Colors.white, FontWeight.w500).copyWith(shadows: [Shadow(color: const Color(0x99003D10), offset: Offset(0, 3 * u))])),
              ]),
            ),
          ),
        ),
    ];
  }

  /// O marcador do jogador em cima da linha.
  Widget _voce(double u, (int, double) pos, double Function(num) yDe) {
    final p = _Linha.ponto(pos.$1, pos.$2, yDe(0));
    final esq = p.dx > (pos.$1.isEven ? 480 : 650); // a etiqueta abre para o lado que não cobre o próximo prêmio
    final caixa = Container(
      height: 82 * u,
      padding: EdgeInsets.only(left: (esq ? 20 : 58) * u, right: (esq ? 58 : 20) * u),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12 * u), color: const Color(0xFF182842), border: Border.all(color: const Color(0xFFC69A4E), width: 4 * u)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('VOCÊ', textScaler: TextScaler.noScaling, style: letraMesa(30 * u, _branco, FontWeight.w500).copyWith(height: 1.05)),
        Text(milharLiga(_trofeus), textScaler: TextScaler.noScaling, style: letraMesa(32 * u, const Color(0xFFF2C355), FontWeight.w500).copyWith(height: 1.05)),
      ]),
    );
    return Positioned(
      left: 0,
      right: 0,
      top: (p.dy - 134) * u,
      height: 134 * u,
      child: IgnorePointer(
        child: _Flutua(
          dist: 7 * u,
          child: Stack(key: const Key('liga_voce'), clipBehavior: Clip.none, children: [
            if (esq) Positioned(right: (1125 - p.dx + 8) * u, top: 14 * u, child: caixa) else Positioned(left: (p.dx + 8) * u, top: 14 * u, child: caixa),
            Positioned(left: (p.dx - 54) * u, top: 0, width: 108 * u, height: 130 * u, child: CustomPaint(painter: _Pino(u))),
            Positioned(left: (p.dx - 45) * u, top: 9 * u, width: 90 * u, height: 90 * u, child: ClipOval(child: ColoredBox(color: const Color(0xFF3E87B5), child: FittedBox(fit: BoxFit.cover, child: widget.rosto)))),
          ]),
        ),
      ),
    );
  }
}

/// Os cenários das ligas: parados atrás do caminho; a troca de um para o outro acompanha a rolagem, na entrada de cada liga.
class _Cenarios extends StatelessWidget {
  const _Cenarios({required this.rol, required this.nos, required this.u, required this.yDe, required this.altura});
  final ScrollController rol;
  final List<_No> nos;
  final double u, altura;
  final double Function(num) yDe;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: rol,
          builder: (_, __) {
            final off = rol.hasClients ? rol.offset : rol.initialScrollOffset;
            // onde começa cada liga na tela, em pixels (de baixo para cima)
            final ini = {for (final n in nos) if (n.portal) n.liga: yDe(n.i) * u - off + 40 * u};
            final meio = 200 * u;
            var base = 0;
            for (final e in ini.entries) {
              if (e.key > base && e.value - meio >= altura) base = e.key;
            }
            Widget img(int l) => Image.asset('$_pasta''fundo_${_idsLiga[l]}.webp', fit: BoxFit.cover, width: double.infinity, height: double.infinity, gaplessPlayback: true, filterQuality: FilterQuality.medium);
            return Stack(fit: StackFit.expand, children: [
              img(base),
              for (final e in ini.entries)
                if (e.key > base && e.value + meio > 0)
                  ShaderMask(
                    key: Key('liga_cenario_${e.key}'),
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [Colors.white, Colors.white, Colors.transparent],
                      stops: [0, ((e.value - meio) / altura).clamp(0.0, 1.0), ((e.value + meio) / altura).clamp(0.001, 1.0)],
                    ).createShader(r),
                    child: img(e.key),
                  ),
            ]);
          },
        ),
      );
}

/// A linha do gráfico: sobe de plataforma em plataforma com o "quique" no meio. Acesa até onde o jogador está, escura dali para cima.
class _Linha extends CustomPainter {
  const _Linha({required this.u, required this.y0, required this.i0, required this.i1, required this.aceso, required this.ultimo});
  final double u, y0, aceso;
  final int i0, i1, ultimo;

  /// Os 4 cantos do trecho que sai da plataforma `i` (medidos na arte), espelhados quando ele sobe da direita para a esquerda.
  static List<Offset> _cantos(int i, double y0) {
    final esq = i.isEven, x = esq ? _xEsq : _xDir, y = y0 - i * _passo, s = esq ? 1.0 : -1.0;
    return [Offset(x + s * 60, y - 42), Offset(x + s * 256, y - 200), Offset(x + s * 299, y - 163), Offset(x + s * 496, y - 306)];
  }

  static Offset ponto(int i, double f, double y0) => _corte(_cantos(i, y0), f).last;

  static List<Offset> _corte(List<Offset> c, double f) {
    var resto = f * _comp(c);
    final out = [c.first];
    for (var k = 1; k < c.length; k++) {
      final d = (c[k] - c[k - 1]).distance;
      if (resto <= d) return out..add(Offset.lerp(c[k - 1], c[k], resto / d)!);
      out.add(c[k]);
      resto -= d;
    }
    return out;
  }

  static double _comp(List<Offset> c) => [for (var k = 1; k < c.length; k++) (c[k] - c[k - 1]).distance].fold(0, (a, b) => a + b);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(u);
    Path traco(List<Offset> p) => Path()..addPolygon(p, false);
    Paint tinta(double l, Color c, [double borra = 0]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l
      ..strokeJoin = StrokeJoin.round
      ..color = c
      ..maskFilter = borra > 0 ? MaskFilter.blur(BlurStyle.normal, borra) : null;
    for (var i = i0; i <= math.min(i1, ultimo); i++) {
      final c = _cantos(i, y0);
      if (aceso < i + 1) {
        final p = traco(c);
        canvas.drawPath(p, tinta(40, const Color(0x55000814), 6));
        canvas.drawPath(p, tinta(36, const Color(0xFF2C4A73)));
        canvas.drawPath(p, tinta(26, const Color(0xFF15253E)));
      }
      if (aceso > i) {
        final p = traco(aceso >= i + 1 ? c : _corte(c, aceso - i));
        canvas.drawPath(p, tinta(58, const Color(0x80FFC24A), 14));
        canvas.drawPath(p, tinta(35, const Color(0xFFF3BE58)));
        canvas.drawPath(p, tinta(25, const Color(0xFFFFE491)));
        canvas.drawPath(p, tinta(9, const Color(0xFFFFF6CF), 2.5));
      }
    }
  }

  @override
  bool shouldRepaint(_Linha o) => o.u != u || o.i0 != i0 || o.i1 != i1 || o.aceso != aceso || o.y0 != y0;
}

class _Pino extends CustomPainter {
  const _Pino(this.u);
  final double u;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(u);
    final ouro = Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF9DE95), Color(0xFFC98F3D)]).createShader(const Rect.fromLTWH(0, 0, 108, 130));
    final p = Path()
      ..addOval(const Rect.fromLTWH(0, 0, 108, 108))
      ..addPolygon(const [Offset(33, 98), Offset(75, 98), Offset(54, 128)], true);
    canvas.drawPath(p, Paint()..color = const Color(0x99000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    canvas.drawPath(p, ouro);
  }

  @override
  bool shouldRepaint(_Pino o) => o.u != u;
}

class _Relogio extends CustomPainter {
  const _Relogio();
  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.width / 46);
    const c = Offset(23, 23);
    canvas.drawCircle(c, 23, Paint()..color = const Color(0xFFDDA54A));
    canvas.drawCircle(c, 17.5, Paint()..color = const Color(0xFFF4F0E6));
    final p = Paint()..color = const Color(0xFF22324C)..strokeWidth = 3.2..strokeCap = StrokeCap.round;
    for (var k = 0; k < 12; k++) {
      final d = Offset(math.cos(k * math.pi / 6), math.sin(k * math.pi / 6));
      canvas.drawLine(c + d * 14, c + d * 15.5, p..strokeWidth = 1.6);
    }
    p.strokeWidth = 3.2;
    canvas.drawLine(c, const Offset(23, 12), p);
    canvas.drawLine(c, const Offset(30, 27), p);
  }

  @override
  bool shouldRepaint(_Relogio o) => false;
}

/// Número branco com contorno escuro, como na arte.
class _Contornado extends StatelessWidget {
  const _Contornado(this.t, {required this.u, required this.tam, required this.cor});
  final String t;
  final double u, tam;
  final Color cor;
  @override
  Widget build(BuildContext context) {
    final e = letraMesa(tam * u, cor, FontWeight.w700);
    return Stack(children: [
      Text(t, textScaler: TextScaler.noScaling, style: letraMesa(tam * u, cor, FontWeight.w700).copyWith(color: null, foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = 9 * u..strokeJoin = StrokeJoin.round..color = const Color(0xFF3A2A1C))),
      Text(t, textScaler: TextScaler.noScaling, style: e),
    ]);
  }
}

class _ConfereVerde extends StatelessWidget {
  const _ConfereVerde({required this.tam});
  final double tam;
  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        Transform.scale(scale: 1.16, child: Confere(tam: tam, cor: const Color(0xFF145A22))),
        Confere(tam: tam * 0.97, cor: const Color(0xFF43CF4F)),
      ]);
}

/// Pulso do botão de resgatar (parado com os efeitos reduzidos).
class _Pulso extends StatefulWidget {
  const _Pulso({required this.child});
  final Widget child;
  @override
  State<_Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<_Pulso> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  @override
  void initState() {
    super.initState();
    if (!Efeitos.reduzidos.value) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: Tween(begin: 1.0, end: 1.06).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)), child: widget.child);
}

class _Flutua extends StatefulWidget {
  const _Flutua({required this.child, required this.dist});
  final Widget child;
  final double dist;
  @override
  State<_Flutua> createState() => _FlutuaState();
}

class _FlutuaState extends State<_Flutua> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  @override
  void initState() {
    super.initState();
    if (!Efeitos.reduzidos.value) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (_, f) => Transform.translate(offset: Offset(0, -widget.dist * Curves.easeInOut.transform(_c.value)), child: f), child: widget.child);
}

/// Prêmio entregue na hora: T$ na Carteira ou um visual novo.
Future<void> _mostrarPremio(BuildContext context, Map r) => showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0xE6050A1C),
      transitionDuration: const Duration(milliseconds: 320),
      transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: f)),
      pageBuilder: (ctx, _, __) {
        final u = MediaQuery.sizeOf(ctx).width / 1125;
        final ts = r['tipo'] == 'ts';
        return Material(
          type: MaterialType.transparency,
          child: Center(
            child: Column(key: const Key('liga_premio'), mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 620 * u,
                height: 470 * u,
                alignment: Alignment.center,
                decoration: const BoxDecoration(gradient: RadialGradient(radius: 0.6, colors: [Color(0xAAFFC93C), Color(0x00FFC93C)])),
                child: Image.asset(ts ? '${_pasta}moedas.webp' : 'assets/passe/avatar.webp', width: 420 * u, height: 420 * u, fit: BoxFit.contain),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 80 * u),
                child: FittedBox(child: _Contornado(ts ? '+${milharLiga(r['valor'] as num)} T\$' : '${r['nome'] ?? 'Visual novo'}', u: u, tam: ts ? 120 : 78, cor: const Color(0xFFFFD97A))),
              ),
              SizedBox(height: 14 * u),
              Text(ts ? 'para a sua Carteira' : 'Visual novo para o seu avatar', textScaler: TextScaler.noScaling, style: letraMesa(44 * u, _branco, FontWeight.w500)),
              SizedBox(height: 70 * u),
              BotaoOuroMesa('CONTINUAR', u: u, aoTocar: () => Navigator.of(ctx).pop()),
            ]),
          ),
        );
      },
    );

/// As últimas partidas online e quanto cada uma mexeu nos troféus (toque na barra de cima).
class _UltimasPartidas extends StatelessWidget {
  const _UltimasPartidas({required this.ultimos});
  final List<int> ultimos;

  @override
  Widget build(BuildContext context) {
    final u = MediaQuery.sizeOf(context).width / 1125;
    final v = ultimos.where((x) => x > 0).length, d = ultimos.where((x) => x < 0).length, saldo = ultimos.fold<int>(0, (a, x) => a + x);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(60 * u, 48 * u, 60 * u, 60 * u + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        color: _rodape,
        borderRadius: BorderRadius.vertical(top: Radius.circular(40 * u)),
        border: Border(top: BorderSide(color: const Color(0xFFD0A85B), width: 5 * u)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ÚLTIMAS PARTIDAS', style: letraMesa(46 * u, _ouro)),
        SizedBox(height: 30 * u),
        if (ultimos.isEmpty)
          Text('Nenhuma ainda. Vença online para subir.', style: letraMesa(38 * u, _branco, FontWeight.w500))
        else ...[
          Wrap(spacing: 18 * u, runSpacing: 18 * u, children: [
            for (final x in ultimos.reversed)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 24 * u, vertical: 12 * u),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * u), color: x > 0 ? const Color(0xFF1F8F4B) : (x < 0 ? const Color(0xFFB33A42) : const Color(0xFF44536F))),
                child: Text(x > 0 ? '+$x' : '$x', style: letraMesa(40 * u, Colors.white)),
              ),
          ]),
          SizedBox(height: 30 * u),
          Text('$v vitória${v == 1 ? '' : 's'} · $d derrota${d == 1 ? '' : 's'} · saldo ${saldo >= 0 ? '+' : ''}$saldo troféus', style: letraMesa(36 * u, const Color(0xFFB8C6DE), FontWeight.w500)),
        ],
      ]),
    );
  }
}
