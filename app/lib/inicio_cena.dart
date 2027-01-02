import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/idioma.dart';
import 'idioma/pecas.dart';

import 'animacoes.dart' show Conta, Pressionavel, Salta;
import 'api.dart';
import 'cabecalho.dart' show CenarioTopo, PontoAviso, TopoJogador, alturaInicio, alturaTopo, inteiroHud, medidaTopo;
import 'cofres.dart' show ContaCofres;
import 'ds.dart' show dsAlturaMenu;
import 'efeitos_home.dart' show Bolhas, Brilhos, Efeitos;
import 'pecas_ouro.dart';
import 'treino/alvos.dart';

/// O desenho da tela inicial: a sala de operações com a arena da liga projetada no meio. Medidas da arte aprovada, com 1125 de largura (o menu de
/// baixo começa em [alturaInicio]): `v` é o tamanho na tela de 1 ponto dela. O topo fica preso em cima, os quadros ficam presos no menu e a sala,
/// com a arena, os emblemas e o progresso, cresce para ocupar o que sobra.
const _pasta = 'assets/inicio/';
const _ouroTexto = Color(0xFFF6C453), _claro = Color(0xFFFFFFFF), _cinza = Color(0xFFDCEBFF);

class CenaInicio extends StatelessWidget {
  const CenaInicio({
    super.key,
    required this.api,
    required this.eu,
    required this.home,
    required this.saldo,
    required this.missao,
    required this.missoesFeitas,
    required this.mensagens,
    required this.pulso,
    required this.aoTocar,
  });
  final Api api;

  /// Respostas de `/eu` e `/home` (vazias enquanto chegam).
  final Map eu, home;
  final num? saldo;

  /// A missão do dia que falta fazer ou resgatar; null = nenhuma (ou ainda chegando: [missoesFeitas] diz se acabaram).
  final Map? missao;
  final bool missoesFeitas;
  final int mensagens;
  final Animation<double> pulso;

  /// perfil, carteira, loja, amigos, mensagens, config, relatorio, passe, treino, missao, liga, mesa ou cofres.
  final void Function(String) aoTocar;

