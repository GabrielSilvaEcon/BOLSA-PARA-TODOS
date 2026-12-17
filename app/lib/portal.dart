import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'ds.dart';
import 'som.dart';
import 'perfil.dart' show imagemAvatar;

/// A liga do jogador (a Home atualiza ao carregar). Define qual arena aparece na Home e no portal da batalha.
final ligaArena = ValueNotifier<String>('bronze');

/// As arenas por liga: cada uma tem a arte com a porta fechada e a mesma arte com a porta aberta (mesmo enquadramento).
/// [porta] é o centro da porta em frações da arte; [cor] é a luz que sai do corredor.
/// Dicas da tela de carregamento (trocam a cada 3 s).
const dicasCarregando = [
  'Defina o stop antes de entrar: ele decide quanto você pode perder.',
  'Não persiga o preço. Se perdeu a entrada, espere o próximo sinal.',
  'Alvo pelo menos 2× maior que o stop deixa a conta a seu favor.',
  'Suas cartas sobem de nível com fragmentos e dão bônus nas operações.',
  'Nos últimos 30 s vem o leilão de fechamento: decida antes do sino!',
  'Candle de pavio longo mostra briga entre compradores e vendedores.',
  'Operar menos e melhor rende mais que operar toda hora.',
  'Tendência de alta: topos e fundos cada vez mais altos.',
  'Mande uma frase rápida para o adversário: "Bom trade!"',
  'Rompeu a resistência? Ela pode virar suporte no reteste.',
];

/// O confronto (você e o adversário) que o portal acabou de mostrar: a tela de carregamento da partida continua com o VS.
Map<String, dynamic>? confrontoAtual;

class Arena {
  // a arte de cada liga (escudo com o nome) fica no lugar do logo do fundo do touro e do urso
  static const _cores = <String, Color>{
    'bronze': Color(0xFFFFA43A),
    'prata': Color(0xFF6FD8FF),
    'ouro': Color(0xFFFFC93A),
    'platina': Color(0xFF4FA8FF),
    'diamante': Color(0xFFFFC93A),
    'lenda': Color(0xFFB57BFF),
  };
  static const double _aspecto = 1.03;

  static String _id(String liga) => _cores.containsKey(liga) ? liga : 'bronze';
  static String fechada(String liga) => 'assets/ranking/liga_${_id(liga)}.webp';
  static String aberta(String liga) => fechada(liga);
  static Color cor(String liga) => _cores[_id(liga)]!;

  /// Quanto a arte do touro e do urso passa da largura da tela.
  static const zoom = 1.0;

  /// O fundo (touro e urso): a mesma posição na Home e no portal. Medidas da arte: 941 x 1672; o palco fica logo acima dos botões.
  static Rect fundo(double w, double h, double topo) {
    final g = DsHome.de(w, h, topo);
    // a arte um pouco maior que a tela (o touro e o urso em destaque, como no modelo escolhido), centrada
    final l = w * zoom;
    return Rect.fromLTWH((w - l) / 2, g.topoPalco - l * 1150 / 941, l, l * 1672 / 941);
  }

  /// Onde o escudo da liga fica: no centro do fundo, entre o touro e o urso, com a base logo acima do palco.
  static ({double x, double y, double larg, double alt, Offset porta}) posicao(String liga, double w, double h, double topo) {
    final f = fundo(w, h, topo);
    final larg = math.min(w * 0.30 * zoom, 230.0), alt = larg / _aspecto;
    final base = f.top + f.width * 1020 / 941;
    final x = (w - larg) / 2, y = base - alt;
    return (x: x, y: y, larg: larg, alt: alt, porta: Offset(x + larg * 0.5, y + alt * 0.45));
  }
}

