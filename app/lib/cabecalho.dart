import 'dart:math' show max, pi, sin;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'animacoes.dart' show Conta, Pressionavel, Salta;
import 'api.dart';
import 'ds.dart' show dsAlturaMenu;
import 'efeitos_home.dart';
import 'moedas_voando.dart';
import 'navegacao.dart' show saldoMudou;
import 'pecas_ouro.dart' show barlow, escalaArte, ouroLetra;
import 'personagem/aro_vip.dart';
import 'personagem/personagem.dart';
import 'som.dart';
import 'treino/alvos.dart';

/// O cabeçalho das telas de dentro das abas: o mesmo da tela inicial, no mesmo lugar e do mesmo tamanho.
class Cabecalho extends StatefulWidget {
  const Cabecalho({super.key, required this.api, this.aoTocar});
  final Api api;

  /// perfil, carteira, loja, mensagens ou config.
  final void Function(String)? aoTocar;

  @override
  State<Cabecalho> createState() => CabecalhoState();
}

/// Nível, moedas e ranking já trazidos pela tela de abertura: o cabeçalho abre preenchido (depois se atualiza sozinho).
Map<String, dynamic>? euInicial;

/// Último saldo T\$ conhecido (a Batalha e o topo das abas dividem): o topo nunca volta a mostrar "—" por uma leitura lenta.
Object? patrimonioConhecido;

/// O clã e as mensagens novas, lidos pela tela inicial: as outras telas mostram os mesmos.
final claDoTopo = ValueNotifier<String?>(null);
final mensagensDoTopo = ValueNotifier<int>(0);

/// Relê quantas mensagens novas há.
Future<void> lerMensagensDoTopo(Api api) => api.get('/mensagens/contagem').then((r) => mensagensDoTopo.value = (r['n'] as num?)?.toInt() ?? 0).catchError((_) => mensagensDoTopo.value);

