import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import '../idioma/idioma.dart' show tr;
import '../idioma/pecas.dart';

import '../animacoes.dart' show Pressionavel;
import '../grafico_carta.dart' show GraficoCarta, TelaGrafico;

/// O resumo do setup numa linha só: "Padrão de candle: possível reversão de alta quando o preço..." vira "Possível reversão de alta".
/// O texto inteiro encolhia até ficar ilegível.
String resumoCurto(String s) {
  final t = tr(s).replaceFirst(RegExp(r'^[^:.]{1,24}: '), '').split(RegExp(r'[.:] |, | (quando|when|cuando) ')).first.replaceFirst(RegExp(r'\.$'), '').trim();
  return t.isEmpty ? '' : t[0].toUpperCase() + t.substring(1);
}

/// A janela que abre no lugar da boleta quando um setup ativa, nas medidas da arte aprovada (largura 1125, y contado do topo do painel).
/// O dono vê risco, retorno e escolhe quanto entrar; o adversário vê só qual setup foi e que o outro está decidindo.
class JanelaSetup extends StatelessWidget {
  const JanelaSetup({
    super.key,
    required this.id,
    required this.nome,
    required this.resumo,
    required this.licao,
    required this.compra,
    required this.bonus,
    required this.combo,
    required this.dono,
    required this.nomeDono,
    required this.segundos,
    required this.fracao,
    this.risco,
    this.retorno,
    this.quantidade = '',
    this.pct = 50,
    this.aoEscolher,
    this.aoEntrar,
    this.aoRecusar,
  });

  final String id, nome, resumo, licao, nomeDono, quantidade;
  final bool compra, dono;
  final double bonus; // % a mais no lucro (nível do setup)
  final List<String> combo; // os outros setups que confirmaram o mesmo sentido
  final int segundos;
  final double fracao, pct;
  final String? risco, retorno;
  final ValueChanged<double>? aoEscolher;
  final VoidCallback? aoEntrar, aoRecusar;

  static const larguraMax = 500.0;
  static double altura(double w, {required bool dono}) => (dono ? 1066 : 566) * min(w, larguraMax) / 1125;

  static const _verde = Color(0xFF4FCB85), _verm = Color(0xFFE9545A), _ouro = Color(0xFFF2B84B);

