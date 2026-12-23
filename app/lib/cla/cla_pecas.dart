import 'package:flutter/material.dart';

import '../perfil_pecas.dart' show rubik;
import 'cla_casa.dart';

/// Painel azul-petróleo das telas do clã; [ouro] = borda dourada.
class PainelGuerra extends StatelessWidget {
  const PainelGuerra({super.key, required this.u, required this.child, this.ouro = false, this.alt, this.padding, this.cores, this.borda});
  final double u;
  final double? alt;
  final bool ouro;
  final EdgeInsets? padding;
  final List<Color>? cores, borda;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final l = (ouro ? 5 : 3.5) * u;
    return Container(
      height: alt,
      padding: EdgeInsets.all(l),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28 * u),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: borda ?? (ouro ? const [Color(0xFFC9A766), Color(0xFF8F713F)] : const [Color(0xFF34596C), Color(0xFF2B4960)])),
        boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 14 * u, offset: Offset(0, 6 * u))],
      ),
      child: Container(
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u - l), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores ?? (ouro ? const [Color(0xFF1B4358), Color(0xFF14253C)] : const [Color(0xFF173B4E), Color(0xFF162B40)]))),
        child: child,
      ),
    );
  }
}

enum CorBotao {
  ouro([Color(0xFFF7D983), Color(0xFFCB9445)], Color(0xFFF9E3A4), Color(0xFF4F390C)),
  azul([Color(0xFF274F6B), Color(0xFF17314A)], Color(0xFF2F5F83), Color(0xFFF4F7F9)),
  ceu([Color(0xFF34729B), Color(0xFF25517A)], Color(0xFF4C8AB4), Color(0xFFF4F7F9)),
  vivo([Color(0xFF2E7DB2), Color(0xFF1F4C7C)], Color(0xFF46A0C8), Color(0xFFF4F7F9)),
  cinza([Color(0xFF444E57), Color(0xFF343E47)], Color(0xFF55606A), Color(0xFF959CA4)),
  verde([Color(0xFF3FB062), Color(0xFF237A3C)], Color(0xFF63D184), Color(0xFFF4F7F9)),
  vermelho([Color(0xFFE04A43), Color(0xFFA82624)], Color(0xFFF2716A), Color(0xFFF4F7F9));

  const CorBotao(this.fundo, this.fio, this.letra);
  final List<Color> fundo;
  final Color fio, letra;
}

/// Botão de moldura dourada; [seta] true = para cima, false = para baixo.
class BotaoGuerra extends StatelessWidget {
  const BotaoGuerra(this.t, {super.key, required this.alt, required this.cor, required this.tam, required this.aoTocar, this.seta, this.icone, this.arte, this.aceso = false, this.ocupado = false});
  final String t;
  final double alt, tam;
  final CorBotao cor;
  final bool? seta;
  final IconData? icone;
  final String? arte; // desenho de assets/cla no lugar do ícone
  final bool aceso, ocupado;
  final VoidCallback? aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: aoTocar != null,
        selected: aceso,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: Opacity(
            opacity: aoTocar == null && !ocupado && cor != CorBotao.cinza ? .55 : 1 /* o cinza já é o apagado */,
            child: Container(
              height: alt,
              padding: EdgeInsets.all(alt * .055),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(alt * .24),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cor == CorBotao.cinza ? const [Color(0xFF6F7981), Color(0xFF545B63)] : const [Color(0xFFE5C681), Color(0xFF94713A)]),
                boxShadow: [if (aceso) BoxShadow(color: const Color(0x80EDBB5A), blurRadius: alt * .22) else BoxShadow(color: const Color(0x80060C1A), blurRadius: alt * .1, offset: Offset(0, alt * .05))],
              ),
              child: Container(
                padding: EdgeInsets.all(alt * .028),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(alt * .185), color: Color.lerp(cor.fundo.last, Colors.black, .45)),
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: alt * .1),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(alt * .16), border: Border.all(color: cor.fio, width: alt * .022), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cor.fundo)),
                  child: ocupado
                      ? SizedBox.square(dimension: alt * .42, child: CircularProgressIndicator(strokeWidth: 2.4, color: cor.letra))
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (seta != null) ...[CustomPaint(size: Size(tam * .95, tam * .7), painter: SetaCla(seta!, cor.letra)), SizedBox(width: tam * .55)],
                            if (arte != null) ...[Image.asset('assets/cla/$arte.webp', height: tam * 1.36, filterQuality: FilterQuality.medium), SizedBox(width: tam * .42)],
                            if (icone != null) ...[Icon(icone, size: tam * 1.25, color: const Color(0xFFE9C674)), SizedBox(width: tam * .4)],
                            Text(t, maxLines: 1, style: rubik(tam, p: FontWeight.w600, cor: cor.letra, sombra: cor == CorBotao.ouro ? null : [Shadow(color: const Color(0x80071226), blurRadius: tam * .1, offset: Offset(0, tam * .06))])),
                          ]),
                        ),
                ),
              ),
            ),
          ),
        ),
      );
}

