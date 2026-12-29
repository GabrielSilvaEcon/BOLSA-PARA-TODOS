import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'efeitos_home.dart' show Efeitos;
import 'pecas_ouro.dart' show barlow;
import 'som.dart';
import 'toque.dart';

const _cinza = Color(0xFFBAC4D1), _verde = Color(0xFF42C881);

/// Painel azul com fio dourado (ou azul) do resultado. Medidas em pontos da tela aprovada (1189 de largura); [u] = pontos de tela por ponto da arte.
class PainelResultado extends StatelessWidget {
  const PainelResultado({super.key, required this.u, required this.alt, required this.child, this.azul = false, this.aoTocar});
  final double u, alt;
  final Widget child;
  final bool azul;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final p = CustomPaint(painter: _PintorPainel(u, azul), child: SizedBox(height: alt * u, width: double.infinity, child: child));
    return aoTocar == null ? p : Semantics(button: true, child: Toque(behavior: HitTestBehavior.opaque, onTap: aoTocar, child: p));
  }
}

class _PintorPainel extends CustomPainter {
  const _PintorPainel(this.u, this.azul);
  final double u;
  final bool azul;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset.zero & z;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((26 - d) * u));
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);
    c.drawRRect(r(0).shift(Offset(0, 6 * u)), Paint()..color = const Color(0x80030815)..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u));
    c.drawRRect(r(0), deg(azul ? const [Color(0xFF34569A), Color(0xFF305194)] : const [Color(0xFFDDB354), Color(0xFFC69C52), Color(0xFFAB843F)]));
    c.drawRRect(r(azul ? 4 : 5), deg(azul ? const [Color(0xFF25427B), Color(0xFF23407B)] : const [Color(0xFF294A86), Color(0xFF1E3F80), Color(0xFF153679)]));
  }

  @override
  bool shouldRepaint(_PintorPainel o) => o.u != u || o.azul != azul;
}

/// Texto que encolhe em vez de cortar, com o tamanho em pontos da arte.
Widget _t(double u, String t, double tam, {bool forte = true, Color cor = Colors.white, Alignment al = Alignment.center, Key? key}) =>
    FittedBox(fit: BoxFit.scaleDown, alignment: al, child: Text(t, key: key, maxLines: 1, textScaler: TextScaler.noScaling, style: barlow(tam * u, forte: forte, cor: cor)));

/// O disco dourado com a seta: em todo painel que abre alguma coisa ao toque.
class DiscoAbrir extends StatelessWidget {
  const DiscoAbrir({super.key, required this.u, this.tam = 58});
  final double u, tam;

  @override
  Widget build(BuildContext context) => Container(
        width: tam * u,
        height: tam * u,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFCD86D), Color(0xFFF0B637), Color(0xFFDB9321)]),
          border: Border.all(color: const Color(0xFF976318), width: 3 * u),
          boxShadow: [BoxShadow(color: const Color(0x80FFB832), blurRadius: 12 * u)],
        ),
        child: Icon(Icons.chevron_right_rounded, size: tam * .8 * u, color: const Color(0xFF3A2506)),
      );
}

/// Um prêmio: a figura com o brilho da cor dela, o valor e, se houver, a linha de baixo.
class CartaoPremio extends StatelessWidget {
  const CartaoPremio({super.key, required this.u, required this.arte, required this.brilho, required this.valor, required this.rotulo, this.aoTocar});
  final double u;
  final String arte, valor, rotulo;
  final Color brilho;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => PainelResultado(
        u: u,
        alt: 262,
        aoTocar: aoTocar,
        child: Stack(children: [
          Positioned(left: 0, right: 0, top: 4 * u, height: 190 * u, child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(radius: .75, colors: [brilho.withValues(alpha: .42), brilho.withValues(alpha: 0)])))),
          Positioned(left: 24 * u, right: 24 * u, top: 22 * u, height: 128 * u, child: Image.asset(arte, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
          Positioned(left: 14 * u, right: 14 * u, top: 152 * u, height: 58 * u, child: _t(u, valor, 49)),
          Positioned(left: 14 * u, right: 14 * u, top: 207 * u, height: 40 * u, child: _t(u, rotulo, 33, cor: _cinza)),
          if (aoTocar != null) Positioned(right: 12 * u, top: 12 * u, child: DiscoAbrir(u: u, tam: 50)),
        ]),
      );
}

