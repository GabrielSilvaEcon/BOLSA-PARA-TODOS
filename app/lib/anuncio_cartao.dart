import 'dart:async';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'animacoes.dart' show Flutua, Respira;
import 'anuncio.dart';
import 'api.dart';
import 'cena_arte.dart' show LetraRelevo;
import 'cla/cla_tema.dart' show aviso;
import 'pecas_ouro.dart';
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;
import 'som.dart';

const letraBalcao = [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFFE3E8F1)];

/// A TV do balcão da Loja: a pessoa escolhe assistir a um vídeo e ganha TickerCoins. Mostra antes quanto ganha e quantos já viu hoje.
/// O saldo só sobe quando o Google avisa o servidor (o app nunca credita); por isso, depois do vídeo, consulta até o aviso chegar.
/// Medidas em pontos da arte da Loja (264 x 400).
class TvAnuncio extends StatefulWidget {
  const TvAnuncio({super.key, required this.u, required this.api, required this.dados, required this.aoGanhar, this.assistir = assistirAnuncio, this.pausa = const Duration(seconds: 2), bool? cabe}) : _cabe = cabe;
  final double u;
  final Api api;
  final Object? dados;

  /// Chamado com o valor quando os TC entram na conta.
  final void Function(int) aoGanhar;
  final Future<bool> Function({required String bloco, required String conta}) assistir;
  final Duration pausa;
  final bool? _cabe;

  /// O servidor está com os anúncios ligados e este aparelho sabe abrir.
  static bool cabe(Object? d) => d is Map && d['disponivel'] == true && anunciosNoAparelho;

  @override
  State<TvAnuncio> createState() => _TvAnuncioState();
}

class _TvAnuncioState extends State<TvAnuncio> {
  late Map _d = _mapa(widget.dados);
  late DateTime _livre = _quando(_d);
  Timer? _relogio;
  bool _ocupado = false;

  static Map _mapa(Object? d) => d is Map ? d : const {};
  int _n(String k) => ((_d[k] as num?) ?? 0).toInt();
  DateTime _quando(Map d) => DateTime.now().add(Duration(seconds: ((d['espera_s'] as num?) ?? 0).toInt()));
  int get _falta => _livre.difference(DateTime.now()).inSeconds;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_falta >= -1) setState(() {});
    });
  }

  @override
  void didUpdateWidget(TvAnuncio antigo) {
    super.didUpdateWidget(antigo);
    if (!identical(antigo.dados, widget.dados)) _novo(_mapa(widget.dados));
  }

  void _novo(Map d) {
    _d = d;
    _livre = _quando(d);
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _assistir() async {
    if (_ocupado) return;
    Som.tocar('toque');
    setState(() => _ocupado = true);
    final antes = _n('vistos'), valor = _n('valor');
    String? msg;
    var erro = true;
    try {
      if (!await widget.assistir(bloco: '${_d['bloco']}', conta: '${_d['conta']}')) {
        msg = 'Assista até o fim para ganhar os TC.';
      } else {
        msg = 'Vídeo concluído! Seus TC chegam em instantes.';
        erro = false;
        for (var i = 0; i < 8 && mounted; i++) {
          try {
            final d = await widget.api.get('/loja/anuncio');
            if (((d['vistos'] as num?) ?? 0) > antes) {
              _novo(d);
              msg = null;
              if (mounted) widget.aoGanhar(valor);
              break;
            }
          } catch (_) {} // sem rede por um instante: tenta de novo
          await Future<void>.delayed(widget.pausa);
        }
      }
    } on ApiErro catch (e) {
      msg = e.mensagem;
    } catch (_) {
      msg = 'Não foi possível abrir o vídeo. Tente de novo.';
    }
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (msg != null) aviso(context, msg, erro: erro);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.u, cabe = widget._cabe ?? TvAnuncio.cabe(widget.dados), limite = _n('limite'), vistos = _n('vistos').clamp(0, limite);
    final acabou = vistos >= limite, falta = _falta, pode = cabe && !_ocupado && !acabou && falta <= 0;
    Widget em(double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: y * u, width: w * u, height: h * u, child: f);
    Widget texto(String t) => FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: barlow(40 * u, forte: true)));
    return SizedBox(
      width: 264 * u,
      height: 400 * u,
      child: Stack(clipBehavior: Clip.none, children: [
        em(48, 0, 176, 172, GestureDetector(onTap: pode ? _assistir : null, child: Flutua(altura: pode ? 5 * u : 0, child: Image.asset('assets/loja/tv.webp', filterQuality: FilterQuality.medium)))),
        em(12, 172, 240, 60, LetraRelevo('GRÁTIS', tam: 48, u: u, cores: letraBalcao, contorno: const Color(0xFF1C2433), grossura: .2)),
        em(
          19,
          243,
          226,
          82,
          Respira(
            ate: pode ? 1.04 : 1,
            child: pode
                ? BotaoArte(
                    key: const Key('anuncio_assistir'),
                    arte: 'botao_p',
                    aoTocar: _assistir,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('+${_n('valor')}', style: barlow(48 * u, forte: true)),
                      SizedBox(width: 10 * u),
                      Image.asset('assets/moedas/tc.webp', width: 48 * u, height: 48 * u, filterQuality: FilterQuality.medium),
                    ]))
                : BotaoResultado(
                    key: const Key('anuncio_assistir'),
                    u: u,
                    alt: 82,
                    cor: CorResultado.noite,
                    aoTocar: null,
                    child: texto(!cabe
                        ? 'EM BREVE'
                        : _ocupado
                            ? 'ABRINDO'
                            : acabou
                                ? 'AMANHÃ'
                                : '${falta ~/ 60}:${'${falta % 60}'.padLeft(2, '0')}'),
                  ),
          ),
        ),
        if (cabe) em(12, 326, 240, 48, FittedBox(fit: BoxFit.scaleDown, child: Text('$vistos de $limite hoje', style: barlow(34 * u, cor: const Color(0xFFC9BDB2))))),
      ]),
    );
  }
}

/// Um botão com a arte da Loja: [arte] em assets/loja; afunda um pouco no toque.
class BotaoArte extends StatefulWidget {
  const BotaoArte({super.key, required this.arte, required this.aoTocar, required this.child});
  final String arte;
  final VoidCallback? aoTocar;
  final Widget child;

  @override
  State<BotaoArte> createState() => _BotaoArteState();
}

class _BotaoArteState extends State<BotaoArte> {
  bool _fundo = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _fundo = true),
          onTapUp: (_) => setState(() => _fundo = false),
          onTapCancel: () => setState(() => _fundo = false),
          onTap: widget.aoTocar,
          child: AnimatedScale(
            scale: _fundo ? .95 : 1,
            duration: const Duration(milliseconds: 90),
            child: LayoutBuilder(
              builder: (_, z) => Stack(fit: StackFit.expand, children: [
                Image.asset('assets/loja/${widget.arte}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                Padding(padding: EdgeInsets.fromLTRB(z.maxWidth * .07, z.maxHeight * .08, z.maxWidth * .07, z.maxHeight * .12), child: FittedBox(fit: BoxFit.scaleDown, child: DefaultTextStyle.merge(style: TextStyle(shadows: [Shadow(color: const Color(0x80000000), offset: Offset(0, z.maxHeight * .03), blurRadius: z.maxHeight * .05)]), child: widget.child))),
              ]),
            ),
          ),
        ),
      );
}
