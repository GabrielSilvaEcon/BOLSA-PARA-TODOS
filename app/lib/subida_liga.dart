import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'cena_arte.dart';
import 'corpo_inteiro.dart' show CorpoErguido;
import 'efeitos_home.dart' show Efeitos;
import 'mesa/mesa_nativa.dart' show confrontoPartida;
import 'monitor_setup.dart';
import 'pecas_ouro.dart' show barlow;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'revelacao.dart' show milhar;
import 'uniforme.dart' show arteCorpo;
import 'som.dart';

const _ids = ['bronze', 'prata', 'ouro', 'platina', 'diamante', 'lenda'];
const _luz = {'bronze': Color(0xFFFFAE56), 'prata': Color(0xFFBFDFFF), 'ouro': Color(0xFFFFCB49), 'platina': Color(0xFFFF9A86), 'diamante': Color(0xFF8FE3FF), 'lenda': Color(0xFFFFCB49)};

/// Festa de subir de liga: só aparece quando a partida mudou o jogador de liga ([t] é o `trofeus` do fim da partida).
Future<void> celebrarSubida(BuildContext context, Map t) async {
  final dv = t['dv'];
  if (t['subiu'] != true || dv is! Map || !_ids.contains(dv['id'])) return;
  await showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 250),
    transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    pageBuilder: (_, __, ___) => SubidaLigaTela(
      liga: '${dv['id']}',
      nome: '${dv['nome'] ?? ''}'.replaceFirst(RegExp('^liga ', caseSensitive: false), ''),
      trofeus: ((t['t'] as num?) ?? 0).toInt(),
      avatar: (confrontoPartida?['voce'] as Map?)?['avatar_img'],
    ),
  );
}

/// Dentro da arena: o gráfico sobe bloco a bloco, bate na resistência e ROMPE — o emblema antigo se quebra nas mãos do jogador, a arena vira a
/// da liga nova e o emblema novo cai do céu. Medidas em pontos da tela aprovada (1189 x 2576). Tocar adianta a cena.
class SubidaLigaTela extends StatefulWidget {
  const SubidaLigaTela({super.key, required this.liga, required this.nome, required this.trofeus, this.avatar});
  final String liga, nome;
  final int trofeus;
  final Object? avatar;

  @override
  State<SubidaLigaTela> createState() => _SubidaLigaTelaState();
}