  static TextStyle _l(double t, Color c, [FontWeight p = FontWeight.w700]) => TextStyle(fontFamily: 'Nunito', fontSize: t, fontWeight: p, color: c, height: 1.2);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final w = min(bc.maxWidth, larguraMax), u = w / 1125;
        final cor = combo.isNotEmpty ? _ouro : (compra ? _verde : _verm), sentido = compra ? _verde : _verm;
        Widget em(double x0, double y0, double x1, double y1, Widget f, {Alignment al = Alignment.centerLeft, bool cabe = true}) => Positioned(
              left: x0 * u,
              top: y0 * u,
              width: (x1 - x0) * u,
              height: (y1 - y0) * u,
              child: cabe ? Align(alignment: al, child: FittedBox(fit: BoxFit.scaleDown, alignment: al, child: f)) : f,
            );
        Widget t(String s, double tam, Color c, [FontWeight p = FontWeight.w700]) => Text(s, maxLines: 1, textScaler: TextScaler.noScaling, style: _l(tam * u, c, p));
        Widget valor(double x0, double x1, String rot, String v, Color c) => em(
              x0, 480, x1, 624,
              Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(26 * u), border: Border.all(color: c.withValues(alpha: 0.75), width: max(1, 4 * u))),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [t(rot, 33, Color.lerp(c, Colors.white, .1)!, FontWeight.w800), t(v, 52, Colors.white, FontWeight.w900)]),
                ),
              ),
              cabe: false,
            );
        return Center(
          child: SizedBox(
            width: w,
            height: altura(bc.maxWidth, dono: dono),
            child: Stack(children: [
              Positioned(left: 38 * u, top: 4 * u, width: 1049 * u, height: (dono ? 1050 : 550) * u, child: CustomPaint(painter: _Painel(u, cor))),
              // topo: título e a contagem
              if (combo.isEmpty)
                em(150, 58, 930, 122, _titulo(u, dono ? 'SETUP ATIVADO' : '${nomeDono.toUpperCase()} ATIVOU'), al: Alignment.center)
              else ...[
                em(150, 40, 930, 104, KeyedSubtree(key: const Key('combo'), child: _titulo(u, dono ? 'COMBO!' : 'COMBO de $nomeDono!')), al: Alignment.center),
                em(150, 104, 930, 146, t('$nome + ${combo.join(' + ')} no mesmo sentido${dono ? ' · Alvo 3:1' : ''}', 31, const Color(0xFFE9D9B0)), al: Alignment.center),
              ],
              em(946, 36, 1052, 142, CustomPaint(painter: _Relogio(fracao, combo.isEmpty ? cor : _ouro), child: Center(child: t('$segundos', 48, Colors.white, FontWeight.w900))), cabe: false),
              // o monitor com o desenho do setup
              em(76, 176, 420, 460, CustomPaint(painter: _Monitor(u, cor)), cabe: false),
              Positioned(
                left: 103 * u,
                top: 214 * u,
                child: ClipRRect(borderRadius: BorderRadius.circular(5 * u), child: CustomPaint(size: Size(289 * u, 175.5 * u), painter: GraficoCarta(id, tela: TelaGrafico.mini))),
              ),
              em(450, 190, 1050, 252, t(nome.toUpperCase(), 48, Colors.white, FontWeight.w900)),
              Positioned(
                left: 450 * u,
                top: 250 * u,
                width: 600 * u,
                height: 48 * u,
                child: Align(alignment: Alignment.centerLeft, child: Text(resumoCurto(resumo), maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: _l(36 * u, const Color(0xFF9DB0BD), FontWeight.w600))),
              ),
              Positioned(
                left: 450 * u,
                top: 312 * u,
                height: 56 * u,
                child: Row(children: [
                  _etiqueta(u, compra ? 'COMPRA' : 'VENDA', sentido, compra ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
                  SizedBox(width: 18 * u),
                  _etiqueta(u, '+${bonus.toStringAsFixed(bonus % 1 == 0 ? 0 : 1).replaceAll('.', ',')}% de bônus', _ouro),
                ]),
              ),
              Positioned(
                left: 450 * u,
                top: 378 * u,
                width: 600 * u,
                height: 84 * u,
                child: Align(alignment: Alignment.centerLeft, child: Text(licao, maxLines: 2, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: _l(33 * u, const Color(0xFFA9B9C4), FontWeight.w600))),
              ),
              if (dono) ...[
                valor(91, 546, 'RISCO', risco ?? '—', _verm),
                valor(579, 1034, 'RETORNO', retorno ?? '—', _verde),
                em(91, 652, 1034, 712, t('Quanto entrar?', 40, const Color(0xFFC9D4DC)), al: Alignment.center),
                for (final (i, p) in const [25.0, 50.0, 75.0, 100.0].indexed)
                  em(
                    91 + 242.3 * i, 720, 307 + 242.3 * i, 810,
                    _Botao(
                      key: Key('setup_pct_${p.round()}'),
                      u: u,
                      fala: 'Entrar com ${p.round()}% do saldo',
                      marcado: pct == p,
                      cores: pct == p ? const [Color(0xFFFFD97A), Color(0xFFD08E2D)] : const [Color(0xFF29405A), Color(0xFF1D2D45)],
                      borda: pct == p ? const Color(0xFFFFE9A8) : const Color(0xFF48647F),
                      brilho: pct == p ? const Color(0xFFF2A93B) : null,
                      aoTocar: aoEscolher == null ? null : () => aoEscolher!(p),
                      child: t('${p.round()}%', 43, pct == p ? const Color(0xFF6B4410) : Colors.white, FontWeight.w800),
                    ),
                    cabe: false,
                  ),
                em(91, 820, 1034, 872, t(quantidade, 34, const Color(0xFF7F92A2), FontWeight.w600), al: Alignment.center),
                em(
                  91, 900, 686, 1006,
                  _Botao(key: const Key('setup_entrar'), u: u, fala: 'Entrar na operação', cores: const [Color(0xFF3FCB74), Color(0xFF1E8F4C)], borda: const Color(0xFF5BE394), brilho: const Color(0xFF2FBF68), aoTocar: aoEntrar, child: t('ENTRAR', 52, Colors.white, FontWeight.w900)),
                  cabe: false,
                ),
                em(
                  719, 900, 1034, 1006,
                  _Botao(key: const Key('setup_recusar'), u: u, fala: 'Recusar', cores: const [Color(0xFF4A2A36), Color(0xFF8E2229)], borda: const Color(0xFFD9484E), aoTocar: aoRecusar, child: t('RECUSAR', 43, Colors.white, FontWeight.w900)),
                  cabe: false,
                ),
              ] else
                em(91, 474, 1034, 530, t('Decidindo se entra. A partida está pausada para os dois.', 34, const Color(0xFFC9D4DC)), al: Alignment.center),
            ]),
          ),
        );
      });

  Widget _titulo(double u, String s) => Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/avisos/ic_raio.webp', height: 68 * u),
        SizedBox(width: 22 * u),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.2, .85], colors: [Color(0xFFFFE08A), Color(0xFFE0A23A)]).createShader(r),
          child: Text(s, maxLines: 1, textScaler: TextScaler.noScaling, style: _l(56 * u, Colors.white, FontWeight.w900)),
        ),
        SizedBox(width: 22 * u),
        Image.asset('assets/avisos/ic_raio.webp', height: 68 * u),
      ]);

  Widget _etiqueta(double u, String s, Color c, [IconData? icone]) => Container(
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: 18 * u),
        decoration: BoxDecoration(
          color: Color.alphaBlend(c.withValues(alpha: 0.2), const Color(0xFF14263A)),
          borderRadius: BorderRadius.circular(13 * u),
          border: Border.all(color: c.withValues(alpha: 0.85), width: max(1, 3.5 * u)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(s, maxLines: 1, textScaler: TextScaler.noScaling, style: _l(33 * u, Color.lerp(c, Colors.white, .12)!, FontWeight.w800)),
          if (icone != null) Icon(icone, size: 40 * u, color: Color.lerp(c, Colors.white, .12)),
        ]),
      );
}

