import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Semantics, Text, TextPainter;

import 'idioma/pecas.dart';

import 'animacoes.dart';
import 'grafico/modelo.dart' show Vela, media;
import 'grafico_velas.dart' show numBr;

/// Peças das telas Gráfico e Treino Gráfico: o quadro em que o JOGADOR desenha suporte, resistência e tendência, os indicadores e os botões da arte.
/// O app não diz se o preço vai subir ou cair: só mostra o dado e as linhas de quem desenhou.

const gVerde = Color(0xFF27A86F), gVermelho = Color(0xFFE5484D), gOuro = Color(0xFFF1BA45), gTexto = Color(0xFF9DB2D6), gBorda = Color(0xFF29447D);
const gFundo = Color(0xFF131E41), gPainel = Color(0xFF1B2C56), gBotao = Color(0xFF213562);

/// Medidas em pixels da arte (1125 de largura) convertidas para a largura do celular.
class Medida {
  Medida(BuildContext c) : u = min(MediaQuery.sizeOf(c).width, 520) / 1125;
  final double u;
  double call(num px) => px * u;

  /// Letra dos títulos e números.
  TextStyle tt(double px, Color cor) =>
      TextStyle(fontFamily: 'Lilita', fontWeight: FontWeight.w400, fontSize: px * u, height: 1.15, color: cor, shadows: const [Shadow(color: Color(0x88000820), offset: Offset(0, 1.2), blurRadius: 1.5)]);

  /// Letra fina.
  TextStyle tf(double px, Color cor) => TextStyle(fontSize: px * u, height: 1.2, fontWeight: FontWeight.w500, color: cor);
}

enum TipoLinha {
  suporte('Suporte', gVerde),
  resistencia('Resistência', gVermelho),
  tendencia('Tendência', gOuro);

  const TipoLinha(this.rotulo, this.cor);
  final String rotulo;
  final Color cor;
}

/// Uma linha do jogador: de (i1, p1) a (i2, p2), em índice de vela e preço. Suporte e resistência são sempre horizontais.
class LinhaAnalise {
  const LinhaAnalise(this.tipo, this.i1, this.p1, this.i2, this.p2);
  final TipoLinha tipo;
  final double i1, p1, i2, p2;

  double em(num i) => i2 == i1 ? p1 : p1 + (p2 - p1) * (i - i1) / (i2 - i1);
  List<Object> json() => [tipo.name, i1, p1, i2, p2];
  static LinhaAnalise? de(Object? x) {
    if (x is! List || x.length != 5 || x.skip(1).any((v) => v is! num)) return null;
    final t = TipoLinha.values.where((t) => t.name == x[0]);
    double n(int k) => (x[k] as num).toDouble();
    return t.isEmpty ? null : LinhaAnalise(t.first, n(1), n(2), n(3), n(4));
  }
}

/// As linhas desenhadas, com desfazer. [umaPorTipo]: no treino, a linha nova troca a anterior do mesmo tipo.
class QuadroLinhas extends ChangeNotifier {
  QuadroLinhas({this.umaPorTipo = false, List<LinhaAnalise>? iniciais}) : linhas = [...?iniciais];
  final bool umaPorTipo;
  List<LinhaAnalise> linhas;
  final List<List<LinhaAnalise>> _antes = [];
  bool get podeDesfazer => _antes.isNotEmpty;

  LinhaAnalise? de(TipoLinha t) => linhas.where((l) => l.tipo == t).firstOrNull;
  void guardar() => _antes.add([...linhas]);
  void mudar(List<LinhaAnalise> n) {
    linhas = n;
    notifyListeners();
  }

  void desfazer() {
    if (_antes.isNotEmpty) mudar(_antes.removeLast());
  }

  void limpar() {
    if (linhas.isEmpty) return;
    guardar();
    mudar([]);
  }
}

