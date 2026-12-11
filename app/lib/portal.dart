import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'perfil.dart' show imagemAvatar;

/// A arena flutuante com o touro dourado e a porta monumental (arte em 1145 x 1374, sem as folhas da porta: o vão mostra o
/// corredor verde que existe atrás dela). As folhas, a moldura de energia, a luz interna e as partículas são desenhadas à parte,
/// para poderem se mexer. A Home e a tela do portal usam a MESMA posição da arte, então a troca entre elas não dá salto.
class Arena {
  static const largura = 1145.0, altura = 1374.0;

  /// Vão da porta na arte: esquerda, topo, direita, base (as dobradiças ficam nas laterais).
  static const vao = Rect.fromLTRB(440, 527, 748, 882);

  /// Ponto de fuga do corredor (de onde os jogadores vêm).
  static const fuga = Offset(594, 742);

  /// Escala e posição da arte numa área [w] x [h]: largura inteira, com o topo logo abaixo da barrinha e do cartão do jogador.
  static ({double s, double x, double y}) posicao(double w, double h, double topo) {
    return (s: w / largura, x: 0, y: topo + 92);
  }
}

/// Fundo da arena: céu e chão esticados da própria arte (para telas mais compridas que ela) e a arte no lugar.
class ArenaFundo extends StatelessWidget {
  const ArenaFundo({super.key, required this.s, required this.y, required this.h});
  final double s, y, h;

  @override
  Widget build(BuildContext context) {
    final fim = y + Arena.altura * s;
    return Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: Color(0xFF0A2A8C)),
      if (y > 0) Positioned(left: 0, right: 0, top: 0, height: y + 2, child: Image.asset('assets/home/arena_ceu.webp', fit: BoxFit.fill)),
      if (fim < h) Positioned(left: 0, right: 0, top: fim - 2, bottom: 0, child: Image.asset('assets/home/arena_chao.webp', fit: BoxFit.fill)),
      Positioned(left: 0, right: 0, top: y, height: Arena.altura * s, child: Image.asset('assets/home/arena_fundo.webp', fit: BoxFit.fill)),
    ]);
  }
}

/// A porta: folhas (abrem em perspectiva, presas nas dobradiças), moldura que emite energia, luz que vaza pela fresta e partículas.
/// [abertura] 0 = fechada, 1 = aberta (folhas encostadas na parede). [energia] 0..1 = quanta luz verde.
class PortaArena extends StatelessWidget {
  const PortaArena({super.key, required this.s, required this.y, this.abertura = 0, this.energia = 0.25, this.tempo = 0, this.tremor = 0});
  final double s, y, abertura, energia, tempo, tremor;

  @override
  Widget build(BuildContext context) {
    final v = Arena.vao;
    final r = Rect.fromLTRB(v.left * s, y + v.top * s, v.right * s, y + v.bottom * s);
    final folha = r.width / 2;
    final ang = abertura * 1.95; // ~112°: a folha passa da dobradiça e encosta na parede, como na arte
    final dx = tremor == 0 ? 0.0 : math.sin(tempo * 90) * tremor * 2.2;
    final pulso = 0.5 + 0.5 * math.sin(tempo * 2 * math.pi * 0.8);
    return Stack(clipBehavior: Clip.none, children: [
      // luz do corredor (por trás das folhas): cresce com a energia
      Positioned.fromRect(
        rect: r.inflate(r.width * 0.35),
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(colors: [
                const Color(0xFF6BFF9E).withValues(alpha: (0.10 + 0.55 * energia) * (0.75 + 0.25 * pulso)),
                const Color(0x0039FF7A),
              ]),
            ),
          ),
        ),
      ),
      // folhas (por cima do corredor), com o tremor de energia. Cada folha gira na sua dobradiça: até 90° ela encolhe em
      // perspectiva; depois passa para fora e encosta na parede (a borda solta fica maior, mais perto de quem olha)
      Positioned(left: r.left + dx, top: r.top, width: folha, height: r.height, child: Transform(alignment: Alignment.centerLeft, transform: _giro(ang, 1), child: const CustomPaint(painter: _Folha(esquerda: true)))),
      Positioned(left: r.left + folha + dx, top: r.top, width: folha, height: r.height, child: Transform(alignment: Alignment.centerRight, transform: _giro(ang, -1), child: const CustomPaint(painter: _Folha(esquerda: false)))),
      // luz que vaza pela fresta do meio (só com a porta quase fechada)
      if (abertura < 0.25)
        Positioned(
          left: r.center.dx - 3 + dx,
          top: r.top + 4,
          width: 6,
          height: r.height - 8,
          child: IgnorePointer(
            child: Opacity(
              opacity: ((0.35 + 0.65 * energia) * (0.7 + 0.3 * pulso) * (1 - abertura * 4)).clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFB8FFD2),
                  boxShadow: [BoxShadow(color: const Color(0xFF39FF7A), blurRadius: 8 + 18 * energia, spreadRadius: 1 + 4 * energia)],
                ),
              ),
            ),
          ),
        ),
      // moldura emitindo energia (só o contorno brilha: o meio fica livre para as folhas)
      Positioned.fromRect(
        rect: r.inflate(14),
        child: IgnorePointer(child: CustomPaint(painter: _Moldura(forca: energia * (0.7 + 0.3 * pulso)))),
      ),
      // partículas subindo em volta da porta
      Positioned.fromRect(
        rect: r.inflate(r.width * 0.3),
        child: IgnorePointer(child: CustomPaint(painter: _Particulas(tempo: tempo, forca: energia))),
      ),
    ]);
  }
}

