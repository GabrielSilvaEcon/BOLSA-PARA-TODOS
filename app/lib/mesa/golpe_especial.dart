import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import '../idioma/pecas.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../avisos_batalha.dart';
import '../efeitos_home.dart';
import '../personagem/personagem.dart';
import '../som.dart';
import '../uniforme.dart' show arteCorpo;
import 'golpe_arte.dart';

const _entra = 0.55, _carrega = 1.1, _solta = 2.3, _volta = 3.3; // segundos desde a ativação
const duracaoFimGolpe = Duration(milliseconds: 950);

/// O golpe especial: o que o ADVERSÁRIO vê enquanto quem ativou o setup decide. Entrada, carga e golpe nos primeiros segundos; depois a cena
/// continua viva, com o ritmo acelerando até a decisão. Só visual: o relógio e a decisão são do servidor.
class GolpeEspecial extends StatefulWidget {
  const GolpeEspecial({super.key, required this.nome, required this.compra, required this.nivel, required this.bonus, required this.avatar, required this.jogador, required this.decorridoMs, required this.restanteMs, this.combo = false, this.fim, this.golpe = 'energia', this.previa = false});
  final String nome, jogador;
  final bool compra, combo;
  final int nivel, decorridoMs, restanteMs;
  final double bonus;

  /// Imagem do avatar como o servidor manda ("pg:{...}").
  final Object? avatar;

  /// O golpe que o dono do setup escolheu (golpe_arte.dart). Só muda o desenho.
  final String golpe;

  /// Na Loja e na Coleção: a mesma cena, sem falar de uma partida.
  final bool previa;

  /// null = decidindo; true = entrou na operação; false = deixou passar.
  final bool? fim;

  @override
  State<GolpeEspecial> createState() => _GolpeEspecialState();
}