/// A arena da liga: o céu da própria arte desfocado de ponta a ponta e, por cima, a arte com a porta fechada; [abertura]
/// (0..1) revela a versão com a porta aberta. [energia] acende a luz do corredor e [tremor] sacode a ilha.
class ArenaCena extends StatelessWidget {
  const ArenaCena({super.key, required this.liga, this.abertura = 0, this.energia = 0.2, this.tremor = 0, this.tempo = 0, this.toque = 0, this.dourado = 0, this.flutua = 0});
  /// [flutua] 0..1: a ilha sobe e desce devagar (viva enquanto procura adversário)
  final double flutua;
  final String liga;
  /// [toque] 0..1: a construção "afunda" e volta (ao ser tocada); [dourado] 0..1: brilho dourado em volta da construção
  final double toque, dourado;
  final double abertura, energia, tremor, tempo;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      final w = c.maxWidth, h = c.maxHeight - dsAlturaMenu(ctx, c.maxWidth); // (na Home o céu passa por trás do menu)
      final p = Arena.posicao(liga, w, h, MediaQuery.paddingOf(ctx).top);
      final cor = Arena.cor(liga);
      final dx = tremor * 5 * math.sin(tempo * 90);
      final dy = tremor * 3 * math.cos(tempo * 70) + flutua * 7 * math.sin(tempo * 2 * math.pi * 0.25);
      final pulso = energia * (0.8 + 0.2 * math.sin(tempo * 2 * math.pi * 0.6));
      return Stack(fit: StackFit.expand, children: [
        // o mesmo fundo da Home (touro e urso), na mesma posição: o escudo da liga não pula ao abrir a batalha
        const ColoredBox(color: Color(0xFF0A1430)),
        Positioned.fromRect(rect: Arena.fundo(w, h, MediaQuery.paddingOf(ctx).top), child: Image.asset('assets/home2/fundo_touro_urso.webp', fit: BoxFit.fill)),
        Positioned(
          left: p.x + dx,
          width: p.larg,
          top: p.y + dy,
          height: p.alt,
          child: Transform.scale(
            // aperta e solta, como um botão
            scale: 1 - 0.06 * math.sin(toque * math.pi),
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(Arena.fechada(liga), fit: BoxFit.contain, gaplessPlayback: true),
              if (abertura > 0) Opacity(opacity: (abertura * 0.5).clamp(0.0, 1.0), child: Image.asset(Arena.aberta(liga), fit: BoxFit.contain, gaplessPlayback: true, color: Colors.white, colorBlendMode: BlendMode.modulate)),
            ]),
          ),
        ),
        // brilho dourado sobre a construção (luz somada: clareia em dourado sem esconder a arte) — mostra que a arena é tocável
        if (dourado > 0)
          Positioned(
            left: p.x - p.larg * 0.1,
            width: p.larg * 1.2,
            top: p.y - p.alt * 0.05,
            height: p.alt * 1.1,
            child: IgnorePointer(child: CustomPaint(painter: _BrilhoDourado(dourado))),
          ),
        // a luz de quem está do outro lado da porta
        if (pulso > 0)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(p.porta.dx / w * 2 - 1, p.porta.dy / h * 2 - 1),
                  radius: 0.28 + 0.12 * pulso,
                  colors: [cor.withValues(alpha: (0.45 * pulso).clamp(0.0, 1.0)), cor.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
      ]);
    });
  }
}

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
    Som.tocar('achou');
    Map<String, dynamic>? c;
    try {
      c = await widget.api.get(widget.confronto(id)).timeout(const Duration(milliseconds: 2500)); // se demorar, a porta abre sem os retratos
    } catch (_) {}
    if (!mounted) return;
    final temAdv = ((c?['adversarios'] as List?) ?? const []).isNotEmpty;
    confrontoAtual = temAdv ? c : null;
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
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(builder: (ctx, c) {
        final w = c.maxWidth, h = c.maxHeight - dsAlturaMenu(ctx, c.maxWidth); // igual à ArenaCena
        final liga = ligaArena.value;
        final p = Arena.posicao(liga, w, h, topo);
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
              ArenaCena(liga: liga, abertura: abre, energia: luz, tempo: t, tremor: tremor, flutua: 1 - _f(0, 0.1)),
              // radar: ondas de luz saindo da porta enquanto procura
              if (!_achou && _erro == null) IgnorePointer(child: CustomPaint(painter: _Radar(p.porta, t, Arena.cor(liga)))),
              // o scanner: arcos girando em volta da arena, varrendo o mercado atrás de um rival
              if (!_achou && _erro == null)
                IgnorePointer(child: CustomPaint(key: const Key('portal_scanner'), painter: _Scanner(p.porta, t, Arena.cor(liga), p.larg * 0.95))),
              // clarão que sai do corredor, na cor da liga
              if (clarao > 0)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(p.porta.dx / w * 2 - 1, p.porta.dy / h * 2 - 1),
                        radius: 0.9,
                        colors: [Color.lerp(Arena.cor(liga), Colors.white, 0.6)!.withValues(alpha: 0.75 * clarao), Arena.cor(liga).withValues(alpha: 0)],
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
  List<Widget> _jogadores(double w, double h, ({double x, double y, double larg, double alt, Offset porta}) p) {
    final voce = (_dados!['voce'] as Map?) ?? const {};
    final adv = ((_dados!['adversarios'] as List?)?.whereType<Map>().firstOrNull) ?? const {};
    final vem = _f(0.36, 0.68, Curves.easeOutCubic);
    if (vem <= 0) return const [];
    final origem = p.porta;
    final alvoY = p.porta.dy + w * 0.06;
    final tam = w * 0.36;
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
            height: tam * 1.32,
            child: Center(
              child: Opacity(
                opacity: (vem * 3).clamp(0.0, 1.0),
                child: Medalhao(largura: d, azul: esquerda, foto: imagemAvatar(j['avatar_img'])),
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
              const SizedBox(height: 10),
              // dica trocando a cada 3 s enquanto procura
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: Container(
                  key: ValueKey(_seg ~/ 3),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: const Color(0xAA0A1838), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x664F88E6))),
                  child: Text('💡 ${dicasCarregando[(_seg ~/ 3) % dicasCarregando.length]}',
                      key: const Key('portal_dica'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, height: 1.3, color: Color(0xFFE3EEFF), fontWeight: FontWeight.w600)),
                ),
              ),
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


/// O medalhão do competidor: a foto recortada em círculo atrás da moldura de bronze e ouro da arena, com a bandeira
/// pendurada embaixo. Azul para quem está à esquerda (você), vermelho para o adversário.
class Medalhao extends StatelessWidget {
  const Medalhao({super.key, required this.largura, required this.azul, required this.foto});
  final double largura;
  final bool azul;
  final Widget foto;

  // a moldura tem 553 x 611; o furo fica no centro (50%, 52,3%) e tem 65,7% da largura
  static const _aspecto = 611 / 553, _furoY = 0.523, _furo = 0.657;

  @override
  Widget build(BuildContext context) {
    final w = largura, hm = w * _aspecto;
    final cor = azul ? const Color(0xFF3F8CFF) : const Color(0xFFFF3B4E);
    final ft = w * (_furo + 0.03); // a foto passa um pouco por baixo da borda, sem fresta
    final bw = w * 0.42;
    return SizedBox(
      width: w,
      height: hm * 1.2,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        // a bandeira atrás, pendurada na parte de baixo da moldura
        Positioned(top: hm * 0.62, width: bw, child: Image.asset('assets/home/duelo_band_${azul ? 'azul' : 'verm'}.webp', fit: BoxFit.contain)),
        // a luz interna discreta
        Positioned(
          top: hm * _furoY - ft / 2,
          width: ft,
          height: ft,
          child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0B1A47), boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.55), blurRadius: w * 0.12)])),
        ),
        Positioned(top: hm * _furoY - ft / 2, width: ft, height: ft, child: ClipOval(child: SizedBox.expand(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: ft, height: ft, child: foto))))),
        Positioned(top: 0, width: w, height: hm, child: Image.asset('assets/home/duelo_mold_${azul ? 'azul' : 'verm'}.webp', fit: BoxFit.fill)),
      ]),
    );
  }
}


