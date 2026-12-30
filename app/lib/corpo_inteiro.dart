import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import 'personagem/personagem.dart';
import 'uniforme.dart';

part 'corpo_quadros.dart';

/// Uma folha de quadros do corpo (8 por linha, 12 por segundo). As medidas do rosto, dos pés e do chão são em larguras do quadro.
class _Folha {
  const _Folha(this.arte, this.larg, this.alt, this.n, this.pes, this.chao, this.rosto);
  final String arte;
  final int larg, alt, n;
  final double pes, chao;
  final List<double> rosto;
}

/// O que o corpo faz. [medida] = largura do quadro em pontos da arte original (o tamanho do corpo é o mesmo nas duas folhas).
enum Movimento {
  festa(_festa, 516, {'boca': 'variant30', 'olhos': 'variant19'}),
  triste(_triste, 668, {'boca': 'variant09', 'olhos': 'variant15', 'sobrancelhas': 'variant10'}),
  pronto(_festa, 516, {'boca': 'variant23', 'olhos': 'variant12'});

  const Movimento(this._folha, this.medida, this._expressao);
  final _Folha _folha;
  final double medida;
  final Map<String, String> _expressao;

  int _quadro(double s) {
    final q = max(0, (s * 12).floor()), n = _folha.n;
    int vaiVolta(int k, int t) => (k %= 2 * t - 2) < t ? k : 2 * t - 2 - k;
    return switch (this) {
      festa => q % n,
      triste => q < n ? q : n - 1 - vaiVolta(q - n, 20), // baixa os braços uma vez e fica respirando
      pronto => vaiVolta(q, 13),
    };
  }

  /// O quadro que representa o movimento parado (animações desligadas no aparelho).
  int get _parado => switch (this) { festa => 21, triste => _folha.n - 1, pronto => 4 };
}

/// O rosto do avatar com a expressão do momento.
Widget _rostoCorpo(Object? avatar, Map<String, String> expressao, {bool coroado = false}) {
  Map? cfg;
  if (avatar is String && avatar.startsWith('pg:')) {
    try {
      cfg = jsonDecode(avatar.substring(3)) as Map;
    } catch (_) {}
  }
  final eu = {...personagemDe(cfg), ...expressao};
  if (coroado && eu['chapeu']!.startsWith('liga_')) eu['chapeu'] = 'nenhum'; // os louros do trono não cabem por cima da peça da liga
  if (avatar == 'sombra') return const RostoSombra(busto: false);
  return RepaintBoundary(child: LayoutBuilder(builder: (_, c) => PersonagemFigura(cfg: eu, tamanho: c.maxWidth)));
}

/// O corpo parado com os dois braços erguidos, segurando algo acima da cabeça. Ocupa a caixa toda (560 x 833).
class CorpoErguido extends StatelessWidget {
  const CorpoErguido({super.key, required this.avatar});
  final Object? avatar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, z) {
        final w = z.maxWidth, k = w / 560, ela = corpoEla('liga/corpo_ergue', avatar), rosto = ela?.rosto ?? const Offset(279.8, 92.4), lado = (ela?.raio ?? 116.5) * k / .2896;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(left: rosto.dx * k - .477 * lado, top: rosto.dy * k - .508 * lado, width: lado, height: lado, child: _rostoCorpo(avatar, Movimento.festa._expressao)),
          camadaCorpo('liga/corpo_ergue', avatar, const Rect.fromLTWH(0, 0, 560, 833), k),
        ]);
      });
}

/// Uma pose da Dança do Trader: tamanho da arte, centro e raio do rosto, inclinação da cabeça e o meio dos pés no chão.
class PoseDanca {
  const PoseDanca(this.larg, this.alt, this.rosto, this.giro, this.pes);
  final double larg, alt, giro;
  final Offset rosto, pes;
  static const raio = 138.2;
}

const posesDanca = [
  PoseDanca(645, 664, Offset(330, -56.5), -.09, Offset(387, 652)), // aponta para baixo, à esquerda
  PoseDanca(547, 922, Offset(195.5, 150), .05, Offset(235.5, 910)), // aponta para o alto
  PoseDanca(645, 663, Offset(314.5, -57), .09, Offset(257, 651)), // aponta para baixo, à direita
  PoseDanca(344, 685, Offset(184, -93.5), 0, Offset(184.5, 673)), // braços cruzados
];

