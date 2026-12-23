import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cla_tema.dart';

/// Brasões de padrões de gráfico: id -> (nome, cor do pano da bandeira). Todos conferidos com a definição do padrão.
const brasoesPadroes = <String, (String, Color)>{
  'martelo': ('Martelo', Color(0xFF1B3346)),
  'engolfo_alta': ('Engolfo de Alta', Color(0xFF23406B)),
  'estrela_manha': ('Estrela da Manhã', Color(0xFF452463)),
  'piao': ('Pião', Color(0xFF6E2039)),
  'tres_soldados': ('Três Soldados', Color(0xFF1C3650)),
  'tres_corvos': ('Três Corvos', Color(0xFF1D2C49)),
  'estrela_cadente': ('Estrela Cadente', Color(0xFF0F6478)),
  'engolfo_baixa': ('Engolfo de Baixa', Color(0xFF44235C)),
  'estrela_noite': ('Estrela da Noite', Color(0xFF1C4290)),
  'harami': ('Harami', Color(0xFF3B3E44)),
  'perfuracao': ('Perfuração', Color(0xFF55301A)),
  'marubozu': ('Marubozu', Color(0xFF1B3146)),
  'oco': ('Ombro-Cabeça-Ombro', Color(0xFF98201F)),
  'oco_invertido': ('Ombro-Cabeça-Ombro Invertido', Color(0xFF1D439A)),
  'fundo_duplo': ('Fundo Duplo', Color(0xFF1D5C34)),
  'topo_duplo': ('Topo Duplo', Color(0xFF9A2022)),
  'triangulo_asc': ('Triângulo Ascendente', Color(0xFF0F6877)),
  'triangulo_sim': ('Triângulo Simétrico', Color(0xFF442560)),
  'bandeira_alta': ('Bandeira de Alta', Color(0xFF1C5230)),
  'canal_alta': ('Canal de Alta', Color(0xFF0F6877)),
  'suporte_resist': ('Suporte e Resistência', Color(0xFF213C6C)),
  'xicara': ('Xícara com Alça', Color(0xFF1C4794)),
  'medias': ('Cruzamento de Médias', Color(0xFF1A2F42)),
  'elliott': ('Ondas de Elliott', Color(0xFF6D223B)),
};

/// Brasões de símbolos, na mesma coleção.
const brasoesSimbolos = <String, (String, Color)>{
  'grafico': ('Gráfico em Alta', Color(0xFF1A6A3A)),
  'raio': ('Raio', Color(0xFF1A4FA6)),
  'diamante': ('Diamante', Color(0xFF1E3767)),
  'foguete': ('Foguete', Color(0xFFB24D13)),
  'espadas': ('Espadas', Color(0xFF9C2122)),
  'torre': ('Torre', Color(0xFF1B3047)),
  'alvo': ('Alvo', Color(0xFF0F6974)),
  'montanha': ('Montanha', Color(0xFF45295F)),
};

/// Os oferecidos na criação e na edição do clã.
final brasoes = [...brasoesPadroes.keys, ...brasoesSimbolos.keys];

/// Primeira coleção com arte: não é mais oferecida, mas o clã que já usa um deles continua com ele até trocar.
const brasoesDaPrimeiraColecao = ['coroa', 'lobo', 'touro', 'aguia', 'leao', 'dragao', 'aguia_azul', 'caveira'];

String nomeBrasao(String id) => (brasoesPadroes[id] ?? brasoesSimbolos[id])?.$1 ?? 'Atual';

/// Brasões de clãs criados antes da arte: continuam válidos, mas aparecem com o desenho de ícone.
const brasoesAntigos = ['escudo', 'espada'];

/// Arquivo da arte do brasão, ou `null` quando o id não tem arte (antigo, vazio ou desconhecido).
String? caminhoBrasao(String? id) => id != null && (brasoes.contains(id) || brasoesDaPrimeiraColecao.contains(id)) ? 'assets/cla/brasao_$id.webp' : null;

/// Arquivo da bandeira do clã (só a primeira coleção tem); nos outros, a bandeira é desenhada na cor do brasão.
String? caminhoBandeira(String? id) => id != null && brasoesDaPrimeiraColecao.contains(id) ? 'assets/cla/bandeira_$id.webp' : null;

IconData _icone(String? b) => switch (b) {
      'espada' => Icons.gavel_rounded,
      'coroa' => Icons.workspace_premium_rounded,
      'lobo' => Icons.pets_rounded,
      'dragao' => Icons.local_fire_department_rounded,
      _ => Icons.shield_rounded,
    };

/// Brasão do clã: a arte quando existe; senão (ou se o arquivo falhar) o círculo roxo com ícone.
class BrasaoClan extends StatelessWidget {
  const BrasaoClan({super.key, required this.brasao, this.tamanho = 48});
  final String? brasao;
  final double tamanho;

