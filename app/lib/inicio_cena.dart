import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart' show Conta, Pressionavel, Salta;
import 'api.dart';
import 'cabecalho.dart' show SaldoAnimado, inteiroHud;
import 'cla/cla_arte.dart' show BrasaoClan;
import 'cofres.dart' show FilaCofres;
import 'ds.dart' show dsAlturaMenu;
import 'efeitos_home.dart' show Bolhas, Brilhos, Efeitos, LuzNaArte;
import 'pecas_ouro.dart';
import 'personagem/editor_pecas.dart' show FundoPalco;
import 'personagem/aro_vip.dart';
import 'personagem/cenario.dart';
import 'personagem/personagem.dart';
import 'tour.dart' show TourAlvo;

/// O desenho da tela inicial. Medidas da arte aprovada (1449 x 2576, com o menu de baixo em 2376): `u` é o tamanho na tela de 1 ponto dela.
/// O topo fica preso em cima, a bandeja dos cofres e o BATALHAR ficam presos no menu, e a arena da liga ocupa o que sobra no meio.
const _pasta = 'assets/inicio/';
const _marrom = Color(0xFF54300E);

/// Cenários com o desenho principal do lado esquerdo da arte: no cartão do jogador é esse lado que aparece.
const _cenarioEsquerda = {'touro', 'lua', 'garagem', 'portugal', 'samurai', 'italia', 'mexico', 'setup', 'inglaterra', 'india'};

class CenaInicio extends StatelessWidget {
  const CenaInicio({
    super.key,
    required this.api,
    required this.eu,
    required this.home,
    required this.saldo,
    required this.missao,
    required this.mensagens,
    required this.claAberto,
    required this.modo,
    required this.pulso,
    required this.aoTocar,
  });
  final Api api;

  /// Respostas de `/eu` e `/home` (vazias enquanto chegam).
  final Map eu, home;
  final num? saldo;

  /// A missão do dia que falta fazer ou resgatar; null = nenhuma.
  final Map? missao;
  final int mensagens;
  final bool claAberto;

  /// Nome do modo da batalha, como aparece no botão.
  final String modo;
  final Animation<double> pulso;

  /// perfil, carteira, loja, amigos, mensagens, menu, passe, treino, cla, conquistas, liga, mesa, batalhar ou modo.
  final void Function(String) aoTocar;