/// IFR (RSI) de Wilder; null onde ainda não há velas suficientes.
List<double?> ifr(List<Vela> v, [int n = 14]) {
  final out = List<double?>.filled(v.length, null);
  var g = 0.0, p = 0.0;
  for (var i = 1; i < v.length; i++) {
    final d = v[i].c - v[i - 1].c;
    if (i <= n) {
      g += max(d, 0) / n;
      p += max(-d, 0) / n;
    } else {
      g = (g * (n - 1) + max(d, 0)) / n;
      p = (p * (n - 1) + max(-d, 0)) / n;
    }
    if (i >= n) out[i] = p == 0 ? (g == 0 ? 50 : 100) : 100 - 100 / (1 + g / p);
  }
  return out;
}

/// Bandas de Bollinger: média de [n] fechamentos e [k] desvios para cada lado.
List<({double alta, double baixa})?> bollinger(List<Vela> v, [int n = 20, double k = 2]) {
  final m = media(v, n);
  return [
    for (var i = 0; i < v.length; i++)
      if (m[i] == null)
        null
      else
        () {
          var s = 0.0;
          for (var j = i - n + 1; j <= i; j++) {
            s += pow(v[j].c - m[i]!, 2);
          }
          final d = sqrt(s / n) * k;
          return (alta: m[i]! + d, baixa: m[i]! - d);
        }()
  ];
}

/// Junta velas da mesma semana ('s') ou do mesmo mês ('m'): no gráfico longo cada vela continua grande o bastante para ler e desenhar.
List<Vela> juntarVelas(List<Vela> v, String por) {
  final out = <Vela>[];
  String? ultima;
  for (final x in v) {
    final d = DateTime.tryParse(x.t);
    final chave = d == null ? x.t : por == 'm' ? '${d.year}-${d.month}' : '${DateTime.utc(d.year, d.month, d.day - d.weekday + 1)}';
    if (chave == ultima) {
      final a = out.removeLast();
      out.add(Vela(o: a.o, h: max(a.h, x.h), l: min(a.l, x.l), c: x.c, v: a.v + x.v, t: x.t));
    } else {
      out.add(x);
    }
    ultima = chave;
  }
  return out;
}

String precoG(double v) => numBr(v, v >= 1000 ? 0 : v >= 1 ? 2 : 4);

/// O que a correção acrescenta ao gráfico do treino.
class MarcasTreino {
  const MarcasTreino({required this.corte, this.revelado = false, this.toquesRes = const [], this.toquesSup = const [], this.nivelRes = 0, this.nivelSup = 0, this.idealRes = false, this.idealSup = false, this.rompeu});
  final int corte;
  final bool revelado, idealRes, idealSup; // ideal: mostra tracejado onde a linha ficaria melhor
  final List<int> toquesRes, toquesSup;
  final double nivelRes, nivelSup;
  final int? rompeu;
}

/// O quadro: velas, volume, indicadores e as linhas. Com [ferramenta] escolhida o dedo desenha (a tela não rola); sem ela, o toque mostra a vela.
class GraficoAnalise extends StatefulWidget {
  const GraficoAnalise({super.key, required this.velas, required this.quadro, this.ferramenta, this.vagas, this.medias = false, this.volume = true, this.ifr = false, this.bollinger = false, this.emLinha = false, this.escala = true, this.treino, this.aoTocarVela, this.aoTerminar});
  final List<Vela> velas;
  final QuadroLinhas quadro;
  final TipoLinha? ferramenta;
  final int? vagas; // espaço para mais velas do que as mostradas (o futuro escondido do treino)
  final bool medias, volume, ifr, bollinger, emLinha, escala;
  final MarcasTreino? treino;
  final ValueChanged<Vela?>? aoTocarVela;
  final VoidCallback? aoTerminar; // soltou o dedo depois de desenhar

  @override
  State<GraficoAnalise> createState() => _GraficoAnaliseState();
}

class _GraficoAnaliseState extends State<GraficoAnalise> {
  int? _toque;
  Offset? _inicio;
  bool _andou = false;
  LinhaAnalise? _pega; // linha que o dedo está ajustando
  List<LinhaAnalise> _outras = const [];