  Map get _comp => (home['competicao'] as Map?) ?? const {};
  Map get _div => (_comp['divisao'] as Map?) ?? const {};
  int get _trofeus => ((_comp['t'] ?? _div['trofeus'] ?? eu['trofeus']) as num? ?? 0).toInt();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, cs) {
        final w = cs.maxWidth, menu = dsAlturaMenu(context, w);
        final (v, topo) = medidaTopo(context, w, cs.maxHeight);
        final alt = max(cs.maxHeight - menu, topo + alturaInicio * v), extra = alt - topo - alturaInicio * v;
        // o que sobra em tela alta: a sala cresce até 12% e o resto vira respiro
        final s = 1 + min(extra * .55 / (850 * v), .12), e = v * s, folga = extra - 850 * v * (s - 1);
        final ini = topo + 245 * v + folga * .25, botoes = alt - 581 * v - folga * .30, m = w / 2;
        double x(double de) => m + (de - 562.5) * v; // posição na largura, sem crescer
        Widget em(double a, double b, double larg, double al, Widget f) => Positioned(left: x(a), top: b, width: larg * v, height: al * v, child: f);
        Widget sala(double a, double b, double larg, double al, Widget f) => Positioned(left: m + (a - 562.5) * e, top: ini + (b - 245) * e, width: larg * e, height: al * e, child: f);
        final k = max(e, w / 1125); // a sala cobre a largura toda, também no tablet
        final fx = Efeitos.ligados(context);
        return MediaQuery.withNoTextScaling(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              width: w,
              height: alt + menu,
              child: Stack(clipBehavior: Clip.hardEdge, children: [
                const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF061C4D), Color(0xFF082560), Color(0xFF051A45)], stops: [0, .45, .8])))),
                // a sala, com o projetor exatamente embaixo da arena
                Positioned(
                  left: m - 562.5 * k,
                  top: ini + (1043 - 245) * e - 985 * k,
                  width: 1125 * k,
                  height: 1330 * k,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)], stops: [0, .06, .9, 1]).createShader(r),
                    child: Image.asset('${_pasta}sala.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true),
                  ),
                ),
                // a luz que sai de trás da arena
                sala(62, 150, 1000, 940, IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Clarao(pulso, girando: fx))))),
                if (fx) sala(300, 600, 525, 430, IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: Bolhas(pulso, quantas: 16))))),
                // os emblemas não crescem com a sala, para caberem na largura; o número de troféus fica sempre logo abaixo do projetor
                em(0, ini + 850 * e - 215 * v, 1125, 345, _toque('liga', 'Progresso da liga', _progresso(v), key: const Key('home_liga_botao'))),
                sala(264.5, 496, 595, 489, Alvo(id: 'home_liga', child: _arena(context, e))),
                // topo
                Positioned(left: 0, right: 0, top: 0, height: topo + 256 * v, child: CenarioTopo(key: const Key('home_cenario'), eu: eu, v: v)),
                em(0, topo + 40 * v, 1125, alturaTopo, TopoJogador(v: v, eu: eu, cla: (home['cla'] as Map?)?['nome'], saldo: saldo, mensagens: mensagens, aoTocar: aoTocar)),
                em(263, ini + 10 * v, 599, 108, _passe(context, v)),
                // botões e quadros
                for (final (i, (id, nome)) in const [('treino', 'Treino'), ('amigos', 'Amigos'), ('relatorio', 'Relatório')].indexed) em(55 + 347.5 * i, botoes, 320, 156, _botao(v, id, nome)),
                em(55, botoes + 191 * v, 492, 282, _mesa(v)),
                em(575, botoes + 191 * v, 234, 282, _cofres(context, v)),
                em(836, botoes + 191 * v, 234, 282, _missao(context, v)),
              ]),
            ),
          ),
        );
      });

  Widget _toque(String id, String nome, Widget filho, {Key? key}) => Semantics(button: true, label: nome, child: Pressionavel(key: key ?? Key('home_$id'), aoTocar: () => aoTocar(id), child: filho));

  // ---- Treino, Amigos e Relatório
  Widget _botao(double v, String id, String nome) {
    final pedidos = id == 'amigos' && (((home['amigos'] as Map?)?['pedidos'] as num?) ?? 0) > 0;
    final b = _toque(
        id,
        nome,
        _Quadro(
          v: v,
          redondo: true,
          child: Stack(alignment: Alignment.topCenter, children: [
            Positioned(top: 25 * v, width: 88 * v, height: 66 * v, child: Image.asset('$_pasta$id.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
            Positioned(left: 14 * v, right: 14 * v, top: 100 * v, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr(nome).toUpperCase(), maxLines: 1, style: barlow(34 * v, forte: true, cor: _ouroTexto))))),
            if (pedidos) Positioned(right: 18 * v, top: 16 * v, child: KeyedSubtree(key: const Key('home_amigos_aviso'), child: PontoAviso(v))),
          ]),
        ));
    return id == 'treino' ? Alvo(id: 'home_treino', child: b) : b;
  }

  // ---- a liga
  Widget _arena(BuildContext context, double v) {
    Widget img(String id) => Image.asset('assets/arena/$id.webp', key: id == 'bronze' ? null : const Key('home_palco'), fit: BoxFit.contain, alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium, errorBuilder: id == 'bronze' ? null : (_, __, ___) => Image.asset('assets/arena/bronze.webp', fit: BoxFit.contain, alignment: Alignment.bottomCenter));
    final arte = img('${_div['id'] ?? 'bronze'}');
    return _toque(
        'liga',
        'Liga ${_div['nome'] ?? ''}',
        Efeitos.ligados(context) ? AnimatedBuilder(animation: pulso, child: arte, builder: (_, f) => Transform.translate(offset: Offset(0, -9 * v * (1 - cos(pulso.value * 4 * pi)) / 2), child: f)) : arte,
        key: const Key('home_arena'));
  }

  /// O arco do emblema de agora até o da próxima liga, com os troféus no meio (faixa de 1125 x 345 que começa em 880 da arte).
  Widget _progresso(double v) {
    final prox = _div['prox'] as Map?, falta = (_div['falta'] as num?)?.toInt(), premios = (_comp['premios'] as num?)?.toInt() ?? 0;
    // a próxima liga fica desfocada até a pessoa entrar nela na temporada (quem caiu já conhece)
    final recorde = ((_comp['jogos'] as Map?)?[_comp['jogo']] as Map?)?['max'] as num?, misterio = prox != null && (recorde ?? _trofeus) < ((prox['min'] as num?) ?? double.infinity);
    Widget emblema(double cx, String id, {bool misterio = false}) => Positioned(
          left: (cx - 95) * v,
          top: 14 * v,
          width: 190 * v,
          height: 186 * v,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: Image.asset('assets/liga/${misterio ? 'misterio/' : ''}escudo_$id.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
            if (misterio) Image.asset('assets/liga/cadeado.webp', key: const Key('home_prox_misterio'), height: 74 * v, filterQuality: FilterQuality.medium),
          ]),
        );

    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: Conta(prox == null ? 1 : ((_div['pct'] as num?) ?? 0), tempo: const Duration(milliseconds: 1300), builder: (p) => CustomPaint(painter: _Arco(v, p)))),
      emblema(124, '${_div['id'] ?? 'bronze'}'),
      if (prox != null) emblema(1000, '${prox['id'] ?? 'prata'}', misterio: misterio),
      Positioned(
        left: 442 * v,
        width: 241 * v,
        top: 211 * v,
        height: 78 * v,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(inteiroHud(_trofeus), key: const Key('home_trofeus'), style: barlow(60 * v, forte: true, cor: const Color(0xFFF9C64E)).copyWith(shadows: [Shadow(color: const Color(0xCC0A1F5C), blurRadius: 8 * v)])),
              SizedBox(width: 9 * v),
              Image.asset('${_pasta}trofeu_ouro.webp', height: 52 * v, filterQuality: FilterQuality.medium),
            ]),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 283 * v,
        child: Center(child: Text(_div.isEmpty ? '' : (prox == null ? 'Você está na maior liga' : 'Faltam ${inteiroHud(falta ?? max(0, ((prox['min'] as num?) ?? 0).toInt() - _trofeus))} para ${prox['nome']}'), key: const Key('home_liga_falta'), style: barlow(31 * v, cor: _cinza))),
      ),
      if (premios > 0) Positioned(left: 180 * v, top: 10 * v, child: SeloAviso(premios, u: v * .92, key: const Key('home_liga_premios'))),
    ]);
  }

  // ---- quadros
  Widget _titulo(double v, String t) => Text(t, maxLines: 1, style: barlow(38 * v, forte: true, cor: _ouroTexto));

  Widget _mesa(double v) {
    final n = (home['setups'] as num?)?.toInt();
    return _toque(
        'mesa',
        'Minha Mesa',
        _Quadro(
          v: v,
          child: Stack(children: [
            Positioned(left: 0, right: 0, bottom: 0, top: 98 * v, child: Image.asset('${_pasta}mesa.webp', fit: BoxFit.cover, alignment: Alignment.topCenter, filterQuality: FilterQuality.medium)),
            Positioned(left: 26 * v, top: 21 * v, child: _titulo(v, 'MINHA MESA')),
            Positioned(left: 26 * v, top: 65 * v, child: Text(n == null ? 'Seus setups' : (n == 0 ? 'Escolha seus setups' : (n == 1 ? '1 setup ativo' : '$n setups ativos')), style: barlow(29 * v, cor: _cinza))),
          ]),
        ));
  }

  Widget _passe(BuildContext context, double v) {
    final p = (home['passe'] as Map?) ?? const {}, no = (p['no_nivel'] as num?)?.toDouble(), de = (p['pontos_nivel'] as num?)?.toDouble() ?? 0, prontos = (p['prontos'] as num?)?.toInt() ?? 0;
    final quadro = _Quadro(
      v: v,
      ouro: true,
      child: Stack(children: [
        Positioned(left: 14 * v, top: 13 * v, width: 86 * v, height: 80 * v, child: Image.asset('assets/passe/touro.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        Positioned(left: 107 * v, top: 10 * v, child: _titulo(v, 'TICKER PASS')),
        Positioned(left: 107 * v, top: 62 * v, width: 390 * v, height: 25 * v, child: Conta(no != null && de > 0 ? (no / de).clamp(0.0, 1.0) : 0, builder: (x) => CustomPaint(painter: _Barra(v, x)))),
        if (no != null && de > 0) Positioned(right: 26 * v, top: 56 * v, child: Text('${no.toInt()}/${de.toInt()}', style: barlow(30 * v, cor: _claro))),
      ]),
    );
    return _toque(
        'passe',
        'Ticker Pass',
        Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
          if (Efeitos.ligados(context))
            AnimatedBuilder(
              animation: pulso,
              child: quadro,
              builder: (_, f) {
                final k = .5 + .5 * sin(pulso.value * 8 * pi);
                return DecoratedBox(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(24 * v), boxShadow: [BoxShadow(color: const Color(0xFFFFBB45).withValues(alpha: .16 + (prontos > 0 ? .34 : .16) * k), blurRadius: (16 + 16 * k) * v)]),
                  child: f,
                );
              },
            )
          else
            quadro,
          if (Efeitos.ligados(context)) IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: Brilhos(pulso, quantos: 6, voltas: 5, tam: 20 * v)))),
          if (prontos > 0) Positioned(right: -12 * v, top: -16 * v, child: SeloAviso(prontos, u: v * .8)),
        ]));
  }

  Widget _cofres(BuildContext context, double v) => ContaCofres(
        api: api,
        builder: (_, prontos) => _toque(
            'cofres',
            'Cofres: $prontos prontos',
            _respira(
              context,
              prontos > 0,
              _Quadro(
                v: v,
                aceso: prontos > 0,
                child: Stack(children: [
                  Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, .25), radius: .62, colors: [const Color(0xFFFFD257).withValues(alpha: .75), const Color(0x00FFD257)])))),
                  Positioned(left: 8 * v, right: 8 * v, top: 78 * v, bottom: 22 * v, child: Image.asset('assets/cofre/raro.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                  Positioned(left: 26 * v, top: 21 * v, child: _titulo(v, 'COFRES')),
                  Positioned(right: 25 * v, bottom: 15 * v, child: _conta(v, '$prontos/4', const Key('home_cofres_n'))),
                ]),
              ),
            )),
      );

  Widget _missao(BuildContext context, double v) {
    final m = missao, prog = ((m?['progresso'] as num?) ?? 0).toInt(), meta = max(1, ((m?['meta'] as num?) ?? 1).toInt()), pronta = m != null && prog >= meta;
    return _toque(
        'missao',
        m == null ? 'Missão do dia' : 'Missão do dia: ${m['nome']}',
        _respira(
          context,
          pronta,
          _Quadro(
            v: v,
            aceso: pronta,
            child: Stack(children: [
              Positioned(left: 26 * v, top: 21 * v, child: _titulo(v, 'MISSÃO')),
              Positioned(left: 59 * v, top: 91 * v, width: 116 * v, height: 116 * v, child: missoesFeitas ? Icon(Icons.check_circle_outline_rounded, size: 100 * v, color: _ouroTexto) : CustomPaint(painter: _Mira(v))),
              if (pronta)
                Positioned(left: 0, right: 0, bottom: 20 * v, child: Center(child: Text('RESGATAR', style: barlow(29 * v, forte: true, cor: const Color(0xFF9CFFC2)))))
              else if (missoesFeitas)
                Positioned(left: 0, right: 0, bottom: 20 * v, child: Center(child: Text('Tudo feito', style: barlow(28 * v, cor: _cinza))))
              else if (m != null)
                Positioned(right: 25 * v, bottom: 15 * v, child: _conta(v, '$prog/$meta', const Key('home_missao_n'))),
            ]),
          ),
        ));
  }

  Widget _conta(double v, String t, Key k) => Text(t, key: k, style: barlow(31 * v, cor: _claro).copyWith(shadows: [Shadow(color: const Color(0xFF061C4D), blurRadius: 5 * v), Shadow(color: const Color(0xFF061C4D), blurRadius: 3 * v)]));

  /// Prêmio esperando: o quadro respira até o jogador tocar.
  Widget _respira(BuildContext context, bool sim, Widget f) =>
      !sim || !Efeitos.ligados(context) ? f : AnimatedBuilder(animation: pulso, child: f, builder: (_, f) => Transform.scale(scale: 1.012 + .012 * sin(pulso.value * 10 * pi), child: f));
}

