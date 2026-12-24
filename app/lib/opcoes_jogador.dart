import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'pecas_ouro.dart' show FecharOuro;
import 'perfil.dart' show imagemAvatar;
import 'perfil_pecas.dart' show TextoOuro, rubik;

/// O desenho dentro do círculo de cada botão da janela.
enum SinalOpcao { bandeira, pessoa, sair, bloquear, balao, risco, outro }

/// Um botão da janela: devolve [id] quando é tocado.
typedef OpcaoJogador = ({String id, SinalOpcao sinal, String titulo, String texto, bool perigo});

/// A janela de opções por cima do perfil de um jogador: o rosto dele em cima, o nome e os botões. Devolve o `id` do botão tocado, ou nulo se fechou.
/// Com [pergunta], serve para escolher o motivo da denúncia: botões mais baixos, sem a segunda linha.
Future<String?> abrirOpcoesJogador(BuildContext context, Map jogador, List<OpcaoJogador> opcoes, {String? pergunta}) => showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0x99040A16),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: filho)),
      pageBuilder: (_, a, __) => BackdropFilter(filter: ImageFilter.blur(sigmaX: 1.8, sigmaY: 1.8), child: _Opcoes(jogador, opcoes, pergunta)),
    );

const _ouro = [Color(0xFFE6CB7F), Color(0xFFA57F42)], _vermelho = [Color(0xFFF7685F), Color(0xFFC93238)];

class _Opcoes extends StatelessWidget {
  const _Opcoes(this.jogador, this.opcoes, this.pergunta);
  final Map jogador;
  final List<OpcaoJogador> opcoes;
  final String? pergunta;

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), sobra = MediaQuery.paddingOf(context), motivos = pergunta != null;
    // medidas da arte aprovada, em 923 de largura
    final alt = motivos ? 118.0 : 176.0, vao = motivos ? 20.0 : 30.0, comeco = motivos ? 456.0 : 418.0, corpo = comeco + (alt + vao) * opcoes.length - vao + 206;
    const rosto = 287.0, sobe = 140.0;
    final e = math.min(math.min(tela.width, 560) / 923, (tela.height - sobra.vertical - 24) / (corpo + sobe));
    Widget canto(bool direita, bool baixo) => Positioned(
          left: direita ? null : 9 * e,
          right: direita ? 9 * e : null,
          top: baixo ? null : 8 * e,
          bottom: baixo ? 8 * e : null,
          child: Transform.flip(flipX: direita, flipY: !baixo, child: Image.asset('assets/amigos/canto_janela.webp', width: 61 * e, filterQuality: FilterQuality.medium)),
        );
    return SafeArea(
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: 923 * e,
              height: (corpo + sobe) * e,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: 50 * e,
                  top: sobe * e,
                  width: 823 * e,
                  height: corpo * e,
                  child: Container(
                    padding: EdgeInsets.all(5 * e),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30 * e),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _ouro),
                      boxShadow: [BoxShadow(color: const Color(0xB3040A16), blurRadius: 40 * e, spreadRadius: 6 * e)],
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(25 * e), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF183251), Color(0xFF14243F), Color(0xFF0C172F)])),
                      child: Stack(children: [
                        Positioned.fill(child: CustomPaint(painter: _FioDentro(e))),
                        for (final d in const [false, true]) for (final b in const [false, true]) canto(d, b),
                      ]),
                    ),
                  ),
                ),
                Positioned(
                  left: 110 * e,
                  right: 110 * e,
                  top: (sobe + 184) * e,
                  child: Column(children: [
                    SizedBox(height: 70 * e, child: FittedBox(fit: BoxFit.scaleDown, child: Text('${jogador['nome']}', maxLines: 1, style: rubik(60 * e, p: FontWeight.w700, sombra: [Shadow(color: const Color(0xB3C79A4B), blurRadius: 3 * e, offset: Offset(0, 1.5 * e)), Shadow(color: const Color(0x99040A16), blurRadius: 6 * e, offset: Offset(0, 4 * e))])))),
                    SizedBox(height: 8 * e),
                    SizedBox(height: 44 * e, child: FittedBox(fit: BoxFit.scaleDown, child: Text('@${jogador['usuario']}', maxLines: 1, style: rubik(37 * e, cor: const Color(0xFF5B9FE0))))),
                    SizedBox(height: 49 * e),
                    Container(height: 3 * e, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x00D9B868), Color(0xFFD9B868), Color(0x00D9B868)]))),
                    if (motivos) SizedBox(height: 98 * e, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: TextoOuro(pergunta!, tam: 40 * e)))),
                  ]),
                ),
                for (final (i, o) in opcoes.indexed) Positioned(left: 102 * e, top: (sobe + comeco + i * (alt + vao)) * e, width: 719 * e, height: alt * e, child: _Botao(o, e, alt)),
                Positioned(left: 340 * e, bottom: 55 * e, width: 243 * e, height: 95 * e, child: _Voltar(e)),
                Positioned(left: (461.5 - rosto / 2) * e, top: 0, width: rosto * e, height: rosto * e, child: _Rosto(jogador['avatar_img'], e)),
                Positioned(left: 816 * e, top: (sobe - 36) * e, child: FecharOuro(key: const Key('op_fechar'), u: e, tam: 88)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rosto extends StatelessWidget {
  const _Rosto(this.img, this.e);
  final Object? img;
  final double e;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(10 * e),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6D77F), Color(0xFFCB9640)]),
          boxShadow: [BoxShadow(color: const Color(0x99040A16), blurRadius: 18 * e, offset: Offset(0, 6 * e))],
        ),
        child: Container(
          padding: EdgeInsets.all(2.5 * e),
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF9A6C2A)),
          child: ClipOval(
            child: DecoratedBox(
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF0CF74), Color(0xFFDDAE50), Color(0xFFB9802F)])),
              child: imagemAvatar(img),
            ),
          ),
        ),
      );
}

