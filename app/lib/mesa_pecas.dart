import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart' show Pressionavel;
import 'aprender_pecas.dart' show PintorCaixa, textoAprender;
import 'grafico_carta.dart';

/// Peças da Mesa de Trade, medidas nas artes aprovadas (1125 x 2000). Em todas, [u] é o tamanho na tela de 1 ponto da arte.
const pastaMesa = 'assets/mesa_trade/';
const fundoMesa = Color(0xFF0C1124), marinho = Color(0xFF141B33), ouroMesa = Color(0xFFE4B85C), cinzaAzul = Color(0xFF8494B4), brancoMesa = Color(0xFFF6F8FC);
const verdeMesa = Color(0xFF37AE72), vermelhoMesa = Color(0xFFE2534F), azulBorda = [Color(0xFF304B78), Color(0xFF2A426C)];
const bordaMesaOuro = [Color(0xFFE0B562), Color(0xFFB98D42)], ouroVivo = [Color(0xFFF7DC8C), Color(0xFFE2AD4C), Color(0xFFD09A3E)];
const _painelFundo = [Color(0xFF172240), Color(0xFF14203B)];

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

/// Título dourado em degradê.
class TituloMesa extends StatelessWidget {
  const TituloMesa(this.t, {super.key, required this.u, this.tam = 69});
  final String t;
  final double u, tam;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.2, 0.8], colors: [Color(0xFFF2D183), Color(0xFFCF9C48)]).createShader(r),
        child: Text(t, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling, style: letraMesa(tam * u, Colors.white)),
      );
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
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2D183), Color(0xFFD8A850)]).createShader(Offset.zero & z);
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

/// Caixa padrão da mesa: azul-marinho com borda azul, ou dourada (com brilho quando [acesa]).
class CaixaMesa extends StatelessWidget {
  const CaixaMesa({super.key, required this.u, this.child, this.raio = 30, this.ouro = false, this.acesa = false, this.fundo = _painelFundo, this.borda = azulBorda, this.larg = 5, this.linha = false});
  final double u, raio, larg;
  final Widget? child;
  final bool ouro, acesa, linha;
  final List<Color> fundo, borda;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: PintorCaixa(
          raio: raio * u,
          larg: (acesa ? 6 : larg) * u,
          borda: acesa ? const [Color(0xFFE3B254), Color(0xFFC39240)] : (ouro ? bordaMesaOuro : borda),
          fundo: acesa ? const [Color(0xFF1F2F4F), Color(0xFF1B2A46)] : (ouro ? const [Color(0xFF1C2C50), Color(0xFF182643)] : fundo),
          brilho: acesa ? const Color(0xAAE0A63E) : const Color(0x55050914),
          brilhoTam: (acesa ? 13 : 7) * u,
          fio: acesa ? const Color(0xFFFFE9A6) : null,
          linha: linha ? const Color(0xFF33517F) : null,
          recuo: 11 * u,
          linhaLarg: 2.5 * u,
        ),
        child: child,
      );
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
            : (const [Color(0xFF2B7FD0), Color(0xFF2370BE)], const Color(0xFF55A5EC));
    return CustomPaint(
      painter: PintorCaixa(raio: altura * 0.22 * u, larg: 3 * u, borda: [borda, borda], fundo: fundo, brilho: fundo.first.withValues(alpha: 0.6), brilhoTam: 8 * u),
      child: SizedBox(
        height: altura * u,
        width: larg == null ? null : larg! * u,
        child: Padding(padding: EdgeInsets.symmetric(horizontal: altura * 0.32 * u), child: Center(widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome(direcao), textScaler: TextScaler.noScaling, style: letraMesa(tam * u, brancoMesa))))),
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
          painter: PintorCaixa(raio: 10 * u, larg: 3 * u, borda: const [Color(0xFFFBE7A8), Color(0xFFD9A044)], fundo: const [Color(0xFFF3CF78), Color(0xFFDDA74A)], brilho: const Color(0x88E0A63E), brilhoTam: 7 * u),
          child: SizedBox(
            height: altura * u,
            width: larg == null ? null : larg! * u,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14 * u),
              child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (seta) Padding(padding: EdgeInsets.only(right: 8 * u), child: SetaFina(tam: 19 * u, cor: const Color(0xFF4A2F08), cima: true, esp: 0.2)),
                Text('EVOLUIR', textScaler: TextScaler.noScaling, style: letraMesa(tam * u, const Color(0xFF6A4510))),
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
    c.drawRRect(r, Paint()..color = const Color(0xFF111A31));
    c.drawRRect(r.deflate(1.2 * u), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4 * u..color = const Color(0xFF304B78));
    if (v <= 0) return;
    final grande = z.height > 50 * u; // a barra das cartas no painel EVOLUÇÃO: anel em volta e o ouro por dentro
    if (grande && cheia) {
      c.drawRRect(r, Paint()..color = const Color(0xFF7A5A26));
      c.drawRRect(r.deflate(1.5 * u), Paint()..style = PaintingStyle.stroke..strokeWidth = 3 * u..color = const Color(0xFFD0A354));
    }
    final m = grande ? 6 * u : 0.0;
    final f = Rect.fromLTWH(m, m, max((z.width - 2 * m) * v, z.height - 2 * m), z.height - 2 * m);
    final cores = cheia ? const [Color(0xFFF6D67F), Color(0xFFDDA345)] : const [Color(0xFF6DBBF1), Color(0xFF3479C8)];
    c.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(z.height / 2)), Paint()..color = (cheia ? const Color(0x77E0A63E) : const Color(0x553F93E0))..maskFilter = MaskFilter.blur(BlurStyle.outer, 4 * u));
    c.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(z.height / 2)), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(f));
  }

  @override
  bool shouldRepaint(_PintorBarraCopias o) => o.v != v || o.u != u || o.cheia != cheia;
}

