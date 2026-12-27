import 'dart:math';

import 'package:flutter/material.dart' hide TextPainter;

import '../idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'modelo.dart';

/// Gráfico de candles feito no próprio app (Flutter), para a fase da estratégia:
///   · arrastar com um dedo anda no tempo; dois dedos dão zoom (como no app antigo, mas a 60 quadros por segundo);
///   · com uma ferramenta escolhida, tocar no gráfico desenha (níveis com um toque; tendência e zona com dois);
///   · sem ferramenta, dá para arrastar um desenho para ajustar, e segurar o dedo nele apaga;
///   · indicadores: volume e médias de 20, 50 e 200 candles.
/// Os candles entram em cascata ao abrir, e cada desenho novo acende por um instante.
class GraficoNativo extends StatefulWidget {
  const GraficoNativo({
    super.key,
    required this.velas,
    required this.desenhos,
    required this.ferramenta,
    required this.aoMudar,
    required this.pedirTexto,
    this.indicadores = const {'vol', 'mm20'},
    this.tfNome = '',
    this.limite = 12,
    this.aoAviso,
    this.somenteLeitura = false,
    this.divisor,
    this.revelacao = 1,
    this.resultados,
    this.selos = 1,
    this.datas,
    this.corAlta,
    this.corBaixa,
    this.arte,
  });

  /// Medida `u` do desenho novo (fase da estratégia): grade azul, preços limpos à direita e uma etiqueta na ponta de cada linha.
  /// Nula = o desenho do relatório.
  final double? arte;

  /// Cores dos candles (as que o jogador comprou na Loja); sem elas, verde e vermelho de sempre.
  final Color? corAlta, corBaixa;

  /// Relatório: só olhar (arrastar e dar zoom), sem desenhar nem mexer nos desenhos.
  final bool somenteLeitura;

  /// Índice do 1º candle da partida (fim da análise): uma linha marca onde a partida começou.
  final int? divisor;

  /// 0 a 1: quanto dos candles depois do [divisor] já apareceu (animação do relatório).
  final double revelacao;

  /// Resultado de cada desenho (mesma ordem de [desenhos]): true ✔, false ✖, null • (o preço não chegou lá).
  final List<bool?>? resultados;

  /// 0 a 1: os selos ✔/✖ aparecem um a um conforme este valor cresce.
  final double selos;

  /// Datas reais de cada candle (só no resultado, quando o ativo já foi revelado); sem elas, o eixo usa os rótulos ocultos.
  final List<String>? datas;

  final List<Vela> velas;
  final List<Desenho> desenhos;
  final Ferramenta? ferramenta;

  /// Os desenhos mudaram (novo, movido ou apagado). `usouFerramenta` = um desenho novo foi colocado (a tela pode soltar a ferramenta).
  final void Function({bool usouFerramenta}) aoMudar;

  /// Pede o texto de uma anotação (null = cancelou).
  final Future<String?> Function() pedirTexto;
  final Set<String> indicadores;
  final String tfNome;

  /// Máximo de desenhos de cada grupo (níveis, tendências, zonas, notas).
  final int limite;
  final void Function(String)? aoAviso;

  @override
  State<GraficoNativo> createState() => _GraficoNativoState();
}

const _eixo = 50.0;

/// Espaço vazio à direita do último candle (fração da largura do gráfico): é onde os próximos vão nascer. Dá para rolar até ele e desenhar ali
/// (alvo, tendência, zona). Antes eram só 3 candles de folga e o último candle ficava colado no canto.
const _folga = 0.28;

class _GraficoNativoState extends State<GraficoNativo> with TickerProviderStateMixin {
  double _cw = 0, _off = 0, _w = 0, _h = 0;
  bool _iniciado = false;
  (int, double)? _pendente; // 1º ponto da tendência ou zona
  Desenho? _arrastando;
  String _parte = ''; // 'p1', 'p2' (ponta da tendência/zona) ou 'tudo'
  double _cw0 = 0, _off0 = 0;
  Offset _foco0 = Offset.zero;
  (double, double)? _dominioPreso;
  Desenho? _novo;

  late final AnimationController _entrada = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  late final AnimationController _fx = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// Último índice da análise (o replay começa no [divisor]).
  int get _fimAnalise {
    final d = widget.divisor;
    return (d != null && d > 0 && d <= widget.velas.length) ? d : widget.velas.length;
  }

  /// Preço no fim da análise: a referência contra a qual o servidor confere os desenhos.
  double get _refPreco => widget.velas.isEmpty ? 0 : widget.velas[_fimAnalise - 1].c;

  /// ATR de 14 candles até o fim da análise (a "régua de ruído" do ativo, a mesma do servidor).
  double get _atr {
    final n = _fimAnalise;
    if (n < 2) return 0;
    var soma = 0.0, k = 0;
    for (var i = max(1, n - 14); i < n; i++) {
      final v = widget.velas[i], pc = widget.velas[i - 1].c;
      soma += max(v.h - v.l, max((v.h - pc).abs(), (v.l - pc).abs()));
      k++;
    }
    return k == 0 ? 0 : soma / k;
  }

