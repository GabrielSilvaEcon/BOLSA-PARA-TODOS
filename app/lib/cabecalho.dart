import 'dart:convert';
import 'dart:math' show max, min, pi, sin;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'animacoes.dart' show Conta, Pressionavel, Salta;
import 'corpo_inteiro.dart' show CorpoDanca, alturaDaCabeca, posesDanca;
import 'ds.dart' show dsAlturaMenu;
import 'efeitos_home.dart';
import 'estilo_toon.dart';
import 'moedas_voando.dart';
import 'pecas_ouro.dart' show escalaArte;
import 'personagem/cenario.dart' show MiniCenario;
import 'personagem/personagem.dart';
import 'som.dart';
import 'treino/alvos.dart';

/// Último saldo T\$ conhecido (a Batalha e o topo das abas dividem): o topo nunca volta a mostrar "—" por uma leitura lenta.
Object? patrimonioConhecido;

/// 1234 vira "1.234".
String inteiroHud(num v) {
  final s = v.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// Altura da arte da tela inicial, do topo até o menu, e a do cabeçalho, em pontos da arte (1125 de largura).
const alturaInicio = 1818.0, alturaTopo = 200.0;

/// O tamanho na tela de 1 ponto da arte da tela inicial e onde ela começa. A barra do sistema entra na folga que a arte tem em cima do rosto.
/// Em tela baixa tudo diminui junto até 80%; daí em diante a tela inicial rola.
(double v, double topo) medidaTopo(BuildContext context, double larg, double alt) {
  final cheio = escalaArte(larg) * 1449 / 1125, barra = MediaQuery.paddingOf(context).top;
  double topo(double v) => max(0.0, barra - 34 * v);
  final v = ((alt - dsAlturaMenu(context, larg) - topo(cheio)) / alturaInicio).clamp(cheio * .8, cheio);
  return (v, topo(v));
}

/// O topo do jogo: rosto, nome, nível e clã, T\$, TC, mensagens e configurações. Só na tela inicial: as outras têm o topo próprio
/// (1125 x [alturaTopo] pontos da arte; `v` é o tamanho de 1 ponto).
class TopoJogador extends StatelessWidget {
  const TopoJogador({super.key, required this.v, required this.eu, this.cla, this.saldo, this.mensagens = 0, required this.aoTocar});
  final double v;

  /// Resposta de `/eu` (vazia enquanto chega).
  final Map eu;
  final Object? cla;
  final num? saldo;
  final int mensagens;

  /// perfil, carteira, loja, mensagens ou config.
  final void Function(String) aoTocar;

  @override
  Widget build(BuildContext context) {
    Widget em(double a, double b, double larg, double al, Widget f) => Positioned(left: a * v, top: b * v, width: larg * v, height: al * v, child: f);
    return Stack(clipBehavior: Clip.none, children: [
      em(20, -4, 1085, 204, _jogador()),
      em(238, 110, 282, 84, _dinheiro()),
      em(536, 110, 352, 84, Alvo(id: 'cab_moedas', child: _tc())),
      em(900, 98, 102, 104, _icone('mensagens', 'Mensagens', aviso: mensagens > 0)),
      em(1006, 98, 102, 104, _icone('config', 'Configurações')),
    ]);
  }

  Widget _toque(String id, String nome, Widget filho, {Key? key}) => Semantics(button: true, label: nome, child: Pressionavel(key: key ?? Key('home_$id'), aoTocar: () => aoTocar(id), child: filho));

  Widget _jogador() {
    final p = (eu['perfil'] as Map?) ?? const {}, cfg = personagemDe(p['personagem']), n = eu['nivel'] as Map?;
    final nome = '${p['nome'] ?? p['usuario'] ?? ''}'.trim();
    return _toque(
        'perfil',
        'Meu Perfil',
        Stack(clipBehavior: Clip.none, children: [
          // solto na frente do cenário, sem círculo: a cabeça e os ombros, cortados pela prateleira dourada
          Positioned(left: -40 * v, top: -160 * v, width: 250 * v, height: 358 * v, child: ClipRect(child: Stack(clipBehavior: Clip.none, children: [_busto(cfg)]))),
          Positioned(
            left: 218 * v,
            right: 0,
            top: 0,
            height: 62 * v,
            child: Row(children: [
              Flexible(child: TextoToon(nome.isEmpty ? 'Jogador' : nome, tam: 54 * v, alinha: Alignment.centerLeft)),
              SizedBox(width: 12 * v),
              if (n != null) SizedBox(width: 84 * v, child: OverflowBox(maxHeight: 100 * v, child: EscudoNivel(key: const Key('home_nivel'), nivel: (n['nivel'] as num?)?.toInt() ?? 1, larg: 84 * v))),
            ]),
          ),
          if (cla != null) Positioned(left: 218 * v, right: 300 * v, top: 62 * v, height: 40 * v, child: TextoToon('$cla', key: const Key('home_cla'), tam: 34 * v, cor: ouroToon, alinha: Alignment.centerLeft)),
        ]),
        key: const Key('home_avatar'));
  }

  /// O corpo de braços cruzados até o peito. Quem usa peça alta na cabeça encolhe um pouco, para não chegar na hora do celular.
  Widget _busto(Map<String, String> cfg) {
    final p = posesDanca[3], k = min(.54, 244 / (alturaDaCabeca(cfg) - p.rosto.dy + _peito));
    return Positioned(
      left: (140 - p.rosto.dx * k) * v,
      top: (358 - _peito * k) * v,
      width: p.larg * k * v,
      height: p.alt * k * v,
      child: CorpoDanca(3, caraDele: true, avatar: 'pg:${jsonEncode(cfg)}'),
    );
  }

  /// Até onde o corpo aparece, em pontos da pose.
  static const _peito = 124.0;

  Widget _saldo(String arte, double larg, Widget numero, {bool mais = false}) => Stack(clipBehavior: Clip.none, children: [
        Positioned(left: 34 * v, right: (mais ? 12 : 0) * v, top: 4 * v, bottom: 4 * v, child: CaixaToon(u: v, raio: 26, borda: 5, volume: 4, fundo: const [Color(0xFF1D3A66), Color(0xFF24467A)])),
        Positioned(left: -4 * v, width: larg * v, top: -8 * v, bottom: -8 * v, child: Image.asset('assets/moedas/$arte.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        Positioned(left: (larg - 2) * v, right: (mais ? 76 : 16) * v, top: 14 * v, bottom: 16 * v, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: numero))),
        if (mais) Positioned(right: 0, top: 8 * v, width: 68 * v, height: 68 * v, child: CustomPaint(painter: _Mais(v))),
      ]);

  TextStyle get _numero => letraToon(44 * v);

  Widget _dinheiro() => _toque('carteira', 'Saldo', _saldo('ts', 112, SaldoAnimado(valor: saldo, estilo: _numero)), key: const Key('home_ts'));

  Widget _tc() => _toque('loja', 'TickerCoins',
      _saldo('tc', 92, eu['moedas'] is num ? Conta(eu['moedas'] as num, doZero: false, builder: (n) => Text(inteiroHud(n.round()), style: _numero)) : Text('—', style: _numero), mais: true),
      key: const Key('home_tc'));

  Widget _icone(String id, String nome, {bool aviso = false}) => _toque(
      id,
      nome,
      Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Image.asset('${pastaToon}$id.webp', width: 94 * v, filterQuality: FilterQuality.medium),
        if (aviso) Positioned(right: 0, top: 0, child: KeyedSubtree(key: Key('home_${id}_aviso'), child: PontoAviso(v * 1.3))),
      ]));
}

/// Bolinha vermelha de "tem coisa nova".
class PontoAviso extends StatelessWidget {
  const PontoAviso(this.v, {super.key});
  final double v;
  @override
  Widget build(BuildContext context) => Salta(child: Container(width: 21 * v, height: 21 * v, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF2484E))));
}