class _SubidaLigaTelaState extends State<SubidaLigaTela> with TickerProviderStateMixin {
  static const _rompe = .40, _crava = .53;
  static const _trilha = [(.05, 'seq_2'), (.12, 'seq_3'), (.19, 'seq_4'), (.27, 'tique'), (.34, 'seq_5'), (_rompe, 'ativar'), (_crava, 'recorde'), (.62, 'vitoria')];
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 5000))..addListener(_marcos);
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  int _marco = 0;
  bool _comecou = false, _pulou = false;

  late final String _antes = _ids[max(0, _ids.indexOf(widget.liga) - 1)];

  /// Na Sardinha ninguém sobe, então ela só aparece como a arena de onde o jogador saiu.
  static String _arena(String liga) => 'assets/liga/${liga == 'bronze' ? 'mundo' : 'dentro'}_$liga.webp';

  // as peças que não mudam de quadro para quadro
  late final _corpo = RepaintBoundary(child: CorpoErguido(avatar: widget.avatar));
  late final _fundoAntes = Image.asset(_arena(_antes), fit: BoxFit.cover), _fundo = Image.asset(_arena(widget.liga), fit: BoxFit.fill);
  late final _escudoAntes = Image.asset('assets/liga/escudo_$_antes.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium);
  late final _escudo = Image.asset('assets/liga/escudo_${widget.liga}.webp', key: const Key('subida_escudo'), fit: BoxFit.contain, filterQuality: FilterQuality.medium);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    for (final a in [_arena(widget.liga), _arena(_antes), for (final p in ['escudo_${widget.liga}', 'escudo_$_antes', 'subiu', 'pedestal']) 'assets/liga/$p.webp', 'assets/arena/${widget.liga}.webp', 'assets/cofre/epico.webp']) {
      precacheImage(AssetImage(a), context);
    }
    precacheImage(arteCorpo('liga/corpo_ergue', widget.avatar), context);
    if (Efeitos.ligados(context)) {
      _vivo.repeat();
      _a.forward();
    } else {
      _a.value = 1;
      Som.tocar('recorde');
    }
  }

  void _marcos() {
    while (!_pulou && _marco < _trilha.length && _a.value >= _trilha[_marco].$1) {
      if (_a.isAnimating) {
        final m = _trilha[_marco].$1;
        Som.tocar(_trilha[_marco].$2);
        m == _rompe || m == _crava ? HapticFeedback.heavyImpact() : HapticFeedback.selectionClick();
      }
      _marco++;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    _vivo.dispose();
    super.dispose();
  }

  double _f(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_a.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0E275C),
        child: GestureDetector(
          key: const Key('subida_liga'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_a.value >= 1) return;
            _pulou = true;
            _a.value = 1;
          },
          child: AnimatedBuilder(animation: Listenable.merge([_a, _vivo]), builder: (_, __) => _cena()),
        ),
      );

  Widget _cena() {
    final v = _a.value, s = _vivo.value * 24, rompeu = v >= _rompe, cor = _luz[widget.liga]!;
    // treme cada vez mais forte até romper e de novo quando o emblema chega às mãos
    final forca = rompeu ? 34 * (1 - _f(_rompe, _rompe + .08)) + (v >= _crava ? 20 * (1 - _f(_crava, _crava + .07)) : 0) : 8 * _f(.26, _rompe, Curves.easeIn);
    final clarao = rompeu ? 1 - _f(_rompe, _rompe + .12) : 0.0, titulo = _f(.60, .69, Curves.easeOutBack), nome = _f(.67, .75, Curves.easeOutBack), fita = _f(.77, .85);
    // o corpo sente o peso do emblema e depois respira
    final peso = v < _crava ? .035 * _f(.26, _rompe, Curves.easeIn) * (rompeu ? 1 - _f(_rompe, _rompe + .05) : 1) : .085 * (1 - _f(_crava, _crava + .13, Curves.elasticOut)), alto = 1 - peso + .006 * sin(s * 2.1);
    return CenaArte(
      foco: 1640,
      zoom: rompeu ? 1.10 - .10 * _f(_rompe, .8) : 1 + .05 * _f(0, _rompe, Curves.easeInOut),
      tremor: Offset(sin(v * 610), cos(v * 730)) * forca,
      fundo: Stack(fit: StackFit.expand, children: [
        rompeu ? _fundo : _fundoAntes,
        if (!rompeu) const ColoredBox(color: Color(0x73050A1C)),
      ]),
      sobre: [if (clarao > 0) IgnorePointer(child: ColoredBox(color: Colors.white.withValues(alpha: clarao)))],
      filhos: (u) {
        const pes = 1636.0, le = 552.0, ae = 540.0, xe = 597.0, ye = 792.0;                 // os pés e o emblema
        final sobe = (pes - ye - ae / 2) * (1 - alto);                                    // o emblema acompanha as mãos
        final cai = _f(_rompe + .04, _crava, Curves.easeInCubic);
        Widget emblema(Widget im, {double escala = 1, double dy = 0}) => Positioned(
            left: (xe - le / 2) * u, top: (ye - ae / 2 + sobe + dy) * u, width: le * u, height: ae * u, child: Transform.scale(scale: escala, child: im));
        return [
          Positioned.fill(child: CustomPaint(painter: _Fundo(s, u, v, cor))),
          Positioned(left: 309 * u, top: 1553 * u, width: 572 * u, child: const Image(image: AssetImage('assets/liga/pedestal.webp'))),
          if (!rompeu) emblema(_escudoAntes, escala: 1 + .07 * _f(.28, _rompe, Curves.easeInQuad)),
          if (rompeu && v < _rompe + .17)
            for (var k = 0; k < 12; k++)
              emblema(() {
                final foge = _f(_rompe, _rompe + .17), a = (k + .5) * pi / 6;
                return Opacity(
                  opacity: 1 - foge,
                  child: Transform.translate(
                    offset: (Offset(cos(a), sin(a)) * (820 * foge) + Offset(0, 260 * foge * foge)) * u,
                    child: Transform.rotate(angle: (k.isEven ? 2.2 : -2.2) * foge, child: ClipPath(clipper: _Caco(k), child: _escudoAntes)),
                  ),
                );
              }()),
          if (v > _rompe + .04) emblema(_escudo, dy: -1250 * (1 - cai), escala: 1 + .10 * sin(pi * _f(_crava, _crava + .10))),
          Positioned(
            left: (594 - 425 / 2) * u,
            top: (pes - 626) * u,
            width: 425 * u,
            height: 633 * u,
            child: Transform.scale(scaleY: alto, scaleX: 1 + peso * .5, alignment: Alignment.bottomCenter, child: _corpo),
          ),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Frente(s, u, v, cor)))),
          Positioned(
            left: 176 * u,
            top: 152 * u,
            width: 840 * u,
            child: Opacity(
              opacity: titulo.clamp(0.0, 1.0),
              child: Transform.scale(scale: 1.9 - .9 * titulo, child: const Image(key: Key('subida_titulo'), image: AssetImage('assets/liga/subiu.webp'), semanticLabel: 'Você subiu de liga!')),
            ),
          ),
          Positioned(
            left: 90 * u,
            right: 90 * u,
            top: 1680 * u,
            height: 154 * u,
            child: Center(
              child: Opacity(
                opacity: nome.clamp(0.0, 1.0),
                child: Transform.scale(scale: .4 + .6 * nome, child: LetraRelevo(widget.nome.toUpperCase(), key: const Key('subida_nome'), tam: 117, u: u, contorno: const Color(0xFF4A2A10))),
              ),
            ),
          ),
          Positioned(
            left: 200 * u,
            right: 200 * u,
            top: 1816 * u,
            height: 74 * u,
            child: Opacity(
              opacity: _f(.72, .80),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/ranking/icone_trofeu.webp', width: 64 * u, height: 64 * u),
                  SizedBox(width: 14 * u),
                  Text('${milhar((widget.trofeus * _f(.72, .90)).round())} TROFÉUS', key: const Key('subida_trofeus'), textScaler: TextScaler.noScaling, style: barlow(58 * u, forte: true, cor: const Color(0xFFFAC550)).copyWith(shadows: [Shadow(color: const Color(0xCC000000), blurRadius: 8 * u, offset: Offset(0, 3 * u))])),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 58 * u,
            top: 1906 * u,
            width: 1073 * u,
            height: 212 * u,
            child: Opacity(
              opacity: fita,
              child: Transform.scale(
                scaleX: .3 + .7 * fita,
                child: CustomPaint(
                  painter: _Fita(u),
                  child: Stack(children: [
                    Positioned(left: 288 * u, top: 24 * u, width: 150 * u, height: 142 * u, child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x99576582), BlendMode.srcATop), child: _escudoAntes)),
                    Positioned(left: 470 * u, top: 58 * u, child: SetaCheia(larg: 122 * u, cores: const [Color(0xFFFFDB66), Color(0xFFF0AD2A)])),
                    Positioned(left: 602 * u, top: 0, width: 210 * u, height: 190 * u, child: CustomPaint(painter: _Halo(cor))),
                    Positioned(left: 624 * u, top: 14 * u, width: 166 * u, height: 162 * u, child: Transform.scale(scale: 1 + .03 * sin(s * 3), child: Image.asset('assets/liga/escudo_${widget.liga}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium))),
                  ]),
                ),
              ),
            ),
          ),
          for (final (i, (x, nomeCartao, im)) in [
            (88.0, 'NOVA ARENA', Image.asset('assets/arena/${widget.liga}.webp', fit: BoxFit.contain)),
            (435.0, 'NOVOS SETUPS', Center(child: MonitorSetup(s: const {'id': 'martelo'}, larg: 164 * u, nivel: 3))),
            (783.0, 'PRÊMIOS MAIORES', Image.asset('assets/cofre/epico.webp', fit: BoxFit.contain)),
          ].indexed)
            () {
              final c = _f(.82 + i * .03, .90 + i * .03, Curves.easeOutBack);
              return Positioned(
                left: x * u,
                top: (2137 + 50 * (1 - c)) * u,
                width: 318 * u,
                height: 220 * u,
                child: Opacity(
                  opacity: c.clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20 * u),
                      border: Border.all(color: const Color(0xFFDBA03F), width: 4 * u),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0214898), Color(0xF01B397C)]),
                      boxShadow: [BoxShadow(color: const Color(0x80000000), blurRadius: 14 * u, offset: Offset(0, 5 * u))],
                    ),
                    child: Column(children: [
                      SizedBox(height: 14 * u),
                      SizedBox(height: 134 * u, child: im),
                      Expanded(child: Padding(padding: EdgeInsets.symmetric(horizontal: 14 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text(nomeCartao, textScaler: TextScaler.noScaling, style: barlow(35 * u, forte: true))))),
                      SizedBox(height: 6 * u),
                    ]),
                  ),
                ),
              );
            }(),
          Positioned(
            left: 366 * u,
            width: 457 * u,
            top: 2386 * u,
            child: IgnorePointer(
              ignoring: v < 1,
              child: Opacity(
                opacity: _f(.92, 1),
                child: BotaoResultado(key: const Key('subida_ok'), u: u, alt: 124, cor: CorResultado.verde, aoTocar: () => Navigator.of(context).pop(), child: Text('CONTINUAR', textScaler: TextScaler.noScaling, style: barlow(60 * u, forte: true))),
              ),
            ),
          ),
        ];
      },
    );
  }
}

