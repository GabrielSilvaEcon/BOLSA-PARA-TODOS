import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'aprender_pecas.dart' show PintorCaixa, textoAprender;
import 'estilo_toon.dart';
import 'grafico_carta.dart';
import 'monitor_setup.dart' show MolduraNivel;
import 'toque.dart';

/// Peças da Mesa de Trade, medidas nas artes aprovadas (1125 x 2000). Em todas, [u] é o tamanho na tela de 1 ponto da arte.
const pastaMesa = 'assets/mesa_trade/';
const fundoMesa = Color(0xFF1A2D4C), ouroMesa = Color(0xFFEDB641), cinzaAzul = Color(0xFF99A8C7), brancoMesa = Color(0xFFF6F8FC);
const verdeMesa = Color(0xFF37AE72), vermelhoMesa = Color(0xFFFF6B6E);
const _painelFundo = [Color(0xFF274A78), Color(0xFF213F68)];

/// Texto numa posição exata da arte: [cap] é o topo das letras maiúsculas.
class TextoMesa extends StatelessWidget {
  const TextoMesa(this.t, {super.key, required this.u, required this.x, required this.cap, required this.tam, this.cor = brancoMesa, this.peso = FontWeight.w700, this.larg, this.alinha = Alignment.centerLeft, this.brilho});
  final String t;
  final double u, x, cap, tam;
  final double? larg; // largura máxima: o texto encolhe para caber
  final Color cor;
  final FontWeight peso;
  final Alignment alinha;
  final Color? brilho;

  @override
  Widget build(BuildContext context) {
    final e = textoAprender(tam * u, cor, peso).copyWith(shadows: brilho == null ? null : [Shadow(color: brilho!, blurRadius: 14 * u), Shadow(color: brilho!, blurRadius: 5 * u)]);
    final f = Text(t, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling, style: e);
    return Positioned(
      left: x * u,
      top: (cap - 0.199 * tam) * u,
      child: larg == null ? f : SizedBox(width: larg! * u, child: Align(alignment: alinha, heightFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, alignment: alinha, child: f))),
    );
  }
}

TextStyle letraMesa(double tam, Color cor, [FontWeight peso = FontWeight.w700]) => textoAprender(tam, cor, peso);

/// Título do estilo: branco com contorno marrom.
class TituloMesa extends StatelessWidget {
  const TituloMesa(this.t, {super.key, required this.u, this.tam = 69});
  final String t;
  final double u, tam;

  @override
  Widget build(BuildContext context) => TextoToon(t, tam: tam * u, contorno: contornoMarrom, alinha: Alignment.centerLeft);
}

/// Topo das telas de dentro: seta de voltar, título e o que vier à direita.
class TopoMesa extends StatelessWidget {
  const TopoMesa({super.key, required this.u, required this.titulo, this.direita});
  final double u;
  final String titulo;
  final Widget? direita;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 140 * u,
        child: Row(children: [
          SizedBox(width: 60 * u),
          Tooltip(
            message: 'Voltar',
            child: Pressionavel(
              aoTocar: () => Navigator.of(context).maybePop(),
              child: SizedBox(width: 104 * u, height: 120 * u, child: Center(child: CustomPaint(size: Size(50 * u, 48 * u), painter: const _SetaVoltar()))),
            ),
          ),
          SizedBox(width: 11 * u),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TituloMesa(titulo, u: u)))),
          if (direita != null) Padding(padding: EdgeInsets.only(left: 20 * u), child: direita!),
          SizedBox(width: 76 * u),
        ]),
      );
}

class _SetaVoltar extends CustomPainter {
  const _SetaVoltar();

  @override
  void paint(Canvas c, Size z) {
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * 0.16..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6C95F), Color(0xFFE6A93A)]).createShader(Offset.zero & z);
    final m = z.height / 2, e = z.width * 0.08;
    c.drawPath(Path()..moveTo(z.width - e, m)..lineTo(e, m)..moveTo(e + m - e, e)..lineTo(e, m)..lineTo(e + m - e, z.height - e), p);
  }

  @override
  bool shouldRepaint(_SetaVoltar o) => false;
}