class CabecalhoState extends State<Cabecalho> {
  Map<String, dynamic>? _eu = euInicial;
  Object? _patrimonio = patrimonioConhecido;
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    atualizar();
    saldoMudou.addListener(atualizar);
  }

  @override
  void dispose() {
    saldoMudou.removeListener(atualizar);
    super.dispose();
  }

  /// Relê nível, moedas e saldo (ao abrir a tela e quando outra tela pede).
  Future<void> atualizar() async {
    final cart = widget.api.get('/trade/saldo').then<Object?>((r) => r['saldo']).catchError((_) => null);
    try {
      final r = await widget.api.get('/eu');
      final p = await cart;
      if (mounted) {
        setState(() {
          _eu = r;
          if (p != null) _patrimonio = patrimonioConhecido = p;
          _falhou = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _falhou = true);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, cs) {
        final (v, topo) = medidaTopo(context, cs.maxWidth, MediaQuery.sizeOf(context).height);
        return MediaQuery.withNoTextScaling(
          child: Container(
            color: const Color(0xFF0C1929),
            height: topo + (40 + alturaTopo + 16) * v,
            alignment: Alignment.topCenter,
            padding: EdgeInsets.only(top: topo + 40 * v),
            child: SizedBox(
              width: 1125 * v,
              height: alturaTopo * v,
              child: ListenableBuilder(
                listenable: Listenable.merge([claDoTopo, mensagensDoTopo]),
                builder: (_, __) => TopoJogador(
                  v: v,
                  eu: _eu ?? const {},
                  cla: claDoTopo.value,
                  saldo: _patrimonio is num ? _patrimonio as num : null,
                  mensagens: mensagensDoTopo.value,
                  aoTocar: (id) => _falhou && id == 'perfil' ? atualizar() : widget.aoTocar?.call(id),
                ),
              ),
            ),
          ),
        );
      });
}

const contornoHud = [
  Shadow(color: Color(0xFF07112E), offset: Offset(1.2, 1.2)),
  Shadow(color: Color(0xFF07112E), offset: Offset(-1.2, 1.2)),
  Shadow(color: Color(0xFF07112E), offset: Offset(1.2, -1.2)),
  Shadow(color: Color(0xFF07112E), offset: Offset(-1.2, -1.2)),
  Shadow(color: Color(0x99000000), offset: Offset(0, 2.5), blurRadius: 2),
];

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
const alturaInicio = 1850.0, alturaTopo = 200.0;

/// O tamanho na tela de 1 ponto da arte da tela inicial e onde ela começa. A barra do sistema entra na folga que a arte tem em cima do rosto.
/// Em tela baixa tudo diminui junto até 80%; daí em diante a tela inicial rola.
(double v, double topo) medidaTopo(BuildContext context, double larg, double alt) {
  final cheio = escalaArte(larg) * 1449 / 1125, barra = MediaQuery.paddingOf(context).top;
  double topo(double v) => max(0.0, barra - 34 * v);
  final v = ((alt - dsAlturaMenu(context, larg) - topo(cheio)) / alturaInicio).clamp(cheio * .8, cheio);
  return (v, topo(v));
}

/// O topo do jogo: rosto, nome, nível e clã, T\$, TC, mensagens e configurações. O mesmo na tela inicial e nas telas de dentro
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

  static const _claro = Color(0xFFF1F4F7), _cinza = Color(0xFFB4BECA);

  @override
  Widget build(BuildContext context) {
    Widget em(double a, double b, double larg, double al, Widget f) => Positioned(left: a * v, top: b * v, width: larg * v, height: al * v, child: f);
    return Stack(clipBehavior: Clip.none, children: [
      em(34, 0, 588, 200, _jogador()),
      em(630, 17, 268, 80, _dinheiro()),
      em(630, 103, 268, 80, Alvo(id: 'cab_moedas', child: _tc())),
      em(904, 40, 100, 120, _icone('mensagens', 'Mensagens', aviso: mensagens > 0)),
      em(1006, 40, 100, 120, _icone('config', 'Configurações', arte: 'engrenagem')),
    ]);
  }

  Widget _toque(String id, String nome, Widget filho, {Key? key}) => Semantics(button: true, label: nome, child: Pressionavel(key: key ?? Key('home_$id'), aoTocar: () => aoTocar(id), child: filho));

  Widget _jogador() {
    final p = (eu['perfil'] as Map?) ?? const {}, cfg = personagemDe(p['personagem']), n = eu['nivel'] as Map?;
    // sem fundo escolhido, o círculo fica azul-claro: o dourado se misturaria com o aro
    final rosto = {...cfg, if (cfg['fundo'] == 'auto') 'fundo': 'ceu'};
    final nome = '${p['nome'] ?? p['usuario'] ?? ''}'.trim();
    Widget linha(String t, TextStyle e, {Key? key}) => FittedBox(fit: BoxFit.scaleDown, child: Text(t, key: key, maxLines: 1, style: e));
    return _toque(
        'perfil',
        'Meu Perfil',
        Row(children: [
          SizedBox(width: 5 * v),
          SizedBox.square(
            dimension: 190 * v,
            child: AroVip(
              de: cfg,
              child: CustomPaint(
                painter: _Aro(v),
                child: Padding(padding: EdgeInsets.all(7 * v), child: ClipOval(child: Transform.scale(scale: 1.16, child: PersonagemFigura(cfg: rosto, tamanho: 176 * v, busto: true)))),
              ),
            ),
          ),
          SizedBox(width: 24 * v),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              linha(nome.isEmpty ? 'Jogador' : nome, barlow(54 * v, forte: true, cor: _claro)),
              linha('Nível ${n?['nivel'] ?? '—'}', barlow(38 * v, cor: ouroLetra), key: const Key('home_nivel')),
              if (cla != null) linha('$cla', barlow(33 * v, cor: _cinza), key: const Key('home_cla')),
            ]),
          ),
        ]),
        key: const Key('home_avatar'));
  }

  Widget _saldo(String arte, double larg, double esq, Widget numero, {bool mais = false}) => Stack(children: [
        Positioned(
          left: 40 * v,
          right: 4 * v,
          top: 7 * v,
          bottom: 7 * v,
          child: DecoratedBox(decoration: BoxDecoration(color: const Color(0xD9142E40), borderRadius: BorderRadius.circular(33 * v), border: Border.all(color: const Color(0xFF26495A), width: 2 * v))),
        ),
        Positioned(left: esq * v, width: larg * v, top: 2 * v, bottom: 2 * v, child: Image.asset('assets/moedas/$arte.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        Positioned(left: 106 * v, right: (mais ? 68 : 20) * v, top: 8 * v, bottom: 8 * v, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: numero))),
        if (mais) Positioned(right: 14 * v, top: 16 * v, width: 48 * v, height: 48 * v, child: CustomPaint(painter: _Mais(v * 1.2))),
      ]);

  TextStyle get _numero => barlow(44 * v, forte: true, cor: const Color(0xFFF4D592));

  Widget _dinheiro() => _toque('carteira', 'Saldo', _saldo('ts', 98, 4, SaldoAnimado(valor: saldo, estilo: _numero)), key: const Key('home_ts'));

  Widget _tc() => _toque('loja', 'TickerCoins',
      _saldo('tc', 76, 24, eu['moedas'] is num ? Conta(eu['moedas'] as num, doZero: false, builder: (n) => Text(inteiroHud(n.round()), style: _numero)) : Text('—', style: _numero), mais: true),
      key: const Key('home_tc'));

  Widget _icone(String id, String nome, {String? arte, bool aviso = false}) => _toque(
      id,
      nome,
      Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Image.asset('assets/inicio/${arte ?? id}.webp', height: 74 * v, filterQuality: FilterQuality.medium),
        if (aviso) Positioned(right: 6 * v, top: 14 * v, child: KeyedSubtree(key: Key('home_${id}_aviso'), child: PontoAviso(v * 1.2))),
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
    c.drawCircle(m, s.width / 2, _deg(a, const [Color(0xFFF0D08A), Color(0xFFC49A54)]));
    final p = Paint()..color = const Color(0xFF16283A);
    for (final (l, h) in [(20.0, 4.6), (4.6, 20.0)]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: m, width: l * v, height: h * v), Radius.circular(2 * v)), p);
    }
  }

  @override
  bool shouldRepaint(_Mais o) => o.v != v;
}

/// O aro fino de ouro do rosto.
class _Aro extends CustomPainter {
  const _Aro(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    c.drawCircle(a.center, s.width / 2, _deg(a, const [Color(0xFFF2D693), Color(0xFFBE9450)]));
    c.drawCircle(a.center, s.width / 2 - 4.5 * v, Paint()..color = const Color(0xFF0B1626));
  }

  @override
  bool shouldRepaint(_Aro o) => o.v != v;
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
                TextSpan(text: inteiroHud(v), style: e.copyWith(color: Color.lerp(e.color ?? Colors.white, const Color(0xFF7CFFB0), brilho))),
              ]),
              style: TextStyle(fontWeight: FontWeight.w900, shadows: [...contornoHud, if (brilho > 0) Shadow(color: const Color(0xFF3DFFA0).withValues(alpha: brilho), blurRadius: 14)]),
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
