import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'perfil_pecas.dart' show rubik;

/// Peças de Conquistas e Replay, nas medidas das artes aprovadas (largura 1449): `u` = largura / 1449.
const larguraMaxArte = 560.0;
double escalaArte(double largura) => (largura < larguraMaxArte ? largura : larguraMaxArte) / 1449;

const ouroLetra = Color(0xFFD9B565), cinzaLetra = Color(0xFF8FA3B5), fundoNoite = Color(0xFF0D1929);

/// Botão redondo de voltar: aro dourado e fio azul por dentro.
class VoltarOuro extends StatelessWidget {
  const VoltarOuro({super.key, required this.u, required this.tam, this.aoTocar});
  final double u, tam;
  final VoidCallback? aoTocar; // nulo = sai da tela
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Voltar',
        child: GestureDetector(
          key: const Key('voltar'),
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar ?? () => Navigator.of(context).maybePop(),
          child: CustomPaint(size: Size.square(tam * u), painter: _PintorVoltar(u)),
        ),
      );
}

/// O mesmo disco do voltar, com outro desenho dentro.
class DiscoOuro extends StatelessWidget {
  const DiscoOuro({super.key, required this.u, required this.tam, required this.child});
  final double u, tam;
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PintorVoltar(u, seta: false), child: SizedBox.square(dimension: tam * u, child: child));
}

/// Os três pontos ligados de compartilhar, em dourado (dentro do [DiscoOuro]).
class PintorCompartilhar extends CustomPainter {
  const PintorCompartilhar(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), p = Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEFD28C), Color(0xFFC9983F)]).createShader(Offset.zero & s);
    final a = o + Offset(-28, 1) * u, b = o + Offset(24, -27) * u, d = o + Offset(24, 28) * u;
    final l = Paint()
      ..shader = p.shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7 * u;
    c.drawLine(a, b, l);
    c.drawLine(a, d, l);
    for (final z in [a, b, d]) {
      c.drawCircle(z, 12.5 * u, p);
    }
  }

  @override
  bool shouldRepaint(PintorCompartilhar o) => o.u != u;
}

/// O disco com o X de fechar a janela.
class FecharOuro extends StatelessWidget {
  const FecharOuro({super.key, required this.u, required this.tam, this.aoTocar});
  final double u, tam;
  final VoidCallback? aoTocar; // nulo = sai da tela
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Fechar',
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: aoTocar ?? () => Navigator.of(context).maybePop(), child: DiscoOuro(u: u, tam: tam, child: CustomPaint(painter: _Xis(u * tam / 131)))),
      );
}

/// O X grosso de fechar.
class _Xis extends CustomPainter {
  const _Xis(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), d = 20 * u;
    for (final (cor, dy) in [(const Color(0x80050B16), 4 * u), (const Color(0xFFF8E9C2), 0.0)]) {
      final p = Paint()
        ..color = cor
        ..strokeWidth = 14 * u
        ..strokeCap = StrokeCap.round;
      c.drawLine(o + Offset(-d, -d + dy), o + Offset(d, d + dy), p);
      c.drawLine(o + Offset(d, -d + dy), o + Offset(-d, d + dy), p);
    }
  }

  @override
  bool shouldRepaint(_Xis o) => o.u != u;
}

class _PintorVoltar extends CustomPainter {
  _PintorVoltar(this.u, {this.seta = true});
  final double u;
  final bool seta;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    Shader deg(List<Color> l) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(Offset.zero & s);
    c.drawCircle(o.translate(0, 6 * u), r, Paint()..color = const Color(0x99040A14)..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u));
    c.drawCircle(o, r, Paint()..shader = deg(const [Color(0xFFE8C987), Color(0xFF94682F)]));
    c.drawCircle(o, r - 6.5 * u, Paint()..shader = deg(const [Color(0xFF123150), Color(0xFF0F2747)]));
    c.drawCircle(o, r - 14 * u, Paint()..shader = deg(const [Color(0xFF1B4870), Color(0xFF123054)]));
    c.drawCircle(o, r - 14 * u, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * u
      ..color = const Color(0xFF2B6296));
    if (!seta) return;
    final k = r / (77 * u);
    c.drawPath(
        Path()
          ..moveTo(o.dx + 10 * u * k, o.dy - 27 * u * k)
          ..lineTo(o.dx - 17 * u * k, o.dy)
          ..lineTo(o.dx + 10 * u * k, o.dy + 27 * u * k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10.5 * u * k
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..shader = deg(const [Color(0xFFEFD28C), Color(0xFFC9983F)]));
  }

  @override
  bool shouldRepaint(_PintorVoltar o) => o.u != u;
}