  Map get _comp => (home['competicao'] as Map?) ?? const {};
  Map get _div => (_comp['divisao'] as Map?) ?? const {};
  int get _trofeus => ((_comp['t'] ?? _div['trofeus'] ?? eu['trofeus']) as num? ?? 0).toInt();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, cs) {
        final w = cs.maxWidth, menu = dsAlturaMenu(context, w), barra = MediaQuery.paddingOf(context).top;
        // tela baixa: tudo diminui junto até 82%; daí em diante a tela rola
        final cheio = escalaArte(w), util = cs.maxHeight - menu - barra, u = (util / 2256).clamp(cheio * .82, cheio);
        final alt = max(cs.maxHeight, menu + barra + 2256 * u), x0 = (w - 1449 * u) / 2, chao = alt - menu;
        double cima(double y) => barra + (y - 120) * u;
        double baixo(double y) => chao - (2376 - y) * u;
        Widget em(double x, double y, double larg, double a, Widget f) => Positioned(left: x0 + x * u, top: y, width: larg * u, height: a * u, child: f);
        // a arena: do nome da liga até a barra dos troféus, no maior tamanho que couber
        final sobra = max(0.0, chao - barra - 2256 * u), sobe = min(sobra * .22, 70 * u), ini = cima(782), fim = baixo(1656) - sobe, folga = max(0.0, fim - ini);
        final hArena = min(folga - 210 * u, 930 * u), yArena = ini + 104 * u + max(0.0, folga - 210 * u - hArena) / 2, lArena = hArena * 1150 / 1055, cx = x0 + 770 * u;
        final passo = 223 * u + min(sobra * .14, 60 * u);
        return MediaQuery.withNoTextScaling(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              width: w,
              height: alt,
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _Fundo(u, Offset(cx, yArena + hArena * .5)))),
                if (Efeitos.ligados(context)) Positioned(left: x0, top: yArena - 60 * u, width: 1449 * u, height: hArena + 60 * u, child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: Bolhas(pulso, quantas: 22))))),
                Positioned(left: x0, top: yArena - 104 * u, width: 1449 * u, height: 100 * u, child: Center(child: SizedBox(width: (missao == null ? 690 : 640) * u, child: FittedBox(fit: BoxFit.scaleDown, child: _nomeLiga(u))))),
                Positioned(left: cx - lArena / 2, top: yArena, width: lArena, height: hArena, child: _arena(context, u)),
                Positioned(left: x0 + 370 * u, top: yArena + hArena + 6 * u, width: 710 * u, height: 100 * u, child: _barraLiga(u)),
                // topo
                em(64, cima(116), 416, 140, _xp(u)),
                em(512, cima(116), 460, 140, _dinheiro(u)),
                em(1010, cima(116), 376, 140, TourAlvo(id: 'cab_moedas', child: _tc(u))),
                em(40, cima(340), 846, 354, _jogador(u)),
                em(923, cima(340), 131, 132, _quadrado(u, 'amigos', 'Amigos', const Rect.fromLTWH(21, 28, 92, 78), aviso: ((home['amigos'] as Map?)?['pedidos'] as num?)?.toInt() ?? 0)),
                em(1087, cima(340), 131, 132, _quadrado(u, 'mensagens', 'Mensagens', const Rect.fromLTWH(21, 28, 90, 80), aviso: mensagens)),
                em(1251, cima(340), 131, 132, _quadrado(u, 'menu', 'Menu', const Rect.fromLTWH(27, 32, 78, 66))),
                em(914, cima(518), 476, 176, _brilhoPasse(context, u, _passe(u))),
                // laterais
                for (final (i, (id, nome)) in [('treino', 'Treino'), ('cla', claAberto ? 'Clã' : 'Clã 🔒'), ('conquistas', 'Conquistas')].indexed)
                  Positioned(left: x0 + 40 * u, top: cima(754) + i * passo, width: 218 * u, height: 190 * u, child: _redondo(u, id, nome)),
                if (missao != null) em(1077, cima(757), 305, 206, _pronta(context, missao!, _missaoDoDia(u, missao!))),
                // embaixo
                em(194, baixo(1680) - sobe, 1062, 342, FilaCofres(api: api, u: u)),
                em(60, baixo(2072), 1330, 252, _acao(u)),
              ]),
            ),
          ),
        );
      });

  Widget _toque(String id, String nome, Widget filho, {Key? key}) => Semantics(button: true, label: nome, child: Pressionavel(key: key ?? Key('home_$id'), aoTocar: () => aoTocar(id), child: filho));

  // ---- topo
  Widget _capsula(double u, {required double esq, required Widget filho, double cheia = 0}) => Positioned(
        left: esq * u,
        right: 4 * u,
        top: 24 * u,
        height: 99 * u,
        child: Conta(cheia, builder: (v) => CustomPaint(painter: _Capsula(u, v), child: filho)),
      );

  Widget _xp(double u) {
    final n = eu['nivel'] as Map?, tem = n?['xp_no_nivel'] is num && n?['xp_faixa'] is num;
    return _toque(
        'perfil',
        'Nível ${n?['nivel'] ?? ''}',
        Stack(children: [
          _capsula(u,
              esq: 62,
              cheia: ((n?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0),
              filho: Padding(
                padding: EdgeInsets.fromLTRB(84 * u, 14 * u, 30 * u, 14 * u),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(tem ? '${inteiroHud(n!['xp_no_nivel'])}/${inteiroHud(n['xp_faixa'])}' : '', style: _numero(44 * u))),
              )),
          Positioned(left: 0, top: 2 * u, width: 136 * u, height: 140 * u, child: Image.asset('${_pasta}estrela.webp', filterQuality: FilterQuality.medium)),
          Positioned(left: 26 * u, top: 40 * u, width: 78 * u, height: 70 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text('${n?['nivel'] ?? '—'}', key: const Key('home_nivel'), style: _numero(60 * u)))),
        ]),
        key: const Key('home_xp'));
  }

  Widget _dinheiro(double u) => _toque(
      'carteira',
      'Saldo',
      Stack(children: [
        _capsula(u, esq: 52, filho: Padding(padding: EdgeInsets.fromLTRB(106 * u, 12 * u, 26 * u, 12 * u), child: FittedBox(fit: BoxFit.scaleDown, child: SaldoAnimado(valor: saldo, estilo: _numero(57 * u))))),
        Positioned(left: 0, top: 6 * u, width: 156 * u, height: 134 * u, child: Image.asset('${_pasta}notas.webp', filterQuality: FilterQuality.medium)),
      ]),
      key: const Key('home_ts'));

  Widget _tc(double u) => _toque(
      'loja',
      'TickerCoins',
      Stack(children: [
        _capsula(u, esq: 40, filho: Padding(padding: EdgeInsets.fromLTRB(84 * u, 14 * u, 102 * u, 14 * u), child: FittedBox(fit: BoxFit.scaleDown, child: eu['moedas'] is num ? Conta(eu['moedas'] as num, doZero: false, builder: (v) => Text(inteiroHud(v.round()), style: _numero(54 * u))) : Text('—', style: _numero(54 * u))))),
        Positioned(left: 2 * u, top: 14 * u, width: 120 * u, height: 120 * u, child: Image.asset('${_pasta}tc.webp', filterQuality: FilterQuality.medium)),
        Positioned(right: 20 * u, top: 37 * u, width: 74 * u, height: 74 * u, child: CustomPaint(painter: _Mais(u))),
      ]),
      key: const Key('home_tc'));

  /// O cartão do jogador: o rosto no medalhão, nome, clã e troféus ao lado, e o cenário do perfil aparecendo à direita.
  Widget _jogador(double u) {
    final p = (eu['perfil'] as Map?) ?? const {}, cfg = personagemDe(p['personagem']), cenario = cfg['cenario'] ?? '';
    final cla = home['cla'] as Map?, nome = '${p['nome'] ?? p['usuario'] ?? ''}'.trim();
    // sem fundo escolhido, o círculo fica azul-claro: o dourado se misturaria com o aro
    final rosto = {...cfg, if (cfg['fundo'] == 'auto') 'fundo': 'ceu'}, naEsquerda = _cenarioEsquerda.contains(cenario), vip = temVip(cfg), esq = vip ? 352 : 330;
    const sombra = [Shadow(color: Color(0xE60B1828), blurRadius: 6), Shadow(color: Color(0xE60B1828), blurRadius: 3)];
    Widget linha(double topo, double alt, Widget f) => Positioned(left: esq * u, right: 40 * u, top: topo * u, height: alt * u, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: f));
    final medalhao = Positioned(
                left: 32 * u,
                top: 42 * u,
                width: 270 * u,
                height: 270 * u,
                child: AroVip(de: cfg, rosto: .84, furo: .87, child: CustomPaint(
                  painter: _Medalhao(u),
                  child: Padding(padding: EdgeInsets.all(19 * u), child: ClipOval(child: Transform.scale(scale: 1.16, child: PersonagemFigura(cfg: rosto, tamanho: 232 * u, busto: true)))),
                )),
              );
    final cartao = CustomPaint(
          painter: _CartaoJogador(u, false),
          foregroundPainter: _CartaoJogador(u, true),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(38 * u),
            child: Stack(children: [
              Positioned(
                left: (naEsquerda ? 580 : 352) * u,
                right: 0,
                top: 0,
                bottom: 0,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => LinearGradient(colors: const [Color(0x00FFFFFF), Color(0x59FFFFFF), Colors.white], stops: naEsquerda ? const [0, .12, .3] : const [0, .28, .56]).createShader(r),
                  // o cenário desenhado pelo app mostra as barras subindo, que ficam na ponta direita dele
                  child: cenariosDesenhados.contains(cenario) || cenario.isEmpty
                      ? Stack(clipBehavior: Clip.hardEdge, children: [Positioned(right: -14 * u, top: -46 * u, width: 996 * u, height: 598 * u, child: CustomPaint(painter: FundoPalco(.885 * u, calmo: cenario == 'calmo')))])
                      : CenarioPerfil(cenario, alinhamento: naEsquerda ? Alignment.centerLeft : Alignment.centerRight, desenho: (calmo) => FundoPalco(u, calmo: calmo)),
                ),
              ),
              if (!vip) medalhao,
              linha(66, 78, Text(nome.isEmpty ? 'Jogador' : nome, maxLines: 1, style: barlow(66 * u, forte: true).copyWith(shadows: sombra))),
              linha(
                  151,
                  52,
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    if (cla != null) Padding(padding: EdgeInsets.only(right: 10 * u), child: BrasaoClan(brasao: '${cla['brasao'] ?? ''}', tamanho: 42 * u)),
                    Text(cla == null ? 'Sem clã' : '${cla['nome']}', maxLines: 1, style: barlow(39 * u, cor: const Color(0xFFC3CFDC)).copyWith(shadows: sombra)),
                  ])),
              Positioned(
                left: esq * u,
                top: 218 * u,
                height: 72 * u,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: const Color(0xD90B1727), borderRadius: BorderRadius.circular(18 * u)),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18 * u),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('${_pasta}trofeu.webp', height: 52 * u, filterQuality: FilterQuality.medium),
                      SizedBox(width: 11 * u),
                      Text(inteiroHud(_trofeus), key: const Key('home_trofeus'), style: barlow(51 * u, forte: true, cor: const Color(0xFFE9BD63))),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        );
    return _toque(
        'perfil',
        'Meu Perfil',
        !vip ? cartao : Stack(clipBehavior: Clip.none, children: [Positioned.fill(child: cartao), medalhao]),
        key: const Key('home_avatar'));
  }

  Widget _quadrado(double u, String id, String nome, Rect r, {int aviso = 0}) => _toque(
      id,
      nome,
      Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CustomPaint(painter: _Quadrado(u))),
        Positioned(left: r.left * u, top: r.top * u, width: r.width * u, height: r.height * u, child: Image.asset('$_pasta$id.webp', filterQuality: FilterQuality.medium)),
        if (aviso > 0) Positioned(right: -15 * u, top: -15 * u, child: SeloAviso(aviso, u: u)),
      ]));

  Widget _passe(double u) {
    final p = (home['passe'] as Map?) ?? const {}, no = (p['no_nivel'] as num?)?.toDouble(), de = (p['pontos_nivel'] as num?)?.toDouble() ?? 0, prontos = (p['prontos'] as num?)?.toInt() ?? 0;
    return _toque(
        'passe',
        'Ticker Pass',
        Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: Image.asset('${_pasta}passe.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
          Positioned.fill(child: LuzNaArte('${_pasta}passe.webp', t: pulso, vezes: 4, atraso: .5)),
          if (no != null && de > 0) ...[
            Positioned(
              left: 178 * u,
              top: 99 * u,
              width: 240 * u,
              height: 40 * u,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Conta(
                  (.13 + .87 * no / de).clamp(0.0, 1.0),
                  builder: (v) => FractionallySizedBox(
                    widthFactor: v,
                    heightFactor: 1,
                    child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(20 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFDE86), Color(0xFFE0A03E)]))),
                  ),
                ),
              ),
            ),
            textoArte(u, '${no.toInt()}/${de.toInt()}', 32, cy: 119, l: 214, r: 60, al: Alignment.center, forte: true, sombra: _contorno(u, 3)),
          ],
          Positioned(left: 148 * u, top: 89 * u, width: 60 * u, height: 60 * u, child: CustomPaint(painter: _Losango(u))),
          textoArte(u, '${p['nivel'] ?? '—'}', 35, cy: 119, l: 158, larg: 40, al: Alignment.center, forte: true, cor: _marrom),
          if (prontos > 0) Positioned(right: -4 * u, top: -12 * u, child: SeloAviso(prontos, u: u)),
        ]));
  }

  /// O bilhete do Pass é o que mais chama no topo: uma luz que vai do dourado ao roxo atrás, brilhos na borda e, com prêmio esperando, ele pula de vez em quando.
  Widget _brilhoPasse(BuildContext context, double u, Widget bilhete) {
    if (!Efeitos.ligados(context)) return bilhete;
    final esperando = (((home['passe'] as Map?)?['prontos'] as num?) ?? 0) > 0;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 18 * u, vertical: 12 * u),
          child: AnimatedBuilder(
            animation: pulso,
            builder: (_, __) {
              final k = .5 + .5 * sin(pulso.value * 8 * pi);
              return DecoratedBox(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30 * u), boxShadow: [BoxShadow(color: Color.lerp(const Color(0xFFFFC23D), const Color(0xFFB45CFF), .5 + .5 * sin(pulso.value * 4 * pi))!.withValues(alpha: .4 + .4 * k), blurRadius: (30 + 26 * k) * u, spreadRadius: (4 + 8 * k) * u)]),
              );
            },
          ),
        ),
      ),
      Positioned.fill(
        child: AnimatedBuilder(
          animation: pulso,
          child: bilhete,
          builder: (_, f) {
            // duas balançadas curtas a cada 5 s
            final v = (pulso.value * 2 % 1.0) / .16, b = v < 1 && esperando ? sin(v * 4 * pi) * (1 - v) : 0.0;
            return Transform.rotate(angle: b * .05, child: Transform.scale(scale: 1 + b.abs() * .05, child: f));
          },
        ),
      ),
      Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: Brilhos(pulso, quantos: 9, voltas: 5, tam: 24 * u))))),
    ]);
  }

  // ---- laterais
  Widget _redondo(double u, String id, String nome) {
    final b = _toque(
        id,
        nome,
        Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 29 * u, top: 0, width: 160 * u, height: 160 * u, child: CustomPaint(painter: _Disco(u))),
          Positioned(left: 56 * u, top: 25 * u, width: 106 * u, height: 110 * u, child: Image.asset('$_pasta$id.webp', filterQuality: FilterQuality.medium)),
          textoArte(u, nome, 36.5, cy: 160, l: 0, r: 0, al: Alignment.center, forte: true, sombra: _contorno(u, 5)),
        ]));
    return id == 'treino' ? TourAlvo(id: 'home_treino', child: b) : b;
  }

  Widget _missaoDoDia(double u, Map m) {
    final prog = ((m['progresso'] as num?) ?? 0).toDouble(), meta = max(1.0, ((m['meta'] as num?) ?? 1).toDouble()), pronta = prog >= meta;
    return _toque(
        'missao',
        'Missão do dia',
        CustomPaint(
          painter: _Cartao(u, pronta),
          child: Stack(children: [
            textoArte(u, 'MISSÃO DO DIA', 36.8, cy: 40, l: 22, r: 22, al: Alignment.center, forte: true, cor: const Color(0xFFE9BD63)),
            Positioned(left: 22 * u, right: 22 * u, top: 74 * u, height: 58 * u, child: Center(child: Text('${m['nome']}', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: barlow(('${m['nome']}'.length > 19 ? 26 : 32.7) * u, cor: const Color(0xFFDDE6F0)).copyWith(height: 1.08)))),
            Positioned(left: 28 * u, right: 26 * u, top: 136 * u, height: 43 * u, child: Conta(prog / meta, builder: (v) => CustomPaint(painter: _Barra(u, v, pronta ? const [Color(0xFF6FE39A), Color(0xFF2E9E5B)] : const [Color(0xFFF7CF7C), Color(0xFFC98F3C)])))),
            textoArte(u, pronta ? 'RESGATAR' : '${prog.toInt()}/${meta.toInt()}', pronta ? 28 : 31.7, cy: 158, l: 30, r: 28, al: Alignment.center, forte: true, sombra: _contorno(u, 3)),
          ]),
        ));
  }

  /// Missão terminada: o cartão respira até o jogador resgatar.
  Widget _pronta(BuildContext context, Map m, Widget f) => ((m['progresso'] as num?) ?? 0) < ((m['meta'] as num?) ?? 1) || !Efeitos.ligados(context)
      ? f
      : AnimatedBuilder(animation: pulso, child: f, builder: (_, f) => Transform.scale(scale: 1.025 + .025 * sin(pulso.value * 12 * pi), child: f));

  // ---- a liga
  Widget _nomeLiga(double u) => Stack(children: [
        Text('LIGA ${'${_div['nome'] ?? ''}'.toUpperCase()}', style: barlow(77 * u, forte: true, cor: const Color(0xCC07101D)).copyWith(shadows: [Shadow(color: const Color(0xCC07101D), offset: Offset(0, 5 * u), blurRadius: 8 * u)])),
        ShaderMask(
          shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE9AE), Color(0xFFD9A24C)], stops: [.25, .8]).createShader(r),
          child: ExcludeSemantics(child: Text('LIGA ${'${_div['nome'] ?? ''}'.toUpperCase()}', key: const Key('home_liga_nome'), style: barlow(77 * u, forte: true))),
        ),
      ]);

  Widget _arena(BuildContext context, double u) {
    final arte = Image.asset('assets/arena/${_div['id'] ?? 'bronze'}.webp',
        key: const Key('home_palco'), fit: BoxFit.contain, alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => Image.asset('assets/arena/bronze.webp', fit: BoxFit.contain, alignment: Alignment.bottomCenter));
    return _toque(
        'liga',
        'Liga ${_div['nome'] ?? ''}',
        CustomPaint(
          painter: _Sombra(u),
          child: Efeitos.ligados(context) ? AnimatedBuilder(animation: pulso, child: arte, builder: (_, f) => Transform.translate(offset: Offset(0, -7 * u * (1 - cos(pulso.value * 4 * pi)) / 2), child: f)) : arte,
        ),
        key: const Key('home_arena'));
  }

  Widget _barraLiga(double u) {
    final prox = _div['prox'] as Map?;
    return IgnorePointer(
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(left: 40 * u, right: 0, top: 22 * u, height: 62 * u, child: Conta((_div['pct'] as num?) ?? 0, tempo: const Duration(milliseconds: 1300), builder: (v) => CustomPaint(painter: _Barra(u, v, const [Color(0xFFFFD98C), Color(0xFFD08F3E)], fio: 5)))),
        textoArte(u, prox == null ? inteiroHud(_trofeus) : '${inteiroHud(_trofeus)}/${inteiroHud((prox['min'] as num?) ?? 0)}', 39, cy: 53, l: 110, r: 20, al: Alignment.center, forte: true, sombra: _contorno(u, 4), key: const Key('home_liga_barra')),
        Positioned(left: -14 * u, top: -22 * u, width: 150 * u, height: 150 * u, child: Image.asset('assets/liga/escudo_${_div['id'] ?? 'bronze'}.webp', filterQuality: FilterQuality.medium)),
      ]),
    );
  }

  // ---- BATALHAR, com a Minha Mesa e a Liga dos lados (medidas dentro do recorte de 1330 x 252)
  Widget _acao(double u) {
    final premios = (_comp['premios'] as num?)?.toInt() ?? 0;
    Widget lado(double x, double larg, String id, String nome, Key key) =>
        Positioned(left: x * u, top: 14 * u, width: larg * u, height: 222 * u, child: Semantics(button: true, label: nome, child: GestureDetector(key: key, behavior: HitTestBehavior.opaque, onTap: () => aoTocar(id))));
    final batalhar = _toque(
        'batalhar',
        'Batalhar',
        Stack(children: [
          Positioned.fill(child: Image.asset('${_pasta}batalhar.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
          Positioned.fill(child: LuzNaArte('${_pasta}batalhar.webp', t: pulso, vezes: 3)),
          Positioned(
            left: 130 * u,
            top: 122 * u,
            width: 382 * u,
            height: 92 * u,
            child: GestureDetector(
              key: const Key('home_modo'),
              behavior: HitTestBehavior.opaque,
              onTap: () => aoTocar('modo'),
              child: Align(
                alignment: const Alignment(0, -.2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(modo, style: barlow(41.7 * u, cor: _marrom)),
                    Icon(Icons.keyboard_arrow_down_rounded, size: 46 * u, color: _marrom),
                  ]),
                ),
              ),
            ),
          ),
        ]));
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: 370 * u,
        top: 24 * u,
        width: 590 * u,
        height: 204 * u,
        child: AnimatedBuilder(
          animation: pulso,
          builder: (_, __) => DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(60 * u), boxShadow: [BoxShadow(color: const Color(0xFFE9A93A).withValues(alpha: .30 + .20 * sin(pulso.value * 10 * pi)), blurRadius: 46 * u, spreadRadius: 8 * u)])),
        ),
      ),
      Positioned.fill(child: Image.asset('${_pasta}acao.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
      lado(8, 330, 'mesa', 'Minha Mesa', const Key('home_deck')),
      Positioned(left: 992 * u, top: 14 * u, width: 330 * u, height: 222 * u, child: const TourAlvo(id: 'home_liga', child: SizedBox.expand())),
      lado(992, 330, 'liga', 'Liga', const Key('home_liga_botao')),
      Positioned(left: 344 * u, top: 4 * u, width: 642 * u, height: 244 * u, child: TourAlvo(id: 'home_trade', child: TourAlvo(id: 'home_rank', child: batalhar))),
      if (premios > 0) Positioned(right: -4 * u, top: -4 * u, child: IgnorePointer(child: SeloAviso(premios, u: u, key: const Key('home_liga_premios')))),
    ]);
  }
}

