import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Conta, Pressionavel, Salta;
import 'api.dart';
import 'cabecalho.dart' show PontoAviso, TopoJogador, alturaInicio, alturaTopo, inteiroHud, medidaTopo;
import 'cofres.dart' show ContaCofres;
import 'ds.dart' show dsAlturaMenu;
import 'efeitos_home.dart' show Bolhas, Brilhos, Efeitos;
import 'pecas_ouro.dart';
import 'treino/alvos.dart';

/// O desenho da tela inicial: a sala de operações com a arena da liga projetada no meio. Medidas da arte aprovada, com 1125 de largura (o menu de
/// baixo começa em [alturaInicio]): `v` é o tamanho na tela de 1 ponto dela. O topo fica preso em cima, os quadros ficam presos no menu e a sala,
/// com a arena, os emblemas e o progresso, cresce para ocupar o que sobra.
const _pasta = 'assets/inicio/';
const _ouroTexto = Color(0xFFFFD257), _claro = Color(0xFFFFFFFF), _cinza = Color(0xFFDCEBFF);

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
        // o que sobra em tela alta: a sala cresce até 14% e o resto vira respiro
        final s = 1 + min(extra * .55 / (970 * v), .14), e = v * s, folga = extra - 970 * v * (s - 1);
        final ini = topo + 262 * v + folga * .30, quadros = alt - 525 * v - folga * .30, m = w / 2;
        double x(double de) => m + (de - 562.5) * v; // posição na largura, sem crescer
        Widget em(double a, double b, double larg, double al, Widget f) => Positioned(left: x(a), top: b, width: larg * v, height: al * v, child: f);
        Widget sala(double a, double b, double larg, double al, Widget f) => Positioned(left: m + (a - 562.5) * e, top: ini + (b - 230) * e, width: larg * e, height: al * e, child: f);
        final k = max(e, w / 1125); // a sala cobre a largura toda, também no tablet
        final fx = Efeitos.ligados(context);
        return MediaQuery.withNoTextScaling(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              width: w,
              height: alt + menu,
              child: Stack(clipBehavior: Clip.hardEdge, children: [
                const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1746B4), Color(0xFF1A50C8), Color(0xFF3A2BA8)], stops: [0, .55, .95])))),
                // a sala, com o projetor exatamente embaixo da arena
                Positioned(
                  left: m - 562.5 * k,
                  top: ini + (1019 - 230) * e - 985 * k,
                  width: 1125 * k,
                  height: 1330 * k,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)], stops: [0, .06, .9, 1]).createShader(r),
                    child: Image.asset('${_pasta}sala.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true),
                  ),
                ),
                // a luz que sai de trás da arena
                sala(60, 60, 1100, 1040, IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Clarao(pulso, girando: fx))))),
                if (fx) sala(300, 560, 525, 470, IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: Bolhas(pulso, quantas: 16))))),
                sala(100, 880, 925, 330, _toque('liga', 'Progresso da liga', _progresso(e), key: const Key('home_liga_botao'))),
                sala(190, 300, 840, 660, Alvo(id: 'home_liga', child: _arena(context, e))),
                // à esquerda da arena
                for (final (id, nome, cx, y) in const [('treino', 'Treino', 112.0, 400.0), ('amigos', 'Amigos', 112.0, 586.0), ('relatorio', 'Relatório', 112.0, 772.0)])
                  Positioned(left: x(cx - 104), top: ini + (y - 230) * e - 62 * v, width: 208 * v, height: 168 * v, child: _lado(v, id, nome)),
                // topo
                em(0, topo + 40 * v, 1125, alturaTopo, TopoJogador(v: v, eu: eu, cla: (home['cla'] as Map?)?['nome'], saldo: saldo, mensagens: mensagens, aoTocar: aoTocar)),
                // quadros
                em(54, quadros, 495, 376, _mesa(v)),
                em(576, quadros, 495, 117, _passe(context, v)),
                em(576, quadros + 144 * v, 234, 232, _cofres(context, v)),
                em(837, quadros + 144 * v, 234, 232, _missao(context, v)),
              ]),
            ),
          ),
        );
      });

  Widget _toque(String id, String nome, Widget filho, {Key? key}) => Semantics(button: true, label: nome, child: Pressionavel(key: key ?? Key('home_$id'), aoTocar: () => aoTocar(id), child: filho));

  // ---- laterais: só o ícone fino e o nome em negrito
  Widget _lado(double v, String id, String nome) {
    final pedidos = id == 'amigos' && (((home['amigos'] as Map?)?['pedidos'] as num?) ?? 0) > 0;
    final b = _toque(
        id,
        nome,
        CustomPaint(
          painter: _Penumbra(v),
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
            Positioned(top: 28 * v, width: 86 * v, height: 72 * v, child: Image.asset('$_pasta$id.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
            Positioned(top: 110 * v, child: Text(nome, maxLines: 1, style: barlow(32 * v, forte: true, cor: Colors.white).copyWith(shadows: [Shadow(color: const Color(0xFF0B2A78), blurRadius: 6 * v)]))),
            if (pedidos) Positioned(right: 46 * v, top: 16 * v, child: KeyedSubtree(key: const Key('home_amigos_aviso'), child: PontoAviso(v))),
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

  /// O arco do emblema de agora até o da próxima liga, com os troféus no meio (recorte de 925 x 330 que começa em 100, 880 da arte).
  Widget _progresso(double v) {
    final prox = _div['prox'] as Map?, falta = (_div['falta'] as num?)?.toInt(), premios = (_comp['premios'] as num?)?.toInt() ?? 0;
    Widget emblema(double cx, String id, bool apagado) {
      final i = Image.asset('assets/liga/escudo_$id.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium);
      return Positioned(left: (cx - 86) * v, top: 8 * v, width: 172 * v, height: 166 * v, child: apagado ? ColorFiltered(colorFilter: const ColorFilter.matrix([.17, .24, .06, 0, 18, .17, .25, .07, 0, 28, .17, .26, .08, 0, 36, 0, 0, 0, 1, 0]), child: i) : i);
    }

    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: Conta(prox == null ? 1 : ((_div['pct'] as num?) ?? 0), tempo: const Duration(milliseconds: 1300), builder: (p) => CustomPaint(painter: _Arco(v, p)))),
      emblema(81, '${_div['id'] ?? 'bronze'}', false),
      if (prox != null) emblema(843, '${prox['id'] ?? 'prata'}', true),
      Positioned(
        left: 362 * v,
        width: 208 * v,
        top: 200 * v,
        height: 74 * v,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(inteiroHud(_trofeus), key: const Key('home_trofeus'), style: barlow(60 * v, forte: true, cor: const Color(0xFFFFD23F)).copyWith(shadows: [Shadow(color: const Color(0xCC0A1F5C), blurRadius: 8 * v)])),
              SizedBox(width: 9 * v),
              Image.asset('${_pasta}trofeu_ouro.webp', height: 52 * v, filterQuality: FilterQuality.medium),
            ]),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 268 * v,
        child: Center(child: Text(_div.isEmpty ? '' : (prox == null ? 'Você está na maior liga' : 'Faltam ${inteiroHud(falta ?? max(0, ((prox['min'] as num?) ?? 0).toInt() - _trofeus))} para ${prox['nome']}'), key: const Key('home_liga_falta'), style: barlow(31 * v, cor: _cinza))),
      ),
      if (premios > 0) Positioned(left: 128 * v, top: 4 * v, child: SeloAviso(premios, u: v * .8, key: const Key('home_liga_premios'))),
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
            Positioned(left: 0, right: 0, bottom: 0, top: 100 * v, child: Image.asset('${_pasta}mesa.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
            Positioned(left: 26 * v, top: 17 * v, child: _titulo(v, 'MINHA MESA')),
            Positioned(left: 26 * v, top: 61 * v, child: Text(n == null ? 'Seus setups' : (n == 0 ? 'Escolha seus setups' : (n == 1 ? '1 setup ativo' : '$n setups ativos')), style: barlow(29 * v, cor: _cinza))),
          ]),
        ));
  }

  Widget _passe(BuildContext context, double v) {
    final p = (home['passe'] as Map?) ?? const {}, no = (p['no_nivel'] as num?)?.toDouble(), de = (p['pontos_nivel'] as num?)?.toDouble() ?? 0, prontos = (p['prontos'] as num?)?.toInt() ?? 0;
    final quadro = _Quadro(
      v: v,
      ouro: true,
      child: Stack(children: [
        Positioned(left: 25 * v, top: 31 * v, width: 58 * v, height: 54 * v, child: Image.asset('${_pasta}coroa.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        Positioned(left: 101 * v, top: 15 * v, child: _titulo(v, 'TICKER PASS')),
        Positioned(left: 101 * v, top: 67 * v, width: 298 * v, height: 24 * v, child: Conta(no != null && de > 0 ? (no / de).clamp(0.0, 1.0) : 0, builder: (x) => CustomPaint(painter: _Barra(v, x)))),
        if (no != null && de > 0) Positioned(right: 26 * v, top: 60 * v, child: Text('${no.toInt()}/${de.toInt()}', style: barlow(30 * v, cor: _claro))),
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
                  Positioned(left: 8 * v, right: 8 * v, top: 60 * v, bottom: 8 * v, child: Image.asset('assets/cofre/raro.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                  Positioned(left: 26 * v, top: 17 * v, child: _titulo(v, 'COFRES')),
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
              Positioned(left: 26 * v, top: 17 * v, child: _titulo(v, 'MISSÃO')),
              Positioned(left: 61 * v, top: 74 * v, width: 112 * v, height: 112 * v, child: missoesFeitas ? Icon(Icons.check_circle_outline_rounded, size: 100 * v, color: _ouroTexto) : CustomPaint(painter: _Mira(v))),
              if (pronta)
                Positioned(left: 0, right: 0, bottom: 11 * v, child: Center(child: Text('RESGATAR', style: barlow(29 * v, forte: true, cor: const Color(0xFF9CFFC2)))))
              else if (missoesFeitas)
                Positioned(left: 0, right: 0, bottom: 11 * v, child: Center(child: Text('Tudo feito', style: barlow(28 * v, cor: _cinza))))
              else if (m != null)
                Positioned(right: 25 * v, bottom: 15 * v, child: _conta(v, '$prog/$meta', const Key('home_missao_n'))),
            ]),
          ),
        ));
  }

  Widget _conta(double v, String t, Key k) => Text(t, key: k, style: barlow(31 * v, cor: _claro).copyWith(shadows: [Shadow(color: const Color(0xFF0B2A78), blurRadius: 5 * v), Shadow(color: const Color(0xFF0B2A78), blurRadius: 3 * v)]));

  /// Prêmio esperando: o quadro respira até o jogador tocar.
  Widget _respira(BuildContext context, bool sim, Widget f) =>
      !sim || !Efeitos.ligados(context) ? f : AnimatedBuilder(animation: pulso, child: f, builder: (_, f) => Transform.scale(scale: 1.012 + .012 * sin(pulso.value * 10 * pi), child: f));
}

Paint _deg(Rect a, List<Color> l, [List<double>? p]) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l, stops: p).createShader(a);
const _ouroBorda = [Color(0xFFFFE07A), Color(0xFFFFB41F)];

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

/// Quadro de vidro escuro com duas quinas cortadas na diagonal (em cima à esquerda e embaixo à direita).
class _Quadro extends StatelessWidget {
  const _Quadro({required this.v, required this.child, this.ouro = false, this.aceso = false});
  final double v;
  final Widget child;
  final bool ouro, aceso;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Vidro(v, ouro, aceso),
        foregroundPainter: _Vidro(v, ouro, aceso, borda: true),
        child: ClipPath(clipper: _Corte(v), child: SizedBox.expand(child: child)),
      );
}