/// Um caco do emblema antigo: uma fatia de 30 graus.
class _Caco extends CustomClipper<Path> {
  const _Caco(this.k);
  final int k;
  @override
  Path getClip(Size z) {
    final o = z.center(Offset.zero), r = z.longestSide;
    Offset p(double a) => o + Offset(cos(a), sin(a)) * r;
    return Path()..addPolygon([o, p(k * pi / 6), p((k + 1) * pi / 6)], true);
  }

  @override
  bool shouldReclip(_Caco o) => o.k != k;
}

/// O rompimento em 0,40 da cena, na altura [_linha], entre os blocos 13 e 14.
const _linha = 1236.0, _furo = 852.0;

/// Atrás do jogador: os raios, os fogos, a água do pedestal, as estrelas, o papel dourado, a resistência tracejada e o gráfico que sobe bloco a bloco.
class _Fundo extends CustomPainter {
  const _Fundo(this.s, this.u, this.v, this.cor);
  final double s, u, v;
  final Color cor;

  /// (x, ponta de cima, corpo de cima, corpo de baixo, ponta de baixo); os que caem têm x negativo.
  static const _blocos = [
    (67.0, 1602.0, 1625.0, 1668.0, 1692.0), (114.0, 1567.0, 1592.0, 1635.0, 1660.0), (159.0, 1510.0, 1543.0, 1602.0, 1630.0), (206.0, 1447.0, 1490.0, 1563.0, 1593.0), (252.0, 1402.0, 1438.0, 1500.0, 1528.0),
    (299.0, 1386.0, 1427.0, 1473.0, 1500.0), (-346.0, 1433.0, 1458.0, 1490.0, 1532.0), (393.0, 1355.0, 1398.0, 1487.0, 1515.0), (439.0, 1297.0, 1340.0, 1420.0, 1460.0), (-486.0, 1352.0, 1373.0, 1427.0, 1452.0),
    (698.0, 1310.0, 1338.0, 1397.0, 1424.0), (745.0, 1268.0, 1297.0, 1357.0, 1393.0), (792.0, 1245.0, 1275.0, 1328.0, 1357.0), (839.0, 1238.0, 1244.0, 1300.0, 1325.0), //
    (886.0, 1140.0, 1178.0, 1222.0, 1240.0), (933.0, 1075.0, 1105.0, 1192.0, 1222.0), (981.0, 1017.0, 1047.0, 1132.0, 1172.0), (1027.0, 943.0, 985.0, 1067.0, 1096.0), (1074.0, 865.0, 905.0, 1013.0, 1047.0), (1121.0, 770.0, 820.0, 932.0, 977.0),
  ];

