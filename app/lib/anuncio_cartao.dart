import 'dart:async';

import 'package:flutter/material.dart';

import 'animacoes.dart' show Flutua, Respira;
import 'anuncio.dart';
import 'api.dart';
import 'pecas_ouro.dart';
import 'som.dart';

/// "TC grátis" na Loja: a pessoa escolhe assistir a um vídeo e ganha TickerCoins. Mostra antes quanto ganha e quantos faltam hoje.
/// O saldo só sobe quando o Google avisa o servidor (o app nunca credita); por isso, depois do vídeo, consulta até o aviso chegar.
class CartaoAnuncio extends StatefulWidget {
  const CartaoAnuncio({super.key, required this.api, required this.dados, required this.aoGanhar, this.assistir = assistirAnuncio, this.pausa = const Duration(seconds: 2)});
  final Api api;
  final Map dados;

  /// Chamado com o valor quando os TC entram na conta.
  final void Function(int) aoGanhar;
  final Future<bool> Function({required String bloco, required String conta}) assistir;
  final Duration pausa;

  /// O servidor está com os anúncios ligados e este aparelho sabe abrir.
  static bool cabe(Object? d) => d is Map && d['disponivel'] == true && anunciosNoAparelho;

  @override
  State<CartaoAnuncio> createState() => _CartaoAnuncioState();
}

class _CartaoAnuncioState extends State<CartaoAnuncio> {
  late Map _d = widget.dados;
  late DateTime _livre = _quando(_d);
  Timer? _relogio;
  bool _ocupado = false;
  String? _msg;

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
  void didUpdateWidget(CartaoAnuncio antigo) {
    super.didUpdateWidget(antigo);
    if (!identical(antigo.dados, widget.dados)) _novo(widget.dados);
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
    setState(() {
      _ocupado = true;
      _msg = null;
    });
    final antes = _n('vistos'), valor = _n('valor');
    String? msg;
    try {
      if (!await widget.assistir(bloco: '${_d['bloco']}', conta: '${_d['conta']}')) {
        msg = 'Assista até o fim para ganhar os TC.';
      } else {
        msg = 'Vídeo concluído! Seus TC chegam em instantes.';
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
    if (mounted) {
      setState(() {
        _ocupado = false;
        _msg = msg;
      });
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, z) {
        final u = z.maxWidth / 1340, valor = _n('valor'), limite = _n('limite'), vistos = _n('vistos').clamp(0, limite);
        final acabou = vistos >= limite, falta = _falta;
        final rotulo = _ocupado
            ? 'ABRINDO...'
            : acabou
                ? 'VOLTE AMANHÃ'
                : falta > 0
                    ? '${falta ~/ 60}:${'${falta % 60}'.padLeft(2, '0')}'
                    : 'ASSISTIR';
        final pode = !_ocupado && !acabou && falta <= 0;
        return MediaQuery.withNoTextScaling(
          child: PainelOuro(
            u: u,
            fio: true,
            child: Padding(
              padding: EdgeInsets.fromLTRB(44 * u, 40 * u, 44 * u, 40 * u),
              child: Row(children: [
                Flutua(altura: 10 * u, child: Image.asset('assets/moedas/tc.webp', width: 210 * u, filterQuality: FilterQuality.medium)),
                SizedBox(width: 36 * u),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('GANHE $valor TC', style: barlow(72 * u, forte: true, cor: ouroLetra)),
                    Text(_msg ?? 'Assista a um vídeo até o fim', key: const Key('anuncio_msg'), style: barlow(46 * u)),
                    SizedBox(height: 14 * u),
                    Row(children: [
                      for (var i = 0; i < limite; i++)
                        Container(
                          width: 34 * u,
                          height: 34 * u,
                          margin: EdgeInsets.only(right: 12 * u),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: i < vistos ? ouroLetra : null, border: Border.all(color: ouroLetra, width: 4 * u)),
                        ),
                      SizedBox(width: 8 * u),
                      Text('$vistos/$limite hoje', style: barlow(42 * u, cor: cinzaLetra)),
                    ]),
                  ]),
                ),
                SizedBox(width: 20 * u),
                Respira(ate: pode ? 1.05 : 1, child: BotaoOuro(rotulo, key: const Key('anuncio_assistir'), u: u, larg: 400, alt: 140, tam: acabou ? 46 : 56, aoTocar: pode ? _assistir : null)),
              ]),
            ),
          ),
        );
      });
}
