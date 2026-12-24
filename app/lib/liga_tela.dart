import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'animacoes.dart' show Flutua, Pressionavel, Respira;
import 'api.dart';
import 'cofres.dart' show abrirCofre, arteCofre;
import 'efeitos_home.dart' show Bolhas, Efeitos, LuzNaArte;
import 'mesa_pecas.dart' show Confere, letraMesa;
import 'navegacao.dart' show abrirAba, saldoMudou;
import 'pecas_ouro.dart' show barlow, escalaArte;
import 'personagem/personagem.dart';
import 'procurar.dart' show procurarAdversario;
import 'revelacao.dart' show Premio, revelarPremios;
import 'som.dart';

/// Caminho das ligas: um trilho que sobe da Sardinha até a Baleia. A cada 100 troféus há um prêmio ao lado dele; cada liga é um mundo próprio,
/// que começa na arena dela, depois de uma onda. Medidas da arte aprovada (1449 x 2576): `u` é o tamanho na tela de 1 ponto dela.
/// As alturas do mundo são contadas de baixo para cima. As regras e a entrega ficam no servidor.
const _pasta = 'assets/liga/';
const _ouro = Color(0xFFEBC264), _branco = Color(0xFFF8FAFD), _rodape = Color(0xFF14243B), _marrom = Color(0xFF54300E);
const _passo = 184.0, _meio = 724.5;
const _nomesCofre = {'comum': 'Cofre comum', 'raro': 'Cofre raro', 'epico': 'Cofre épico', 'lendario': 'Cofre lendário'};

/// Uma liga no caminho: a arena (largura e proporção da arte), o metal das bordas e a cor do nome.
class _Liga {
  const _Liga(this.id, this.nome, this.larg, this.prop, this.folga, this.metal, this.letra);
  final String id, nome;

  /// Da arena até o primeiro prêmio (mais, quando ela é larga em cima).
  final double folga;
  final double larg, prop;
  final List<Color> metal;
  final Color letra;
  double get alt => larg * prop;
}

const _ligas = [
  _Liga('bronze', 'SARDINHA', 592, .917, 34, [Color(0xFFE5A67C), Color(0xFFB8693F), Color(0xFF7E4123)], Color(0xFFFFE7D2)),
  _Liga('prata', 'ATUM', 740, .917, 40, [Color(0xFFC9D3DE), Color(0xFF8796A8), Color(0xFF4E5C70)], Color(0xFFF3F7FC)),
  _Liga('ouro', 'PEIXE-ESPADA', 790, .892, 100, [Color(0xFFF6D88B), Color(0xFFC98F3C), Color(0xFF87571D)], Color(0xFFFFF3CF)),
  _Liga('platina', 'TUBARÃO', 740, 1.05, 44, [Color(0xFF9FB2C4), Color(0xFF5B7086), Color(0xFF2C3D50)], Color(0xFFEFF6FC)),
  _Liga('diamante', 'ORCA', 740, 1.05, 96, [Color(0xFFE2F8FC), Color(0xFF8CCBD9), Color(0xFF3F8798)], Color(0xFFFFFFFF)),
  _Liga('lenda', 'BALEIA', 790, 1.041, 44, [Color(0xFFFFE39A), Color(0xFFCB9438), Color(0xFF6B4512)], Color(0xFFFFF1C4)),
];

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
}

/// Onde cada coisa fica, em pontos da arte contados do pé do mundo para cima. O trecho em que o jogador está é mais comprido, para o rosto caber.
class _Mapa {
  _Mapa(List<_No> nos, this.pos) {
    var y = 0.0;
    for (final n in nos) {
      final veio = n.i - 1 == pos; // o jogador está no trecho que chega aqui
      if (n.i == 0) {
        y = 137; // a faixa da Sardinha
      } else if (n.portal) {
        y += 406;
        if (veio) voce = y - 206;
      } else {
        final antes = nos[n.i - 1], topo = antes.portal ? topoArena(antes.liga, y) : y;
        y = topo + (antes.portal ? _ligas[antes.liga].folga : _passo) + (veio ? (antes.portal ? 270 : 190) : 0);
        if (veio) voce = antes.portal ? topo + 128 : (n.i.isEven ? y - 230 : (topo + y) / 2 - 4); // prêmio à direita: mais abaixo, para a plaquinha não cobrir
      }
      ys.add(y);
      if (n.portal) portais[n.liga] = y;
    }
    final fim = nos.last.portal ? topoArena(nos.last.liga, y) : y;
    if (pos == nos.length - 1) voce = fim + 190;
    alto = math.max(fim, voce) + 620;
  }
  final int pos;
  final ys = <double>[];
  final portais = <int, double>{};
  double voce = 0, alto = 0;

  static double peArena(int liga, double y) => liga == 0 ? y - 63 : y - 26;
  static double topoArena(int liga, double y) => peArena(liga, y) + _ligas[liga].alt;

  /// Onde o mundo da liga começa: no meio da onda, logo abaixo da arena.
  double comeco(int liga) => liga == 0 ? -400 : portais[liga]! - 185;
}

/// Abre a tela da liga (lê os troféus antes). `personagem` = o avatar escolhido pelo jogador.
Future<void> abrirLiga(BuildContext context, Api api, Object? personagem) async {
  try {
    final t = await api.get('/trofeus');
    if (!context.mounted) return;
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        builder: (ctx) => LigaTela(
            api: api,
            t: t,
            rosto: PersonagemFigura(cfg: personagemDe(personagem), tamanho: 65, busto: true),
            aoJogar: () {
              Navigator.of(ctx).pop();
              procurarAdversario(context, api);
            })));
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível abrir as divisões. Tente de novo.')));
  }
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

class _LigaTelaState extends State<LigaTela> with SingleTickerProviderStateMixin {
  /// O relógio do mar: ondas, bolhas, a luz correndo no trilho e o brilho dos prêmios prontos.
  late final _mar = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  ScrollController? _rol;
  late Map? _caminho = widget.t['caminho'] as Map?;
  int? _ocupado; // marco sendo resgatado

