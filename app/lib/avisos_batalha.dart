import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

/// Os avisos da batalha, com a arte aprovada (assets/avisos): os quatro grandes, que tomam a largura da tela, e as barrinhas com símbolo.
enum AvisoGrande {
  retaFinal('reta_final', 1352, 312, 'Reta final: lucro 2x no placar'),
  fechado('fechado', 1207, 334, 'Mercado fechado!'),
  combo('combo', 1211, 344, 'Combo!', (318 - 94.3, 812 - 612.8, 806 - 94.3, 868 - 612.8)),
  setup('setup', 1248, 316, 'Setup ativado', (318 - 62.3, 1087 - 906.8, 806 - 62.3, 1143 - 906.8));

  const AvisoGrande(this.arte, this.larg, this.alt, this.fala, [this.placa]);
  final String arte, fala;
  final double larg, alt;

  /// Onde fica a plaquinha de texto, em pontos da arte aprovada (1 ponto = 1,288 pixel do arquivo).
  final (double, double, double, double)? placa;
}

/// Um dos avisos grandes parado; quem chama cuida da animação. [texto] vai na plaquinha (COMBO! e SETUP ATIVADO).
class FaixaGrande extends StatelessWidget {
  const FaixaGrande(this.tipo, {super.key, this.texto = ''});
  final AvisoGrande tipo;
  final String texto;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final w = min(bc.maxWidth, 460.0), k = w * 1.288 / tipo.larg, p = tipo.placa;
        return Semantics(
          label: [tipo.fala, if (texto.isNotEmpty) texto].join(': '),
          excludeSemantics: true,
          child: SizedBox(
            width: w,
            height: w * tipo.alt / tipo.larg,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: Image.asset('assets/avisos/${tipo.arte}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              if (p != null && texto.isNotEmpty)
                Positioned(
                  left: p.$1 * k,
                  top: p.$2 * k,
                  width: (p.$3 - p.$1) * k,
                  height: (p.$4 - p.$2) * k,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(texto, maxLines: 1, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 36 * k, height: 1.1, color: Colors.white)),
                    ),
                  ),
                ),
            ]),
          ),
        );
      });
}

/// Entra da direita, para no meio e sai pela esquerda (como um letreiro de jogo).
class FaixaQuePassa extends StatelessWidget {
  const FaixaQuePassa({super.key, required this.child, this.ms = 2100});
  final Widget child;
  final int ms;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: ms),
        builder: (_, t, c) {
          final entra = Curves.easeOutBack.transform((t / 0.18).clamp(0.0, 1.0));
          final sai = Curves.easeIn.transform(((t - 0.85) / 0.15).clamp(0.0, 1.0));
          final w = MediaQuery.sizeOf(context).width, pulsa = 1 + 0.025 * sin(t * 8 * pi) * (1 - sai);
          return Transform.translate(offset: Offset((1 - entra) * w - sai * w, 0), child: Transform.scale(scale: pulsa, child: c));
        },
        child: child,
      );
}

/// Bate na tela grande, treme e some.
class FaixaQueBate extends StatelessWidget {
  const FaixaQueBate({super.key, required this.child, this.ms = 2100});
  final Widget child;
  final int ms;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: ms),
        builder: (_, t, c) {
          final cai = Curves.easeInCubic.transform((t / 0.09).clamp(0.0, 1.0));
          final treme = t < 0.09 ? 0.0 : exp(-(t - 0.09) * 16) * sin((t - 0.09) * 110);
          final sai = ((t - 0.88) / 0.12).clamp(0.0, 1.0);
          return Opacity(
            opacity: (cai * (1 - sai)).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(treme * 9, 0),
              child: Transform.rotate(angle: treme * 0.035, child: Transform.scale(scale: 2.4 - 1.4 * cai + 0.12 * sai, child: c)),
            ),
          );
        },
        child: child,
      );
}

/// O símbolo e a cor de cada barrinha.
enum TipoAviso { raio, sobe, alvo, desce, escudo, fogo, pare, coroa, sirene, aviso }

/// Barrinha de aviso: o símbolo no hexágono e o texto (até duas linhas) no vidro escuro. O meio da arte estica com a largura.
class BarraAviso extends StatelessWidget {
  const BarraAviso(this.tipo, this.texto, {super.key, this.titulo});
  final TipoAviso tipo;
  final String texto;
  final String? titulo;

  static const alt = 58.0;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: [if (titulo != null) titulo!, texto].join(' '),
        excludeSemantics: true,
        child: Container(
          height: alt,
          constraints: const BoxConstraints(minWidth: 208, maxWidth: 420),
          padding: const EdgeInsets.fromLTRB(58, 7, 22, 6),
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/avisos/${tipo.name}.webp'),
              scale: 3,
              centerSlice: const Rect.fromLTRB(57, 27, 133, 33), // já na escala
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
            ),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (titulo != null) Text(titulo!, maxLines: 1, textScaler: TextScaler.noScaling, style: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 15, height: 1.15, color: Color(0xFFFFD663))),
            Text(texto, maxLines: titulo == null ? 2 : 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w600, fontSize: 14.5, height: 1.15, color: Colors.white)),
          ]),
        ),
      );
}

/// Tira o emoji do começo: na barrinha o símbolo já é a arte.
String semEmoji(String t) => t.replaceFirst(RegExp(r'^[^\p{L}\p{N}]+', unicode: true), '');

/// Letra de letreiro: degradê com contorno escuro e brilho em volta (a contagem final e o "+N%").
class LetraDeOuro extends StatelessWidget {
  const LetraDeOuro(this.t, {super.key, required this.tam, this.cores = const [Color(0xFFFFF3B8), Color(0xFFFFCA3D), Color(0xFFEB9816)], this.contorno = const Color(0xFF3A1E00), this.brilho = const Color(0xFFFFB01F)});
  final String t;
  final double tam;
  final List<Color> cores;
  final Color contorno, brilho;

  @override
  Widget build(BuildContext context) {
    TextStyle e({Paint? tinta, List<Shadow>? s}) => TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: tam, height: 1.05, letterSpacing: -tam * 0.02, foreground: tinta, color: tinta == null ? Colors.white : null, shadows: s);
    return Stack(alignment: Alignment.center, children: [
      ExcludeSemantics(
        child: Text(t,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: e(
                tinta: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = tam * 0.13
                  ..strokeJoin = StrokeJoin.round
                  ..color = contorno,
                s: [Shadow(color: brilho.withValues(alpha: 0.85), blurRadius: tam * 0.32), Shadow(color: const Color(0xAA000000), offset: Offset(0, tam * 0.06))])),
      ),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(r),
        // a cedilha passa da linha: sem esta sobra o degradê a cortava
        child: Padding(padding: EdgeInsets.symmetric(vertical: t.contains('Ç') ? tam * .16 : 0), child: Text(t, maxLines: 1, textScaler: TextScaler.noScaling, style: e())),
      ),
    ]);
  }
}