/// Painel azul de borda dourada. [fio] = o fio azul por dentro; [luz] = brilho dourado em volta; [apagado] = borda azul.
class PainelOuro extends StatelessWidget {
  const PainelOuro({super.key, required this.u, required this.child, this.alt, this.borda = 6, this.raio = 40, this.fio = false, this.luz = false, this.apagado = false, this.cores});
  final double u, borda, raio;
  final double? alt;
  final bool fio, luz, apagado;
  final List<Color>? cores;
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorPainel(u, borda, raio, fio, luz, apagado, cores ?? (apagado ? const [Color(0xFF14243A), Color(0xFF101D30)] : const [Color(0xFF183754), Color(0xFF122139)])),
        child: SizedBox(height: alt, width: double.infinity, child: child),
      );
}

class _PintorPainel extends CustomPainter {
  _PintorPainel(this.u, this.borda, this.raio, this.fio, this.luz, this.apagado, this.cores);
  final double u, borda, raio;
  final bool fio, luz, apagado;
  final List<Color> cores;
  @override
  void paint(Canvas c, Size s) {
    final area = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(area.deflate(d * u), Radius.circular((raio - d) * u));
    if (luz) {
      c.drawRRect(r(2), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18 * u
        ..color = const Color(0x8CD99A35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 15 * u));
    } else {
      c.drawRRect(r(0).shift(Offset(0, 8 * u)), Paint()..color = const Color(0x80050B16)..maskFilter = MaskFilter.blur(BlurStyle.normal, 11 * u));
    }
    c.drawRRect(r(0), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: apagado ? const [Color(0xFF3F5D7A), Color(0xFF2A4258)] : const [Color(0xFFD6B570), Color(0xFF90713C)]).createShader(area));
    c.drawRRect(r(borda), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores).createShader(area));
    if (fio) {
      c.drawRRect(r(borda + 7), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * u
        ..color = apagado ? const Color(0xFF20344D) : const Color(0xFF284B6C));
    }
    if (luz) {
      for (final (al, be) in const [(Alignment.topCenter, Axis.horizontal), (Alignment.bottomCenter, Axis.horizontal), (Alignment.centerLeft, Axis.vertical), (Alignment.centerRight, Axis.vertical)]) {
        final o = al.withinRect(area.deflate(borda / 2 * u)), deitada = be == Axis.horizontal;
        brilho(c, o, deitada ? s.width * .33 : borda * u, deitada ? borda * u : s.height * .3, u);
      }
    }
  }

  @override
  bool shouldRepaint(_PintorPainel o) => o.u != u || o.apagado != apagado || o.cores != cores;
}

/// O reflexo claro que corre no meio de um fio dourado.
void brilho(Canvas c, Offset o, double meiaLarg, double meiaAlt, double u) {
  final deitada = meiaLarg > meiaAlt, g = (deitada ? meiaAlt : meiaLarg);
  void faixa(double esp, Color cor, double borrao) {
    final a = Rect.fromCenter(center: o, width: deitada ? meiaLarg * 2 : esp, height: deitada ? esp : meiaAlt * 2);
    c.drawRect(
        a,
        Paint()
          ..maskFilter = borrao > 0 ? MaskFilter.blur(BlurStyle.normal, borrao) : null
          ..shader = LinearGradient(begin: deitada ? Alignment.centerLeft : Alignment.topCenter, end: deitada ? Alignment.centerRight : Alignment.bottomCenter, colors: [cor.withValues(alpha: 0), cor, cor.withValues(alpha: 0)]).createShader(a));
  }

  faixa(g * 3, const Color(0x59F3B54A), 11 * u);
  faixa(g, const Color(0xFFFFF0A8), 0);
  faixa(g * .5, const Color(0xFFFFFBD8), 0);
}

/// A linha dourada que separa o topo e o rodapé, com o reflexo no meio.
class LinhaLuz extends StatelessWidget {
  const LinhaLuz({super.key, required this.u, required this.alt, this.soLuz = false});
  final double u, alt;