class _GolpeEspecialState extends State<GolpeEspecial> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(0);
  late final Ticker _tk;
  late double _base, _total;
  Duration _antes = Duration.zero, _agora = Duration.zero;
  double? _tFim;
  bool _soltou = false;
  int _ultimoTique = 0;
  late final List<Widget> _corpos;
  late final List<Widget> _foguetes;
  late final String _golpe = golpeDe(widget.golpe);
  bool _carregou = false;

  @override
  void initState() {
    super.initState();
    _base = widget.decorridoMs / 1000;
    _total = max(1, (widget.decorridoMs + widget.restanteMs) / 1000);
    _t.value = _base;
    _soltou = _base > _solta;
    if (!_soltou) {
      Som.tocar('golpe_carga');
      if (_somDe[_golpe] case final s?) Som.tocar(s);
    }
    Map? cfg;
    final a = widget.avatar;
    if (a is String && a.startsWith('pg:')) {
      try {
        cfg = jsonDecode(a.substring(3)) as Map;
      } catch (_) {}
    }
    final eu = personagemDe(cfg);
    _corpos = [for (final (i, p) in posesGolpe.indexed) RepaintBoundary(child: CorpoGolpe(p, {...eu, ...expressaoGolpe[i]}))];
    _foguetes = _golpe != 'foguete' ? const [] : [for (var n = 0; n <= 3; n++) RepaintBoundary(child: FogueteGolpe(max(1, n), {...eu, ...expressaoGolpe[n == 3 ? 2 : 1]}, vazio: n == 0))];
    _tk = createTicker(_anda)..start();
  }

  /// O som próprio de cada golpe, junto com a carga; o do sino vem na batida.
  static const _somDe = {'touro': 'golpe_touro', 'urso': 'golpe_urso', 'foguete': 'golpe_foguete', 'baleia': 'golpe_baleia'};

  void _acerta() {
    Som.tocar('golpe_solta');
    if (_golpe == 'sino') Som.tocar('sino');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_carregou) return;
    _carregou = true;
    for (final n in artesDoGolpe(_golpe)) {
      precacheImage(AssetImage('assets/golpe/$n.webp'), context, onError: (_, __) {});
    }
    for (final p in posesGolpe) {
      precacheImage(arteCorpo('golpe/pose${p.n}', widget.avatar), context, onError: (_, __) {});
    }
  }

  void _anda(Duration d) {
    _agora = d;
    final t = _base + (d - _antes).inMicroseconds / 1e6;
    if (!_soltou && t >= _solta && _tFim == null) {
      _soltou = true;
      _acerta();
      HapticFeedback.heavyImpact();
    }
    final resta = (_total - t).ceil();
    if (_tFim == null && !widget.previa && resta <= 5 && resta > 0 && resta != _ultimoTique) {
      _ultimoTique = resta;
      Som.tocar('tique');
    }
    _t.value = t;
  }

  @override
  void didUpdateWidget(GolpeEspecial v) {
    super.didUpdateWidget(v);
    final srv = widget.decorridoMs / 1000;
    if (widget.fim == null && widget.decorridoMs != v.decorridoMs && (srv - _t.value).abs() > .6) {
      _base = srv; // o relógio do servidor manda; pequenas diferenças de rede não fazem a cena pular
      _antes = _agora;
    }
    if (widget.fim == null) _total = max(1, (widget.decorridoMs + widget.restanteMs) / 1000);
    if (widget.fim != null && _tFim == null) {
      _tFim = _t.value;
      if (widget.fim!) {
        _acerta();
        HapticFeedback.mediumImpact();
      }
    }
  }

  @override
  void dispose() {
    _tk.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vivo = Efeitos.ligados(context);
    return Semantics(
      label: '${widget.jogador} ativou ${widget.nome}, ${widget.compra ? 'compra' : 'venda'}, bônus de ${widget.bonus.round()}%',
      child: AbsorbPointer(
        absorbing: widget.fim == null,
        child: IgnorePointer(
          ignoring: widget.fim != null,
          child: LayoutBuilder(builder: (_, bc) => AnimatedBuilder(animation: _t, builder: (_, __) => _cena(bc.biggest, vivo))),
        ),
      ),
    );
  }

  Widget _cena(Size z, bool vivo) {
    final t = _t.value, w = z.width, h = z.height, fim = widget.fim, tf = _tFim == null ? 0.0 : t - _tFim!;
    // a arte do cenário tem o clarão em (.5, .495) e o círculo no chão em (.705, .787): o corpo fica um pouco menor que a distância entre os dois, para o número aparecer
    final hi = max(h, w / .5625), wi = hi * .5625, esc = .25 * hi / 524;
    final esq = (w * .65 - .705 * wi).clamp(w - wi, 0.0), topo = (h - hi) * .8;
    final pes = Offset(esq + .705 * wi, topo + .79 * hi);
    final pose = fim == false
        ? 3
        : fim == true
            ? 2
            : t < _carrega
                ? 0
                : t < _solta
                    ? 1
                    : t < _volta
                        ? 2
                        : 1;
    final esperando = fim == null && t >= _volta;
    // ritmo: começa em 1 batida por segundo e chega a mais de 3 no fim do prazo
    final te = max(0.0, t - _volta), tt = max(1.0, _total - _volta), fase = te + .75 * te * te * te / (tt * tt);
    final bate = !esperando || !vivo ? 0.0 : pow(.5 + .5 * cos(fase * 2 * pi), 3).toDouble();
    final desdeGolpe = fim == true ? tf : t - _solta;
    final clarao = fim == false || desdeGolpe < 0 ? 0.0 : (1 - desdeGolpe / .32).clamp(0.0, 1.0);
    final treme = !vivo ? 0.0 : (fim != false && desdeGolpe >= 0 ? (1 - desdeGolpe / .55).clamp(0.0, 1.0) * 11 : (t > _carrega && t < _solta ? (t - _carrega) / (_solta - _carrega) * 3.2 : 0.0));
    final sacode = Offset(sin(t * 71) * treme, cos(t * 59) * treme);
    final entra = Curves.easeOutBack.transform((t / _entra).clamp(0.0, 1.0));
    final carga = fim == false ? (1 - tf / .5).clamp(0.0, 1.0) : (t < _solta ? (t / _solta).clamp(0.0, 1.0) : 1.0);
    final p = posesGolpe[pose];
    final recuo = pose == 2 ? w * .07 * (1 - (desdeGolpe / 1.4).clamp(0.0, 1.0) * .4) : 0.0;
    final bicho = _golpe != 'energia', escala = bicho ? .86 : 1.0, ec = esc * escala;
    final base = bicho ? Offset(_golpe == 'sino' ? w * .85 : w * .8, pes.dy) : pes;
    final chao = base + Offset((1 - entra) * w * 1.1 + recuo - (_golpe == 'foguete' ? w * .3 * _ate(t, .62, .95, Curves.easeIn) : 0), esperando && vivo ? sin(t * 3) * 1.6 : 0);
    final mao = chao + (p.mao - p.pes) * ec;
    final zoom = vivo ? 1 + .22 * (1 - Curves.easeOut.transform((t / .5).clamp(0.0, 1.0))) + .05 * clarao + .012 * bate : 1.0;
    final some = _tFim == null ? 1.0 : (1 - (tf - .72) / .22).clamp(0.0, 1.0);
    final nv = widget.nivel.clamp(1, 5);
    final cena = _Cena(w: w, h: h, piso: pes.dy, t: t, tf: tf, fim: fim, bate: bate, fase: fase, vivo: vivo);
    final (atras, frente, corpo) = _bicho(cena);
    final cores = _golpe == 'urso' ? _gelo : _ouro;
    // número: bate na tela junto com o golpe
    final tn = t - _solta;
    final entraN = tn < 0 ? 0.0 : (tn / .2).clamp(0.0, 1.0);
    final kn = (tn < 0 ? 0.0 : 1 + (1 - Curves.easeIn.transform(entraN)) * 1.8) * (1 + .075 * bate + (fim == true ? .25 * sin(min(1, tf / .3) * pi) : 0));
    final tamN = min(h * .185, w * .4);
    return Opacity(
      opacity: min(some, (t / .12).clamp(0.0, 1.0)),
      child: ClipRect(
        child: ColoredBox(
          color: const Color(0xFF060C1C),
          child: Stack(children: [
            Positioned.fill(
              child: Transform.translate(
                offset: sacode,
                child: Transform.scale(
                  scale: zoom,
                  alignment: Alignment((mao.dx / w * 2 - 1).clamp(-1, 1), (mao.dy / h * 2 - 1).clamp(-1, 1)),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned(left: esq, top: topo, width: wi, height: hi, child: Image.asset('assets/golpe/cenario.webp', fit: BoxFit.fill, gaplessPlayback: true)),
                    // antes do golpe o cenário fica apagado; ele acende na hora em que a energia sai
                    Positioned.fill(child: ColoredBox(color: const Color(0xFF050A1A).withValues(alpha: fim == false ? .7 * (tf / .4).clamp(0, 1) : (t < _solta ? .78 - .3 * carga : .3 - .14 * bate)))),
                    Positioned.fill(child: CustomPaint(painter: _Energia(t: t, mao: mao, corpo: bicho ? Offset(w * .45, pes.dy - w * .4) : chao - Offset(0, 480 * esc), esc: esc, nivel: nv, carga: carga, bate: bate, vivo: vivo, cores: cores, frente: false, solta: false))),
                    ...atras.$1,
                    // o bônus, atrás do personagem
                    if (kn > 0)
                      Positioned(
                        left: 0,
                        right: w * .06,
                        top: h * .15,
                        height: tamN * 1.2,
                        child: Opacity(
                          opacity: entraN * (fim == false ? (1 - tf / .45).clamp(0.0, 1.0) : 1),
                          child: Transform.translate(
                            offset: Offset(0, fim == false ? tf * 90 : 0),
                            child: Transform.scale(
                              scale: kn,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: LetraDeOuro('+${widget.bonus.round()}%', key: const Key('golpe_bonus'), tam: tamN, cores: _coresN[nv >= 5 ? 2 : nv >= 3 ? 1 : 0], contorno: const Color(0xFF2A1200), brilho: const [Color(0xFFFFB52E), Color(0xFF4FB4FF), Color(0xFFFF5A1F)][nv >= 5 ? 2 : nv >= 3 ? 1 : 0]),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (kn > 0 && fim != false)
                      Positioned(
                        left: w * (bicho ? .015 : .05),
                        top: h * .15 + tamN * 1.16,
                        child: Opacity(
                          opacity: ((tn - .25) / .2).clamp(0.0, 1.0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0xE6170B02), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFFFFC94A), width: 1.4)),
                            child: const Text('BÔNUS', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 1.5, height: 1.15, color: Color(0xFFFFE08A))),
                          ),
                        ),
                      ),
                    ...atras.$2,
                    if (corpo > 0)
                      for (var i = 0; i < _corpos.length; i++)
                        Positioned(
                          left: chao.dx - posesGolpe[i].pes.dx * ec,
                          top: chao.dy - posesGolpe[i].pes.dy * ec,
                          width: posesGolpe[i].larg * ec,
                          height: posesGolpe[i].alt * ec,
                          child: Opacity(opacity: i == pose ? corpo : 0, child: _corpos[i]),
                        ),
                    if (corpo > 0) Positioned.fill(child: CustomPaint(painter: _Energia(t: t, mao: mao, corpo: chao - Offset(0, 480 * ec), esc: ec * (bicho ? .7 : 1), nivel: nv, carga: carga * corpo, bate: bate, vivo: vivo, cores: cores, frente: true, solta: pose == 2 && !bicho))),
                    ...frente,
                  ]),
                ),
              ),
            ),
            if (clarao > 0) Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(backgroundBlendMode: BlendMode.plus, color: Color.lerp(cores.$3, Colors.white, .1 + .8 * clarao)!.withValues(alpha: clarao * clarao * (vivo ? 1 : .4))))),
            Positioned(left: 14, right: 14, top: h * .03, child: _titulo(w, h, ((t - .35) / .3).clamp(0.0, 1.0))),
            Positioned(left: w * .06, right: w * .06, bottom: h * .035, child: _rodape(w, max(0.0, _total - t), bate, fim)),
          ]),
        ),
      ),
    );
  }

  static const _ouro = (Color(0xFFFFC23E), Color(0xFF5FC0FF), Color(0xFFFF7A1E)), _gelo = (Color(0xFF8FE0FF), Color(0xFFD6F5FF), Color(0xFF2F86FF));

  static double _ate(double t, double a, double b, [Curve c = Curves.linear]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  /// Uma arte com o pé (ou o centro, com [meio]) em [o], na largura [larg].
  Widget _peca(String n, Offset o, double larg, {double op = 1, double giro = 0, double esc = 1, bool meio = false, Alignment? pivo, Widget? filho}) {
    final l = larg, a = altoGolpe(n, l);
    if (op <= 0) return const SizedBox.shrink();
    return Positioned(
      left: o.dx - l / 2,
      top: o.dy - (meio ? a / 2 : a),
      width: l,
      height: a,
      child: Opacity(opacity: op.clamp(0.0, 1.0), child: Transform.rotate(angle: giro, alignment: pivo ?? (meio ? Alignment.center : Alignment.bottomCenter), child: Transform.scale(scale: esc, alignment: pivo ?? (meio ? Alignment.center : Alignment.bottomCenter), child: filho ?? imagemGolpe(n)))),
    );
  }

  /// O que cada golpe acrescenta à cena: ((antes do número, atrás do corpo), na frente de tudo, quanto do corpo aparece).
  /// Todos acertam em [_solta]; o desfecho "entrou" repete a batida e o "deixou passar" apaga tudo.
  ((List<Widget>, List<Widget>), List<Widget>, double) _bicho(_Cena c) {
    if (_golpe == 'energia') return ((const [], const []), const [], 1);
    final w = c.w, h = c.h, t = c.t, vivo = c.vivo, espera = c.fim != true && t >= _volta - .1;
    final some = c.fim == false ? 1 - _ate(c.tf, 0, .5) : 1.0, volta = _ate(t, _volta - .1, _volta + .15) * some;
    // a batida: chega crescendo, segura e abre espaço para a espera
    final bt = c.fim == true ? c.tf : t - _solta, bate = c.fim == true ? 1.0 : (t < _solta ? 0.0 : 1 - _ate(t, _volta - .15, _volta + .1));
    final vem = Curves.easeOutBack.transform((bt / .17).clamp(0.0, 1.0)), perto = (.5 + .5 * vem) * (1 + .05 * _ate(bt, .17, 1));
    final centro = Offset(w * .5, h * .55), respira = vivo ? sin(t * 2.6) : 0.0;
    final trinca = bate > 0 ? Positioned.fill(child: CustomPaint(painter: RachaduraGolpe((bt / .95).clamp(0.0, 1.0), _golpe == 'urso' ? _gelo.$1 : _ouro.$1, garras: _golpe == 'urso'))) : null;
    switch (_golpe) {
      case 'touro':
        final chao = Offset(w * .4, c.piso + h * .045);
        final nasce = _ate(t, .3, .75, Curves.easeOutBack), arma = _ate(t, 1.0, 1.12), corre = _ate(t, 1.72, _solta, Curves.easeInCubic), raspa = vivo ? max(0.0, sin((t - 1.1) * 15)) * 9 * _ate(t, 1.1, 1.3) : 0.0;
        return (
          (const [], const []),
          [
            if (t < 1.12 && c.fim == null) _peca('touro1', chao, w * .78, op: _ate(t, .3, .45) * (1 - arma), esc: .55 + .45 * nasce),
            if (t >= 1.0 && t < _solta && c.fim == null && corre <= 0) _peca('touro2', chao + Offset(raspa, 0), w * .8, op: arma),
            if (corre > 0 && t < _solta && c.fim == null) _peca('touro3', chao + Offset(w * (.16 - .3 * corre), h * .03 * corre), w * (.8 + .75 * corre)),
            if (espera) _peca('touro2', chao + Offset(-w * .035 * c.bate, 0), w * .8, op: volta, esc: 1 + .012 * respira + .03 * c.bate),
            if (bate > 0) _peca('touro4', centro, w * 1.12, op: bate, esc: perto, meio: true),
            if (trinca != null) trinca,
          ],
          1,
        );
      case 'urso':
        final chao = Offset(w * .43, c.piso + h * .03);
        final sobe = _ate(t, .3, .85, Curves.easeOutCubic), ergue = _ate(t, 1.0, 1.12), bote = _ate(t, 1.72, _solta, Curves.easeInCubic), ruge = vivo && t > 1.05 && t < 1.75 ? sin(t * 60) * 2.4 : 0.0;
        return (
          (
            const [],
            [
              if (t < 1.12 && c.fim == null)
                Positioned(
                  left: chao.dx - w * .46,
                  top: chao.dy - altoGolpe('urso1', w * .92),
                  width: w * .92,
                  height: altoGolpe('urso1', w * .92),
                  child: Opacity(opacity: _ate(t, .3, .42) * (1 - ergue), child: ClipRect(child: FractionalTranslation(translation: Offset(0, 1 - sobe), child: imagemGolpe('urso1')))),
                ),
              if (t >= 1.0 && t < _solta && c.fim == null && bote <= 0) _peca('urso2', chao + Offset(ruge, 0), w * .98, op: ergue, esc: .94 + .06 * _ate(t, 1.0, 1.3, Curves.easeOutBack)),
              if (espera) _peca('urso2', chao, w * .98, op: volta, esc: 1 + .012 * respira + .035 * c.bate),
            ]
          ),
          [
            if (bote > 0 && t < _solta && c.fim == null) _peca('urso3', chao + Offset(w * .04, h * .04 * bote), w * (1.02 + .55 * bote), giro: -.1 + .16 * bote),
            if (bate > 0) _peca('urso4', centro, w * 1.2, op: bate, esc: perto, meio: true),
            if (trinca != null) trinca,
          ],
          1,
        );
      case 'foguete':
        final base = Offset(w * .4, c.piso + h * .035), entra = _ate(t, 0, .4, Curves.easeOutBack), embarca = _ate(t, .62, .98, Curves.easeInCubic);
        final treme = vivo ? sin(t * 70) * 2.6 * _ate(t, .95, 1.6) : 0.0, sobe = _ate(t, 1.5, 1.95, Curves.easeInCubic), contra = _ate(t, 1.9, _solta, Curves.easeIn);
        final ceu = c.fim == false ? some : _ate(t, 1.5, 1.95), lua = _ate(t, _solta, _solta + .3, Curves.easeOutBack) * some, chega = _ate(t, _solta + .25, _volta, Curves.easeOutCubic);
        final onda = vivo ? Offset(sin(t * 1.7) * w * .012, sin(t * 2.3) * h * .008) : Offset.zero, passa = _ate(bt, 0, .3, Curves.easeIn);
        final larg3 = w * (c.fim == true ? 1.0 + 1.5 * _ate(c.tf, 0, .55, Curves.easeIn) : t < _solta ? .3 + .9 * contra : 1.2 + 1.8 * passa), vaza = c.fim == true ? 1 - _ate(c.tf, .4, .6) : 1 - passa;
        return (
          (
            [
              Positioned.fill(child: CustomPaint(painter: CeuGolpe(ceu.clamp(0.0, 1.0), vivo ? t : 0))),
              if (t >= _solta) _peca('foguete4', Offset(w * .56, h * .3), w * .86, op: lua, esc: .8 + .2 * lua + .02 * c.bate, meio: true),
            ],
            const []
          ),
          [
            if (t < 1.96 && c.fim == null) _peca('foguete1', base + Offset(treme, -h * sobe), w * .84, op: _ate(t, 0, .15), esc: entra, filho: _foguetes[t < .86 ? 0 : 1]),
            if (t >= _solta + .2 && c.fim != true) ...[
              Positioned(
                left: w * .55,
                top: h * .5,
                width: w * .4,
                height: altoGolpe('blocos', w * .4),
                child: Opacity(opacity: some, child: ClipRect(clipper: _Aparece(chega), child: imagemGolpe('blocos'))),
              ),
              _peca('foguete2', Offset.lerp(Offset(-w * .4, h * 1.05), Offset(w * .42, h * .585), chega)! + onda * chega + Offset(w * .02, -h * .012) * c.bate + Offset(0, h * .5 * (1 - some)), w * .82, op: some, giro: (1 - some) * .6, meio: true, filho: _foguetes[2]),
            ],
            if ((contra > 0 && passa < 1 && c.fim == null) || c.fim == true) _peca('foguete3', Offset(w * .5, h * (.5 - .12 * (1 - contra) + .1 * passa)), larg3, op: vaza, giro: treme * .01, meio: true, filho: _foguetes[3]),
          ],
          c.fim == null ? _ate(t, .05, .2) * (1 - embarca) : 0,
        );
      case 'baleia':
        // o ouro líquido enche o chão; ela sobe, salta por cima do personagem, mergulha contra a tela e a onda cobre tudo
        final mar = Offset(w * .44, c.piso + h * .05), sobe = _ate(t, .3, .95, Curves.easeOutCubic), salta = _ate(t, 1.05, 1.75, Curves.easeOutCubic), cai = _ate(t, 1.72, _solta, Curves.easeInCubic);
        final arco = Offset(w * (.5 - .1 * salta), h * (.72 - .36 * salta)), nada = vivo ? Offset(sin(t * 1.3) * w * .02, sin(t * 2.1) * h * .008) : Offset.zero;
        final lo = w * 2.05, sobeOnda = c.fim == true ? _ate(c.tf, 0, .26, Curves.easeOutCubic) : _ate(t, _solta - .22, _solta + .12, Curves.easeOutCubic), escorre = c.fim == true ? _ate(c.tf, .45, .95, Curves.easeIn) : _ate(bt, .42, 1.05, Curves.easeInOut);
        final poca = _ate(t, .05, .32, Curves.easeOutCubic) * some;
        return (
          (
            const [],
            [
              if (espera) _peca('baleia2', Offset(w * .43, h * .59) + nada + Offset(0, h * .55 * (1 - some) - h * .006 * c.bate), w * .88, op: volta, giro: nada.dx / w * 2 - .9 * (1 - some), esc: 1 + .03 * c.bate, meio: true),
              if (t < 1.12 && c.fim == null)
                Positioned(
                  left: mar.dx - w * .47,
                  top: mar.dy - altoGolpe('baleia1', w * .94),
                  width: w * .94,
                  height: altoGolpe('baleia1', w * .94),
                  child: Opacity(opacity: _ate(t, .28, .4) * (1 - _ate(t, 1.0, 1.12)), child: ClipRect(child: FractionalTranslation(translation: Offset(0, 1 - sobe), child: imagemGolpe('baleia1')))),
                ),
            ]
          ),
          [
            if (salta > 0 && cai <= 0 && c.fim == null) _peca('baleia2', arco, w * (.8 + .3 * salta), op: _ate(t, 1.05, 1.15), giro: .55 * (1 - salta) - .12 * salta, meio: true),
            Positioned.fill(child: CustomPaint(painter: MarGolpe(poca * (c.fim == true ? 1 - _ate(c.tf, .5, .9) : 1), vivo ? t : 0, .825 + .05 * _ate(t, 1.1, 1.7) + .01 * c.bate))),
            if (cai > 0 && t < _solta + .12 && c.fim == null) _peca('baleia3', Offset(w * .5, h * (.36 + .2 * cai)), w * (1.0 + 1.5 * cai), op: 1 - _ate(t, _solta, _solta + .12), giro: -.12 * (1 - cai), meio: true),
            if (sobeOnda > 0 && escorre < 1) _peca('baleia4', Offset(w * (.62 - .2 * sobeOnda), h * (1.05 + .95 * (1 - sobeOnda) + 1.1 * escorre)), lo, op: some),
            if (bt >= 0 && (t >= _solta || c.fim == true) && vivo) Positioned.fill(child: CustomPaint(painter: RespingoGolpe(c.fim == true ? c.tf : t - _solta))),
            if (trinca != null) trinca,
          ],
          1,
        );
      default: // sino
        final cai = _ate(t, 0, .34, Curves.easeIn), pulo = vivo ? sin(_ate(t, .34, .6) * pi) * h * .012 : 0.0, sup = Offset(w * .42, c.piso + h * .025 - (1 - cai) * h * .9 - pulo), ls = w * .92, as = altoGolpe('sino2', ls);
        final lb = w * .41, gancho = Offset(sup.dx, sup.dy - as * .625); // onde a argola pendura
        final gira = !vivo ? 0.0 : t < _solta ? sin(t * 5.4) * .2 * _ate(t, .5, _solta) : cos(c.fase * pi) * .17 * volta;
        final meioSino = gancho + Offset(0, altoGolpe('sino1', lb) * .62);
        Widget onda(Offset o, double p, double l) => _peca('sino4', o, l, op: p <= 0 || p >= 1 ? 0 : (1 - p) * (p * 8).clamp(0.0, 1.0), esc: .25 + 1.35 * Curves.easeOut.transform(p.clamp(0.0, 1.0)), giro: p * .5, meio: true);
        return (
          (
            const [],
            [
              _peca('sino2', sup, ls, op: some),
              if (espera && vivo) onda(meioSino, c.fase % 1.0, w * .95),
              _peca('sino1', gancho + Offset(0, altoGolpe('sino1', lb)), lb, op: some * (1 - bate * .999), giro: gira, pivo: const Alignment(0, -.93)),
            ]
          ),
          [
            if (bate > 0) ...[
              for (var i = 0; i < 3; i++) onda(centro + Offset(0, h * .06), ((bt - .12 * i) / .75).clamp(0.0, 1.0), w * 1.5),
              _peca('sino3', centro, w * 1.02, op: bate, esc: perto, giro: vivo ? sin(bt * 17) * .13 * (1 - _ate(bt, 0, 1)) : 0, meio: true, pivo: const Alignment(.55, -.95)),
            ],
          ],
          1,
        );
    }
  }

  static const _coresN = [
    [Color(0xFFFFFFFF), Color(0xFFFFE489), Color(0xFFF2A51E)],
    [Color(0xFFFFFFFF), Color(0xFFFFEBA0), Color(0xFFFFB31A)],
    [Color(0xFFFFFBD8), Color(0xFFFFC83A), Color(0xFFFF5A12)],
  ];

  Widget _titulo(double w, double h, double k) {
    final cor = widget.compra ? const Color(0xFF1FAE63) : const Color(0xFFD8384A), v = Curves.easeOutBack.transform(k);
    return Opacity(
      opacity: k,
      child: Transform.translate(
        offset: Offset(-w * .5 * (1 - v), 0),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.previa ? 'PRÉVIA DO SETUP' : widget.combo ? 'COMBO DE ${widget.jogador}' : 'SETUP DE ${widget.jogador}', maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: .6, color: Color(0xFFDCE7FF), shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
          const SizedBox(height: 2),
          SizedBox(height: min(46, h * .052), child: FittedBox(child: LetraDeOuro(widget.nome.toUpperCase(), tam: 38))),
          const SizedBox(height: 4),
          if (!widget.previa) Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(8), border: Border.all(color: Color.lerp(cor, Colors.white, .55)!, width: 1.5), boxShadow: [BoxShadow(color: cor.withValues(alpha: .7), blurRadius: 14)]),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(widget.compra ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 17, color: Colors.white),
              const SizedBox(width: 4),
              Text(widget.compra ? 'COMPRA' : 'VENDA', textScaler: TextScaler.noScaling, style: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 15, height: 1.1, color: Colors.white)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _rodape(double w, double resta, double bate, bool? fim) {
    final f = (resta / _total).clamp(0.0, 1.0), pouco = resta <= 5 && fim == null && !widget.previa;
    final cor = fim == null ? (pouco ? const Color(0xFFFF5A5A) : const Color(0xFFFFC94A)) : (fim ? const Color(0xFF3BE08A) : const Color(0xFF9FB2D0));
    final texto = widget.previa ? 'É isto que o adversário vê' : fim == null ? '${widget.jogador} está decidindo' : (fim ? 'ENTROU NA ${widget.compra ? 'COMPRA' : 'VENDA'}!' : 'DEIXOU PASSAR');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(color: const Color(0xE60B1530), borderRadius: BorderRadius.circular(16), border: Border.all(color: cor.withValues(alpha: .85), width: 1.6), boxShadow: [BoxShadow(color: cor.withValues(alpha: .25 + .35 * bate), blurRadius: 16)]),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(texto, key: const Key('golpe_situacao'), maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 16, color: fim == null ? Colors.white : cor)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                height: 9,
                color: const Color(0xFF22304F),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(widthFactor: fim == null ? f : (fim ? 1 : 0), heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [cor, Color.lerp(cor, Colors.white, .5)!])))),
              ),
            ),
          ]),
        ),
        if (fim == null && !widget.previa) ...[
          const SizedBox(width: 14),
          SizedBox(width: 44, child: FittedBox(fit: BoxFit.scaleDown, child: Transform.scale(scale: 1 + .16 * bate, child: Text('${resta.ceil()}', key: const Key('golpe_segundos'), maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 34, height: 1, color: cor))))),
        ],
      ]),
    );
  }
}

