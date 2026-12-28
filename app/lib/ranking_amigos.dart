import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'cla/cla_casa.dart' show FotoMembro, LinhaCla;
import 'escudo.dart' show Escudo;
import 'perfil.dart' show imagemAvatar;
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'social.dart' show BotaoLiso, CartaoAmigo, CorLisa;
import 'toque.dart';

/// As peças da aba Ranking da tela Amigos: o pódio dos três primeiros, a faixa de quanto falta, os cartões dos outros e a sua posição.
/// Medidas em [u] = largura / 1189 (as mesmas da tela Amigos); as do pódio, em [_k] = largura / 1449, que é a largura da arte.
double _k(double u) => u * 1189 / 1449;

/// O valor pronto para mostrar: o texto, o desenho ao lado e a cor (verde ou vermelho nos retornos).
typedef ValorRanking = ({String texto, Widget Function(double tam) icone, Color? cor});

const _lugares = [ // por colocação: centro e raio do rosto, plaquinha, e onde ficam o nome e o valor na pedra
  (c: Offset(725, 217), r: 102.0, placa: Offset(674, 302), larg: 102.0, x: 725.0, y: 428.0),
  (c: Offset(348, 269), r: 93.0, placa: Offset(299, 341), larg: 98.0, x: 346.0, y: 459.0),
  (c: Offset(1103, 295), r: 91.0, placa: Offset(1054, 365), larg: 97.0, x: 1103.0, y: 479.0),
];

class PodioAmigos extends StatelessWidget {
  const PodioAmigos({super.key, required this.u, required this.linhas, required this.valor, required this.aoTocar, this.aoConvidar});
  final double u;
  final List<Map> linhas; // até três, do primeiro ao terceiro
  final ValorRanking Function(Map) valor;
  final void Function(Map) aoTocar;
  final VoidCallback? aoConvidar; // lugar vazio: chamar um amigo

  @override
  Widget build(BuildContext context) {
    final k = _k(u);
    return SizedBox(
      width: 1449 * k,
      height: 643 * k,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: Image.asset('assets/amigos/podio.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
        for (var i = 0; i < 3; i++) ..._lugar(i, i < linhas.length ? linhas[i] : null, k),
      ]),
    );
  }

  List<Widget> _lugar(int i, Map? x, double k) {
    final l = _lugares[i], larg = (i == 0 ? 350.0 : 316.0) * k, v = x == null ? null : valor(x);
    return [
      Positioned(
        left: (l.c.dx - l.r) * k,
        top: (l.c.dy - l.r) * k,
        width: 2 * l.r * k,
        height: 2 * l.r * k,
        child: Semantics(
          button: true,
          label: x == null ? 'Convidar um amigo' : 'Ver perfil de ${x['nome']}',
          child: Toque(
            key: Key('ra_podio_${i + 1}'),
            behavior: HitTestBehavior.opaque,
            onTap: x == null ? aoConvidar : () => aoTocar(x),
            child: ClipOval(
              child: ColoredBox(
                color: x == null ? const Color(0xFF1B3974) : const Color(0xFFBFD5CF),
                child: x == null ? Icon(Icons.person_add_alt_1_rounded, size: 84 * k, color: const Color(0xFF7795B5)) : imagemAvatar(x['avatar_img']),
              ),
            ),
          ),
        ),
      ),
      Positioned(left: l.placa.dx * k, top: l.placa.dy * k, width: l.larg * k, child: IgnorePointer(child: Image.asset('assets/amigos/lugar_${i + 1}.webp', filterQuality: FilterQuality.medium))),
      Positioned(
        left: l.x * k - larg / 2,
        top: l.y * k,
        width: larg,
        child: IgnorePointer(
          child: Column(children: [
            SizedBox(
              height: 64 * k,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(x == null ? 'Vaga livre' : '${x['coroa'] == true ? '👑 ' : ''}${x['nome']}', maxLines: 1, style: rubik(52 * k, p: FontWeight.w600, cor: x == null ? const Color(0xFF9EB5C9) : Colors.white)),
                  if (x?['eu'] == true) ...[SizedBox(width: 15 * k), EtiquetaVoce(k: k)],
                ]),
              ),
            ),
            SizedBox(height: 5 * k),
            if (v != null)
              SizedBox(
                height: 68 * k,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (v.cor == null) TextoOuro(v.texto, tam: 60 * k) else Text(v.texto, style: rubik(56 * k, p: FontWeight.w600, cor: v.cor!)),
                    SizedBox(width: 14 * k),
                    v.icone(60 * k),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    ];
  }
}

class EtiquetaVoce extends StatelessWidget {
  const EtiquetaVoce({super.key, required this.k});
  final double k;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: 15 * k, vertical: 5 * k),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(40 * k), border: Border.all(color: const Color(0xFFE9B644), width: 3 * k)),
        child: Text('VOCÊ', style: rubik(31 * k, p: FontWeight.w500, cor: const Color(0xFFF1C151))),
      );
}