  Widget _reserva() => Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [ClaCores.roxo, Color(0xFF3A1F9E)]), border: Border.all(color: ClaCores.ouro, width: 2)),
        child: Icon(_icone(brasao), color: ClaCores.ouroClaro, size: tamanho * .55),
      );

  @override
  Widget build(BuildContext context) {
    final arte = caminhoBrasao(brasao);
    if (arte == null) return _reserva();
    return SizedBox(
      width: tamanho,
      height: tamanho * 1.25,
      child: Image.asset(arte, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Center(child: _reserva())),
    );
  }
}

/// O estandarte: haste dourada, pano na cor do brasão com barra dourada e a ponta em V.
class _PintorBandeira extends CustomPainter {
  _PintorBandeira(this.cor);
  final Color cor;
  static const _ouro = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8E3A0), Color(0xFFB4853C)]);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height, m = w * .1, topo = h * .1;
    final pano = Path()
      ..moveTo(m, topo)
      ..lineTo(w - m, topo)
      ..lineTo(w - m, h * .8)
      ..lineTo(w / 2, h * .98)
      ..lineTo(m, h * .8)
      ..close();
    final area = Offset.zero & s;
    c.drawShadow(pano, Colors.black, 4, false);
    c.drawPath(pano, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .1)!, Color.lerp(cor, Colors.black, .35)!]).createShader(area));
    // dobras do tecido
    c.save();
    c.clipPath(pano);
    for (final x in const [.24, .5, .76]) {
      final r = Rect.fromLTWH(w * (x - .1), 0, w * .2, h);
      c.drawRect(r, Paint()..shader = const LinearGradient(colors: [Color(0x00000000), Color(0x2E000000), Color(0x00000000)]).createShader(r));
    }
    c.restore();
    c.drawPath(
        pano,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .045
          ..strokeJoin = StrokeJoin.round
          ..shader = _ouro.createShader(area));
    final haste = RRect.fromLTRBR(0, h * .065, w, h * .115, Radius.circular(h * .03));
    c.drawRRect(haste, Paint()..shader = _ouro.createShader(haste.outerRect));
    for (final x in [w * .03, w * .97, w / 2]) {
      final o = Offset(x, x == w / 2 ? h * .045 : h * .09), r = h * (x == w / 2 ? .042 : .035);
      c.drawCircle(o, r, Paint()..shader = _ouro.createShader(Rect.fromCircle(center: o, radius: r)));
    }
  }

  @override
  bool shouldRepaint(_PintorBandeira o) => o.cor != cor;
}

/// Escolha do brasão (criar e editar o clã): os padrões de gráfico, os símbolos e, se for o caso, o antigo que o clã já usa.
class EscolhaBrasao extends StatelessWidget {
  const EscolhaBrasao({super.key, required this.atual, required this.aoEscolher, this.original});
  final String atual;
  final String? original; // o brasão salvo, para dar para voltar a ele
  final ValueChanged<String> aoEscolher;

  @override
  Widget build(BuildContext context) {
    Widget item(String b) {
      final sel = atual == b;
      return GestureDetector(
        key: ValueKey('brasao_$b'),
        onTap: () => aoEscolher(b),
        child: Semantics(
          label: 'Brasão $b, ${nomeBrasao(b)}${sel ? ', selecionado' : ''}',
          button: true,
          excludeSemantics: true,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: sel ? ClaCores.ouro.withValues(alpha: .16) : null, border: Border.all(color: sel ? ClaCores.ouro : Colors.transparent, width: 2)),
            child: BrasaoClan(brasao: b, tamanho: 50),
          ),
        ),
      );
    }

    Widget grupo(String t, Iterable<String> ids) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 8, bottom: 6), child: Text(t, style: const TextStyle(color: ClaCores.texto2, fontSize: 12.5, fontWeight: FontWeight.w800))),
          Wrap(spacing: 4, runSpacing: 4, children: [for (final b in ids) item(b)]),
        ]);
    final antigo = original != null && brasoesDaPrimeiraColecao.contains(original) ? original! : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Escolhido: ${nomeBrasao(atual)}', key: const Key('brasao_escolhido'), style: const TextStyle(color: ClaCores.ouroClaro, fontWeight: FontWeight.w800)),
      if (antigo != null) grupo('Brasão atual do clã', [antigo]),
      grupo('Padrões de gráfico', brasoesPadroes.keys),
      grupo('Símbolos', brasoesSimbolos.keys),
    ]);
  }
}

/// Bandeira (estandarte) do clã: a arte quando existe; senão um cartão roxo com o brasão no meio.
class BandeiraClan extends StatelessWidget {
  const BandeiraClan({super.key, required this.brasao, this.altura = 120});
  final String? brasao;
  final double altura;