Path _oitavado(Rect r, double k) => Path()
  ..addPolygon([
    Offset(r.left + k, r.top), Offset(r.right - k, r.top), Offset(r.right, r.top + k), Offset(r.right, r.bottom - k), //
    Offset(r.right - k, r.bottom), Offset(r.left + k, r.bottom), Offset(r.left, r.bottom - k), Offset(r.left, r.top + k),
  ], true);

/// Botão de cantos cortados com fio por dentro.
class _Botao extends StatelessWidget {
  const _Botao({super.key, required this.u, required this.fala, required this.cores, required this.borda, required this.child, this.brilho, this.marcado, this.aoTocar});
  final double u;
  final String fala;
  final List<Color> cores;
  final Color borda;
  final Color? brilho;
  final bool? marcado;
  final VoidCallback? aoTocar;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: aoTocar != null,
        selected: marcado,
        label: fala,
        excludeSemantics: true,
        onTap: aoTocar,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: aoTocar == null ? 0.45 : 1,
            child: CustomPaint(painter: _PintorBotao(u, cores, borda, brilho), child: Center(child: child)),
          ),
        ),
      );
}

class _PintorBotao extends CustomPainter {
  const _PintorBotao(this.u, this.cores, this.borda, this.brilho);
  final double u;
  final List<Color> cores;
  final Color borda;
  final Color? brilho;

