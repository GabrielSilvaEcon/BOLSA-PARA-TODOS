import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'api.dart';
import 'cla/cla_casa.dart';
import 'cla/cla_tema.dart' show ClaTema, aviso;
import 'efeitos_home.dart' show Efeitos;
import 'perfil_jogador.dart' show abrirPerfilJogador;
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'social.dart' show BotaoLiso, CartaoAmigo, CorLisa;
import 'treino/foco.dart' show FalaMentor;
import 'toque.dart';

/// Procurar jogador: busca por nome ou @usuário enquanto a pessoa digita, e deixa pedir ou aceitar a amizade ali mesmo.
/// Medidas em pontos da tela aprovada (1189 x 2576).
class ProcurarJogadorTela extends StatefulWidget {
  const ProcurarJogadorTela({super.key, required this.api});
  final Api api;

  @override
  State<ProcurarJogadorTela> createState() => _ProcurarJogadorTelaState();
}

class _ProcurarJogadorTelaState extends State<ProcurarJogadorTela> with SingleTickerProviderStateMixin {
  static const _pasta = 'assets/amigos/';
  final _texto = TextEditingController(), _foco = FocusNode();
  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  Timer? _espera;
  List<Map>? _itens; // nulo = ainda não buscou
  bool _buscando = false, _falhou = false;
  String? _motivo; // o servidor disse por quê (conta protegida, buscas demais)
  String? _pedindo;

