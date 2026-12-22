import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;

import 'api.dart';
import 'ds.dart';
import 'efeitos_home.dart' show Efeitos;
import 'moedas_voando.dart';
import 'navegacao.dart' show saldoMudou;
import 'navegacao.dart' show abrirAba;
import 'setups.dart' show revelarFragmentos, revelarSetup;
import 'som.dart';

/// Cofres: o "baú" do jogo com cara de bolsa. Os mesmos prêmios de antes (baú diário e baús de progresso do servidor:
/// `GET /loja`, `POST /loja/bau` e `POST /loja/bau/{indice}`), agora na tela inicial e abrindo como um cofre de banco:
/// o disco da senha gira, os 3 números travam, a alavanca roda, a porta abre com um clarão e as moedas voam até o saldo.
/// Tudo aqui é só apresentação: quem sorteia e credita é o servidor.

/// Arte do cofre de cada raridade (o diário tem a sua própria).
/// Cofres com a abertura animada em vídeo: basta existir o arquivo `assets/cofre/video_<raridade>.webp` (WebP animado, toca uma vez). Nada para ligar no código:
/// para trocar ou acrescentar um vídeo, converta com `tools/cofre/converter_video.sh` e coloque o arquivo nessa pasta.
Set<String>? _videosDeCofre;

Future<Set<String>> videosDeCofre() async {
  if (_videosDeCofre != null) return _videosDeCofre!;
  try {
    final manifesto = await AssetManifest.loadFromAssetBundle(rootBundle);
    final re = RegExp(r'^assets/cofre/video_(\w+)\.webp$');
    return _videosDeCofre = {for (final a in manifesto.listAssets()) if (re.firstMatch(a) != null) re.firstMatch(a)!.group(1)!};
  } catch (_) {
    return <String>{};                                // sem manifesto (ou erro): segue com a animação desenhada
  }
}

String arteCofre(String? raridade) => 'assets/cofre/${const {'diario', 'comum', 'raro', 'epico', 'lendario'}.contains(raridade) ? raridade : 'comum'}.webp';

/// Cor do aro de cada raridade (o diário é dourado).
const coresCofre = {
  'comum': Color(0xFFB8C4D6),
  'raro': Color(0xFF4DA3FF),
  'epico': Color(0xFFB05CFF),
  'lendario': Color(0xFFFFC83D),
  'diario': Color(0xFFFFC83D),
};
const nomesCofre = {'comum': 'Comum', 'raro': 'Raro', 'epico': 'Épico', 'lendario': 'Lendário', 'diario': 'Diário'};

String _rar(Object? r) => coresCofre.containsKey(r) ? '$r' : 'comum';

/// "Baú da Temporada 9" (rótulo do servidor) vira "Cofre da Temporada 9".
String nomeCofre(Object? rotulo) => '${rotulo ?? 'Cofre'}'.replaceAll('Baús', 'Cofres').replaceAll('baús', 'cofres').replaceAll('Baú', 'Cofre').replaceAll('baú', 'cofre');

