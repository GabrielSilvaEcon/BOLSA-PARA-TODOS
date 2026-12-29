import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'cena_arte.dart' show LetraRelevo;
import 'janela_ouro.dart';
import 'perfil_pecas.dart' show rubik;

/// O desenho dentro do medalhão da janela.
enum SinalConfirma { porta, expulsar, coroa, amizade, bloquear, recado, regras, nuvem, lapis }

/// "Tem certeza?": pergunta antes de uma ação séria. Devolve true quando a pessoa confirma.
/// Sem [perigo], a janela é azul (uma conferência, não um alerta).
Future<bool> perguntar(BuildContext context, {required String titulo, String texto = '', Widget Function(double e)? corpo, required String sim, String nao = 'CANCELAR', required SinalConfirma sinal, bool perigo = true}) async =>
    await _abrir<bool>(context, (_) => JanelaConfirma(titulo: titulo, sinal: sinal, corpo: corpo ?? _texto(texto), sim: sim, nao: nao, perigo: perigo)) ?? false;

/// Um recado ou uma explicação para ler: medalhão azul e um botão só. [corpo] recebe a escala; sem ele, vale o [texto].
/// Com [preso], só fecha pelo botão.
Future<void> mostrarRecado(BuildContext context, {required String titulo, String texto = '', Widget Function(double e)? corpo, String botao = 'ENTENDI', SinalConfirma sinal = SinalConfirma.recado, bool preso = false}) =>
    _abrir<bool>(context, preso: preso, (_) => JanelaConfirma(titulo: titulo, sinal: sinal, corpo: corpo ?? _texto(texto), sim: botao, preso: preso));

/// Título comprido (um nome grande, por exemplo) vira duas linhas parecidas, para não encolher demais.
List<String> _quebra(String t) {
  if (t.length <= 21 || !t.contains(' ')) return [t];
  final p = t.split(' ');
  var melhor = 1, maior = t.length;
  for (var i = 1; i < p.length; i++) {
    final m = math.max(p.take(i).join(' ').length, p.skip(i).join(' ').length);
    if (m < maior) (melhor, maior) = (i, m);
  }
  return [p.take(melhor).join(' '), p.skip(melhor).join(' ')];
}

/// Pede um texto curto. Devolve o que a pessoa escreveu ou nulo (desistiu).
Future<String?> pedirTexto(BuildContext context, {required String titulo, required String dica, required String sim, int limite = 40}) async {
  final campo = TextEditingController();
  final ok = await _abrir<bool>(
      context,
      (c) => JanelaConfirma(
            titulo: titulo,
            sinal: SinalConfirma.lapis,
            sim: sim,
            nao: 'CANCELAR',
            perigo: false,
            corpo: (e) => TextField(
              key: const Key('cf_campo'),
              controller: campo,
              autofocus: true,
              maxLength: limite,
              onSubmitted: (_) => Navigator.of(c).pop(true),
              cursorColor: ouroJanela[0],
              style: rubik(42 * e, cor: Colors.white),
              decoration: InputDecoration(
                hintText: tr(dica),
                hintStyle: rubik(40 * e, cor: const Color(0xFF899BB5)),
                counterStyle: rubik(30 * e, cor: const Color(0xFF9DABBF)),
                filled: true,
                fillColor: const Color(0xFF132E69),
                contentPadding: EdgeInsets.symmetric(horizontal: 30 * e, vertical: 30 * e),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22 * e), borderSide: BorderSide(color: const Color(0xFF9D803C), width: 3 * e)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22 * e), borderSide: BorderSide(color: ouroJanela[0], width: 4 * e)),
              ),
            ),
          ));
  final t = campo.text;
  WidgetsBinding.instance.addPostFrameCallback((_) => Future<void>.delayed(const Duration(milliseconds: 400), campo.dispose)); // a janela ainda está fechando
  return ok == true ? t : null;
}

/// O texto cinza das janelas.
TextStyle letraConfirma(double e, [double tam = 43]) => rubik(tam * e, cor: const Color(0xFFB7C1CF)).copyWith(height: 1.27);

Widget Function(double) _texto(String t) => (e) => Text(t, textAlign: TextAlign.center, style: letraConfirma(e, t.length > 140 ? 38 : 43));

Future<T?> _abrir<T>(BuildContext context, WidgetBuilder janela, {bool preso = false}) => showGeneralDialog<T>(
      context: context,
      barrierDismissible: !preso,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0xBF040A16),
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .88, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: filho)),
      pageBuilder: (c, _, __) => BackdropFilter(filter: ImageFilter.blur(sigmaX: 2.4, sigmaY: 2.4), child: janela(c)),
    );