/// O instante da cena, para desenhar o golpe.
class _Cena {
  const _Cena({required this.w, required this.h, required this.piso, required this.t, required this.tf, required this.fim, required this.bate, required this.fase, required this.vivo});
  final double w, h, piso, t, tf, bate, fase;
  final bool? fim;
  final bool vivo;
}

/// Mostra da esquerda para a direita.
class _Aparece extends CustomClipper<Rect> {
  const _Aparece(this.k);
  final double k;
  @override
  Rect getClip(Size s) => Rect.fromLTWH(0, -20, s.width * k, s.height + 40);
  @override
  bool shouldReclip(_Aparece o) => o.k != k;
}

/// Abre o golpe em tela cheia, como o adversário vê, com o avatar do jogador. Fecha sozinho no fim ou no X.
Future<void> verGolpe(BuildContext context, {required String golpe, required String nome, Map? personagem}) => showGeneralDialog<void>(
      context: context,
      barrierColor: const Color(0xFF060C1C),
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
      pageBuilder: (_, __, ___) => _PreviaGolpe(golpe: golpe, nome: nome, avatar: 'pg:${jsonEncode(personagemDe(personagem))}'),
    );

class _PreviaGolpe extends StatefulWidget {
  const _PreviaGolpe({required this.golpe, required this.nome, required this.avatar});
  final String golpe, nome, avatar;
  @override
  State<_PreviaGolpe> createState() => _PreviaGolpeState();
}