/// Quanto o que está na cabeça de [avatar] sobe acima do meio do rosto, em pontos da pose da dança: quem usa peça alta encolhe um pouco para caber.
double alturaDaCabeca(Object? avatar) =>
    const {'liga_baleia': 385.0, 'liga_espada': 363.0, 'liga_orca': 332.0, 'liga_tubarao': 312.0, 'liga_atum': 280.0, 'liga_sardinha': 270.0}[configDoAvatar(avatar)['chapeu']] ?? 220;

/// O personagem na pose [n] da dança, com o rosto do avatar. Ocupa a caixa da arte da pose (a cabeça pode passar por cima).
/// [caraDele]: com os olhos e a boca que a pessoa escolheu, e não com a expressão da pose (no editor).
class CorpoDanca extends StatelessWidget {
  const CorpoDanca(this.n, {super.key, required this.avatar, this.caraDele = false});
  final bool caraDele;
  final int n;
  final Object? avatar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, z) {
        final p = posesDanca[n], arte = 'resultado/danca${n + 1}', ela = corpoEla(arte, avatar), rosto = ela?.rosto ?? p.rosto, k = z.maxWidth / p.larg, lado = (ela?.raio ?? PoseDanca.raio) * k / .2896;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: rosto.dx * k - .477 * lado,
            top: rosto.dy * k - .508 * lado,
            width: lado,
            height: lado,
            child: Transform.rotate(angle: p.giro, alignment: const Alignment(-.046, .016), child: _rostoCorpo(avatar, caraDele ? const {} : n == 3 ? const {'boca': 'variant22', 'olhos': 'variant22'} : Movimento.festa._expressao)),
          ),
          camadaCorpo(arte, avatar, Rect.fromLTWH(0, 0, p.larg, p.alt), k),
        ]);
      });
}

/// O personagem sentado no Trono de Ouro (só ele: o trono é [arteTrono], desenhado por baixo no mesmo quadro). [n]: 0 = postura de rei, 1 = pernas
/// cruzadas. Ocupa um quadro quadrado de 1024 pontos da arte; [coroa] são os louros de ouro, de 0 (não chegaram) a 1 (na cabeça).
class CorpoTrono extends StatelessWidget {
  const CorpoTrono(this.n, {super.key, required this.avatar, this.coroa = 1, this.balanco = 0});
  final int n;
  final Object? avatar;
  final double coroa, balanco;

  static const raio = 88.0;
  static const rostos = [Offset(511.5, 328), Offset(482.5, 328)];
  static const arteTrono = Rect.fromLTRB(221, 42, 803, 953);
  static const _corpos = [Rect.fromLTRB(225, 379, 799, 988), Rect.fromLTRB(286, 372, 795, 992)];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, z) {
        final arte = 'resultado/trono_corpo${n + 1}', k = z.maxWidth / 1024, r = corpoEla(arte, avatar)?.rosto ?? rostos[n], lado = raio * k / .2896;
        const larg = raio * 2.3, alt = larg * 145 / 460;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: r.dx * k - .477 * lado,
            top: r.dy * k - .508 * lado,
            width: lado,
            height: lado,
            child: Transform.rotate(
                angle: balanco, alignment: const Alignment(-.046, .5), child: _rostoCorpo(avatar, n == 0 ? Movimento.festa._expressao : const {'boca': 'variant02', 'olhos': 'variant04'}, coroado: true)),
          ),
          camadaCorpo(arte, avatar, _corpos[n], k),
          if (coroa > 0)
            Positioned(
              left: (r.dx - larg / 2) * k,
              top: (r.dy - raio * .42 - alt - 330 * (1 - coroa)) * k,
              width: larg * k,
              height: alt * k,
              child: Opacity(
                opacity: (coroa * 4).clamp(0.0, 1.0),
                child: Transform.rotate(angle: balanco, alignment: const Alignment(0, 3), child: Image.asset('assets/resultado/louros.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              ),
            ),
        ]);
      });
}