  String get _t => _texto.text.trim();
  bool get _curto => _t.replaceFirst(RegExp('^@+'), '').length < 2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Efeitos.ligados(context)) {
      if (!_vivo.isAnimating) _vivo.repeat();
    } else {
      _vivo.stop();
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _vivo.dispose();
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Só busca quando a pessoa para de digitar: o servidor limita quantas buscas aceita por minuto.
  void _mudou(String _) {
    _espera?.cancel();
    setState(() {
      _falhou = false;
      _buscando = !_curto;
      if (_curto) _itens = null;
    });
    if (!_curto) _espera = Timer(const Duration(milliseconds: 350), _buscar);
  }

  Future<void> _buscar() async {
    _espera?.cancel();
    final t = _t;
    if (_curto) return;
    setState(() => (_buscando = true, _falhou = false));
    List<Map>? r;
    String? motivo;
    try {
      r = (((await widget.api.get('/social/buscar?texto=${Uri.encodeQueryComponent(t)}'))['itens'] as List?) ?? const []).cast<Map>().toList();
    } catch (e) {
      if (e is ApiErro) motivo = e.mensagem;
    }
    if (!mounted || t != _t) return; // já digitou outra coisa: a resposta que vale é a próxima
    setState(() {
      _buscando = false;
      _falhou = r == null;
      _motivo = motivo;
      _itens = r;
    });
  }

  void _limpar() {
    _texto.clear();
    _mudou('');
    _foco.requestFocus();
  }

  Future<void> _pedir(Map x) async {
    if (_pedindo != null) return;
    setState(() => _pedindo = '${x['h']}');
    try {
      final r = await widget.api.post('/social/pedir', {'usuario': '${x['usuario']}'});
      if (!mounted) return;
      setState(() => x['estado'] = r['resultado'] == 'aceito' ? 'amigos' : 'enviada');
      if (r['msg'] != null) aviso(context, '${r['msg']}');
    } catch (e) {
      if (mounted) aviso(context, '$e', erro: true);
    } finally {
      if (mounted) setState(() => _pedindo = null);
    }
  }

  Future<void> _perfil(Map x) async {
    _foco.unfocus();
    await abrirPerfilJogador(context, widget.api, '${x['h']}');
    if (mounted) unawaited(_buscar()); // lá dá para pedir amizade, aceitar ou bloquear
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width), alto = MediaQuery.sizeOf(context).height, itens = _itens;
    return ClaTema(
      child: Scaffold(
        backgroundColor: const Color(0xFF173464),
        body: MediaQuery.withNoTextScaling(
          child: Stack(children: [
            // a rede fica presa à tela, não ao espaço que sobra em cima do teclado
            Positioned(left: 0, right: 0, top: 0, height: alto, child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Rede(_vivo, u))))),
            Column(children: [
              _topo(u),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: 1077 * u,
                    child: ListView(
                      padding: EdgeInsets.only(bottom: 40 * u),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        SizedBox(height: 114 * u, child: Align(alignment: Alignment.topCenter, child: Image.asset('${_pasta}enfeite.webp', width: 597 * u, height: 63 * u, filterQuality: FilterQuality.medium))),
                        _campo(u),
                        SizedBox(height: 28 * u),
                        Text('Busque pelo nome ou @usuário', textAlign: TextAlign.center, style: rubik(42.5 * u, cor: const Color(0xFF99ADBE))),
                        SizedBox(height: 103 * u),
                        if (_falhou) ...[
                          FalaMentor(u: u * .9, texto: _motivo ?? 'Não consegui buscar agora. Vamos tentar de novo?', letra: 56),
                          SizedBox(height: 50 * u),
                          Center(child: BotaoLiso('TENTAR DE NOVO', key: const Key('pj_tentar'), u: u, larg: 520, alt: 108, tam: 47, cor: CorLisa.ouro, aoTocar: _buscar)),
                        ] else if (itens == null)
                          FalaMentor(u: u * .9, texto: _buscando ? 'Procurando…' : 'Digite pelo menos 2 letras do nome de quem você quer encontrar.', letra: 56)
                        else if (itens.isEmpty)
                          FalaMentor(u: u * .9, texto: 'Não achei ninguém com esse nome. Confira se escreveu certinho!', letra: 56)
                        else ...[
                          Padding(
                            padding: EdgeInsets.only(bottom: 30 * u),
                            child: Row(children: [TextoOuro('JOGADORES ENCONTRADOS', tam: 41 * u), SizedBox(width: 25 * u), Text('${itens.length}', style: rubik(41 * u, cor: const Color(0xFF869DAF)))]),
                          ),
                          for (final x in itens) _cartao(u, x),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _topo(double u) {
    final folga = math.max(0.0, MediaQuery.paddingOf(context).top - 44 * u);
    Widget arte(String n, double l) => Image.asset('$_pasta$n.webp', width: l * u, filterQuality: FilterQuality.medium);
    return Container(
      height: folga + 257 * u,
      width: double.infinity,
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF173A7C), Color(0xFF154596)])),
      child: Stack(alignment: Alignment.topCenter, children: [
        Positioned(left: 0, right: 0, bottom: 16.5 * u, height: 4 * u, child: const ColoredBox(color: Color(0xFF2655A1))),
        Positioned(left: 0, bottom: 11.5 * u, child: arte('canto', 104.2)),
        Positioned(right: 0, bottom: 11.5 * u, child: Transform.flip(flipX: true, child: arte('canto', 104.2))),
        Positioned(left: 0, right: 0, bottom: 0, child: LinhaCla(alt: 16 * u)),
        Positioned(
          top: folga,
          width: 1189 * u,
          height: 257 * u,
          child: Stack(children: [
            Positioned(
              left: 56 * u,
              top: 56.7 * u,
              child: Semantics(button: true, label: 'Voltar', child: Toque(key: const Key('cla_voltar'), behavior: HitTestBehavior.opaque, onTap: () => Navigator.of(context).maybePop(), child: arte('voltar', 132))),
            ),
            Positioned(left: 236 * u, top: 89 * u, child: Semantics(header: true, label: 'Procurar jogador', child: arte('titulo_procurar', 809))),
          ]),
        ),
      ]),
    );
  }

  Widget _campo(double u) => Container(
        height: 190 * u,
        padding: EdgeInsets.all(9 * u),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(36 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1C355), Color(0xFFC58D35)]),
          boxShadow: [BoxShadow(color: const Color(0x40F3B63F), blurRadius: 22 * u), BoxShadow(color: const Color(0x99050B16), blurRadius: 14 * u, offset: Offset(0, 8 * u))],
        ),
        child: Container(
          padding: EdgeInsets.all(8 * u),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(27 * u), color: const Color(0xFF112C64)),
          child: Container(
            padding: EdgeInsets.only(left: 36 * u, right: 34 * u),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20 * u),
              border: Border.all(color: const Color(0xFF284F96), width: 3 * u),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF193772), Color(0xFF193A76)]),
            ),
            child: Row(children: [
              Image.asset('${_pasta}lupa_ouro.webp', width: 79 * u, filterQuality: FilterQuality.medium),
              SizedBox(width: 28 * u),
              Expanded(
                child: TextField(
                  key: const Key('pj_campo'),
                  controller: _texto,
                  focusNode: _foco,
                  autofocus: true,
                  autocorrect: false,
                  maxLength: 30,
                  textInputAction: TextInputAction.search,
                  onChanged: _mudou,
                  onSubmitted: (_) => _buscar(),
                  cursorColor: const Color(0xFFECB740),
                  cursorWidth: math.max(2, 6 * u),
                  style: rubik(72 * u),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    counterText: '',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: tr('Nome ou @usuário'),
                    hintStyle: rubik(56 * u, cor: const Color(0xFF758EAE)),
                  ),
                ),
              ),
              SizedBox(width: 16 * u),
              if (_buscando)
                Padding(padding: EdgeInsets.all(8 * u), child: SizedBox.square(dimension: 54 * u, child: CircularProgressIndicator(strokeWidth: 7 * u, color: const Color(0xFFECB740))))
              else if (_texto.text.isNotEmpty)
                Semantics(
                  button: true,
                  label: 'Limpar',
                  child: Toque(key: const Key('pj_limpar'), behavior: HitTestBehavior.opaque, onTap: _limpar, child: SizedBox(width: 70 * u, height: 150 * u, child: Center(child: CustomPaint(size: Size.square(70 * u), painter: const _Limpar())))),
                ),
            ]),
          ),
        ),
      );

  Widget _cartao(double u, Map x) {
    final estado = x['estado'], aceitar = estado == 'recebida';
    return CartaoAmigo(
      u: u,
      x: x,
      alt: aceitar ? 231.5 : 196.5,
      titulo: '${x['nome']}',
      sub: '@${x['usuario']}',
      extra: aceitar ? 'quer ser seu amigo' : null,
      aoTocar: () => _perfil(x),
      fim: [
        switch (estado) {
          'amigos' => _Etiqueta('AMIGO', u: u, larg: 228, cor: const Color(0xFF45B35A), visto: true),
          'enviada' => _Etiqueta('PEDIDO ENVIADO', u: u, larg: 413, cor: const Color(0xFF85A4C7), visto: false),
          _ => BotaoLiso(aceitar ? 'ACEITAR' : 'ADICIONAR', arte: aceitar ? null : '${_pasta}mais_branco.webp', altArte: 34, key: Key('pj_pedir_${x['h']}'), u: u, larg: aceitar ? 230 : 322, alt: 90, tam: 37.5, cor: CorLisa.verde, aoTocar: _pedindo != null ? null : () => _pedir(x)),
        },
      ],
    );
  }
}