TextStyle _numero(double t) => barlow(t, forte: true).copyWith(shadows: [Shadow(color: const Color(0xB3081423), offset: Offset(0, t * .05), blurRadius: t * .08)]);

List<Shadow> _contorno(double u, double e) => [for (final (x, y) in const [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0), (0.0, 1.4)]) Shadow(color: const Color(0xD90A1626), offset: Offset(x * e * .6 * u, y * e * .6 * u), blurRadius: e * .6 * u)];

Paint _deg(Rect a, List<Color> l, [List<double>? p]) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l, stops: p).createShader(a);
Paint _som(double u, double b) => Paint()
  ..color = const Color(0x8C050B16)
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, b * u);
const _ouroBorda = [Color(0xFFE4C078), Color(0xFF9E7B40)];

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

/// Fundo do mar: azul-noite com a luz descendo sobre a arena. De propósito calmo, para a arena saltar na frente.
class _Fundo extends CustomPainter {
  _Fundo(this.u, this.luz);
  final double u;
  final Offset luz;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    c.drawRect(a, _deg(a, const [Color(0xFF091626), Color(0xFF0D2138), Color(0xFF0A192B), Color(0xFF091626)], const [0, .42, .74, 1]));
    c.saveLayer(a, Paint()..blendMode = BlendMode.plus);
    for (final (x, l, f) in const [(-420.0, 150.0, .13), (-150.0, 210.0, .17), (170.0, 170.0, .15), (430.0, 120.0, .11)]) {
      final topo = luz.dx + x * .45 * u, fim = luz.dx + x * 1.5 * u, y1 = luz.dy + 560 * u;
      c.drawPath(
          Path()
            ..moveTo(topo - l * .25 * u, 0)
            ..lineTo(topo + l * .25 * u, 0)
            ..lineTo(fim + l * u, y1)
            ..lineTo(fim - l * u, y1)
            ..close(),
          Paint()
            ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0x0048A6E0), const Color(0xFF48A6E0).withValues(alpha: f), const Color(0x0048A6E0)], stops: const [.1, .45, 1]).createShader(Rect.fromLTRB(0, 0, s.width, y1))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 26 * u));
    }
    final r = Rect.fromCenter(center: luz, width: 1700 * u, height: 1350 * u);
    c.drawOval(r, Paint()..shader = const RadialGradient(colors: [Color(0x8C1F79B8), Color(0x401A5E94), Color(0x00124468)], stops: [0, .55, 1]).createShader(r));
    c.restore();
  }

  @override
  bool shouldRepaint(_Fundo o) => o.u != u || o.luz != luz;
}