  void _baixou(Offset o, EscalaG e) {
    final t = widget.ferramenta;
    if (t == null) return;
    final q = widget.quadro;
    LinhaAnalise? perto;
    for (final l in q.linhas.where((l) => l.tipo == t)) {
      final i = e.i(o.dx);
      if (i < min(l.i1, l.i2) - 2 || i > max(l.i1, l.i2) + 2) continue;
      if ((e.y(l.em(i)) - o.dy).abs() < 20) perto = l;
    }
    q.guardar();
    _inicio = o;
    _andou = false;
    _pega = perto;
    _outras = [
      for (final l in q.linhas)
        if (!identical(l, perto) && !(q.umaPorTipo && l.tipo == t)) l
    ];
    if (perto == null && t != TipoLinha.tendencia) _mover(o, e); // a linha aparece já no toque
  }

  void _mover(Offset o, EscalaG e) {
    final t = widget.ferramenta, a = _inicio;
    if (t == null || a == null) return;
    if ((o - a).distance > 10) _andou = true;
    final ult = widget.velas.length - 1.0;
    double ix(double x) => e.i(x).clamp(0.0, ult);
    double py(double y) => e.p(y.clamp(0.0, e.hPreco));
    final LinhaAnalise n;
    final pg = _pega;
    if (pg != null) {
      final dp = e.p(o.dy) - e.p(a.dy);
      n = LinhaAnalise(t, pg.i1, pg.p1 + dp, pg.i2, pg.p2 + dp);
    } else if (t == TipoLinha.tendencia) {
      if (!_andou) return;
      n = LinhaAnalise(t, ix(a.dx), py(a.dy), ix(o.dx), py(o.dy));
    } else {
      final curta = (o.dx - a.dx).abs() < 40; // toque ou arrasto só na vertical: a linha pega o gráfico inteiro
      final p = py(o.dy);
      n = LinhaAnalise(t, curta ? 0 : ix(a.dx), p, curta ? ult : ix(o.dx), p);
    }
    widget.quadro.mudar([..._outras, n]);
  }

  void _soltou() {
    if (_inicio == null) return;
    _inicio = null;
    if (widget.ferramenta == TipoLinha.tendencia && !_andou && _pega == null) {
      widget.quadro.desfazer(); // tendência precisa de dois pontos: um toque só não desenha
      return;
    }
    widget.aoTerminar?.call();
  }

  void _ver(Offset? o, EscalaG e) {
    final k = o == null ? null : e.i(o.dx).round().clamp(0, widget.velas.length - 1);
    if (k == _toque) return;
    setState(() => _toque = k);
    widget.aoTocarVela?.call(k == null ? null : widget.velas[k]);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, c) {
        final e = EscalaG(Size(c.maxWidth, c.maxHeight), widget);
        final m = Medida(ctx);
        final tela = ListenableBuilder(
          listenable: widget.quadro,
          builder: (_, __) => CustomPaint(size: Size.infinite, painter: _Pintor(widget, e, [...widget.quadro.linhas], _toque, m.u)),
        );
        if (widget.ferramenta == null) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _ver(d.localPosition, e),
            onTapUp: (_) => Future.delayed(const Duration(seconds: 3), () {
              if (mounted) _ver(null, e);
            }),
            onHorizontalDragUpdate: (d) => _ver(d.localPosition, e),
            onHorizontalDragEnd: (_) => _ver(null, e),
            child: tela,
          );
        }
        return RawGestureDetector(
          // fica com o dedo desde o primeiro toque: nem a lista rola nem a aba troca enquanto a pessoa desenha
          gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (d) => _baixou(d.localPosition, e),
            onPointerMove: (d) => _mover(d.localPosition, e),
            onPointerUp: (_) => _soltou(),
            onPointerCancel: (_) => _soltou(),
            child: tela,
          ),
        );
      });
}

