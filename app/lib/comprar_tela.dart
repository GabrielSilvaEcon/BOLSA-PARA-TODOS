import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'cena_arte.dart' show LetraRelevo;
import 'efeitos_home.dart' show Efeitos;
import 'loja.dart' show PreviaItem;
import 'pecas_ouro.dart' show FecharOuro, barlow;
import 'perfil_figuras.dart' show milhar;
import 'personagem/cenario.dart' show MiniCenario;
import 'personagem/personagem.dart';
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;

/// Pergunta antes de comprar [it] (da Loja ou da Minha Coleção). true = a pessoa confirmou.
/// [personagem] = o avatar do jogador, para ele se ver com a peça.
Future<bool> confirmarCompra(BuildContext context, Map<String, dynamic> it, int saldo, {Map? personagem}) async =>
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<bool>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => ComprarTela(item: it, saldo: saldo, personagem: personagem),
      transitionsBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    )) ??
    false;

/// A janela "Confirmar compra": o item no pedestal, a placa com o nome e as contas do saldo. Medidas em pontos da tela aprovada (1449 x 2576).
class ComprarTela extends StatefulWidget {
  const ComprarTela({super.key, required this.item, required this.saldo, this.personagem});
  final Map<String, dynamic> item;
  final int saldo;
  final Map? personagem;

  @override
  State<ComprarTela> createState() => _ComprarTelaState();
}

class _ComprarTelaState extends State<ComprarTela> with TickerProviderStateMixin {
  static const _pasta = 'assets/comprar/';

  /// Os fundos que têm maquete própria para pôr em cima do pedestal.
  static const _miniaturas = {'fbat_cidade': 'cidade', 'fbat_espaco': 'espaco', 'fbat_wallstreet': 'wallstreet'};
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  late final _entra = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  bool _comecou = false;

  Map<String, dynamic> get _previa => (widget.item['previa'] as Map?)?.cast<String, dynamic>() ?? const {};
  Map get _raridade => (widget.item['raridade'] as Map?) ?? const {};
  String get _kind => '${widget.item['kind']}';
  bool get _vulcao => _previa['img'] == 'fbat_vulcao';

  /// O nome sem o tipo na frente: a linha de baixo da placa já diz o que é.
  String get _nome {
    final n = '${widget.item['nome']}', tipo = switch (_kind) { 'fundo_batalha' => 'Fundo ', 'velas' => 'Candles ', _ => '' };
    return (tipo.isNotEmpty && n.startsWith(tipo) ? n.substring(tipo.length) : n).toUpperCase();
  }