class SetaCla extends CustomPainter {
  SetaCla(this.cima, this.cor);
  final bool cima;
  final Color cor;
  @override
  void paint(Canvas c, Size s) {
    final y0 = cima ? s.height : 0.0, y1 = cima ? 0.0 : s.height;
    final p = Path()..addPolygon([Offset(0, y0), Offset(s.width / 2, y1), Offset(s.width, y0)], true);
    c.drawPath(p, Paint()..color = cor);
    c.drawPath(p, Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .1
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(SetaCla o) => o.cima != cima || o.cor != cor;
}

/// Brilho dourado em volta do que está escolhido.
class Aceso extends StatelessWidget {
  const Aceso({super.key, required this.u, required this.aceso, required this.child});
  final double u;
  final bool aceso;
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u), boxShadow: [if (aceso) BoxShadow(color: const Color(0x73EDBB5A), blurRadius: 24 * u, spreadRadius: 2 * u)]),
        child: child,
      );
}

/// Rodapé fixo, separado pela linha dourada.
class RodapeCla extends StatelessWidget {
  const RodapeCla({super.key, required this.u, required this.child, this.padding = const EdgeInsets.fromLTRB(48, 34, 48, 46)});
  final double u;
  final EdgeInsets padding;
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B3248), Color(0xFF182A40)])),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LinhaCla(alt: 10 * u),
          SafeArea(top: false, child: SizedBox(width: 1189 * u, child: Padding(padding: padding * u, child: child))),
        ]),
      );
}

/// Lista com cabeçalho parado em cima e a barrinha de rolagem ao lado. Quando não cabe (celular deitado), o cabeçalho rola junto.
class ListaCla extends StatefulWidget {
  const ListaCla({super.key, required this.u, required this.cabeca, required this.altCabeca, required this.quantos, required this.item, required this.aoPuxar, this.corBarra = const Color(0xFF80724F), this.margem = 48, this.vao = 26});
  final double u, altCabeca, margem, vao;
  final Widget cabeca;
  final int quantos;
  final IndexedWidgetBuilder item;
  final Future<void> Function() aoPuxar;
  final Color corBarra;
  @override
  State<ListaCla> createState() => _ListaClaState();
}

class _ListaClaState extends State<ListaCla> {
  final _rolagem = ScrollController();
  final _cabeca = GlobalKey(); // muda de lugar sem perder o que está escrito nem o teclado

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = widget, u = w.u, fixa = c.maxHeight >= (w.altCabeca + 480) * u;
        final cabeca = KeyedSubtree(key: _cabeca, child: Padding(padding: EdgeInsets.symmetric(horizontal: w.margem * u), child: w.cabeca));
        final lista = RefreshIndicator(
          onRefresh: w.aoPuxar,
          child: RawScrollbar(
            controller: _rolagem,
            thumbVisibility: true,
            thickness: 10 * u,
            radius: Radius.circular(5 * u),
            crossAxisMargin: 16 * u,
            mainAxisMargin: 12 * u,
            thumbColor: w.corBarra,
            child: ListView.builder(
              controller: _rolagem,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(top: fixa ? 14 * u : 0, bottom: 10 * u),
              itemCount: w.quantos + (fixa ? 0 : 1),
              itemBuilder: (context, i) => !fixa && i == 0 ? cabeca : Padding(padding: EdgeInsets.fromLTRB(w.margem * u, 0, w.margem * u, w.vao * u), child: w.item(context, i - (fixa ? 0 : 1))),
            ),
          ),
        );
        return Center(child: SizedBox(width: 1189 * u, child: fixa ? Column(children: [cabeca, Expanded(child: lista)]) : lista));
      });
}

/// O que aparece no lugar da lista: carregando, erro (com "tentar de novo") ou vazio.
class RecadoCla extends StatelessWidget {
  const RecadoCla({super.key, required this.u, this.texto, this.aoTentar});
  final double u;
  final String? texto; // nulo = carregando
  final VoidCallback? aoTentar;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 90 * u, horizontal: 60 * u),
        child: Column(children: [
          if (texto == null)
            const CircularProgressIndicator(color: claOuroLetra)
          else
            Text(texto!, textAlign: TextAlign.center, style: rubik(38 * u, cor: const Color(0xFFB9C8D3))),
          if (aoTentar != null) Padding(padding: EdgeInsets.only(top: 40 * u), child: SizedBox(width: 520 * u, child: BotaoGuerra('TENTAR DE NOVO', alt: 100 * u, cor: CorBotao.azul, tam: 37 * u, aoTocar: aoTentar))),
        ]),
      );
}

/// Pergunta em janela, no estilo do clã. Devolve true quando a pessoa confirma.
Future<bool> perguntarCla(BuildContext context, {required String titulo, required Widget corpo, required String sim, String nao = 'CANCELAR', CorBotao cor = CorBotao.verde}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF17324A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.6)),
        title: Text(titulo, textAlign: TextAlign.center, style: rubik(20, p: FontWeight.w600, cor: claOuroLetra)),
        content: SingleChildScrollView(child: corpo),
        actions: [
          Row(children: [
            Expanded(child: BotaoGuerra(nao, alt: 44, cor: CorBotao.azul, tam: 15, aoTocar: () => Navigator.pop(c, false))),
            const SizedBox(width: 12),
            Expanded(child: BotaoGuerra(sim, alt: 44, cor: cor, tam: 15, aoTocar: () => Navigator.pop(c, true))),
          ]),
        ],
      ),
    ) ??
    false;