  @override
  void paint(Canvas c, Size z) {
    Offset o(double x, double y) => Offset(x * u, y * u);
    final aberto = ((v - _SubidaLigaTelaState._rompe) / .12).clamp(0.0, 1.0);
    if (aberto > 0) {
      pintaRaios(c, o(597, 784), 900 * u, cor, .30 * aberto, s * .07);
      for (final (i, (x, y, r, k)) in const [(211.0, 284.0, 130.0, Color(0xFFFFD663)), (882.0, 145.0, 96.0, Color(0xFFFFD663)), (1016.0, 338.0, 100.0, Color(0xFFFF8E8E))].indexed) {
        pintaFogo(c, o(x, y), r * u, k, ((s + i * .95) / 3) % 1.0, i * 5 + 2);
      }
    }
    // a água em volta do pedestal: ondas que se abrem e respingos dos lados
    final agua = o(595, 1712);
    for (var i = 0; i < 3; i++) {
      final f = (s / 3.4 + i / 3) % 1.0;
      c.drawOval(Rect.fromCenter(center: agua, width: (560 + 420 * f) * u, height: (120 + 104 * f) * u), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (9 - 6 * f) * u
        ..color = const Color(0xFFD8F6FF).withValues(alpha: .55 * (1 - f) * min(1, f * 6)));
    }
    final salto = v < .53 ? .35 : .35 + .65 * (1 - ((v - .53) / .2).clamp(0.0, 1.0)), r0 = Random(4); // o emblema novo faz a água pular
    for (var i = 0; i < 34; i++) {
      final l = i.isEven ? -1 : 1, f = (s * (.55 + .35 * r0.nextDouble()) + r0.nextDouble()) % 1.0, x = 595 + l * (262 + 40 * r0.nextDouble() + (50 + 70 * r0.nextDouble()) * f), y = 1705 - 30 * r0.nextDouble() - 4 * (70 + 100 * r0.nextDouble()) * salto * f * (1 - f);
      c.drawOval(Rect.fromCenter(center: o(x, y), width: (7 + 8 * r0.nextDouble()) * u, height: (10 + 12 * r0.nextDouble()) * u), Paint()..color = Color.lerp(const Color(0xFFFFFFFF), const Color(0xFF8FE0F0), r0.nextDouble())!.withValues(alpha: .9 * sin(pi * f)));
    }
    // a resistência: pisca quando o gráfico encosta nela
    final bate = v < _SubidaLigaTelaState._rompe ? ((v - .30) / .10).clamp(0.0, 1.0) * (.6 + .4 * sin(v * 160)) : 0.0;
    final dentro = Paint()..color = Color.lerp(const Color(0xFFFFE9B0), const Color(0xFFFF5B5B), bate)!, fora = Paint()..color = const Color(0xFF5A3A1C);
    for (var x = -1500.0; x < 2700; x += 51) {
      if (aberto > 0 && x > 770 && x < 905) continue; // rompida
      final r = Rect.fromLTWH(x * u, (_linha - 4 - 2 * bate) * u, 34 * u, (8 + 4 * bate) * u);
      c.drawRRect(RRect.fromRectAndRadius(r.inflate(2.5 * u), Radius.circular(4 * u)), fora);
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(2 * u)), dentro);
    }
    for (final (i, (x0, a, b, d, e)) in _blocos.indexed) {
      final quando = i < 14 ? .03 + i * .024 : _SubidaLigaTelaState._rompe + .02 + (i - 14) * .022, f = Curves.easeOutBack.transform(((v - quando) / .045).clamp(0.0, 1.0));
      if (f <= 0) continue;
      final x = x0.abs(), sobe = x0 > 0;
      double y(double k) => (e + (k - e) * f) * u;
      final corpo = RRect.fromRectAndRadius(Rect.fromLTRB((x - 17) * u, y(b), (x + 17) * u, y(d)), Radius.circular(3 * u)), haste = Rect.fromLTRB((x - 4) * u, y(a), (x + 4) * u, e * u);
      final borda = Paint()..color = sobe ? const Color(0xFF0F4A26) : const Color(0xFF6A1714);
      if (i >= 14) {
        c.drawRRect(corpo.inflate(10 * u), Paint()
          ..color = const Color(0x8848F07A)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
      }
      c.drawRect(haste.inflate(3 * u), borda);
      c.drawRRect(corpo.inflate(4 * u), borda);
      c.drawRect(haste, Paint()..color = sobe ? const Color(0xFF4CC468) : const Color(0xFFE0473F));
      c.drawRRect(corpo, Paint()..shader = LinearGradient(colors: sobe ? const [Color(0xFF7BE58F), Color(0xFF46BE62), Color(0xFF2E9A4B)] : const [Color(0xFFFF7A6E), Color(0xFFDE4038), Color(0xFFB12D28)], stops: const [0, .45, 1]).createShader(corpo.outerRect));
    }
    final brilho = ((v - _SubidaLigaTelaState._crava) / .08).clamp(0.0, 1.0);
    if (brilho <= 0) return;
    final g = Random(9), meio = o(597, 790);
    for (var i = 0; i < 26; i++) {
      final a = g.nextDouble() * 2 * pi, d = (300 + 210 * g.nextDouble()) * u, p = meio + Offset(cos(a) * d, sin(a) * d * .95), b = (.25 + .75 * sin(s * (1.6 + g.nextDouble()) + i * 2.1)).clamp(0.0, 1.0) * brilho;
      pintaEstrela(c, p, (9 + 17 * g.nextDouble()) * u * (.7 + .3 * b), const Color(0xFFFFF3C4).withValues(alpha: b));
    }
    pintaPapel(c, z.width, 1900 * u, u, s, brilho);
  }

  @override
  bool shouldRepaint(_Fundo o) => o.s != s || o.v != v || o.u != u;
}