class _Sombra extends CustomPainter {
  _Sombra(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) => c.drawOval(Rect.fromCenter(center: Offset(s.width * .52, s.height * .86), width: s.width * .94, height: s.height * .30), Paint()
    ..color = const Color(0xB3030912)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, 34 * u));
  @override
  bool shouldRepaint(_Sombra o) => o.u != u;
}

class _Capsula extends CustomPainter {
  _Capsula(this.u, this.cheia);
  final double u, cheia;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular(s.height));
    c.drawRRect(r(0).shift(Offset(0, 6 * u)), _som(u, 9));
    c.drawRRect(r(0), _deg(a, _ouroBorda));
    c.drawRRect(r(6), _deg(a, const [Color(0xFF14253C), Color(0xFF1B3047)]));
    if (cheia > 0) {
      final f = a.deflate(12 * u), larg = 60 * u + (f.width - 60 * u) * cheia;
      final b = Rect.fromLTWH(f.left, f.top, larg, f.height);
      c.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(26 * u)), _deg(b, const [Color(0xFF3FA4E4), Color(0xFF1E66B0)]));
    }
  }

  @override
  bool shouldRepaint(_Capsula o) => o.u != u || o.cheia != cheia;
}

class _Mais extends CustomPainter {
  _Mais(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, m = a.center;
    c.drawCircle(m, s.width / 2, _deg(a, const [Color(0xFFFFE08E), Color(0xFFC98A33)]));
    c.drawCircle(m, s.width / 2 - 5 * u, _deg(a, const [Color(0xFFF0BC57), Color(0xFFDDA143)]));
    final p = Paint()..color = const Color(0xFF6B4214);
    for (final (l, h) in [(40.0, 9.0), (9.0, 40.0)]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: m, width: l * u, height: h * u), Radius.circular(3 * u)), p);
    }
  }

  @override
  bool shouldRepaint(_Mais o) => o.u != u;
}