  /// Tolerância (±0,25 ATR, com piso de 0,2% do preço): zona onde duas linhas contam como a mesma e zona morta do rompimento.
  double get _tol => max(max(.25 * _atr, .002 * _refPreco), .01);

  /// Por que esta linha não vale (ou null se vale). As mesmas travas do servidor: o servidor não pontua o que a tela deixar passar.
  String? _recusa(Ferramenta f, double pr) {
    if (!f.nivel || f == Ferramenta.alvo || _refPreco <= 0) return null;
    final ref = _refPreco, tol = _tol;
    if (f == Ferramenta.suporte && pr > ref + tol) return 'O suporte fica abaixo do preço atual. Se você acha que o preço passa daí, use o rompimento.';
    if (f == Ferramenta.resistencia && pr < ref - tol) return 'A resistência fica acima do preço atual. Se você acha que o preço passa daí, use o rompimento.';
    if (f == Ferramenta.rompimento && (pr - ref).abs() <= tol) return 'O rompimento não pode ficar colado no preço atual. Afaste a linha.';
    for (final d in widget.desenhos) {
      if (!d.ferramenta.nivel || d.ferramenta == Ferramenta.alvo || ((d.p1 ?? 0) - pr).abs() > tol) continue;
      return d.ferramenta == f
          ? 'Você já tem ${f.rotulo.toLowerCase()} nessa zona. Duas linhas do mesmo tipo juntas não somam.'
          : 'Essa zona já tem ${d.ferramenta.rotulo.toLowerCase()}. Linhas de tipos diferentes no mesmo lugar se anulam.';
    }
    return null;
  }

  /// Linha confirmada soma, linha errada desconta o mesmo valor; a distância só rende até 2 ATR. O rompimento desconta também quando o preço nem chega
  /// lá (só o suporte e a resistência ficam de fora da conta nesse caso), e o aviso precisa dizer isso.
  void _avisarPeso(Ferramenta f, double dist) {
    if (_refPreco <= 0) return;
    final plena = max(max(2 * _atr, .016 * _refPreco), .02);
    final pct = (min(dist, plena) / _refPreco * 100).toStringAsFixed(1).replaceAll('.', ',');
    widget.aoAviso?.call(f == Ferramenta.rompimento
        ? 'Se o preço passar da linha: +$pct% de bônus. Se não passar até o fim: −$pct%.'
        : 'Se acertar: +$pct% de bônus. Se errar: −$pct%. Se o preço nem chegar lá, não conta.');
  }

  late List<double?> _mm20 = media(widget.velas, 20), _mm50 = media(widget.velas, 50), _mm200 = media(widget.velas, 200);

  @override
  void didUpdateWidget(GraficoNativo old) {
    super.didUpdateWidget(old);
    if (old.velas.length != widget.velas.length || (widget.velas.isNotEmpty && old.velas.last.c != widget.velas.last.c)) {
      _mm20 = media(widget.velas, 20);
      _mm50 = media(widget.velas, 50);
      _mm200 = media(widget.velas, 200);
    }
    if (old.ferramenta != widget.ferramenta) {
      _pendente = null;
      _pulso.stop();
    }
  }

  @override
  void dispose() {
    _entrada.dispose();
    _fx.dispose();
    _pulso.dispose();
    super.dispose();
  }

  /// No desenho novo o eixo tem a largura do preço (cripto tem números compridos).
  double get _larguraEixo {
    final u = widget.arte;
    if (u == null || widget.velas.isEmpty) return _eixo;
    final tp = TextPainter(text: TextSpan(text: precoTxt(widget.velas.last.c), style: _estiloEixo(u)), textDirection: TextDirection.ltr)..layout();
    return tp.width + 75 * u;
  }

  /// O eixo do tempo fica embaixo; o desenho novo não tem.
  double get _rodape => widget.arte == null ? 16 : 3 * widget.arte!;

  double get _pw => max(60, _w - _larguraEixo);

  /// Para os testes: quanto sobra de espaço (px) entre o último candle e o eixo de preços, e a largura útil do gráfico.
  @visibleForTesting
  double get margemDireitaPx => _pw - (_x(_n - 1) + _cw / 2);
  @visibleForTesting
  double get larguraUtilPx => _pw;
  int get _n => widget.velas.length;

  void _zoomInicial() {
    final dv = widget.divisor;
    final vis = dv != null ? min(_n, max(30, _n - max(0, dv - 30))) : min(_n, max(40, (_pw / 7).floor()));
    _cw = _pw * (1 - _folga) / (vis + 3);
    _off = max(-3.0, _n - (vis + 3).toDouble());          // o último candle começa a ~72% da largura, com o espaço do futuro à direita
    _iniciado = true;
  }

  void _limita() {
    _cw = _cw.clamp(2.0, 40.0);
    _off = _off.clamp(-3.0, max(-3.0, _n - _pw / _cw * (1 - _folga)));
  }

  (int, int) get _visiveis => (max(0, _off.floor()), min(_n - 1, (_off + _pw / _cw).ceil()));