  Map get _jogo => ((widget.t['jogos'] as Map?)?['trade'] as Map?) ?? const {};
  int get _trofeus => ((_jogo['t'] as num?) ?? 0).toInt();
  Map get _divisao => (_jogo['divisao'] as Map?) ?? const {};

  /// Começa no 0 (entrada da Sardinha, sem prêmio) e segue os pontos que o servidor manda.
  List<_No> get _nos {
    final p = (_caminho?['passos'] as List?) ?? const [];
    return [
      const _No(0, 0, 0, true, null, false, false),
      for (final (k, x) in p.cast<Map>().indexed)
        _No(k + 1, (x['m'] as num).toInt(), (x['liga'] as num).toInt().clamp(0, _ligas.length - 1), x['portal'] == true, x['premio'] as Map?, x['pego'] == true, x['pode'] == true),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Efeitos.ligados(context)) {
      _mar.stop();
    } else if (!_mar.isAnimating) {
      _mar.repeat();
    }
  }

  @override
  void dispose() {
    _mar.dispose();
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
        r = await abrirCofre(context, widget.api, raridade: rar, nome: _nomesCofre[rar] ?? 'Cofre', pedido: pedido);
      } else {
        r = await pedido;
        if (!mounted) return;
        await revelarPremios(context, Premio.da(r), abrirMesa: _irMesa, api: widget.api);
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
    final nos = _nos, mapa = _Mapa(nos, nos.lastIndexWhere((n) => n.m <= _trofeus));
    return MediaQuery.withNoTextScaling(
      child: Scaffold(
        backgroundColor: _rodape,
        body: LayoutBuilder(builder: (context, c) {
          final u = escalaArte(c.maxWidth), x0 = (c.maxWidth - 1449 * u) / 2, margem = MediaQuery.paddingOf(context);
          final desce = math.max(0.0, margem.top - 14 * u), altRodape = 141 * u + margem.bottom, altura = c.maxHeight - altRodape;
          final alto = math.max(mapa.alto * u, altura);
          _rol ??= ScrollController(initialScrollOffset: altura - mapa.voce * u > altura * .36 ? alto - altura : (alto - mapa.voce * u - altura * .56).clamp(0.0, alto - altura)); // no começo do caminho, o pé do mundo aparece inteiro
          return Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: altura,
              child: SingleChildScrollView(
                key: const Key('liga_caminho'),
                controller: _rol,
                physics: const ClampingScrollPhysics(),
                child: SizedBox(
                  height: alto,
                  width: c.maxWidth,
                  child: AnimatedBuilder(
                    animation: _rol!,
                    builder: (_, __) {
                      // só monta o que está perto da tela
                      final off = _rol!.hasClients ? _rol!.offset : _rol!.initialScrollOffset;
                      final baixo = (alto - off - altura) / u - 420, cima = (alto - off) / u + 420;
                      bool perto(double a, double b) => b >= baixo && a <= cima;
                      final perL = [for (final l in mapa.portais.keys) if (perto(mapa.comeco(l), (mapa.portais.containsKey(l + 1) ? mapa.comeco(l + 1) : alto / u) + 200)) l];
                      return Stack(clipBehavior: Clip.none, children: [
                        for (final l in perL) _mundo(l, mapa, u, alto),
                        for (final l in perL)
                          if (l > 0) Positioned(left: 0, right: 0, top: alto - (mapa.portais[l]! + 205) * u, height: 535 * u, child: IgnorePointer(child: _onda(u))),
                        for (final l in perL) _bordas(l, mapa, u, alto),
                        Positioned.fill(child: CustomPaint(painter: _Trilho(u, x0, mapa.ys.first + 200, nos.last.portal ? _Mapa.topoArena(nos.last.liga, mapa.ys.last) : mapa.ys.last, mapa.voce, baixo, cima))),
                        if (Efeitos.ligados(context)) Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _LuzTrilho(_mar, u, x0, mapa.ys.first + 200, mapa.voce - 90, baixo, cima))))),
                        for (final n in nos)
                          if (n.portal && perto(mapa.ys[n.i] - 200, mapa.ys[n.i] + 900)) ..._portal(n, u, x0, alto, mapa.ys[n.i]),
                        for (final n in nos)
                          if (!n.portal && perto(mapa.ys[n.i] - 200, mapa.ys[n.i] + 200)) ..._premio(n, u, x0, alto, mapa.ys[n.i]),
                        _voce(u, x0, alto, mapa.voce, _faltam(nos)),
                      ]);
                    },
                  ),
                ),
              ),
            ),
            if (Efeitos.ligados(context)) Positioned(left: 0, right: 0, top: 0, height: altura, child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: Bolhas(_mar, quantas: 18))))),
            Positioned(left: 0, right: 0, top: 0, height: 250 * u + desce, child: _topo(u, x0, desce)),
            Positioned(left: 0, right: 0, bottom: 0, height: altRodape, child: DecoratedBox(decoration: BoxDecoration(color: _rodape, border: Border(top: BorderSide(color: const Color(0xFFCF9E50), width: 7 * u))))),
            Positioned(left: x0 + 336 * u, bottom: margem.bottom + 38 * u, width: 777 * u, height: 173 * u, child: _botaoJogar(u)),
          ]);
        }),
      ),
    );
  }

  /// Troféus até o próximo prêmio novo (quem caiu ainda pode pegar os do recorde: esses não contam).
  int _faltam(List<_No> nos) {
    for (final n in nos) {
      if (n.m > _trofeus && !n.pego && !n.pode) return n.m - _trofeus;
    }
    return 0;
  }

  // ---- o mundo de cada liga
  Widget _mundo(int l, _Mapa m, double u, double alto) {
    final de = m.comeco(l), ate = m.portais.containsKey(l + 1) ? m.comeco(l + 1) : alto / u, liga = _ligas[l];
    return Positioned(
      key: Key('liga_mundo_$l'),
      left: 0,
      right: 0,
      top: alto - ate * u,
      height: (ate - math.max(de, 0)) * u,
      child: Image.asset('${_pasta}mundo_${liga.id}.webp', fit: BoxFit.cover, alignment: Alignment.bottomCenter, gaplessPlayback: true, filterQuality: FilterQuality.medium),
    );
  }

  /// A onda entre dois mundos, balançando (um pouco mais larga que a tela, para a ponta nunca aparecer).
  Widget _onda(double u) => ClipRect(
        clipper: const _SoLados(),
        child: AnimatedBuilder(
          animation: _mar,
          child: Image.asset('${_pasta}onda.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
          builder: (_, f) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.translationValues(22 * u * math.sin(_mar.value * 4 * math.pi), 9 * u * math.sin(_mar.value * 6 * math.pi), 0)..scaleByDouble(1.04, 1, 1, 1),
            child: f,
          ),
        ),
      );

  Widget _bordas(int l, _Mapa m, double u, double alto) {
    final de = math.max(m.comeco(l), 0.0), ate = m.portais.containsKey(l + 1) ? m.comeco(l + 1) : alto / u;
    return Positioned(left: 0, right: 0, top: alto - ate * u, height: (ate - de) * u, child: IgnorePointer(child: CustomPaint(painter: _Bordas(u, _ligas[l].metal))));
  }

  // ---- barra de cima
  Widget _topo(double u, double x0, double desce) {
    final resta = (widget.t['temporada'] as Map?)?['restante_s'] as num?;
    final nome = 'LIGA ${'${_divisao['nome'] ?? 'Sardinha'}'.toUpperCase()}';
    Widget capsula(double x, double w, List<Widget> f) => Positioned(
          left: x0 + x * u,
          top: 159 * u + desce,
          width: w * u,
          height: 78 * u,
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(39 * u), color: const Color(0xFF13253D), border: Border.all(color: const Color(0xFFD9AC5C), width: 5 * u), boxShadow: [BoxShadow(color: const Color(0x77000000), blurRadius: 8 * u, offset: Offset(0, 5 * u))]),
            child: Padding(padding: EdgeInsets.symmetric(horizontal: 18 * u, vertical: 6 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: f))),
          ),
        );
    return Stack(children: [
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Topo(u, x0, desce)))),
      Positioned(
        left: x0 + 300 * u,
        top: desce,
        width: 850 * u,
        height: 235 * u,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _verPartidas,
          child: Align(
            alignment: const Alignment(0, -.2),
            child: SizedBox(
              width: 690 * u,
              height: 110 * u,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ShaderMask(
                  shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE9AE), Color(0xFFD9A24C)], stops: [.25, .8]).createShader(r),
                  child: Text(nome, key: const Key('liga_nome'), style: barlow(94 * u, forte: true)),
                ),
              ),
            ),
          ),
        ),
      ),
      capsula(476, 214, [
        Image.asset('assets/inicio/trofeu.webp', height: 48 * u, filterQuality: FilterQuality.medium),
        SizedBox(width: 12 * u),
        Text(milharLiga(_trofeus), key: const Key('liga_trofeus'), style: barlow(48 * u, forte: true, cor: const Color(0xFFF0CB74))),
      ]),
      capsula(723, 250, [
        CustomPaint(size: Size.square(50 * u), painter: const _Relogio()),
        SizedBox(width: 14 * u),
        Text(restanteLiga(resta), key: const Key('liga_tempo'), style: barlow(46 * u, forte: true)),
      ]),
      Positioned(
        left: 0,
        top: 40 * u + desce,
        width: x0 + 225 * u,
        height: 156 * u,
        child: Semantics(
          button: true,
          label: 'Voltar',
          child: Pressionavel(
            key: const Key('liga_voltar'),
            aoTocar: () => Navigator.of(context).maybePop(),
            child: Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(right: 82 * u), child: CustomPaint(size: Size(46 * u, 72 * u), painter: _SetaVoltar(u)))),
          ),
        ),
      ),
    ]);
  }

  Widget _botaoJogar(double u) => Opacity(
        opacity: widget.aoJogar == null ? 0.45 : 1,
        child: Pressionavel(
          aoTocar: widget.aoJogar,
          child: Stack(key: const Key('liga_jogar'), alignment: Alignment.center, children: [
            Positioned.fill(child: Image.asset('${_pasta}jogar.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
            if (widget.aoJogar != null) Positioned.fill(child: LuzNaArte('${_pasta}jogar.webp', t: _mar, vezes: 3)),
            Text('JOGAR E SUBIR', style: barlow(76 * u, forte: true, cor: _marrom)),
          ]),
        ),
      );

  Widget _resgate(_No n, double u) => Respira(
        child: Pressionavel(
          aoTocar: () => _resgatar(n),
          child: Stack(key: Key('liga_resgatar_${n.m}'), alignment: Alignment.center, children: [
            Positioned.fill(child: CustomPaint(painter: _Verde(u))),
            if (_ocupado == n.m)
              SizedBox.square(dimension: 40 * u, child: CircularProgressIndicator(strokeWidth: 5 * u, color: Colors.white))
            else
              Padding(padding: EdgeInsets.symmetric(horizontal: 12 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text('RESGATAR', style: barlow(40 * u, forte: true).copyWith(shadows: [Shadow(color: const Color(0x99003D10), offset: Offset(0, 3 * u))])))),
          ]),
        ),
      );

  // ---- um prêmio: a placa dos troféus no trilho e o cartão ao lado, uma vez de cada lado
  List<Widget> _premio(_No n, double u, double x0, double alto, double y) {
    final aceso = n.pego || n.pode || n.m <= _trofeus, esq = n.i.isOdd;
    Widget em(double x, double dy, double w, double h, Widget f, {Key? key}) => Positioned(key: key, left: x0 + (x - w / 2) * u, top: alto - (y - dy + h / 2) * u, width: w * u, height: h * u, child: f);
    final pr = n.premio, tipo = pr?['tipo'], cx = esq ? 449.0 : 1000.0;
    final arte = switch (tipo) { 'cofre' => arteCofre('${pr!['raridade']}'), 'ts' => 'assets/inicio/notas.webp', 'fragmentos' => 'assets/passe/ic_cartas.webp', _ => null };
    final texto = switch (tipo) { 'ts' => 'T\$ ${milharLiga(pr!['valor'] as num)}', 'fragmentos' => 'x${pr!['valor']}', _ => null };
    return [
      if (n.pode) em(cx, 0, 440, 400, const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0xE6FFE08A), Color(0x66FFC93C), Color(0x00FFC93C)], stops: [.35, .62, 1]))))),
      if (n.pode) em(cx, 0, 520, 520, IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _RaiosPremio(_mar))))),
      em(cx + (esq ? 14 : -14), 0, 284, 226, CustomPaint(painter: _CartaoPremio(u, esq, n.pode))),
      if (arte != null)
        em(
          cx,
          texto == null ? (n.pode ? -14 : 0) : (n.pode ? -44 : -20),
          180,
          texto == null ? 172 : (n.pode ? 118 : 136),
          n.pego
              ? ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x8A2A3448), BlendMode.srcATop), child: Image.asset(arte, fit: BoxFit.contain, filterQuality: FilterQuality.medium))
              : Image.asset(arte, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
        ),
      if (texto != null)
        em(cx, n.pode ? 42 : 76, 224, n.pode ? 46 : 50, FittedBox(fit: BoxFit.scaleDown, child: Text(texto, style: barlow(41 * u, forte: true, cor: n.pode ? _marrom : (n.pego ? const Color(0xFFA9B2BF) : Colors.white))))),
      if (n.pego) em(cx, -14, 96, 84, Center(key: Key('liga_pego_${n.m}'), child: _ConfereVerde(tam: 84 * u))),
      if (!aceso) em(cx + 112, -98, 46, 60, Image.asset('${_pasta}cadeado.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
      if (n.pode) em(cx, 109, 206, 70, _resgate(n, u)),
      em(_meio, 0, 146, 64, _placa(n, u, aceso)),
    ];
  }

  Widget _placa(_No n, double u, bool aceso) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32 * u),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: aceso ? const [Color(0xFF8A5531), Color(0xFF6B3D20)] : const [Color(0xFF33445C), Color(0xFF25344A)]),
          border: Border.all(color: aceso ? const Color(0xFFD9A066) : const Color(0xFF9AAABD), width: 5 * u),
          boxShadow: [BoxShadow(color: const Color(0x88000000), blurRadius: 8 * u, offset: Offset(0, 5 * u))],
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 13 * u, vertical: 5 * u),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/inicio/trofeu.webp', height: 38 * u, filterQuality: FilterQuality.medium),
              SizedBox(width: 6 * u),
              Text(milharLiga(n.m), key: Key('liga_marco_${n.m}'), style: barlow(37 * u, forte: true)),
            ]),
          ),
        ),
      );

  // ---- a entrada de uma liga: a arena, a placa com o nome e os troféus dela
  List<Widget> _portal(_No n, double u, double x0, double alto, double y) {
    final l = _ligas[n.liga], entrou = n.i == 0 || n.pego || n.pode || n.m <= _trofeus, pe = _Mapa.peArena(n.liga, y);
    final larg = l.nome.length > 8 ? 560.0 : 428.0;
    Widget em(double x, double dy, double w, double h, Widget f, {Key? key}) => Positioned(key: key, left: x0 + (x - w / 2) * u, top: alto - (y - dy + h / 2) * u, width: w * u, height: h * u, child: f);
    final nome = Row(mainAxisSize: MainAxisSize.min, children: [
      Text('LIGA ${l.nome}', key: Key('liga_marco_${n.m}_nome'), style: barlow((n.i == 0 ? 52 : 66) * u, forte: true, cor: l.letra).copyWith(shadows: [Shadow(color: const Color(0xB3000000), offset: Offset(0, 4 * u), blurRadius: 5 * u)])),
      if (n.i == 0) Padding(padding: EdgeInsets.only(left: 14 * u), child: _ConfereVerde(tam: 44 * u)),
    ]);
    return [
      Positioned(
        key: Key('liga_arena_${n.liga}'),
        left: x0 + (_meio - l.larg / 2) * u,
        top: alto - (pe + l.alt) * u,
        width: l.larg * u,
        height: l.alt * u,
        child: Image.asset('assets/arena/${l.id}.webp', fit: BoxFit.contain, alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium),
      ),
      if (n.i == 0)
        em(_meio, 0, 500, 92, CustomPaint(key: const Key('liga_marco_0'), painter: _FaixaNome(u, l.metal), child: Center(child: SizedBox(width: 380 * u, child: FittedBox(fit: BoxFit.scaleDown, child: nome)))))
      else ...[
        em(
          _meio,
          0,
          276,
          76,
          CustomPaint(
            painter: _CaixaMarco(u, l.metal),
            child: Padding(
              padding: EdgeInsets.fromLTRB(26 * u, 8 * u, 26 * u, 8 * u),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/inicio/trofeu.webp', height: 52 * u, filterQuality: FilterQuality.medium),
                  SizedBox(width: 12 * u),
                  Text(milharLiga(n.m), key: Key('liga_marco_${n.m}'), style: barlow(52 * u, forte: true, cor: const Color(0xFFF0CB74))),
                  SizedBox(width: 14 * u),
                  if (entrou)
                    SizedBox(key: n.pego ? Key('liga_pego_${n.m}') : null, child: _ConfereVerde(tam: 46 * u))
                  else
                    Image.asset('${_pasta}cadeado.webp', height: 52 * u, filterQuality: FilterQuality.medium),
                ]),
              ),
            ),
          ),
        ),
        em(_meio, -80, larg, 92, CustomPaint(painter: _PlacaNome(u, l.metal), child: Center(child: SizedBox(width: (larg - 80) * u, child: FittedBox(fit: BoxFit.scaleDown, child: nome))))),
        if (n.pode)
          em(1004, 0, 232, 84, _resgate(n, u))
        else if (!n.pego && n.premio?['tipo'] == 'avatar')
          em(
            998,
            -6,
            256,
            86,
            CustomPaint(
              key: Key('liga_visual_${n.m}'),
              painter: _Balao(u),
              child: Padding(padding: EdgeInsets.only(left: 26 * u), child: Center(child: Text('NOVO VISUAL\nDE AVATAR', textAlign: TextAlign.center, style: barlow(30 * u, forte: true).copyWith(height: 1.1)))),
            ),
          ),
      ],
    ];
  }

  /// O rosto do jogador no trilho.
  Widget _voce(double u, double x0, double alto, double y, int faltam) {
    final letra = barlow(38 * u, forte: true, cor: _marrom);
    Widget creme(Widget f, {double raio = 12}) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(raio * u),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFEDC0), Color(0xFFEBC67C)]),
            border: Border.all(color: const Color(0xFFB9853F), width: 4 * u),
            boxShadow: [BoxShadow(color: const Color(0x77000000), blurRadius: 8 * u, offset: Offset(0, 5 * u))],
          ),
          child: Padding(padding: EdgeInsets.symmetric(horizontal: 14 * u, vertical: 3 * u), child: FittedBox(fit: BoxFit.scaleDown, child: f)),
        );
    return Positioned(
      left: x0 + (_meio - 110) * u,
      top: alto - (y + 110) * u,
      width: 460 * u,
      height: 220 * u,
      child: IgnorePointer(
        child: Flutua(
          altura: 6 * u,
          child: Stack(key: const Key('liga_voce'), clipBehavior: Clip.none, children: [
            Positioned(
              left: 150 * u,
              top: 60 * u,
              width: 260 * u,
              height: 84 * u,
              child: CustomPaint(
                painter: _Seta(u),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(56 * u, 8 * u, 40 * u, 8 * u),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('assets/inicio/trofeu.webp', height: 52 * u, filterQuality: FilterQuality.medium),
                      SizedBox(width: 10 * u),
                      Text(milharLiga(_trofeus), style: barlow(54 * u, forte: true, cor: _marrom)),
                    ]),
                  ),
                ),
              ),
            ),
            if (faltam > 0)
              Positioned(
                left: 192 * u,
                top: 12 * u,
                height: 52 * u,
                child: creme(Text('FALTAM ${milharLiga(faltam)}', key: const Key('liga_faltam'), style: letra)),
              ),
            Positioned(left: 18 * u, top: 6 * u, width: 184 * u, height: 184 * u, child: CustomPaint(painter: _Medalha(u))),
            Positioned(left: 42 * u, top: 30 * u, width: 136 * u, height: 136 * u, child: ClipOval(child: ColoredBox(color: const Color(0xFFE2B45A), child: Transform.scale(scale: 1.12, child: FittedBox(fit: BoxFit.cover, child: widget.rosto))))),
            Positioned(left: 30 * u, top: 162 * u, width: 160 * u, height: 50 * u, child: creme(Text('VOCÊ', style: letra))),
          ]),
        ),
      ),
    );
  }
}

