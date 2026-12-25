import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

/// O jeito de cada aviso: deu certo, deu errado, ainda trancado ou só um recado.
enum TomAviso { bom, erro, trancado, recado }

/// O aviso que aparece embaixo da tela: placa azul de borda dourada, com o ícone do que aconteceu. Um aviso novo troca o que estava na tela.
/// [embaixo] afasta do fim da tela (para não cobrir um botão).
void avisar(BuildContext context, String texto, {TomAviso tom = TomAviso.recado, String? titulo, Duration? duracao, double embaixo = 14, (String, VoidCallback)? acao}) =>
    avisarEm(ScaffoldMessenger.maybeOf(context), texto, tom: tom, titulo: titulo, duracao: duracao, embaixo: embaixo, acao: acao);

/// O mesmo, para quando a tela que chamou já pode ter fechado.
void avisarEm(ScaffoldMessengerState? onde, String texto, {TomAviso tom = TomAviso.recado, String? titulo, Duration? duracao, double embaixo = 14, (String, VoidCallback)? acao}) => onde
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.transparent,
    elevation: 0,
    padding: EdgeInsets.zero,
    margin: EdgeInsets.fromLTRB(14, 0, 14, embaixo),
    duration: duracao ?? const Duration(milliseconds: 3500),
    content: PlacaAviso(texto, tom: tom, titulo: titulo, acao: acao == null ? null : (acao.$1, () {
      onde.hideCurrentSnackBar();
      acao.$2();
    })),
  ));

/// A placa do aviso.
class PlacaAviso extends StatelessWidget {
  const PlacaAviso(this.texto, {super.key, this.tom = TomAviso.recado, this.titulo, this.acao});
  final String texto;
  final TomAviso tom;
  final String? titulo;
  final (String, VoidCallback)? acao;

  @override
  Widget build(BuildContext context) {
    final (cor, escura, icone) = switch (tom) {
      TomAviso.bom => (const Color(0xFF45C878), const Color(0xFF17633A), Icons.check_rounded),
      TomAviso.erro => (const Color(0xFFF0666B), const Color(0xFF7C2430), Icons.priority_high_rounded),
      TomAviso.trancado => (const Color(0xFFF0C566), const Color(0xFF7A541B), Icons.lock_rounded),
      TomAviso.recado => (const Color(0xFFF0C566), const Color(0xFF7A541B), Icons.notifications_rounded),
    };
    TextStyle letra(double t, FontWeight p, Color c) => TextStyle(fontFamily: 'Rubik', fontSize: t, height: 1.25, letterSpacing: 0, fontWeight: p, color: c);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Center(
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.fromLTRB(12, 11, 16, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF20466E), Color(0xFF12233F)]),
            border: Border.all(color: cor, width: 2),
            boxShadow: const [BoxShadow(color: Color(0xB3000814), blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: cor, width: 2), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, escura, .35)!, escura])),
              child: Icon(icone, size: 24, color: Colors.white),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (titulo != null) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(titulo!, style: letra(16.5, FontWeight.w700, cor))),
                Text(texto, style: letra(15, FontWeight.w500, Colors.white)),
              ]),
            ),
            if (acao case (final nome, final toca)?)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: toca,
                child: Semantics(button: true, child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 0, 10), child: Text(nome, style: letra(16, FontWeight.w700, const Color(0xFFF0C566))))),
              ),
          ]),
        ),
      ),
    );
  }
}