/// Desenho do cofre: caixa de aço com rebites, porta redonda com trancas, disco da senha e a alavanca de 3 braços.
/// [abertura] 0..1 gira a porta na dobradiça da esquerda e mostra o miolo iluminado com as moedas.
class PinturaCofre extends CustomPainter {
  PinturaCofre({required this.cor, this.abertura = 0, this.disco = 0, this.alavanca = 0, this.luz = 0, this.trancado = false});
  final Color cor;
  final double abertura, disco, alavanca, luz;
  final bool trancado;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final corpo = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.04, h * 0.04, w * 0.92, h * 0.9), Radius.circular(w * 0.16));
    // sombra e corpo de aço
    c.drawRRect(corpo.shift(Offset(0, h * 0.04)), Paint()..color = const Color(0x88000000));
    c.drawRRect(
        corpo,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D889E), Color(0xFF424B5E), Color(0xFF262C3A)])
              .createShader(corpo.outerRect));
    c.drawRRect(corpo, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..color = cor);
    // rebites dos cantos
    final reb = Paint()..color = const Color(0xFFD6DCE6);
    for (final p in [Offset(0.15, 0.15), Offset(0.85, 0.15), Offset(0.15, 0.83), Offset(0.85, 0.83)]) {
      c.drawCircle(Offset(w * p.dx, h * p.dy), w * 0.028, reb);
    }
    final centro = Offset(w * 0.5, h * 0.49);
    final r = w * 0.33;
    // miolo (aparece quando a porta abre): luz da raridade e pilhas de moedas
    if (abertura > 0) {
      c.drawCircle(centro, r, Paint()..color = const Color(0xFF0B0F1A));
      c.drawCircle(
          centro,
          r,
          Paint()
            ..shader = RadialGradient(colors: [Color.lerp(Colors.white, cor, 0.3)!.withValues(alpha: 0.95 * abertura), cor.withValues(alpha: 0.5 * abertura), Colors.transparent])
                .createShader(Rect.fromCircle(center: centro, radius: r)));
      final moeda = Paint()..color = const Color(0xFFFFC83D);
      final borda = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.01
        ..color = const Color(0xFF9A6400);
      for (final (dx, n) in [(-0.4, 3), (0.0, 4), (0.4, 2)]) {
        for (var i = 0; i < n; i++) {
          final o = Rect.fromCenter(center: centro + Offset(r * dx, r * 0.55 - i * r * 0.16), width: r * 0.42, height: r * 0.16);
          c.drawOval(o, moeda);
          c.drawOval(o, borda);
        }
      }
    }
    // a porta (gira na dobradiça da esquerda)
    final giro = (abertura * 1.45).clamp(0.0, 1.45);
    final escX = math.cos(giro);
    if (escX > 0.02) {
      c.save();
      final dob = centro.dx - r;
      c.translate(dob, 0);
      c.scale(escX, 1);
      c.translate(-dob, 0);
      final porta = Rect.fromCircle(center: centro, radius: r);
      c.drawCircle(centro, r, Paint()
        ..shader = const RadialGradient(center: Alignment(-0.35, -0.4), colors: [Color(0xFFE4E9F1), Color(0xFF98A3B7), Color(0xFF545E73)], stops: [0, 0.55, 1])
            .createShader(porta));
      c.drawCircle(centro, r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.03
        ..color = Color.lerp(cor, Colors.white, 0.2)!);
      // trancas em volta
      final tr = Paint()..color = const Color(0xFF3A4254);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        c.drawCircle(centro + Offset(math.cos(a), math.sin(a)) * (r * 0.82), w * 0.022, tr);
      }
      // alavanca de 3 braços
      final braco = Paint()
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF2B3140);
      final ponta = Paint()..color = Color.lerp(cor, Colors.white, 0.35)!;
      for (var i = 0; i < 3; i++) {
        final a = alavanca + i * 2 * math.pi / 3 - math.pi / 2;
        final fim = centro + Offset(math.cos(a), math.sin(a)) * (r * 0.68);
        c.drawLine(centro, fim, braco);
        c.drawCircle(fim, w * 0.03, ponta);
      }
      // disco da senha com os risquinhos
      final rd = r * 0.4;
      c.drawCircle(centro, rd, Paint()..color = const Color(0xFF1D2331));
      c.drawCircle(centro, rd, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.012
        ..color = const Color(0xFFB9C2D2));
      final risco = Paint()
        ..strokeWidth = w * 0.008
        ..color = const Color(0xFFDDE3EC);
      for (var i = 0; i < 16; i++) {
        final a = disco + i * math.pi / 8;
        final d = Offset(math.cos(a), math.sin(a));
        c.drawLine(centro + d * (rd * (i % 4 == 0 ? 0.55 : 0.72)), centro + d * (rd * 0.9), risco);
      }
      c.drawCircle(centro, rd * 0.22, Paint()..color = cor);
      c.restore();
    }
    // cadeado (cofre que ainda não pode abrir)
    if (trancado) {
      final cad = Rect.fromCenter(center: Offset(w * 0.5, h * 0.56), width: w * 0.3, height: h * 0.24);
      c.drawRRect(RRect.fromRectAndRadius(cad, Radius.circular(w * 0.04)), Paint()..color = const Color(0xEE1B1F2C));
      c.drawArc(Rect.fromCenter(center: Offset(w * 0.5, cad.top), width: w * 0.2, height: h * 0.22), math.pi, math.pi, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.04
        ..color = const Color(0xEE1B1F2C));
      c.drawCircle(cad.center, w * 0.03, Paint()..color = cor);
    }
    // clarão
    if (luz > 0) {
      c.drawCircle(centro, r * (1 + luz), Paint()
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.9 * luz), cor.withValues(alpha: 0.5 * luz), Colors.transparent])
            .createShader(Rect.fromCircle(center: centro, radius: r * (1 + luz))));
    }
  }

  @override
  bool shouldRepaint(PinturaCofre o) =>
      o.abertura != abertura || o.disco != disco || o.alavanca != alavanca || o.luz != luz || o.cor != cor || o.trancado != trancado;
}