  /// Só o brilho do meio, sem a faixa (sobre a borda de um painel).
  final bool soLuz;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(double.infinity, alt * u), painter: _PintorLinha(u, soLuz));
}

class _PintorLinha extends CustomPainter {
  _PintorLinha(this.u, this.soLuz);
  final double u;
  final bool soLuz;
  @override
  void paint(Canvas c, Size s) {
    if (!soLuz) c.drawRect(Offset.zero & s, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD0B06E), Color(0xFFAF8848), Color(0xFF7D5A2C)]).createShader(Offset.zero & s));
    brilho(c, s.center(Offset.zero), 330 * u, s.height, u);
  }

  @override
  bool shouldRepaint(_PintorLinha o) => o.u != u || o.soLuz != soLuz;
}

/// Botão dourado de cantos redondos.
class BotaoOuro extends StatelessWidget {
  const BotaoOuro(this.t, {super.key, required this.u, required this.larg, required this.alt, required this.tam, required this.aoTocar, this.azul = false});
  final String t;
  final double u, larg, alt, tam;

  /// Miolo azul com moldura dourada, em vez de todo dourado.
  final bool azul;
  final VoidCallback? aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: aoTocar != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: Opacity(
            opacity: aoTocar == null ? .5 : 1,
            child: CustomPaint(
              painter: _PintorBotao(u, azul),
              child: SizedBox(
                width: larg * u,
                height: alt * u,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20 * u),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(t, maxLines: 1, style: TextStyle(fontFamily: 'Rubik', fontSize: tam * u, height: 1.15, letterSpacing: 0, fontWeight: FontWeight.w600, color: azul ? Colors.white : const Color(0xFF6B4312))),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _PintorBotao extends CustomPainter {
  _PintorBotao(this.u, this.azul);
  final double u;
  final bool azul;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((24 - d * .8) * u));
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);
    c.drawRRect(r(0).shift(Offset(0, 5 * u)), Paint()..color = const Color(0xAA040A14)..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u));
    if (azul) {
      c.drawRRect(r(0), deg(const [Color(0xFFE6CE8C), Color(0xFF9A7A43)]));
      c.drawRRect(r(7.5), Paint()..color = const Color(0xFF12304F));
      c.drawRRect(r(11), deg(const [Color(0xFF3C80AC), Color(0xFF205180)]));
      c.drawRRect(r(15), deg(const [Color(0xFF276399), Color(0xFF17426A)]));
    } else {
      c.drawRRect(r(0), deg(const [Color(0xFFF3DC95), Color(0xFF8E5F1A)]));
      c.drawRRect(r(3), deg(const [Color(0xFFFBE7A4), Color(0xFFCFA555)]));
      c.drawRRect(r(9), deg(const [Color(0xFFEBC568), Color(0xFFE5BE62), Color(0xFFB3832E)]));
    }
  }

  @override
  bool shouldRepaint(_PintorBotao o) => o.u != u || o.azul != azul;
}