  String get _tipo => switch (_kind) {
        'fundo_batalha' => 'Fundo de batalha',
        'velas' => 'Cor do gráfico na batalha',
        'avatar' => _previa['campo'] == 'cenario' ? 'Cenário do perfil' : 'Peça do avatar',
        _ => '${widget.item['desc'] ?? ''}',
      };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    if (Efeitos.ligados(context)) {
      _vivo.repeat();
      _entra.forward();
    } else {
      _entra.value = 1;
    }
  }

  @override
  void dispose() {
    _vivo.dispose();
    _entra.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0A1020),
        child: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, bc) {
            // a janela vai do X (197) à moldura de baixo (2447); a loja do fundo é mais alta que a arte, para os celulares compridos
            final w = bc.maxWidth, h = bc.maxHeight, pad = MediaQuery.paddingOf(context), util = h - pad.top - pad.bottom;
            final meio = pad.top + util / 2;
            final u = min(w / 1449, util / 2300), y0 = meio - 1322 * u, f = max(w / 1449, max(meio / 1604, (h - meio) / 1536));
            final sala = _arte('fundo');
            return ClipRect(
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: (w - 1449 * f) / 2,
                  top: meio - 1604 * f,
                  width: 1449 * f,
                  height: 3140 * f,
                  child: RepaintBoundary(child: f < u * 1.12 ? sala : ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: sala)),
                ),
                Positioned(
                  left: (w - 1449 * u) / 2,
                  top: y0,
                  width: 1449 * u,
                  height: 2576 * u,
                  child: AnimatedBuilder(
                    animation: _entra,
                    builder: (_, filho) => Transform.scale(scale: .92 + .08 * Curves.easeOutBack.transform((_entra.value / .6).clamp(0.0, 1.0)), child: filho),
                    child: Stack(clipBehavior: Clip.none, children: _pecas(u)),
                  ),
                ),
              ]),
            );
          }),
        ),
      );

  Widget _arte(String a) => Image.asset('$_pasta$a.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium);

  List<Widget> _pecas(double u) {
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
    final preco = ((widget.item['preco'] as num?) ?? 0).toInt(), falta = preco > widget.saldo;
    final corR = Color.lerp(corDoServidor(_raridade['cor']), Colors.black, .22)!, rotulo = '${_raridade['rotulo'] ?? ''}'.toUpperCase();
    final sombra = [Shadow(color: const Color(0x99000000), offset: Offset(0, 3 * u), blurRadius: 5 * u)];
    Widget cabe(Widget f, [Alignment a = Alignment.center]) => FittedBox(fit: BoxFit.scaleDown, alignment: a, child: f);
    Widget moeda(double t) => Image.asset('assets/moedas/tc.webp', width: t * u, height: t * u, filterQuality: FilterQuality.medium);

    Widget linha(double y, String nome, int valor, {Color? cor, String? chave}) => em(
          224,
          y - 48,
          1000,
          96,
          Row(children: [
            Expanded(child: cabe(Text(nome, style: barlow(56 * u, cor: cor ?? const Color(0xFFA9B4C6), forte: cor != null)), Alignment.centerLeft)),
            moeda(70),
            SizedBox(width: 18 * u),
            Text(milhar(valor), key: chave == null ? null : Key(chave), style: barlow(60 * u, forte: true, cor: cor ?? Colors.white).copyWith(shadows: cor == null ? null : [Shadow(color: cor.withValues(alpha: .6), blurRadius: 16 * u)])),
          ]),
        );
    Widget fio(double y) => em(224, y, 1000, 4, const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF7A673F), Color(0xFF8C7647), Color(0xFF7A673F)]))));
    final fim = falta ? const Color(0xFFFF7A7A) : const Color(0xFFF3CB69);

    return [
      em(98, 233, 1253, 2214, Semantics(label: 'Confirmar compra', header: true, child: _arte('janela'))),
      // o palco: facho de luz, pedestal e o item
      em(130, 475, 1189, 850, AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: _Facho(u, _vivo.value * 60, _vulcao ? const Color(0xFFFF9A3C) : const Color(0xFFFFD98A), atras: true)))),
      em(195, 1035, 1059, 498, _arte('pedestal')),
      em(444, 1105, 560, 110, const FittedBox(fit: BoxFit.fill, child: SizedBox.square(dimension: 100, child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0xCC04070E), Color(0x9904070E), Color(0x0004070E)], stops: [0, .5, 1])))))),
      Positioned(
        left: 0,
        top: 0,
        width: 1449 * u,
        height: 1400 * u,
        child: AnimatedBuilder(
          animation: _entra,
          builder: (_, filho) {
            final k = ((_entra.value - .25) / .75).clamp(0.0, 1.0);
            return Opacity(opacity: (k * 2).clamp(0.0, 1.0), child: Transform.scale(scale: .7 + .3 * Curves.easeOutBack.transform(k), alignment: const Alignment(0, .7), child: filho));
          },
          child: Stack(clipBehavior: Clip.none, children: [_item(u, em)]),
        ),
      ),
      em(130, 475, 1189, 850, IgnorePointer(child: AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: _Facho(u, _vivo.value * 60, _vulcao ? const Color(0xFFFF9A3C) : const Color(0xFFFFD98A), atras: false))))),
      // a placa
      em(410, 1325, 629, 246, _arte('placa')),
      em(470, 1345, 509, 92, LetraRelevo(_nome, tam: 74, u: u)),
      if (rotulo.isNotEmpty) ...[
        em(505, 1463, 439, 4, DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [corR.withValues(alpha: 0), corR, corR, corR.withValues(alpha: 0)])))),
        em(
          560,
          1438,
          329,
          54,
          Center(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 28 * u),
              height: 54 * u,
              decoration: BoxDecoration(color: corR, borderRadius: BorderRadius.circular(27 * u)),
              child: Center(widthFactor: 1, child: Text(rotulo, style: barlow(36 * u, forte: true).copyWith(height: 1))),
            ),
          ),
        ),
      ],
      em(460, rotulo.isEmpty ? 1450 : 1497, 529, 50, cabe(Text(_tipo, style: barlow(42 * u, cor: const Color(0xFFA9B4C6))))),
      // as contas
      linha(1679, 'Preço', preco),
      fio(1740),
      linha(1805, 'Seu saldo', widget.saldo),
      fio(1866),
      em(204, 1870, 1040, 119, DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [fim.withValues(alpha: 0), fim.withValues(alpha: .26), fim.withValues(alpha: .2), fim.withValues(alpha: 0)], stops: const [0, .4, .75, 1])))),
      linha(1930, falta ? 'Faltam' : 'Saldo depois', (widget.saldo - preco).abs(), cor: fim, chave: 'comprar_resto'),
      // os botões
      em(
        199,
        2048,
        1051,
        168,
        Opacity(
          opacity: falta ? .55 : 1,
          child: BotaoResultado(
            key: const Key('comprar_sim'),
            u: u,
            alt: 168,
            cor: falta ? CorResultado.noite : CorResultado.verde,
            aoTocar: falta ? null : () => Navigator.of(context).pop(true),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(falta ? 'SALDO INSUFICIENTE' : 'COMPRAR', style: barlow(72 * u, forte: true).copyWith(shadows: sombra)),
              if (!falta) ...[SizedBox(width: 30 * u), moeda(84), SizedBox(width: 20 * u), Text(milhar(preco), style: barlow(72 * u, forte: true).copyWith(shadows: sombra))],
            ]),
          ),
        ),
      ),
      em(526, 2257, 397, 114, BotaoResultado(key: const Key('comprar_nao'), u: u, alt: 114, cor: CorResultado.noite, aoTocar: () => Navigator.of(context).pop(false), child: Text('Agora não', style: barlow(54 * u, forte: true).copyWith(shadows: sombra)))),
      em(1270, 199, 121, 121, FecharOuro(key: const Key('comprar_fechar'), u: u, tam: 121)),
    ];
  }

  /// O item em cima do pedestal: a miniatura própria, quando existe; senão o avatar com a peça, um quadro com a arte ou a prévia da Loja.
  Widget _item(double u, Widget Function(double, double, double, double, Widget) em) {
    final p = _previa;
    if (_vulcao) return em(290, 483, 869, 850, _arte('vulcao'));
    if (p['img'] == 'fbat_arena') return em(265, 712, 919, 606, FittedBox(alignment: Alignment.bottomCenter, child: Image.asset('${_pasta}arena.webp', filterQuality: FilterQuality.medium)));
    if (_miniaturas[p['img']] case final n?) {
      return em(359, 520, 731, 694, FittedBox(alignment: Alignment.bottomCenter, child: Image.asset('$_pasta$n.webp', filterQuality: FilterQuality.medium)));
    }
    final cfg = personagemDe(widget.personagem);
    if (p['tipo'] == 'avatar' && p['campo'] == 'cenario') return _quadro(u, em, FittedBox(fit: BoxFit.cover, child: SizedBox(width: 208, height: 124, child: MiniCenario('${p['peca']}', cfg: cfg))));
    if (p['img'] is String) return _quadro(u, em, Image.asset('assets/batalha/${p['img']}.webp', fit: BoxFit.cover, filterQuality: FilterQuality.medium));
    if (p['tipo'] == 'velas') return _quadro(u, em, CustomPaint(painter: _Candles(corDoServidor(p['alta']), corDoServidor(p['baixa']))));
    if (p['tipo'] == 'avatar') return em(352, 496, 745, 745, PersonagemFigura(cfg: {...cfg, '${p['campo']}': '${p['peca']}'}, tamanho: 745 * u));
    return em(464, 670, 520, 490, FittedBox(alignment: Alignment.bottomCenter, child: PreviaItem(p, tamanho: null)));
  }

  /// Um quadro de moldura dourada, em pé no pedestal.
  Widget _quadro(double u, Widget Function(double, double, double, double, Widget) em, Widget arte) => em(
        334,
        670,
        781,
        490,
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30 * u),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3D58C), Color(0xFFC79A4B), Color(0xFF8D6B3A)]),
            boxShadow: [BoxShadow(color: const Color(0xB3000000), offset: Offset(0, 14 * u), blurRadius: 24 * u)],
          ),
          child: Padding(padding: EdgeInsets.all(13 * u), child: ClipRRect(borderRadius: BorderRadius.circular(19 * u), child: SizedBox.expand(child: arte))),
        ),
      );
}

