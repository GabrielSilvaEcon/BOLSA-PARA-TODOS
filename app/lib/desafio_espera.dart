import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'api.dart';
import 'busca_cena.dart' show FaixaNome;
import 'cena_arte.dart';
import 'corpo_inteiro.dart';
import 'efeitos_home.dart' show Efeitos;
import 'desafio.dart' show modosX1;
import 'pecas_ouro.dart';
import 'vs.dart' show SimboloVs;

/// Espera do DESAFIO X1: manda o desafio, mostra os dois frente a frente e o tempo que resta. Devolve a resposta do servidor quando o
/// amigo aceita, ou {estado: 'cancelado', msg} quando não vai acontecer.
///
/// Os dois ficam de corpo inteiro no ringue (assets/x1/arena.webp). Medidas em pontos da arte (1189 x 2576).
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
  final _tempo = ValueNotifier<double>(0);
  late final _relogio = createTicker((d) => _tempo.value = d.inMicroseconds / 1e6);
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
    _relogio.start();
    _comecar();
  }

  @override
  void dispose() {
    _ativo = false;
    _relogio.dispose();
    _tempo.dispose();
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
          backgroundColor: const Color(0xFF0B1636),
          body: CenaArte(
            foco: 1560,
            fundo: Image.asset('assets/x1/arena.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
            filhos: (u) => [
              // escurece embaixo dos letreiros
              Positioned(
                left: -600 * u,
                right: -600 * u,
                top: -400 * u,
                height: 900 * u,
                child: const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.45, 1], colors: [Color(0xB3060D22), Color(0x00060D22)])))),
              ),
              Positioned(left: 90 * u, right: 90 * u, top: 120 * u, height: 170 * u, child: Center(child: LetraRelevo('DESAFIO X1', tam: 158, u: u, altura: 1))),
              _modo(u),
              ..._jogador(u, 300, widget.euImg, 'Você', true, const Key('x1_eu')),
              ..._jogador(u, 889, widget.amigo['avatar_img'], _nomeCurto, false, const Key('x1_rival')),
              Positioned(left: (594.5 - 260) * u, top: (900 - 260) * u, width: 520 * u, height: 520 * u, child: IgnorePointer(child: FadeTransition(opacity: _pulso, child: const _Clarao()))),
              Positioned(left: (594.5 - 125) * u, top: (900 - 125 * SimboloVs.proporcao) * u, child: IgnorePointer(child: SimboloVs(largura: 250 * u, batida: 1))),
              Positioned(left: 58 * u, top: 1790 * u, width: 1073 * u, child: _painel(u)),
              Positioned(left: 58 * u, top: 1790 * u, width: 1073 * u, child: IgnorePointer(child: LinhaLuz(u: u, alt: 7, soLuz: true))),
              Positioned(
                left: 58 * u,
                top: 2320 * u,
                child: BotaoOuro(_erro == null ? 'CANCELAR DESAFIO' : 'VOLTAR',
                    key: const Key('x1_cancelar'), u: u, larg: 1073, alt: 165, tam: 64, azul: true, aoTocar: _erro == null ? _cancelar : () => Navigator.of(context).pop()),
              ),
            ],
          ),
        ),
      );

  /// O jogador de corpo inteiro no seu lado do ringue, com o nome aos pés.
  List<Widget> _jogador(double u, double x, Object? avatar, String nome, bool eu, Key key) {
    const m = Movimento.pronto, chao = 1600.0, larg = 500.0;
    final e = 1.1 * u * min(1, 980 / (760 + alturaDaCabeca(avatar))), z = CorpoInteiro.tamanho(m, e), pes = CorpoInteiro.pes(m, e);
    return [
      Positioned(left: (x - 210) * u, top: (chao - 34) * u, width: 420 * u, height: 62 * u, child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.all(Radius.elliptical(210 * u, 31 * u)), color: const Color(0x80000000)))),
      Positioned(key: key, left: x * u - pes.dx, top: chao * u - pes.dy, width: z.width, height: z.height, child: CorpoInteiro(movimento: m, avatar: avatar, tempo: _tempo, escala: e, parado: !Efeitos.ligados(context))),
      Positioned(
        left: (x - larg / 2) * u,
        top: (chao - 6) * u,
        width: larg * u,
        height: 118 * u,
        child: CustomPaint(
          painter: FaixaNome(u, eu),
          child: Padding(padding: EdgeInsets.symmetric(horizontal: 56 * u, vertical: 14 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: barlow(66 * u, forte: true)))),
        ),
      ),
    ];
  }

  Widget _modo(double u) => Positioned(
        left: 250 * u,
        right: 250 * u,
        top: 296 * u,
        height: 90 * u,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            widget.corrida == 'vivo' ? Icon(Icons.sensors_rounded, size: 70 * u, color: const Color(0xFFFF7A74)) : Image.asset('assets/x1/raio.webp', width: 60 * u, height: 76 * u),
            SizedBox(width: 16 * u),
            Text(modosX1[widget.corrida] ?? '', style: barlow(62 * u, forte: true).copyWith(shadows: [Shadow(color: const Color(0xCC000000), blurRadius: 10 * u)])),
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

/// Clarão que pulsa atrás do VS.
class _Clarao extends StatelessWidget {
  const _Clarao();
  @override
  Widget build(BuildContext context) => const DecoratedBox(decoration: BoxDecoration(backgroundBlendMode: BlendMode.plus, gradient: RadialGradient(radius: .5, colors: [Color(0x59FFC949), Color(0x26F5A528), Color(0x00F5A528)])));
}