/// As operações da partida: quantas foram e quantas acertaram. O toque abre a lista.
class CartaoOperacoes extends StatelessWidget {
  const CartaoOperacoes({super.key, required this.u, required this.total, required this.acertos, required this.aoTocar});
  final double u;
  final int total, acertos;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => PainelResultado(
        u: u,
        alt: 262,
        aoTocar: aoTocar,
        child: Stack(children: [
          Positioned(left: 14 * u, right: 14 * u, top: 34 * u, height: 104 * u, child: _t(u, '$total', 96)),
          Positioned(left: 14 * u, right: 14 * u, top: 138 * u, height: 40 * u, child: _t(u, total == 1 ? 'OPERAÇÃO' : 'OPERAÇÕES', 33, cor: _cinza)),
          Positioned(left: 40 * u, right: 40 * u, top: 187 * u, child: Container(height: 3 * u, color: const Color(0xFF3B5C97))),
          Positioned(left: 14 * u, right: 14 * u, top: 200 * u, height: 44 * u, child: _t(u, acertos == 1 ? '1 acerto' : '$acertos acertos', 38, cor: acertos > 0 ? _verde : _cinza)),
          Positioned(right: 12 * u, top: 12 * u, child: DiscoAbrir(u: u, tam: 50)),
        ]),
      );
}

/// Barra da liga: dourada até onde estava; o pedaço ganho é verde, o perdido é vermelho.
class BarraLiga extends StatelessWidget {
  const BarraLiga({super.key, required this.u, required this.antes, required this.agora});
  final double u, antes, agora;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(double.infinity, 42 * u), painter: _PintorBarra(u, antes, agora));
}

class _PintorBarra extends CustomPainter {
  const _PintorBarra(this.u, this.antes, this.agora);
  final double u, antes, agora;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset.zero & z, raio = Radius.circular(z.height / 2);
    c.drawRRect(RRect.fromRectAndRadius(a, raio), Paint()..color = const Color(0xFFACA076));
    final d = a.deflate(4 * u);
    c.drawRRect(RRect.fromRectAndRadius(d, raio), Paint()..color = const Color(0xFF223C76));
    final m = d.deflate(3 * u), x0 = m.left + m.width * (antes < agora ? antes : agora), x1 = m.left + m.width * (antes < agora ? agora : antes), ganhou = agora >= antes;
    if (x1 - m.left < 1) return;
    final cheio = RRect.fromRectAndRadius(Rect.fromLTRB(m.left, m.top, x1, m.bottom), raio), cor = ganhou ? const Color(0xFF46E07A) : const Color(0xFFE8504E);
    if (x1 > x0) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x0, m.top, x1, m.bottom), raio), Paint()..color = cor.withValues(alpha: .7)..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * u));
    c.save();
    c.clipRRect(cheio);
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(m);
    c.drawRect(Rect.fromLTRB(m.left, m.top, x0, m.bottom), deg(const [Color(0xFFF8D16D), Color(0xFFEAB242), Color(0xFFD2942D)]));
    c.drawRect(Rect.fromLTRB(x0, m.top, x1, m.bottom), deg(ganhou ? const [Color(0xFF9BF7B0), Color(0xFF4FDC6A), Color(0xFF22A24A)] : const [Color(0xFFFFA39B), Color(0xFFE8504E), Color(0xFFA82D30)]));
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorBarra o) => o.u != u || o.antes != antes || o.agora != agora;
}

/// O Mentor, o primeiro painel do resultado: rosto, até três notas em anéis e o botão que abre a análise. Sem notas, a [frase] no lugar.
class PainelMentor extends StatelessWidget {
  const PainelMentor({super.key, required this.u, required this.notas, required this.frase, required this.fase, this.gratis, this.aoTocar});
  final double u, fase; // fase: 0 a 1, os anéis enchendo
  final List<Map> notas;
  final String frase;

  /// Consultas grátis que ainda restam hoje (nulo: a análise já está aberta).
  final int? gratis;
  final VoidCallback? aoTocar;

  /// "Gestão de risco" vira "Risco" e "Leitura de mercado", "Leitura": o nome inteiro fica na análise do Mentor.
  static String curto(String n) {
    final x = n.trim().split(' '), p = x.first == 'Leitura' ? x.first : x.last;
    return p.isEmpty ? n : p[0].toUpperCase() + p.substring(1);
  }

