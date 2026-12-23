import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'confete.dart';
import 'efeitos_home.dart' show Efeitos;
import 'mesa_pecas.dart' show BotaoOuroMesa, TituloMesa, brancoMesa, letraMesa;
import 'revelacao.dart' show Fagulhas, FormaFagulha, OndaLuz, RaiosLuz, milhar;
import 'som.dart';

const _ids = ['bronze', 'prata', 'ouro', 'platina', 'diamante', 'lenda'];
const _luz = {'bronze': Color(0xFFFF8A3D), 'prata': Color(0xFF7DB8FF), 'ouro': Color(0xFFFFC83D), 'platina': Color(0xFF52E3D0), 'diamante': Color(0xFF5CC8FF), 'lenda': Color(0xFFC46BFF)};

/// O mundo da liga. Sardinha e Atum ainda usam a arte antiga.
String _fundo(String l) => 'assets/liga/${l == 'bronze' || l == 'prata' ? 'fundo' : 'mundo'}_$l.webp';

/// A linha verde do gráfico no caminho da liga e na subida: a mesma cor nos dois lugares.
const verdeAlta = Color(0xFF19E07A);

/// Festa de subir de liga: só aparece quando a partida mudou o jogador de liga ([t] é o `trofeus` do fim da partida).
Future<void> celebrarSubida(BuildContext context, Map t) async {
  final dv = t['dv'];
  if (t['subiu'] != true || dv is! Map || !_ids.contains(dv['id'])) return;
  await showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 250),
    transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    pageBuilder: (_, __, ___) => SubidaLigaTela(liga: '${dv['id']}', nome: '${dv['nome'] ?? ''}', trofeus: ((t['t'] as num?) ?? 0).toInt()),
  );
}

/// O gráfico sobe pela liga antiga, bate na resistência, recua, ROMPE — o escudo antigo estilhaça e o novo crava no meio da liga nova.
class SubidaLigaTela extends StatefulWidget {
  const SubidaLigaTela({super.key, required this.liga, required this.nome, required this.trofeus});
  final String liga, nome;
  final int trofeus;

  @override
  State<SubidaLigaTela> createState() => _SubidaLigaTelaState();
}

