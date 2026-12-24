import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../avisos_batalha.dart';
import '../efeitos_home.dart';
import '../personagem/personagem.dart';
import '../som.dart';

/// Uma pose do golpe em pixels da arte (assets/golpe): onde fica a bola do rosto, os pés e a energia nas mãos.
class _Pose {
  const _Pose(this.n, this.larg, this.alt, this.rosto, this.raio, this.pes, this.mao);
  final int n;
  final double larg, alt, raio;
  final Offset rosto, pes, mao;
}

const _poses = [
  _Pose(1, 598, 778, Offset(289.5, -95.5), 156.3, Offset(299, 766), Offset(107, 247)), // junta a energia
  _Pose(2, 704, 774, Offset(370.5, -95.5), 156.7, Offset(395, 761), Offset(167, 240)), // carregado
  _Pose(3, 845, 805, Offset(480.4, -76.5), 156.6, Offset(491.5, 790), Offset(200, 183)), // solta
  _Pose(4, 547, 869, Offset(326, -93.6), 153.8, Offset(263, 853), Offset(92, 270)), // a energia se apaga
];

/// O rosto do jogador com a expressão de cada pose (o resto do avatar não muda).
const _expressao = [
  {'sobrancelhas': 'variant02', 'boca': 'variant09'},
  {'sobrancelhas': 'variant02', 'boca': 'variant23'},
  {'sobrancelhas': 'variant02', 'boca': 'variant15'},
  {'sobrancelhas': 'variant10', 'boca': 'variant04', 'olhos': 'variant18'},
];

const _entra = 0.55, _carrega = 1.1, _solta = 2.3, _volta = 3.3; // segundos desde a ativação
const duracaoFimGolpe = Duration(milliseconds: 950);

/// O golpe especial: o que o ADVERSÁRIO vê enquanto quem ativou o setup decide. Entrada, carga e golpe nos primeiros segundos; depois a cena
/// continua viva, com o ritmo acelerando até a decisão. Só visual: o relógio e a decisão são do servidor.
class GolpeEspecial extends StatefulWidget {
  const GolpeEspecial({super.key, required this.nome, required this.compra, required this.nivel, required this.bonus, required this.avatar, required this.jogador, required this.decorridoMs, required this.restanteMs, this.combo = false, this.fim});
  final String nome, jogador;
  final bool compra, combo;
  final int nivel, decorridoMs, restanteMs;
  final double bonus;

  /// Imagem do avatar como o servidor manda ("pg:{...}").
  final Object? avatar;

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

  @override
  void initState() {
    super.initState();
    _base = widget.decorridoMs / 1000;
    _total = max(1, (widget.decorridoMs + widget.restanteMs) / 1000);
    _t.value = _base;
    _soltou = _base > _solta;
    if (!_soltou) Som.tocar('golpe_carga');
    Map? cfg;
    final a = widget.avatar;
    if (a is String && a.startsWith('pg:')) {
      try {
        cfg = jsonDecode(a.substring(3)) as Map;
      } catch (_) {}
    }
    final eu = personagemDe(cfg);
    _corpos = [for (final (i, p) in _poses.indexed) RepaintBoundary(child: _Corpo(p, {...eu, ..._expressao[i]}))];
    _tk = createTicker(_anda)..start();
  }