/// Janela no estilo das telas novas. O conteúdo recebe a medida `u`; quando não cabe (ou com o teclado aberto), ele rola.
Future<T?> janelaOuro<T>(BuildContext context, List<Widget> Function(BuildContext, double) corpo) => showDialog<T>(
      context: context,
      barrierColor: const Color(0xCC060C18),
      builder: (c) => MediaQuery.withNoTextScaling(
        child: LayoutBuilder(builder: (c, z) {
          final u = escalaArte(z.maxWidth), m = MediaQuery.of(c);
          return AnimatedPadding(
            duration: const Duration(milliseconds: 120),
            padding: m.viewInsets + m.viewPadding + EdgeInsets.symmetric(vertical: 30 * u),
            child: Center(
              child: SizedBox(
                width: 1240 * u,
                child: Material(
                  type: MaterialType.transparency,
                  child: PainelOuro(
                    u: u,
                    fio: true,
                    child: Padding(
                      padding: EdgeInsets.all(12 * u),
                      child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(52 * u, 46 * u, 52 * u, 50 * u), child: Column(mainAxisSize: MainAxisSize.min, children: corpo(c, u))),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );

/// Campo de texto azul-noite que acende em dourado.
class CampoOuro extends StatelessWidget {
  const CampoOuro(this.rotulo, {super.key, required this.u, required this.controle, this.senha = false, this.tipo, this.dicas, this.acao, this.aoEnviar, this.aoMudar, this.max});
  final String rotulo;
  final double u;
  final TextEditingController controle;
  final bool senha;
  final TextInputType? tipo;
  final List<String>? dicas;
  final TextInputAction? acao;
  final ValueChanged<String>? aoEnviar, aoMudar;
  final int? max;
  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c, double l) => OutlineInputBorder(borderRadius: BorderRadius.circular(28 * u), borderSide: BorderSide(color: c, width: l * u));
    return Padding(
      padding: EdgeInsets.only(top: 26 * u),
      child: TextField(
        controller: controle,
        obscureText: senha,
        keyboardType: tipo,
        autofillHints: dicas,
        textInputAction: acao,
        onSubmitted: aoEnviar,
        onChanged: aoMudar,
        maxLength: max,
        cursorColor: ouroLetra,
        style: rubik(56 * u),
        decoration: InputDecoration(
          labelText: tr(rotulo),
          labelStyle: rubik(50 * u, cor: cinzaLetra),
          floatingLabelStyle: rubik(50 * u, cor: ouroLetra),
          counterText: '',
          filled: true,
          fillColor: const Color(0xFF0E1D32),
          contentPadding: EdgeInsets.symmetric(horizontal: 40 * u, vertical: 44 * u),
          enabledBorder: b(const Color(0xFF34567A), 3.5),
          focusedBorder: b(const Color(0xFFD6B570), 5),
        ),
      ),
    );
  }
}

/// Liga e desliga dourado.
class ChaveOuro extends StatelessWidget {
  const ChaveOuro({super.key, required this.u, required this.ligada, required this.aoMudar, required this.rotulo});
  final double u;
  final bool ligada;
  final String rotulo;
  final ValueChanged<bool> aoMudar;
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: ligada,
        label: rotulo,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => aoMudar(!ligada),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 30 * u),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 147 * u,
              height: 79 * u,
              padding: EdgeInsets.all(6 * u),
              alignment: ligada ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40 * u),
                border: Border.all(color: ligada ? const Color(0xFFF0D893) : const Color(0xFF365271), width: 4.5 * u),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ligada ? const [Color(0xFFAC8447), Color(0xFFE9C878)] : const [Color(0xFF1B3047), Color(0xFF1E344C)]),
                boxShadow: [if (ligada) BoxShadow(color: const Color(0x80E0A63C), blurRadius: 20 * u)],
              ),
              child: Container(
                width: 58 * u,
                height: 58 * u,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: ligada ? const [Color(0xFFC79A4E), Color(0xFFFBE7A4), Color(0xFFD2A555)] : const [Color(0xFF4A6B90), Color(0xFF3D5C7E)]),
                  boxShadow: [BoxShadow(color: const Color(0x66040A14), blurRadius: 5 * u, offset: Offset(0, 3 * u))],
                ),
              ),
            ),
          ),
        ),
      );
}

TextStyle barlow(double t, {bool forte = false, Color cor = Colors.white}) =>
    TextStyle(fontFamily: 'Barlow', fontSize: t, height: 1.2, letterSpacing: 0, fontWeight: forte ? FontWeight.w700 : FontWeight.w500, color: cor);

/// Cores do [BotaoMoldura]: borda, sulco escuro, filete, miolo (cada um de cima para baixo) e o brilho no meio das bordas.
enum CorMoldura {
  ouro([0xFFF0D88A, 0xFFAF7B28], [0xFFA37E30, 0xFF7F541D], [0xFFF0CF7E, 0xFFC49547], [0xFFEBC66B, 0xFFD9B058, 0xFFBB832E], 0xFFFFF9CC),
  verde([0xFF4ECD86, 0xFF2A8653], [0xFF1C703F, 0xFF195C39], [0xFF58D086, 0xFF389161], [0xFF3FB56C, 0xFF35995D, 0xFF2B7F4E], 0xFFA6FFA0),
  verdeApagado([0xFF2F7F58, 0xFF205A40], [0xFF14412C, 0xFF113625], [0xFF2F7F58, 0xFF24664A], [0xFF22624A, 0xFF1D543F, 0xFF194736], 0xFF4FAE7C),
  vermelho([0xFFFF6E66, 0xFFB8332F], [0xFF8E2426, 0xFF741B1E], [0xFFFF7A70, 0xFFC4403C], [0xFFE84C48, 0xFFCB3B39, 0xFFA92C2D], 0xFFFFC0A8),
  vermelhoApagado([0xFFB84847, 0xFF8B2C28], [0xFF6D1D1E, 0xFF5F181C], [0xFFB74344, 0xFF832A2C], [0xFF983435, 0xFF842A29, 0xFF711F23], 0xFFD8605A);