class _SubidaLigaTelaState extends State<SubidaLigaTela> with TickerProviderStateMixin {
  static const _rompe = 0.42, _crava = 0.56;
  static const _trilha = [(0.03, 'seq_2'), (0.11, 'seq_3'), (0.19, 'seq_4'), (0.27, 'tique'), (0.36, 'seq_5'), (_rompe, 'ativar'), (_crava, 'recorde'), (0.66, 'vitoria')];
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))..addListener(_marcos);
  late final _giro = AnimationController(vsync: this, duration: const Duration(seconds: 16));
  int _marco = 0;
  bool _comecou = false, _pulou = false;

  int get _i => _ids.indexOf(widget.liga);
  String get _antes => _ids[max(0, _i - 1)];
  Color get _cor => _luz[widget.liga]!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    for (final l in {widget.liga, _antes}) {
      precacheImage(AssetImage(_fundo(l)), context);
      precacheImage(AssetImage('assets/liga/escudo_$l.webp'), context);
    }
    if (Efeitos.ligados(context)) {
      _giro.repeat();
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
    _giro.dispose();
    super.dispose();
  }

  double _f(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_a.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.black,
        child: GestureDetector(
          key: const Key('subida_liga'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_a.value >= 1) return;
            _pulou = true;
            _a.value = 1;
          },
          child: LayoutBuilder(builder: (_, z) {
            final u = min(min(z.maxWidth, 560.0) / 1125, z.maxHeight / 1950), meio = z.maxHeight * 0.40;
            return AnimatedBuilder(animation: Listenable.merge([_a, _giro]), builder: (_, __) => _cena(z.biggest, u, meio));
          }),
        ),
      );

  Widget _cena(Size z, double u, double meio) {
    final v = _a.value, rompeu = v >= _rompe;
    // treme cada vez mais forte até romper e de novo quando o escudo crava
    final forca = rompeu ? 34 * (1 - _f(_rompe, _rompe + 0.08)) + (v >= _crava ? 26 * (1 - _f(_crava, _crava + 0.07)) : 0) : 9 * _f(0.25, _rompe, Curves.easeIn);
    final treme = Offset(sin(v * 410), cos(v * 530)) * forca * u;
    final clarao = rompeu ? 1 - _f(_rompe, _rompe + 0.13) : 0.0;
    final escudo = 640 * u, texto = _f(_crava + 0.05, _crava + 0.15, Curves.easeOutBack);
    return Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
      Transform.translate(
        offset: treme,
        child: Transform.scale(
          scale: 1.06 + (rompeu ? 0.16 * (1 - _f(_rompe, 1)) : 0.10 * _f(0, _rompe)),
          child: Image.asset(_fundo(rompeu ? widget.liga : _antes), fit: BoxFit.cover, color: Color.fromRGBO(4, 8, 24, rompeu ? 0.45 : 0.55), colorBlendMode: BlendMode.srcATop, gaplessPlayback: true),
        ),
      ),
      if (rompeu) ...[
        Positioned(left: z.width / 2 - 1000 * u, width: 2000 * u, top: meio - 1000 * u, height: 2000 * u, child: CustomPaint(painter: RaiosLuz(cor: _cor, giro: _giro.value * 2 * pi, forca: _f(_rompe, _crava)))),
        Positioned(left: z.width / 2 - 1000 * u, width: 2000 * u, top: meio - 1000 * u, height: 2000 * u, child: CustomPaint(painter: OndaLuz(cor: _cor, t: _f(_crava, _crava + 0.16)))),
      ],
      Positioned.fill(child: Transform.translate(offset: treme, child: CustomPaint(painter: _Rompimento(v / _rompe, meio - 560 * u, u)))),
      if (!rompeu)
        Positioned(
          top: meio - 690 * u,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 34 * u, vertical: 10 * u),
              decoration: BoxDecoration(color: const Color(0xD9101A33), borderRadius: BorderRadius.circular(16 * u), border: Border.all(color: _cor, width: 4 * u)),
              child: Text(widget.nome.toUpperCase(), textScaler: TextScaler.noScaling, style: letraMesa(46 * u, _cor)),
            ),
          ),
        ),
      // o escudo antigo: incha com a pressão e estilhaça no rompimento
      if (v < _rompe + 0.16)
        for (var k = 0; k < (rompeu ? 12 : 1); k++)
          Positioned(
            left: z.width / 2 - escudo * 0.4,
            top: meio - escudo * 0.4,
            width: escudo * 0.8,
            height: escudo * 0.8,
            child: () {
              final im = Image.asset('assets/liga/escudo_$_antes.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium);
              if (!rompeu) return Transform.translate(offset: treme, child: Transform.scale(scale: (0.7 + 0.3 * _f(0, 0.08, Curves.easeOutBack)) * (1 + 0.16 * _f(0.28, _rompe, Curves.easeInQuad)), child: im));
              final foge = _f(_rompe, _rompe + 0.16), a = (k + 0.5) * pi / 6;
              return Opacity(
                opacity: 1 - foge,
                child: Transform.translate(
                  offset: Offset(cos(a), sin(a)) * (900 * u * foge) + Offset(0, 260 * u * foge * foge),
                  child: Transform.rotate(angle: (k.isEven ? 2.2 : -2.2) * foge, child: ClipPath(clipper: _Caco(k), child: im)),
                ),
              );
            }(),
          ),
      if (rompeu) Positioned(left: z.width / 2 - 562 * u, width: 1125 * u, top: meio - 500 * u, height: 1000 * u, child: CustomPaint(painter: Fagulhas(t: _f(_crava, 1, Curves.linear), cor: _cor, n: 56, forma: FormaFagulha.estrela))),
      if (v >= _crava - 0.09)
        Positioned(
          left: z.width / 2 - escudo / 2,
          top: meio - escudo / 2,
          width: escudo,
          height: escudo,
          child: Transform.translate(
            offset: Offset(0, sin(_giro.value * 2 * pi * 5) * 10 * u * _f(0.7, 0.9)),
            child: Opacity(
              opacity: _f(_crava - 0.09, _crava - 0.05),
              child: Transform.scale(
                scale: v < _crava ? 3.4 - 2.4 * _f(_crava - 0.09, _crava, Curves.easeInCubic) : 1 + 0.14 * sin(pi * _f(_crava, _crava + 0.10)),
                child: Image.asset('assets/liga/escudo_${widget.liga}.webp', key: const Key('subida_escudo'), fit: BoxFit.contain, filterQuality: FilterQuality.medium),
              ),
            ),
          ),
        ),
      if (v >= _crava && Efeitos.ligados(context)) const Positioned.fill(child: ConfeteLeve(quantidade: 90, duracao: Duration(milliseconds: 4200))),
      if (clarao > 0) IgnorePointer(child: ColoredBox(color: Colors.white.withValues(alpha: clarao))),
      if (rompeu)
        Positioned(
          top: meio - 640 * u,
          left: 0,
          right: 0,
          child: Center(child: Opacity(opacity: texto.clamp(0.0, 1.0), child: Transform.scale(scale: 1.8 - 0.8 * texto, child: TituloMesa('VOCÊ SUBIU DE LIGA!', key: const Key('subida_titulo'), u: u, tam: 88)))),
        ),
      if (rompeu)
        Positioned(
          top: meio + 370 * u,
          left: 60 * u,
          right: 60 * u,
          child: Column(children: [
            Opacity(
              opacity: texto.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.4 + 0.6 * texto,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(widget.nome.toUpperCase(), key: const Key('subida_nome'), maxLines: 1, textScaler: TextScaler.noScaling, style: letraMesa(150 * u, Color.lerp(_cor, Colors.white, 0.35)!).copyWith(shadows: [Shadow(color: _cor, blurRadius: 24), const Shadow(color: Colors.black, blurRadius: 8, offset: Offset(0, 3))])),
                ),
              ),
            ),
            SizedBox(height: 14 * u),
            Opacity(
              opacity: _f(0.72, 0.82),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.emoji_events_rounded, color: const Color(0xFFFFC83D), size: 76 * u),
                SizedBox(width: 14 * u),
                Text('${milhar((widget.trofeus * _f(0.72, 0.92)).round())} TROFÉUS', key: const Key('subida_trofeus'), textScaler: TextScaler.noScaling, style: letraMesa(62 * u, brancoMesa)),
              ]),
            ),
            SizedBox(height: 20 * u),
            Opacity(opacity: _f(0.8, 0.9), child: FittedBox(child: Text('Setups novos e prêmios maiores liberados', textScaler: TextScaler.noScaling, style: letraMesa(44 * u, brancoMesa, FontWeight.w500)))),
          ]),
        ),
      Positioned(
        bottom: 130 * u,
        left: 0,
        right: 0,
        child: IgnorePointer(
          ignoring: v < 1,
          child: Opacity(opacity: _f(0.88, 1), child: Center(child: BotaoOuroMesa('CONTINUAR', key: const Key('subida_ok'), u: u, aoTocar: () => Navigator.of(context).pop()))),
        ),
      ),
    ]);
  }
}

