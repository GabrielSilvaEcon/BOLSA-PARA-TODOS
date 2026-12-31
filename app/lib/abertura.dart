import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'personagem/personagem.dart';

/// A abertura ainda cobre a tela (nenhum aviso aparece por cima dela).
final aberturaNoAr = ValueNotifier<bool>(false);

/// Tela de abertura (arte do Gabriel). A barra mostra o carregamento DE VERDADE, para o jogador já entrar com tudo pronto:
///   1. imagens da tela inicial e do menu ficam na memória;
///   2. com sessão aberta: acorda o servidor e já busca tudo o que a tela inicial mostra (perfil, saldo, liga, cofres, missão, mensagens);
///   3. a tela inicial é montada por baixo, já preenchida, e só então a abertura some. Sem internet ou com o servidor fora, entra depois de [_limite].
class AberturaTela extends StatefulWidget {
  const AberturaTela({super.key, required this.depois, this.api});

  /// A tela que vem depois (login ou o app).
  final Widget depois;

  /// Só nos testes: servidor usado no lugar do da sessão aberta.
  final Api? api;

  @override
  State<AberturaTela> createState() => _AberturaTelaState();
}

const _imagens = [
  'assets/arena/bronze.webp', 'assets/moedas/tc.webp', 'assets/moedas/ts.webp',
  'assets/inicio/amigos.webp', 'assets/inicio/aprender.webp', 'assets/inicio/carteira.webp', 'assets/cofre/raro.webp', 'assets/passe/touro.webp', 'assets/inicio/engrenagem.webp', 'assets/inicio/grafico.webp', 'assets/inicio/loja.webp', 'assets/inicio/mensagens.webp', 'assets/inicio/mesa.webp', 'assets/inicio/nav_inicio.webp', 'assets/inicio/ranking.webp', 'assets/inicio/relatorio.webp', 'assets/inicio/sala.webp', 'assets/inicio/treino.webp', 'assets/inicio/trofeu_ouro.webp',
  'assets/cofre/comum.webp', 'assets/cofre/raro.webp', 'assets/cofre/epico.webp', 'assets/cofre/lendario.webp',
  'assets/liga/escudo_bronze.webp',
  'assets/mascote.webp', 'assets/entrar/cena.webp',
];

/// Tudo o que a tela inicial pede ao servidor ao abrir (home.dart, cofres.dart e o portão do personagem).
const _pedidos = ['/comeco', '/perfil/personagem', '/eu', '/home', '/trade/saldo', '/loja', '/batalha/conquistas', '/mensagens/contagem'];

/// As telas a um toque da inicial, na ordem em que costumam ser abertas.
const _outrasTelas = ['/perfil', '/clas/meu', '/setups', '/passe', '/trofeus', '/social', '/mensagens', '/aprender'];

/// Servidor fora do ar: depois disto entra assim mesmo (a tela inicial tem o próprio "tentar de novo").
const _limite = Duration(seconds: 90);

