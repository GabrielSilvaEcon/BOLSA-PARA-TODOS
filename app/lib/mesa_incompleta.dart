import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/pecas.dart';

import 'api.dart';
import 'cena_arte.dart';
import 'efeitos_home.dart' show Efeitos;
import 'grafico_carta.dart' show GraficoCarta, TelaGrafico;
import 'mesa_pecas.dart' show perspectiva;
import 'pecas_ouro.dart' show FecharOuro, barlow;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'som.dart';
import 'treino/foco.dart' show FalaMentor;

/// O aviso antes da batalha quando falta setup na mesa: mostra os três monitores e o Mentor se oferece para montar.
/// Devolve 'pronta' (mesa montada), 'mesa' (abrir a Minha Mesa) ou nada (fechou). Medidas em pontos da tela aprovada (1189 x 2576).
class MesaIncompletaTela extends StatefulWidget {
  const MesaIncompletaTela({super.key, required this.api, required this.dados});
  final Api api;

  /// A resposta de /setups: 'equipados' (ids) e 'limite'.
  final Map<String, dynamic> dados;

  static List<String> _na(Map d) => [for (final e in (d['equipados'] as List?) ?? const []) '$e'];
  /// Mesa vista completa nesta sessão: a Batalha abre na hora, sem perguntar ao servidor antes (ele confere de novo ao entrar na fila).
  static final _completa = Expando<bool>();
  static bool completa(Api api) => _completa[api] ?? false;
  static void anotar(Api api, Map? d) => _completa[api] = d != null && d['equipados'] is List && faltam(d) <= 0;

  static int faltam(Map d) => ((d['limite'] as num?) ?? 3).toInt() - _na(d).length;

  @override
  State<MesaIncompletaTela> createState() => _MesaIncompletaTelaState();
}

class _MesaIncompletaTelaState extends State<MesaIncompletaTela> with TickerProviderStateMixin {
  static const _pasta = 'assets/mesa_incompleta/';

  /// Os cantos de cada tela: em cima, embaixo à esquerda e embaixo à direita.
  static const _telas = [
    [Offset(353, 801), Offset(835, 801), Offset(835, 1071), Offset(353, 1071)],
    [Offset(149, 1125), Offset(572, 1133), Offset(572, 1371), Offset(149, 1391)],
    [Offset(617, 1133), Offset(1040, 1125), Offset(1040, 1391), Offset(617, 1371)],
  ];

  late final _vivo = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  late final _entra = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  /// Os setups que o Mentor acabou de colocar aparecem um depois do outro.
  late final _liga = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late List<String> _setups = MesaIncompletaTela._na(widget.dados);
  late final _tinha = _setups.length;
  bool _montando = false, _pronta = false, _comecou = false;

