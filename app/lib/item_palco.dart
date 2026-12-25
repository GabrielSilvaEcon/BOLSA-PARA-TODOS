import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import 'corpo_inteiro.dart' show CorpoDanca, posesDanca;
import 'previa_item.dart';
import 'personagem/cenario.dart' show MiniCenario;
import 'personagem/personagem.dart';
import 'comemoracao.dart' show ComemoracaoCapa;
import 'mesa/golpe_arte.dart' show GolpeCapa;

/// O nome sem o tipo na frente: a linha de baixo da placa já diz o que é.
String nomeDoItem(Map it) {
  final n = '${it['nome']}', tipo = switch (it['kind']) { 'fundo_batalha' => 'Fundo ', 'velas' => 'Candles ', _ => '' };
  return (tipo.isNotEmpty && n.startsWith(tipo) ? n.substring(tipo.length) : n).toUpperCase();
}

/// O que é cada item, em poucas palavras. Num combo, quantos ainda faltam para a pessoa.
String tipoDoItem(Map it) => switch (it['kind']) {
      'fundo_batalha' => 'Fundo de batalha',
      'velas' => 'Cor do gráfico na batalha',
      'golpe' => 'Animação ao ativar um setup',
      'comemoracao' => 'Comemoração ao vencer',
      'avatar' => switch ((it['previa'] as Map?)?['campo']) {
          'cenario' => 'Cenário do perfil',
          'chapeu' => 'Chapéu do avatar',
          'oculos' => 'Óculos do avatar',
          'cabelo' => 'Cabelo do avatar',
          'cor_cabelo' => 'Cor do cabelo',
          'barba' => 'Barba do avatar',
          'brinco' => 'Brinco do avatar',
          'piercing' => 'Piercing do avatar',
          _ => 'Peça do avatar',
        },
      'combo' => switch (itensDoCombo(it).where((i) => i['tem'] != true).length) { 1 => '1 item', final n => '$n itens por um preço só' },
      _ => '${it['desc'] ?? ''}',
    };

/// A animação deste item (setup especial ou comemoração, ou a que vem no combo), para ver em tela cheia. null = não tem.
Map? animacaoDoItem(Map it) => [it, ...itensDoCombo(it)].where((i) => i['kind'] == 'golpe' || i['kind'] == 'comemoracao').firstOrNull;

List<Map> itensDoCombo(Map it) => ((it['itens'] as List?) ?? const []).whereType<Map>().toList();

/// Um item da Loja em cima do pedestal: a maquete própria, quando existe; senão o avatar do jogador com a peça ou um quadro com a arte.
/// Um combo mostra o avatar vestido na frente do cenário, com o resto aos pés dele. Medidas em pontos (919 x 850), com o chão em 730.
class ItemPalco extends StatelessWidget {
  const ItemPalco({super.key, required this.item, this.personagem, this.animado = false});
  final Map item;

  /// A comemoração se mexe (no pedestal). Nas miniaturas, fica parada.
  final bool animado;

  /// O avatar do jogador, para ele se ver com a peça.
  final Map? personagem;

  /// Os fundos que têm maquete própria.
  static const _miniaturas = {'fbat_cidade': 'cidade', 'fbat_espaco': 'espaco', 'fbat_wallstreet': 'wallstreet', 'fbat_vulcao': 'vulcao', 'fbat_arena': 'arena'};