/// Um espaço da fileira: cofre pronto ("ABRIR!"), diário já aberto (contagem até a meia-noite) ou vazio ("Vença para ganhar").
class _Espaco {
  const _Espaco({this.raridade, this.indice, this.diario = false, this.pronto = false, this.texto = '', this.nome = ''});
  final String? raridade;
  final int? indice;
  final bool diario, pronto;
  final String texto, nome;
}

/// Tempo até a meia-noite de Brasília (quando o cofre diário renova), como "5h 12m".
String ateMeiaNoite([DateTime? agora]) {
  final brt = (agora ?? DateTime.now()).toUtc().subtract(const Duration(hours: 3));
  final fim = DateTime.utc(brt.year, brt.month, brt.day + 1);
  final d = fim.difference(DateTime.utc(brt.year, brt.month, brt.day, brt.hour, brt.minute, brt.second));
  return d.inHours > 0 ? '${d.inHours}h ${d.inMinutes % 60}m' : '${d.inMinutes % 60}m';
}

/// Os 4 espaços da tela inicial, a partir do `GET /loja`.
List<_Espaco> espacosCofres(Map? d, {DateTime? agora}) {
  final out = <_Espaco>[];
  final bau = (d?['bau'] as Map?) ?? const {};
  if (bau['ativo'] == true) {
    out.add(bau['aberto'] == true
        ? _Espaco(raridade: 'diario', diario: true, texto: ateMeiaNoite(agora), nome: 'Cofre diário')
        : const _Espaco(raridade: 'diario', diario: true, pronto: true, texto: 'ABRIR!', nome: 'Cofre diário'));
  }
  for (final b in ((d?['baus'] as List?) ?? const []).cast<Map>()) {
    if (out.length >= 4) break;
    out.add(_Espaco(raridade: _rar(b['raridade']), indice: (b['indice'] as num?)?.toInt() ?? 0, pronto: true, texto: 'ABRIR!', nome: nomeCofre(b['rotulo'])));
  }
  while (out.length < 4) {
    out.add(const _Espaco());
  }
  return out;
}

/// A fileira de cofres da tela inicial. Relê sozinha quando o saldo muda (fim de partida, lição, loja).
class FilaCofres extends StatefulWidget {
  const FilaCofres({super.key, required this.api, this.altura = 84});
  final Api api;
  final double altura;

  @override
  State<FilaCofres> createState() => _FilaCofresState();
}