Paint _deg(Rect a, List<Color> l, [List<double>? p]) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l, stops: p).createShader(a);
const _ouroBorda = [Color(0xFFFFDC7C), Color(0xFFE9A52E)];

/// Bolinha vermelha com o número do que está esperando.
class SeloAviso extends StatelessWidget {
  const SeloAviso(this.n, {super.key, required this.u});
  final int n;
  final double u;
  @override
  Widget build(BuildContext context) => Salta(child: Container(
        height: 57 * u,
        constraints: BoxConstraints(minWidth: 57 * u),
        padding: EdgeInsets.symmetric(horizontal: 12 * u),
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(29 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF04B49), Color(0xFFD93434)]), boxShadow: [BoxShadow(color: const Color(0x80050B16), blurRadius: 8 * u, offset: Offset(0, 4 * u))]),
        child: Text(n > 99 ? '99+' : '$n', style: barlow(38 * u, forte: true).copyWith(height: 1)),
      ));
}

/// Quadro azul com duas quinas cortadas na diagonal (em cima à esquerda e embaixo à direita) ou, nos botões, com os cantos redondos.
class _Quadro extends StatelessWidget {
  const _Quadro({required this.v, required this.child, this.ouro = false, this.aceso = false, this.redondo = false});
  final double v;
  final Widget child;
  final bool ouro, aceso, redondo;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Vidro(v, ouro, aceso, redondo),
        foregroundPainter: _Vidro(v, ouro, aceso, redondo, borda: true),
        child: ClipPath(clipper: _Corte(v, redondo), child: SizedBox.expand(child: child)),
      );
}