/// A janela, em pontos da arte aprovada (923 de largura). Cresce com o texto; se não couber na tela, só o texto rola.
class JanelaConfirma extends StatelessWidget {
  const JanelaConfirma({super.key, required this.titulo, required this.sinal, required this.corpo, required this.sim, this.nao, this.preso = false, this.perigo = true});
  final String titulo, sim;
  final SinalConfirma sinal;
  final Widget Function(double e) corpo;

  /// Sem ele é só um recado: um botão só e o medalhão azul.
  final String? nao;
  final bool preso;

  /// A pergunta é sobre algo sério: medalhão e botão vermelhos.
  final bool perigo;

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), sobra = MediaQuery.paddingOf(context), teclado = MediaQuery.viewInsetsOf(context).bottom, util = tela.height - sobra.top - math.max(sobra.bottom, teclado) - 16;
    final e = math.min(math.min(tela.width, 560) / 923, util / 900), pergunta = nao != null, serio = pergunta && perigo;
    final linhas = _quebra(titulo.toUpperCase());
    const medalha = 294.0, sobe = 140.0;
    Widget botao(String t, bool valor) => SizedBox(height: 126 * e, child: BotaoJanela(t, key: Key(valor ? 'cf_sim' : 'cf_nao'), e: e, perigo: valor && serio, aoTocar: () => Navigator.of(context).pop(valor)));
    return PopScope(
      canPop: !preso,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.only(top: sobra.top, bottom: math.max(sobra.bottom, teclado)),
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: MediaQuery.withNoTextScaling(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: util, maxWidth: 821 * e),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(left: 0, right: 0, top: sobe * e, bottom: 0, child: MolduraJanela(e: e)),
                  Padding(
                    padding: EdgeInsets.fromLTRB(68 * e, (sobe + 200) * e, 68 * e, 72 * e),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        height: (linhas.length > 1 ? 172 : 100) * e,
                        child: Center(
                          child: Semantics(
                            header: true,
                            label: titulo,
                            child: ExcludeSemantics(
                              child: LetraRelevo(linhas.join('\n'),
                                  tam: 80,
                                  u: e,
                                  grossura: .07,
                                  contorno: const Color(0xFF634014),
                                  cores: const [Color(0xFFFAD96B), Color(0xFFF0BE3F), Color(0xFFD18F24)],
                                  letra: rubik(80 * e, p: FontWeight.w700)),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 27 * e),
                      Container(height: 3 * e, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x00E6B94B), Color(0xFFE6B94B), Color(0x00E6B94B)]))),
                      SizedBox(height: 53 * e),
                      Flexible(child: SingleChildScrollView(child: SizedBox(width: double.infinity, child: corpo(e)))),
                      SizedBox(height: 66 * e),
                      if (pergunta) Row(children: [Expanded(child: botao(nao!, false)), SizedBox(width: 35 * e), Expanded(child: botao(sim, true))]) else SizedBox(width: 420 * e, child: botao(sim, true)),
                    ]),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: Center(
                      child: Container(
                        width: medalha * e,
                        height: medalha * e,
                        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: serio ? const Color(0x99C4252B) : const Color(0x663D8BE0), blurRadius: 46 * e, spreadRadius: 6 * e)]),
                        child: Stack(alignment: Alignment.center, children: [
                          Positioned.fill(child: Image.asset('assets/confirmar/${serio ? 'vermelho' : 'azul'}.webp', filterQuality: FilterQuality.medium)),
                          if (sinal == SinalConfirma.porta)
                            Transform.translate(offset: Offset(14 * e, 6 * e), child: Image.asset('assets/confirmar/porta.webp', width: 171.5 * e, filterQuality: FilterQuality.medium))
                          else
                            CustomPaint(size: Size.square(200 * e), painter: _Sinal(sinal)),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Os sinais dourados com contorno escuro, no traço da porta. Desenhados num quadro de 200, com o zero no meio.
class _Sinal extends CustomPainter {
  const _Sinal(this.sinal);
  final SinalConfirma sinal;

  @override
  void paint(Canvas c, Size z) {
    c.save();
    c.translate(z.width / 2, z.height / 2);
    c.scale(z.width / 200);
    final cheio = Path(), buraco = Path();
    void pessoa(double x, double y, double k) {
      cheio.addOval(Rect.fromCircle(center: Offset(x, y - 26 * k), radius: 25 * k));
      cheio.addRRect(RRect.fromRectAndCorners(Rect.fromLTRB(x - 43 * k, y + 7 * k, x + 43 * k, y + 50 * k), topLeft: Radius.circular(32 * k), topRight: Radius.circular(32 * k), bottomLeft: Radius.circular(7 * k), bottomRight: Radius.circular(7 * k)));
    }

    void barra(Offset a, Offset b, double l) {
      final d = (b - a), n = Offset(-d.dy, d.dx) / d.distance * (l / 2);
      cheio.addPolygon([a + n, b + n, b - n, a - n], true);
    }

    switch (sinal) {
      case SinalConfirma.porta:
        break;
      case SinalConfirma.expulsar:
        pessoa(-22, 2, 1.05);
        barra(const Offset(34, -34), const Offset(78, 10), 15);
        barra(const Offset(78, -34), const Offset(34, 10), 15);
      case SinalConfirma.coroa:
        cheio.addPolygon(const [Offset(-68, -34), Offset(-34, 0), Offset(0, -56), Offset(34, 0), Offset(68, -34), Offset(56, 30), Offset(-56, 30)], true);
        cheio.addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-56, 38, 56, 56), const Radius.circular(6)));
        for (final o in const [Offset(-68, -40), Offset(0, -62), Offset(68, -40)]) {
          cheio.addOval(Rect.fromCircle(center: o, radius: 10));
        }
      case SinalConfirma.amizade:
        pessoa(-20, 2, 1.05);
        cheio.addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(32, -20, 82, -4), const Radius.circular(5)));
      case SinalConfirma.bloquear:
        cheio.addOval(Rect.fromCircle(center: Offset.zero, radius: 68));
        buraco.addArc(Rect.fromCircle(center: Offset.zero, radius: 48), math.pi / 4 + .2, math.pi - .4);
        buraco.close();
        buraco.addArc(Rect.fromCircle(center: Offset.zero, radius: 48), -math.pi * 3 / 4 + .2, math.pi - .4);
        buraco.close();
      case SinalConfirma.recado:
        cheio.addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-66, -52, 66, 36), const Radius.circular(20)));
        cheio.addPolygon(const [Offset(-38, 30), Offset(4, 30), Offset(-38, 68)], true);
        for (final y in const [-26.0, 0.0]) {
          buraco.addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-42, y, y == 0 ? 18 : 42, y + 10), const Radius.circular(5)));
        }
      case SinalConfirma.regras:
        cheio.addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-50, -64, 50, 64), const Radius.circular(12)));
        for (final y in const [-38.0, -6.0, 26.0]) {
          buraco.addOval(Rect.fromCircle(center: Offset(-28, y + 6), radius: 7));
          buraco.addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-12, y, 34, y + 12), const Radius.circular(5)));
        }
      case SinalConfirma.lapis:
        // um lápis inclinado, com a ponta e a borracha separadas do corpo
        Offset g(double x, double y) => Offset((x - y) * .7071, (x + y) * .7071);
        cheio.addPolygon([g(-46, -17), g(40, -17), g(40, 17), g(-46, 17)], true);
        cheio.addPolygon([g(-46, -17), g(-46, 17), g(-84, 0)], true);
        cheio.addPolygon([g(48, -17), g(68, -17), g(68, 17), g(48, 17)], true);
      case SinalConfirma.nuvem:
        cheio.addOval(Rect.fromCircle(center: const Offset(-34, 8), radius: 30));
        cheio.addOval(Rect.fromCircle(center: const Offset(2, -16), radius: 42));
        cheio.addOval(Rect.fromCircle(center: const Offset(40, 8), radius: 30));
        cheio.addRect(const Rect.fromLTRB(-34, 0, 40, 38));
        buraco.addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-6, -34, 8, 6), const Radius.circular(6)));
        buraco.addOval(Rect.fromCircle(center: const Offset(1, 20), radius: 8));
    }
    // junta tudo numa forma só, para o contorno não cortar as partes
    var forma = Path();
    for (final m in cheio.computeMetrics()) {
      forma = Path.combine(PathOperation.union, forma, m.extractPath(0, m.length)..close());
    }
    if (sinal == SinalConfirma.bloquear || sinal == SinalConfirma.recado || sinal == SinalConfirma.regras || sinal == SinalConfirma.nuvem) forma = Path.combine(PathOperation.difference, forma, buraco);
    c.drawPath(forma.shift(const Offset(0, 5)), Paint()
      ..color = const Color(0x80100508)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    c.drawPath(forma, Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 12
      ..color = const Color(0xFF4A2410));
    c.drawPath(forma, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFAD55E), Color(0xFFEDB83B), Color(0xFFCB8725)], stops: [.1, .5, .95]).createShader(forma.getBounds()));
    c.save();
    c.clipPath(forma);
    c.drawPath(forma, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0x80FFF3BF));
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(_Sinal o) => o.sinal != sinal;
}