/// A faixa dourada: quanto falta para passar quem está na frente.
class FaixaFalta extends StatelessWidget {
  const FaixaFalta({super.key, required this.u, required this.texto, this.seta = true});
  final double u;
  final String texto;
  final bool seta;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 92 * u,
        child: Stack(alignment: Alignment.center, children: [
          LinhaCla(alt: 12 * u),
          Container(
            width: 1077 * u,
            padding: EdgeInsets.all(6 * u),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24 * u),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8D873), Color(0xFFC38229)]),
              boxShadow: [BoxShadow(color: const Color(0x99050B16), blurRadius: 14 * u, offset: Offset(0, 6 * u))],
            ),
            child: Container(
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: 40 * u),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18 * u),
                border: Border.all(color: const Color(0x99C68523), width: 3 * u),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF5C851), Color(0xFFE4A233)]),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (seta) ...[CustomPaint(size: Size(37 * u, 46 * u), painter: const _SetaVerde()), SizedBox(width: 20 * u)],
                  Text(texto, key: const Key('ra_falta'), maxLines: 1, style: rubik(41 * u, p: FontWeight.w600, cor: const Color(0xFF55300A))),
                ]),
              ),
            ),
          ),
        ]),
      );
}

class _SetaVerde extends CustomPainter {
  const _SetaVerde();
  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final p = Path()..addPolygon([Offset(w / 2, 0), Offset(w, h * .5), Offset(w * .74, h * .5), Offset(w * .74, h), Offset(w * .26, h), Offset(w * .26, h * .5), Offset(0, h * .5)], true);
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7BE06A), Color(0xFF2F9A3C)]).createShader(Offset.zero & z));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w * .07
          ..color = const Color(0xFF1C6B2A));
  }

  @override
  bool shouldRepaint(_SetaVerde o) => false;
}

/// Do quarto lugar em diante.
class CartaoRanking extends StatelessWidget {
  const CartaoRanking({super.key, required this.u, required this.x, required this.valor, required this.aoTocar, this.aoDesafiar});
  final double u;
  final Map x;
  final ValorRanking valor;
  final VoidCallback aoTocar;
  final VoidCallback? aoDesafiar;

  @override
  Widget build(BuildContext context) {
    final dv = x['divisao'] as Map?, eu = x['eu'] == true, usuario = '${x['usuario'] ?? ''}';
    return CartaoAmigo(
      u: u,
      x: x,
      alt: 144,
      foto: 107,
      folga: 18,
      aceso: eu,
      antes: SizedBox(width: 70 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text('${x['pos'] ?? '—'}º', style: rubik(45 * u, p: FontWeight.w600)))),
      titulo: '${x['coroa'] == true ? '👑 ' : ''}${x['nome']}',
      iconeSub: dv == null ? null : Escudo.de(dv, tamanho: 46 * u),
      sub: dv != null ? '${dv['nome']}' : (usuario.isEmpty ? '' : '@$usuario'),
      aoTocar: aoTocar,
      fim: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 270 * u),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(valor.texto, style: rubik(43 * u, p: FontWeight.w600, cor: valor.cor ?? Colors.white)),
              SizedBox(width: 13 * u),
              valor.icone(48 * u),
            ]),
          ),
        ),
        if (eu) ...[SizedBox(width: 35 * u), SizedBox(width: 211 * u, child: Center(child: EtiquetaVoce(k: u)))]
        else if (aoDesafiar != null) ...[SizedBox(width: 35 * u), BotaoLiso('DESAFIAR', key: Key('ra_desafiar_${x['h']}'), u: u, larg: 211, alt: 74, tam: 34, cor: CorLisa.ouro, aoTocar: aoDesafiar)],
      ],
    );
  }
}

/// O rodapé dourado com a sua posição, sempre à vista.
class RodapePosicao extends StatelessWidget {
  const RodapePosicao({super.key, required this.u, required this.eu, required this.valor, this.hoje});
  final double u;
  final Map eu;
  final ValorRanking valor;
  final ({String texto, bool sobe})? hoje;

  static const _marrom = Color(0xFF55300A);

  @override
  Widget build(BuildContext context) {
    final dv = eu['divisao'] as Map?;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6CB55), Color(0xFFE8AA3C)]),
        boxShadow: [BoxShadow(color: const Color(0x99050B16), blurRadius: 18 * u, offset: Offset(0, -6 * u))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        LinhaCla(alt: 11 * u),
        SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: 1077 * u,
              height: 160 * u,
              child: Row(children: [
                FotoMembro(eu['avatar_img'], tam: 120 * u),
                SizedBox(width: 24 * u),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Text('SUA POSIÇÃO: ${eu['pos'] == null ? '—' : '${eu['pos']}º'}', key: const Key('rk_sua_posicao'), style: rubik(44 * u, p: FontWeight.w600, cor: _marrom))),
                    if (dv != null)
                      Row(children: [
                        Escudo.de(dv, tamanho: 48 * u),
                        SizedBox(width: 9 * u),
                        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('${dv['nome']}', style: rubik(35 * u, cor: _marrom)))),
                      ]),
                  ]),
                ),
                SizedBox(width: 20 * u),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 400 * u),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(valor.texto, key: const Key('rk_meu_valor'), style: rubik(55 * u, p: FontWeight.w600, cor: _marrom)),
                        SizedBox(width: 13 * u),
                        valor.icone(58 * u),
                      ]),
                    ),
                    if (hoje != null) Text(hoje!.texto, key: const Key('rk_hoje'), style: rubik(34 * u, p: FontWeight.w600, cor: hoje!.sobe ? const Color(0xFF1C7A35) : const Color(0xFFA8271F))),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