Path _forma(Rect a, double v, bool redondo, [double d = 0]) {
  if (redondo) return Path()..addRRect(RRect.fromRectAndRadius(a.deflate(d * v), Radius.circular((20 - d) * v)));
  final r = a.deflate(d * v), c = (26 - d * .6) * v, q = Radius.circular((15 - d) * v);
  return Path()
    ..moveTo(r.left + c, r.top)
    ..lineTo(r.right - q.x, r.top)
    ..arcToPoint(Offset(r.right, r.top + q.x), radius: q)
    ..lineTo(r.right, r.bottom - c)
    ..lineTo(r.right - c, r.bottom)
    ..lineTo(r.left + q.x, r.bottom)
    ..arcToPoint(Offset(r.left, r.bottom - q.x), radius: q)
    ..lineTo(r.left, r.top + c)
    ..close();
}

class _Corte extends CustomClipper<Path> {
  const _Corte(this.v, this.redondo);
  final double v;
  final bool redondo;
  @override
  Path getClip(Size s) => _forma(Offset.zero & s, v, redondo, 1);
  @override
  bool shouldReclip(_Corte o) => o.v != v || o.redondo != redondo;
}

class _Vidro extends CustomPainter {
  const _Vidro(this.v, this.ouro, this.aceso, this.redondo, {this.borda = false});
  final double v;
  final bool ouro, aceso, redondo, borda;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    if (!borda) {
      if (aceso) c.drawPath(_forma(a, v, redondo), Paint()..color = const Color(0x8C2FD489)..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * v));
      c.drawPath(_forma(a, v, redondo), _deg(a, ouro ? const [Color(0xFF7A35D0), Color(0xFF451A98)] : const [Color(0xFF0F3E78), Color(0xFF0C3469), Color(0xFF0A295C)]));
      return;
    }
    final p = _deg(a, ouro ? const [Color(0xFFFFE07A), Color(0xFFFFB41F)] : (aceso ? const [Color(0xFF55E6A0), Color(0xFF2FBF7A)] : const [Color(0xFF3466AC), Color(0xFF26528F)]))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4 * v;
    c.drawPath(_forma(a, v, redondo, 1.7), p);
    if (!ouro) return;
    // o risco de luz no meio das bordas de cima e de baixo
    for (final y in [1.7 * v, s.height - 1.7 * v]) {
      final r = Rect.fromCenter(center: Offset(s.width / 2, y), width: s.width * .62, height: 5 * v);
      c.drawRect(r, Paint()..shader = const LinearGradient(colors: [Color(0x00FFF3C4), Color(0xFFFFF3C4), Color(0x00FFF3C4)]).createShader(r));
    }
  }

  @override
  bool shouldRepaint(_Vidro o) => o.v != v || o.ouro != ouro || o.aceso != aceso;
}