Paint _deg(Rect a, List<Color> l, {bool deitado = false}) => Paint()
  ..shader = LinearGradient(begin: deitado ? Alignment.centerLeft : Alignment.topCenter, end: deitado ? Alignment.centerRight : Alignment.bottomCenter, colors: l).createShader(a);
Paint _som(double u, double b) => Paint()
  ..color = const Color(0x80000000)
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, b * u);

/// Pintura que só muda com o tamanho da tela.
abstract class _Fixa extends CustomPainter {
  _Fixa(this.u);
  final double u;
  @override
  bool shouldRepaint(covariant _Fixa o) => o.u != u || o.runtimeType != runtimeType;
}

/// A moldura do alto: a placa azul com a borda de ouro, a aba da seta de voltar e o metal da borda da tela.
class _Topo extends _Fixa {
  _Topo(super.u, this.x0, this.desce);
  final double x0, desce;
  @override
  void paint(Canvas c, Size s) {
    final d = desce;
    // metal de ponta a ponta
    final faixa = Rect.fromLTWH(0, 0, s.width, 38 * u + d);
    c.drawRect(faixa.shift(Offset(0, 6 * u)), _som(u, 8));
    c.drawRect(faixa, _deg(faixa, const [Color(0xFF6E7F93), Color(0xFF9FAEBE), Color(0xFF5D6C80)]));
    c.drawRect(Rect.fromLTWH(0, 32 * u + d, s.width, 6 * u), Paint()..color = const Color(0xFF3C4A5D));
    void canto(double x) {
      final o = Offset(x, d), r = 98 * u, a = Rect.fromCircle(center: o, radius: r);
      c.drawCircle(o.translate(0, 5 * u), r, _som(u, 9));
      c.drawCircle(o, r, Paint()..color = const Color(0xFF3C4A5D));
      c.drawCircle(o, r - 5 * u, _deg(a, const [Color(0xFF8494A7), Color(0xFFA9B6C5)]));
      final q = o.translate(x == 0 ? 38 * u : -38 * u, 39 * u);
      c.drawCircle(q, 15 * u, Paint()..color = const Color(0xFF3F4D61));
      c.drawCircle(q, 12 * u, _deg(Rect.fromCircle(center: q, radius: 12 * u), const [Color(0xFFDCE5EE), Color(0xFF76879B)]));
    }

    canto(s.width);
    // aba do voltar
    final fim = x0 + 243 * u;
    Path aba(double f) => Path()
      ..moveTo(-20 * u, (38 + f) * u + d)
      ..lineTo(fim - f * 1.5 * u, (38 + f) * u + d)
      ..lineTo(fim - (48 + f * 1.1) * u, (170 - f * .4) * u + d)
      ..quadraticBezierTo(fim - (58 + f) * u, (196 - f) * u + d, fim - (86 + f) * u, (196 - f) * u + d)
      ..lineTo(-20 * u, (196 - f) * u + d)
      ..close();
    c.drawPath(aba(0).shift(Offset(0, 6 * u)), _som(u, 9));
    final ra = Rect.fromLTWH(0, d, fim, 196 * u);
    c.drawPath(aba(0), _deg(ra, const [Color(0xFFF0CC7C), Color(0xFFB07F3A)]));
    c.drawPath(aba(9), _deg(ra, const [Color(0xFF1D3A5C), Color(0xFF12253D)]));
    canto(0);
    // placa do nome
    Path placa(double f) {
      final a = x0 + (262 + f * 1.05) * u, b = x0 + (1187 - f * 1.05) * u, y = (207 - f) * u + d;
      return Path()
        ..moveTo(a, -10)
        ..lineTo(a + 8 * u, 0)
        ..lineTo(a + 84 * u, y - 38 * u)
        ..quadraticBezierTo(a + 98 * u, y, a + 140 * u, y)
        ..lineTo(b - 140 * u, y)
        ..quadraticBezierTo(b - 98 * u, y, b - 84 * u, y - 38 * u)
        ..lineTo(b - 8 * u, 0)
        ..lineTo(b, -10)
        ..close();
    }

    final r = Rect.fromLTWH(0, 0, s.width, 207 * u + d);
    c.drawPath(placa(0).shift(Offset(0, 8 * u)), _som(u, 11));
    c.drawPath(placa(0), _deg(r, const [Color(0xFFB98440), Color(0xFFF3D084), Color(0xFFB9833B)]));
    c.drawPath(placa(9), Paint()..color = const Color(0xFF8E6129));
    c.drawPath(placa(13), _deg(r, const [Color(0xFFE2B463), Color(0xFFF6D88F), Color(0xFFC79247)]));
    c.drawPath(placa(24), Paint()..color = const Color(0xFF0D1B2E));
    c.drawPath(placa(29), Paint()..color = const Color(0xFF2B5B8C));
    c.drawPath(placa(33), _deg(r, const [Color(0xFF14283F), Color(0xFF1C3B5E)]));
  }