  (double, double) get _dominio {
    if (_dominioPreso != null) return _dominioPreso!;
    final (i0, i1) = _visiveis;
    var lo = double.infinity, hi = -double.infinity;
    for (var i = i0; i <= i1; i++) {
      lo = min(lo, widget.velas[i].l);
      hi = max(hi, widget.velas[i].h);
    }
    if (!lo.isFinite) return (0, 1);
    final pad = (hi - lo) * 0.08;
    return (lo - (pad == 0 ? hi * 0.01 : pad), hi + (pad == 0 ? hi * 0.01 : pad));
  }

  double _y(double p) {
    final (lo, hi) = _dominio;
    return 4 + (hi - p) / (hi - lo) * (_h - _rodape - 8);
  }

  double _preco(double y) {
    final (lo, hi) = _dominio;
    return hi - (y - 4) / (_h - _rodape - 8) * (hi - lo);
  }

  double _x(num i) => (i - _off) * _cw + _cw / 2;
  /// Maior índice onde se pode tocar ou arrastar um desenho: o último candle mais o espaço do futuro (o servidor aceita índices à frente).
  int get _iMax => _n - 1 + (_pw / _cw * _folga).ceil();
  int _candle(double x) => ((x - _cw / 2) / _cw + _off).round().clamp(0, max(0, _iMax));
  double _r2(double v) => (v * 100).roundToDouble() / 100;

  // ---------------------------------------------------------------- toques
  Future<void> _tocar(Offset p) async {
    final f = widget.ferramenta;
    if (widget.somenteLeitura || f == null || p.dx > _pw) return;
    final pr = _r2(_preco(p.dy));
    if (pr <= 0) return;
    if (f == Ferramenta.apagar) {
      final d = _achar(p);
      if (d == null) {
        widget.aoAviso?.call('Nada para apagar aqui.');
      } else {
        _remover(d);
      }
      return;
    }
    if (_cheio(f)) {
      widget.aoAviso?.call('Limite: até ${_limiteDe(f)} ${f.rotulo.toLowerCase()}${_limiteDe(f) > 1 ? 's' : ''} por estratégia.');
      return;
    }
    if (f.nivel) {
      final motivo = _recusa(f, pr);
      if (motivo != null) {
        HapticFeedback.heavyImpact();
        widget.aoAviso?.call(motivo);
        return;
      }
      _adicionar(Desenho.nivel(f, pr));
      _avisarPeso(f, (pr - _refPreco).abs());
    } else if (f.doisPontos) {
      final i = _candle(p.dx);
      if (_pendente == null) {
        setState(() => _pendente = (i, pr));
        _pulso.repeat(reverse: true);
        HapticFeedback.selectionClick();
        return;
      }
      final (ia, pa) = _pendente!;
      if (f == Ferramenta.tendencia && ia == i) {
        widget.aoAviso?.call('Escolha um candle diferente para o 2º ponto.');
        return;
      }
      _pulso.stop();
      _pendente = null;
      _adicionar(Desenho.dois(f, min(ia, i), ia <= i ? pa : pr, max(ia, i), ia <= i ? pr : pa));
      if (f != Ferramenta.tendencia) {
        final (b, t) = (min(pa, pr), max(pa, pr));                 // a distância da zona é a da borda mais próxima (zero se envolve o preço)
        _avisarPeso(f, b <= _refPreco && _refPreco <= t ? 0 : min((b - _refPreco).abs(), (t - _refPreco).abs()));
      }
    } else if (f == Ferramenta.nota) {
      final i = _candle(p.dx);
      final t = await widget.pedirTexto();
      if (t != null && t.trim().isNotEmpty && mounted) _adicionar(Desenho.nota(i, pr, t.trim()));
    }
  }

  /// Limite por tipo na estratégia (igual ao servidor): 2 suportes, 2 resistências, 1 rompimento.
  int _limiteDe(Ferramenta f) => const {Ferramenta.suporte: 2, Ferramenta.resistencia: 2, Ferramenta.rompimento: 1, Ferramenta.alvo: 2}[f] ?? widget.limite;

  bool _cheio(Ferramenta f) {
    if (f.nivel) return widget.desenhos.where((d) => d.ferramenta == f).length >= _limiteDe(f);
    bool grupo(Desenho d) {
      if (f.nivel) return d.ferramenta.nivel;
      if (f == Ferramenta.zonaAlta || f == Ferramenta.zonaBaixa) return d.ferramenta == Ferramenta.zonaAlta || d.ferramenta == Ferramenta.zonaBaixa;
      return d.ferramenta == f;
    }

    final lim = (f == Ferramenta.zonaAlta || f == Ferramenta.zonaBaixa) ? 3 : (f == Ferramenta.tendencia ? 4 : 6);
    return widget.desenhos.where(grupo).length >= min(lim, widget.limite);
  }

  void _adicionar(Desenho d) {
    HapticFeedback.lightImpact();
    setState(() {
      widget.desenhos.add(d);
      _novo = d;
    });
    _fx.forward(from: 0);
    widget.aoMudar(usouFerramenta: true);
  }

  void _remover(Desenho d) {
    HapticFeedback.mediumImpact();
    setState(() => widget.desenhos.remove(d));
    widget.aoMudar();
  }