Paint _deg(Rect a, List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);

class _Mais extends CustomPainter {
  const _Mais(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s, m = a.center;
    final r = s.width / 2;
    c.drawCircle(m, r, Paint()..color = contornoMarrom);
    c.drawCircle(m, r - 4 * v, _deg(a, const [Color(0xFFFFE59A), Color(0xFFD98F22)]));
    c.drawCircle(m, r - 9 * v, _deg(a, const [Color(0xFFFFCB4D), Color(0xFFF2A526)]));
    void cruz(double folga, Color cor) {
      for (final (l, h) in [(32.0, 9.0), (9.0, 32.0)]) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: m, width: (l + folga) * v, height: (h + folga) * v), Radius.circular(3 * v)), Paint()..color = cor);
      }
    }

    cruz(8, const Color(0xFF7A4410));
    cruz(0, Colors.white);
  }

  @override
  bool shouldRepaint(_Mais o) => o.v != v;
}

/// O cenário que a pessoa escolheu no perfil, atrás do topo da tela inicial. Embaixo, a faixa azul onde ficam os saldos e a prateleira dourada que
/// fecha o topo: assim o cenário não se mistura com a sala da arena. `v` é o tamanho de 1 ponto da arte.
class CenarioTopo extends StatelessWidget {
  const CenarioTopo({super.key, required this.eu, required this.v});
  final Map eu;
  final double v;