/// Giro da folha na dobradiça (origem na dobradiça): a largura vira cos(ângulo) (negativa depois de 90°: a folha passa para
/// fora) e a borda solta cresce com o seno, dando a perspectiva de quem abre na direção de quem olha.
Matrix4 _giro(double ang, double lado) {
  final m = Matrix4.identity();
  m.setEntry(0, 0, math.cos(ang));
  m.setEntry(3, 0, -0.0016 * math.sin(ang) * lado);
  return m;
}

/// Contorno de energia verde em volta do vão.
class _Moldura extends CustomPainter {
  _Moldura({required this.forca});
  final double forca;

  @override
  void paint(Canvas c, Size s) {
    final r = (Offset.zero & s).deflate(14);
    c.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 + 8 * forca
          ..color = const Color(0xFF39FF7A).withValues(alpha: 0.2 + 0.6 * forca)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + 8 * forca));
    c.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 + 1.5 * forca
          ..color = const Color(0xFFB8FFD2).withValues(alpha: 0.25 + 0.7 * forca));
  }

  @override
  bool shouldRepaint(covariant _Moldura old) => old.forca != forca;
}

/// Uma folha da porta: madeira azul-escura com placas, moldura dourada e a faixa de neon verde (como na arte).
class _Folha extends CustomPainter {
  const _Folha({required this.esquerda});
  final bool esquerda;

  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.drawRect(r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C35A8), Color(0xFF0E2185), Color(0xFF081562)]).createShader(r));
    // tábuas
    final tabua = Paint()
      ..color = const Color(0x55060C2A)
      ..strokeWidth = 1.2;
    for (var i = 1; i < 4; i++) {
      final x = s.width * i / 4;
      c.drawLine(Offset(x, s.height * 0.06), Offset(x, s.height * 0.94), tabua);
    }
    // moldura dourada
    final ouro = Paint()
      ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFD36B), Color(0xFFE08A12), Color(0xFFB5600A)]).createShader(r)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.07;
    c.drawRect(r.deflate(s.width * 0.035), ouro);
    // dobradiças / ferragens
    final ferr = Paint()..color = const Color(0xFFE9A52A);
    final xd = esquerda ? 0.0 : s.width - s.width * 0.22;
    for (final f in [0.2, 0.78]) {
      c.drawRect(Rect.fromLTWH(xd, s.height * f, s.width * 0.22, s.height * 0.045), ferr);
    }
    // faixa de neon verde
    final xn = esquerda ? s.width * 0.72 : s.width * 0.22;
    final neon = Rect.fromLTWH(xn, s.height * 0.3, s.width * 0.07, s.height * 0.26);
    c.drawRect(neon.inflate(3), Paint()..color = const Color(0x8839FF7A)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.drawRect(neon, Paint()..color = const Color(0xFFB8FFC8));
    // sombra da dobradiça (dá volume)
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: esquerda ? Alignment.centerLeft : Alignment.centerRight,
            end: esquerda ? Alignment.centerRight : Alignment.centerLeft,
            colors: const [Color(0x00000000), Color(0x00000000), Color(0x55000000)],
            stops: const [0, 0.7, 1],
          ).createShader(r));
  }

  @override
  bool shouldRepaint(covariant _Folha old) => old.esquerda != esquerda;
}

/// Partículas de luz subindo em volta da porta (posições fixas por índice; só o tempo anda).
class _Particulas extends CustomPainter {
  _Particulas({required this.tempo, required this.forca});
  final double tempo, forca;