/// Seta fina para a direita ou para cima, na cor do texto.
class SetaFina extends StatelessWidget {
  const SetaFina({super.key, required this.tam, required this.cor, this.cima = false, this.esp = 0.13});
  final double tam, esp;
  final Color cor;
  final bool cima;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(tam), painter: _PintorSeta(cor, cima, esp));
}

class _PintorSeta extends CustomPainter {
  const _PintorSeta(this.cor, this.cima, this.esp);
  final Color cor;
  final bool cima;
  final double esp;

  @override
  void paint(Canvas c, Size z) {
    c.save();
    if (cima) {
      c.translate(0, z.height);
      c.rotate(-pi / 2);
    }
    final w = z.width, m = w / 2, e = w * esp / 2, a = w * 0.36;
    c.drawPath(Path()..moveTo(e, m)..lineTo(w - e, m)..moveTo(w - e - a, m - a)..lineTo(w - e, m)..lineTo(w - e - a, m + a),
        Paint()..style = PaintingStyle.stroke..strokeWidth = w * esp..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..color = cor);
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorSeta o) => o.cor != cor || o.cima != cima || o.esp != esp;
}

class Confere extends StatelessWidget {
  const Confere({super.key, required this.tam, required this.cor});
  final double tam;
  final Color cor;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(tam, tam * 0.78), painter: _PintorConfere(cor));
}

class _PintorConfere extends CustomPainter {
  const _PintorConfere(this.cor);
  final Color cor;

  @override
  void paint(Canvas c, Size z) => c.drawPath(
      Path()..moveTo(z.width * 0.08, z.height * 0.54)..lineTo(z.width * 0.36, z.height * 0.88)..lineTo(z.width * 0.93, z.height * 0.12),
      Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * 0.16..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..color = cor);

  @override
  bool shouldRepaint(_PintorConfere o) => o.cor != cor;
}

/// Caixa padrão da mesa: azul com borda azul, ou dourada ([acesa] = mais clara por dentro).
class CaixaMesa extends StatelessWidget {
  const CaixaMesa({super.key, required this.u, this.child, this.raio = 30, this.ouro = false, this.acesa = false, this.fundo = _painelFundo});
  final double u, raio;
  final Widget? child;
  final bool ouro, acesa;
  final List<Color> fundo;

  @override
  Widget build(BuildContext context) => CaixaToon(u: u, raio: raio, borda: 5, volume: 5, ouro: ouro || acesa, fundo: acesa ? const [Color(0xFF365F97), Color(0xFF2B4F81)] : fundo, child: child);
}

/// COMPRA, VENDA ou OS DOIS.
class EtiquetaLado extends StatelessWidget {
  const EtiquetaLado(this.direcao, {super.key, required this.u, this.altura = 48, this.tam = 30, this.larg});
  final Object? direcao;
  final double u, altura, tam;
  final double? larg;

  static String nome(Object? d) => d == 'compra' ? 'COMPRA' : (d == 'venda' ? 'VENDA' : 'OS DOIS');

  @override
  Widget build(BuildContext context) {
    final (fundo, borda) = direcao == 'compra'
        ? (const [Color(0xFF2DA765), Color(0xFF259457)], const Color(0xFF4CC383))
        : direcao == 'venda'
            ? (const [Color(0xFFDD4441), Color(0xFFCE3C3A)], const Color(0xFFEF6F69))
            : (const [Color(0xFF2B7FD0), Color(0xFF226EBE)], const Color(0xFF55A5EC));
    return CustomPaint(
      painter: PintorCaixa(raio: altura * 0.22 * u, larg: 3 * u, borda: [borda, borda], fundo: fundo, brilho: fundo.first.withValues(alpha: 0.6), brilhoTam: 8 * u),
      child: SizedBox(
        height: altura * u,
        width: larg == null ? null : larg! * u,
        child: Padding(padding: EdgeInsets.symmetric(horizontal: altura * 0.32 * u), child: Center(widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: TextoToon(nome(direcao), tam: tam * u)))),
      ),
    );
  }
}

