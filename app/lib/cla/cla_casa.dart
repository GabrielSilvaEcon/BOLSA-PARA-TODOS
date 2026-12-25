import 'package:flutter/material.dart' hide Semantics, Text;

import '../idioma/pecas.dart';

import '../personagem/aro_vip.dart';
import '../perfil.dart' show imagemAvatar;
import '../perfil_pecas.dart' show ouroClaro, ouroEscuro, rubik;
import '../revelacao.dart' show milhar;
import 'cla_arte.dart';

/// Peças da tela "Meu Clã", nas medidas da arte aprovada (largura 1189): `u` = largura / 1189.
const claNoite = Color(0xFF0E1F2F), claApagado = Color(0xFF8AA3B8), claOuroLetra = Color(0xFFD9B261), claMarrom = Color(0xFF57370F);
const larguraMaxCla = 560.0;

/// Em telas largas o conteúdo não cresce sem fim: fica centralizado com esta escala.
double escalaCla(double largura) => (largura < larguraMaxCla ? largura : larguraMaxCla) / 1189;

TextStyle _lilita(double t, Color cor, {List<Shadow>? sombra, Paint? traco}) => TextStyle(fontFamily: 'Lilita', fontSize: t, height: 1.15, letterSpacing: 0, color: traco == null ? cor : null, foreground: traco, shadows: sombra);

Paint _contorno(double l, Color cor) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = l
  ..strokeJoin = StrokeJoin.round
  ..color = cor;

/// A linha dourada que separa as partes da tela.
class LinhaCla extends StatelessWidget {
  const LinhaCla({super.key, required this.alt});
  final double alt;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: alt,
        width: double.infinity,
        child: Stack(fit: StackFit.expand, children: const [
          DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFA9803F), Color(0xFFE9C674), Color(0xFFA9803F)]))),
          DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.45, 1], colors: [Color(0x00000000), Color(0x8A3A2408)]))),
        ]),
      );
}

/// Etiqueta dourada (sigla do clã e cargo).
class EtiquetaOuro extends StatelessWidget {
  const EtiquetaOuro(this.t, {super.key, required this.u, required this.alt, required this.tam, this.borda = 20});
  final String t;
  final double u, alt, tam, borda;
  @override
  Widget build(BuildContext context) => Container(
        height: alt * u,
        padding: EdgeInsets.symmetric(horizontal: borda * u * .65),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(alt * .24 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1CD86), Color(0xFFBF9856)]),
          boxShadow: [BoxShadow(color: const Color(0x66040A14), blurRadius: 4 * u, offset: Offset(0, 2 * u))],
        ),
        child: Text(t, maxLines: 1, textScaler: TextScaler.noScaling, style: rubik(tam * u, p: FontWeight.w500, cor: claMarrom)),
      );
}

/// A arte do salão atrás do escudo do clã. Em tela larga as pontas somem no fundo.
class FundoSalao extends StatelessWidget {
  const FundoSalao(this.arte, {super.key, required this.u, required this.alt});
  final String arte;
  final double u, alt;
  @override
  Widget build(BuildContext context) {
    final i = Image.asset('assets/cla/$arte.webp', width: 1189 * u, height: alt * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    if (MediaQuery.sizeOf(context).width <= 1190 * u) return i;
    return ShaderMask(blendMode: BlendMode.dstIn, shaderCallback: (r) => const LinearGradient(stops: [0, .12, .88, 1], colors: [Color(0x00000000), Colors.black, Colors.black, Color(0x00000000)]).createShader(r), child: i);
  }
}

/// O nome do clã em branco com contorno e a sigla na etiqueta dourada, sobre o salão. Sem nome, aparece o lugar dele, apagado.
class NomeSiglaCla extends StatelessWidget {
  const NomeSiglaCla(this.nome, this.sigla, {super.key, required this.u, this.chave});
  final String nome, sigla;
  final double u;
  final Key? chave;
  @override
  Widget build(BuildContext context) {
    final n = nome.isEmpty ? 'NOME DO CLÃ' : nome.toUpperCase();
    return Opacity(
      opacity: nome.isEmpty ? .5 : 1,
      child: SizedBox(
        width: 1090 * u,
        height: 80 * u,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            Stack(children: [
              ExcludeSemantics(
                child: Text(n, style: rubik(64 * u, p: FontWeight.w600).copyWith(color: null, foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 9 * u
                  ..strokeJoin = StrokeJoin.round
                  ..color = const Color(0xFF12233A))),
              ),
              Text(n, key: chave, style: rubik(64 * u, p: FontWeight.w600)),
            ]),
            if (sigla.isNotEmpty) ...[SizedBox(width: 22 * u), EtiquetaOuro(sigla.toUpperCase(), u: u, alt: 54, tam: 37, borda: 24)],
          ]),
        ),
      ),
    );
  }
}