  @override
  void paint(Canvas c, Size s) {
    if (forca <= 0.05) return;
    final n = (10 + 26 * forca).round();
    final p = Paint();
    for (var i = 0; i < n; i++) {
      final a = (i * 0.618034) % 1.0, b = (i * 0.414214) % 1.0;
      final vel = 0.12 + 0.18 * b;
      final fase = (tempo * vel + a) % 1.0;
      final x = s.width * (0.08 + 0.84 * ((a + 0.37 * b) % 1.0)) + math.sin((tempo + i) * 2) * 5;
      final y = s.height * (1 - fase);
      final alpha = (math.sin(fase * math.pi) * (0.35 + 0.65 * forca)).clamp(0.0, 1.0);
      final raio = 1.2 + 2.2 * b;
      p
        ..color = const Color(0xFF9DFFBF).withValues(alpha: alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, raio);
      c.drawCircle(Offset(x, y), raio, p);
    }
  }

  @override
  bool shouldRepaint(covariant _Particulas old) => old.tempo != tempo || old.forca != forca;
}

/// Uma só busca por vez (tocar duas vezes no botão não abre duas filas).
bool _portalAberto = false;

/// Toca em BATALHAR: a interface some suavemente, fica só a arena e a busca começa na hora. A porta fica fechada, pulsando,
/// enquanto o servidor procura; quando ele CONFIRMA o adversário, a porta abre e os dois jogadores atravessam o portal.
Future<void> abrirPortal(BuildContext context, {required Api api, required String rota, required Future<Map<String, dynamic>> Function() entrar, required String Function(String id) confronto, required Route<void> Function(String id) abrir}) async {
  if (_portalAberto) return;
  _portalAberto = true;
  try {
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 450),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => PortalBatalhaTela(api: api, rota: rota, entrar: entrar, confronto: confronto, abrir: abrir),
      transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: filho),
    ));
  } finally {
    _portalAberto = false;
  }
}

/// Tela da arena durante a busca e a entrada na batalha. Usa a fila do multiplayer que já existe (entrar, consultar a cada 2 s,
/// sair ao cancelar) e os dados reais do confronto (nome e foto dos dois). Nada é inventado: sem confronto, a partida abre direto.
class PortalBatalhaTela extends StatefulWidget {
  const PortalBatalhaTela({super.key, required this.api, required this.rota, required this.entrar, required this.confronto, required this.abrir});
  final Api api;
  final String rota;
  final Future<Map<String, dynamic>> Function() entrar;
  final String Function(String id) confronto;
  final Route<void> Function(String id) abrir;

  @override
  State<PortalBatalhaTela> createState() => _PortalBatalhaTelaState();
}