  @override
  bool shouldRepaint(_Topo o) => o.u != u || o.x0 != x0 || o.desce != desce;
}

class _SetaVoltar extends _Fixa {
  _SetaVoltar(super.u);
  @override
  void paint(Canvas c, Size s) {
    final p = Path()..addPolygon([Offset(s.width * .84, s.height * .1), Offset(s.width * .2, s.height / 2), Offset(s.width * .84, s.height * .9)], false);
    Paint t(double l) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l * u
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;
    c.drawPath(p.shift(Offset(0, 4 * u)), t(19)..color = const Color(0xFF8A5B22));
    c.drawPath(p, t(18)..shader = _deg(Offset.zero & s, const [Color(0xFFFFE39B), Color(0xFFD9A24C)]).shader);
  }
}

/// As molduras de metal dos lados da tela, na cor da liga.
class _Bordas extends _Fixa {
  _Bordas(super.u, this.metal);
  final List<Color> metal;
  @override
  void paint(Canvas c, Size s) {
    for (final dir in [false, true]) {
      final a = Rect.fromLTWH(dir ? s.width - 30 * u : 0, 0, 30 * u, s.height);
      c.drawRect(a.inflate(4 * u), Paint()..color = const Color(0x33000000));
      c.drawRect(a, _deg(a, dir ? [metal[2], metal[0], metal[1]] : [metal[1], metal[0], metal[2]], deitado: true));
      c.drawRect(Rect.fromLTWH(dir ? a.left : a.right - 5 * u, 0, 5 * u, s.height), Paint()..color = Color.lerp(metal[2], Colors.black, .45)!);
      c.drawRect(Rect.fromLTWH(dir ? a.left + 9 * u : a.right - 12 * u, 0, 3 * u, s.height), Paint()..color = metal[2]);
    }
  }
}