/// "AMIGO" e "PEDIDO ENVIADO": só informam, não são botões.
class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.t, {required this.u, required this.larg, required this.cor, required this.visto});
  final String t;
  final double u, larg;
  final Color cor;
  final bool visto;

  @override
  Widget build(BuildContext context) => Container(
        width: larg * u,
        height: 84 * u,
        padding: EdgeInsets.symmetric(horizontal: 22 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18 * u), border: Border.all(color: visto ? cor : const Color(0xFF3E609F), width: 4 * u), color: const Color(0x330A1830)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CustomPaint(size: Size.square(42 * u), painter: _Sinal(cor, visto)),
            SizedBox(width: 15 * u),
            Text(t, style: rubik(37.5 * u, p: FontWeight.w600, cor: cor)),
          ]),
        ),
      );
}

/// O visto ou o reloginho da etiqueta.
class _Sinal extends CustomPainter {
  const _Sinal(this.cor, this.visto);
  final Color cor;
  final bool visto;

  @override
  void paint(Canvas c, Size z) {
    final r = z.width / 2, o = z.center(Offset.zero), p = Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (visto) {
      c.drawPath(Path()..moveTo(r * .2, r * 1.1)..lineTo(r * .75, r * 1.6)..lineTo(r * 1.8, r * .45), p);
    } else {
      c.drawCircle(o, r * .88, p);
      c.drawPath(Path()..moveTo(r, r * .5)..lineTo(r, r * 1.05)..lineTo(r * 1.35, r * 1.25), p);
    }
  }