/// O rosto do membro no anel dourado.
class FotoMembro extends StatelessWidget {
  const FotoMembro(this.img, {super.key, required this.tam, this.online});
  final Object? img;
  final double tam;
  final bool? online; // bolinha verde ou cinza; nulo = sem bolinha
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: tam,
        child: Stack(clipBehavior: Clip.none, children: [
          AroVip(
            de: img,
            child: Container(
            padding: EdgeInsets.all(tam * .05),
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD3AF6C), Color(0xFF9C773D)])),
            child: ClipOval(child: ColoredBox(color: const Color(0xFFBFD5CF), child: SizedBox.expand(child: imagemAvatar(img)))),
          )),
          if (online != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(width: tam * .3, height: tam * .3, decoration: BoxDecoration(shape: BoxShape.circle, color: online! ? const Color(0xFF45D95F) : const Color(0xFF5B7184), border: Border.all(color: claNoite, width: tam * .05))),
            ),
        ]),
      );
}

/// Etiqueta vermelha ao lado do título, na mesma escala dele.
class EtiquetaAoVivo extends StatelessWidget {
  const EtiquetaAoVivo({super.key});
  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width);
    return Container(
      width: 149 * u,
      height: 52 * u,
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(11 * u), color: const Color(0xFFD53C39)),
      child: Text('AO VIVO', maxLines: 1, textScaler: TextScaler.noScaling, style: rubik(30 * u, p: FontWeight.w500)),
    );
  }
}

/// Topo: voltar, título (com [etiqueta] ao lado e [sob] embaixo, se houver) e o botão da direita.
class TopoCla extends StatelessWidget {
  const TopoCla({super.key, required this.u, required this.titulo, this.direita, this.etiqueta, this.sob});
  final double u;
  final String titulo;
  final Widget? direita, etiqueta, sob;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF142A41), Color(0xFF1E425F)])),
        child: SafeArea(
          bottom: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: (sob == null ? 172 : 162) * u,
              width: 1189 * u,
              child: Padding(padding: EdgeInsets.only(top: sob == null ? 13 * u : 0), child: Stack(alignment: Alignment.center, children: [
                Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(left: 56 * u), child: RedondoCla(key: const Key('cla_voltar'), u: u, icone: Icons.chevron_left_rounded, tam: 98, rotulo: 'Voltar', aoTocar: () => Navigator.of(context).maybePop()))),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 190 * u),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [Stack(children: [
                      ExcludeSemantics(child: Text(titulo, maxLines: 1, textScaler: TextScaler.noScaling, style: _lilita(82 * u, Colors.white, traco: _contorno(11 * u, const Color(0xFF3B2711)), sombra: [Shadow(color: const Color(0x99040A14), blurRadius: 8 * u, offset: Offset(0, 5 * u))]))),
                      ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.2, .85], colors: [Color(0xFFF3D183), Color(0xFFCE9F4C)]).createShader(r),
                        child: Text(titulo, maxLines: 1, textScaler: TextScaler.noScaling, style: _lilita(82 * u, Colors.white)),
                      ),
                    ]), if (etiqueta != null) ...[SizedBox(width: 26 * u), etiqueta!]]),
                  ),
                ),
                if (direita != null) Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(right: 56 * u), child: direita)),
              ])),
            ),
            if (sob != null) SizedBox(height: 63 * u, child: Transform.translate(offset: Offset(0, -31 * u), child: OverflowBox(maxHeight: 94 * u, alignment: Alignment.topCenter, child: sob))),
            Container(height: 3 * u, color: const Color(0xFF365873)),
            Container(height: 5 * u, color: const Color(0xFF14293D)),
            LinhaCla(alt: 12 * u),
          ]),
        ),
      );
}

