import 'dart:math';

import 'package:flutter/material.dart';

import 'carta_setup.dart' show IlustracaoSetup;

/// Proporção da carta no estilo novo (altura ÷ largura).
const double proporcaoCartaNova = 1.5;

const _amarelo = Color(0xFFFFD23F);

/// O que vai na caixa de baixo da carta.
sealed class RodapeCarta {
  const RodapeCarta();
}

/// Carta ainda bloqueada: precisa chegar a uma liga.
class RodapeLiga extends RodapeCarta {
  const RodapeLiga(this.liga);
  final String liga;
}

/// Carta liberada na liga, juntando fragmentos.
class RodapeFragmentos extends RodapeCarta {
  const RodapeFragmentos(this.tem, this.custo);
  final int tem, custo;
}

/// Carta do jogador: mostra o bônus do nível.
class RodapeBonus extends RodapeCarta {
  const RodapeBonus(this.nivel);
  final int nivel;
}

/// Palavras que ficam em amarelo na descrição.
const _destaques = {
  'alta', 'baixa', 'engole', 'engolfo', 'suporte', 'resistência', 'tendência', 'rompe', 'rompimento', 'rompeu', 'volume', 'cruza', 'cruzamento',
  'reversão', 'pavio', 'sombra', 'gap', 'média', 'médias', 'nuvem', 'vwap', 'fibonacci', 'pivô', 'canal', 'máxima', 'mínima', 'divergência',
  'sobrevendido', 'sobrecomprado', 'força', 'compra', 'venda', 'topo', 'fundo',
};

/// Carta de setup no estilo novo: moldura azul brilhante, hexágono roxo com o nível, faixa roxa com o nome,
/// quadro escuro com a descrição (palavras-chave em amarelo) e a caixa de baixo (liga, fragmentos ou bônus).
/// Tudo é desenhado em código numa base de 300 x 450 e escala com [largura].
class CartaNova extends StatelessWidget {
  const CartaNova({super.key, required this.setup, required this.largura, this.nivel, this.rodape});
  final Map<String, dynamic> setup;
  final double largura;
  final int? nivel;
  final RodapeCarta? rodape;

  Map get _c => (setup['carta'] as Map?) ?? const {};

  String get _descricao {
    final g = '${_c['gatilho'] ?? ''}';
    if (g.isNotEmpty) return g;
    return '${setup['resumo'] ?? ''}';
  }

  static Color _hex(Object? v, Color padrao) {
    final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch('$v');
    return m == null ? padrao : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
  }