  const CorMoldura(this.borda, this.sulco, this.filete, this.miolo, this.luz);
  final List<int> borda, sulco, filete, miolo;
  final int luz;
}

/// Botão grande de moldura dupla, com um risco de luz em cima e embaixo. `aceso` = brilho em volta.
class BotaoMoldura extends StatelessWidget {
  const BotaoMoldura({super.key, required this.u, required this.cor, required this.child, required this.aoTocar, this.alt = 162, this.aceso = false});
  final double u, alt;
  final CorMoldura cor;
  final Widget child;
  final bool aceso;
  final VoidCallback? aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: aoTocar != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: Opacity(
            opacity: aoTocar == null ? .5 : 1,
            child: CustomPaint(
              painter: _PintorMoldura(u, cor, aceso),
              child: SizedBox(
                height: alt * u,
                child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 34 * u), child: FittedBox(fit: BoxFit.scaleDown, child: child))),
              ),
            ),
          ),
        ),
      );
}

class _PintorMoldura extends CustomPainter {
  _PintorMoldura(this.u, this.cor, this.aceso);
  final double u;
  final CorMoldura cor;
  final bool aceso;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((36 - d * .9) * u));
    Paint deg(List<int> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [for (final x in l) Color(x)]).createShader(a);
    if (aceso) c.drawRRect(r(-3), Paint()..color = Color(cor.borda.first).withValues(alpha: .75)..maskFilter = MaskFilter.blur(BlurStyle.normal, 17 * u));
    c.drawRRect(r(0).shift(Offset(0, 6 * u)), Paint()..color = const Color(0x99040A14)..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u));
    c.drawRRect(r(0), deg(cor.borda));
    c.drawRRect(r(8), deg(cor.sulco));
    c.drawRRect(r(13.5), deg(cor.filete));
    c.drawRRect(r(18.5), deg(cor.miolo));
    // risco de luz no meio, em cima e embaixo, com um clarão para dentro
    final forca = cor == CorMoldura.ouro || aceso ? 1.0 : .7;
    c.save();
    c.clipRRect(r(0));
    for (final (y, f) in [(15.0 * u, 1.0), (s.height - 15 * u, .8)]) {
      final luz = Color(cor.luz);
      final clarao = Rect.fromCenter(center: Offset(s.width / 2, y), width: s.width * .55, height: 58 * u);
      c.drawOval(clarao, Paint()..shader = RadialGradient(colors: [luz.withValues(alpha: .5 * f * forca), luz.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: clarao.center, radius: clarao.width / 2))..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u));
      final z = Rect.fromCenter(center: Offset(s.width / 2, y), width: s.width * .7, height: 7 * u);
      c.drawRect(z, Paint()..shader = LinearGradient(colors: [luz.withValues(alpha: 0), luz.withValues(alpha: f * forca), luz.withValues(alpha: 0)]).createShader(z)..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.5 * u));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorMoldura o) => o.u != u || o.cor != cor || o.aceso != aceso;
}

/// Verde, vermelho e amarelo dos números nas telas de desempenho.
const verdeNum = Color(0xFF4CC37F), vermelhoNum = Color(0xFFE5504C), amareloNum = Color(0xFFF3BF3F);

/// Texto de uma linha nas medidas da arte: `cy` é o meio das letras maiúsculas; encolhe se não couber entre `l` e `r` (margens).
Widget textoArte(double u, String t, double tam, {required double cy, double l = 0, double r = 0, double? larg, Alignment al = Alignment.centerLeft, bool forte = false, Color cor = Colors.white, List<Shadow>? sombra, Key? key}) => Positioned(
      left: l * u,
      right: larg == null ? r * u : null,
      width: larg == null ? null : larg * u,
      top: (cy - tam * .65) * u,
      height: tam * 1.2 * u,
      child: FittedBox(fit: BoxFit.scaleDown, alignment: al, child: Text(t, key: key, maxLines: 1, style: barlow(tam * u, forte: forte, cor: cor).copyWith(shadows: sombra))),
    );