/// O salão com o brasão, o nome, a barra de nível e a linha de pontos; embaixo dele encostam as abas.
class SalaoCla extends StatelessWidget {
  const SalaoCla({super.key, required this.u, required this.cla, required this.abas, this.baixo = false, this.faixa = false});
  final double u;
  final Map<String, dynamic> cla;
  final Widget abas;

  /// Com o teclado aberto (ou em tela baixa) fica só a faixa das abas: o espaço é das mensagens.
  final bool baixo;

  /// Em GUERRA e MEMBROS o salão vira uma faixa baixa, sem o brasão: o espaço é do gráfico e da lista.
  final bool faixa;

  @override
  Widget build(BuildContext context) {
    final pontos = ((cla['pontos_guerra'] as num?) ?? 0).toInt(), fim = (cla['nivel_fim'] as num?)?.toInt();
    final online = ((cla['membros_lista'] as List?) ?? const []).whereType<Map>().where((m) => m['online'] == true).length;
    Text t(String s, double tam, Color cor, [FontWeight p = FontWeight.w400]) => Text(s, maxLines: 1, style: rubik(tam * u, p: p, cor: cor, sombra: [Shadow(color: const Color(0xB3060E1A), blurRadius: 5 * u, offset: Offset(0, 2 * u))]));
    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        height: (baixo ? 142 : (faixa ? 290 : 588)) * u,
        width: double.infinity,
        child: Stack(children: [
          Positioned.fill(bottom: 18 * u, child: Image.asset('assets/cla/${faixa ? 'guerra' : 'casa'}_salao.webp', fit: BoxFit.cover, alignment: baixo ? Alignment.bottomCenter : Alignment.center, filterQuality: FilterQuality.medium)),
          Center(
            child: SizedBox(
              width: 1189 * u,
              child: Stack(children: [
                if (!baixo && !faixa) ...[
                  Positioned(left: 88 * u, top: 68 * u, width: 242 * u, height: 318 * u, child: FittedBox(child: BrasaoClan(brasao: cla['brasao'] as String?, tamanho: 240 * u))),
                  Positioned(
                    left: 384 * u,
                    top: 102 * u,
                    width: 720 * u,
                    height: 78 * u,
                    child: Row(children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Stack(children: [
                            ExcludeSemantics(child: Text('${cla['nome']}'.toUpperCase(), maxLines: 1, style: _lilita(63 * u, Colors.white, traco: _contorno(8 * u, const Color(0xFF10213A)), sombra: [Shadow(color: const Color(0xB3040A14), blurRadius: 6 * u, offset: Offset(0, 4 * u))]))),
                            Text('${cla['nome']}'.toUpperCase(), maxLines: 1, style: _lilita(63 * u, Colors.white)),
                          ]),
                        ),
                      ),
                      SizedBox(width: 22 * u),
                      EtiquetaOuro('${cla['sigla']}', u: u, alt: 52, tam: 33.5, borda: 26),
                    ]),
                  ),
                  Positioned(left: 386 * u, top: 194 * u, width: 716 * u, child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    t('NÍVEL ${cla['nivel']}', 39.5, claOuroLetra, FontWeight.w500),
                    t(fim == null ? milhar(pontos) : '${milhar(pontos)} / ${milhar(fim)}', 39, claOuroLetra, FontWeight.w500),
                  ])),
                  Positioned(left: 385 * u, top: 251 * u, width: 718 * u, height: 38 * u, child: _Barra(u: u, frac: fim == null || fim <= 0 ? 1 : (pontos / fim).clamp(0.0, 1.0))),
                  Positioned(
                    left: 386 * u,
                    top: 308 * u,
                    height: 50 * u,
                    child: Row(children: [
                      Image.asset('assets/ranking/icone_trofeu.webp', width: 41 * u, height: 41 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                      SizedBox(width: 14 * u),
                      KeyedSubtree(key: const Key('cla_pontos'), child: t('${milhar(pontos)} ponto${pontos == 1 ? '' : 's'}', 36.5, const Color(0xFFF2F5F8))),
                      SizedBox(width: 38 * u),
                      Container(width: 24 * u, height: 24 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF45D95F), boxShadow: [BoxShadow(color: const Color(0x9945D95F), blurRadius: 12 * u, spreadRadius: 2 * u)])),
                      SizedBox(width: 15 * u),
                      KeyedSubtree(key: const Key('cla_online'), child: t('$online online', 35.5, const Color(0xFF9DAEBB))),
                    ]),
                  ),
                ],
              ]),
            ),
          ),
          Positioned(left: 0, right: 0, bottom: 0, child: LinhaCla(alt: 18 * u)),
          Positioned(left: 0, right: 0, bottom: 9 * u, height: 127 * u, child: Center(child: SizedBox(width: 1189 * u, child: abas))),
        ]),
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra({required this.u, required this.frac});
  final double u, frac;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(4 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(19 * u), color: const Color(0xFF122338), border: Border.all(color: const Color(0xFFB08B4E), width: 4 * u)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: frac,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14 * u), gradient: const LinearGradient(colors: [Color(0xFFBE8845), Color(0xFFEAD27A)])),
              child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(14 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .5, 1], colors: [Color(0x40FFFFFF), Color(0x00FFFFFF), Color(0x33573000)]))),
            ),
          ),
        ),
      );
}