  void _anda(Duration d) {
    _agora = d;
    final t = _base + (d - _antes).inMicroseconds / 1e6;
    if (!_soltou && t >= _solta && _tFim == null) {
      _soltou = true;
      Som.tocar('golpe_solta');
      HapticFeedback.heavyImpact();
    }
    final resta = (_total - t).ceil();
    if (_tFim == null && resta <= 5 && resta > 0 && resta != _ultimoTique) {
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
        Som.tocar('golpe_solta');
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
    final p = _poses[pose];
    final recuo = pose == 2 ? w * .07 * (1 - (desdeGolpe / 1.4).clamp(0.0, 1.0) * .4) : 0.0;
    final chao = pes + Offset((1 - entra) * w * 1.1 + recuo, esperando && vivo ? sin(t * 3) * 1.6 : 0);
    final mao = chao + (p.mao - p.pes) * esc;
    final zoom = vivo ? 1 + .22 * (1 - Curves.easeOut.transform((t / .5).clamp(0.0, 1.0))) + .05 * clarao + .012 * bate : 1.0;
    final some = _tFim == null ? 1.0 : (1 - (tf - .72) / .22).clamp(0.0, 1.0);
    final nv = widget.nivel.clamp(1, 5);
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
                    Positioned.fill(child: CustomPaint(painter: _Energia(t: t, mao: mao, corpo: chao - Offset(0, 480 * esc), esc: esc, nivel: nv, carga: carga, bate: bate, vivo: vivo, frente: false, solta: false))),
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
                              child: Center(
                                child: LetraDeOuro('+${widget.bonus.round()}%', key: const Key('golpe_bonus'), tam: tamN, cores: _coresN[nv >= 5 ? 2 : nv >= 3 ? 1 : 0], contorno: const Color(0xFF2A1200), brilho: const [Color(0xFFFFB52E), Color(0xFF4FB4FF), Color(0xFFFF5A1F)][nv >= 5 ? 2 : nv >= 3 ? 1 : 0]),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (kn > 0 && fim != false)
                      Positioned(
                        left: w * .05,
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
                    for (var i = 0; i < _corpos.length; i++)
                      Positioned(
                        left: chao.dx - _poses[i].pes.dx * esc,
                        top: chao.dy - _poses[i].pes.dy * esc,
                        width: _poses[i].larg * esc,
                        height: _poses[i].alt * esc,
                        child: Opacity(opacity: i == pose ? 1 : 0, child: _corpos[i]),
                      ),
                    Positioned.fill(child: CustomPaint(painter: _Energia(t: t, mao: mao, corpo: chao - Offset(0, 480 * esc), esc: esc, nivel: nv, carga: carga, bate: bate, vivo: vivo, frente: true, solta: pose == 2))),
                  ]),
                ),
              ),
            ),
            if (clarao > 0) Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(backgroundBlendMode: BlendMode.plus, color: Color.lerp(const Color(0xFFFF9A2E), const Color(0xFFFFF6DC), clarao)!.withValues(alpha: clarao * clarao * (vivo ? 1 : .4))))),
            Positioned(left: 14, right: 14, top: h * .03, child: _titulo(w, h, ((t - .35) / .3).clamp(0.0, 1.0))),
            Positioned(left: w * .06, right: w * .06, bottom: h * .035, child: _rodape(w, max(0.0, _total - t), bate, fim)),
          ]),
        ),
      ),
    );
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
          Text(widget.combo ? 'COMBO DE ${widget.jogador}' : 'GOLPE DE ${widget.jogador}', maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: .6, color: Color(0xFFDCE7FF), shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
          const SizedBox(height: 2),
          SizedBox(height: min(46, h * .052), child: FittedBox(child: LetraDeOuro(widget.nome.toUpperCase(), tam: 38))),
          const SizedBox(height: 4),
          Container(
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
    final f = (resta / _total).clamp(0.0, 1.0), pouco = resta <= 5 && fim == null;
    final cor = fim == null ? (pouco ? const Color(0xFFFF5A5A) : const Color(0xFFFFC94A)) : (fim ? const Color(0xFF3BE08A) : const Color(0xFF9FB2D0));
    final texto = fim == null ? '${widget.jogador} está decidindo' : (fim ? 'ENTROU NA ${widget.compra ? 'COMPRA' : 'VENDA'}!' : 'DEIXOU PASSAR');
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
        if (fim == null) ...[
          const SizedBox(width: 14),
          SizedBox(width: 44, child: FittedBox(fit: BoxFit.scaleDown, child: Transform.scale(scale: 1 + .16 * bate, child: Text('${resta.ceil()}', key: const Key('golpe_segundos'), maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 34, height: 1, color: cor))))),
        ],
      ]),
    );
  }
}

/// O corpo da pose com o rosto do jogador por trás da gola.
class _Corpo extends StatelessWidget {
  const _Corpo(this.p, this.cfg);
  final _Pose p;
  final Map<String, String> cfg;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final k = bc.maxWidth / p.larg, lado = p.raio * 1.03 / .2896 * k;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(left: p.rosto.dx * k - .477 * lado, top: p.rosto.dy * k - .508 * lado, width: lado, height: lado, child: PersonagemFigura(cfg: cfg, tamanho: lado)),
          Positioned.fill(child: Image.asset('assets/golpe/pose${p.n}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true)),
        ]);
      });
}

/// A energia desenhada por código: clarão e raios que crescem com o nível do setup (3+ solta relâmpagos, 5 vira fogo dourado).
class _Energia extends CustomPainter {
  _Energia({required this.t, required this.mao, required this.corpo, required this.esc, required this.nivel, required this.carga, required this.bate, required this.vivo, required this.frente, required this.solta});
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
    const ouro = Color(0xFFFFC23E), azul = Color(0xFF5FC0FF), fogo = Color(0xFFFF7A1E);
    final u = esc / .5, forte = nivel / 5;
    if (!frente) {
      _luz(c, corpo, (230 + 110 * forte) * u * (1 + .08 * bate), nivel >= 5 ? fogo : ouro, carga * (.28 + .3 * forte + .18 * bate));
      if (nivel >= 5) {
        // fogo dourado subindo em volta do corpo
        for (final (i, g) in _g.indexed) {
          final f = vivo ? (t * (.55 + .5 * g.$3) + g.$2) % 1.0 : g.$2, x = (g.$1 - .5) * 300 * u * (1 - .55 * f);
          _luz(c, corpo + Offset(x + sin((f + g.$4) * 9) * 9 * u, (250 - 520 * f) * u), (44 + 34 * g.$4) * u * (1 - f * .75), Color.lerp(const Color(0xFFFFD84A), const Color(0xFFFF4A0C), (f + i % 3 * .12).clamp(0, 1))!, carga * .5 * sin(min(1, f * 1.25) * pi));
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
        ..color = (i % 4 == 0 ? azul : const Color(0xFFFFE08A)).withValues(alpha: carga * sin(f * pi)));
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