/// Fio azul fino que separa as partes de um painel.
Widget fioArte(double u, {required double l, required double t, double? r, double? larg, double? alt}) => Positioned(
      left: l * u,
      top: t * u,
      right: r == null ? null : r * u,
      width: larg == null ? null : larg * u,
      height: (alt ?? 4) * u,
      child: const ColoredBox(color: Color(0xFF284B6C)),
    );

/// Abas em linha (HOJE · SEMANA · TEMPORADA): a escolhida é dourada. `folga` = espaço entre a escolhida e a moldura.
class AbasOuro extends StatelessWidget {
  const AbasOuro({super.key, required this.u, required this.nomes, required this.atual, required this.aoTocar, this.alt = 100, this.tam = 50, this.folga = 0, this.chave = 'aba'});
  final double u, alt, tam, folga;
  final List<String> nomes;
  final int atual;
  final String chave;
  final ValueChanged<int> aoTocar;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: alt * u,
        child: DecoratedBox(
          decoration: BoxDecoration(color: const Color(0xFF13233D), borderRadius: BorderRadius.circular(28 * u), border: Border.all(color: const Color(0xFF244669), width: 5 * u)),
          child: Row(children: [
            for (final (i, n) in nomes.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == atual,
                  child: GestureDetector(
                    key: Key('${chave}_$i'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => aoTocar(i),
                    child: CustomPaint(
                      painter: i == atual ? _PintorAba(u, folga) : null,
                      foregroundPainter: folga > 0 && i > 0 && i != atual && i - 1 != atual ? _FioAba(u) : null,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20 * u),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(n, maxLines: 1, style: barlow(tam * u, forte: true, cor: i == atual ? const Color(0xFF5A3A12) : const Color(0xFF7C8DA3)))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

class _FioAba extends CustomPainter {
  _FioAba(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) => c.drawRect(Rect.fromLTWH(-2 * u, s.height * .2, 4 * u, s.height * .6), Paint()..color = const Color(0xFF284B6C));
  @override
  bool shouldRepaint(_FioAba o) => o.u != u;
}

class _PintorAba extends CustomPainter {
  _PintorAba(this.u, this.folga);
  final double u, folga;
  @override
  void paint(Canvas c, Size s) {
    final a = (Offset.zero & s).deflate(folga * u);
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((24 - d) * u));
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);
    c.drawRRect(r(0).shift(Offset(0, 5 * u)), Paint()..color = const Color(0x99040A14)..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * u));
    c.drawRRect(r(0), deg(const [Color(0xFFF1D68B), Color(0xFF9A6B2A)]));
    c.drawRRect(r(5), deg(const [Color(0xFFF6DE92), Color(0xFFD0A24D)]));
    c.drawRRect(r(9), deg(const [Color(0xFFE9C56B), Color(0xFFD9B159), Color(0xFFC4943F)]));
  }

  @override
  bool shouldRepaint(_PintorAba o) => o.u != u || o.folga != folga;
}

/// Topo azul com o título dourado, o botão de voltar e a linha de luz embaixo. `alt` já inclui a linha; a barra do aparelho soma por cima.
class TopoOuro extends StatelessWidget {
  const TopoOuro({super.key, required this.u, required this.alt, required this.filhos});
  final double u, alt;

  /// Posicionados na arte de 1449 de largura.
  final List<Widget> filhos;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF11253E), Color(0xFF1A405E)])),
          child: Center(child: SizedBox(width: 1449 * u, height: (alt - 24) * u, child: Stack(clipBehavior: Clip.none, children: filhos))),
        ),
        Container(height: 4 * u, color: const Color(0xFF335980)),
        Container(height: 4 * u, color: const Color(0xFF12283C)),
        LinhaLuz(u: u, alt: 16),
      ]);
}

/// Setinha cheia ao lado de um número: verde para cima, vermelha para baixo.
class PontaValor extends CustomPainter {
  PontaValor({required this.sobe});
  final bool sobe;
  @override
  void paint(Canvas c, Size s) => c.drawPath(
      Path()
        ..moveTo(s.width / 2, sobe ? 0 : s.height)
        ..lineTo(s.width, sobe ? s.height : 0)
        ..lineTo(0, sobe ? s.height : 0)
        ..close(),
      Paint()..color = sobe ? verdeNum : vermelhoNum);