/// Um caco do escudo antigo: uma fatia de 30 graus.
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

/// O gráfico: sobe em ziguezague, bate na resistência, recua e rompe. [t] 0..1 vai até o rompimento; depois a linha dispara para fora da tela.
class _Rompimento extends CustomPainter {
  const _Rompimento(this.t, this.teto, this.u);
  final double t, teto, u;

  @override
  void paint(Canvas c, Size z) {
    if (t > 1.5) return;
    final some = t <= 1 ? 1.0 : 1 - (t - 1) / 0.5, base = z.height * 0.98, h = base - teto;
    Offset p(double x, double y) => Offset(x * z.width, base - y * h);
    final pts = [p(-0.02, 0), p(0.13, 0.26), p(0.21, 0.17), p(0.36, 0.55), p(0.44, 0.44), p(0.62, 0.99), p(0.72, 0.80), p(0.86, 1.0), p(1.06, 1.9)];
    // o tempo de cada ponto: a batida na resistência em 0,62 e o rompimento em 1
    const tempos = [0.0, 0.16, 0.24, 0.42, 0.48, 0.64, 0.80, 1.0, 1.25];
    final linha = [pts.first];
    for (var k = 1; k < pts.length && t > tempos[k - 1]; k++) {
      linha.add(Offset.lerp(pts[k - 1], pts[k], Curves.easeInOut.transform(((t - tempos[k - 1]) / (tempos[k] - tempos[k - 1])).clamp(0.0, 1.0)))!);
    }
    // a resistência: tracejada, pisca vermelha quando o gráfico bate nela
    if (t < 1) {
      final bate = (1 - ((t - 0.64).abs() / 0.08)).clamp(0.0, 1.0);
      final tinta = Paint()..strokeWidth = (7 + 8 * bate) * u..strokeCap = StrokeCap.round..color = Color.lerp(const Color(0xCCFFFFFF), const Color(0xFFFF4D5E), bate)!;
      for (var x = 0.0; x < z.width; x += 62 * u) {
        c.drawLine(Offset(x, teto), Offset(x + 34 * u, teto), tinta);
      }
    }
    final path = Path()..addPolygon(linha, false);
    Paint tinta(double l, Color cor, [double borra = 0]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l * u
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = cor.withValues(alpha: cor.a * some)
      ..maskFilter = borra > 0 ? MaskFilter.blur(BlurStyle.normal, borra * u) : null;
    c.drawPath(path, tinta(70, verdeAlta.withValues(alpha: 0.6), 26));
    c.drawPath(path, tinta(26, verdeAlta));
    c.drawPath(path, tinta(9, const Color(0xFFE3FFEF)));
    c.drawCircle(linha.last, 30 * u, tinta(1, Colors.white, 6)..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_Rompimento o) => o.t != t;
}