  static Map _previa(Map it) => (it['previa'] as Map?) ?? const {};

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, z) {
        final u = min(z.maxWidth / 919, z.maxHeight / 850);
        return Align(alignment: Alignment.bottomCenter, child: SizedBox(width: 919 * u, height: 850 * u, child: Stack(clipBehavior: Clip.none, children: item['kind'] == 'combo' ? _combo(u) : [_um(u)])));
      });

  Widget _em(double u, double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
  Widget _maquete(String n) => _solta('assets/comprar/$n.webp');
  Widget _solta(String arte) => FittedBox(alignment: Alignment.bottomCenter, child: Image.asset(arte, filterQuality: FilterQuality.medium));

  Widget _um(double u) {
    final p = _previa(item), cfg = personagemDe(personagem);
    if (_miniaturas[p['img']] case final n?) {
      return switch (n) { 'vulcao' => _em(u, 25, 0, 869, 850, _maquete(n)), 'arena' => _em(u, 0, 229, 919, 606, _maquete(n)), _ => _em(u, 94, 37, 731, 694, _maquete(n)) };
    }
    if (p['tipo'] == 'comemoracao') return _em(u, 60, -120, 800, 900, ComemoracaoCapa('${p['comemoracao']}', cfg: cfg, viva: animado));
    if (p['tipo'] == 'golpe') return _em(u, 60, 10, 800, 720, GolpeCapa('${p['golpe']}', cfg: cfg));
    if (_quadroDe(p, cfg) case final arte?) return _em(u, 69, 187, 781, 490, _quadro(u, arte));
    if (p['tipo'] == 'avatar') return _em(u, 59, 85, 800, 800, PersonagemFigura(cfg: {...cfg, '${p['campo']}': '${p['peca']}'}, tamanho: 800 * u, cabe: true));
    return _em(u, 199, 187, 520, 490, FittedBox(alignment: Alignment.bottomCenter, child: PreviaItem(p.cast<String, dynamic>(), tamanho: null)));
  }

  /// O que vai dentro de um quadro: cenário, arte de fundo ou as cores do gráfico.
  Widget? _quadroDe(Map p, Map<String, String> cfg, {Widget? rosto}) {
    if (p['tipo'] == 'avatar' && p['campo'] == 'cenario') return FittedBox(fit: BoxFit.cover, child: SizedBox(width: 208, height: 124, child: MiniCenario('${p['peca']}', cfg: cfg, rosto: rosto)));
    if (p['img'] is String) return Image.asset('assets/batalha/${p['img']}.webp', fit: BoxFit.cover, filterQuality: FilterQuality.medium);
    if (p['tipo'] == 'velas') return CustomPaint(painter: CandlesCores(corDoServidor(p['alta']), corDoServidor(p['baixa'])));
    return null;
  }

  List<Widget> _combo(double u) {
    final previas = [for (final i in itensDoCombo(item)) _previa(i)];
    Map? acha(bool Function(Map) f) => previas.where(f).firstOrNull;
    final cenario = acha((p) => p['campo'] == 'cenario'), fundo = acha((p) => p['img'] is String), velas = acha((p) => p['tipo'] == 'velas'), golpe = acha((p) => p['tipo'] == 'golpe');
    final cfg = {...personagemDe(personagem)};
    for (final p in previas) {
      if (p['tipo'] == 'avatar' && p['campo'] != 'cenario') cfg['${p['campo']}'] = '${p['peca']}';
    }
    final atras = cenario ?? fundo ?? velas, arte = atras == null ? null : _quadroDe(atras, cfg, rosto: const SizedBox.shrink());
    // na prateleira, só o essencial: o cenário e o avatar já vestido
    if (!animado) return [if (arte != null) _em(u, 40, 110, 839, 560, _quadro(u, arte)), _em(u, 149, 215, 620, 620, PersonagemFigura(cfg: cfg, tamanho: 620 * u))];
    // no pedestal: o avatar de corpo inteiro no meio, sem nada na frente do rosto, e o resto do combo aos pés dele, um de cada lado
    const k = .74, pose = 3;
    final p = posesDanca[pose], maquete = _miniaturas[fundo?['img']], lados = <Widget>[
      if (maquete != null && !identical(atras, fundo)) _maquete(maquete),
      if (golpe != null) _solta('assets/golpe/${golpe['golpe']}1.webp'),
      if (velas != null && !identical(atras, velas)) Align(alignment: Alignment.bottomCenter, child: AspectRatio(aspectRatio: 1.5, child: _quadro(u, _quadroDe(velas, cfg)!))),
    ];
    return [
      if (arte != null) _em(u, 40, -70, 839, 560, _quadro(u, arte)),
      for (final (i, x) in lados.take(2).indexed) _em(u, i == 0 && lados.length > 1 ? 5 : 604, 440, 310, 310, x),
      Positioned(left: (459 - p.pes.dx * k) * u, top: (752 - p.pes.dy * k) * u, width: p.larg * k * u, height: p.alt * k * u, child: CorpoDanca(pose, avatar: 'pg:${jsonEncode(cfg)}')),
    ];
  }

  /// Um quadro de moldura dourada, em pé no pedestal.
  Widget _quadro(double u, Widget arte) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3D58C), Color(0xFFC79A4B), Color(0xFF8D6B3A)]),
          boxShadow: [BoxShadow(color: const Color(0xB3000000), offset: Offset(0, 14 * u), blurRadius: 24 * u)],
        ),
        child: Padding(padding: EdgeInsets.all(13 * u), child: ClipRRect(borderRadius: BorderRadius.circular(19 * u), child: SizedBox.expand(child: arte))),
      );
}