/// Um pedaço de gráfico com as cores que estão à venda.
class _Candles extends CustomPainter {
  const _Candles(this.alta, this.baixa);
  final Color alta, baixa;

  @override
  void paint(Canvas c, Size z) {
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF0B1526));
    final grade = Paint()
      ..color = const Color(0x1F8FB4E8)
      ..strokeWidth = z.height / 300;
    for (var i = 1; i < 5; i++) {
      c.drawLine(Offset(0, z.height * i / 5), Offset(z.width, z.height * i / 5), grade);
    }
    // abertura e fechamento de cada um, em partes da altura (0 = embaixo)
    const v = [(.18, .34), (.34, .27), (.27, .47), (.47, .40), (.40, .62), (.62, .50), (.50, .57), (.57, .80), (.80, .72)];
    final passo = z.width / (v.length + .6), larg = passo * .56;
    for (final (i, (a, f)) in v.indexed) {
      final x = passo * (i + .8), p = Paint()..color = f >= a ? alta : baixa, cima = z.height * (1 - max(a, f)), base = z.height * (1 - min(a, f));
      c.drawRect(Rect.fromLTRB(x - larg * .07, cima - z.height * .06, x + larg * .07, base + z.height * .05), p);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x - larg / 2, cima, x + larg / 2, base), Radius.circular(larg * .08)), p);
    }
  }

  @override
  bool shouldRepaint(_Candles o) => o.alta != alta || o.baixa != baixa;
}