/// O trilho: aceso até onde o jogador está, azul dali para cima.
class _Trilho extends CustomPainter {
  _Trilho(this.u, this.x0, this.pe, this.topo, this.aceso, this.baixo, this.cima);
  final double u, x0, pe, topo, aceso, baixo, cima;
  @override
  void paint(Canvas c, Size s) {
    double y(double d) => s.height - d * u;
    Rect r(double de, double ate, double l) => Rect.fromLTRB(x0 + (_meio - l / 2) * u, y(ate.clamp(baixo, cima)), x0 + (_meio + l / 2) * u, y(de.clamp(baixo, cima)));
    void coluna(double de, double ate, List<Color> metal, List<Color> miolo) {
      if (ate <= baixo || de >= cima) return;
      final a = r(de, ate, 76);
      c.drawRect(a.inflate(5 * u), Paint()..color = const Color(0x40000000));
      c.drawRect(a, _deg(a, metal, deitado: true));
      final f = r(de, ate, 56);
      c.drawRect(f, Paint()..color = const Color(0xFF1A2436));
      final m = r(de, ate, 47);
      c.drawRect(m, _deg(m, miolo, deitado: true));
    }

    coluna(aceso, math.max(topo, aceso), const [Color(0xFF8C9CB0), Color(0xFF55657A), Color(0xFF9DADBF)], const [Color(0xFF13243B), Color(0xFF1F3B5C), Color(0xFF13243B)]);
    coluna(pe, aceso, const [Color(0xFFE0A768), Color(0xFF9B6231), Color(0xFFE0A768)], const [Color(0xFFF2B33A), Color(0xFFFFF3B8), Color(0xFFF2B33A)]);
    // raios de luz dentro da parte acesa
    final raio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..color = const Color(0xCCFFFFFF);
    for (var d = (math.max(pe, baixo) / 92).ceil() * 92.0; d < math.min(aceso, cima) - 60; d += 92) {
      final k = (d ~/ 92).isEven ? 1 : -1, x = x0 + _meio * u;
      c.drawPath(Path()..addPolygon([Offset(x + 12 * k * u, y(d)), Offset(x - 7 * k * u, y(d + 26)), Offset(x + 9 * k * u, y(d + 34)), Offset(x - 11 * k * u, y(d + 64))], false), raio);
    }
  }