/// Um pedaço de gráfico com as cores que estão à venda.
class CandlesCores extends CustomPainter {
  const CandlesCores(this.alta, this.baixa);
  final Color alta, baixa;

  @override
  void paint(Canvas c, Size z) {
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF0B1526));
    final grade = Paint()
      ..color = const Color(0x1F8FB4E8)
      ..strokeWidth = z.height / 300;
    for (var i = 1; i < 5; i++) {
      c.drawLine(Offset(0, z.height * i / 5), Offset(z.width, z.height * i / 5), grade);
    }
    // abertura e fechamento de cada um, em partes da altura (0 = embaixo)
    const v = [(.18, .34), (.34, .27), (.27, .47), (.47, .40), (.40, .62), (.62, .50), (.50, .57), (.57, .80), (.80, .72)];
    final passo = z.width / (v.length + .6), larg = passo * .56;
    for (final (i, (a, f)) in v.indexed) {
      final x = passo * (i + .8), p = Paint()..color = f >= a ? alta : baixa, cima = z.height * (1 - max(a, f)), base = z.height * (1 - min(a, f));
      c.drawRect(Rect.fromLTRB(x - larg * .07, cima - z.height * .06, x + larg * .07, base + z.height * .05), p);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x - larg / 2, cima, x + larg / 2, base), Radius.circular(larg * .08)), p);
    }
  }

  @override
  bool shouldRepaint(CandlesCores o) => o.alta != alta || o.baixa != baixa;
}

/// Cor "#RRGGBB" que vem do servidor.
Color corDoServidor(Object? hex) => Color(0xFF000000 | (int.tryParse('${hex ?? ''}'.replaceFirst('#', ''), radix: 16) ?? 0x9FB2C8));

/// A luz do palco: [atras] = o facho e o brilho; senão, as brasas que sobem na frente do item.
class FachoPalco extends CustomPainter {
  const FachoPalco(this.u, this.t, this.cor, {required this.atras, this.facho = true});
  final double u, t;
  final Color cor;
  final bool atras;

  /// Sem ele, só o brilho em volta do item (a arte já tem os fachos).
  final bool facho;

  @override
  void paint(Canvas c, Size z) {
    if (atras) {
      final caminho = Path()
        ..moveTo(411 * u, 0)
        ..lineTo(778 * u, 0)
        ..lineTo(960 * u, 700 * u)
        ..lineTo(229 * u, 700 * u)
        ..close();
      c.save();
      c.clipRect(Rect.fromLTRB(-100 * u, 0, z.width + 100 * u, z.height));
      if (facho) c.drawPath(caminho, Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u)
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFE9D29A).withValues(alpha: .34 + .04 * sin(t * 1.3)), const Color(0x22E9D29A), const Color(0x00E9D29A)], stops: const [0, .6, 1]).createShader(Rect.fromLTWH(0, 0, z.width, 700 * u)));
      final o = Offset(594 * u, 470 * u);
      c.drawCircle(o, 480 * u, Paint()..shader = RadialGradient(colors: [cor.withValues(alpha: .3), cor.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: 480 * u)));
      c.restore();
      return;
    }
    final r = Random(7);
    for (var i = 0; i < 26; i++) {
      final x = r.nextDouble(), v = .05 + r.nextDouble() * .07, f = (r.nextDouble() + t * v) % 1, tam = (2.5 + r.nextDouble() * 4.5) * u, luz = sin(f * pi);
      final o = Offset((70 + x * 1050 + 22 * sin(t * .9 + i)) * u, (760 - f * 640) * u);
      c.drawCircle(o, tam * 2.4, Paint()..color = cor.withValues(alpha: .22 * luz)..maskFilter = MaskFilter.blur(BlurStyle.normal, tam * 1.6));
      c.drawCircle(o, tam, Paint()..color = Color.lerp(cor, Colors.white, .25)!.withValues(alpha: .9 * luz));
    }
  }

  @override
  bool shouldRepaint(FachoPalco o) => o.t != t || o.u != u || o.cor != cor;
}
