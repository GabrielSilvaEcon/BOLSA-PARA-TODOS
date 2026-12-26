import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'abertura.dart' show aberturaNoAr;
import 'api.dart';
import 'cena_arte.dart';
import 'cofres.dart' show abrirCofre, arteCofre, coresCofre, nomesCofre;
import 'confete.dart';
import 'efeitos_home.dart' show Efeitos, RaiosLuz;
import 'navegacao.dart' show modoJogo;
import 'pecas_ouro.dart' show FecharOuro, barlow;
import 'perfil_figuras.dart' show milhar;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado, PainelResultado;
import 'som.dart';

const _meses = ['JANEIRO', 'FEVEREIRO', 'MARÇO', 'ABRIL', 'MAIO', 'JUNHO', 'JULHO', 'AGOSTO', 'SETEMBRO', 'OUTUBRO', 'NOVEMBRO', 'DEZEMBRO'];
const _ligas = {'bronze': 'Sardinha', 'prata': 'Atum', 'ouro': 'Peixe-Espada', 'platina': 'Tubarão', 'diamante': 'Orca', 'lenda': 'Baleia'};
final _vistas = <String>{};

/// Mostra a temporada que acabou ([fim] = `fim_temporada` do servidor), uma vez por vez que o app é aberto, até o cofre ser aberto.
/// Nunca por cima de uma partida, de outra tela ou da abertura do app.
Future<void> mostrarFimTemporada(BuildContext context, Api api, Object? fim) async {
  if (fim is! Map || !nomesCofre.containsKey(fim['premio']) || _vistas.contains('${fim['temp']}')) return;
  if (aberturaNoAr.value) {
    void tenta() {
      if (aberturaNoAr.value) return;
      aberturaNoAr.removeListener(tenta);
      if (context.mounted) mostrarFimTemporada(context, api, fim);
    }

    aberturaNoAr.addListener(tenta);
    return;
  }
  if (modoJogo.value > 0 || ModalRoute.of(context)?.isCurrent == false || Navigator.of(context, rootNavigator: true).canPop()) return;
  _vistas.add('${fim['temp']}');
  await showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 350),
    transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    pageBuilder: (_, __, ___) => FimTemporadaTela(api: api, fim: fim),
  );
}

/// O pregão da temporada fechou: o sino toca, o emblema da maior liga desce no pedestal e o cofre dela espera. Pontos da arte aprovada (1189 x 2576).
class FimTemporadaTela extends StatefulWidget {
  const FimTemporadaTela({super.key, required this.api, required this.fim});
  final Api api;
  final Map fim;

  @override
  State<FimTemporadaTela> createState() => _FimTemporadaTelaState();
}