/// Conversão entre vela/preço e a posição na tela.
class EscalaG {
  EscalaG(Size z, GraficoAnalise g) : tam = z {
    larg = z.width - (g.escala ? 46 : 0);
    hIfr = g.ifr ? z.height * 0.2 : 0;
    hVol = g.volume && g.velas.any((v) => v.v > 0) ? z.height * 0.14 : 0;
    hPreco = z.height - hIfr - hVol - 4;
    lo = g.velas.map((v) => g.emLinha ? v.c : v.l).reduce(min);
    hi = g.velas.map((v) => g.emLinha ? v.c : v.h).reduce(max);
    final f = max(hi - lo, hi.abs() * 1e-4);
    lo -= f * (g.treino == null ? 0.06 : 0.14); // no treino sobra espaço para as etiquetas acima e abaixo
    hi += f * (g.treino == null ? 0.06 : 0.14);
    passo = larg / (g.vagas ?? g.velas.length);
  }
  final Size tam;
  late double larg, hIfr, hVol, hPreco, lo, hi, passo;
  double x(num i) => passo * (i + 0.5);
  double i(double x) => x / passo - 0.5;
  double y(double p) => (hi - p) / (hi - lo) * hPreco;
  double p(double y) => hi - y / hPreco * (hi - lo);
}

class _Pintor extends CustomPainter {
  _Pintor(this.g, this.e, this.linhas, this.toque, this.u);
  final GraficoAnalise g;
  final EscalaG e;
  final List<LinhaAnalise> linhas;
  final int? toque;
  final double u;