  @override
  Widget build(BuildContext context) {
    final p = (eu['perfil'] as Map?)?['personagem'];
    return IgnorePointer(
      child: Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xFF1B3050)),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: 76 * v,
          child: ClipRect(
            child: Stack(fit: StackFit.expand, children: [
              if (eu['perfil'] != null) MiniCenario(personagemDe(p)['cenario']!, rosto: const SizedBox.shrink()), // ainda chegando: não pisca o cenário de outra pessoa
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF2B5088), Color(0xF5264879), Color(0xB31B355E), Color(0x260E1C36)], stops: [0, .2, .46, .82]))),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x800E1C36), Color(0x000E1C36)], stops: [0, .4]))),
            ]),
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 76 * v, height: 5 * v, child: const ColoredBox(color: contornoAzul)),
        // a luz atrás do avatar: cobre a emenda da faixa e destaca a jaqueta escura
        Positioned(
          left: -130 * v,
          bottom: -170 * v,
          width: 500 * v,
          height: 500 * v,
          child: const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0xFF6FA6E6), Color(0xF25288CC), Color(0x993A69A8), Color(0x002B5088)], stops: [0, .34, .64, 1]))),
        ),
        Positioned(left: 0, right: 0, bottom: 0, height: 22 * v, child: PrateleiraToon(u: v)),
      ]),
    );
  }
}

/// Um cenário fechado embaixo por um fio dourado levemente curvo (o topo da tela inicial e o do Meu Perfil). `curva` = quanto os cantos sobem.
class FaixaCenario extends StatelessWidget {
  const FaixaCenario({super.key, required this.v, required this.child, this.curva = 16});
  final double v, curva;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SombraFaixa(v, curva),
        foregroundPainter: _FioFaixa(v, curva),
        child: ClipPath(clipper: _CorteFaixa(v, curva), child: child),
      );
}

/// A borda de baixo: mais funda no meio, o espelho do menu.
Path _borda(Size s, double v, double curva, [double d = 0]) => Path()
  ..moveTo(0, s.height - (curva + d) * v)
  ..quadraticBezierTo(s.width / 2, s.height + (curva - 10 - d) * v, s.width, s.height - (curva + d) * v);

Path _cheio(Size s, double v, double curva) => _borda(s, v, curva)
  ..lineTo(s.width, 0)
  ..lineTo(0, 0)
  ..close();

class _CorteFaixa extends CustomClipper<Path> {
  const _CorteFaixa(this.v, this.curva);
  final double v, curva;
  @override
  Path getClip(Size s) => _cheio(s, v, curva);
  @override
  bool shouldReclip(_CorteFaixa o) => o.v != v || o.curva != curva;
}

class _SombraFaixa extends CustomPainter {
  const _SombraFaixa(this.v, this.curva);
  final double v, curva;
  @override
  void paint(Canvas c, Size s) => c.drawPath(_cheio(s, v, curva).shift(Offset(0, 10 * v)), Paint()..color = const Color(0xB3030C24)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * v));
  @override
  bool shouldRepaint(_SombraFaixa o) => o.v != v || o.curva != curva;
}

class _FioFaixa extends CustomPainter {
  const _FioFaixa(this.v, this.curva);
  final double v, curva;
  @override
  void paint(Canvas c, Size s) {
    Paint fio(Color cor, double l) => Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = l * v;
    c.drawPath(_borda(s, v, curva, 7), fio(const Color(0xFF1E4684), 5));
    c.drawPath(_borda(s, v, curva, 2), fio(const Color(0xFFC79A4B), 5));
  }

  @override
  bool shouldRepaint(_FioFaixa o) => o.v != v || o.curva != curva;
}