/// Botãozinho dourado EVOLUIR.
class BotaoEvoluir extends StatelessWidget {
  const BotaoEvoluir({super.key, required this.u, required this.aoTocar, this.altura = 53, this.tam = 29, this.seta = false, this.larg});
  final double u, altura, tam;
  final double? larg;
  final bool seta;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Pressionavel(
        aoTocar: aoTocar,
        child: CustomPaint(
          painter: PintorCaixa(raio: 10 * u, larg: 3 * u, borda: const [Color(0xFFFBE6A5), Color(0xFFE6A131)], fundo: const [Color(0xFFF7C753), Color(0xFFE9A735)], brilho: const Color(0x88EBA72C), brilhoTam: 7 * u),
          child: SizedBox(
            height: altura * u,
            width: larg == null ? null : larg! * u,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14 * u),
              child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (seta) Padding(padding: EdgeInsets.only(right: 8 * u), child: SetaFina(tam: 19 * u, cor: const Color(0xFF4A2F08), cima: true, esp: 0.2)),
                Text('EVOLUIR', textScaler: TextScaler.noScaling, style: letraMesa(tam * u, const Color(0xFF7B4F11))),
              ])),
            ),
          ),
        ),
      );
}

/// A barra das cartas repetidas: azul enchendo, dourada quando a carta já pode evoluir.
class BarraCopiasMesa extends StatelessWidget {
  const BarraCopiasMesa({super.key, required this.u, required this.frac, required this.larg, this.altura = 13, this.cheia = false});
  final double u, frac, larg, altura;
  final bool cheia;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: frac.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => CustomPaint(size: Size(larg * u, altura * u), painter: _PintorBarraCopias(v, u, cheia)),
      );
}

class _PintorBarraCopias extends CustomPainter {
  const _PintorBarraCopias(this.v, this.u, this.cheia);
  final double v, u;
  final bool cheia;

  @override
  void paint(Canvas c, Size z) {
    final r = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(z.height / 2));
    c.drawRRect(r, Paint()..color = const Color(0xFF1E336A));
    c.drawRRect(r.deflate(1.2 * u), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4 * u..color = const Color(0xFF35549B));
    if (v <= 0) return;
    final grande = z.height > 50 * u; // a barra das cartas no painel EVOLUÇÃO: anel em volta e o ouro por dentro
    if (grande && cheia) {
      c.drawRRect(r, Paint()..color = const Color(0xFF986C26));
      c.drawRRect(r.deflate(1.5 * u), Paint()..style = PaintingStyle.stroke..strokeWidth = 3 * u..color = const Color(0xFFE0A53E));
    }
    final m = grande ? 6 * u : 0.0;
    final f = Rect.fromLTWH(m, m, max((z.width - 2 * m) * v, z.height - 2 * m), z.height - 2 * m);
    final cores = cheia ? const [Color(0xFFF9CE58), Color(0xFFE9A331)] : const [Color(0xFF6DBBF1), Color(0xFF3479C8)];
    c.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(z.height / 2)), Paint()..color = (cheia ? const Color(0x77EBA72C) : const Color(0x553F93E0))..maskFilter = MaskFilter.blur(BlurStyle.outer, 4 * u));
    c.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(z.height / 2)), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(f));
  }

  @override
  bool shouldRepaint(_PintorBarraCopias o) => o.v != v || o.u != u || o.cheia != cheia;
}

/// O botão grande dourado. Apagado quando não há o que fazer.
class BotaoOuroMesa extends StatelessWidget {
  const BotaoOuroMesa(this.texto, {super.key, required this.u, required this.aoTocar, this.seta = false, this.ocupado = false});
  final String texto;
  final double u;
  final bool seta, ocupado;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => SizedBox(width: 625 * u, child: BotaoToon(texto, u: u, altura: 130, icone: seta ? Icons.arrow_upward_rounded : null, aoTocar: aoTocar, ocupado: ocupado));
}

/// Filtros TODAS / COMPRA / VENDA / OS DOIS.
class FiltrosLado extends StatelessWidget {
  const FiltrosLado({super.key, required this.u, required this.atual, required this.aoTocar});
  final double u;
  final String atual; // todas, compra, venda ou ambos
  final ValueChanged<String> aoTocar;