  TextPainter _txt(String t, double px, Color cor, {String? fonte}) =>
      TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: fonte ?? 'Nunito', fontSize: px * u, height: 1.1, fontWeight: FontWeight.w600, color: cor)), textDirection: TextDirection.ltr)..layout();

  void _etiqueta(Canvas c, String t, Color cor, Offset centro) {
    final p = _txt(t, 28, Color.lerp(cor, Colors.white, 0.25)!);
    final w = p.width + 26 * u, h = p.height + 12 * u;
    final r = Rect.fromCenter(center: Offset(centro.dx.clamp(w / 2, max(w / 2, e.larg - w / 2)), centro.dy.clamp(h / 2, e.hPreco - h / 2)), width: w, height: h);
    final rr = RRect.fromRectAndRadius(r, Radius.circular(9 * u));
    c.drawRRect(rr, Paint()..color = Color.lerp(cor, gFundo, 0.68)!.withValues(alpha: 0.94));
    c.drawRRect(rr, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = cor.withValues(alpha: 0.8));
    p.paint(c, Offset(r.center.dx - p.width / 2, r.center.dy - p.height / 2));
  }

  void _curva(Canvas c, List<double?> v, Color cor, double larg) {
    final p = Path();
    var on = false;
    for (var i = 0; i < v.length; i++) {
      final a = v[i];
      if (a == null) continue;
      on ? p.lineTo(e.x(i), e.y(a)) : p.moveTo(e.x(i), e.y(a));
      on = true;
    }
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = larg..color = cor);
  }

  @override
  void paint(Canvas c, Size z) {
    final v = g.velas, tr = g.treino, w = e.larg;
    final grade = Paint()..color = const Color(0xFF28427C)..strokeWidth = 1;
    if (tr != null && tr.revelado) {
      final x0 = e.passo * tr.corte;
      c.drawRect(Rect.fromLTRB(x0, 0, w, z.height), Paint()..color = const Color(0x55395B9B));
      c.drawLine(Offset(x0, 0), Offset(x0, z.height), Paint()..color = const Color(0xFF395B9B)..strokeWidth = 1.4);
    }
    final ult = v.last.c, yu = e.y(ult);
    for (var k = 0; k <= 4; k++) {
      final p = e.hi - (e.hi - e.lo) * (k + 0.25) / 4.5, y = e.y(p);
      c.drawLine(Offset(0, y), Offset(w, y), grade);
      if (g.escala && (y - yu).abs() > 34 * u) {
        final t = _txt(precoG(p), 27, gTexto);
        t.paint(c, Offset(w + 5, y - t.height / 2));
      }
    }

    c.save();
    c.clipRect(Rect.fromLTRB(0, 0, w, e.hPreco));
    if (g.bollinger) {
      final b = bollinger(v);
      const cor = Color(0xFFB18CFF);
      final area = Path();
      final ks = [for (var i = 0; i < b.length; i++) if (b[i] != null) i];
      for (final (n, i) in ks.indexed) {
        n == 0 ? area.moveTo(e.x(i), e.y(b[i]!.alta)) : area.lineTo(e.x(i), e.y(b[i]!.alta));
      }
      for (final i in ks.reversed) {
        area.lineTo(e.x(i), e.y(b[i]!.baixa));
      }
      c.drawPath(area, Paint()..color = cor.withValues(alpha: 0.10));
      _curva(c, [for (final x in b) x?.alta], cor, 1.1);
      _curva(c, [for (final x in b) x?.baixa], cor, 1.1);
    }
    if (g.emLinha) {
      _curva(c, [for (final x in v) x.c], const Color(0xFF5CB3F2), 2);
    } else {
      final corpo = max(1.0, e.passo * 0.66);
      for (final (i, x) in v.indexed) {
        final p = Paint()..color = x.alta ? gVerde : gVermelho..strokeWidth = max(1, e.passo * 0.13);
        c.drawLine(Offset(e.x(i), e.y(x.h)), Offset(e.x(i), e.y(x.l)), p);
        final a = e.y(max(x.o, x.c)), b = e.y(min(x.o, x.c));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(e.x(i) - corpo / 2, a, e.x(i) + corpo / 2, max(b, a + 1)), Radius.circular(min(1.5, corpo / 5))), p);
      }
    }
    if (g.medias) {
      _curva(c, media(v, 21), const Color(0xFFE6A545), 1.3);
      _curva(c, media(v, 9), const Color(0xFF4E9BE6), 1.6);
    }
    c.restore();

    if (e.hVol > 0) {
      final vm = v.map((x) => x.v).reduce(max), base = e.hPreco + 4 + e.hVol;
      for (final (i, x) in v.indexed) {
        final forte = tr?.rompeu == i;
        c.drawRect(Rect.fromLTRB(e.x(i) - max(.5, e.passo * .33), base - x.v / vm * (e.hVol - 2), e.x(i) + max(.5, e.passo * .33), base), Paint()..color = forte ? gVerde : const Color(0xFF3F5789));
      }
      c.drawLine(Offset(0, base), Offset(w, base), grade);
    }
    if (e.hIfr > 0) {
      final topo = z.height - e.hIfr + 6, h = e.hIfr - 8;
      double y(double r) => topo + (100 - r) / 100 * h;
      c.drawRect(Rect.fromLTRB(0, y(70), w, y(30)), Paint()..color = const Color(0x224E9BE6));
      final t = _txt('IFR 14', 24, gTexto);
      for (final r in const [70.0, 30.0]) {
        c.drawLine(Offset(0, y(r)), Offset(w, y(r)), grade);
        if (g.escala) {
          final n = _txt('${r.round()}', 24, gTexto);
          n.paint(c, Offset(w + 5, y(r) - n.height / 2));
        }
      }
      final p = Path();
      var on = false;
      for (final (i, r) in ifr(v).indexed) {
        if (r == null) continue;
        on ? p.lineTo(e.x(i), y(r)) : p.moveTo(e.x(i), y(r));
        on = true;
      }
      c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = const Color(0xFFE58AD0));
      t.paint(c, Offset(2, topo));
    }

    if (g.escala) {
      for (var x = 0.0; x < w; x += 7) {
        c.drawLine(Offset(x, yu), Offset(min(w, x + 4), yu), Paint()..color = gVerde..strokeWidth = 1.2);
      }
      final t = _txt(precoG(ult), 29, Colors.white, fonte: 'Lilita');
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(w + 1, (yu - 21 * u).clamp(0, e.hPreco - 42 * u), z.width - w - 1, 42 * u), Radius.circular(9 * u));
      c.drawRRect(r, Paint()..color = gVerde);
      t.paint(c, Offset(r.left + (r.width - t.width) / 2, r.top + (r.height - t.height) / 2));
    }

    // onde a linha ficaria melhor (só na correção)
    if (tr != null && tr.revelado) {
      for (final (mostra, n, cor) in [(tr.idealRes, tr.nivelRes, gVermelho), (tr.idealSup, tr.nivelSup, gVerde)]) {
        if (!mostra) continue;
        for (var x = 0.0; x < e.passo * tr.corte; x += 9) {
          c.drawLine(Offset(x, e.y(n)), Offset(x + 5, e.y(n)), Paint()..color = cor.withValues(alpha: 0.75)..strokeWidth = 1.4);
        }
      }
    }
    for (final l in linhas) {
      final a = Offset(e.x(l.i1), e.y(l.p1)), b = Offset(e.x(l.i2), e.y(l.p2));
      c.drawLine(a, b, Paint()..color = l.tipo.cor..strokeWidth = 5 * u..strokeCap = StrokeCap.round);
      if (!(tr?.revelado ?? false)) {
        c.drawCircle(a, 10 * u, Paint()..color = l.tipo.cor);
        c.drawCircle(b, 10 * u, Paint()..color = l.tipo.cor);
      }
      final meio = Offset.lerp(a, b, 0.5)!;
      _etiqueta(c, l.tipo.rotulo, l.tipo.cor, meio + Offset(0, (l.tipo == TipoLinha.suporte ? 38 : -38) * u));
    }
    if (tr != null && tr.revelado) {
      for (final (ts, n, cor) in [(tr.toquesRes, tr.nivelRes, gVermelho), (tr.toquesSup, tr.nivelSup, gVerde)]) {
        for (final i in ts) {
          c.drawCircle(Offset(e.x(i), e.y(n)), 12 * u, Paint()..color = Colors.white);
          c.drawCircle(Offset(e.x(i), e.y(n)), 12 * u, Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = 4 * u);
        }
      }
      final k = tr.rompeu;
      if (k != null && k < v.length) {
        final cima = v[k].c > tr.nivelRes;
        final o = Offset(e.x(k), e.y(cima ? tr.nivelRes : tr.nivelSup));
        c.drawCircle(o, 52 * u, Paint()..shader = const RadialGradient(colors: [Color(0xEEFFE79E), Color(0x66F7B334), Color(0x00F7B334)]).createShader(Rect.fromCircle(center: o, radius: 52 * u)));
        for (final (dx, dy) in const [(1.0, 0.0), (0.0, 1.0), (0.6, 0.6), (0.6, -0.6)]) {
          c.drawLine(o - Offset(dx, dy) * 48 * u, o + Offset(dx, dy) * 48 * u, Paint()..color = const Color(0xCCFFE79E)..strokeWidth = 1.2);
        }
        _etiqueta(c, 'Rompimento', gOuro, o + Offset(40 * u, (cima ? 66 : -66) * u));
      }
    }

    final k = toque;
    if (k != null && k < v.length) {
      final mira = Paint()..color = Colors.white.withValues(alpha: 0.6)..strokeWidth = 1;
      c.drawLine(Offset(e.x(k), 0), Offset(e.x(k), z.height), mira);
      c.drawLine(Offset(0, e.y(v[k].c)), Offset(w, e.y(v[k].c)), mira);
    }
  }

  @override
  bool shouldRepaint(_Pintor o) => o.g != g || o.toque != toque || !listEquals(o.linhas, linhas) || o.e.tam != e.tam;
}