class _FilaCofresState extends State<FilaCofres> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _d;
  bool _abrindo = false;
  Timer? _relogio;
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _ler();
    saldoMudou.addListener(_ler);
    _relogio = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    saldoMudou.removeListener(_ler);
    _relogio?.cancel();
    _pulso.dispose();
    super.dispose();
  }

  Future<void> _ler() async {
    try {
      final r = await widget.api.get('/loja');
      if (mounted) setState(() => _d = r);
    } catch (_) {}
  }

  int get _extras {
    final n = ((_d?['baus'] as List?) ?? const []).length + ((_d?['bau'] as Map?)?['ativo'] == true ? 1 : 0);
    return math.max(0, n - 4);
  }

  Future<void> _tocar(_Espaco e) async {
    if (_abrindo) return;
    if (!e.pronto) {
      Som.tocar('toque');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.raridade == null ? 'Vença batalhas para ganhar cofres (até 4 guardados).' : 'O cofre diário renova em ${e.texto}.')));
      return;
    }
    _abrindo = true;
    try {
      await abrirCofre(context, widget.api, indice: e.diario ? null : e.indice, raridade: e.raridade ?? 'comum', nome: e.nome);
    } finally {
      _abrindo = false;
      _ler();
    }
  }

  @override
  Widget build(BuildContext context) {
    final esp = espacosCofres(_d);
    final temGratis = esp.first.diario && esp.first.pronto;
    return SizedBox(
      height: widget.altura,
      child: Stack(clipBehavior: Clip.none, children: [
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: Ds.e8),
            Expanded(child: _slot(esp[i], i, extra: i == 3 && _extras > 0 ? _extras : 0)),
          ],
        ]),
        if (temGratis)
          Positioned(
            left: 2,
            top: -14,
            child: Container(
              key: const Key('cofre_gratis'),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                  color: const Color(0xFF1FB86A), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFB9FFD9), width: 1.2)),
              child: const Text('🎁 Grátis!', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
          ),
      ]),
    );
  }

  Widget _slot(_Espaco e, int i, {int extra = 0}) {
    final cor = e.raridade == null ? const Color(0xFF3A4C86) : coresCofre[e.raridade]!;
    final vazio = e.raridade == null;
    return GestureDetector(
      key: Key('cofre_$i'),
      onTap: () => _tocar(e),
      child: AnimatedBuilder(
        animation: _pulso,
        builder: (_, __) {
          final p = e.pronto ? _pulso.value : 0.0;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: vazio ? const [Color(0x99101A3C), Color(0x99101A3C)] : [Color.lerp(const Color(0xFF16224A), cor, 0.25)!, const Color(0xFF0C1430)]),
              border: Border.all(color: vazio ? const Color(0xFF34477E) : cor.withValues(alpha: 0.6 + 0.4 * p), width: e.pronto ? 2.2 : 1.4),
              boxShadow: e.pronto ? [BoxShadow(color: cor.withValues(alpha: 0.25 + 0.35 * p), blurRadius: 8 + 10 * p)] : null,
            ),
            child: vazio
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: FittedBox(
                        child: Text('Vença\npara\nganhar', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF8EA3D8), height: 1.15)),
                      ),
                    ),
                  )
                : Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(
                      bottom: 38,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                        child: Transform.translate(
                          offset: Offset(0, -3 * p),
                          child: AspectRatio(aspectRatio: 1, child: Opacity(opacity: e.pronto ? 1 : 0.55, child: Image.asset(arteCofre(e.raridade), fit: BoxFit.contain))),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 4,
                      right: 4,
                      bottom: 24,
                      height: 15,
                      child: FittedBox(child: Text(const {'comum': 'Comum', 'raro': 'Raro', 'epico': 'Épico', 'lendario': 'Lendário', 'diario': 'Diário'}[e.raridade] ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xCC000000), offset: Offset(0, 1.5))]))),
                    ),
                    Positioned(
                      left: 5,
                      right: 5,
                      bottom: 4,
                      height: 19,
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: e.pronto ? null : const Color(0xCC0A1028),
                          gradient: e.pronto ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BEA6E), Color(0xFF1AA845)]) : null,
                          border: e.pronto ? Border.all(color: const Color(0xFFB9FFD0), width: 1) : null,
                        ),
                        child: FittedBox(
                          child: Text(e.texto, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFF0B5A24), offset: Offset(0, 1))])),
                        ),
                      ),
                    ),
                    if (extra > 0)
                      Positioned(
                        right: -5,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(color: const Color(0xFFFF3B55), borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 1.3)),
                          child: Text('+$extra', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white)),
                        ),
                      ),
                  ]),
          );
        },
      ),
    );
  }
}