/// O cartão do jogador: atrás, a sombra e o azul com a luz do medalhão; na frente, a borda de ouro.
class _CartaoJogador extends CustomPainter {
  _CartaoJogador(this.u, this.frente);
  final double u;
  final bool frente;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((38 - d * .8) * u));
    if (frente) {
      c.drawDRRect(r(0), r(7), _deg(a, const [Color(0xFFF0D083), Color(0xFFB98F4C)]));
      return;
    }
    c.drawRRect(r(0).shift(Offset(0, 8 * u)), _som(u, 11));
    c.drawRRect(r(1), Paint()..color = const Color(0xFF122740));
    final m = Offset(167 * u, 177 * u);
    c.drawRRect(r(1), Paint()..shader = const RadialGradient(colors: [Color(0xB3306A94), Color(0x73255476), Color(0x00122740)], stops: [.4, .62, 1]).createShader(Rect.fromCircle(center: m, radius: 270 * u)));
  }

  @override
  bool shouldRepaint(_CartaoJogador o) => o.u != u;
}

/// O aro de ouro do rosto, com o fio claro por dentro.
class _Medalhao extends CustomPainter {
  _Medalhao(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, m = a.center, r = s.width / 2;
    c.drawCircle(m + Offset(0, 7 * u), r, _som(u, 9));
    c.drawCircle(m, r, _deg(a, const [Color(0xFFE9C46F), Color(0xFF9C6B2A)]));
    c.drawCircle(m, r - 3 * u, _deg(a, const [Color(0xFFF7DB8D), Color(0xFFE2B257), Color(0xFFC08A3C)], const [0, .5, 1]));
    c.drawCircle(m, r - 14 * u, _deg(a, const [Color(0xFFA87733), Color(0xFFF3D389)]));
  }