/// O personagem de CORPO INTEIRO com o rosto do avatar do jogador. [escala] = pontos de tela por ponto da arte; os pés ficam em [pes].
class CorpoInteiro extends StatefulWidget {
  const CorpoInteiro({super.key, required this.movimento, required this.avatar, required this.tempo, required this.escala, this.parado = false});
  final Movimento movimento;

  /// Imagem do avatar como o servidor manda ("pg:{...}"); sem ela, o rosto padrão.
  final Object? avatar;

  /// Segundos desde que a cena começou.
  final ValueListenable<double> tempo;
  final double escala;
  final bool parado;

  /// A arte do movimento, já com o uniforme da pessoa (para carregar antes de a cena começar).
  static ImageProvider arte(Movimento m, Object? avatar) => arteCorpo('resultado/${m._folha.arte}', avatar);

  static Size tamanho(Movimento m, double escala) => Size(m.medida * escala, m.medida * escala * m._folha.alt / m._folha.larg);

  /// Onde ficam os pés (meio dos tênis, chão) dentro do tamanho.
  static Offset pes(Movimento m, double escala) => Offset(m._folha.pes, m._folha.chao) * (m.medida * escala);

  @override
  State<CorpoInteiro> createState() => _CorpoInteiroState();
}

class _CorpoInteiroState extends State<CorpoInteiro> {
  ImageStream? _st;
  late final ImageStreamListener _ouve = ImageStreamListener((i, _) {
    if (mounted) setState(() => _img = i.image);
  }, onError: (_, __) {});
  ui.Image? _img;
  late Widget _rosto = _monta();

  Widget _monta() => _rostoCorpo(widget.avatar, widget.movimento._expressao);

  void _busca() {
    _st?.removeListener(_ouve);
    _st = arteCorpo('resultado/${widget.movimento._folha.arte}', widget.avatar).resolve(createLocalImageConfiguration(context))..addListener(_ouve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_st == null) _busca();
  }

  @override
  void didUpdateWidget(CorpoInteiro v) {
    super.didUpdateWidget(v);
    if (v.movimento != widget.movimento || v.avatar != widget.avatar) _busca();
    if (v.movimento != widget.movimento || v.avatar != widget.avatar) _rosto = _monta();
  }

  @override
  void dispose() {
    _st?.removeListener(_ouve);
    super.dispose();
  }

  Widget _dela(Movimento m, double s, double k, Widget rosto) {
    final f = folhasEla['resultado/${m._folha.arte}']!, j = _jeitoDela(m, widget.parado ? const {Movimento.festa: .675, Movimento.triste: 1.5}[m] ?? 0 : s), lado = f.raio * k / .2896;
    final r = f.rostos[j.quadro] + j.tronco - Offset(0, j.pulo) + (m == Movimento.triste ? Offset(0, j.tronco.dy * .4) : Offset.zero);
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: r.dx * k - .477 * lado,
        top: r.dy * k - .508 * lado,
        width: lado,
        height: lado,
        child: Opacity(opacity: _img == null ? 0 : 1, child: Transform.rotate(angle: j.giro, alignment: const Alignment(-.046, .4), child: rosto)),
      ),
      Positioned.fill(child: CustomPaint(painter: _PintorDela(_img, f, j, k))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.movimento, f = m._folha, z = CorpoInteiro.tamanho(m, widget.escala), w = z.width;
    return SizedBox(
      width: z.width,
      height: z.height,
      child: ValueListenableBuilder<double>(
        valueListenable: widget.tempo,
        child: _rosto,
        builder: (_, s, rosto) {
          if (ehEla(widget.avatar)) return _dela(m, s, w / m.medida, rosto!);
          final q = widget.parado ? m._parado : m._quadro(s), r = f.rosto, lado = r[q * 4 + 2] / .2896 * w;
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: r[q * 4] * w - .477 * lado,
              top: r[q * 4 + 1] * w - .508 * lado,
              width: lado,
              height: lado,
              // a cabeça espera o corpo: a roupa colorida leva um instante para ficar pronta
              child: Opacity(opacity: _img == null ? 0 : 1, child: Transform.rotate(angle: -r[q * 4 + 3] * pi / 180, alignment: const Alignment(-.046, .016), child: rosto)),
            ),
            Positioned.fill(child: CustomPaint(painter: _PintorQuadro(_img, f, q))),
          ]);
        },
      ),
    );
  }
}