  @override
  bool shouldRepaint(PontaValor o) => o.sobe != sobe;
}

/// Topo ornamentado (Treino, Comprar, Histórico): moldura dourada nos cantos e a ponta no meio da linha de baixo.
class TopoMoldura extends StatelessWidget {
  const TopoMoldura({super.key, required this.u, required this.titulo, required this.asset, required this.larg, this.topo = 104.0, this.alt = 112.0});
  final double u;
  final String titulo, asset;

  /// Medidas da imagem do título na arte de 1449.
  final double larg, topo, alt;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorTopo(u, MediaQuery.paddingOf(context).top),
        child: Padding(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
          child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: 1449 * u,
              height: 376 * u,
              child: Stack(children: [
                Positioned(left: 78 * u, top: 79 * u, child: VoltarOuro(u: u, tam: 159)),
                Positioned(left: (1449 - larg) / 2 * u, top: topo * u, width: larg * u, height: alt * u, child: Semantics(label: titulo, header: true, child: Image.asset(asset, filterQuality: FilterQuality.medium))),
              ]),
            ),
          ),
        ),
      );
}

class _PintorTopo extends CustomPainter {
  _PintorTopo(this.u, this.barra);
  final double u, barra;
  static const _claro = Color(0xFFE0BC6C), _escuro = Color(0xFF9A7338);
  @override
  void paint(Canvas c, Size s) {
    final m = s.width / 2, y = barra + 317 * u;
    // corpo azul, com a ponta
    Path linha(double d) => Path()
      ..moveTo(0, y + d * u)
      ..lineTo(m - 80 * u, y + d * u)
      ..cubicTo(m - 45 * u, y + d * u, m - 30 * u, y + (22 + d) * u, m, y + (39 + d) * u)
      ..cubicTo(m + 30 * u, y + (22 + d) * u, m + 45 * u, y + d * u, m + 80 * u, y + d * u)
      ..lineTo(s.width, y + d * u);
    final corpo = linha(0)
      ..lineTo(s.width, 0)
      ..lineTo(0, 0)
      ..close();
    final faixa = linha(0)
      ..lineTo(s.width, y + 12 * u)
      ..lineTo(m + 80 * u, y + 12 * u)
      ..cubicTo(m + 45 * u, y + 12 * u, m + 30 * u, y + 34 * u, m, y + 51 * u)
      ..cubicTo(m - 30 * u, y + 34 * u, m - 45 * u, y + 12 * u, m - 80 * u, y + 12 * u)
      ..lineTo(0, y + 12 * u)
      ..close();
    c.drawPath(faixa.shift(Offset(0, 9 * u)), Paint()..color = const Color(0x99040A14)..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * u));
    // segunda linha, por baixo da ponta
    final fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..color = const Color(0xFFB08A4A);
    for (final l in const [-1, 1]) {
      c.drawPath(
          Path()
            ..moveTo(m + l * 400 * u, y + 12 * u)
            ..lineTo(m + l * 378 * u, y + 28 * u)
            ..lineTo(m + l * 34 * u, y + 28 * u),
          fio);
    }
    final a = Rect.fromLTWH(0, 0, s.width, y);
    c.drawPath(corpo, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C1B34), Color(0xFF14325A)]).createShader(a));
    c.drawPath(faixa, Paint()..shader = const LinearGradient(colors: [_escuro, _claro, _escuro]).createShader(a));
    c.drawPath(
        linha(1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * u
          ..shader = const LinearGradient(colors: [Color(0x00FFE9B0), Color(0xCCFFE9B0), Color(0x00FFE9B0)]).createShader(a));
    // cantos: duas linhas que somem para o meio e para baixo
    for (final esq in const [true, false]) {
      c.save();
      if (!esq) {
        c.translate(s.width, 0);
        c.scale(-1, 1);
      }
      c.translate(0, barra);
      void traco(Path p, Offset de, Offset ate) => c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4 * u
            ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: const [Color(0xFFB08A4A), Color(0x00B08A4A)]).createShader(Rect.fromPoints(de * u, ate * u)));
      Path reta(double x0, double y0, double x1, double y1) => Path()
        ..moveTo(x0 * u, y0 * u)
        ..lineTo(x1 * u, y1 * u);
      final canto = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * u
        ..color = const Color(0xFFB08A4A);
      c.drawArc(Rect.fromCircle(center: Offset(26, 27) * u, radius: 54 * u), 0, 1.5708, false, canto);
      traco(reta(80, 27, 400, 27), const Offset(80, 0), const Offset(400, 60));
      traco(reta(26, 80, 26, 290), const Offset(0, 80), const Offset(60, 290));
      traco(reta(43, 43, 250, 43), const Offset(43, 0), const Offset(250, 90));
      traco(reta(43, 43, 43, 220), const Offset(0, 43), const Offset(90, 220));
      c.drawPath(
          reta(50, 292, 410, 292),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4 * u
            ..shader = const LinearGradient(colors: [Color(0x00B08A4A), Color(0xFFB08A4A), Color(0x00B08A4A)]).createShader(Rect.fromLTRB(50 * u, 280 * u, 410 * u, 300 * u)));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_PintorTopo o) => o.u != u || o.barra != barra;
}

