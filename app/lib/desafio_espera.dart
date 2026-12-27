import 'dart:math';
import 'dart:ui' show ClipOp;

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'personagem/aro_vip.dart';
import 'animacoes.dart' show Salta;
import 'api.dart';
import 'efeitos_home.dart' show Efeitos;
import 'desafio.dart' show modosX1;
import 'pecas_ouro.dart';
import 'perfil.dart' show imagemAvatar;

/// Espera do DESAFIO X1: manda o desafio, mostra os dois frente a frente e o tempo que resta. Devolve a resposta do servidor quando o
/// amigo aceita, ou {estado: 'cancelado', msg} quando não vai acontecer.
///
/// A arte (assets/x1/arena.webp, 1449x2576) já traz o título, os aros e as plaquinhas; aqui entram os rostos, os nomes e o tempo.
class DesafioEsperaTela extends StatefulWidget {
  const DesafioEsperaTela({super.key, required this.api, required this.amigo, required this.corrida, this.euImg});
  final Api api;

  /// 'rapida' ou 'vivo'.
  final String corrida;
  final Object? euImg;
  final Map amigo;

  @override
  State<DesafioEsperaTela> createState() => _DesafioEsperaTelaState();
}

class _DesafioEsperaTelaState extends State<DesafioEsperaTela> with TickerProviderStateMixin {
  static const _prazo = 180;
  late final _onda = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..repeat();
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  bool _ativo = true;
  int _resta = _prazo;
  String? _erro;
  String get _nome => '${widget.amigo['nome']}';

  /// Na plaquinha não cabe um nome comprido: fica só o primeiro.
  String get _nomeCurto => _nome.length > 12 ? _nome.split(' ').first : _nome;

  @override
  void initState() {
    super.initState();
    _comecar();
  }

  @override
  void dispose() {
    _ativo = false;
    _onda.dispose();
    _pulso.dispose();
    super.dispose();
  }