  @override
  bool shouldRepaint(_Sinal o) => o.cor != cor || o.visto != visto;
}

/// O X azul que limpa o campo.
class _Limpar extends CustomPainter {
  const _Limpar();

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), r = z.width / 2, d = r * .36;
    c.drawCircle(o, r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF62B0DC), Color(0xFF3778B4)]).createShader(Offset.zero & z));
    final p = Paint()
      ..color = const Color(0xFF15336F)
      ..strokeWidth = r * .17
      ..strokeCap = StrokeCap.round;
    c.drawLine(o + Offset(-d, -d), o + Offset(d, d), p);
    c.drawLine(o + Offset(d, -d), o + Offset(-d, d), p);
  }

  @override
  bool shouldRepaint(_Limpar o) => false;
}

/// A rede de jogadores no fundo: os pontos acendem devagar e uma luz corre pelas linhas.
class _Rede extends CustomPainter {
  _Rede(this.vivo, this.u) : super(repaint: vivo);
  final Animation<double> vivo;
  final double u;

  // pontos (x, y, raio, aro) medidos na arte de 923 de largura; o segundo grupo conta a partir do pé da tela (2000)
  static const _cima = [(796.0, 469.0, 7.0, true), (857.0, 578.0, 8.0, true), (643.0, 504.0, 9.0, false), (733.0, 616.0, 7.0, false), (667.0, 270.0, 7.0, false), (736.0, 232.0, 5.0, false)];
  static const _linhasCima = [(796.0, 469.0, 643.0, 504.0), (796.0, 469.0, 857.0, 578.0), (796.0, 469.0, 733.0, 616.0), (796.0, 469.0, 923.0, 445.0), (796.0, 469.0, 770.0, 437.0), (796.0, 469.0, 803.0, 437.0), (796.0, 469.0, 829.0, 437.0), (634.0, 200.0, 670.0, 287.0), (764.0, 200.0, 709.0, 288.0), (790.0, 200.0, 820.0, 287.0), (923.0, 204.0, 845.0, 288.0), (667.0, 270.0, 736.0, 232.0), (736.0, 232.0, 778.0, 287.0), (878.0, 333.0, 923.0, 349.0), (878.0, 395.0, 923.0, 363.0), (857.0, 578.0, 923.0, 470.0), (857.0, 578.0, 923.0, 603.0), (857.0, 578.0, 920.0, 698.0), (857.0, 578.0, 733.0, 616.0), (643.0, 504.0, 857.0, 578.0)];
  static const _baixo = [(69.0, 1622.0, 9.0, true), (206.0, 1569.0, 7.0, false), (134.0, 1744.0, 9.0, true), (294.0, 1715.0, 10.0, false), (100.0, 1899.0, 14.0, false), (240.0, 1887.0, 11.0, false), (386.0, 1869.0, 10.0, false), (484.0, 1835.0, 7.0, false), (138.0, 1842.0, 5.0, false), (190.0, 1872.0, 5.0, false), (263.0, 1946.0, 7.0, false), (72.0, 1496.0, 5.0, false)];
  static const _linhasBaixo = [(69.0, 1622.0, 0.0, 1486.0), (69.0, 1622.0, 0.0, 1594.0), (69.0, 1622.0, 206.0, 1569.0), (69.0, 1622.0, 294.0, 1715.0), (69.0, 1622.0, 134.0, 1744.0), (69.0, 1622.0, 0.0, 1730.0), (206.0, 1569.0, 134.0, 1744.0), (134.0, 1744.0, 0.0, 1758.0), (134.0, 1744.0, 294.0, 1715.0), (134.0, 1744.0, 0.0, 1833.0), (134.0, 1744.0, 240.0, 1887.0), (134.0, 1744.0, 100.0, 1899.0), (294.0, 1715.0, 240.0, 1887.0), (294.0, 1715.0, 386.0, 1869.0), (294.0, 1715.0, 138.0, 1842.0), (138.0, 1842.0, 100.0, 1899.0), (138.0, 1842.0, 35.0, 1784.0), (138.0, 1842.0, 190.0, 1872.0), (190.0, 1872.0, 263.0, 1946.0), (100.0, 1899.0, 0.0, 1854.0), (100.0, 1899.0, 240.0, 1887.0), (100.0, 1899.0, 0.0, 2000.0), (100.0, 1899.0, 135.0, 2000.0), (240.0, 1887.0, 386.0, 1869.0), (240.0, 1887.0, 263.0, 1946.0), (240.0, 1887.0, 167.0, 2000.0), (263.0, 1946.0, 288.0, 2000.0), (263.0, 1946.0, 386.0, 1869.0), (386.0, 1869.0, 484.0, 1835.0), (386.0, 1869.0, 417.0, 2000.0)];