/// As três abas de pasta: BATE-PAPO, GUERRA e MEMBROS.
class AbasCla extends StatelessWidget {
  const AbasCla({super.key, required this.u, required this.atual, required this.aoTocar, required this.membros, required this.aoVivo});
  final double u;
  final int atual, membros;
  final ValueChanged<int> aoTocar;
  final bool aoVivo;

  static const _abas = [('papo', 'BATE-PAPO', 58.0, 347.0, 49.0), ('guerra', 'GUERRA', 422.0, 345.0, 47.0), ('membros', 'MEMBROS', 784.0, 346.0, 51.0)];

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        for (final (i, (id, t, x, w, ic)) in _abas.indexed)
          Positioned(
            left: x * u,
            top: 17 * u,
            width: w * u,
            bottom: i == atual ? 0 : 9 * u,
            child: Semantics(
              button: true,
              selected: i == atual,
              label: t,
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('cla_aba_$id'),
                behavior: HitTestBehavior.opaque,
                onTap: () => aoTocar(i),
                child: CustomPaint(
                  painter: _PintorAba(u, i == atual),
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i == atual ? 9 * u : 0, left: 14 * u, right: (i == 2 ? 46 : 14) * u),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Image.asset('assets/cla/aba_$id.webp', width: ic * u, color: i == atual ? claMarrom : const Color(0xFF86A5C1), filterQuality: FilterQuality.medium),
                        SizedBox(width: 16 * u),
                        Text(t, maxLines: 1, style: _lilita(39.8 * u, i == atual ? claMarrom : const Color(0xFF86A5C1), sombra: i == atual ? null : [Shadow(color: const Color(0x99060E1A), offset: Offset(0, 2 * u), blurRadius: 3 * u)])),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (aoVivo)
          Positioned(
            left: 640 * u,
            top: 0,
            width: 124 * u,
            height: 40 * u,
            child: IgnorePointer(
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDB4343), Color(0xFFC63236)])),
                child: Text('AO VIVO', maxLines: 1, style: rubik(26 * u, p: FontWeight.w500)),
              ),
            ),
          ),
        Positioned(
          left: 1067 * u,
          top: 10 * u,
          width: 58 * u,
          height: 42 * u,
          child: IgnorePointer(
            child: Container(alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(12 * u), color: const Color(0xFF0F2134)), child: Text('$membros', maxLines: 1, style: rubik(30 * u, p: FontWeight.w500))),
          ),
        ),
      ]);
}

class _PintorAba extends CustomPainter {
  _PintorAba(this.u, this.ligada);
  final double u;
  final bool ligada;
  @override
  void paint(Canvas c, Size s) {
    final r = Radius.circular(22 * u), z = Offset.zero & s;
    final forma = RRect.fromRectAndCorners(z, topLeft: r, topRight: r);
    if (ligada) {
      c.save();
      c.clipRect(Rect.fromLTRB(-60 * u, -60 * u, s.width + 60 * u, s.height - 9 * u));
      c.drawRRect(forma, Paint()
        ..color = const Color(0x80F0C15F)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 22 * u));
      c.restore();
    }
    c.drawRRect(forma, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ligada ? const [Color(0xFFE8BF6B), Color(0xFFC39452)] : const [Color(0xFF1D3F61), Color(0xFF182B43)]).createShader(z));
    final l = (ligada ? 5 : 4) * u, d = l / 2;
    final borda = Path()
      ..moveTo(d, s.height - (ligada ? 9 * u : 0))
      ..lineTo(d, 22 * u)
      ..arcToPoint(Offset(22 * u, d), radius: Radius.circular(22 * u - d))
      ..lineTo(s.width - 22 * u, d)
      ..arcToPoint(Offset(s.width - d, 22 * u), radius: Radius.circular(22 * u - d))
      ..lineTo(s.width - d, s.height - (ligada ? 9 * u : 0));
    c.drawPath(borda, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l
      ..color = ligada ? const Color(0xFFF2D38C) : const Color(0xFF31557A));
  }

  @override
  bool shouldRepaint(_PintorAba o) => o.u != u || o.ligada != ligada;
}