/// O botão grande dourado (arte recortada). Apagado quando não há o que fazer.
class BotaoOuroMesa extends StatelessWidget {
  const BotaoOuroMesa(this.texto, {super.key, required this.u, required this.aoTocar, this.seta = false, this.ocupado = false});
  final String texto;
  final double u;
  final bool seta, ocupado;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Pressionavel(
          aoTocar: ocupado ? null : aoTocar,
          child: Opacity(
            opacity: aoTocar == null ? 0.45 : 1,
            child: SizedBox(
              width: 625 * u,
              height: 140 * u,
              child: Stack(alignment: Alignment.center, children: [
                Positioned.fill(child: Image.asset('${pastaMesa}botao.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                if (ocupado)
                  SizedBox.square(dimension: 60 * u, child: CircularProgressIndicator(strokeWidth: 6 * u, color: marinho))
                else
                  SizedBox(
                    width: 530 * u,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (seta) Padding(padding: EdgeInsets.only(right: 26 * u), child: SetaFina(tam: 48 * u, cor: marinho, cima: true, esp: 0.14)),
                        Text(texto, textScaler: TextScaler.noScaling, style: letraMesa(53.8 * u, marinho)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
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
          for (final (i, (id, t)) in const [('todas', 'TODAS'), ('compra', 'COMPRA'), ('venda', 'VENDA'), ('ambos', 'OS DOIS')].indexed) ...[
            if (i > 0) SizedBox(width: 25 * u),
            Expanded(
              child: Semantics(
                button: true,
                selected: id == atual,
                child: Pressionavel(key: Key('filtro_$id'), aoTocar: () => aoTocar(id), child: AbaMesa(u: u, texto: t, ativa: id == atual, altura: 80, raio: 40, tam: 38, apagado: const Color(0xFFA3AEC4))),
              ),
            ),
          ],
        ]),
      );
}

/// Aba ou pílula: dourada quando ativa.
class AbaMesa extends StatelessWidget {
  const AbaMesa({super.key, required this.u, required this.texto, required this.ativa, required this.altura, required this.raio, required this.tam, this.apagado = const Color(0xFF64769A)});
  final double u, altura, raio, tam;
  final String texto;
  final bool ativa;
  final Color apagado;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: PintorCaixa(
          raio: raio * u,
          larg: (ativa ? 4 : 5) * u,
          borda: ativa ? const [Color(0xFFF9E09A), Color(0xFFC9923A)] : azulBorda,
          fundo: ativa ? ouroVivo : const [Color(0xFF141E38), Color(0xFF121B34)],
          brilho: ativa ? const Color(0x99DFA43C) : null,
          brilhoTam: 14 * u,
          fio: ativa ? const Color(0xFFFFF0BC) : null,
          linha: ativa ? const Color(0x55FFF0BC) : null,
          recuo: 7 * u,
          linhaLarg: 2.5 * u,
        ),
        child: SizedBox(
          height: altura * u,
          child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 16 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text(texto, textScaler: TextScaler.noScaling, style: letraMesa(tam * u, ativa ? marinho : apagado))))),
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
  int get tcMesa => numMesa(this['tc']); // Ticker Coins para subir de nível
  bool get noMaximo => nivelMesa >= nivelMaxMesa;
  bool get pronta => !noMaximo && custoMesa > 0 && copias >= custoMesa;
  double get fracCopias => noMaximo ? 1 : (custoMesa <= 0 ? 0 : (copias / custoMesa).clamp(0.0, 1.0));
  String get textoCopias => noMaximo ? 'MÁX' : '$copias/$custoMesa';
  num? get acerto => (this['estatisticas'] as Map?)?['taxa'] as num?;
  String get textoAcerto => acerto == null ? 'SEM PARTIDAS' : 'ACERTO ${acerto!.round()}%';
  bool get avisaAlta => this['direcao'] != 'venda';
  bool get avisaQueda => this['direcao'] != null && this['direcao'] != 'compra';
}

/// O que aparece dentro da tela de um monitor. Desenhado em pontos da arte: [larg] x [alt].
class TelaMonitor extends StatelessWidget {
  const TelaMonitor({super.key, required this.u, required this.carta, required this.larg, required this.alt, this.aoTrocar, this.aoEvoluir, this.aoAbrir});
  final double u, larg, alt;
  final Map<String, dynamic>? carta;
  final VoidCallback? aoTrocar, aoEvoluir, aoAbrir;

  @override
  Widget build(BuildContext context) {
    final s = carta;
    if (s == null) {
      return Pressionavel(
        aoTocar: aoTrocar,
        child: SizedBox(
          width: larg * u,
          height: alt * u,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 74 * u, height: 74 * u, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ouroMesa, width: 4 * u)), child: Icon(Icons.add_rounded, color: ouroMesa, size: 54 * u)),
            SizedBox(height: 16 * u),
            Text('ESCOLHER CARTA', textScaler: TextScaler.noScaling, style: letraMesa(30 * u, cinzaAzul)),
          ]),
        ),
      );
    }
    final pronta = s.pronta && aoEvoluir != null, pe = alt - 266; // o rodapé acompanha a altura da tela
    final baixo = larg < 440, k = baixo ? 0.88 : 1.0; // nos monitores de baixo (de lado), as letras são menores
    final larguraBarra = baixo ? 195.0 : 202.0;
    return SizedBox(
      width: larg * u,
      height: alt * u,
      child: Stack(clipBehavior: Clip.none, children: [
        if (s.pronta) Positioned.fill(left: -13 * u, top: -12 * u, right: -14 * u, bottom: -12 * u, child: IgnorePointer(child: CustomPaint(painter: MolduraAcesa(u)))),
        Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: aoAbrir, child: CustomPaint(painter: GraficoCarta('${s['id']}', larg: larg)))),
        TextoMesa(s.nomeMesa, u: u, x: 17, cap: 20, tam: 32.5 * k, larg: larg - (aoTrocar == null ? 100 : 100)),
        TextoMesa('NÍVEL ${s.nivelMesa}', u: u, x: 17, cap: 180 + pe + (baixo ? 2 : 0), tam: 25.5 * k),
        TextoMesa(s.textoAcerto, u: u, x: 17, cap: 206.5 + pe + (baixo ? 1 : 0), tam: 25 * k, peso: FontWeight.w400, cor: const Color(0xFF93A0B8)),
        Positioned(left: 17 * u, top: (235.5 + pe) * u, child: BarraCopiasMesa(u: u, frac: s.fracCopias, larg: larguraBarra, cheia: s.pronta || s.noMaximo)),
        TextoMesa(s.textoCopias, u: u, x: 17 + larguraBarra + 11, cap: 233 + pe + (baixo ? 1.5 : 0), tam: 25 * k, peso: s.pronta || s.noMaximo ? FontWeight.w500 : FontWeight.w400, cor: s.pronta || s.noMaximo ? const Color(0xFFF0C873) : const Color(0xFF93A0B8)),
        Positioned(right: 15 * u, top: (pronta ? 156 : (baixo ? 205 : 208) + pe) * u, child: IgnorePointer(child: EtiquetaLado(s['direcao'] ?? 'compra', u: u, altura: 42 * (baixo ? 0.93 : 1), tam: 27.5 * k))),
        if (pronta) Positioned(right: 15 * u, top: 208 * u, child: BotaoEvoluir(key: Key('evoluir_${s['id']}'), u: u, seta: true, altura: 44, tam: 26, larg: 145, aoTocar: aoEvoluir)),
        if (aoTrocar != null)
          Positioned(
            right: 2 * u,
            top: 2 * u,
            child: Tooltip(
              message: 'Trocar carta',
              child: Pressionavel(
                key: Key('trocar_${s['id']}'),
                aoTocar: aoTrocar,
                child: Padding(padding: EdgeInsets.fromLTRB(20 * u, 12 * u, 12 * u, 20 * u), child: Image.asset('${pastaMesa}bt_trocar.webp', width: 57 * u, height: 58 * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A moldura dourada acesa do monitor cuja carta pode evoluir.
class MolduraAcesa extends CustomPainter {
  const MolduraAcesa(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final r = RRect.fromRectAndRadius((Offset.zero & z).deflate(6 * u), Radius.circular(9 * u));
    for (final (e, cor, b) in [(16.0, const Color(0xAAEBAE3C), 15.0), (12.0, const Color(0x66FFC95A), 26.0)]) {
      c.drawRRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = e * u..color = cor..maskFilter = MaskFilter.blur(BlurStyle.normal, b * u));
    }
    c.drawRRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = 12 * u
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFBDD84), Color(0xFFDDA13C), Color(0xFFF0C05C)]).createShader(Offset.zero & z));
    c.drawRRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = 3 * u..color = const Color(0xFFFFEDB0));
    c.drawRRect(r.deflate(6 * u), Paint()..style = PaintingStyle.stroke..strokeWidth = 2 * u..color = const Color(0xFF7A5218));
    final f = Rect.fromCenter(center: Offset(z.width / 2, 5 * u), width: z.width * 0.5, height: 8 * u);
    c.drawRect(f, Paint()..shader = const LinearGradient(colors: [Color(0x00FFFBE6), Color(0xFFFFFBE6), Color(0x00FFFBE6)]).createShader(f));
  }

  @override
  bool shouldRepaint(MolduraAcesa o) => o.u != u;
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

/// A carta em miniatura, dentro de um monitorzinho com pé (Biblioteca) ou só a tela (Trocar carta).
class MiniMonitor extends StatelessWidget {
  const MiniMonitor({super.key, required this.u, required this.id, this.pe = true, this.trancada = false, this.ouro = false});
  final double u;
  final String id;
  final bool pe, trancada, ouro;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 168 * u,
        height: (pe ? 126 : 102) * u,
        child: Stack(children: [
          if (pe) Positioned.fill(child: CustomPaint(painter: _PeMini(u, trancada ? 0.55 : 1))),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 102 * u,
            child: CaixaMesa(
              u: u,
              raio: 13,
              larg: 4,
              borda: ouro ? const [Color(0xFF9C8558), Color(0xFF77653F)] : (trancada ? const [Color(0xFF2E3D58), Color(0xFF2A3850)] : const [Color(0xFF324C78), Color(0xFF2C446E)]),
              fundo: const [Color(0xFF12283F), Color(0xFF0E1830)],
              child: trancada
                  ? Center(child: Image.asset('${pastaMesa}cadeado.webp', width: 44 * u, height: 54 * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium))
                  : ClipRRect(borderRadius: BorderRadius.circular(12 * u), child: CustomPaint(size: Size(168 * u, 102 * u), painter: GraficoCarta(id, tela: TelaGrafico.mini))),
            ),
          ),
        ]),
      );
}