  Widget _nota(Map n) {
    final v = (n['valor'] as num).round(), cor = v >= 70 ? const Color(0xFF35D67C) : (v >= 40 ? const Color(0xFFFFC429) : const Color(0xFFFF5A6E));
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      SizedBox.square(
        dimension: 150 * u,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox.square(dimension: 136 * u, child: CircularProgressIndicator(value: (v / 100).clamp(0.0, 1.0) * fase, strokeWidth: 14 * u, strokeCap: StrokeCap.round, color: cor, backgroundColor: const Color(0xFF4B6493))),
          _t(u, '$v', 62),
        ]),
      ),
      SizedBox(height: 50 * u, child: _t(u, curto('${n['nome']}'), 40, forte: false, cor: const Color(0xFFDCE5F0))),
    ]);
  }

  @override
  Widget build(BuildContext context) => _Destaque(
        u: u,
        alt: 478,
        aoTocar: aoTocar,
        child: Stack(children: [
          Positioned(left: 0, top: 0, width: 420 * u, height: 478 * u, child: const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(-.3, -.2), radius: .6, colors: [Color(0x55F0B637), Color(0x00F0B637)])))),
          Positioned(
            left: 40 * u,
            top: 34 * u,
            width: 268 * u,
            height: 268 * u,
            child: Container(
              padding: EdgeInsets.all(10 * u),
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8D77D), Color(0xFFDB9B32), Color(0xFFAB701F)]), boxShadow: [BoxShadow(color: const Color(0x99000000), blurRadius: 10 * u, offset: Offset(0, 4 * u))]),
              child: ClipOval(child: Image.asset('assets/mentor/rosto.webp', fit: BoxFit.cover)),
            ),
          ),
          Positioned(left: 340 * u, right: 34 * u, top: 28 * u, height: 58 * u, child: _t(u, 'ANÁLISE DO MENTOR', 50, cor: const Color(0xFFFFD663), al: Alignment.centerLeft)),
          Positioned(
            left: 330 * u,
            right: 24 * u,
            top: 96 * u,
            height: 214 * u,
            child: notas.isEmpty
                ? Align(alignment: Alignment.centerLeft, child: Text(frase, textScaler: TextScaler.noScaling, style: barlow(48 * u, forte: true, cor: const Color(0xFFDCE5F0))))
                : Row(key: const Key('mentor_notas'), children: [for (final n in notas) Expanded(child: _nota(n))]),
          ),
          Positioned(
            left: 34 * u,
            right: 34 * u,
            top: 334 * u,
            height: 112 * u,
            child: aoTocar == null
                ? const SizedBox()
                : BotaoResultado(
                    key: const Key('mentor_abrir'),
                    u: u,
                    alt: 112,
                    cor: CorResultado.ouro,
                    aoTocar: aoTocar,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('VER ANÁLISE', textScaler: TextScaler.noScaling, style: barlow(48 * u, forte: true, cor: const Color(0xFF3A2506))),
                      if ((gratis ?? 0) > 0) ...[
                        SizedBox(width: 22 * u),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 18 * u, vertical: 4 * u),
                          decoration: BoxDecoration(color: const Color(0xFF14803A), borderRadius: BorderRadius.circular(30 * u)),
                          child: Text('GRÁTIS', textScaler: TextScaler.noScaling, style: barlow(36 * u, forte: true)),
                        ),
                      ],
                    ]),
                  ),
          ),
        ]),
      );
}

/// O painel mais importante do resultado: azul mais claro, moldura dourada grossa e um brilho que respira em volta.
class _Destaque extends StatefulWidget {
  const _Destaque({required this.u, required this.alt, required this.child, this.aoTocar});
  final double u, alt;
  final Widget child;
  final VoidCallback? aoTocar;

  @override
  State<_Destaque> createState() => _DestaqueState();
}