/// Abre um cofre: chama o servidor (o disco gira enquanto espera), mostra a abertura em tela cheia e, no fim, os
/// fragmentos e o setup liberado (se vieram). [indice] nulo = cofre diário.
Future<Map<String, dynamic>?> abrirCofre(BuildContext context, Api api, {int? indice, String raridade = 'comum', String nome = 'Cofre', Future<Map<String, dynamic>>? pedido}) async {
  pedido ??= indice == null ? api.post('/loja/bau') : api.post('/loja/bau/$indice');
  final r = await showGeneralDialog<Map<String, dynamic>>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xEE050A1C),
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    pageBuilder: (_, __, ___) => AberturaCofre(pedido: pedido!, raridade: raridade, nome: nome),
  );
  saldoMudou.value++;
  if (r == null || !context.mounted) return r;
  final frag = r['fragmentos'], setup = r['setup'];
  if (frag is Map) await revelarFragmentos(context, frag);
  if (setup is Map && context.mounted) {
    await revelarSetup(context, setup.cast<String, dynamic>(), titulo: '🔓 CARTA LIBERADA!', abrirMesa: () => abrirAba(5));
  }
  return r;
}

/// A abertura em tela cheia. Fases (depois que o servidor respondeu):
///   0,00–0,30 os 3 números da senha travam um a um (clique a cada um) e o disco para;
///   0,30–0,45 a alavanca gira e o cofre treme;
///   0,45–0,65 a porta abre com o clarão e as moedas explodem para fora;
///   0,65–1,00 o prêmio entra contando e aparece o botão COLETAR.
class AberturaCofre extends StatefulWidget {
  const AberturaCofre({super.key, required this.pedido, this.raridade = 'comum', this.nome = 'Cofre'});
  final Future<Map<String, dynamic>> pedido;
  final String raridade, nome;

  @override
  State<AberturaCofre> createState() => _AberturaCofreState();
}

class _AberturaCofreState extends State<AberturaCofre> with TickerProviderStateMixin {
  late final AnimationController _espera = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  late final AnimationController _abre = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..addListener(_sons);
  late final AnimationController _giro = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
  Map<String, dynamic>? _r;
  String? _erro;
  int _somFase = 0;
  late List<int> _senha;
  final _rnd = math.Random();

  String get _rarFinal => _r == null ? widget.raridade : (widget.raridade == 'diario' ? 'diario' : _rar(_r!['raridade'] ?? widget.raridade));
  Color get _cor => coresCofre[_rarFinal] ?? coresCofre['comum']!;

  /// Abertura em vídeo: só com efeitos ligados e para as raridades que têm o arquivo de vídeo.
  bool _temVideo = false;
  bool get _video => _temVideo && Efeitos.reduzidos.value == false;

  @override
  void initState() {
    super.initState();
    _senha = [_rnd.nextInt(10), _rnd.nextInt(10), _rnd.nextInt(10)];
    Som.tocar('tique');
    _esperar();
  }