/// Na frente do jogador: a explosão do rompimento com os cacos da linha e a onda do emblema.
class _Frente extends CustomPainter {
  const _Frente(this.s, this.u, this.v, this.cor);
  final double s, u, v;
  final Color cor;

  @override
  void paint(Canvas c, Size z) {
    Offset o(double x, double y) => Offset(x * u, y * u);
    final t = v - _SubidaLigaTelaState._rompe;
    if (t < 0) return;
    final abre = Curves.easeOutCubic.transform((t / .14).clamp(0.0, 1.0)), g = Random(9), q = o(_furo, _linha);
    final raio = (90 + 260 * (1 - abre) + 8 * sin(s * 5)) * u;
    c.drawCircle(q, raio, Paint()
      ..blendMode = BlendMode.plus
      ..shader = const RadialGradient(colors: [Color(0xFFFFFFFF), Color(0xCCFFD661), Color(0x00FFBC29)], stops: [.08, .35, 1]).createShader(Rect.fromCircle(center: q, radius: raio)));
    for (var i = 0; i < 18; i++) {
      final a = i * pi / 9 + g.nextDouble() * .3, l = (70 + 90 * g.nextDouble()) * u * (.85 + .15 * sin(s * 4 + i));
      c.drawLine(q + Offset(cos(a), sin(a)) * 26 * u, q + Offset(cos(a), sin(a)) * l * (1 + 1.6 * (1 - abre)), Paint()
        ..strokeWidth = 5 * u
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFE79E).withValues(alpha: .85));
    }
    for (final (i, (x, y, w)) in const [(-90.0, -30.0, 26.0), (-54.0, -76.0, 34.0), (-6.0, -118.0, 28.0), (70.0, 38.0, 24.0), (138.0, 34.0, 30.0), (104.0, 88.0, 28.0), (22.0, 62.0, 18.0), (-118.0, 26.0, 16.0)].indexed) {
      final p = q + Offset(x, y + 5 * sin(s * 1.6 + i)) * u * (abre + .0), r = w * u;
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(i * 1.1 + 4 * abre + .1 * sin(s + i));
      final caco = Path()..addPolygon([Offset(-r, -r * .3), Offset(r * .2, -r * .5), Offset(r, r * .1), Offset(-r * .3, r * .5)], true);
      c.drawPath(caco, Paint()..shader = const LinearGradient(colors: [Color(0xFFFFF6CF), Color(0xFFF1A829)]).createShader(Rect.fromCircle(center: Offset.zero, radius: r)));
      c.drawPath(caco, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * u
        ..color = const Color(0xFF845116));
      c.restore();
    }
    // o emblema chega às mãos: a onda
    final k = ((v - _SubidaLigaTelaState._crava) / .16).clamp(0.0, 1.0), meio = o(597, 784);
    if (k > 0 && k < 1) {
      c.drawCircle(meio, (300 + 620 * k) * u, Paint()
        ..blendMode = BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeWidth = 46 * (1 - k) * u
        ..color = cor.withValues(alpha: .8 * (1 - k)));
    }
  }

  @override
  bool shouldRepaint(_Frente o) => o.s != s || o.v != v || o.u != u;
}