/// COMPRAR | VENDER: o lado escolhido acende em verde ou vermelho.
class LadoOuro extends StatelessWidget {
  const LadoOuro({super.key, required this.u, required this.lado, required this.aoTocar, required this.alt, required this.tam});
  final double u, alt, tam;
  final String lado;
  final ValueChanged<String> aoTocar;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: alt * u,
        child: DecoratedBox(
          decoration: BoxDecoration(color: const Color(0xFF0F1F36), borderRadius: BorderRadius.circular(30 * u), border: Border.all(color: const Color(0xFF284B72), width: 5 * u)),
          child: Row(children: [
            for (final (id, n) in const [('C', 'COMPRAR'), ('V', 'VENDER')])
              Expanded(
                child: Semantics(
                  button: true,
                  selected: lado == id,
                  child: GestureDetector(
                    key: Key('lado_$id'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => aoTocar(id),
                    child: CustomPaint(
                      painter: lado == id ? _PintorLado(u, id == 'C') : null,
                      child: Center(child: Text(n, maxLines: 1, style: barlow(tam * u, forte: true, cor: lado == id ? Colors.white : const Color(0xFF6C7F99)))),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

class _PintorLado extends CustomPainter {
  _PintorLado(this.u, this.compra);
  final double u;
  final bool compra;
  @override
  void paint(Canvas c, Size s) {
    final a = (Offset.zero & s).deflate(9 * u);
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((22 - d) * u));
    final cs = compra ? const [Color(0xFF3DB46B), Color(0xFF2B8A50), Color(0xFF55D989), Color(0x8036C56F)] : const [Color(0xFFD9504C), Color(0xFFA83230), Color(0xFFFF827B), Color(0x80E5504C)];
    c.drawRRect(r(0), Paint()..color = cs[3]..maskFilter = MaskFilter.blur(BlurStyle.normal, 15 * u));
    c.drawRRect(r(0), Paint()..color = cs[2]);
    c.drawRRect(r(5), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cs[0], cs[1]]).createShader(a));
  }

  @override
  bool shouldRepaint(_PintorLado o) => o.u != u || o.compra != compra;
}

/// Quadradinho de − e +.
class PassoOuro extends StatelessWidget {
  const PassoOuro({super.key, required this.u, required this.tam, required this.mais, required this.aoTocar, this.dourado = false});
  final double u, tam;
  final bool mais, dourado;
  final VoidCallback aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: mais ? 'Aumentar' : 'Diminuir',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: Container(
            width: tam * u,
            height: tam * u,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(tam * .2 * u),
              border: Border.all(color: dourado ? const Color(0xFFC49E5A) : const Color(0xFF2E5480), width: 5 * u),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dourado ? const [Color(0xFF1B3F6B), Color(0xFF132846)] : const [Color(0xFF16304E), Color(0xFF13253F)]),
              boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 14 * u, offset: Offset(0, 6 * u))],
            ),
            child: Icon(mais ? Icons.add_rounded : Icons.remove_rounded, size: tam * .62 * u, color: dourado ? const Color(0xFFE0BC6C) : const Color(0xFFB4C2D2)),
          ),
        ),
      );
}
