import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'cena_arte.dart' show LetraRelevo;
import 'efeitos_home.dart' show Efeitos;
import 'item_palco.dart';
import 'pecas_ouro.dart' show FecharOuro, barlow;
import 'perfil_figuras.dart' show milhar;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;

/// Pergunta antes de comprar [it] (da Loja ou da Minha Coleção). true = a pessoa confirmou.
/// [personagem] = o avatar do jogador, para ele se ver com a peça.
Future<bool> confirmarCompra(BuildContext context, Map<String, dynamic> it, int saldo, {Map? personagem, bool vestido = false}) async =>
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<bool>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => ComprarTela(item: it, saldo: saldo, personagem: personagem, vestido: vestido),
      transitionsBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    )) ??
    false;

/// A janela "Confirmar compra": o item no pedestal, a placa com o nome e as contas do saldo. Medidas em pontos da tela aprovada (1449 x 2576).
class ComprarTela extends StatefulWidget {
  const ComprarTela({super.key, required this.item, required this.saldo, this.personagem, this.vestido = false});
  final Map<String, dynamic> item;
  final int saldo;
  final Map? personagem;

  /// Quem veio de TESTAR continua se vendo com a peça; senão, o item aparece sozinho.
  final bool vestido;

  @override
  State<ComprarTela> createState() => _ComprarTelaState();
}

class _ComprarTelaState extends State<ComprarTela> with TickerProviderStateMixin {
  static const _pasta = 'assets/comprar/';

  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  late final _entra = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  bool _comecou = false;

  Map<String, dynamic> get _previa => (widget.item['previa'] as Map?)?.cast<String, dynamic>() ?? const {};
  Map get _raridade => (widget.item['raridade'] as Map?) ?? const {};
  bool get _vulcao => _previa['img'] == 'fbat_vulcao';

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
        color: const Color(0xFF162859),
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
            Expanded(child: cabe(Text(nome, style: barlow(56 * u, cor: cor ?? const Color(0xFFB6C0D0), forte: cor != null)), Alignment.centerLeft)),
            moeda(70),
            SizedBox(width: 18 * u),
            Text(milhar(valor), key: chave == null ? null : Key(chave), style: barlow(60 * u, forte: true, cor: cor ?? Colors.white).copyWith(shadows: cor == null ? null : [Shadow(color: cor.withValues(alpha: .6), blurRadius: 16 * u)])),
          ]),
        );
    Widget fio(double y) => em(224, y, 1000, 4, const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF977B3E), Color(0xFFB18D3F), Color(0xFF977B3E)]))));
    final fim = falta ? const Color(0xFFFF7A7A) : const Color(0xFFF7C549);

    return [
      em(98, 233, 1253, 2214, Semantics(label: 'Confirmar compra', header: true, child: _arte('janela'))),
      // o palco: facho de luz, pedestal e o item
      em(130, 475, 1189, 850, AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: FachoPalco(u, _vivo.value * 60, _vulcao ? const Color(0xFFFF9A3C) : const Color(0xFFFFCC63), atras: true)))),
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
          child: Stack(clipBehavior: Clip.none, children: [widget.item['kind'] == 'combo' ? em(308, 560, 833, 770, ItemPalco(animado: true, item: widget.item, personagem: widget.personagem, vestido: widget.vestido)) : em(265, 483, 919, 850, ItemPalco(animado: true, item: widget.item, personagem: widget.personagem, vestido: widget.vestido))]),
        ),
      ),
      em(130, 475, 1189, 850, IgnorePointer(child: AnimatedBuilder(animation: _vivo, builder: (_, __) => CustomPaint(painter: FachoPalco(u, _vivo.value * 60, _vulcao ? const Color(0xFFFF9A3C) : const Color(0xFFFFCC63), atras: false))))),
      // a placa
      em(410, 1325, 629, 246, _arte('placa')),
      em(470, 1345, 509, 92, LetraRelevo(nomeDoItem(widget.item), tam: 74, u: u)),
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
      em(460, rotulo.isEmpty ? 1450 : 1497, 529, 50, cabe(Text(tipoDoItem(widget.item), style: barlow(42 * u, cor: const Color(0xFFB6C0D0))))),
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
}