/// O jeito do corpo feminino num instante: o quadro da folha, quanto o tronco andou a partir da cintura (em pontos da arte), o giro da cabeça e a altura do pulo.
typedef _Jeito = ({int quadro, Offset tronco, double giro, double pulo});

_Jeito _jeitoDela(Movimento m, double s) {
  switch (m) {
    case Movimento.pronto: // balança na guarda
      final a = s * 2 * pi / 1.15;
      return (quadro: 0, tronco: Offset(5 * sin(a / 2), 7 - 7 * cos(a)), giro: .02 * sin(a / 2), pulo: 0);
    case Movimento.triste: // murcha uma vez e fica respirando
      final cai = Curves.easeInOut.transform(((s - .25) / .8).clamp(0.0, 1.0));
      return (quadro: 0, tronco: Offset(-7 * cai, 20 * cai + 3.5 * cai * sin(s * 1.9)), giro: -.17 * cai + .015 * cai * sin(s * 1.9), pulo: 0);
    case Movimento.festa: // duas batidas na guarda, duas com o braço no alto; troca de pose sempre no agachar
      const batida = .45;
      final b = s / batida, n = b.floor() % 4, f = b - b.floor(), alto = n == 1 || n == 2, lado = b.floor().isEven ? 1.0 : -1.0, sobe = sin(pi * f);
      return (quadro: alto ? 1 : 0, tronco: Offset(9 * lado * sobe, 20 * pow(1 - sobe, 3).toDouble()), giro: .05 * lado * sobe, pulo: (alto ? 34 : 9) * sobe);
  }
}

class _PintorQuadro extends CustomPainter {
  const _PintorQuadro(this.img, this.f, this.q);
  final ui.Image? img;
  final _Folha f;
  final int q;

  @override
  void paint(Canvas c, Size z) {
    if (img == null) return;
    c.drawImageRect(img!, Rect.fromLTWH((q % 8) * f.larg + .5, (q ~/ 8) * f.alt + .5, f.larg - 1, f.alt - 1), Offset.zero & z, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_PintorQuadro o) => o.img != img || o.q != q || o.f != f;
}

/// O corpo feminino em três faixas: o tronco anda inteiro, as pernas esticam e inclinam junto, e os tênis ficam no chão.
class _PintorDela extends CustomPainter {
  const _PintorDela(this.img, this.f, this.j, this.k);
  final ui.Image? img;
  final FolhaEla f;
  final _Jeito j;
  final double k;

  @override
  void paint(Canvas c, Size z) {
    if (img == null) return;
    final w = f.onde.width, h = f.onde.height, x0 = j.quadro * w, y1 = f.cintura, y2 = f.tornozelo, d = j.tronco, tinta = Paint()..filterQuality = FilterQuality.medium;
    void faixa(double de, double ate) => c.drawImageRect(img!, Rect.fromLTRB(x0 + .5, de, x0 + w - .5, ate), Rect.fromLTRB(.5, de, w - .5, ate), tinta);
    c.save();
    c.scale(k);
    c.translate(f.onde.left, f.onde.top - j.pulo);
    faixa(y2 - 1, h);
    // y2 fica parado e y1 vai para y1 + d
    final e = (y2 - y1 - d.dy) / (y2 - y1), i = -d.dx / (y2 - y1);
    c.save();
    c.transform(Float64List.fromList([1, 0, 0, 0, i, e, 0, 0, 0, 0, 1, 0, -i * y2, y2 - e * y2, 0, 1]));
    faixa(y1 - 1, y2);
    c.restore();
    c.translate(d.dx, d.dy);
    faixa(0, y1);
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorDela o) => o.img != img || o.j != j || o.k != k || o.f != f;
}