  Future<void> _esperar() async {
    final ligados = Efeitos.reduzidos.value == false;
    try {
      final res = await Future.wait([widget.pedido, Future.delayed(Duration(milliseconds: ligados ? 700 : 0)), videosDeCofre()]);
      if (!mounted) return;
      final r = res.first as Map<String, dynamic>;
      _temVideo = (res[2] as Set<String>).contains(widget.raridade);
      // o diário traz a raridade sorteada: o aro do cofre passa a mostrá-la no fim
      setState(() => _r = r);
      _espera.stop();
      if (!ligados) _abre.duration = const Duration(milliseconds: 900);
      if (_video) _abre.duration = Duration(milliseconds: widget.raridade == 'lendario' ? 7600 : 4200);    // o prêmio entra aos 65%: o vídeo lendário (5,5 s) termina com o cofre aberto e vazio antes disso
      _abre.forward();
    } catch (e) {
      Som.tocar('erro');
      if (mounted) setState(() => _erro = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  void _sons() {
    final t = _abre.value;
    const marcos = [0.08, 0.17, 0.26, 0.32, 0.47, 0.7];
    while (_somFase < marcos.length && t >= marcos[_somFase]) {
      Som.tocar(switch (_somFase) { 0 || 1 || 2 => 'tique', 3 => 'ativar', 4 => 'recorde', _ => 'moeda' });
      _somFase++;
    }
  }

  @override
  void dispose() {
    _espera.dispose();
    _abre.dispose();
    _giro.dispose();
    super.dispose();
  }

  double _f(double a, double b) => ((_abre.value - a) / (b - a)).clamp(0.0, 1.0);

  void _coletar() {
    final tela = MediaQuery.sizeOf(context);
    final topo = MediaQuery.paddingOf(context).top;
    // a pílula das moedas do topo (fileira do HudRecursos: 10 · 8 · 7, com 8 entre elas)
    final util = tela.width - 2 * Ds.margem - 2 * Ds.e8;
    final alvo = Offset(Ds.margem + util * 18 / 25 + 2 * Ds.e8 + util * 7 / 50, topo + Ds.e8 + Ds.alturaRecurso / 2);
    final valor = ((_r?['valor'] as num?) ?? 0).toInt();
    if (valor > 0 && ((_r?['ts'] as num?) ?? 0) == 0) moedasVoando(context, n: math.min(12, 4 + valor ~/ 5), para: alvo, de: Offset(tela.width / 2, tela.height * 0.42), rotulo: 'TC');
    Navigator.of(context).pop(_r);
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context);
    final lado = math.min(tela.width * 0.62, 280.0);
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: Listenable.merge([_espera, _abre, _giro]),
        builder: (_, __) {
          final esperando = _r == null;
          final trava = _f(0.0, 0.3);
          final alav = _f(0.3, 0.45);
          final abre = Curves.easeOutBack.transform(_f(0.45, 0.62));
          final clarao = math.sin(_f(0.45, 0.6) * math.pi);
          final premio = _f(0.65, 0.85);
          final tremor = alav > 0 && alav < 1 ? math.sin(_abre.value * 220) * 4 * (1 - alav) : 0.0;
          final disco = esperando ? _espera.value * 2 * math.pi : (1 - Curves.easeOut.transform(trava)) * 6 * math.pi;
          final ts = ((_r?['ts'] as num?) ?? 0).toInt();
          final valor = ts > 0 ? ts : ((_r?['valor'] as num?) ?? 0).toInt();
          final avatar = _r?['avatar'] as Map?;
          return Stack(alignment: Alignment.center, children: [
            // raios girando atrás do cofre aberto
            if (abre > 0)
              Positioned.fill(
                child: Opacity(
                  opacity: (abre * 0.8).clamp(0.0, 1.0),
                  child: CustomPaint(painter: _Raios(cor: _cor, giro: _giro.value * 2 * math.pi, centro: Offset(tela.width / 2, tela.height * 0.42))),
                ),
              ),
            Positioned(
              top: tela.height * 0.12,
              left: 16,
              right: 16,
              child: Column(children: [
                FittedBox(
                  child: Text(premio > 0 ? '${nomeCofre(_r?['rotulo'] ?? widget.nome)} aberto!' : 'Abrindo ${widget.nome.toLowerCase().startsWith('cofre') ? widget.nome : 'cofre'}…',
                      key: const Key('cofre_titulo'),
                      style: const TextStyle(fontFamily: 'Baloo2', fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 8)])),
                ),
                const SizedBox(height: 10),
                // a senha: 3 números rolando até travar
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < 3; i++) _digito(i, esperando, trava),
                ]),
              ]),
            ),
            // o cofre
            Positioned(
              top: tela.height * 0.42 - lado / 2,
              child: Transform.translate(
                offset: Offset(tremor, 0),
                child: Transform.scale(
                  scale: 1 + 0.06 * clarao,
                  child: SizedBox(
                    width: lado,
                    height: lado,
                    child: Stack(key: const Key('cofre_grande'), fit: StackFit.expand, children: [
                      if (_video && !esperando)
                        OverflowBox(
                          maxWidth: lado * 1.35,
                          maxHeight: lado * 1.8,
                          // as bordas do vídeo somem num degradê: o fundo escuro dele se mistura com o da tela
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (r) => const RadialGradient(radius: .72, colors: [Colors.white, Colors.white, Color(0x00FFFFFF)], stops: [0, .62, 1]).createShader(r),
                            child: Image.asset('assets/cofre/video_${widget.raridade}.webp', key: const Key('cofre_video'), fit: BoxFit.contain, gaplessPlayback: true),
                          ),
                        )
                      else ...[
                      // a arte do cofre fechado gira um pouco enquanto a senha roda; quando a porta abre, troca pela arte aberta
                      Opacity(
                        opacity: (1 - abre).clamp(0.0, 1.0),
                        child: Transform.rotate(angle: math.sin(disco) * 0.03 + alav * 0.04, child: Image.asset(arteCofre(widget.raridade), fit: BoxFit.contain)),
                      ),
                      if (abre > 0) Opacity(opacity: abre.clamp(0.0, 1.0), child: Image.asset('assets/cofre/aberto_${const {'diario', 'comum', 'raro', 'epico', 'lendario'}.contains(widget.raridade) ? widget.raridade : 'comum'}.webp', fit: BoxFit.contain)),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
            // moedas explodindo para fora da porta
            if (abre > 0 && premio < 1 && !_video)
              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Explosao(t: _f(0.47, 0.85), centro: Offset(tela.width / 2, tela.height * 0.42), cor: _cor)))),
            // o prêmio
            Positioned(
              top: tela.height * 0.42 + lado / 2 + 18,
              left: 16,
              right: 16,
              child: Opacity(
                opacity: premio,
                child: Transform.scale(
                  scale: 0.6 + 0.4 * Curves.easeOutBack.transform(premio),
                  child: Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (ts > 0)
                        Image.asset('assets/loja/ts.webp', width: 40, height: 40)
                      else
                        Image.asset('assets/loja/tc.webp', width: 40, height: 40),
                      const SizedBox(width: 8),
                      Text('+${(valor * Curves.easeOut.transform(_f(0.65, 0.95))).round()}',
                          key: const Key('cofre_valor'),
                          style: const TextStyle(fontFamily: 'Baloo2', fontSize: 44, fontWeight: FontWeight.w900, color: Color(0xFFFFD34D), shadows: [Shadow(color: Color(0xFF7A4B00), blurRadius: 6)])),
                    ]),
                    Text(ts > 0 ? 'para a sua Carteira' : 'Ticker Coins', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white70)),
                    if (avatar != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('🎁 Item de avatar: ${avatar['nome']}',
                            key: const Key('cofre_avatar'), textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                      ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: _cor), color: _cor.withValues(alpha: 0.18)),
                      child: Text(nomesCofre[_rarFinal] ?? 'Comum', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: _cor)),
                    ),
                  ]),
                ),
              ),
            ),
            if (_abre.value >= 0.9 || _erro != null)
              Positioned(
                bottom: MediaQuery.paddingOf(context).bottom + 40,
                child: FilledButton(
                  key: const Key('cofre_coletar'),
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFFC233),
                      foregroundColor: const Color(0xFF4A2A00),
                      padding: const EdgeInsets.symmetric(horizontal: 46, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: _erro != null ? () => Navigator.of(context).pop() : _coletar,
                  child: Text(_erro != null ? 'FECHAR' : 'COLETAR', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900)),
                ),
              ),
            if (_erro != null)
              Positioned(
                bottom: MediaQuery.paddingOf(context).bottom + 110,
                left: 24,
                right: 24,
                child: Text(_erro!, key: const Key('cofre_erro'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Color(0xFFFF8FA3), fontWeight: FontWeight.w700)),
              ),
          ]);
        },
      ),
    );
  }

  /// Um número da senha: rola enquanto espera e trava (fica dourado) na sua vez.
  Widget _digito(int i, bool esperando, double trava) {
    final travou = !esperando && trava >= (i + 1) / 3;
    final n = travou ? _senha[i] : ((_espera.value * 30 + _abre.value * 90).floor() + i * 3) % 10;
    return Container(
      width: 40,
      height: 50,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: const Color(0xFF0E1630),
        border: Border.all(color: travou ? const Color(0xFFFFC83D) : const Color(0xFF3A4C86), width: 2),
        boxShadow: travou ? const [BoxShadow(color: Color(0x88FFC83D), blurRadius: 10)] : null,
      ),
      child: Text('$n', style: TextStyle(fontFamily: 'Baloo2', fontSize: 28, fontWeight: FontWeight.w900, color: travou ? const Color(0xFFFFD34D) : Colors.white54)),
    );
  }
}