  Future<void> _comecar() async {
    try {
      await widget.api.post('/social/desafiar', {'h': widget.amigo['h'], 'jogo': 'trade', 'corrida': widget.corrida});
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString().replaceFirst('Exception: ', ''));
      return;
    }
    while (_ativo && mounted) {
      // um segundo por vez para o relógio andar; a resposta é conferida a cada dois
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!_ativo || !mounted) return;
      setState(() => _resta = max(0, _resta - 1));
      if (_resta.isOdd && _resta > 0) continue;
      try {
        final r = await widget.api.consultar('/social/desafio?h=${widget.amigo['h']}');
        if (!_ativo || !mounted) return;
        final e = '${r['estado']}';
        if (e == 'aceito') {
          _ativo = false;
          Navigator.of(context).pop(r);
          return;
        }
        if (e == 'recusado' || e == 'expirado') {
          await _cancelar(msg: e == 'recusado' ? '$_nome recusou o desafio.' : 'O desafio expirou: $_nome não respondeu a tempo.');
          return;
        }
        if (r['resta'] is num) setState(() => _resta = (r['resta'] as num).toInt());
      } catch (_) {}
    }
  }

  Future<void> _cancelar({String? msg}) async {
    if (!_ativo) return;
    _ativo = false;
    try {
      await widget.api.post('/social/desafio/cancelar', {'h': widget.amigo['h']});
    } catch (_) {}
    if (mounted) Navigator.of(context).pop({'estado': 'cancelado', 'msg': msg ?? 'Desafio cancelado.'});
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _erro != null,
        onPopInvokedWithResult: (feito, _) {
          if (!feito) _cancelar();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFF142E62),
          body: LayoutBuilder(builder: (_, cs) {
            // a arte inteira sempre cabe; o que sobra em volta continua a cor dela
            final u = min(cs.maxWidth / 1449, cs.maxHeight / 2576), lados = cs.maxWidth > 1449 * u + 1;
            Widget arte = Image.asset('assets/x1/arena.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium);
            if (lados) {
              arte = ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent], stops: [0, .12, .88, 1]).createShader(r),
                child: arte,
              );
            }
            return Center(
              child: SizedBox(
                width: 1449 * u,
                height: 2576 * u,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(child: arte),
                  Positioned(left: 380 * u, top: 790 * u, width: 700 * u, height: 700 * u, child: FadeTransition(opacity: _pulso, child: const _Clarao())),
                  // chamando o rival: ondas saindo do aro dele enquanto não responde
                  if (_erro == null && Efeitos.ligados(context)) Positioned(left: (1109 - 400) * u, top: (1397 - 400) * u, width: 800 * u, height: 800 * u, child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Chamando(_onda, u))))),
                  _rosto(u, 338.5, 867.5, 209.5, 1056, widget.euImg, const Key('x1_eu')),
                  _rosto(u, 1109, 1397, 211, 1586, widget.amigo['avatar_img'], const Key('x1_rival')),
                  textoArte(u, 'Você', 61, cy: 1109, l: 216, larg: 246, al: Alignment.center, forte: true),
                  textoArte(u, _nomeCurto, 61, cy: 1640, l: 987, larg: 246, al: Alignment.center, forte: true),
                  _modo(u),
                  Positioned(left: 71 * u, top: 1783 * u, width: 1307 * u, child: _painel(u)),
                  Positioned(left: 71 * u, top: 1783 * u, width: 1307 * u, child: IgnorePointer(child: LinhaLuz(u: u, alt: 7, soLuz: true))),
                  Positioned(
                    left: 71 * u,
                    top: 2327 * u,
                    child: BotaoOuro(_erro == null ? 'CANCELAR DESAFIO' : 'VOLTAR',
                        key: const Key('x1_cancelar'), u: u, larg: 1307, alt: 169, tam: 67, azul: true, aoTocar: _erro == null ? _cancelar : () => Navigator.of(context).pop()),
                  ),
                ]),
              ),
            );
          }),
        ),
      );

  /// O rosto dentro do aro da arte; a plaquinha do nome cobre a parte de baixo do círculo.
  Widget _rosto(double u, double cx, double cy, double r, double plaquinha, Object? img, Key key) {
    final vip = temVip(img), a = vip ? r * 1.62 : r; // a borda do Passe Premium cobre o aro da arte
    final conteudo = OverflowBox(
      alignment: Alignment.topCenter,
      maxWidth: 2 * a * u,
      maxHeight: 2 * a * u,
      child: Center(
        child: Salta(
          atraso: key == const Key('x1_rival') ? 450 : 100,
          child: AroVip(de: img, rosto: 1.06, furo: .97, child: ClipOval(child: SizedBox.square(dimension: 2 * r * u, child: imagemAvatar(img)))),
        ),
      ),
    );
    return Positioned(
      key: key,
      left: (cx - a) * u,
      top: (cy - a) * u,
      width: 2 * a * u,
      height: (vip ? 2 * a : plaquinha - cy + a) * u,
      // a borda larga continua dos dois lados da plaquinha, como se passasse por trás dela
      child: vip
          ? SemAroComum(pedacos: [Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB((a - 143) * u, (plaquinha - cy + a) * u, (a + 143) * u, 3 * a * u), Radius.circular(20 * u)))], child: conteudo)
          : ClipRect(child: conteudo),
    );
  }

  Widget _modo(double u) => Positioned(
        left: 480 * u,
        top: 404 * u,
        width: 490 * u,
        height: 94 * u,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            widget.corrida == 'vivo' ? Icon(Icons.sensors_rounded, size: 70 * u, color: const Color(0xFFFF7A74)) : Image.asset('assets/x1/raio.webp', width: 60 * u, height: 76 * u),
            SizedBox(width: 16 * u),
            Text(modosX1[widget.corrida] ?? '', style: barlow(58 * u, forte: true)),
          ]),
        ),
      );

  Widget _painel(double u) => PainelOuro(
        u: u,
        alt: 477 * u,
        child: _erro != null
            ? Center(child: Padding(padding: EdgeInsets.all(60 * u), child: Text(_erro!, textAlign: TextAlign.center, style: barlow(56 * u))))
            : Stack(children: [
                textoArte(u, 'Aguardando $_nome aceitar...', 62, cy: 85, l: 60, r: 60, al: Alignment.center, forte: true),
                Positioned(
                  left: 60 * u,
                  right: 60 * u,
                  top: 116 * u,
                  height: 160 * u,
                  child: Center(
                    child: ShaderMask(
                      shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFADA71), Color(0xFFDC982D)], stops: [.25, .8]).createShader(r),
                      child: Text('${_resta ~/ 60}:${(_resta % 60).toString().padLeft(2, '0')}',
                          key: const Key('x1_tempo'), textScaler: TextScaler.noScaling, style: barlow(130 * u, forte: true).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                    ),
                  ),
                ),
                Positioned(
                  left: 70 * u,
                  right: 70 * u,
                  top: 294 * u,
                  height: 56 * u,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: const Color(0xFF1B3976), borderRadius: BorderRadius.circular(28 * u), border: Border.all(color: const Color(0xFFCC953A), width: 5 * u)),
                    child: Padding(
                      padding: EdgeInsets.all(11 * u),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 1, end: (_resta / _prazo).clamp(0.0, 1.0)),
                        duration: const Duration(milliseconds: 900),
                        builder: (_, v, __) => FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: v,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20 * u),
                              gradient: const LinearGradient(colors: [Color(0xFFDB9A2F), Color(0xFFF1BC42), Color(0xFFFFF0B0)], stops: [0, .9, 1]),
                              boxShadow: [BoxShadow(color: const Color(0x80F0B135), blurRadius: 18 * u)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                textoArte(u, 'A batalha começa assim que o desafio for aceito.', 46, cy: 403, l: 60, r: 60, al: Alignment.center, cor: cinzaLetra),
              ]),
      );
}

/// Três aros dourados que crescem e somem a partir do aro da foto.
class _Chamando extends CustomPainter {
  _Chamando(this.t, this.u) : super(repaint: t);
  final Animation<double> t;
  final double u;
  @override
  void paint(Canvas c, Size s) {
    // sem passar por cima da plaquinha do nome
    c.clipRect(Rect.fromCenter(center: Offset(s.width / 2, s.height / 2 + 243 * u), width: 290 * u, height: 108 * u), clipOp: ClipOp.difference);
    for (var i = 0; i < 3; i++) {
      final f = (t.value + i / 3) % 1.0;
      c.drawCircle(
          s.center(Offset.zero),
          (235 + 150 * f) * u,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (12 - 8 * f) * u
            ..color = const Color(0xFFFFC949).withValues(alpha: .6 * (1 - f) * min(1, f * 8)));
    }
  }

  @override
  bool shouldRepaint(_Chamando o) => o.u != u;
}

/// Clarão que pulsa atrás do VS.
class _Clarao extends StatelessWidget {
  const _Clarao();
  @override
  Widget build(BuildContext context) => const DecoratedBox(decoration: BoxDecoration(backgroundBlendMode: BlendMode.plus, gradient: RadialGradient(radius: .5, colors: [Color(0x59FFC949), Color(0x26F5A528), Color(0x00F5A528)])));
}