  int get _faltam => max(0, 3 - _setups.length);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    if (Efeitos.ligados(context)) {
      _vivo.repeat();
      _entra.forward();
    } else {
      _entra.value = 1;
    }
  }

  @override
  void dispose() {
    _vivo.dispose();
    _entra.dispose();
    _liga.dispose();
    super.dispose();
  }

  void _avisa(String t) => avisar(context, t);

  Future<void> _montar() async {
    if (_montando) return;
    setState(() => _montando = true);
    Map<String, dynamic>? d;
    try {
      d = await widget.api.post('/setups/montar', {});
      MesaIncompletaTela.anotar(widget.api, d);
    } catch (_) {}
    if (!mounted) return;
    if (d == null || MesaIncompletaTela.faltam(d) > 0) {
      setState(() => _montando = false);
      return _avisa(d == null ? 'Não foi possível montar agora. Tente de novo.' : 'Você ainda não tem 3 setups. Abra cofres para ganhar mais.');
    }
    setState(() {
      _setups = MesaIncompletaTela._na(d!);
      _pronta = true;
    });
    Som.tocar('recorde');
    if (Efeitos.ligados(context)) {
      unawaited(_liga.forward());
    } else {
      _liga.value = 1;
    }
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (mounted) Navigator.of(context).pop('pronta');
  }

  @override
  Widget build(BuildContext context) {
    // nas telas largas a sala fica maior que a janela: desfocada, para não aparecer o pedaço que ela cobre na arte
    final z = MediaQuery.sizeOf(context), sala = _arte('fundo'), fundo = z.height > z.width * 1.95 ? sala : RepaintBoundary(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: sala));
    return PopScope(
        canPop: !_montando,
        child: Scaffold(
          backgroundColor: const Color(0xFF122B69),
          body: AnimatedBuilder(
            animation: Listenable.merge([_vivo, _entra, _liga]),
            builder: (_, __) => CenaArte(fundo: fundo, foco: 1330, filhos: _pecas),
          ),
        ),
      );
  }

  Widget _arte(String a, {Key? key}) => Image.asset('$_pasta$a.webp', key: key, fit: BoxFit.fill, filterQuality: FilterQuality.medium);

  List<Widget> _pecas(double u) {
    final k = Curves.easeOutBack.transform(_entra.value), pulso = .5 + .5 * sin(_vivo.value * 60 * 3.4);
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
    Widget texto(String t, double tam, {bool forte = false}) => FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, textScaler: TextScaler.noScaling, style: barlow(tam * u, forte: forte).copyWith(shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, 3 * u), blurRadius: 4 * u)])));

    /// Um setup desenhado na tela do monitor, na inclinação dela.
    Widget grafico(int i) {
      const w = 452.0, h = 264.0;
      final novo = i >= _tinha, luz = novo ? Curves.easeOut.transform(((_liga.value - (i - _tinha) * .22) / .4).clamp(0.0, 1.0)) : 1.0;
      return Positioned(
        left: 0,
        top: 0,
        child: Transform(
          transform: perspectiva(w * u, h * u, [for (final o in _telas[i]) o * u]),
          child: Opacity(
            opacity: luz,
            child: Container(
              key: Key('mesa_setup_$i'),
              width: w * u,
              height: h * u,
              padding: EdgeInsets.symmetric(horizontal: 14 * u, vertical: 8 * u),
              foregroundDecoration: novo && luz < 1 ? BoxDecoration(color: const Color(0xFFFFE8A2).withValues(alpha: .7 * (1 - luz))) : null,
              child: FittedBox(child: SizedBox(width: 168, height: 102, child: CustomPaint(painter: GraficoCarta(_setups[i], tela: TelaGrafico.mini)))),
            ),
          ),
        ),
      );
    }

    /// O monitor que está faltando: aceso em dourado, com o sinal de mais, pulsando.
    Widget falta(int i) {
      final arte = Opacity(opacity: .72 + .28 * pulso, child: _arte('aceso', key: Key('mesa_falta_$i')));
      if (i == 2) return em(582, 1085, 503, 347, arte);
      if (i == 1) return em(104, 1085, 503, 347, Transform.flip(flipX: true, child: arte));
      // o de cima é reto: a mesma arte, desentortada
      final reta = Matrix4.translationValues(341 * u, 789 * u, 0)..multiply(Matrix4.inverted(perspectiva(507 * u, 293 * u, [for (final o in const [Offset(23, 34), Offset(470, 26), Offset(470, 320), Offset(23, 298)]) o * u])));
      return Positioned(left: 0, top: 0, child: Transform(transform: reta, child: SizedBox(width: 503 * u, height: 347 * u, child: arte)));
    }

    final tocar = !_montando;
    return [
      Positioned.fill(
        child: Opacity(
          opacity: (_entra.value * 2).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: .9 + .1 * k,
            alignment: const Alignment(0, .03),
            child: Stack(clipBehavior: Clip.none, children: [
              em(62, 434, 1065, 1791, Semantics(label: 'Mesa incompleta', child: _arte('janela'))),
              em(168, 541, 855, 85, _pronta ? const FittedBox(child: LetraRelevo('MESA PRONTA!', tam: 110, u: 1)) : _arte('titulo')),
              em(150, 640, 889, 80, texto(_pronta ? 'Boa batalha!' : 'Falta${_faltam == 1 ? '' : 'm'} $_faltam setup${_faltam == 1 ? '' : 's'} para batalhar', 58)),
              for (var i = 0; i < 3; i++) i < _setups.length ? grafico(i) : falta(i),
              em(150, 1440, 889, 430, Center(child: FalaMentor(u: u * .93, letra: 56, texto: _pronta ? 'Prontinho! Coloquei os seus melhores setups.' : 'Posso montar com os seus melhores setups!'))),
              em(236, 1840, 716, 148, BotaoResultado(key: const Key('mesa_montar'), u: u, alt: 148, cor: CorResultado.verde, aoTocar: tocar ? _montar : null, child: texto(_montando && !_pronta ? 'MONTANDO…' : 'MONTAR PARA MIM', 64, forte: true))),
              em(343, 2031, 503, 112, BotaoResultado(key: const Key('mesa_abrir'), u: u, alt: 112, cor: CorResultado.noite, aoTocar: tocar ? () => Navigator.of(context).pop('mesa') : null, child: texto('Abrir Minha Mesa', 50, forte: true))),
              em(1046, 399, 110, 110, FecharOuro(key: const Key('mesa_fechar'), u: u, tam: 110, aoTocar: tocar ? null : () {})),
            ]),
          ),
        ),
      ),
    ];
  }
}