class _FimTemporadaTelaState extends State<FimTemporadaTela> with TickerProviderStateMixin {
  late final _entra = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000))..addListener(_sons);
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  static const _badaladas = [.02, .25, .48]; // as três batidas do sino, em partes da entrada
  int _bateu = 0;
  bool _comecou = false, _abrindo = false, _falhou = false;

  Map get _jogo => ((widget.fim['jogos'] as Map?)?['trade'] as Map?) ?? const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    if (Efeitos.ligados(context)) {
      _entra.forward();
      _vivo.repeat();
    } else {
      _entra.value = 1;
    }
  }

  void _sons() {
    while (_bateu < _badaladas.length && _entra.value >= _badaladas[_bateu]) {
      _bateu++;
      if (_entra.isAnimating) Som.tocar('sino', volume: .8 - .15 * _bateu);
    }
  }

  @override
  void dispose() {
    _entra.dispose();
    _vivo.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    if (_abrindo) return;
    setState(() => _abrindo = true);
    final rar = '${widget.fim['premio']}';
    final r = await abrirCofre(context, widget.api, raridade: rar, nome: 'Cofre da temporada', pedido: widget.api.post('/trofeus/temporada', {'temp': '${widget.fim['temp']}'}));
    if (!mounted) return;
    if (r != null) return Navigator.of(context).pop();
    setState(() {
      _abrindo = false;
      _falhou = true; // dá para tentar de novo ou fechar: o cofre continua guardado
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = _ligas.containsKey(_jogo['id']) ? '${_jogo['id']}' : 'bronze', recorde = (_jogo['max'] as num?)?.toInt() ?? 0, final_ = (_jogo['t'] as num?)?.toInt() ?? recorde;
    final rar = '${widget.fim['premio']}', cor = coresCofre[rar] ?? const Color(0xFFB8C4D6);
    final mes = int.tryParse('${widget.fim['temp']}'.split('-').last) ?? 0;
    final sombra = [const Shadow(color: Color(0xCC04101C), blurRadius: 6, offset: Offset(0, 2))];
    const areia = Color(0xFFF4C869), cinza = Color(0xFFABB8CC);
    Animation<double> parte(double a, double b, [Curve c = Curves.easeOutBack]) => CurvedAnimation(parent: _entra, curve: Interval(a, b, curve: c));
    Widget surge(double a, double b, Widget f) => ScaleTransition(scale: parte(a, b), child: FadeTransition(opacity: parte(a, b, Curves.easeOut), child: f));
    Widget cabe(Widget f, [Alignment al = Alignment.center]) => FittedBox(fit: BoxFit.scaleDown, alignment: al, child: f);
    return Material(
      color: const Color(0xFF163470),
      child: MediaQuery.withNoTextScaling(
        child: CenaArte(
          foco: 1200,
          fundo: Image.asset('assets/temporada/fundo.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
          sobre: [if (Efeitos.ligados(context)) const IgnorePointer(child: ConfeteLeve(quantidade: 46, duracao: Duration(milliseconds: 5200)))],
          filhos: (u) {
            Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
            TextStyle letra(double t, Color c, {bool forte = true}) => barlow(t * u, forte: forte, cor: c).copyWith(height: 1.15, shadows: sombra);
            return [
              em(240, 150, 710, 300, IgnorePointer(child: CustomPaint(painter: _Ondas(_entra, _vivo, _badaladas)))),
              em(
                452,
                77,
                286,
                391,
                AnimatedBuilder(
                  animation: Listenable.merge([_entra, _vivo]),
                  builder: (_, f) => Transform.rotate(angle: _balanco(), alignment: const Alignment(0, -.98), child: f),
                  child: Image.asset('assets/temporada/sino.webp', key: const Key('ft_sino'), fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                ),
              ),
              // raios e brilho atrás do emblema
              em(
                134,
                700,
                920,
                920,
                IgnorePointer(
                  child: FadeTransition(
                    opacity: parte(.45, .7, Curves.easeOut),
                    child: Stack(fit: StackFit.expand, children: [
                      const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0xE6FFF3C2), Color(0x70FFD466), Color(0x00FFCA53)], stops: [0, .45, .9]))),
                      RepaintBoundary(child: CustomPaint(painter: RaiosLuz(_vivo, forca: .95))),
                    ]),
                  ),
                ),
              ),
              em(
                280,
                888,
                640,
                553,
                AnimatedBuilder(
                  animation: Listenable.merge([_entra, _vivo]),
                  builder: (_, f) {
                    final d = parte(.42, .66, Curves.bounceOut).value;
                    return Opacity(opacity: (d * 4).clamp(0, 1), child: Transform.translate(offset: Offset(0, ((d - 1) * 900 + 9 * sin(_vivo.value * 2 * pi * 8)) * u), child: f));
                  },
                  child: Image.asset('assets/liga/escudo_$id.webp', key: const Key('ft_escudo'), fit: BoxFit.contain, alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium),
                ),
              ),
              em(
                170,
                488,
                850,
                280,
                surge(
                  .04,
                  .2,
                  Semantics(
                    header: true,
                    label: 'Fim da temporada',
                    child: const ExcludeSemantics(child: _Titulo()),
                  ),
                ),
              ),
              em(
                369,
                768,
                451,
                97,
                surge(
                  .16,
                  .3,
                  Stack(alignment: const Alignment(0, -.2), children: [
                    Positioned.fill(child: Image.asset('assets/temporada/faixa.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                    if (mes >= 1 && mes <= 12) SizedBox(width: 340 * u, height: 70 * u, child: cabe(Text(_meses[mes - 1], style: letra(60, areia)))),
                  ]),
                ),
              ),
              em(300, 1550, 589, 60, FadeTransition(opacity: parte(.6, .7, Curves.easeOut), child: cabe(Text('Sua maior liga', style: letra(49, areia))))),
              em(120, 1606, 949, 134, surge(.62, .76, Center(child: LetraRelevo(_ligas[id]!.toUpperCase(), tam: 113, u: u, contorno: const Color(0xFF4A2C10))))),
              em(
                250,
                1732,
                689,
                64,
                FadeTransition(
                  opacity: parte(.7, .8, Curves.easeOut),
                  child: cabe(Row(mainAxisSize: MainAxisSize.min, children: [
                    Image.asset('assets/liga/taca.webp', width: 54 * u, filterQuality: FilterQuality.medium),
                    SizedBox(width: 15 * u),
                    Text('Recorde: ${milhar(recorde)}', style: letra(51, areia)),
                  ])),
                ),
              ),
              em(
                88,
                1852,
                1013,
                236,
                FadeTransition(
                  opacity: parte(.72, .82, Curves.easeOut),
                  child: CustomPaint(
                    painter: _PainelPremio(u, _vivo),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(398 * u, 38 * u, 40 * u, 38 * u),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(height: 58 * u, child: cabe(Text('Prêmio da temporada', style: letra(47, cinza, forte: false)), Alignment.centerLeft)),
                        Expanded(child: cabe(Text('COFRE ${nomesCofre[rar]!.toUpperCase()}', key: const Key('ft_premio'), style: letra(88, Color.lerp(cor, Colors.white, .22)!)), Alignment.centerLeft)),
                      ]),
                    ),
                  ),
                ),
              ),
              em(
                122,
                1788,
                334,
                340,
                surge(
                  .74,
                  .9,
                  AnimatedBuilder(
                    animation: _vivo,
                    builder: (_, f) {
                      final s = _vivo.value * 24 % 4; // a cada 4 s o cofre dá uma tremidinha
                      return Transform.rotate(angle: s < .5 ? sin(s * 4 * pi * 3) * .03 * (1 - s * 2) : 0, child: f);
                    },
                    child: Stack(fit: StackFit.expand, children: [
                      Transform.scale(scale: 1.3, child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [cor.withValues(alpha: .95), cor.withValues(alpha: .5), cor.withValues(alpha: 0)], stops: const [.4, .68, 1])))),
                      Padding(padding: EdgeInsets.all(16 * u), child: Image.asset(arteCofre(rar), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                    ]),
                  ),
                ),
              ),
              em(
                88,
                2138,
                1013,
                217,
                FadeTransition(
                  opacity: parte(.8, .9, Curves.easeOut),
                  child: PainelResultado(
                    u: u,
                    alt: 217,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 40 * u, vertical: 26 * u),
                      child: Column(children: [
                        SizedBox(height: 62 * u, child: cabe(Text('Nova temporada', style: letra(48, cinza, forte: false)))),
                        Expanded(
                          child: cabe(Row(mainAxisSize: MainAxisSize.min, children: [
                            Image.asset('assets/liga/taca.webp', width: 72 * u, filterQuality: FilterQuality.medium),
                            SizedBox(width: 18 * u),
                            Text(milhar(final_), style: letra(67, cinza)),
                            SizedBox(width: 38 * u),
                            CustomPaint(size: Size(96 * u, 62 * u), painter: const _Seta()),
                            SizedBox(width: 28 * u),
                            Image.asset('assets/liga/escudo_bronze.webp', height: 92 * u, filterQuality: FilterQuality.medium),
                            SizedBox(width: 20 * u),
                            Text('0', key: const Key('ft_novo'), style: letra(67, Colors.white)),
                          ])),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
              em(
                366,
                2399,
                457,
                128,
                surge(
                  .86,
                  1,
                  BotaoResultado(
                    key: const Key('ft_abrir'),
                    u: u,
                    alt: 128,
                    cor: CorResultado.verde,
                    aoTocar: _abrir,
                    child: Padding(padding: EdgeInsets.symmetric(horizontal: 30 * u), child: cabe(Text(_falhou ? 'TENTAR DE NOVO' : 'ABRIR PRÊMIO', style: letra(57, Colors.white)))),
                  ),
                ),
              ),
              if (_falhou) em(1050, 120, 96, 96, FecharOuro(key: const Key('ft_fechar'), u: u, tam: 96)),
            ];
          },
        ),
      ),
    );
  }

  /// O sino: três batidas fortes na entrada e, depois, um balanço leve sem parar.
  double _balanco() {
    var a = .022 * sin(_vivo.value * 2 * pi * 9);
    for (final b in _badaladas) {
      final t = (_entra.value - b) * 3; // segundos desde a batida
      if (t > 0) a += .16 * exp(-t * 2.2) * sin(t * 2 * pi * 1.5);
    }
    return a;
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) => Center(child: LetraRelevo('FIM DA\nTEMPORADA', tam: 138, u: c.maxWidth / 850, altura: .86, contorno: const Color(0xFF4A2C10))));
}