class _BrilhoDourado extends CustomPainter {
  _BrilhoDourado(this.v);
  final double v;

  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.drawOval(
      r,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(colors: [const Color(0xFFFFC93C).withValues(alpha: (0.55 * v).clamp(0.0, 1.0)), const Color(0x00FFC93C)], stops: const [0.2, 1]).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_BrilhoDourado o) => o.v != v;
}

/// Ondas que saem da porta da arena enquanto o jogo procura adversário (3 anéis, um a cada 0,8 s).
class _Radar extends CustomPainter {
  _Radar(this.centro, this.t, this.cor);
  final Offset centro;
  final double t;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final f = ((t / 2.4) + i / 3) % 1.0;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - f) + 1
        ..color = Color.lerp(cor, const Color(0xFF7DFFAE), 0.5)!.withValues(alpha: 0.55 * (1 - f))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawCircle(centro, 20 + f * size.width * 0.45, p);
    }
  }

  @override
  bool shouldRepaint(_Radar o) => o.t != t;
}

/// Scanner da busca: dois arcos em volta do escudo girando em sentidos opostos e um ponteiro de radar varrendo.
class _Scanner extends CustomPainter {
  _Scanner(this.centro, this.t, this.cor, this.raio);
  final Offset centro;
  final double t, raio;
  final Color cor;

  @override
  void paint(Canvas c, Size s) {
    final luz = Color.lerp(cor, const Color(0xFF7DFFAE), 0.5)!;
    final r1 = Rect.fromCircle(center: centro, radius: raio), r2 = Rect.fromCircle(center: centro, radius: raio * 0.82);
    final a = t * 1.6, b = -t * 2.3;
    final p1 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = luz.withValues(alpha: 0.75);
    final p2 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = luz.withValues(alpha: 0.45);
    for (var i = 0; i < 3; i++) {
      c.drawArc(r1, a + i * 2 * math.pi / 3, 0.9, false, p1);
      c.drawArc(r2, b + i * 2 * math.pi / 3, 0.5, false, p2);
    }
    // ponteiro do radar com rastro
    final ang = t * 2.4;
    c.drawArc(r1, ang - 0.8, 0.8, true, Paint()
      ..shader = SweepGradient(startAngle: ang - 0.8, endAngle: ang, colors: [luz.withValues(alpha: 0), luz.withValues(alpha: 0.22)], transform: GradientRotation(0))
          .createShader(r1));
  }

  @override
  bool shouldRepaint(_Scanner o) => o.t != t;
}