class _AberturaTelaState extends State<AberturaTela> with TickerProviderStateMixin {
  late final AnimationController _barra = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  late final AnimationController _vida = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat(reverse: true);
  double _alvo = 0;
  String _etapa = 'Carregando o jogo…';
  bool _pronto = false; // a tela seguinte já está montada, por baixo
  bool _saindo = false; // a abertura está esmaecendo
  bool _fim = false;
  bool _comecou = false;
  VoidCallback? _depoisDeAbrir; // com a tela inicial à vista: já busca as outras telas

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_comecou) {
      _comecou = true;
      aberturaNoAr.value = true;
      _carregar();
    }
  }

  @override
  void dispose() {
    if (!_fim) aberturaNoAr.value = false;
    _barra.dispose();
    _vida.dispose();
    super.dispose();
  }

  void _avancar(double v, String etapa) {
    if (!mounted) return;
    setState(() => _etapa = etapa);
    _alvo = max(_alvo, v); // a barra nunca volta
    _barra.animateTo(_alvo, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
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

    // 2. tudo o que a tela inicial mostra (só com sessão aberta)
    var api = widget.api;
    try {
      if (Supabase.instance.client.auth.currentSession != null) api ??= Api(tokenAtual: () => Supabase.instance.client.auth.currentSession?.accessToken);
    } catch (_) {} // Supabase não iniciado (prévia): só as imagens
    if (api != null) await _servidor(api);

    // um mínimo de tempo para a arte aparecer (sem piscar) e o fim da barra
    final passou = DateTime.now().difference(inicio);
    if (passou < const Duration(milliseconds: 1300)) await Future.delayed(const Duration(milliseconds: 1300) - passou);
    _avancar(1, 'Pronto!');
    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() => _pronto = true);
    await Future.delayed(const Duration(milliseconds: 400)); // a tela inicial se monta escondida atrás da abertura
    if (mounted) setState(() => _saindo = true);
  }

  Future<void> _servidor(Api api) async {
    _avancar(0.5, 'Conectando ao servidor…');
    final lento = Timer(const Duration(seconds: 6), () => _avancar(0.52, 'O servidor está acordando…'));
    var n = 0, criarPersonagem = false;
    try {
      await Future.wait([
        PecasPersonagem.carregar().then<void>((_) {}).catchError((_) {}),
        for (final p in _pedidos)
          api.adiantar(p).then<void>((r) {
            if (p == '/perfil/personagem') criarPersonagem = r['obrigatorio'] == true;
          }).catchError((_) {}).then((_) {
            lento.cancel();
            _avancar(0.5 + 0.45 * ++n / _pedidos.length, 'Montando sua tela inicial…');
          }), // se falhar, a própria tela oferece "tentar de novo"
      ]).timeout(_limite);
    } catch (_) {
      _avancar(0.95, 'Entrando…');
    } finally {
      lento.cancel();
    }
    Api.encerrarAdiantadas(limpar: criarPersonagem); // primeiro acesso: o perfil muda ao criar o personagem
    if (!criarPersonagem) _depoisDeAbrir = () => api.aquecer(_outrasTelas);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      if (_pronto) KeyedSubtree(key: const ValueKey('depois'), child: widget.depois),
      if (!_fim)
        IgnorePointer(
          key: const ValueKey('camada_abertura'),
          ignoring: _saindo,
          child: AnimatedOpacity(
            opacity: _saindo ? 0 : 1,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOut,
            onEnd: () {
              setState(() => _fim = true);
              aberturaNoAr.value = false;
              _depoisDeAbrir?.call();
            },
            child: _tela(),
          ),
        ),
    ]);
  }

  // Medidas da arte aprovada (1189 × 2576): a cena, a logo e o piso estão na imagem; a barra, a etapa e a porcentagem são do app.
  static const _aw = 1189.0, _ah = 2576.0;

  Widget _tela() {
    return Scaffold(
      key: const ValueKey('abertura'),
      backgroundColor: const Color(0xFF192A5E),
      body: LayoutBuilder(builder: (ctx, c) {
        // cobre a tela; em tela larga (tablet, celular curto) corta no máximo 6% em cima e embaixo, e as laterais somem no fundo desfocado
        final u = min(max(c.maxWidth / _aw, c.maxHeight / _ah), c.maxHeight * 1.12 / _ah);
        final w = _aw * u, h = _ah * u;
        final sobra = w < c.maxWidth - 0.5;
        const arte = Image(image: AssetImage('assets/abertura.webp'), fit: BoxFit.fill, gaplessPlayback: true, semanticLabel: 'TickerHunters');
        // o miolo animado (personagens e telão, 4,5 s em repetição) entra por cima da arte assim que carrega; a logo e o piso são sempre os da arte
        final cena = Stack(fit: StackFit.expand, children: [
          arte,
          if (!MediaQuery.disableAnimationsOf(context))
            Positioned(
              left: 0,
              right: 0,
              top: 704 * u,
              height: 1328 * u,
              child: Image.asset(
                'assets/abertura_movimento.webp',
                key: const Key('abertura_movimento'),
                fit: BoxFit.fill,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
                frameBuilder: (_, f, n, __) => AnimatedOpacity(opacity: n == null ? 0 : 1, duration: const Duration(milliseconds: 250), child: f),
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
        ]);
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
                  // a cena "respira": um zoom bem lento
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _vida,
                      builder: (ctx, f) => Transform.scale(scale: 1 + 0.015 * Curves.easeInOut.transform(_vida.value), child: f),
                      child: sobra
                          ? ShaderMask(
                              blendMode: BlendMode.dstIn,
                              shaderCallback: (r) => const LinearGradient(colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)], stops: [0, 0.07, 0.93, 1]).createShader(r),
                              child: cena,
                            )
                          : cena,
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
                        builder: (ctx, _) => _Letra('${(_barra.value * 100).round()}%', key: const Key('abertura_pct'), tam: 68 * u, cor: const Color(0xFFF3B136)),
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
                  ..color = const Color(0xFF2F396C))),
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

    canvas.drawRRect(capsula(0), Paint()..color = const Color(0xFF172E69));
    final ouro = capsula(5);
    canvas.drawRRect(ouro, vertical(ouro.outerRect, const [Color(0xFFF7D864), Color(0xFFECAF3F), Color(0xFFEFB83D), Color(0xFFCA891D)], const [0, 0.12, 0.86, 1]));
    canvas.drawRRect(capsula(16), Paint()..color = const Color(0xFF303C65));
    final fundo = capsula(18);
    canvas.drawRRect(fundo, vertical(fundo.outerRect, const [Color(0xFF203772), Color(0xFF304989)]));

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