  @override
  bool shouldRepaint(_Medalhao o) => o.u != u;
}

class _Quadrado extends CustomPainter {
  _Quadrado(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((26 - d * .7) * u));
    c.drawRRect(r(0).shift(Offset(0, 7 * u)), _som(u, 9));
    c.drawRRect(r(0), _deg(a, const [Color(0xFF5378A6), Color(0xFF35557F)]));
    c.drawRRect(r(6), Paint()..color = const Color(0xFF10233B));
    c.drawRRect(r(11), _deg(a, const [Color(0xFF26496F), Color(0xFF1B3451)]));
    c.drawRRect(r(14), _deg(a, const [Color(0xFF1C3856), Color(0xFF192F49)]));
  }

  @override
  bool shouldRepaint(_Quadrado o) => o.u != u;
}

class _Disco extends CustomPainter {
  _Disco(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, m = a.center, r = s.width / 2;
    c.drawCircle(m + Offset(0, 7 * u), r, _som(u, 10));
    c.drawCircle(m, r, _deg(a, const [Color(0xFF8DB2D6), Color(0xFF4D7AA8)]));
    c.drawCircle(m, r - 8 * u, Paint()..color = const Color(0xFF10233B));
    c.drawCircle(m, r - 13 * u, _deg(a, const [Color(0xFF2C5580), Color(0xFF214264)]));
    c.drawCircle(m, r - 16 * u, _deg(a, const [Color(0xFF1C3957), Color(0xFF1D3B5B)]));
  }