  static bool passa(String filtro, Map s) => filtro == 'todas' || (s['direcao'] ?? 'compra') == filtro;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(horizontal: 76 * u),
        child: Row(children: [
          for (final (i, (id, t)) in const [('todas', 'TODOS'), ('compra', 'COMPRA'), ('venda', 'VENDA'), ('ambos', 'OS DOIS')].indexed) ...[
            if (i > 0) SizedBox(width: 25 * u),
            Expanded(
              child: Semantics(
                button: true,
                selected: id == atual,
                child: Pressionavel(key: Key('filtro_$id'), aoTocar: () => aoTocar(id), child: AbaMesa(u: u, texto: t, ativa: id == atual, altura: 80, raio: 40, tam: 38, apagado: const Color(0xFFB1BBCF))),
              ),
            ),
          ],
        ]),
      );
}

/// Aba ou pílula: dourada quando ativa.
class AbaMesa extends StatelessWidget {
  const AbaMesa({super.key, required this.u, required this.texto, required this.ativa, required this.altura, required this.raio, required this.tam, this.apagado = const Color(0xFF7D90B6)});
  final double u, altura, raio, tam;
  final String texto;
  final bool ativa;
  final Color apagado;

  @override
  Widget build(BuildContext context) => CaixaToon(
        u: u,
        raio: raio,
        borda: 4,
        volume: 5,
        ouro: ativa,
        fundo: ativa ? const [Color(0xFFFFCB4D), Color(0xFFF2A526)] : const [Color(0xFF274A78), Color(0xFF213F68)],
        child: SizedBox(
          height: altura * u,
          child: Padding(padding: EdgeInsets.fromLTRB(16 * u, 0, 16 * u, 5 * u), child: Center(child: TextoToon(texto, tam: tam * u, cor: ativa ? Colors.white : apagado, contorno: ativa ? contornoMarrom : contornoAzul))),
        ),
      );
}

int numMesa(Object? v) => (v as num?)?.toInt() ?? 0;

/// O que as telas perguntam sobre uma carta.
extension CartaMesa on Map<String, dynamic> {
  String get nomeMesa => '${this['nome']}'.toUpperCase();
  int get nivelMesa => max(1, numMesa(this['nivel']));
  int get nivelMaxMesa => this['nivel_max'] == null ? 5 : numMesa(this['nivel_max']);
  int get copias => numMesa(this['frag']);
  int get custoMesa => numMesa(this['custo']);
  int get tsMesa => numMesa(this['ts']); // T$ para subir de nível
  bool get noMaximo => nivelMesa >= nivelMaxMesa;
  bool get pronta => !noMaximo && custoMesa > 0 && copias >= custoMesa;
  double get fracCopias => noMaximo ? 1 : (custoMesa <= 0 ? 0 : (copias / custoMesa).clamp(0.0, 1.0));
  String get textoCopias => noMaximo ? 'MÁX' : '$copias/$custoMesa';
  num? get acerto => (this['estatisticas'] as Map?)?['taxa'] as num?;
  String get textoAcerto => acerto == null ? 'SEM PARTIDAS' : 'ACERTO ${acerto!.round()}%';
  bool get avisaAlta => this['direcao'] != 'venda';
  bool get avisaQueda => this['direcao'] != null && this['direcao'] != 'compra';
}

/// Um monitor da mesa, com a moldura do nível, em pontos da arte: [larg] x [alt] com a moldura. Os botões ficam na borda de baixo e passam dela.
class TelaMonitor extends StatelessWidget {
  const TelaMonitor({super.key, required this.u, required this.carta, required this.larg, required this.alt, this.aoTrocar, this.aoEvoluir, this.aoAbrir});
  final double u, larg, alt;
  final Map<String, dynamic>? carta;
  final VoidCallback? aoTrocar, aoEvoluir, aoAbrir;

  /// A grossura da moldura, e quanto os botões passam dela.
  static const _m = 27.0, _passa = 12.0;