  @override
  void paint(Canvas c, Size z) {
    final r = Offset.zero & z, f = _oitavado(r.deflate(2 * u), 22 * u);
    if (brilho != null) c.drawPath(f, Paint()..color = brilho!.withValues(alpha: 0.6)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
    c.drawPath(f, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cores[0], Colors.black, .35)!, Color.lerp(cores[1], Colors.black, .35)!]).createShader(r));
    final d = _oitavado(r.deflate(10 * u), 19 * u);
    c.drawPath(d, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(r));
    c.drawPath(d, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * u
      ..color = borda.withValues(alpha: 0.65));
    c.drawPath(f, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, 4 * u)
      ..color = borda);
    final l = Rect.fromCenter(center: Offset(z.width / 2, z.height - 8 * u), width: z.width * .6, height: 5 * u);
    c.drawRect(l, Paint()..shader = LinearGradient(colors: [borda.withValues(alpha: 0), Color.lerp(borda, Colors.white, .5)!, borda.withValues(alpha: 0)]).createShader(l));
  }

  @override
  bool shouldRepaint(_PintorBotao o) => o.u != u || o.borda != borda || o.cores[0] != cores[0];
}

/// O vidro do painel: dois cantos cortados, borda acesa, circuito à esquerda e um gráfico apagado à direita.
class _Painel extends CustomPainter {
  const _Painel(this.u, this.cor);
  final double u;
  final Color cor;

  @override
  void paint(Canvas c, Size z) {
    final k = 56 * u, q = 30 * u, r = Radius.circular(q);
    final f = Path()
      ..moveTo(k, 0)
      ..lineTo(z.width - q, 0)
      ..arcToPoint(Offset(z.width, q), radius: r)
      ..lineTo(z.width, z.height - k)
      ..lineTo(z.width - k, z.height)
      ..lineTo(q, z.height)
      ..arcToPoint(Offset(0, z.height - q), radius: r)
      ..lineTo(0, k)
      ..close();
    c.drawPath(f, Paint()..color = cor.withValues(alpha: 0.45)..maskFilter = MaskFilter.blur(BlurStyle.normal, 20 * u));
    final alto = Color.alphaBlend(cor.withValues(alpha: 0.2), const Color(0xFF14283A));
    c.drawPath(f, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .45, 1], colors: [alto, const Color(0xFF15263A), const Color(0xFF111C31)]).createShader(Offset.zero & z));
    c.save();
    c.clipPath(f);
    c.drawCircle(Offset(210 * u, 290 * u), 260 * u, Paint()..shader = RadialGradient(colors: [cor.withValues(alpha: 0.22), cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: Offset(210 * u, 290 * u), radius: 260 * u)));
    final fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * u
      ..color = cor.withValues(alpha: 0.2);
    for (final (y, x, s) in const [(146.0, 188.0, -1), (166.0, 86.0, 1), (194.0, 150.0, -1), (262.0, 44.0, 1), (300.0, 60.0, 1), (420.0, 32.0, -1)]) {
      c.drawPath(Path()..moveTo(0, (y + 26 * s) * u)..lineTo(24 * u, (y + 26 * s) * u)..lineTo(48 * u, y * u)..lineTo(max(48, x) * u, y * u), fio);
      c.drawCircle(Offset((max(48.0, x) + 6) * u, y * u), 6 * u, fio);
    }
    // gráfico apagado subindo, atrás do nome
    const vs = [[720, 384, 30, 1], [752, 352, 46, 1], [784, 330, 34, 0], [800, 366, 56, 0], [830, 356, 30, 1], [862, 320, 54, 1], [886, 282, 40, 0], [908, 310, 38, 0], [930, 330, 26, 1], [952, 292, 56, 1], [976, 262, 30, 1], [1000, 240, 40, 1], [1022, 226, 26, 0]];
    for (final (i, v) in vs.indexed) {
      final p = Paint()..color = (v[3] == 1 ? const Color(0xFF3FB574) : const Color(0xFFE25450)).withValues(alpha: 0.1 + 0.02 * i);
      c.drawRect(Rect.fromCenter(center: Offset(v[0] * u, v[1] * u), width: 13 * u, height: v[2] * u), p);
      c.drawRect(Rect.fromCenter(center: Offset(v[0] * u, v[1] * u), width: 2.4 * u, height: v[2] * 1.8 * u), p);
    }
    c.restore();
    c.drawPath(f, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.4, 5 * u)
      ..color = cor.withValues(alpha: 0.85));
    void luz(Offset a, Offset b) {
      final l = Rect.fromPoints(a, b).inflate(2.5 * u), claro = Color.lerp(cor, Colors.white, .65)!, vert = a.dx == b.dx;
      c.drawRect(l, Paint()..shader = LinearGradient(begin: vert ? Alignment.topCenter : Alignment.centerLeft, end: vert ? Alignment.bottomCenter : Alignment.centerRight, colors: [claro.withValues(alpha: 0), claro, claro.withValues(alpha: 0)]).createShader(l));
    }

    luz(Offset(z.width * .3, 0), Offset(z.width * .75, 0));
    luz(Offset(z.width * .3, z.height), Offset(z.width * .7, z.height));
    luz(Offset(0, z.height * .3), Offset(0, z.height * .6));
    luz(Offset(z.width, z.height * .35), Offset(z.width, z.height * .65));
  }

  @override
  bool shouldRepaint(_Painel o) => o.u != u || o.cor != cor;
}