class _DestaqueState extends State<_Destaque> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400), value: .5);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final liga = widget.aoTocar != null && Efeitos.ligados(context); // sem análise para abrir, ele não chama
    if (liga && !_c.isAnimating) _c.repeat(reverse: true);
    if (!liga && _c.isAnimating) _c.value = .5;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final painel = AnimatedBuilder(
      animation: _c,
      builder: (_, filho) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE79A), Color(0xFFE9AE3A), Color(0xFFB87A22)]),
          boxShadow: [BoxShadow(color: Color.fromRGBO(255, 196, 60, .25 + .4 * Curves.easeInOut.transform(_c.value)), blurRadius: (26 + 26 * _c.value) * u, spreadRadius: 2 * u)],
        ),
        child: filho,
      ),
      child: Padding(
        padding: EdgeInsets.all(8 * u),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25 * u),
          child: DecoratedBox(
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B69BC), Color(0xFF24509F), Color(0xFF173C86)])),
            child: SizedBox(height: (widget.alt - 16) * u, width: double.infinity, child: widget.child),
          ),
        ),
      ),
    );
    return widget.aoTocar == null ? painel : Semantics(button: true, child: Toque(behavior: HitTestBehavior.opaque, onTap: widget.aoTocar!, child: painel));
  }
}

/// Miolo do [BotaoResultado]: fundo escuro, degradê e filete de dentro.
enum CorResultado {
  azul(0xFF1D3A76, [0xFF3B60A1, 0xFF30569E, 0xFF284D96], 0x6678A6D6),
  noite(0xFF163067, [0xFF244588, 0xFF203E7D, 0xFF1A3775], 0x4D749BC7),
  verde(0xFF0B4A17, [0xFF46C94B, 0xFF23A02F, 0xFF0F7A20], 0x9966E86A),
  ouro(0xFF976318, [0xFFFCD86D, 0xFFF0B637, 0xFFDB9321], 0xB3FFF2C0);

  const CorResultado(this.sulco, this.miolo, this.filete);
  final int sulco, filete;
  final List<int> miolo;
}

/// Botão do resultado e da busca: moldura dourada e miolo da [cor], que afunda ao toque.
class BotaoResultado extends StatefulWidget {
  const BotaoResultado({super.key, required this.u, required this.child, required this.aoTocar, this.alt = 124, this.cor = CorResultado.azul});
  final double u, alt;
  final Widget child;
  final CorResultado cor;
  final VoidCallback? aoTocar;

  @override
  State<BotaoResultado> createState() => _BotaoResultadoState();
}

class _BotaoResultadoState extends State<BotaoResultado> {
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Toque(
          behavior: HitTestBehavior.opaque,
          onTap: widget.aoTocar == null
              ? null
              : () {
                  Som.tocar('toque');
                  return widget.aoTocar!(); // devolve a ação: o Toque espera ela terminar
                },
          child: CustomPaint(
              painter: _PintorBotao(widget.u, widget.cor),
              child: SizedBox(height: widget.alt * widget.u, child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 26 * widget.u), child: FittedBox(fit: BoxFit.scaleDown, child: widget.child)))),
            ),
        ),
      );
}

class _PintorBotao extends CustomPainter {
  const _PintorBotao(this.u, this.cor);
  final double u;
  final CorResultado cor;

  @override
  void paint(Canvas c, Size z) {
    final a = Offset.zero & z;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((26 - d * .8) * u));
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);
    c.drawRRect(r(0).shift(Offset(0, 6 * u)), Paint()..color = const Color(0x99030815)..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u));
    c.drawRRect(r(0), deg(const [Color(0xFFECBE5A), Color(0xFFD19D3E), Color(0xFFB27E34)]));
    c.drawRRect(r(6), Paint()..color = Color(cor.sulco));
    c.drawRRect(r(9), deg([for (final x in cor.miolo) Color(x)]));
    c.drawRRect(r(14), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5 * u..color = Color(cor.filete));
    if (cor == CorResultado.ouro) c.drawRRect(r(-2), Paint()..style = PaintingStyle.stroke..strokeWidth = 10 * u..color = const Color(0x99FFB832)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
    if (cor == CorResultado.verde || cor == CorResultado.ouro) {
      for (final (y, f) in [(9 * u, 1.0), (z.height - 8 * u, .8)]) {
        final l = Rect.fromCenter(center: Offset(z.width / 2, y), width: z.width * .75, height: 5 * u);
        c.drawRect(l, Paint()..shader = LinearGradient(colors: [const Color(0x00E9FFD0), const Color(0xFFE9FFD0).withValues(alpha: f), const Color(0x00E9FFD0)]).createShader(l));
      }
    }
  }

  @override
  bool shouldRepaint(_PintorBotao o) => o.u != u || o.cor != cor;
}

/// Verde dos números bons do resultado.
const verdeResultado = _verde;