/// Placa de borda dupla (dourada ou vermelha), a mesma dos botões e do Voltar.
BoxDecoration _fora(List<Color> borda, double r, double e, {bool brilha = false}) => BoxDecoration(
      borderRadius: BorderRadius.circular(r * e),
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: borda),
      boxShadow: [if (brilha) BoxShadow(color: const Color(0x73F0484A), blurRadius: 20 * e) else BoxShadow(color: const Color(0x66040A16), blurRadius: 10 * e, offset: Offset(0, 5 * e))],
    );

class _Botao extends StatelessWidget {
  const _Botao(this.o, this.e, this.alt);
  final OpcaoJogador o;
  final double e, alt;

  @override
  Widget build(BuildContext context) {
    final borda = o.perigo ? _vermelho : _ouro, roda = alt > 150 ? 109.0 : 84.0;
    return Semantics(
      button: true,
      label: o.titulo,
      child: GestureDetector(
        key: Key('op_${o.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(o.id),
        child: Container(
          padding: EdgeInsets.all(4.5 * e),
          decoration: _fora(borda, 26, e, brilha: o.perigo),
          child: Container(
            padding: EdgeInsets.all(6.5 * e),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(21.5 * e),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: o.perigo ? const [Color(0xFF57222B), Color(0xFF41161F)] : const [Color(0xFF183757), Color(0xFF13203F)]),
            ),
            child: Container(
              padding: EdgeInsets.only(left: (alt > 150 ? 24 : 18) * e, right: 18 * e),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * e), border: Border.all(color: o.perigo ? const Color(0xB3A83A3F) : const Color(0x66698099), width: 2.5 * e)),
              child: Row(children: [
                Container(
                  width: roda * e,
                  height: roda * e,
                  padding: EdgeInsets.all(4 * e),
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: borda)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: o.perigo ? const [Color(0xFF52202A), Color(0xFF45171F)] : const [Color(0xFF17375B), Color(0xFF122448)])),
                    child: CustomPaint(painter: _Sinal(o.sinal, borda)),
                  ),
                ),
                SizedBox(width: 29 * e),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: o.perigo ? Text(o.titulo, maxLines: 1, style: rubik(43.5 * e, p: FontWeight.w600, cor: const Color(0xFFF7685F))) : TextoOuro(o.titulo, tam: (o.texto.isEmpty ? 36 : 43.5) * e),
                    ),
                    if (o.texto.isNotEmpty) ...[
                      SizedBox(height: 7 * e),
                      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(o.texto, maxLines: 1, style: rubik(28.4 * e, cor: const Color(0xFFA9B4C3)))),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Voltar extends StatelessWidget {
  const _Voltar(this.e);
  final double e;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          key: const Key('op_voltar'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            padding: EdgeInsets.all(4 * e),
            decoration: _fora(_ouro, 22, e),
            child: Container(
              padding: EdgeInsets.all(4.5 * e),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18 * e), color: const Color(0xFF13294A)),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14 * e), border: Border.all(color: const Color(0xFF31598A), width: 2.5 * e), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B4269), Color(0xFF12274A)])),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text('Voltar', style: rubik(37.5 * e, p: FontWeight.w600))),
              ),
            ),
          ),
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
      ..color = const Color(0x8CB29256)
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

