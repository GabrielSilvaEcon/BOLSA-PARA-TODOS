import 'package:flutter/material.dart' as m;

import 'idioma.dart';
export 'idioma.dart' show tr;

/// O [m.Text] do jogo: mostra o texto no idioma em uso. Os arquivos do app importam o material sem o Text e usam este.
/// O que uma pessoa escreveu (conversas, descrição do clã) usa [TextoLivre], que nunca é traduzido.
class Text extends m.Text {
  const Text(super.data,
      {super.key, super.style, super.strutStyle, super.textAlign, super.textDirection, super.locale, super.softWrap, super.overflow, super.textScaler, super.maxLines, super.semanticsLabel, super.textWidthBasis, super.textHeightBehavior, super.selectionColor});
  const Text.rich(super.textSpan,
      {super.key, super.style, super.strutStyle, super.textAlign, super.textDirection, super.locale, super.softWrap, super.overflow, super.textScaler, super.maxLines, super.semanticsLabel, super.textWidthBasis, super.textHeightBehavior, super.selectionColor})
      : super.rich();

  @override
  m.Widget build(m.BuildContext context) {
    if (idiomaAtual.value == Idioma.ptBR) return super.build(context);
    final s = semanticsLabel == null ? null : tr(semanticsLabel!);
    return (textSpan == null
            ? m.Text(tr(data!),
                style: style, strutStyle: strutStyle, textAlign: textAlign, textDirection: textDirection, locale: locale, softWrap: softWrap, overflow: overflow, textScaler: textScaler, maxLines: maxLines, semanticsLabel: s, textWidthBasis: textWidthBasis, textHeightBehavior: textHeightBehavior, selectionColor: selectionColor)
            : m.Text.rich(trTrecho(textSpan!),
                style: style, strutStyle: strutStyle, textAlign: textAlign, textDirection: textDirection, locale: locale, softWrap: softWrap, overflow: overflow, textScaler: textScaler, maxLines: maxLines, semanticsLabel: s, textWidthBasis: textWidthBasis, textHeightBehavior: textHeightBehavior, selectionColor: selectionColor))
        .build(context);
  }
}

/// O que alguém digitou: aparece como foi escrito.
typedef TextoLivre = m.Text;

/// Um texto com partes de estilos diferentes, cada parte traduzida.
m.InlineSpan trTrecho(m.InlineSpan t) => t is! m.TextSpan || idiomaAtual.value == Idioma.ptBR
    ? t
    : m.TextSpan(text: t.text == null ? null : tr(t.text!), children: t.children?.map(trTrecho).toList(), style: t.style, recognizer: t.recognizer, mouseCursor: t.mouseCursor, onEnter: t.onEnter, onExit: t.onExit, semanticsLabel: t.semanticsLabel);

/// Os textos desenhados à mão (gráficos).
class TextPainter extends m.TextPainter {
  TextPainter({m.InlineSpan? text, super.textAlign, super.textDirection, super.textScaler, super.maxLines, super.ellipsis}) : super(text: text == null ? null : trTrecho(text));

  @override
  set text(m.InlineSpan? t) => super.text = t == null ? null : trTrecho(t);
}

/// O que o leitor de tela fala.
class Semantics extends m.Semantics {
  Semantics({super.key, super.child, super.container, super.explicitChildNodes, super.excludeSemantics, super.enabled, super.checked, super.selected, super.toggled, super.button, super.slider, super.header, super.textField, super.hidden, super.image, super.liveRegion, super.onTap, super.onIncrease, super.onDecrease, super.inMutuallyExclusiveGroup, super.onLongPress, String? label, String? value, String? hint, String? increasedValue, String? decreasedValue})
      : super(label: _tr(label), value: _tr(value), hint: _tr(hint), increasedValue: _tr(increasedValue), decreasedValue: _tr(decreasedValue));

  static String? _tr(String? s) => s == null ? null : tr(s);
}