  @override
  void paint(Canvas c, Size z) {
    final k = u * 1189 / 923, t = vivo.value * 2 * math.pi;
    void grupo(List<(double, double, double, double)> linhas, List<(double, double, double, bool)> pontos, double dx, double dy, int semente) {
      Offset p(double x, double y) => Offset(dx + x * k, dy + y * k);
      final fio = Paint()
        ..color = const Color(0x24498AC0)
        ..strokeWidth = 1.8 * k;
      for (final (i, (a, b, x, y)) in linhas.indexed) {
        final o = p(a, b), d = p(x, y);
        c.drawLine(o, d, fio);
        final f = (vivo.value * (2 + i % 3) + (i * .37 + semente * .2)) % 1; // a luz só aparece em parte da volta
        if (f < .25) c.drawCircle(Offset.lerp(o, d, f * 4)!, 2.4 * k, Paint()..color = const Color(0xFF8CD0FF).withValues(alpha: .4 * math.sin(f * 4 * math.pi)));
      }
      for (final (i, (x, y, r, aro)) in pontos.indexed) {
        final o = p(x, y), luz = .5 + .5 * math.sin(t * (2 + i % 3) + i * 1.7);
        c.drawCircle(o, r * 2.2 * k, Paint()..color = const Color(0xFF3D84C0).withValues(alpha: .03 + .05 * luz)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * k));
        c.drawCircle(o, r * k, Paint()..color = const Color(0xFF4A93C8).withValues(alpha: .17 + .13 * luz));
        if (aro) {
          c.drawCircle(o, r * 1.95 * k, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * k
            ..color = const Color(0xFF4A93C8).withValues(alpha: .15 + .1 * luz));
        }
      }
    }

    grupo(_linhasCima, _cima, z.width - 923 * k, 0, 1);
    grupo(_linhasBaixo, _baixo, 0, z.height - 2000 * k, 2);
  }

  @override
  bool shouldRepaint(_Rede o) => o.u != u;
}