class _Raios extends CustomPainter {
  _Raios({required this.cor, required this.giro, required this.centro});
  final Color cor;
  final double giro;
  final Offset centro;

  @override
  void paint(Canvas c, Size s) {
    final r = s.longestSide;
    final p = Paint()..color = cor.withValues(alpha: 0.16);
    for (var i = 0; i < 12; i++) {
      final a = giro + i * math.pi / 6;
      final path = Path()
        ..moveTo(centro.dx, centro.dy)
        ..lineTo(centro.dx + math.cos(a - 0.12) * r, centro.dy + math.sin(a - 0.12) * r)
        ..lineTo(centro.dx + math.cos(a + 0.12) * r, centro.dy + math.sin(a + 0.12) * r)
        ..close();
      c.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_Raios o) => o.giro != giro || o.cor != cor;
}

/// Moedas e brilhos saindo da porta em todas as direções, caindo com gravidade.
class _Explosao extends CustomPainter {
  _Explosao({required this.t, required this.centro, required this.cor});
  final double t;
  final Offset centro;
  final Color cor;
  static final _ps = () {
    final r = math.Random(11);
    return [for (var i = 0; i < 26; i++) (r.nextDouble() * 2 * math.pi, 180 + r.nextDouble() * 220, r.nextBool(), 5 + r.nextDouble() * 7)];
  }();

  @override
  void paint(Canvas c, Size s) {
    if (t <= 0 || t >= 1) return;
    final ouro = Paint()..color = const Color(0xFFFFC83D);
    final borda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFF8A5A00);
    final brilho = Paint()..color = Color.lerp(cor, Colors.white, 0.5)!.withValues(alpha: 1 - t);
    for (final (a, v, moeda, tam) in _ps) {
      final p = centro + Offset(math.cos(a) * v * t, math.sin(a) * v * t + 260 * t * t);
      if (moeda) {
        final o = Rect.fromCenter(center: p, width: tam * 2, height: tam * 2 * (0.4 + 0.6 * math.cos(t * 12 + a).abs()));
        c.drawOval(o, ouro);
        c.drawOval(o, borda);
      } else {
        c.drawCircle(p, tam * 0.5 * (1 - t), brilho);
      }
    }
  }

  @override
  bool shouldRepaint(_Explosao o) => o.t != t;
}