  /// O desenho mais perto do dedo (linha horizontal, ponta da tendência, zona ou nota).
  Desenho? _achar(Offset p, {double raio = 22}) {
    Desenho? melhor;
    var bd = raio;
    for (final d in widget.desenhos) {
      double dist;
      if (d.ferramenta.nivel) {
        dist = (_y(d.p1!) - p.dy).abs();
      } else if (d.ferramenta == Ferramenta.tendencia) {
        final x1 = _x(d.i1!), y1 = _y(d.p1!), x2 = _x(d.i2!), y2 = _y(d.p2!);
        final k = (y2 - y1) / ((x2 - x1) == 0 ? 1 : (x2 - x1));
        dist = p.dx < x1 - 10 ? double.infinity : (y1 + k * (p.dx - x1) - p.dy).abs();
      } else if (d.ferramenta == Ferramenta.nota) {
        dist = (Offset(_x(d.i1!), _y(d.p1!)) - p).distance;
      } else {
        final r = Rect.fromLTRB(_x(d.i1!) - _cw / 2, _y(d.p2!), _pw, _y(d.p1!));
        dist = r.inflate(6).contains(p) ? 4 : double.infinity;
      }
      if (dist < bd) {
        bd = dist;
        melhor = d;
      }
    }
    return melhor;
  }

  void _inicioGesto(ScaleStartDetails e) {
    _cw0 = _cw;
    _off0 = _off;
    _foco0 = e.localFocalPoint;
    _arrastando = null;
    if (!widget.somenteLeitura && e.pointerCount == 1 && widget.ferramenta == null && e.localFocalPoint.dx <= _pw) {
      final d = _achar(e.localFocalPoint);
      if (d != null) {
        _arrastando = d;
        _dominioPreso = _dominio;
        _parte = 'tudo';
        if (d.ferramenta.doisPontos) {
          final a = (Offset(_x(d.i1!), _y(d.p1!)) - e.localFocalPoint).distance;
          final b = (Offset(_x(d.i2!), _y(d.p2!)) - e.localFocalPoint).distance;
          if (min(a, b) < 26) _parte = a < b ? 'p1' : 'p2';
        }
        HapticFeedback.selectionClick();
      }
    }
  }

  void _gesto(ScaleUpdateDetails e) {
    setState(() {
      if (e.pointerCount >= 2) {
        _arrastando = null;
        _dominioPreso = null;
        final idx = (_foco0.dx - _cw0 / 2) / _cw0 + _off0;
        _cw = (_cw0 * e.horizontalScale).clamp(2.0, 40.0);
        _off = idx - (e.localFocalPoint.dx - _cw / 2) / _cw;
        _limita();
        return;
      }
      final d = _arrastando;
      if (d != null) {
        final pr = _r2(_preco(e.localFocalPoint.dy));
        if (pr <= 0) return;
        if (d.ferramenta.nivel) {
          d.p1 = pr;
        } else if (_parte == 'p1' || _parte == 'p2') {
          final i = _candle(e.localFocalPoint.dx);
          if (_parte == 'p1') {
            d.i1 = i;
            d.p1 = pr;
          } else {
            d.i2 = i;
            d.p2 = pr;
          }
        } else {
          final dp = _preco(e.localFocalPoint.dy) - _preco(e.localFocalPoint.dy - e.focalPointDelta.dy);
          final di = (e.focalPointDelta.dx / _cw);
          d.p1 = _r2(d.p1! + dp);
          if (d.p2 != null) d.p2 = _r2(d.p2! + dp);
          if (d.i1 != null && di.abs() >= 0.5) {
            final s = di.round();
            d.i1 = (d.i1! + s).clamp(0, _iMax);
            if (d.i2 != null) d.i2 = (d.i2! + s).clamp(0, _iMax);
          }
        }
        return;
      }
      _off = _off0 - (e.localFocalPoint.dx - _foco0.dx) / _cw;
      _limita();
    });
  }

  void _fimGesto(ScaleEndDetails e) {
    final d = _arrastando;
    if (d != null) {
      if (d.ferramenta.doisPontos && d.i1! > d.i2!) {
        final (i, p) = (d.i1!, d.p1!);
        d.i1 = d.i2;
        d.p1 = d.p2;
        d.i2 = i;
        d.p2 = p;
      }
      widget.aoMudar();
    }
    setState(() {
      _arrastando = null;
      _dominioPreso = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, c) {
        _w = c.maxWidth;
        _h = c.maxHeight;
        if (!_iniciado && _w > 100 && _n > 0) _zoomInicial();
        _limita();
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (e) => _tocar(e.localPosition),
          onLongPressStart: (e) {
            if (widget.ferramenta != null || widget.somenteLeitura) return;
            final d = _achar(e.localPosition);
            if (d != null) {
              _remover(d);
              widget.aoAviso?.call('Desenho apagado.');
            }
          },
          onScaleStart: _inicioGesto,
          onScaleUpdate: _gesto,
          onScaleEnd: _fimGesto,
          child: AnimatedBuilder(
            animation: Listenable.merge([_entrada, _fx, _pulso]),
            builder: (ctx, _) => CustomPaint(
              size: Size(_w, _h),
              painter: _Pintor(this),
            ),
          ),
        );
      },
    );
  }
}