  @override
  bool shouldRepaint(_Trilho o) => o.u != u || o.aceso != aceso || o.topo != topo || o.baixo != baixo || o.cima != cima || o.x0 != x0;
}

/// O cartão do prêmio, com a pontinha virada para o trilho.
class _CartaoPremio extends _Fixa {
  _CartaoPremio(super.u, this.esq, this.pode);
  final bool esq, pode;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, corpo = Rect.fromLTWH(esq ? 0 : 28 * u, 0, s.width - 28 * u, s.height);
    Path p(double d) {
      final q = corpo.deflate(d * u), x = esq ? q.right - u : q.left + u, k = esq ? 1 : -1, m = q.center.dy;
      return Path.combine(PathOperation.union, Path()..addRRect(RRect.fromRectAndRadius(q, Radius.circular((26 - d * .7) * u))), Path()..addPolygon([Offset(x, m - (30 - d * .4) * u), Offset(x + k * (29 - d * .5) * u, m), Offset(x, m + (30 - d * .4) * u)], true));
    }

    c.drawPath(p(0).shift(Offset(0, 8 * u)), _som(u, 9));
    c.drawPath(p(-2.5), Paint()..color = pode ? const Color(0xFF7D4E1C) : const Color(0xFF26324A));
    c.drawPath(p(0), _deg(a, pode ? const [Color(0xFFFFE9A8), Color(0xFFC5863A)] : const [Color(0xFFA9B6C6), Color(0xFF74839A)]));
    c.drawPath(p(7), Paint()..color = pode ? const Color(0xFFA8702B) : const Color(0xFF2E3A50));
    c.drawPath(p(10), _deg(a, pode ? const [Color(0xFFF7C65C), Color(0xFFE09B3B)] : const [Color(0xFF55637B), Color(0xFF434F66)]));
    if (pode) c.drawPath(p(10), Paint()..shader = const RadialGradient(colors: [Color(0xB3FFF6CF), Color(0x00FFF6CF)]).createShader(Rect.fromCircle(center: corpo.center, radius: 125 * u)));
  }

  @override
  bool shouldRepaint(_CartaoPremio o) => super.shouldRepaint(o) || o.esq != esq || o.pode != pode;
}