class _Sinal extends CustomPainter {
  const _Sinal(this.sinal, this.cores);
  final SinalOpcao sinal;
  final List<Color> cores;

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), r = z.width / 100; // desenhado numa roda de 100
    final cor = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(Rect.fromCircle(center: o, radius: 34 * r));
    final cheio = Paint()..shader = cor;
    Paint traco(double l) => Paint()
      ..shader = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = l * r
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset p(double x, double y) => o + Offset(x * r, y * r);
    void linha(Offset a, Offset b, double l) => c.drawLine(a, b, traco(l));
    switch (sinal) {
      case SinalOpcao.bandeira:
        linha(p(-19, -22), p(-19, 23), 5);
        c.drawPath(
          Path()
            ..moveTo(p(-13, -21).dx, p(-13, -21).dy)
            ..cubicTo(p(-2, -25).dx, p(-2, -25).dy, p(8, -14).dx, p(8, -14).dy, p(24, -20).dx, p(24, -20).dy)
            ..lineTo(p(24, 9).dx, p(24, 9).dy)
            ..cubicTo(p(8, 15).dx, p(8, 15).dy, p(-2, 5).dx, p(-2, 5).dy, p(-13, 9).dx, p(-13, 9).dy)
            ..close(),
          cheio,
        );
      case SinalOpcao.pessoa:
        c.drawCircle(p(0, -12), 12 * r, cheio);
        c.drawRRect(RRect.fromRectAndCorners(Rect.fromPoints(p(-21, 4), p(21, 23)), topLeft: Radius.circular(14 * r), topRight: Radius.circular(14 * r), bottomLeft: Radius.circular(3 * r), bottomRight: Radius.circular(3 * r)), cheio);
      case SinalOpcao.sair:
        c.drawCircle(p(-8, -12), 12 * r, cheio);
        c.drawRRect(RRect.fromRectAndCorners(Rect.fromPoints(p(-29, 4), p(13, 23)), topLeft: Radius.circular(14 * r), topRight: Radius.circular(14 * r), bottomLeft: Radius.circular(3 * r), bottomRight: Radius.circular(3 * r)), cheio);
        linha(p(13, -3), p(27, -3), 5);
      case SinalOpcao.bloquear:
        c.drawCircle(o, 25 * r, traco(7));
        linha(p(-17, -17), p(17, 17), 7);
      case SinalOpcao.balao:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromPoints(p(-25, -21), p(25, 13)), Radius.circular(9 * r)), cheio);
        c.drawPath(Path()..addPolygon([p(-14, 10), p(2, 10), p(-14, 25)], true), cheio);
      case SinalOpcao.risco:
        c.drawPath(Path()..addPolygon([p(0, -23), p(25, 20), p(-25, 20)], true), traco(6));
        linha(p(0, -7), p(0, 5), 6);
        c.drawCircle(p(0, 13), 3.4 * r, cheio);
      case SinalOpcao.outro:
        for (final x in const [-17.0, 0.0, 17.0]) {
          c.drawCircle(p(x, 0), 5.5 * r, cheio);
        }
    }
  }

  @override
  bool shouldRepaint(_Sinal o) => o.sinal != sinal || o.cores != cores;
}