  List<InlineSpan> _spans(double f) {
    final base = TextStyle(fontSize: f, color: const Color(0xFFC9D6FF), fontWeight: FontWeight.w600, height: 1.18);
    final amarelo = base.copyWith(color: _amarelo, fontWeight: FontWeight.w900);
    final out = <InlineSpan>[];
    for (final m in RegExp(r'[A-Za-zÀ-ÿ]+|[^A-Za-zÀ-ÿ]+').allMatches(_descricao)) {
      final t = m.group(0)!;
      out.add(TextSpan(text: t, style: _destaques.contains(t.toLowerCase()) ? amarelo : base));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final k = largura / 300;
    final cores = (setup['cores'] as Map?) ?? const {};
    Widget em(double x0, double y0, double x1, double y1, Widget f) => Positioned(left: x0 * k, top: y0 * k, width: (x1 - x0) * k, height: (y1 - y0) * k, child: f);
    final tipo = switch ('${setup['tipo']}') { 'candle' => 'CANDLE', 'indicador' => 'INDICADOR', _ => 'ESTRATÉGIA' };
    return SizedBox(
      width: largura,
      height: largura * proporcaoCartaNova,
      child: Stack(clipBehavior: Clip.none, children: [
        // moldura e fundo
        Positioned.fill(child: CustomPaint(painter: _Moldura(k))),
        // janela da arte com o desenho
        em(24, 34, 276, 236, ClipRRect(
          borderRadius: BorderRadius.circular(10 * k),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _FundoArte())),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(14 * k, 30 * k, 8 * k, 6 * k),
                child: CustomPaint(painter: IlustracaoSetup('${setup['id']}', _hex(cores['principal'], const Color(0xFF4DA3FF)), _hex(cores['brilho'], const Color(0xFFFFD76A)), brilhoVelas: true)),
              ),
            ),
          ]),
        )),
        // tipo da carta (canto de cima à direita)
        em(190, 42, 268, 60, Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 7 * k, vertical: 2 * k),
            decoration: BoxDecoration(color: const Color(0xCC0A1240), borderRadius: BorderRadius.circular(9 * k), border: Border.all(color: const Color(0xFF6E8CFF), width: 1.2 * k)),
            child: Text(tipo, style: TextStyle(fontSize: 8.5 * k, fontWeight: FontWeight.w900, color: const Color(0xFFBFD0FF), letterSpacing: .6 * k)),
          ),
        )),
        // faixa roxa com o nome
        em(6, 226, 294, 278, CustomPaint(
          painter: _Faixa(k),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 26 * k, vertical: 6 * k),
            child: FittedBox(fit: BoxFit.scaleDown, child: _Contornado('${setup['nome']}', 27 * k)),
          ),
        )),
        // descrição
        em(40, 286, 260, 356, Center(
          child: Text.rich(TextSpan(children: _spans(13.2 * k)), textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis),
        )),
        // caixa de baixo
        if (rodape != null) em(42, 362, 258, 414, _rodape(k, rodape!)),
        // hexágono com o nível
        if (nivel != null) em(-2, -4, 78, 76, CustomPaint(painter: _Hexagono(k), child: Center(child: Padding(padding: EdgeInsets.only(top: 2 * k), child: _Contornado('$nivel', 40 * k))))),
      ]),
    );
  }

  Widget _rodape(double k, RodapeCarta r) {
    final caixa = BoxDecoration(
      color: const Color(0xFF14183A),
      borderRadius: BorderRadius.circular(12 * k),
      border: Border.all(color: const Color(0xFF4B45D6), width: 2 * k),
    );
    Widget linhas(Widget icone, String t1, String t2, {Color c2 = _amarelo}) => Container(
          decoration: caixa,
          padding: EdgeInsets.symmetric(horizontal: 12 * k),
          child: Row(children: [
            icone,
            SizedBox(width: 10 * k),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(t1, style: TextStyle(fontSize: 13 * k, fontWeight: FontWeight.w900, color: const Color(0xFFE3E8FF)))),
                FittedBox(fit: BoxFit.scaleDown, child: Text(t2, style: TextStyle(fontSize: 19 * k, fontWeight: FontWeight.w900, color: c2, height: 1.05))),
              ]),
            ),
          ]),
        );
    return switch (r) {
      RodapeLiga(:final liga) => linhas(_Cadeado(26 * k), 'Desbloqueie na', 'Liga $liga'),
      RodapeBonus(:final nivel) => linhas(
          Icon(Icons.bolt_rounded, size: 34 * k, color: _amarelo),
          'Bônus do nível $nivel',
          '+$nivel% nos ganhos',
        ),
      RodapeFragmentos(:final tem, :final custo) => Container(
          decoration: caixa,
          padding: EdgeInsets.symmetric(horizontal: 12 * k, vertical: 3 * k),
          child: Row(children: [
            Icon(Icons.extension_rounded, size: 28 * k, color: const Color(0xFFB57BFF)),
            SizedBox(width: 9 * k),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Fragmentos', textAlign: TextAlign.center, style: TextStyle(fontSize: 12 * k, fontWeight: FontWeight.w900, color: const Color(0xFFE3E8FF))),
                SizedBox(height: 3 * k),
                Stack(alignment: Alignment.center, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7 * k),
                    child: SizedBox(
                      height: 16 * k,
                      child: LinearProgressIndicator(value: custo <= 0 ? 1 : (tem / custo).clamp(0, 1).toDouble(), color: const Color(0xFF7C5CFF), backgroundColor: const Color(0xFF0B0E26)),
                    ),
                  ),
                  Text('$tem / $custo', style: TextStyle(fontSize: 11 * k, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
              ]),
            ),
          ]),
        ),
    };
  }
}

/// Texto branco grosso com contorno escuro (nome da carta e número do nível).
class _Contornado extends StatelessWidget {
  const _Contornado(this.t, this.f);
  final String t;
  final double f;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontSize: f, fontWeight: FontWeight.w900, height: 1.0, letterSpacing: -0.3);
    return Stack(children: [
      Text(t, maxLines: 1, style: base.copyWith(foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = f * 0.16..strokeJoin = StrokeJoin.round..color = const Color(0xFF2A0E5C))),
      Text(t, maxLines: 1, style: base.copyWith(color: Colors.white, shadows: [Shadow(color: const Color(0xFF1A0640), offset: Offset(0, f * 0.07))])),
    ]);
  }
}

class _Cadeado extends StatelessWidget {
  const _Cadeado(this.tam);
  final double tam;

  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2F4FF), Color(0xFF8E94B8)]).createShader(r),
        child: Icon(Icons.lock_rounded, size: tam * 1.25, color: Colors.white),
      );
}