  @override
  bool shouldRepaint(_Disco o) => o.u != u;
}

class _Losango extends CustomPainter {
  _Losango(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, l = s.width / sqrt2;
    void q(double d, Paint p) => c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: l - d * u, height: l - d * u), Radius.circular(6 * u)), p);
    c.save();
    c.translate(a.center.dx, a.center.dy);
    c.rotate(pi / 4);
    q(-4, Paint()..color = const Color(0xFF7A4B16));
    q(2, Paint()..color = const Color(0xFFFFE9A8));
    q(8, Paint()..color = const Color(0xFFF0BE58));
    c.restore();
  }

  @override
  bool shouldRepaint(_Losango o) => o.u != u;
}

class _Cartao extends CustomPainter {
  _Cartao(this.u, this.aceso);
  final double u;
  final bool aceso;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((26 - d) * u));
    c.drawRRect(r(0).shift(Offset(0, 7 * u)), _som(u, 10));
    if (aceso) c.drawRRect(r(0), Paint()..color = const Color(0x994CC37F)..maskFilter = MaskFilter.blur(BlurStyle.outer, 16 * u));
    c.drawRRect(r(0), _deg(a, _ouroBorda));
    c.drawRRect(r(6), _deg(a, const [Color(0xFF203A58), Color(0xFF1B3049)]));
    c.save();
    c.clipRRect(r(6));
    c.drawRect(Rect.fromLTWH(0, 0, s.width, 70 * u), Paint()..color = const Color(0x7310223A));
    c.restore();
  }

  @override
  bool shouldRepaint(_Cartao o) => o.u != u || o.aceso != aceso;
}

class _Barra extends CustomPainter {
  _Barra(this.u, this.pct, this.cores, {this.fio = 3});
  final double u, pct, fio;
  final List<Color> cores;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular(s.height));
    if (fio > 3) c.drawRRect(r(0).shift(Offset(0, 6 * u)), _som(u, 9));
    c.drawRRect(r(0), fio > 3 ? _deg(a, _ouroBorda) : (Paint()..color = const Color(0xFF3A5677)));
    c.drawRRect(r(fio), Paint()..color = const Color(0xFF12223A));
    if (pct <= 0) return;
    final f = a.deflate((fio + 2) * u);
    final b = Rect.fromLTWH(f.left, f.top, f.height + (f.width - f.height) * pct.clamp(0.0, 1.0), f.height);
    c.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(f.height)), _deg(b, cores));
  }

  @override
  bool shouldRepaint(_Barra o) => o.u != u || o.pct != pct || o.cores != cores;
}