/// As ondas de som dos dois lados do sino: nascem a cada batida e, depois, seguem leves.
class _Ondas extends CustomPainter {
  _Ondas(this.entra, this.vivo, this.batidas) : super(repaint: Listenable.merge([entra, vivo]));
  final Animation<double> entra, vivo;
  final List<double> batidas;

  @override
  void paint(Canvas c, Size z) {
    final u = z.width / 710, o = Offset(z.width / 2, 143 * u);
    final parado = vivo.value == 0 && entra.value == 1;
    // de cada batida (ou a cada 3 s), três arcos que se afastam do sino
    for (var i = 0; i < 3; i++) {
      final perto = 128.0 + 38 * i, alto = 50.0 + 28 * i;
      var forca = parado ? .8 : .35 + .45 * max(0.0, sin(vivo.value * 24 * 2 * pi / 3 - i * .9));
      if (!parado && entra.value < 1) {
        forca = 0;
        for (final b in batidas) {
          final t = (entra.value - b) * 3 - i * .1;
          if (t > 0) forca = max(forca, exp(-t * 1.6));
        }
      }
      for (final lado in const [-1.0, 1.0]) {
        final x = lado * perto * u, dentro = lado * (perto + 38 + 12 * i) * u, fora = lado * (perto + 58 + 18 * i) * u;
        c.drawPath(
            Path()
              ..moveTo(o.dx + x, o.dy - alto * u)
              ..quadraticBezierTo(o.dx + fora, o.dy, o.dx + x, o.dy + alto * u)
              ..quadraticBezierTo(o.dx + dentro, o.dy, o.dx + x, o.dy - alto * u)
              ..close(),
            Paint()..color = const Color(0xFFF8DA8A).withValues(alpha: forca.clamp(0, 1).toDouble()));
      }
    }
  }

