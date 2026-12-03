import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cla_tema.dart';

/// Brasões com arte (na ordem da folha). São os oferecidos na criação e na edição do clã.
const brasoes = ['coroa', 'lobo', 'touro', 'aguia', 'leao', 'dragao', 'aguia_azul', 'caveira'];

/// Brasões de clãs criados antes da arte: continuam válidos, mas aparecem com o desenho de ícone.
const brasoesAntigos = ['escudo', 'espada'];

/// Arquivo da arte do brasão, ou `null` quando o id não tem arte (antigo, vazio ou desconhecido).
String? caminhoBrasao(String? id) => id != null && brasoes.contains(id) ? 'assets/cla/brasao_$id.webp' : null;

/// Arquivo da bandeira do clã, ou `null` quando o id não tem arte.
String? caminhoBandeira(String? id) => id != null && brasoes.contains(id) ? 'assets/cla/bandeira_$id.webp' : null;

IconData _icone(String? b) => switch (b) {
      'espada' => Icons.gavel_rounded,
      'coroa' => Icons.workspace_premium_rounded,
      'lobo' => Icons.pets_rounded,
      'dragao' => Icons.local_fire_department_rounded,
      _ => Icons.shield_rounded,
    };

/// Brasão do clã: a arte quando existe; senão (ou se o arquivo falhar) o círculo roxo com ícone.
class BrasaoClan extends StatelessWidget {
  const BrasaoClan({super.key, required this.brasao, this.tamanho = 48});
  final String? brasao;
  final double tamanho;

  Widget _reserva() => Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [ClaCores.roxo, Color(0xFF3A1F9E)]), border: Border.all(color: ClaCores.ouro, width: 2)),
        child: Icon(_icone(brasao), color: ClaCores.ouroClaro, size: tamanho * .55),
      );

  @override
  Widget build(BuildContext context) {
    final arte = caminhoBrasao(brasao);
    if (arte == null) return _reserva();
    return SizedBox(
      width: tamanho,
      height: tamanho * 1.25,
      child: Image.asset(arte, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Center(child: _reserva())),
    );
  }
}

/// Bandeira (estandarte) do clã: a arte quando existe; senão um cartão roxo com o brasão no meio.
class BandeiraClan extends StatelessWidget {
  const BandeiraClan({super.key, required this.brasao, this.altura = 120});
  final String? brasao;
  final double altura;

  Widget _reserva() => Container(
        width: altura * .55,
        height: altura,
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(colors: [ClaCores.painel2, ClaCores.painel], begin: Alignment.topCenter, end: Alignment.bottomCenter), border: Border.all(color: ClaCores.ouro, width: 2)),
        child: BrasaoClan(brasao: brasao, tamanho: altura * .32),
      );

  @override
  Widget build(BuildContext context) {
    final arte = caminhoBandeira(brasao);
    if (arte == null) return _reserva();
    return Image.asset(arte, height: altura, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _reserva());
  }
}

/// Medalha da posição no ranking: 1 a 6 com arte; qualquer outro valor (0, negativo, 7 ou mais) é um hexágono com o número.
class MedalhaRank extends StatelessWidget {
  const MedalhaRank({super.key, required this.posicao, this.tamanho = 44});
  final int posicao;
  final double tamanho;

  Widget _hexagono() => CustomPaint(
        size: Size.square(tamanho),
        painter: _HexagonoPainter(),
        child: SizedBox(
          width: tamanho,
          height: tamanho,
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: EdgeInsets.all(tamanho * .2), child: Text('$posicao', style: TextStyle(color: ClaCores.ouroClaro, fontWeight: FontWeight.w900, fontSize: tamanho * .38))))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final comArte = posicao >= 1 && posicao <= 6;
    return Semantics(
      label: '${posicao}º lugar',
      excludeSemantics: true,
      child: SizedBox(
        width: tamanho,
        height: tamanho,
        child: comArte ? Image.asset('assets/cla/medalha_$posicao.webp', fit: BoxFit.contain, errorBuilder: (_, __, ___) => _hexagono()) : _hexagono(),
      ),
    );
  }
}

class _HexagonoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    final caminho = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? caminho.moveTo(p.dx, p.dy) : caminho.lineTo(p.dx, p.dy);
    }
    caminho.close();
    canvas.drawPath(caminho, Paint()..color = ClaCores.painel2);
    canvas.drawPath(caminho, Paint()..color = ClaCores.ouro..style = PaintingStyle.stroke..strokeWidth = 2);
  }


  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Faixa de abertura: a arte do urso rei e da muralha em cima (esmaecendo para o fundo escuro) e o `child` logo abaixo, sobre fundo liso — assim o texto
/// nunca cobre o rosto do urso, em telas estreitas também.
class ClaBanner extends StatelessWidget {
  const ClaBanner({super.key, required this.child, this.altura = 150, this.imagem = 'assets/cla/urso_muralha.webp'});
  final Widget child;
  final double altura;
  final String imagem;

  /// Proporção da arte (981×416): a altura acompanha a largura para a imagem não ser cortada em tablet, com teto de 340 px.
  static const _proporcao = 981 / 416;
  static const _alturaMaxima = 340.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: ClaCores.ouro.withValues(alpha: .6)), color: ClaCores.painel2),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, caixa) {
        final largura = caixa.maxWidth.isFinite ? caixa.maxWidth : 360.0;
        if (largura >= 600) {
          // tablet: faixa baixa com o texto à esquerda e o urso à direita (como na referência)
          final alt = (largura / 2.9).clamp(220.0, 320.0).toDouble();
          final larguraArte = (alt * _proporcao).clamp(0.0, largura * .62).toDouble();
          return Stack(children: [
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: larguraArte,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset(imagem, fit: BoxFit.cover, alignment: Alignment.centerRight, errorBuilder: (_, __, ___) => const ColoredBox(color: ClaCores.painel2)),
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [ClaCores.painel2, Color(0x001F1842)], stops: [0, .35], begin: Alignment.centerLeft, end: Alignment.centerRight))),
              ]),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: alt),
              child: Padding(
                padding: EdgeInsets.fromLTRB(28, 20, larguraArte * .8, 20),
                child: Align(alignment: Alignment.centerLeft, child: child),
              ),
            ),
          ]);
        }
        final h = (largura / _proporcao).clamp(altura, _alturaMaxima < altura ? altura : _alturaMaxima).toDouble();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: h,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(imagem, fit: BoxFit.cover, alignment: Alignment.topRight, errorBuilder: (_, __, ___) => const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [ClaCores.painel2, ClaCores.fundo], begin: Alignment.topLeft, end: Alignment.bottomRight)))),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x00171230), Color(0xFF1F1842)], stops: [.55, 1], begin: Alignment.topCenter, end: Alignment.bottomCenter))),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: child),
        ]);
      }),
    );
  }
}
