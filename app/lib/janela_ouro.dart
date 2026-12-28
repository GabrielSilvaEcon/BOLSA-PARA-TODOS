import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'perfil_pecas.dart' show rubik;
import 'toque.dart';

/// As peças das janelas azuis de moldura dourada (Opções do jogador e Confirmação). Tudo em pontos de 923 de largura: `e` = o tamanho de um ponto.
const ouroJanela = [Color(0xFFEDC860), Color(0xFFC58E35)], vermelhoJanela = [Color(0xFFF7685F), Color(0xFFC93238)];

/// A moldura dourada com o fio por dentro e os cantos trabalhados.
class MolduraJanela extends StatelessWidget {
  const MolduraJanela({super.key, required this.e, this.child});
  final double e;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(5 * e),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30 * e),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ouroJanela),
          boxShadow: [BoxShadow(color: const Color(0xB3040A16), blurRadius: 40 * e, spreadRadius: 6 * e)],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(25 * e), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E4084), Color(0xFF1D3976), Color(0xFF132C68)])),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _FioDentro(e))),
            for (final direita in const [false, true])
              for (final baixo in const [false, true])
                Positioned(
                  left: direita ? null : 9 * e,
                  right: direita ? 9 * e : null,
                  top: baixo ? null : 8 * e,
                  bottom: baixo ? 8 * e : null,
                  child: Transform.flip(flipX: direita, flipY: !baixo, child: Image.asset('assets/amigos/canto_janela.webp', width: 61 * e, filterQuality: FilterQuality.medium)),
                ),
            if (child != null) child!,
          ]),
        ),
      );
}

/// O fio fino por dentro da moldura, que para antes dos cantos trabalhados.
class _FioDentro extends CustomPainter {
  const _FioDentro(this.e);
  final double e;

  @override
  void paint(Canvas c, Size z) {
    final p = Paint()
      ..color = const Color(0x8CCD9D43)
      ..strokeWidth = 2.5 * e;
    final m = 11.5 * e, x = 70 * e;
    c.drawLine(Offset(x, m), Offset(z.width - x, m), p);
    c.drawLine(Offset(x, z.height - m), Offset(z.width - x, z.height - m), p);
    c.drawLine(Offset(m, x + 6 * e), Offset(m, z.height - x - 6 * e), p);
    c.drawLine(Offset(z.width - m, x + 6 * e), Offset(z.width - m, z.height - x - 6 * e), p);
  }

  @override
  bool shouldRepaint(_FioDentro o) => o.e != e;
}

/// A borda de fora dos botões da janela; com [brilha], o vermelho acende em volta.
BoxDecoration bordaJanela(List<Color> borda, double r, double e, {bool brilha = false}) => BoxDecoration(
      borderRadius: BorderRadius.circular(r * e),
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: borda),
      boxShadow: [if (brilha) BoxShadow(color: const Color(0x73F0484A), blurRadius: 20 * e) else BoxShadow(color: const Color(0x66040A16), blurRadius: 10 * e, offset: Offset(0, 5 * e))],
    );

/// Botão azul de borda dourada ou, com [perigo], vermelho. Ocupa o espaço que receber.
class BotaoJanela extends StatelessWidget {
  const BotaoJanela(this.t, {super.key, required this.e, this.tam = 48, this.perigo = false, required this.aoTocar});
  final String t;
  final double e, tam;
  final bool perigo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Toque(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: Container(
            padding: EdgeInsets.all(4.5 * e),
            decoration: bordaJanela(perigo ? const [Color(0xFFFF6E6B), Color(0xFFCB262C)] : ouroJanela, 25, e, brilha: perigo),
            child: Container(
              padding: EdgeInsets.all(5 * e),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20.5 * e), color: perigo ? const Color(0xFF6B1218) : const Color(0xFF18397F)),
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: 10 * e),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15.5 * e),
                  border: Border.all(color: perigo ? const Color(0xFFE23A3C) : const Color(0xFF2F56A0), width: 2.5 * e),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: perigo ? const [Color(0xFFD03131), Color(0xFF84161A)] : const [Color(0xFF1C4797), Color(0xFF173980)]),
                ),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: rubik(tam * e, p: FontWeight.w600, sombra: [Shadow(color: const Color(0x80040A16), blurRadius: 4 * e, offset: Offset(0, 3 * e))]))),
              ),
            ),
          ),
        ),
      );
}