  @override
  Widget build(BuildContext context) {
    final s = carta, w = larg - 2 * _m, h = alt - 2 * _m, grande = larg > 600;
    Widget em(double x, double y, double a, double b, Widget f) => Positioned(left: x * u, top: y * u, width: a * u, height: b * u, child: f);
    final vidro = em(
      _m - 4,
      _m - 4,
      w + 8,
      h + 8,
      Toque(
        behavior: HitTestBehavior.opaque,
        onTap: s == null ? aoTrocar : aoAbrir,
        child: const VidroMonitor(),
      ),
    );
    Widget moldura(int nivel) => Positioned.fill(child: MolduraNivel(key: ValueKey('nivel_$nivel'), nivel: nivel, e: 1.45 * u));
    if (s == null) {
      return SizedBox(
        width: larg * u,
        height: alt * u,
        child: Stack(clipBehavior: Clip.none, children: [
          vidro,
          Positioned.fill(
            child: IgnorePointer(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_circle_rounded, color: const Color(0xFFFFCB4D), size: 104 * u, shadows: letraToon(70 * u, contorno: contornoMarrom).shadows),
                SizedBox(height: 10 * u),
                SizedBox(width: (w - 30) * u, child: TextoToon('ESCOLHER SETUP', tam: 36 * u)),
              ]),
            ),
          ),
          moldura(1),
        ]),
      );
    }
    final nv = s.nivelMesa, pronta = s.pronta && aoEvoluir != null, escudo = grande ? 128.0 : 108.0, k = grande ? 1.0 : .88;
    final info = alt - _m - (grande ? 88 : 84); // a linha das cópias e do lado, logo acima dos botões
    final topo = _m + 60 * k, esc = min(w / (grande ? 471 : 417), (info - topo) / 150); // o gráfico ocupa de 35 a 185 na arte dele
    final bt = grande ? 82.0 : 76.0, lb = pronta ? (grande ? 226.0 : 214.0) : (grande ? 250.0 : 232.0), vao = 14.0, x0 = (larg - (pronta ? 2 * lb + vao : lb)) / 2;
    return SizedBox(
      width: larg * u,
      height: alt * u,
      child: Stack(clipBehavior: Clip.none, children: [
        if (s.pronta) Positioned.fill(left: 6 * u, top: 6 * u, right: 6 * u, bottom: 6 * u, child: IgnorePointer(child: CustomPaint(painter: _LuzEvoluir(u)))),
        vidro,
        em(_m + (w - (grande ? 471 : 417) * esc) / 2, topo + (info - topo - 150 * esc) / 2 - 35 * esc, (grande ? 471 : 417) * esc, 266 * esc, IgnorePointer(child: CustomPaint(painter: GraficoCarta('${s['id']}', larg: grande ? 471 : 417)))),
        moldura(nv),
        em(escudo - 14, _m + 8 * k, larg - escudo - _m, 46 * k, IgnorePointer(child: TextoToon(s.nomeMesa, tam: 40 * k * u))),
        em(-14, nv >= 5 ? -4 : -22, escudo, escudo * 1.1, IgnorePointer(child: EscudoNivel(key: Key('mesa_nivel_${s['id']}'), nivel: nv, faixa: nv, larg: escudo * u))),
        em(_m + 14, info, w - 28, 40, IgnorePointer(
          child: Row(children: [
            SizedBox(width: 128 * k * u, height: 20 * u, child: BarraCopiasMesa(u: u, frac: s.fracCopias, larg: 128 * k, altura: 20, cheia: s.pronta || s.noMaximo)),
            SizedBox(width: 8 * u),
            Expanded(child: Align(alignment: Alignment.centerLeft, child: TextoToon(s.textoCopias, tam: 28 * u, cor: s.pronta || s.noMaximo ? ouroToon : const Color(0xFFD3E2F5), alinha: Alignment.centerLeft))),
            EtiquetaLado(s['direcao'] ?? 'compra', u: u, altura: 38, tam: 25),
          ]),
        )),
        if (aoTrocar != null)
          em(x0, alt - bt + _passa, lb, bt, Tooltip(message: 'Trocar setup', child: BotaoToon('TROCAR', key: Key('trocar_${s['id']}'), u: u, altura: bt, tam: 41, raio: 22, icone: Icons.cached_rounded, aoTocar: aoTrocar))),
        if (pronta) em(x0 + lb + vao, alt - bt + _passa, lb, bt, BotaoToon('EVOLUIR', key: Key('evoluir_${s['id']}'), u: u, altura: bt, tam: 41, raio: 22, verde: true, icone: Icons.arrow_upward_rounded, aoTocar: aoEvoluir)),
      ]),
    );
  }
}

