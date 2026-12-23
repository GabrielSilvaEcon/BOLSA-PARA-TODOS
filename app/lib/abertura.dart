import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'cabecalho.dart';

/// Tela de abertura (arte do Gabriel). A barra mostra o carregamento DE VERDADE, para o jogador já entrar com tudo pronto:
///   1. imagens das telas principais (Home, cabeçalho e barra de baixo) ficam na memória;
///   2. com sessão aberta: acorda o servidor e já traz nível, moedas e ranking (o cabeçalho abre preenchido, sem "Nível —");
///   3. no fim, entra com um esmaecer suave. Sem internet ou servidor lento, entra mesmo assim depois de um tempo.
class AberturaTela extends StatefulWidget {
  const AberturaTela({super.key, required this.depois});

  /// A tela que vem depois (login ou o app).
  final Widget depois;

  @override
  State<AberturaTela> createState() => _AberturaTelaState();
}

const _imagens = [
  'assets/home/cidade_dia.webp', 'assets/home/urso_joinha.webp', 'assets/home/placa_desafio.webp', 'assets/home/btn_trade.webp',
  'assets/home/btn_ticker.webp', 'assets/home/touro_mercado.webp', 'assets/home/banner_urso.webp', 'assets/home/louro.webp',
  'assets/home/ic_moeda.webp', 'assets/home/ic_trofeu.webp', 'assets/home/ic_engrenagem.webp', 'assets/home/ic_grafico.webp',
  'assets/home/mascote_principal.webp', 'assets/cabecalho/coroa.webp', 'assets/cabecalho/mais.webp', 'assets/nav/inicio.webp',
  'assets/nav/jogos.webp', 'assets/nav/aprender.webp', 'assets/nav/ranking.webp', 'assets/nav/loja.webp',
  'assets/mascote.webp', 'assets/fundo_app.webp',
];

class _AberturaTelaState extends State<AberturaTela> with TickerProviderStateMixin {
  late final AnimationController _barra = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  late final AnimationController _vida = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat(reverse: true);
  double _alvo = 0;
  String _etapa = 'Carregando o jogo…';
  bool _pronto = false;
  bool _comecou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_comecou) {
      _comecou = true;
      _carregar();
    }
  }

  @override
  void dispose() {
    _barra.dispose();
    _vida.dispose();
    super.dispose();
  }

  void _avancar(double v, String etapa) {
    if (!mounted) return;
    setState(() => _etapa = etapa);
    _alvo = v;
    _barra.animateTo(v, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
  }

  Future<void> _carregar() async {
    final inicio = DateTime.now();
    await precacheImage(const AssetImage('assets/abertura.webp'), context);
    _avancar(0.08, 'Carregando o jogo…');

    // 1. imagens das telas principais
    var n = 0;
    await Future.wait(_imagens.map((a) async {
      try {
        await precacheImage(AssetImage(a), context);
      } catch (_) {}
      n++;
      _avancar(0.08 + 0.37 * n / _imagens.length, 'Preparando as telas…');
    }));

    // 2. servidor e perfil (só com sessão aberta)
    Session? sessao;
    try {
      sessao = Supabase.instance.client.auth.currentSession;
    } catch (_) {
      sessao = null; // Supabase não iniciado (prévia): só as imagens
    }
    if (sessao != null) {
      _avancar(0.5, 'Conectando ao servidor…');
      final api = Api(tokenAtual: () => Supabase.instance.client.auth.currentSession?.accessToken);
      final lento = Timer(const Duration(seconds: 6), () => _avancar(max(_alvo, 0.62), 'O servidor está acordando…'));
      try {
        euInicial = await api.get('/eu').timeout(const Duration(seconds: 40));
        _avancar(0.92, 'Carregando seu perfil…');
      } catch (_) {
        _avancar(0.92, 'Entrando…'); // sem servidor agora: o cabeçalho tenta de novo sozinho
      } finally {
        lento.cancel();
      }
    }

    // um mínimo de tempo para a arte aparecer (sem piscar) e o fim da barra
    final passou = DateTime.now().difference(inicio);
    if (passou < const Duration(milliseconds: 1300)) await Future.delayed(const Duration(milliseconds: 1300) - passou);
    _avancar(1, 'Pronto!');
    await Future.delayed(const Duration(milliseconds: 650));
    if (mounted) setState(() => _pronto = true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 700),
      switchInCurve: Curves.easeOut,
      child: _pronto ? widget.depois : _tela(),
    );
  }

  // Medidas da arte aprovada (1189 × 2576): a cena, a logo e o piso estão na imagem; a barra, a etapa e a porcentagem são do app.
  static const _aw = 1189.0, _ah = 2576.0;

  Widget _tela() {
    return Scaffold(
      key: const ValueKey('abertura'),
      backgroundColor: const Color(0xFF0C1124),
      body: LayoutBuilder(builder: (ctx, c) {
        // cobre a tela; em tela larga (tablet, celular curto) corta no máximo 6% em cima e embaixo, e as laterais somem no fundo desfocado
        final u = min(max(c.maxWidth / _aw, c.maxHeight / _ah), c.maxHeight * 1.12 / _ah);
        final w = _aw * u, h = _ah * u;
        final sobra = w < c.maxWidth - 0.5;
        const arte = Image(image: AssetImage('assets/abertura.webp'), fit: BoxFit.fill, gaplessPlayback: true, semanticLabel: 'TickerHunters');
        return Stack(
          fit: StackFit.expand,
          children: [
            if (sobra)
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28, tileMode: TileMode.clamp),
                child: const Opacity(opacity: 0.55, child: Image(image: AssetImage('assets/abertura.webp'), fit: BoxFit.cover, excludeFromSemantics: true)),
              ),
            OverflowBox(
              minWidth: w,
              maxWidth: w,
              minHeight: h,
              maxHeight: h,
              child: Stack(
                children: [
                  // a cena "respira": um zoom bem lento, e a explosão do centro pulsa
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _vida,
                      builder: (ctx, f) {
                        final v = Curves.easeInOut.transform(_vida.value), p = 0.5 + 0.5 * sin(_vida.value * 6 * pi);
                        return Transform.scale(
                          scale: 1 + 0.015 * v,
                          child: Stack(fit: StackFit.expand, children: [
                            f!,
                            Positioned(
                              left: (592 - 420) * u,
                              top: (1080 - 420) * u,
                              width: 840 * u,
                              height: 840 * u,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(colors: [const Color(0xFFFFE08A).withValues(alpha: 0.10 + 0.32 * p), const Color(0xFFE4B85C).withValues(alpha: 0.04 + 0.12 * p), const Color(0x00E4B85C)], stops: const [0, 0.35, 1]),
                                ),
                              ),
                            ),
                          ]),
                        );
                      },
                      child: sobra
                          ? ShaderMask(
                              blendMode: BlendMode.dstIn,
                              shaderCallback: (r) => const LinearGradient(colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)], stops: [0, 0.07, 0.93, 1]).createShader(r),
                              child: arte,
                            )
                          : arte,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 2070 * u,
                    height: 110 * u,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _Letra(_etapa, key: ValueKey(_etapa), tam: 67 * u, cor: const Color(0xFFFBE6AD)),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 238 * u,
                    top: 2186 * u,
                    width: 713 * u,
                    height: 93 * u,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_barra, _vida]),
                      builder: (ctx, _) => CustomPaint(key: const Key('abertura_barra'), painter: _BarraPainter(valor: _barra.value, vida: _vida.value)),
                    ),
                  ),
                  Positioned(
                    left: 968 * u,
                    top: 2182 * u,
                    height: 100 * u,
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _barra,
                        builder: (ctx, _) => _Letra('${(_barra.value * 100).round()}%', key: const Key('abertura_pct'), tam: 68 * u, cor: const Color(0xFFEDB54E)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// Letra gorda com contorno escuro, como na arte. O tamanho acompanha o desenho, não a fonte do sistema.
class _Letra extends StatelessWidget {
  const _Letra(this.texto, {super.key, required this.tam, required this.cor});
  final String texto;
  final double tam;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontFamily: 'Lilita', fontSize: tam, height: 1.1);
    return Stack(children: [
      ExcludeSemantics(
        child: Text(texto,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: base.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeJoin = StrokeJoin.round
                  ..strokeWidth = tam * 0.19
                  ..color = const Color(0xFF191933))),
      ),
      Text(texto, maxLines: 1, textScaler: TextScaler.noScaling, style: base.copyWith(color: cor)),
    ]);
  }
}