/// A placa de metal com o nome da liga, com as pontas em bico.
class _PlacaNome extends _Fixa {
  _PlacaNome(super.u, this.metal);
  final List<Color> metal;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    Path p(double d) {
      final e = d * u, m = s.height / 2;
      return Path()
        ..addPolygon([Offset(30 * u + e * .6, e), Offset(s.width - 30 * u - e * .6, e), Offset(s.width - e * 1.4, m), Offset(s.width - 30 * u - e * .6, s.height - e), Offset(30 * u + e * .6, s.height - e), Offset(e * 1.4, m)], true);
    }

    c.drawPath(p(0).shift(Offset(0, 8 * u)), _som(u, 10));
    c.drawPath(p(0), Paint()..color = Color.lerp(metal[2], Colors.black, .35)!);
    c.drawPath(p(4), _deg(a, [Color.lerp(metal[0], Colors.white, .3)!, metal[1]]));
    c.drawPath(p(11), _deg(a, [Color.lerp(metal[1], metal[0], .25)!, Color.lerp(metal[2], metal[1], .35)!]));
  }
}

/// A caixa dos troféus de entrada, mais estreita embaixo.
class _CaixaMarco extends _Fixa {
  _CaixaMarco(super.u, this.metal);
  final List<Color> metal;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    Path p(double d) => Path()..addPolygon([Offset(d * u, d * u - 8 * u), Offset(s.width - d * u, d * u - 8 * u), Offset(s.width - (18 + d * .8) * u, s.height - d * u), Offset((18 + d * .8) * u, s.height - d * u)], true);
    c.drawPath(p(0).shift(Offset(0, 7 * u)), _som(u, 9));
    c.drawPath(p(0), _deg(a, [metal[1], metal[0]]));
    c.drawPath(p(6), _deg(a, const [Color(0xFF16263D), Color(0xFF22374F)]));
  }
}

/// A fita com o nome da liga em que todo mundo começa.
class _FaixaNome extends _Fixa {
  _FaixaNome(super.u, this.metal);
  final List<Color> metal;
  @override
  void paint(Canvas c, Size s) {
    final escuro = Color.lerp(metal[2], Colors.black, .2)!;
    for (final k in [1.0, -1.0]) {
      double x(double v) => k > 0 ? v * u : s.width - v * u;
      final p = Path()..addPolygon([Offset(x(0), 22 * u), Offset(x(64), 22 * u), Offset(x(64), s.height + 6 * u), Offset(x(0), s.height + 6 * u), Offset(x(20), s.height / 2 + 14 * u)], true);
      c.drawPath(p, Paint()..color = escuro);
    }
    final r = Rect.fromLTWH(38 * u, 0, s.width - 76 * u, s.height - 8 * u);
    c.drawRRect(RRect.fromRectAndRadius(r.shift(Offset(0, 6 * u)), Radius.circular(8 * u)), _som(u, 8));
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(8 * u)), _deg(r, [metal[0], metal[2]]));
    c.drawRRect(RRect.fromRectAndRadius(r.deflate(5 * u), Radius.circular(5 * u)), _deg(r, [Color.lerp(metal[1], metal[0], .2)!, Color.lerp(metal[1], metal[2], .4)!]));
  }
}

/// O botão verde de resgatar.
class _Verde extends _Fixa {
  _Verde(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((18 - d * .7) * u));
    c.drawRRect(r(0).shift(Offset(0, 6 * u)), _som(u, 7));
    c.drawRRect(r(0), Paint()..color = const Color(0xFF14501F));
    c.drawRRect(r(3), _deg(a, const [Color(0xFF8BE07A), Color(0xFF2A8A38)]));
    c.drawRRect(r(7), _deg(a, const [Color(0xFF4DBB4F), Color(0xFF278637)]));
  }
}