TextStyle _estiloEixo(double u) => TextStyle(fontFamily: 'Barlow', fontSize: 40.3 * u, height: 1.2, letterSpacing: 0, fontWeight: FontWeight.w500, color: const Color(0xFF9BACC2));

class _Pintor extends CustomPainter {
  _Pintor(this.g);
  final _GraficoNativoState g;

  Color get _up => g.widget.corAlta ?? (g.widget.arte == null ? const Color(0xFF26D07C) : const Color(0xFF3DB47C));
  Color get _dn => g.widget.corBaixa ?? (g.widget.arte == null ? const Color(0xFFFF4D6D) : const Color(0xFFF24D4A));

  @override
  void paint(Canvas canvas, Size size) {
    if (g._n == 0 || g._cw <= 0) return;
    final w = g.widget;
    final pw = g._pw, h = size.height - g._rodape, u = w.arte;
    final (lo, hi) = g._dominio;
    final (i0, i1) = g._visiveis;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));

    if (u == null) {
    // marca d'água
    _texto(canvas, 'TICKER HUNTER', Offset(pw / 2, h * 0.46), max(18, min(48, pw * 0.1)), const Color(0x12AAC9FF), centro: true, peso: FontWeight.w900);
    _texto(canvas, w.tfNome, Offset(pw / 2, h * 0.46 + max(18, min(48, pw * 0.1)) * 0.8), 12, const Color(0x14AAC9FF), centro: true, peso: FontWeight.w800);
    }

    // grade e eixo de preços
    final passo = _passo((hi - lo) / 5);
    final grade = Paint()
      ..color = u == null ? const Color(0x10FFFFFF) : const Color(0xFF2B4F7F)
      ..strokeWidth = u == null ? 1 : max(1, 3 * u);
    if (u != null) {
      for (var x = pw; x > 20 * u; x -= 146 * u) {
        canvas.drawLine(Offset(x, 0), Offset(x, h), grade);
      }
      canvas.drawLine(Offset(0, h), Offset(pw, h), Paint()
        ..color = const Color(0xFF365E92)
        ..strokeWidth = 4 * u);
    }
    for (var p = (lo / passo).ceil() * passo; p < hi; p += passo) {
      final y = g._y(p);
      canvas.drawLine(Offset(0, y), Offset(pw, y), grade);
      if (u == null) {
        _texto(canvas, precoTxt(p), Offset(pw + 4, y), 10, const Color(0xFFC8D6EE));
      } else if (y > 24 * u && y < h - 24 * u) {
        final tp = TextPainter(text: TextSpan(text: precoTxt(p), style: _estiloEixo(u)), textDirection: TextDirection.ltr)..layout();
        tp.paint(canvas, Offset(pw + 27 * u, y - tp.height / 2));
      }
    }

    // o espaço do futuro: onde os próximos candles vão nascer (na análise, para ajudar a ler e a desenhar; no relatório a partida já acabou)
    if (!w.somenteLeitura && u == null) {
      final x0 = g._x(g._n - 1) + g._cw / 2;
      if (x0 < pw) {
        canvas.drawRect(Rect.fromLTRB(max(0, x0), 0, pw, h), Paint()..color = const Color(0x0AAAC9FF));
        _tracejadaV(canvas, x0, h, const Color(0x66AAC9FF));
        if (pw - x0 > 56) _texto(canvas, 'FUTURO', Offset((x0 + pw) / 2, 13), 10, const Color(0x80AAC9FF), centro: true, peso: FontWeight.w800);
        final yc = g._y(w.velas[g._n - 1].c);          // o preço de agora continua para a frente: de onde o futuro parte
        for (var x = max(0.0, x0); x < pw; x += 10) {
          canvas.drawLine(Offset(x, yc), Offset(min(x + 5, pw), yc), Paint()
            ..color = const Color(0x66FFCD49)
            ..strokeWidth = 1);
        }
      }
    }

    final bw = max(1.0, min(g._cw * 0.7, 14.0));
    final ent = g._entrada.value;

    // volume
    if (w.indicadores.contains('vol')) {
      var mv = 0.0;
      for (var i = i0; i <= i1; i++) {
        mv = max(mv, w.velas[i].v);
      }
      if (mv > 0) {
        for (var i = i0; i <= i1; i++) {
          final v = w.velas[i];
          final hh = v.v / mv * h * 0.16 * _cascata(ent, i, i0, i1);
          canvas.drawRect(Rect.fromLTWH(g._x(i) - bw / 2, h - hh, bw, hh), Paint()..color = (v.alta ? _up : _dn).withValues(alpha: 0.3));
        }
      }
    }

    // candles (entram em cascata da esquerda para a direita ao abrir)
    final dv = w.divisor;
    final ultimoVisivel = dv == null ? w.velas.length - 1 : dv - 1 + ((w.velas.length - dv) * w.revelacao).floor();
    for (var i = i0; i <= i1; i++) {
      final v = w.velas[i];
      final e = _cascata(ent, i, i0, i1);
      if (e <= 0 || i > ultimoVisivel) continue;
      final cor = (v.alta ? _up : _dn).withValues(alpha: e);
      final x = g._x(i);
      final meio = (v.o + v.c) / 2;
      double ajusta(double p) => meio + (p - meio) * e;
      canvas.drawLine(Offset(x, g._y(ajusta(v.h))), Offset(x, g._y(ajusta(v.l))), Paint()
        ..color = cor
        ..strokeWidth = u == null ? 1 : max(1, 3 * u));
      final y1 = g._y(ajusta(max(v.o, v.c))), y2 = g._y(ajusta(min(v.o, v.c)));
      canvas.drawRect(Rect.fromLTWH(x - bw / 2, y1, bw, max(1, y2 - y1)), Paint()..color = cor);
    }

    // onde a partida começou (relatório)
    if (dv != null && dv >= i0 && dv <= i1 + 1) {
      final xd = g._x(dv) - g._cw / 2;
      _tracejadaV(canvas, xd, h, const Color(0x99FFCD49));
      _texto(canvas, 'início da partida', Offset(xd + 4, 12), 9.5, const Color(0xFFFFCD49), peso: FontWeight.w800);
    }

    // médias móveis
    void serie(List<double?> vs, Color cor) {
      final path = Path();
      var aberto = false;
      for (var i = max(0, i0 - 1); i <= i1; i++) {
        final v = vs[i];
        if (v == null) {
          aberto = false;
          continue;
        }
        final o = Offset(g._x(i), g._y(v));
        if (!aberto) {
          path.moveTo(o.dx, o.dy);
          aberto = true;
        } else {
          path.lineTo(o.dx, o.dy);
        }
      }
      canvas.drawPath(path, Paint()
        ..color = cor.withValues(alpha: ent)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6);
    }

    if (w.indicadores.contains('mm20')) serie(g._mm20, const Color(0xFFF7B334));
    if (w.indicadores.contains('mm50')) serie(g._mm50, const Color(0xFF4DA3FF));
    if (w.indicadores.contains('mm200')) serie(g._mm200, const Color(0xFFE6E6F0));

    // último preço
    final ult = w.velas.last;
    final yu = g._y(ult.c);
    _tracejada(canvas, yu, pw, Color(u == null ? 0x66FFFFFF : 0x40FFFFFF), [2, 3]);
    if (u == null) _etiqueta(canvas, precoTxt(ult.c), pw, yu, size.width, const Color(0xFFE9F1FF), const Color(0xFF11254B));

    // desenhos
    final usados = <double>[];
    final etiquetas = <Rect>[];
    for (final d in w.desenhos) {
      final acende = identical(d, g._novo) ? (1 - g._fx.value) : 0.0;
      final arrastando = identical(d, g._arrastando);
      final lw = (u == null ? 2.0 : 5 * u) + 3 * acende + (arrastando ? 1.5 : 0);
      final cor = u == null ? d.cor : _corLinha[d.ferramenta] ?? d.cor;
      if (d.ferramenta.nivel) {
        final y = g._y(d.p1!);
        if (acende > 0) {
          canvas.drawLine(Offset(0, y), Offset(pw, y), Paint()
            ..color = cor.withValues(alpha: 0.35 * acende)
            ..strokeWidth = 12 * acende);
        }
        if (d.ferramenta == Ferramenta.rompimento) {
          _tracejada(canvas, y, pw, cor, u == null ? [8, 4] : [16 * u, 9 * u], largura: lw);
        } else {
          canvas.drawLine(Offset(0, y), Offset(pw, y), Paint()
            ..color = cor
            ..strokeWidth = lw);
        }
        if (u != null) {
          final r = _etiquetaArte(canvas, u, d.ferramenta, y, pw, cor, etiquetas, acende);
          if (d.ferramenta == Ferramenta.rompimento) _setaRompe(canvas, Offset(r.left - 44 * u, y), d.p1! >= g._refPreco, 46 * u, 9 * u, cor);
          continue;
        }
        _etiqueta(canvas, precoTxt(d.p1!), pw, y, size.width, cor, const Color(0xFF0A1C3C));
        final rompe = d.ferramenta == Ferramenta.rompimento;
        final r = _rotulo(canvas, rompe ? 'ROMPE' : d.ferramenta.rotulo.toUpperCase(), y, cor, usados);
        if (rompe) _setaRompe(canvas, Offset(r.right + 13, y), d.p1! >= g._refPreco, 13, 2.6, cor);
        if (!w.somenteLeitura) {
          // alça para arrastar
          canvas.drawCircle(Offset(pw - 14, y), 6 + 2 * acende, Paint()..color = cor);
          _texto(canvas, '↕', Offset(pw - 14, y), 9, const Color(0xFF0A1C3C), centro: true, peso: FontWeight.w900);
        }
      } else if (d.ferramenta == Ferramenta.tendencia) {
        final a = Offset(g._x(d.i1!), g._y(d.p1!)), b = Offset(g._x(d.i2!), g._y(d.p2!));
        final k = (b.dy - a.dy) / ((b.dx - a.dx) == 0 ? 1 : (b.dx - a.dx));
        final fim = Offset(pw, a.dy + k * (pw - a.dx));
        if (acende > 0) {
          canvas.drawLine(a, fim, Paint()
            ..color = cor.withValues(alpha: 0.35 * acende)
            ..strokeWidth = 12 * acende);
        }
        canvas.drawLine(a, fim, Paint()
          ..color = cor
          ..strokeWidth = lw);
        for (final o in [a, b]) {
          canvas.drawCircle(o, 5, Paint()..color = cor);
          canvas.drawCircle(o, 5, Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
        }
      } else if (d.ferramenta == Ferramenta.nota) {
        final o = Offset(g._x(d.i1!), g._y(d.p1!));
        canvas.drawCircle(o, 4 + 3 * acende, Paint()..color = cor);
        final tp = _tp(d.texto ?? '', 11, Colors.white, FontWeight.w700);
        final bx = Rect.fromLTWH(min(o.dx - tp.width / 2 - 6, pw - tp.width - 12), o.dy - 26, tp.width + 12, 18);
        canvas.drawRRect(RRect.fromRectAndRadius(bx, const Radius.circular(7)), Paint()..color = const Color(0xEE29529C));
        tp.paint(canvas, Offset(bx.left + 6, bx.top + 2));
      } else {
        final alta = d.ferramenta == Ferramenta.zonaAlta;
        final r = Rect.fromLTRB(g._x(d.i1!) - g._cw / 2, g._y(d.p2!), pw, g._y(d.p1!));
        canvas.drawRect(r, Paint()..color = cor.withValues(alpha: 0.16 + 0.2 * acende));
        canvas.drawRect(r, Paint()
          ..color = cor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 + 2 * acende);
        _texto(canvas, alta ? '▲ reage para cima' : '▼ reage para baixo', Offset(r.left + 6, r.top + 9), 10, cor, peso: FontWeight.w900);
        for (final o in [Offset(g._x(d.i1!), g._y(d.p1!)), Offset(g._x(d.i2!), g._y(d.p2!))]) {
          canvas.drawCircle(o, 4.5, Paint()..color = cor);
        }
      }
    }

    // selos ✔/✖ do relatório, um a um
    final res = w.resultados;
    if (res != null) {
      for (var k = 0; k < w.desenhos.length && k < res.length; k++) {
        final t = (w.selos * w.desenhos.length - k).clamp(0.0, 1.0);
        if (t <= 0) continue;
        final d = w.desenhos[k];
        Offset o;
        if (d.ferramenta.nivel) {
          o = Offset(pw - 36, g._y(d.p1!));
        } else if (d.ferramenta == Ferramenta.tendencia) {
          o = Offset(g._x(d.i2!) + 14, g._y(d.p2!) - 14);
        } else {
          o = Offset(pw - 16, g._y(d.p2!) + 2);
        }
        final ok = res[k];
        final cor = ok == true ? const Color(0xFF26D07C) : (ok == false ? const Color(0xFFFF4D6D) : const Color(0xFF6CA3FF));
        final esc = t < 1 ? Curves.elasticOut.transform(t) : 1.0;
        canvas.save();
        canvas.translate(o.dx, o.dy);
        canvas.scale(esc);
        canvas.drawCircle(Offset.zero, 13, Paint()..color = cor.withValues(alpha: 0.35));
        canvas.drawCircle(Offset.zero, 10, Paint()..color = cor);
        canvas.drawCircle(Offset.zero, 10, Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
        _texto(canvas, ok == true ? '✔' : (ok == false ? '✖' : '!'), Offset.zero, 12, Colors.white, centro: true, peso: FontWeight.w900);
        canvas.restore();
      }
    }

    // 1º ponto de tendência/zona esperando o 2º (pulsa)
    final pd = g._pendente;
    if (pd != null && w.ferramenta != null) {
      final o = Offset(g._x(pd.$1), g._y(pd.$2));
      final v = g._pulso.value;
      canvas.drawCircle(o, 8 + 8 * v, Paint()..color = w.ferramenta!.cor.withValues(alpha: 0.35 * (1 - v)));
      canvas.drawCircle(o, 6, Paint()..color = w.ferramenta!.cor);
    }

    if (u != null) {
      canvas.restore();
      return;
    }

    // eixo do tempo (gráfico diário: número do pregão)
    final diario = w.tfNome == '1 dia';
    final gap = max(1, (70 / g._cw).round());
    for (var i = (g._off / gap).ceil() * gap; i <= i1; i += gap) {
      if (i < 0) continue;
      final x = g._x(i);
      if (x < 14 || x > pw - 14) continue;
      final v = w.velas[i];
      final dt = w.datas;
      final rot = dt != null && i < dt.length ? dt[i] : (diario ? 'Pregão ${v.d ?? i + 1}' : '${v.d != null ? 'D${v.d} ' : ''}${v.t}');
      _texto(canvas, rot, Offset(x, size.height - 7), 9, const Color(0xFFA3B6D4), centro: true);
    }
    canvas.restore();
  }

  static const _corLinha = {Ferramenta.suporte: Color(0xFF3FB67D), Ferramenta.resistencia: Color(0xFFE24C4C), Ferramenta.rompimento: Color(0xFFDCA93F)};
  static const _fundoEtiqueta = {Ferramenta.suporte: Color(0xFF2B7855), Ferramenta.resistencia: Color(0xFF8C3536), Ferramenta.rompimento: Color(0xFFA88A2C)};

  /// O nome da linha na ponta direita; se já houver uma etiqueta ali, esta vai para o lado.
  Rect _etiquetaArte(Canvas c, double u, Ferramenta f, double y, double pw, Color cor, List<Rect> outras, double acende) {
    final tp = _tp2(f == Ferramenta.rompimento ? 'Rompe' : f.rotulo, 34.6 * u);
    var r = Rect.fromLTWH(pw - 10 * u - tp.width - 36 * u, y - 28 * u, tp.width + 36 * u, 56 * u);
    for (var k = 0; k < outras.length; k++) {
      for (final o in outras) {
        if (o.overlaps(r)) r = r.shift(Offset(o.left - 8 * u - r.right, 0));
      }
    }
    outras.add(r);
    final rr = RRect.fromRectAndRadius(r.inflate(6 * u * acende), Radius.circular(12 * u));
    c.drawRRect(rr, Paint()..color = _fundoEtiqueta[f] ?? cor);
    c.drawRRect(rr, Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u);
    tp.paint(c, Offset(r.left + 18 * u, y - tp.height / 2));
    return r;
  }

  /// A seta do rompimento atravessa a linha para o lado que o preço precisa passar: acima do preço de partida é para cima, abaixo é para baixo.
  void _setaRompe(Canvas c, Offset o, bool sobe, double meia, double larg, Color cor) {
    final s = sobe ? -1.0 : 1.0, ponta = Offset(o.dx, o.dy + s * meia), aba = meia * .5;
    final p = Path()
      ..moveTo(o.dx, o.dy - s * meia * .8)
      ..lineTo(ponta.dx, ponta.dy)
      ..moveTo(o.dx - aba, ponta.dy - s * aba)
      ..lineTo(ponta.dx, ponta.dy)
      ..lineTo(o.dx + aba, ponta.dy - s * aba);
    for (final (l, k) in [(larg * 1.9, const Color(0xFF14316A)), (larg, cor)]) {
      c.drawPath(p, Paint()
        ..color = k
        ..style = PaintingStyle.stroke
        ..strokeWidth = l
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);
    }
  }

  TextPainter _tp2(String t, double s) => TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Barlow', fontSize: s, height: 1.2, letterSpacing: 0, fontWeight: FontWeight.w500, color: Colors.white)), textDirection: TextDirection.ltr)..layout();

  double _cascata(double ent, int i, int i0, int i1) {
    if (ent >= 1) return 1;
    final pos = i1 == i0 ? 1.0 : (i - i0) / (i1 - i0);
    return ((ent * 1.6 - pos * 0.6)).clamp(0.0, 1.0);
  }

  double _passo(double r) {
    final e = pow(10, (log(r) / ln10).floor()).toDouble(), f = r / e;
    return (f < 1.5 ? 1 : f < 3.5 ? 2 : f < 7.5 ? 5 : 10) * e;
  }

  void _tracejada(Canvas c, double y, double ate, Color cor, List<double> d, {double largura = 1}) {
    final p = Paint()
      ..color = cor
      ..strokeWidth = largura;
    var x = 0.0;
    var k = 0;
    while (x < ate) {
      final l = d[k % 2];
      if (k.isEven) c.drawLine(Offset(x, y), Offset(min(ate, x + l), y), p);
      x += l;
      k++;
    }
  }

  void _tracejadaV(Canvas c, double x, double ate, Color cor) {
    final p = Paint()
      ..color = cor
      ..strokeWidth = 1.5;
    for (var y = 0.0; y < ate; y += 9) {
      c.drawLine(Offset(x, y), Offset(x, min(ate, y + 5)), p);
    }
  }

  void _etiqueta(Canvas c, String t, double pw, double y, double w, Color fundo, Color letra) {
    final r = Rect.fromLTWH(pw + 1, y - 8, w - pw - 1, 16);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), Paint()..color = fundo);
    _texto(c, t, Offset(pw + 4, y), 10, letra, peso: FontWeight.w800);
  }

  Rect _rotulo(Canvas c, String t, double y, Color cor, List<double> usados) {
    var yy = y;
    for (var k = 0; k < 10 && usados.any((u) => (u - yy).abs() < 17); k++) {
      yy += 17;
    }
    usados.add(yy);
    final tp = _tp(t, 9.5, const Color(0xFF0A1C3C), FontWeight.w900);
    final r = Rect.fromLTWH(4, yy - 8, tp.width + 10, 16);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), Paint()..color = cor);
    tp.paint(c, Offset(9, yy - tp.height / 2));
    return r;
  }

  TextPainter _tp(String t, double s, Color cor, FontWeight peso) =>
      TextPainter(text: TextSpan(text: t, style: TextStyle(fontSize: s, color: cor, fontWeight: peso)), textDirection: TextDirection.ltr)..layout();

  void _texto(Canvas c, String t, Offset o, double s, Color cor, {bool centro = false, FontWeight peso = FontWeight.w500}) {
    final tp = _tp(t, s, cor, peso);
    tp.paint(c, Offset(centro ? o.dx - tp.width / 2 : o.dx, o.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