class _PreviaGolpeState extends State<_PreviaGolpe> {
  bool? _fim;
  late final Timer _a = Timer(const Duration(milliseconds: 6200), () => setState(() => _fim = true));
  Timer? _b;

  @override
  void initState() {
    super.initState();
    _a;
    _b = Timer(const Duration(milliseconds: 6200) + duracaoFimGolpe, () => Navigator.of(context).maybePop());
  }

  @override
  void dispose() {
    _a.cancel();
    _b?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Stack(children: [
            Positioned.fill(child: GolpeEspecial(golpe: widget.golpe, previa: true, nome: widget.nome, compra: true, nivel: 3, bonus: 12, avatar: widget.avatar, jogador: 'Você', decorridoMs: 0, restanteMs: 7000, fim: _fim)),
            Positioned(right: 6, top: 6, child: IconButton(key: const Key('previa_fechar'), tooltip: tr('Fechar'), onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded, size: 30, color: Colors.white))),
          ]),
        ),
      );
}

/// A energia desenhada por código: clarão e raios que crescem com o nível do setup (3+ solta relâmpagos, 5 vira fogo dourado).
class _Energia extends CustomPainter {
  _Energia({required this.t, required this.mao, required this.corpo, required this.esc, required this.nivel, required this.carga, required this.bate, required this.vivo, required this.frente, required this.solta, required this.cores});
  final (Color, Color, Color) cores;
  final double t, esc, carga, bate;
  final Offset mao, corpo;
  final int nivel;
  final bool vivo, frente, solta;