/// Valor em T\$ do cabeçalho. Quando sobe (lucro de partida), conta do valor antigo até o novo, brilha em verde e mostra "+T\$ X" subindo.
/// O último valor visto fica guardado entre as telas: voltar da partida para a Home já anima a diferença.
num? _ultimoSaldoHud;

class SaldoAnimado extends StatefulWidget {
  const SaldoAnimado({super.key, required this.valor, required this.estilo});
  final num? valor;

  final TextStyle estilo;
  @override
  State<SaldoAnimado> createState() => _SaldoAnimadoState();
}

class _SaldoAnimadoState extends State<SaldoAnimado> with SingleTickerProviderStateMixin {
  // primeiro as moedas voam até aqui (35% do tempo), depois o número conta
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..addListener(_chegou);
  num _de = 0, _para = 0, _ganho = 0;
  bool _voar = false, _tocou = true;
  static const _chegada = 0.35;

  // cada moeda que chega faz "plim" (3 toques em sequência), não só um no começo
  int _toques = 0;
  static const _marcas = [_chegada, 0.43, 0.51, 0.60];
  void _chegou() {
    if (_tocou) return;
    while (_toques < _marcas.length && _c.value >= _marcas[_toques]) {
      _toques++;
      Som.tocar('moeda');
      if (_toques == 1) HapticFeedback.lightImpact();
    }
    if (_toques >= _marcas.length) _tocou = true;
  }

  @override
  void initState() {
    super.initState();
    _receber(widget.valor);
  }

  @override
  void didUpdateWidget(SaldoAnimado old) {
    super.didUpdateWidget(old);
    if (widget.valor != old.valor) _receber(widget.valor);
  }

  void _receber(num? v) {
    if (v == null) return;
    final antes = _ultimoSaldoHud;
    _ultimoSaldoHud = v;
    if (antes != null && v > antes + 0.5) {
      _de = antes;
      _para = v;
      _ganho = v - antes;
      _voar = !Efeitos.reduzidos.value;
      _tocou = false;
      _toques = 0;
      _c.forward(from: 0);
    } else {
      _de = _para = v;
      _ganho = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estilo;
    if (widget.valor == null) return Text('—', style: e);
    // moedas voando: só quando esta tela está à vista (coberta pela partida, o relógio dela fica parado e as moedas esperam)
    if (_voar && TickerMode.of(context)) {
      _voar = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) moedasVoando(context);
      });
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = Curves.easeOutCubic.transform(const Interval(_chegada, 1).transform(_c.value));
        final anim = _c.isAnimating;
        final v = _de + (_para - _de) * t;
        final brilho = anim ? (1 - (2 * _c.value - 1).abs()) : 0.0;
        // "pulo" do número quando as moedas chegam
        final pulo = anim && _c.value >= _chegada ? sin(((_c.value - _chegada) / 0.3).clamp(0.0, 1.0) * pi) : 0.0;
        final ganhoTxt = _ganho.toStringAsFixed(2).replaceAll('.', ',');
        return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Transform.scale(
            scale: 1 + 0.28 * pulo,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: inteiroHud(v), style: e.copyWith(color: Color.lerp(e.color ?? Colors.white, const Color(0xFF7CFFB0), brilho), shadows: [if (brilho > 0) Shadow(color: const Color(0xFF3DFFA0).withValues(alpha: brilho), blurRadius: 14), ...?e.shadows])),
              ]),
            ),
          ),
          // "+T$ 8,80" aparece embaixo do saldo (por cima ficava fora da tela) e sobe até ele
          if (anim && _ganho > 0 && _c.value >= _chegada * 0.8)
            Positioned(
              top: 30 - 14 * ((_c.value - _chegada * 0.8) / (1 - _chegada * 0.8)),
              child: Opacity(
                opacity: (_c.value < 0.85 ? 1.0 : (1 - _c.value) / 0.15).clamp(0.0, 1.0),
                child: Container(
                  key: const Key('saldo_ganho'),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xE60B3A24),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFF3DFFA0), width: 1.4),
                    boxShadow: const [BoxShadow(color: Color(0x993DFFA0), blurRadius: 12)],
                  ),
                  child: Text('+T\$ $ganhoTxt', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF7CFFB0))),
                ),
              ),
            ),
        ]);
      },
    );
  }
}