/// O vidro escuro do monitor, com a grade fina.
class VidroMonitor extends StatelessWidget {
  const VidroMonitor({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(radius: .9, colors: [Color(0xFF1F3A63), Color(0xFF14263F)])),
        child: CustomPaint(painter: _GradeMonitor(), child: SizedBox.expand()),
      );
}

/// A grade fina no vidro do monitor.
class _GradeMonitor extends CustomPainter {
  const _GradeMonitor();

  @override
  void paint(Canvas c, Size z) {
    final p = Paint()..color = const Color(0x24659DCB)..strokeWidth = z.width * .0026;
    for (var i = 1; i < 10; i++) {
      c.drawLine(Offset(z.width * i / 10, 0), Offset(z.width * i / 10, z.height), p);
    }
    for (var y = z.width / 10; y < z.height; y += z.width / 10) {
      c.drawLine(Offset(0, y), Offset(z.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GradeMonitor o) => false;
}

/// A luz dourada em volta do monitor cuja carta pode evoluir.
class _LuzEvoluir extends CustomPainter {
  const _LuzEvoluir(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final r = RRect.fromRectAndRadius((Offset.zero & z).deflate(6 * u), Radius.circular(9 * u));
    for (final (e, cor, b) in [(16.0, const Color(0xAAF2AC2A), 15.0), (12.0, const Color(0x66FFC03D), 26.0)]) {
      c.drawRRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = e * u..color = cor..maskFilter = MaskFilter.blur(BlurStyle.normal, b * u));
    }
  }

  @override
  bool shouldRepaint(_LuzEvoluir o) => o.u != u;
}

/// Leva o retângulo [w] x [h] para os 4 cantos [q] (cima-esquerda, cima-direita, baixo-direita, baixo-esquerda): os monitores tortos da mesa.
Matrix4 perspectiva(double w, double h, List<Offset> q) {
  final [a, b, c, d] = q;
  final dx1 = b.dx - c.dx, dx2 = d.dx - c.dx, dx3 = a.dx - b.dx + c.dx - d.dx;
  final dy1 = b.dy - c.dy, dy2 = d.dy - c.dy, dy3 = a.dy - b.dy + c.dy - d.dy;
  final det = dx1 * dy2 - dx2 * dy1;
  final g = (dx3 * dy2 - dx2 * dy3) / det, k = (dx1 * dy3 - dx3 * dy1) / det;
  return Matrix4(
    (b.dx - a.dx + g * b.dx) / w, (b.dy - a.dy + g * b.dy) / w, 0, g / w, //
    (d.dx - a.dx + k * d.dx) / h, (d.dy - a.dy + k * d.dy) / h, 0, k / h, //
    0, 0, 1, 0, //
    a.dx, a.dy, 0, 1,
  );
}

/// Selo "NA MESA".
class SeloNaMesa extends StatelessWidget {
  const SeloNaMesa({super.key, required this.u});
  final double u;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: PintorCaixa(raio: 10 * u, larg: 2.5 * u, borda: const [Color(0xFF1E539F), Color(0xFF1D509B)], fundo: const [Color(0xFF1C3F80), Color(0xFF1B3C7A)]),
        child: SizedBox(
          height: 49 * u,
          width: 182 * u,
          child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.desktop_windows_outlined, size: 31 * u, color: const Color(0xFF56B8EA)),
            SizedBox(width: 10 * u),
            Text('NA MESA', textScaler: TextScaler.noScaling, style: letraMesa(27.5 * u, const Color(0xFF56B8EA), FontWeight.w500)),
          ])),
        ),
      );
}