/// Cor "#RRGGBB" que vem do servidor.
Color corDoServidor(Object? hex) => Color(0xFF000000 | (int.tryParse('${hex ?? ''}'.replaceFirst('#', ''), radix: 16) ?? 0x9FB2C8));

/// A luz do palco: [atras] = o facho e o brilho; senão, as brasas que sobem na frente do item.
class _Facho extends CustomPainter {
  const _Facho(this.u, this.t, this.cor, {required this.atras});
  final double u, t;
  final Color cor;
  final bool atras;

  @override
  void paint(Canvas c, Size z) {
    if (atras) {
      final facho = Path()
        ..moveTo(411 * u, 0)
        ..lineTo(778 * u, 0)
        ..lineTo(960 * u, 700 * u)
        ..lineTo(229 * u, 700 * u)
        ..close();
      c.save();
      c.clipRect(Rect.fromLTRB(-100 * u, 0, z.width + 100 * u, z.height));
      c.drawPath(facho, Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u)
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFE9D29A).withValues(alpha: .34 + .04 * sin(t * 1.3)), const Color(0x22E9D29A), const Color(0x00E9D29A)], stops: const [0, .6, 1]).createShader(Rect.fromLTWH(0, 0, z.width, 700 * u)));
      final o = Offset(594 * u, 470 * u);
      c.drawCircle(o, 480 * u, Paint()..shader = RadialGradient(colors: [cor.withValues(alpha: .3), cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: 480 * u)));
      c.restore();
      return;
    }
    final r = Random(7);
    for (var i = 0; i < 26; i++) {
      final x = r.nextDouble(), v = .05 + r.nextDouble() * .07, f = (r.nextDouble() + t * v) % 1, tam = (2.5 + r.nextDouble() * 4.5) * u, luz = sin(f * pi);
      final o = Offset((70 + x * 1050 + 22 * sin(t * .9 + i)) * u, (760 - f * 640) * u);
      c.drawCircle(o, tam * 2.4, Paint()..color = cor.withValues(alpha: .22 * luz)..maskFilter = MaskFilter.blur(BlurStyle.normal, tam * 1.6));
      c.drawCircle(o, tam, Paint()..color = Color.lerp(cor, Colors.white, .25)!.withValues(alpha: .9 * luz));
    }
  }

  @override
  bool shouldRepaint(_Facho o) => o.t != t || o.u != u || o.cor != cor;
}