/// O balão do prêmio de entrada da liga.
class _Balao extends _Fixa {
  _Balao(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    Path p(double d) => Path.combine(
        PathOperation.union,
        Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(26 * u, 0, s.width, s.height).deflate(d * u), Radius.circular((18 - d * .6) * u))),
        Path()..addPolygon([Offset((28 + d) * u, (12 + d) * u), Offset(d * 1.6 * u, (14 + d * .6) * u), Offset((28 + d) * u, (44 - d * .3) * u)], true));
    c.drawPath(p(0).shift(Offset(0, 6 * u)), _som(u, 8));
    c.drawPath(p(0), Paint()..color = const Color(0xFF9FB0C4));
    c.drawPath(p(5), _deg(a, const [Color(0xFF2C405A), Color(0xFF1D2E45)]));
  }
}

/// A seta dourada com os troféus do jogador.
class _Seta extends _Fixa {
  _Seta(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    Path p(double d) => Path()..addPolygon([Offset(0, d * u), Offset(s.width - 26 * u - d * .5 * u, d * u), Offset(s.width - d * 1.3 * u, s.height / 2), Offset(s.width - 26 * u - d * .5 * u, s.height - d * u), Offset(0, s.height - d * u)], true);
    c.drawPath(p(0).shift(Offset(0, 6 * u)), _som(u, 8));
    c.drawPath(p(0), Paint()..color = const Color(0xFFB9853F));
    c.drawPath(p(5), _deg(a, const [Color(0xFFFFEDC0), Color(0xFFE8BE70)]));
  }
}

/// O aro de ouro em volta do rosto, com a luz por trás.
class _Medalha extends _Fixa {
  _Medalha(super.u);
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, m = a.center, r = s.width / 2;
    c.drawCircle(m, r * 1.25, Paint()..shader = const RadialGradient(colors: [Color(0xE6FFD76A), Color(0x00FFD76A)], stops: [.7, 1]).createShader(Rect.fromCircle(center: m, radius: r * 1.25)));
    c.drawCircle(m, r, _deg(a, const [Color(0xFFD9A54C), Color(0xFF8E5E22)]));
    c.drawCircle(m, r - 4 * u, _deg(a, const [Color(0xFFFFE8A6), Color(0xFFE3B152), Color(0xFFC08A3C)]));
    c.drawCircle(m, r - 17 * u, _deg(a, const [Color(0xFF9C6B2A), Color(0xFFF3D389)]));
  }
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

class _ConfereVerde extends StatelessWidget {
  const _ConfereVerde({required this.tam});
  final double tam;
  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        Transform.scale(scale: 1.16, child: Confere(tam: tam, cor: const Color(0xFF145A22))),
        Confere(tam: tam * 0.97, cor: const Color(0xFF43CF4F)),
      ]);
}

/// Corta só o que passa dos lados (em cima e embaixo a onda pode subir e descer).
class _SoLados extends CustomClipper<Rect> {
  const _SoLados();
  @override
  Rect getClip(Size s) => Rect.fromLTRB(0, -s.height, s.width, s.height * 2);
  @override
  bool shouldReclip(_SoLados o) => false;
}

/// Pulsos de luz subindo pela parte acesa do trilho, até o rosto do jogador.
class _LuzTrilho extends CustomPainter {
  _LuzTrilho(this.t, this.u, this.x0, this.pe, this.ate, this.baixo, this.cima) : super(repaint: t);
  final Animation<double> t;
  final double u, x0, pe, ate, baixo, cima;
  static const _entre = 760.0, _rabo = 300.0;
  @override
  void paint(Canvas c, Size s) {
    final x = x0 + _meio * u, anda = (t.value * 5 % 1.0) * _entre;
    for (var ponta = pe + (((math.max(pe, baixo) - pe) / _entre).floor() - 1) * _entre + anda; ponta - _rabo < math.min(ate, cima); ponta += _entre) {
      final de = math.max(ponta - _rabo, pe), fim = math.min(ponta, ate);
      if (fim <= de || fim < baixo) continue;
      final a = Rect.fromLTRB(x - 20 * u, s.height - ponta * u, x + 20 * u, s.height - (ponta - _rabo) * u);
      c.drawRect(Rect.fromLTRB(a.left, s.height - fim * u, a.right, s.height - de * u), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00FFFFFF), Color(0xF2FFFFFF), Color(0x73FFFBE0), Color(0x00FFF3B8)], stops: [0, .22, .5, 1]).createShader(a));
    }
  }

  @override
  bool shouldRepaint(_LuzTrilho o) => o.u != u || o.x0 != x0 || o.pe != pe || o.ate != ate || o.baixo != baixo || o.cima != cima;
}

/// Raios dourados girando atrás do prêmio que está esperando.
class _RaiosPremio extends CustomPainter {
  _RaiosPremio(this.t) : super(repaint: t);
  final Animation<double> t;
  @override
  void paint(Canvas c, Size s) {
    final r = s.shortestSide / 2;
    c.translate(s.width / 2, s.height / 2);
    c.rotate(t.value * 2 * math.pi);
    final p = Paint()..shader = const RadialGradient(colors: [Color(0xB3FFF0B0), Color(0x59FFD55A), Color(0x00FFD55A)], stops: [.3, .65, 1]).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    for (var i = 0; i < 12; i++) {
      final g = i * math.pi / 6, l = i.isEven ? .11 : .06, a = i.isEven ? r : r * .82;
      c.drawPath(Path()..addPolygon([Offset.zero, Offset(math.cos(g - l) * a, math.sin(g - l) * a), Offset(math.cos(g + l) * a, math.sin(g + l) * a)], true), p);
    }
  }

  @override
  bool shouldRepaint(_RaiosPremio o) => o.t != t;
}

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