  static final _g = List.generate(46, (i) {
    final r = Random(i * 31 + 7);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextDouble());
  });

  void _luz(Canvas c, Offset o, double r, Color cor, double a) {
    if (r <= 0 || a <= 0) return;
    final q = Rect.fromCircle(center: o, radius: r);
    c.drawCircle(o, r, Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [cor.withValues(alpha: a.clamp(0, 1)), cor.withValues(alpha: a.clamp(0, 1) * .35), cor.withValues(alpha: 0)], stops: const [0, .4, 1]).createShader(q));
  }

  void _raio(Canvas c, Offset a, Offset b, Random r, Color cor, double e) {
    final d = b - a, n = Offset(-d.dy, d.dx) / max(1, d.distance), p = Path()..moveTo(a.dx, a.dy);
    for (var i = 1; i < 7; i++) {
      final q = a + d * (i / 7) + n * ((r.nextDouble() - .5) * d.distance * .26);
      p.lineTo(q.dx, q.dy);
    }
    p.lineTo(b.dx, b.dy);
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = e * 3.6..color = cor.withValues(alpha: .28)..blendMode = BlendMode.plus);
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = e..color = Color.lerp(cor, Colors.white, .75)!);
  }

  @override
  void paint(Canvas c, Size z) {
    final (ouro, azul, fogo) = cores;
    final u = esc / .5, forte = nivel / 5;
    if (!frente) {
      _luz(c, corpo, (230 + 110 * forte) * u * (1 + .08 * bate), nivel >= 5 ? fogo : ouro, carga * (.28 + .3 * forte + .18 * bate));
      if (nivel >= 5) {
        // fogo dourado subindo em volta do corpo
        for (final (i, g) in _g.indexed) {
          final f = vivo ? (t * (.55 + .5 * g.$3) + g.$2) % 1.0 : g.$2, x = (g.$1 - .5) * 300 * u * (1 - .55 * f);
          _luz(c, corpo + Offset(x + sin((f + g.$4) * 9) * 9 * u, (250 - 520 * f) * u), (44 + 34 * g.$4) * u * (1 - f * .75), Color.lerp(Color.lerp(ouro, Colors.white, .15), fogo, (f + i % 3 * .12).clamp(0, 1))!, carga * .5 * sin(min(1, f * 1.25) * pi));
        }
      }
      if (vivo && nivel >= 3 && carga > .35) {
        final r = Random((t * 11).floor() * 53 + nivel); // relâmpagos saindo de trás do corpo
        for (var i = 0; i < nivel - 1; i++) {
          final a = r.nextDouble() * 2 * pi, d = Offset(cos(a), sin(a));
          _raio(c, corpo + d * 60 * u, corpo + d * (230 + 130 * r.nextDouble()) * u, r, nivel >= 5 ? ouro : azul, (2 + forte) * u);
        }
      }
      return;
    }
    _luz(c, mao, (solta ? 150 : 40 + 80 * carga) * u * (1 + .16 * bate + (vivo ? .05 * sin(t * 26) : 0)), solta || t > _carrega ? ouro : azul, carga * (.55 + .2 * bate));
    if (!vivo) return;
    // faíscas: entram na mão enquanto carrega e espera; saem dela no golpe
    for (final (i, g) in _g.indexed) {
      if (i >= 14 + nivel * 6) break;
      final f = (t * (.7 + g.$3 * .7) + g.$2) % 1.0, dist = (solta ? f : 1 - f) * (120 + 170 * g.$4) * u, a = g.$1 * 2 * pi;
      final o = mao + Offset(cos(a), sin(a)) * dist, m = Offset(cos(a), sin(a)) * (5 + 9 * g.$3) * u;
      c.drawLine(o, o + m, Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (1.4 + 1.6 * g.$4) * u
        ..color = (i % 4 == 0 ? azul : Color.lerp(ouro, Colors.white, .4)!).withValues(alpha: carga * sin(f * pi)));
    }
    if (nivel >= 3 && carga > .35) {
      // relâmpagos da mão para a frente (nunca por cima do rosto)
      final r = Random((t * 13).floor() * 97 + nivel);
      for (var i = 0; i < nivel - 1; i++) {
        final a = pi * (.62 + .8 * r.nextDouble());
        _raio(c, mao, mao + Offset(cos(a), sin(a)) * (110 + 130 * r.nextDouble()) * u, r, nivel >= 5 ? ouro : azul, (1.6 + forte) * u);
      }
    }
    if (solta) {
      // o jato que sai das mãos e atravessa a tela para a esquerda
      final alt = (46 + 26 * forte) * u * (1 + .12 * sin(t * 44)), fim = Offset(-40, mao.dy + 34 * u);
      for (final (k, cor, a) in [(1.0, nivel >= 5 ? fogo : ouro, .5), (.6, const Color(0xFFFFDF80), .75), (.26, Colors.white, .95)]) {
        final p = Path()
          ..moveTo(mao.dx, mao.dy - alt * .35 * k)
          ..lineTo(fim.dx, fim.dy - alt * 1.7 * k)
          ..lineTo(fim.dx, fim.dy + alt * 1.7 * k)
          ..lineTo(mao.dx, mao.dy + alt * .35 * k)
          ..close();
        c.drawPath(p, Paint()
          ..blendMode = BlendMode.plus
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, (14 * k + 2) * u)
          ..color = cor.withValues(alpha: a));
      }
    }
  }

  @override
  bool shouldRepaint(_Energia o) => o.t != t;
}