class _PeMini extends CustomPainter {
  const _PeMini(this.u, this.f);
  final double u, f;

  @override
  void paint(Canvas c, Size z) {
    final m = z.width / 2;
    final p = Paint()..color = Color.lerp(fundoMesa, const Color(0xFF2C3A56), f)!, q = Paint()..color = Color.lerp(fundoMesa, const Color(0xFF3E4F70), f)!;
    c.drawPath(Path()..addPolygon([Offset(m - 13 * u, 100 * u), Offset(m + 13 * u, 100 * u), Offset(m + 17 * u, 116 * u), Offset(m - 17 * u, 116 * u)], true), p);
    c.drawRRect(RRect.fromLTRBR(m - 38 * u, 116 * u, m + 38 * u, 124 * u, Radius.circular(4 * u)), q);
  }

  @override
  bool shouldRepaint(_PeMini o) => o.u != u || o.f != f;
}

/// Selo "NA MESA".
class SeloNaMesa extends StatelessWidget {
  const SeloNaMesa({super.key, required this.u});
  final double u;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: PintorCaixa(raio: 10 * u, larg: 2.5 * u, borda: const [Color(0xFF226083), Color(0xFF1F5878)], fundo: const [Color(0xFF162F4B), Color(0xFF142A44)]),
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