/// O arco dourado entre os dois emblemas, aberto no meio para o número de troféus. Enche da esquerda para a direita, contando as duas metades.
class _Arco extends CustomPainter {
  const _Arco(this.v, this.pct);
  final double v, pct;
  @override
  void paint(Canvas c, Size s) {
    Offset o(double x, double y) => Offset(x * v, (y - 880) * v);
    final esq = Path()
      ..moveTo(o(192, 1026).dx, o(192, 1026).dy)
      ..cubicTo(o(255, 1082).dx, o(255, 1082).dy, o(345, 1117).dx, o(345, 1117).dy, o(432, 1130).dx, o(432, 1130).dy);
    final dir = Path()
      ..moveTo(o(694, 1130).dx, o(694, 1130).dy)
      ..cubicTo(o(782, 1117).dx, o(782, 1117).dy, o(870, 1082).dx, o(870, 1082).dy, o(933, 1026).dx, o(933, 1026).dy);
    final me = esq.computeMetrics().first, md = dir.computeMetrics().first, cheio = (me.length + md.length) * pct.clamp(0.0, 1.0);
    final t = Paint()..style = PaintingStyle.stroke;
    for (final (m, q) in [(me, min(cheio, me.length)), (md, max(0.0, cheio - me.length))]) {
      final todo = m.extractPath(0, m.length), ate = m.extractPath(0, q);
      final ouro = q > m.length * .5;
      c.drawPath(todo, t..strokeWidth = 39 * v..color = ouro ? const Color(0xFFFFC23A) : const Color(0xFF123C86)..shader = null..maskFilter = null);
      c.drawPath(todo, t..strokeWidth = 33 * v..color = const Color(0xFF06235C));
      if (q <= 0) continue;
      c.drawPath(ate, t..strokeWidth = 27 * v..color = const Color(0xB3FFB020)..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * v));
      c.drawPath(ate, t..strokeWidth = 23 * v..color = Colors.white..maskFilter = null..shader = const LinearGradient(colors: [Color(0xFFFFA81F), Color(0xFFFFE36B)]).createShader(m.extractPath(0, m.length).getBounds()));
      t.shader = null;
    }
  }

  @override
  bool shouldRepaint(_Arco o) => o.v != v || o.pct != pct;
}