  Widget _reserva() => Container(
        width: altura * .55,
        height: altura,
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(colors: [ClaCores.painel2, ClaCores.painel], begin: Alignment.topCenter, end: Alignment.bottomCenter), border: Border.all(color: ClaCores.ouro, width: 2)),
        child: BrasaoClan(brasao: brasao, tamanho: altura * .32),
      );

  @override
  Widget build(BuildContext context) {
    final arte = caminhoBandeira(brasao);
    final pano = (brasoesPadroes[brasao] ?? brasoesSimbolos[brasao])?.$2;
    if (pano != null) {
      return CustomPaint(
        painter: _PintorBandeira(pano),
        child: SizedBox(width: altura * .58, height: altura, child: Align(alignment: const Alignment(0, -.12), child: BrasaoClan(brasao: brasao, tamanho: altura * .36))),
      );
    }
    if (arte == null) return _reserva();
    return Image.asset(arte, height: altura, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _reserva());
  }
}

/// Medalha da posição no ranking: 1 a 6 com arte; qualquer outro valor (0, negativo, 7 ou mais) é um hexágono com o número.
class MedalhaRank extends StatelessWidget {
  const MedalhaRank({super.key, required this.posicao, this.tamanho = 44});
  final int posicao;
  final double tamanho;

  Widget _hexagono() => CustomPaint(
        size: Size.square(tamanho),
        painter: _HexagonoPainter(),
        child: SizedBox(
          width: tamanho,
          height: tamanho,
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: EdgeInsets.all(tamanho * .2), child: Text('$posicao', style: TextStyle(color: ClaCores.ouroClaro, fontWeight: FontWeight.w900, fontSize: tamanho * .38))))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final comArte = posicao >= 1 && posicao <= 6;
    return Semantics(
      label: '${posicao}º lugar',
      excludeSemantics: true,
      child: SizedBox(
        width: tamanho,
        height: tamanho,
        child: comArte ? Image.asset('assets/cla/medalha_$posicao.webp', fit: BoxFit.contain, errorBuilder: (_, __, ___) => _hexagono()) : _hexagono(),
      ),
    );
  }
}

class _HexagonoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    final caminho = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? caminho.moveTo(p.dx, p.dy) : caminho.lineTo(p.dx, p.dy);
    }
    caminho.close();
    canvas.drawPath(caminho, Paint()..color = ClaCores.painel2);
    canvas.drawPath(caminho, Paint()..color = ClaCores.ouro..style = PaintingStyle.stroke..strokeWidth = 2);
  }


  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Faixa de abertura: a arte do urso rei e da muralha em cima (esmaecendo para o fundo escuro) e o `child` logo abaixo, sobre fundo liso — assim o texto
/// nunca cobre o rosto do urso, em telas estreitas também.
class ClaBanner extends StatelessWidget {
  const ClaBanner({super.key, required this.child, this.altura = 150, this.imagem = 'assets/cla/urso_muralha.webp'});
  final Widget child;
  final double altura;
  final String imagem;

  /// Proporção da arte (981×416): a altura acompanha a largura para a imagem não ser cortada em tablet, com teto de 340 px.
  static const _proporcao = 981 / 416;
  static const _alturaMaxima = 340.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: ClaCores.ouro.withValues(alpha: .6)), color: ClaCores.painel2),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, caixa) {
        final largura = caixa.maxWidth.isFinite ? caixa.maxWidth : 360.0;
        if (largura >= 600) {
          // tablet: faixa baixa com o texto à esquerda e o urso à direita (como na referência)
          final alt = (largura / 2.9).clamp(220.0, 320.0).toDouble();
          final larguraArte = (alt * _proporcao).clamp(0.0, largura * .62).toDouble();
          return Stack(children: [
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: larguraArte,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset(imagem, fit: BoxFit.cover, alignment: Alignment.centerRight, errorBuilder: (_, __, ___) => const ColoredBox(color: ClaCores.painel2)),
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [ClaCores.painel2, Color(0x001F1842)], stops: [0, .35], begin: Alignment.centerLeft, end: Alignment.centerRight))),
              ]),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: alt),
              child: Padding(
                padding: EdgeInsets.fromLTRB(28, 20, larguraArte * .8, 20),
                child: Align(alignment: Alignment.centerLeft, child: child),
              ),
            ),
          ]);
        }
        final h = (largura / _proporcao).clamp(altura, _alturaMaxima < altura ? altura : _alturaMaxima).toDouble();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: h,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(imagem, fit: BoxFit.cover, alignment: Alignment.topRight, errorBuilder: (_, __, ___) => const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [ClaCores.painel2, ClaCores.fundo], begin: Alignment.topLeft, end: Alignment.bottomRight)))),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x00171230), Color(0xFF1F1842)], stops: [.55, 1], begin: Alignment.topCenter, end: Alignment.bottomCenter))),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: child),
        ]);
      }),
    );
  }
}