// ---------------------------------------------------------------- peças da arte

/// Faixa de cima: voltar, título dourado e o que vai à direita.
class TopoAnalise extends StatelessWidget {
  const TopoAnalise({super.key, required this.titulo, required this.icone, required this.direita});
  final String titulo;
  final IconData icone;
  final Widget direita;

  @override
  Widget build(BuildContext context) {
    final m = Medida(context), alto = MediaQuery.paddingOf(context).top;
    return Container(
      height: alto + m(146),
      padding: EdgeInsets.only(top: alto, left: m(54), right: m(54)),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF152752), Color(0xFF19306A)]),
        border: Border(bottom: BorderSide(color: gBorda, width: 1.4)),
      ),
      child: Row(children: [
        Semantics(
          button: true,
          label: 'Voltar',
          child: Pressionavel(
            aoTocar: () => Navigator.of(context).maybePop(),
            child: Container(
              width: m(90),
              height: m(88),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(20)), color: const Color(0xFF22386A), border: Border.all(color: const Color(0xFF3C5892), width: 1.3)),
              child: Icon(Icons.arrow_back_ios_new_rounded, color: const Color(0xFFB9CBEA), size: m(44)),
            ),
          ),
        ),
        SizedBox(width: m(34)),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(children: [
              Icon(icone, color: gOuro, size: m(64)),
              SizedBox(width: m(18)),
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF9D670), Color(0xFFE4A934)]).createShader(r),
                child: Text(titulo, style: m.tt(62, Colors.white)),
              ),
            ]),
          ),
        ),
        SizedBox(width: m(20)),
        direita,
      ]),
    );
  }
}