class _Halo extends CustomPainter {
  const _Halo(this.cor);
  final Color cor;
  @override
  void paint(Canvas c, Size z) => c.drawOval(Offset.zero & z, Paint()..shader = RadialGradient(colors: [cor.withValues(alpha: .75), cor.withValues(alpha: 0)], stops: const [.4, 1]).createShader(Offset.zero & z));
  @override
  bool shouldRepaint(_Halo o) => o.cor != cor;
}

/// A fita azul com as duas pontas dobradas para trás.
class _Fita extends CustomPainter {
  const _Fita(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, ouro = Paint()..color = const Color(0xFFE6A939), aba = Paint()..color = const Color(0xFF1A4298), escuro = Paint()..color = const Color(0xFF112D6F);
    for (final l in [false, true]) {
      c.save();
      if (l) {
        c.translate(w, 0);
        c.scale(-1, 1);
      }
      Path ponta(double a, double b) => Path()..addPolygon([Offset(2 * u, a * u), Offset(108 * u, a * u), Offset(108 * u, b * u), Offset(2 * u, b * u), Offset(38 * u, 118 * u)], true);
      c.drawPath(ponta(26, 210), escuro);
      c.drawPath(ponta(30, 206), ouro);
      c.drawPath(ponta(37, 199), aba);
      c.drawPath(Path()..addPolygon([Offset(64 * u, 186 * u), Offset(108 * u, 186 * u), Offset(108 * u, 210 * u)], true), escuro);
      c.restore();
    }
    final r = Rect.fromLTRB(64 * u, 2 * u, w - 64 * u, 186 * u);
    c.drawRect(r, Paint()..color = const Color(0xFF112D6F));
    c.drawRect(Rect.fromLTRB(r.left, r.top + 3 * u, r.right, r.bottom - 3 * u), ouro);
    final d = Rect.fromLTRB(r.left, r.top + 10 * u, r.right, r.bottom - 10 * u);
    c.drawRect(d, Paint()..shader = const LinearGradient(colors: [Color(0xFF11317B), Color(0xFF184095), Color(0xFF19459D), Color(0xFF184095), Color(0xFF11317B)], stops: [0, .08, .5, .92, 1]).createShader(d));
  }

  @override
  bool shouldRepaint(_Fita o) => o.u != u;
}