  @override
  bool shouldRepaint(_Ondas o) => false;
}

/// O painel do prêmio: borda dourada com luzes que correm por ela.
class _PainelPremio extends CustomPainter {
  _PainelPremio(this.u, this.vivo) : super(repaint: vivo);
  final double u;
  final Animation<double> vivo;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset.zero & z;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((30 - d) * u));
    c.drawRRect(r(0), Paint()
      ..color = const Color(0x80F5C443)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 11 * u));
    c.drawRRect(r(2), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF263E86), Color(0xFF253A7D), Color(0xFF243E83)]).createShader(a));
    c.drawRRect(r(13), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..color = const Color(0xFF3D5696));
    final g = vivo.value * 2 * pi * 4;
    c.drawRRect(r(2.5), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5 * u
      ..shader = SweepGradient(transform: GradientRotation(g), colors: const [Color(0xFFDCA541), Color(0xFFFFF2B8), Color(0xFFDCA541), Color(0xFFD29837), Color(0xFFFFF2B8), Color(0xFFDCA541)], stops: const [0, .12, .24, .5, .62, 1]).createShader(a));
  }

  @override
  bool shouldRepaint(_PainelPremio o) => o.u != u;
}

class _Seta extends CustomPainter {
  const _Seta();

  @override
  void paint(Canvas c, Size z) {
    final h = z.height, w = z.width, m = h / 2;
    c.drawPath(
        Path()..addPolygon([Offset(0, m - h * .2), Offset(w * .6, m - h * .2), Offset(w * .6, 0), Offset(w, m), Offset(w * .6, h), Offset(w * .6, m + h * .2), Offset(0, m + h * .2)], true),
        Paint()..shader = const LinearGradient(colors: [Color(0x00F5BF40), Color(0xFFF1B93E), Color(0xFFFFD771)], stops: [0, .55, 1]).createShader(Offset.zero & z));
  }

  @override
  bool shouldRepaint(_Seta o) => false;
}