class _PortalBatalhaTelaState extends State<PortalBatalhaTela> with TickerProviderStateMixin {
  /// Relógio contínuo (pulso, partículas): repete a cada 10 s; o valor vira segundos.
  late final AnimationController _relogio = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  /// A entrada: começa só quando o adversário é confirmado.
  late final AnimationController _entrada = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));

  Timer? _consulta;
  Timer? _cronometro;
  int _seg = 0;
  int _falhas = 0;
  bool _saiu = false; // já saiu da fila (partida achada ou cancelada): o dispose não precisa avisar o servidor
  bool _achou = false;
  String _msg = 'PROCURANDO ADVERSÁRIO';
  String? _erro;
  Map<String, dynamic>? _dados; // confronto real (você e o adversário)
  String? _salaId;

  @override
  void initState() {
    super.initState();
    _cronometro = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_achou) setState(() => _seg++);
    });
    _entrada.addStatusListener((st) {
      if (st == AnimationStatus.completed) _irParaPartida();
    });
    _entrarNaFila();
  }

  @override
  void dispose() {
    _consulta?.cancel();
    _cronometro?.cancel();
    _relogio.dispose();
    _entrada.dispose();
    if (!_saiu) widget.api.post('${widget.rota}/sair').catchError((_) => <String, dynamic>{});
    super.dispose();
  }

  Future<void> _entrarNaFila() async {
    try {
      final r = await widget.entrar();
      if (!mounted) return;
      if (r['estado'] == 'partida') {
        _achouPartida('${r['id']}');
      } else {
        _consulta = Timer.periodic(const Duration(seconds: 2), (_) => _consultar());
      }
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<void> _consultar() async {
    try {
      final r = await widget.api.get(widget.rota);
      if (!mounted || _achou) return;
      switch (r['estado']) {
        case 'partida':
          _achouPartida('${r['id']}');
        case 'sem_graficos':
          _consulta?.cancel();
          setState(() => _erro = '${r['mensagem'] ?? 'Os gráficos desta partida ainda estão sendo preparados. Tente de novo mais tarde.'}');
        case 'expirou':
        case 'fora':
          _consulta?.cancel();
          setState(() => _erro = 'Ninguém apareceu agora. Tente de novo em instantes.');
        default:
          setState(() => _msg = r['reservado'] == true ? 'ADVERSÁRIO ENCONTRADO' : 'PROCURANDO ADVERSÁRIO');
      }
      _falhas = 0;
    } catch (e) {
      if (++_falhas >= 3 && mounted) setState(() => _erro = 'Sem conexão com o servidor. Verifique a internet e tente de novo.');
    }
  }

  /// O servidor confirmou a partida: busca o confronto (nome e foto reais) e abre a porta.
  Future<void> _achouPartida(String id) async {
    if (_achou) return;
    _achou = true;
    _saiu = true;
    _salaId = id;
    _consulta?.cancel();
    HapticFeedback.heavyImpact();
    Map<String, dynamic>? c;
    try {
      c = await widget.api.get(widget.confronto(id)).timeout(const Duration(milliseconds: 2500)); // se demorar, a porta abre sem os retratos
    } catch (_) {}
    if (!mounted) return;
    final temAdv = ((c?['adversarios'] as List?) ?? const []).isNotEmpty;
    setState(() {
      _dados = temAdv ? c : null;
      _msg = 'ADVERSÁRIO ENCONTRADO';
    });
    if (MediaQuery.of(context).disableAnimations) {
      _entrada.value = 1; // animações desligadas no aparelho: segue direto
      return;
    }
    _entrada.forward();
  }

  bool _foi = false;

  void _irParaPartida() {
    if (_foi || !mounted || _salaId == null) return;
    _foi = true;
    final destino = widget.abrir(_salaId!);
    Navigator.of(context).pushReplacement(destino);
  }

  double _f(double a, double b, [Curve cv = Curves.linear]) => cv.transform(((_entrada.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: const Color(0xFF0A2A8C),
      body: LayoutBuilder(builder: (ctx, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final p = Arena.posicao(w, h, topo);
        return AnimatedBuilder(
          animation: Listenable.merge([_relogio, _entrada]),
          builder: (ctx, _) {
            final t = _relogio.value * 10;
            // linha do tempo da entrada (0..1 em 4,2 s):
            //  0,00–0,14 a luz cresce · 0,08–0,20 tremor · 0,18–0,40 as folhas abrem · 0,30–0,45 clarão no corredor
            //  0,36–0,68 os jogadores atravessam o corredor (crescendo) · 0,62–0,80 nomes e VS · 0,88–1,00 transição para a partida
            final luz = _achou ? 0.45 + 0.55 * _f(0, 0.14, Curves.easeIn) : 0.35 + 0.25 * (0.5 + 0.5 * math.sin(t * 2 * math.pi * 0.8));
            final tremor = _achou ? math.sin(_f(0.08, 0.20) * math.pi) : 0.0;
            final abre = _f(0.18, 0.40, Curves.easeInOutCubic);
            final clarao = math.sin(_f(0.30, 0.48) * math.pi);
            final fim = _f(0.88, 1.0, Curves.easeIn);
            return Stack(fit: StackFit.expand, children: [
              ArenaFundo(s: p.s, y: p.y, h: h),
              PortaArena(s: p.s, y: p.y, abertura: abre, energia: luz, tempo: t, tremor: tremor),
              // clarão verde que sai do corredor
              if (clarao > 0)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment((Arena.fuga.dx * p.s) / w * 2 - 1, (p.y + Arena.fuga.dy * p.s) / h * 2 - 1),
                        radius: 0.9,
                        colors: [const Color(0xFFB8FFD2).withValues(alpha: 0.75 * clarao), const Color(0x0039FF7A)],
                      ),
                    ),
                  ),
                ),
              if (_dados != null) ..._jogadores(w, h, p),
              // escurece para a partida
              if (fim > 0) IgnorePointer(child: ColoredBox(color: const Color(0xFF02081E).withValues(alpha: fim))),
              _textoBusca(h),
            ]);
          },
        );
      }),
    );
  }

  /// Os dois jogadores saindo do fundo do corredor: nascem pequenos no ponto de fuga e crescem enquanto se aproximam,
  /// cada um indo para o seu lado (você à esquerda, em azul; o adversário à direita, em vermelho).
  List<Widget> _jogadores(double w, double h, ({double s, double x, double y}) p) {
    final voce = (_dados!['voce'] as Map?) ?? const {};
    final adv = ((_dados!['adversarios'] as List?)?.whereType<Map>().firstOrNull) ?? const {};
    final vem = _f(0.36, 0.68, Curves.easeOutCubic);
    if (vem <= 0) return const [];
    final origem = Offset(Arena.fuga.dx * p.s, p.y + Arena.fuga.dy * p.s);
    final alvoY = p.y + Arena.vao.center.dy * p.s;
    final tam = w * 0.27;
    final nomes = _f(0.62, 0.80, Curves.easeOut);
    final vs = _f(0.64, 0.82, Curves.elasticOut);
    Widget lado(Map j, bool esquerda) {
      final alvo = Offset(esquerda ? w * 0.22 : w * 0.78, alvoY);
      // trajeto: primeiro avança pelo corredor (cresce no lugar), depois abre para o seu lado
      final avanca = Curves.easeOut.transform((vem / 0.55).clamp(0.0, 1.0));
      final lateral = Curves.easeInOut.transform(((vem - 0.35) / 0.65).clamp(0.0, 1.0));
      final pos = Offset(origem.dx + (alvo.dx - origem.dx) * lateral, origem.dy + (alvo.dy - origem.dy) * avanca);
      final escala = 0.08 + 0.92 * Curves.easeIn.transform(vem);
      final cor = esquerda ? const Color(0xFF3FB6FF) : const Color(0xFFFF4D63);
      final d = tam * escala;
      return Positioned(
        left: pos.dx - tam / 2,
        top: pos.dy - tam / 2,
        width: tam,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: tam,
            height: tam,
            child: Center(
              child: Opacity(
                opacity: (vem * 3).clamp(0.0, 1.0),
                child: Container(
                  width: d,
                  height: d,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0B1A47),
                    border: Border.all(color: cor, width: math.max(1.5, 4 * escala)),
                    boxShadow: [
                      BoxShadow(color: cor.withValues(alpha: 0.85), blurRadius: 22 * escala, spreadRadius: 2 * escala),
                      BoxShadow(color: const Color(0xAA000000), blurRadius: 10 * escala, offset: Offset(0, 6 * escala)),
                    ],
                  ),
                  child: ClipOval(child: imagemAvatar(j['avatar_img'])),
                ),
              ),
            ),
          ),
          Opacity(
            opacity: nomes,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${j['nome'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: cor, blurRadius: 10), const Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 3)])),
            ),
          ),
        ]),
      );
    }

    return [
      lado(voce, true),
      lado(adv, false),
      if (vs > 0)
        Positioned(
          left: w / 2 - 50,
          top: alvoY - 50,
          width: 100,
          height: 100,
          child: IgnorePointer(
            child: Transform.scale(
              scale: 0.3 + 0.7 * vs,
              child: Opacity(
                opacity: vs.clamp(0.0, 1.0),
                child: ShaderMask(
                  shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF0B0), Color(0xFFF2B84B), Color(0xFFB5720A)]).createShader(r),
                  child: const FittedBox(
                    child: Text('VS', style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white, shadows: [Shadow(color: Color(0xFF3FB6FF), blurRadius: 18, offset: Offset(-4, 0)), Shadow(color: Color(0xFFFF4D63), blurRadius: 18, offset: Offset(4, 0))])),
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  /// "PROCURANDO ADVERSÁRIO" discreto, o tempo e o cancelar (ou o erro, com tentar de novo).
  Widget _textoBusca(double h) {
    final some = _achou ? 1 - _f(0, 0.15) : 1.0;
    if (some <= 0) return const SizedBox.shrink();
    final seg = '${_seg ~/ 60}:${(_seg % 60).toString().padLeft(2, '0')}';
    return Positioned(
      left: 20,
      right: 20,
      bottom: 24 + MediaQuery.paddingOf(context).bottom,
      child: Opacity(
        opacity: some,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_erro != null) ...[
            Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _botao('VOLTAR', () => Navigator.of(context).maybePop()),
            ]),
          ] else ...[
            Text(_msg, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 2, color: Color(0xFFCFFFE0), shadows: [Shadow(color: Color(0xFF39FF7A), blurRadius: 12), Shadow(color: Colors.black, blurRadius: 3)])),
            const SizedBox(height: 4),
            Text(seg, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white70, fontFeatures: [FontFeature.tabularFigures()])),
            if (!_achou) ...[
              const SizedBox(height: 12),
              _botao('CANCELAR', () => Navigator.of(context).maybePop()),
            ],
          ],
        ]),
      ),
    );
  }

  Widget _botao(String t, VoidCallback f) => OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(180, 44), foregroundColor: Colors.white, backgroundColor: const Color(0x99061233), side: const BorderSide(color: Color(0xFF7DFFAE), width: 1.5)),
        onPressed: f,
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
      );
}