class _Barra extends CustomPainter {
  const _Barra(this.v, this.pct);
  final double v, pct;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * v), Radius.circular(s.height));
    c.drawRRect(r(0), Paint()..color = const Color(0xFFFFCB4A));
    c.drawRRect(r(2.5), Paint()..color = const Color(0xFF260B57));
    if (pct <= 0) return;
    final f = a.deflate(3.5 * v), b = Rect.fromLTWH(f.left, f.top, f.height + (f.width - f.height) * pct, f.height);
    c.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(f.height)), Paint()..shader = const LinearGradient(colors: [Color(0xFFFFB51F), Color(0xFFFFEC8A)]).createShader(b));
  }

  @override
  bool shouldRepaint(_Barra o) => o.v != v || o.pct != pct;
}

/// O alvo da missão.
class _Mira extends CustomPainter {
  const _Mira(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, m = a.center, p = _deg(a, _ouroBorda)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * v;
    for (final r in [40.0, 25.0]) {
      for (var i = 0; i < 4; i++) {
        c.drawArc(Rect.fromCircle(center: m, radius: r * v), i * pi / 2 + .16, pi / 2 - .32, false, p);
      }
    }
    for (var i = 0; i < 4; i++) {
      final d = Offset(cos(i * pi / 2), sin(i * pi / 2));
      c.drawLine(m + d * (18 * v), m + d * (54 * v), p);
    }
    c.drawCircle(m, 9 * v, _deg(a, _ouroBorda));
  }

  @override
  bool shouldRepaint(_Mira o) => o.v != v;
}

/// O clarão azul atrás da arena, com raios de luz girando bem devagar.
class _Clarao extends CustomPainter {
  _Clarao(this.t, {required this.girando}) : super(repaint: girando ? t : null);
  final Animation<double> t;
  final bool girando;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.shortestSide / 2, a = Rect.fromCircle(center: o, radius: r);
    c.drawCircle(o, r, Paint()..shader = const RadialGradient(colors: [Color(0x663E9BE8), Color(0x33206FC8), Color(0x00206FC8)], stops: [0, .55, 1]).createShader(a));
    final p = Paint()..shader = const RadialGradient(colors: [Color(0x2EFFF3C4), Color(0x1FFFF3C4), Color(0x00FFF3C4)], stops: [0, .62, 1]).createShader(a), g0 = girando ? t.value * pi / 3 : 0.0;
    for (var i = 0; i < 12; i++) {
      final g = g0 + i * pi / 6, l = i.isEven ? .12 : .07;
      c.drawPath(Path()..addPolygon([o, o + Offset(cos(g - l), sin(g - l)) * r, o + Offset(cos(g + l), sin(g + l)) * r], true), p);
    }
  }

  @override
  bool shouldRepaint(_Clarao o) => o.t != t || o.girando != girando;
}