/// Painel azul com borda fina (ou dourada, no destaque).
class PainelG extends StatelessWidget {
  const PainelG({super.key, required this.child, this.ouro = false, this.padding, this.cor});
  final Widget child;
  final bool ouro;
  final EdgeInsets? padding;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final m = Medida(context);
    return Container(
      padding: padding ?? EdgeInsets.all(m(34)),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(m(38)), color: cor ?? gPainel, border: Border.all(color: ouro ? const Color(0xFFDBA134) : gBorda, width: ouro ? 2 : 1.4)),
      child: child,
    );
  }
}

/// Botão quadrado das ferramentas de desenho; o escolhido fica dourado.
class BotaoFerramenta extends StatelessWidget {
  const BotaoFerramenta({super.key, required this.rotulo, required this.aoTocar, this.tipo, this.icone, this.ligado = false, this.alto = 121, this.desenho});
  final String rotulo;
  final VoidCallback? aoTocar;
  final TipoLinha? tipo;
  final IconData? icone;
  final bool ligado;
  final double alto;
  final Widget? desenho;

  @override
  Widget build(BuildContext context) {
    final m = Medida(context);
    final cor = ligado ? Colors.white : gTexto;
    return Semantics(
      button: true,
      selected: ligado,
      label: rotulo,
      excludeSemantics: true,
      child: Pressionavel(
        aoTocar: aoTocar ?? () {},
        child: Opacity(
          opacity: aoTocar == null ? 0.45 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: m(alto),
            padding: EdgeInsets.symmetric(horizontal: m(8), vertical: m(12)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(m(24)),
              color: ligado ? const Color(0xFF4A4030) : gBotao,
              border: Border.all(color: ligado ? gOuro : gBorda, width: ligado ? 2 : 1.3),
              boxShadow: ligado ? const [BoxShadow(color: Color(0x55F1BA45), blurRadius: 8)] : null,
            ),
            child: Column(children: [
              Expanded(
                child: Center(
                  child: desenho ??
                      (icone != null
                          ? Icon(icone, color: cor, size: m(50))
                          : Transform.rotate(
                              angle: tipo == TipoLinha.tendencia ? -pi / 4 : 0,
                              child: Container(width: m(64), height: m(7), decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: tipo!.cor)),
                            )),
                ),
              ),
              FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, maxLines: 1, style: m.tf(28, cor))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Botão grande: dourado (principal) ou azul.
class BotaoGrandeG extends StatelessWidget {
  const BotaoGrandeG({super.key, required this.rotulo, required this.aoTocar, this.icone, this.azul = false, this.alto = 90, this.letra = 37});
  final String rotulo;
  final VoidCallback? aoTocar;
  final IconData? icone;
  final bool azul;
  final double alto, letra;

  @override
  Widget build(BuildContext context) {
    final m = Medida(context);
    final cores = azul ? const [Color(0xFF2A9BC4), Color(0xFF165D98)] : const [Color(0xFFF5C748), Color(0xFFD89C23)];
    return Pressionavel(
      aoTocar: aoTocar ?? () {},
      child: Opacity(
        opacity: aoTocar == null ? 0.5 : 1,
        child: Container(
          height: m(alto),
          padding: EdgeInsets.symmetric(horizontal: m(24)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(m(26)),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores),
            border: Border.all(color: azul ? const Color(0xFF45BCE0) : const Color(0xFFF9DC89), width: 1.6),
            boxShadow: [BoxShadow(color: azul ? const Color(0xFF0F4375) : const Color(0xFF986A15), offset: Offset(0, m(8)))],
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icone != null) ...[Icon(icone, color: Colors.white, size: m(48)), SizedBox(width: m(14))],
                Text(rotulo, style: m.tt(letra, Colors.white).copyWith(shadows: const [Shadow(color: Color(0x99402A00), offset: Offset(0, 1.5), blurRadius: 2)])),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