/// O anel da contagem, que esvazia no sentido do relógio.
class _Relogio extends CustomPainter {
  const _Relogio(this.f, this.cor);
  final double f;
  final Color cor;

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), r = z.width * .44, e = z.width * .105, v = f < .25 ? const Color(0xFFFF5A5A) : cor;
    c.drawCircle(o, r, Paint()..color = const Color(0x55101C2C));
    c.drawCircle(o, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = e
      ..color = v.withValues(alpha: 0.25));
    c.drawArc(Rect.fromCircle(center: o, radius: r), -pi / 2, 2 * pi * f.clamp(0.0, 1.0), false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = e
      ..color = v);
  }

  @override
  bool shouldRepaint(_Relogio o) => o.f != f || o.cor != cor;
}

/// Caixa e pé do monitor (a tela é o gráfico do setup).
class _Monitor extends CustomPainter {
  const _Monitor(this.u, this.cor);
  final double u;
  final Color cor;

  @override
  void paint(Canvas c, Size z) {
    c.translate(-76 * u, -176 * u); // mesmas medidas da arte
    Paint d(Color a, Color b, Rect r) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]).createShader(r);
    Rect r(double x0, double y0, double x1, double y1) => Rect.fromLTRB(x0 * u, y0 * u, x1 * u, y1 * u);
    c.drawOval(r(110, 432, 385, 462), Paint()..color = const Color(0x66040A14));
    final borda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..color = const Color(0xFF0B1422);
    Path tr(List<double> p) => Path()..addPolygon([for (var i = 0; i < p.length; i += 2) Offset(p[i] * u, p[i + 1] * u)], true);
    for (final p in [tr([219, 396, 275, 396, 279, 430, 215, 430]), tr([188, 428, 306, 428, 316, 444, 316, 452, 178, 452, 178, 444])]) {
      c.drawPath(p, d(const Color(0xFF4A5C70), const Color(0xFF2C3A4C), p.getBounds()));
      c.drawPath(p, borda);
    }
    final cx = r(90, 191, 404, 402), rr = RRect.fromRectAndRadius(cx, Radius.circular(15 * u));
    c.drawRRect(rr, Paint()..color = cor.withValues(alpha: 0.35)..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 * u));
    c.drawRRect(rr, d(const Color(0xFF51647A), const Color(0xFF334357), cx));
    c.drawRRect(rr, borda);
    c.drawRRect(RRect.fromRectAndRadius(r(100, 211, 395, 392), Radius.circular(7 * u)), Paint()..color = const Color(0xFF0B1626));
  }

  @override
  bool shouldRepaint(_Monitor o) => o.u != u || o.cor != cor;
}