/// Botão redondo azul de anel dourado (voltar, engrenagem e "+").
class RedondoCla extends StatelessWidget {
  const RedondoCla({super.key, required this.u, this.icone, this.arte, required this.tam, this.rotulo, this.aoTocar});
  final double u, tam;
  final IconData? icone;
  final String? arte; // desenho de assets/cla no lugar do ícone

  /// Sem [aoTocar] é só o desenho: quem recebe o toque é o menu em volta.
  final String? rotulo;
  final VoidCallback? aoTocar;
  @override
  Widget build(BuildContext context) {
    final desenho = Container(
      width: 110 * u,
      height: 110 * u,
      padding: EdgeInsets.all(6 * u),
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE3BF78), Color(0xFF9A733A)]), boxShadow: [BoxShadow(color: const Color(0x80040A14), blurRadius: 8 * u, offset: Offset(0, 5 * u))]),
      child: Container(
        padding: EdgeInsets.all(3 * u),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF0F2438)),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF356A93), width: 3 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B5E85), Color(0xFF17385A)])),
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF0CE86), Color(0xFFC99A4C)]).createShader(r),
            child: OverflowBox(maxWidth: double.infinity, maxHeight: double.infinity, child: arte != null ? Image.asset('assets/cla/$arte.webp', width: tam * u, filterQuality: FilterQuality.medium) : icone == Icons.add_rounded ? _Mais(48 * u) : Icon(icone, size: tam * u, color: Colors.white)),
          ),
        ),
      ),
    );
    if (aoTocar == null) return ExcludeSemantics(child: desenho);
    return Semantics(button: true, label: rotulo, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: aoTocar, child: desenho));
  }
}

/// O "+" grosso da arte (o do ícone é fino).
class _Mais extends StatelessWidget {
  const _Mais(this.lado);
  final double lado;
  @override
  Widget build(BuildContext context) {
    Widget barra(double l, double a) => Container(width: l, height: a, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(lado)));
    return Stack(alignment: Alignment.center, children: [barra(lado, lado * .2), barra(lado * .2, lado)]);
  }
}

/// O botão dourado de enviar, com o aviãozinho.
class BotaoEnviarCla extends StatelessWidget {
  const BotaoEnviarCla({super.key, required this.u, required this.ocupado, required this.aoTocar});
  final double u;
  final bool ocupado;
  final VoidCallback aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Enviar',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: ocupado ? null : aoTocar,
          child: Container(
            width: 110 * u,
            height: 110 * u,
            padding: EdgeInsets.all(8 * u),
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ouroClaro, ouroEscuro]), boxShadow: [BoxShadow(color: const Color(0x80040A14), blurRadius: 8 * u, offset: Offset(0, 5 * u))]),
            child: Container(
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF8A6228), width: 2.5 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3D27E), Color(0xFFC08C45)])),
              child: ocupado ? Padding(padding: EdgeInsets.all(24 * u), child: CircularProgressIndicator(strokeWidth: 5 * u, color: claMarrom)) : CustomPaint(painter: _Aviao()),
            ),
          ),
        ),
      );
}

class _Aviao extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 94, p = Paint()..color = const Color(0xFF634016);
    Offset o(double x, double y) => Offset((47 + x) * k, (47 + y) * k);
    c.drawPath(Path()..addPolygon([o(26, -26), o(-29, -2), o(-14, 7)], true), p);
    c.drawPath(Path()..addPolygon([o(26, -26), o(-7, 11), o(10, 26)], true), p);
    c.drawPath(Path()..addPolygon([o(-10, 12), o(-10, 25), o(-3, 17)], true), p);
  }

  @override
  bool shouldRepaint(_Aviao o) => false;
}