/// Moldura: brilho azul por fora, aro azul em degradê, fundo escuro roxo por dentro.
class _Moldura extends CustomPainter {
  _Moldura(this.k);
  final double k;

  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(8 * k, 14 * k, s.width - 16 * k, s.height - 22 * k), Radius.circular(20 * k));
    c.drawRRect(r.inflate(4 * k), Paint()..color = const Color(0xFF3D7BFF).withValues(alpha: .55)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * k));
    c.drawRRect(r, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8CB4FF), Color(0xFF3566F0), Color(0xFF5A3FE0), Color(0xFF2F5BEA)]).createShader(r.outerRect));
    final dentro = r.deflate(7 * k);
    c.drawRRect(dentro, Paint()..color = const Color(0xFF1B2266));
    c.drawRRect(dentro, Paint()..style = PaintingStyle.stroke..strokeWidth = 2 * k..color = const Color(0xFF0E1440));
    // painel da descrição
    final painel = RRect.fromRectAndRadius(Rect.fromLTRB(28 * k, 262 * k, s.width - 28 * k, s.height - 24 * k), Radius.circular(12 * k));
    c.drawRRect(painel, Paint()..color = const Color(0xFF181C40));
    c.drawRRect(painel, Paint()..style = PaintingStyle.stroke..strokeWidth = 2 * k..color = const Color(0xFF3C3A92));
    // aro da janela da arte
    final janela = RRect.fromRectAndRadius(Rect.fromLTRB(24 * k, 34 * k, s.width - 24 * k, 236 * k), Radius.circular(10 * k));
    c.drawRRect(janela.inflate(3 * k), Paint()..color = const Color(0xFF0B1033));
    // brilhinho no canto de cima à direita
    c.drawCircle(Offset(s.width - 22 * k, s.height - 26 * k), 4 * k, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6 * k..color = const Color(0xFF0E1440));
  }

  @override
  bool shouldRepaint(_Moldura o) => o.k != k;
}

/// Fundo da janela: azul profundo, grade em perspectiva e feixes de luz na diagonal.
class _FundoArte extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.drawRect(r, Paint()..shader = const RadialGradient(center: Alignment(0.2, -0.2), radius: 1.1, colors: [Color(0xFF1C47B8), Color(0xFF0B1E62), Color(0xFF060C30)]).createShader(r));
    final g = Paint()..color = const Color(0xFF4F8CFF).withValues(alpha: .22)..strokeWidth = 1;
    for (var i = 0; i <= 8; i++) {
      final x = s.width * i / 8;
      c.drawLine(Offset(x, 0), Offset(s.width / 2 + (x - s.width / 2) * 1.6, s.height), g);
    }
    for (var i = 1; i <= 6; i++) {
      final y = s.height * pow(i / 6, 1.3);
      c.drawLine(Offset(0, y), Offset(s.width, y), g);
    }
    final feixe = Paint()
      ..shader = LinearGradient(colors: [Colors.transparent, const Color(0xFF3FD0FF).withValues(alpha: .35), Colors.transparent]).createShader(r)
      ..strokeWidth = 2
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    for (var i = 0; i < 4; i++) {
      final y0 = s.height * (0.78 + i * 0.07);
      c.drawLine(Offset(0, y0 + s.height * 0.1), Offset(s.width, y0 - s.height * 0.35), feixe);
    }
  }

  @override
  bool shouldRepaint(_FundoArte o) => false;
}

/// Faixa roxa do nome, com as pontas dobradas.
class _Faixa extends CustomPainter {
  _Faixa(this.k);
  final double k;

  @override
  void paint(Canvas c, Size s) {
    final d = 14 * k;
    final p = Path()
      ..moveTo(d, 0)
      ..lineTo(s.width - d, 0)
      ..lineTo(s.width, s.height * 0.5)
      ..lineTo(s.width - d, s.height)
      ..lineTo(d, s.height)
      ..lineTo(0, s.height * 0.5)
      ..close();
    c.drawPath(p.shift(Offset(0, 4 * k)), Paint()..color = const Color(0xAA0A0428)..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * k));
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB57BFF), Color(0xFF7B3FE4), Color(0xFF5A22C0)]).createShader(Offset.zero & s));
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 2 * k..color = const Color(0xFFD9B8FF));
  }

  @override
  bool shouldRepaint(_Faixa o) => o.k != k;
}

/// Hexágono roxo do nível.
class _Hexagono extends CustomPainter {
  _Hexagono(this.k);
  final double k;

  @override
  void paint(Canvas c, Size s) {
    final cx = s.width / 2, cy = s.height / 2, raio = s.width * 0.47;
    Path hex(double r) {
      final p = Path();
      for (var i = 0; i < 6; i++) {
        final a = pi / 6 + i * pi / 3;
        final pt = Offset(cx + r * cos(a), cy + r * sin(a));
        i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      return p..close();
    }

    c.drawPath(hex(raio).shift(Offset(0, 3 * k)), Paint()..color = const Color(0xCC12052E)..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * k));
    c.drawPath(hex(raio), Paint()..color = const Color(0xFFE2B8FF));
    c.drawPath(hex(raio - 3.5 * k), Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFC77DFF), Color(0xFF8A2BE2), Color(0xFF5B16A8)]).createShader(Offset.zero & s));
    c.drawPath(hex(raio - 9 * k), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4 * k..color = const Color(0x55FFFFFF));
  }

  @override
  bool shouldRepaint(_Hexagono o) => o.k != k;
}