Path _forma(Rect a, double v, [double d = 0]) {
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
  const _Corte(this.v);
  final double v;
  @override
  Path getClip(Size s) => _forma(Offset.zero & s, v, 1);
  @override
  bool shouldReclip(_Corte o) => o.v != v;
}

class _Vidro extends CustomPainter {
  const _Vidro(this.v, this.ouro, this.aceso, {this.borda = false});
  final double v;
  final bool ouro, aceso, borda;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    if (!borda) {
      if (aceso) c.drawPath(_forma(a, v), Paint()..color = const Color(0xB33DF08B)..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * v));
      c.drawPath(_forma(a, v), _deg(a, ouro ? const [Color(0xFF9A4DF0), Color(0xFF5B22BE)] : const [Color(0xFF2F86FA), Color(0xFF1F5FDC), Color(0xFF1A4CBE)]));
      return;
    }
    final p = _deg(a, ouro ? const [Color(0xFFFFE07A), Color(0xFFFFB41F)] : (aceso ? const [Color(0xFF8DFFB8), Color(0xFF33E07F)] : const [Color(0xFF8FD0FF), Color(0xFF4A9BFF)]))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4 * v;
    c.drawPath(_forma(a, v, 1.7), p);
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
    Offset o(double x, double y) => Offset((x - 100) * v, (y - 880) * v);
    final esq = Path()
      ..moveTo(o(214, 1006).dx, o(214, 1006).dy)
      ..cubicTo(o(268, 1066).dx, o(268, 1066).dy, o(350, 1104).dx, o(350, 1104).dy, o(451, 1117).dx, o(451, 1117).dy);
    final dir = Path()
      ..moveTo(o(683, 1115).dx, o(683, 1115).dy)
      ..cubicTo(o(776, 1100).dx, o(776, 1100).dy, o(856, 1064).dx, o(856, 1064).dy, o(911, 1006).dx, o(911, 1006).dy);
    final me = esq.computeMetrics().first, md = dir.computeMetrics().first, cheio = (me.length + md.length) * pct.clamp(0.0, 1.0);
    final t = Paint()..style = PaintingStyle.stroke;
    for (final (m, q) in [(me, min(cheio, me.length)), (md, max(0.0, cheio - me.length))]) {
      final todo = m.extractPath(0, m.length), ate = m.extractPath(0, q);
      final ouro = q > m.length * .5;
      c.drawPath(todo, t..strokeWidth = 39 * v..color = ouro ? const Color(0xFFFFC23A) : const Color(0xFF5FB0FF)..shader = null..maskFilter = null);
      c.drawPath(todo, t..strokeWidth = 33 * v..color = const Color(0xFF12348F));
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
    c.drawRRect(r(2.5), Paint()..color = const Color(0xFF32106F));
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

/// Sombra suave atrás do ícone e do nome, para não se perderem nas luzes da cidade.
class _Penumbra extends CustomPainter {
  const _Penumbra(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromCenter(center: Offset(s.width / 2, s.height * .56), width: s.width * 1.12, height: s.height * 1.2);
    c.drawOval(r, Paint()..shader = const RadialGradient(colors: [Color(0x99103A9E), Color(0x66103A9E), Color(0x00103A9E)], stops: [0, .5, 1]).createShader(r));
  }

  @override
  bool shouldRepaint(_Penumbra o) => o.v != v;
}

/// O clarão azul atrás da arena, com raios de luz girando bem devagar.
class _Clarao extends CustomPainter {
  _Clarao(this.t, {required this.girando}) : super(repaint: girando ? t : null);
  final Animation<double> t;
  final bool girando;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.shortestSide / 2, a = Rect.fromCircle(center: o, radius: r);
    c.drawCircle(o, r, Paint()..shader = const RadialGradient(colors: [Color(0xCC7FE3FF), Color(0x8046B4FF), Color(0x0046B4FF)], stops: [0, .55, 1]).createShader(a));
    final p = Paint()..shader = const RadialGradient(colors: [Color(0x66FFF3C4), Color(0x59FFF3C4), Color(0x00FFF3C4)], stops: [0, .62, 1]).createShader(a), g0 = girando ? t.value * pi / 3 : 0.0;
    for (var i = 0; i < 12; i++) {
      final g = g0 + i * pi / 6, l = i.isEven ? .12 : .07;
      c.drawPath(Path()..addPolygon([o, o + Offset(cos(g - l), sin(g - l)) * r, o + Offset(cos(g + l), sin(g + l)) * r], true), p);
    }
  }

  @override
  bool shouldRepaint(_Clarao o) => o.t != t || o.girando != girando;
}