/// Barra da arte: cápsula de borda dourada, fundo azul-noite e enchimento verde com brilho em cima.
class _BarraPainter extends CustomPainter {
  _BarraPainter({required this.valor, required this.vida});
  final double valor, vida;

  @override
  void paint(Canvas canvas, Size s) {
    final k = s.height / 93;
    RRect capsula(double m) {
      final r = Rect.fromLTRB(m * k, m * k, s.width - m * k, s.height - m * k);
      return RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
    }

    Paint vertical(Rect r, List<Color> c, [List<double>? p]) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c, stops: p).createShader(r);

    canvas.drawRRect(capsula(0), Paint()..color = const Color(0xFF0E1830));
    final ouro = capsula(5);
    canvas.drawRRect(ouro, vertical(ouro.outerRect, const [Color(0xFFF3DC86), Color(0xFFE2B158), Color(0xFFE6BA57), Color(0xFFAD7A24)], const [0, 0.12, 0.86, 1]));
    canvas.drawRRect(capsula(16), Paint()..color = const Color(0xFF171A2C));
    final fundo = capsula(18);
    canvas.drawRRect(fundo, vertical(fundo.outerRect, const [Color(0xFF14203A), Color(0xFF243458)]));

    final d = capsula(20).outerRect;
    final w = max(d.height * 0.7, d.width * valor.clamp(0.0, 1.0));
    final cheio = Rect.fromLTWH(d.left, d.top, w, d.height);
    canvas.save();
    canvas.clipRRect(capsula(20));
    final forma = RRect.fromRectAndCorners(cheio, topLeft: Radius.circular(d.height / 2), bottomLeft: Radius.circular(d.height / 2), topRight: Radius.circular(18 * k), bottomRight: Radius.circular(18 * k));
    canvas.drawRRect(forma, Paint()..color = const Color(0xFF45EB87));
    canvas.clipRRect(forma);
    canvas.drawRect(Rect.fromLTRB(cheio.left, cheio.top, cheio.right - 15 * k, cheio.bottom), vertical(cheio, const [Color(0xFF2FD070), Color(0xFF22CA6B), Color(0xFF1AB46E)]));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(cheio.left + 14 * k, cheio.top + 5 * k, max(cheio.left + 16 * k, cheio.right - 16 * k), cheio.top + 24 * k), Radius.circular(9 * k)), Paint()..color = const Color(0xFF6BF085));
    // reflexo que corre pela parte cheia
    final x = cheio.left + (w + 120 * k) * ((vida * 3) % 1) - 60 * k;
    canvas.drawRect(cheio, Paint()..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)]).createShader(Rect.fromLTWH(x - 45 * k, 0, 90 * k, s.height)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarraPainter o) => o.valor != valor || o.vida != vida;
}
