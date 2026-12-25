import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import '../idioma/pecas.dart';

import '../efeitos_home.dart' show Efeitos;
import '../mesa/mesa_nativa.dart' show confrontoPartida;
import '../partida.dart';
import '../pecas_ouro.dart' show barlow;
import '../resultado_paineis.dart' show BotaoResultado, CorResultado, PainelResultado;
import '../resultado_palco.dart';
import '../resultado_partida.dart' show ResultadoPartida;
import '../som.dart';
import 'controle.dart';
import 'foco.dart';
import 'mercado.dart';
import 'passos.dart';

/// Uma partida de treino, na tela da partida de verdade, com o Mentor por cima; no fim, a vitória.
/// [aoVencer] avisa assim que a partida acaba (para guardar a etapa); [aoContinuar] é o botão da vitória. Sem [aoSair], não dá para largar no meio.
class PartidaTreinoTela extends StatefulWidget {
  const PartidaTreinoTela({super.key, required this.treino, required this.avatar, required this.aoContinuar, this.aoVencer, this.aoSair, this.botao = 'CONTINUAR', this.segPorVela = 1.4});
  final Treino treino;

  /// O rosto do jogador ('sombra' enquanto não existe).
  final Object? avatar;
  final VoidCallback aoContinuar;
  final VoidCallback? aoVencer, aoSair;
  final String botao;
  final double segPorVela;

  static const avatarRival = 'pg:{"cabelo":"short04","cor_cabelo":"castanho_esc","pele":"pele2","olhos":"variant11","sobrancelhas":"variant09","boca":"variant09"}';

  @override
  State<PartidaTreinoTela> createState() => _PartidaTreinoTelaState();
}

class _PartidaTreinoTelaState extends State<PartidaTreinoTela> {
  late final _mercado = MercadoTreino(widget.treino, segPorVela: widget.segPorVela);
  late final _controle = ControleTreino(_mercado);
  late final _api = ApiTreino(_mercado, aoErro: (_) => _controle.erro());
  Map<String, dynamic>? _fim;
  bool _adiantou = false;

  /// As artes da vitória ficam prontas durante a partida: sem isto a cabeça aparece antes do corpo.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_adiantou) return;
    _adiantou = true;
    for (final a in const ['palco', 'podio_ouro', 'podio_prata', 'faixa_azul', 'faixa_verm', 't_vitoria', 'corpo_festa', 'corpo_triste']) {
      precacheImage(AssetImage('assets/resultado/$a.webp'), context);
    }
  }

  @override
  void initState() {
    super.initState();
    confrontoPartida = {
      'voce': {'nome': 'Você', 'avatar_img': widget.avatar},
      'adversarios': [
        {'nome': MercadoTreino.rival, 'avatar_img': PartidaTreinoTela.avatarRival},
      ],
    };
  }

  @override
  void dispose() {
    confrontoPartida = null;
    _controle.dispose();
    super.dispose();
  }

  void _acabou(Map<String, dynamic> fim) {
    widget.aoVencer?.call();
    // o "+T$" ainda sobe no meio do gráfico
    unawaited(Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) setState(() => _fim = fim);
    }));
  }

  Pedido? _pedido() {
    final c = _controle, p = c.passo;
    if (c.terminou) return null;
    return Pedido(
      c.texto,
      titulo: c.titulo,
      alvos: c.alvos,
      toca: p.espera != null && c.alvos.isNotEmpty,
      solta: c.alvos.isEmpty,
      claro: p.claro,
      naTela: p.naTela,
      botao: c.leitura ? 'ENTENDI' : null,
      aoBotao: c.leitura ? c.proximo : null,
      progresso: (c.i + 1, c.passos.length),
      grande: c.dificuldade,
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: _fim != null
            ? VitoriaTreinoTela(treino: widget.treino, avatar: widget.avatar, total: (_fim!['total'] as num).toDouble(), rival: (_fim!['rival'] as num).toDouble(), botao: widget.botao, aoContinuar: widget.aoContinuar)
            : PartidaTela(
                key: const ValueKey('treino'),
                api: _api,
                inicio: ApiTreino.base,
                corpoInicio: const {},
                aoFimTreino: _acabou,
                camada: FocoMentor(pedido: _pedido, aoSair: widget.aoSair),
              ),
      );
}

/// VITÓRIA do treino: o mesmo palco do resultado de verdade, e o que a pessoa acabou de aprender.
class VitoriaTreinoTela extends StatefulWidget {
  const VitoriaTreinoTela({super.key, required this.treino, required this.avatar, required this.total, required this.rival, required this.botao, required this.aoContinuar});
  final Treino treino;
  final Object? avatar;
  final double total, rival;
  final String botao;
  final VoidCallback aoContinuar;

  static const licoes = {
    Treino.primeira: ['Comprar quando acha que vai subir', 'Vender quando acha que vai cair', 'Encerrar para guardar o lucro'],
    Treino.estrategia: ['Marcar o suporte antes de decidir', 'Esperar o setup avisar a hora', 'Usar o stop para perder pouco'],
  };

  @override
  State<VitoriaTreinoTela> createState() => _VitoriaTreinoTelaState();
}

class _VitoriaTreinoTelaState extends State<VitoriaTreinoTela> {
  @override
  void initState() {
    super.initState();
    Som.tocar('vitoria');
  }

  @override
  Widget build(BuildContext context) {
    const fundo = Color(0xFF0B1934);
    return Scaffold(
      backgroundColor: fundo,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: MediaQuery.withNoTextScaling(
            child: LayoutBuilder(builder: (context, z) {
              final u = z.maxWidth / 1189, m = MediaQuery.paddingOf(context), pe = 700 * u + m.bottom;
              final r = ((z.maxHeight - pe) / PalcoResultado.altura).clamp(u * .55, u * 1.12), desce = (m.top - 118 * r).clamp(0.0, 60.0);
              Widget valor(bool voce) => Text(ResultadoPartida.moeda(voce ? widget.total : widget.rival, sinal: true),
                  key: Key(voce ? 'treino_total' : 'treino_rival'),
                  style: barlow((voce ? 84 : 74) * r, forte: true, cor: voce ? const Color(0xFF45D37C) : const Color(0xFFA9B4C4)).copyWith(shadows: [Shadow(color: const Color(0xB3000000), blurRadius: 5 * r, offset: Offset(0, 4 * r))]));
              return Stack(children: [
                Positioned(left: 0, right: 0, top: desce + 1153 * (r - u), child: const Image(image: AssetImage('assets/resultado/palco.webp'), fit: BoxFit.fitWidth, alignment: Alignment.topCenter)),
                Positioned(left: 0, right: 0, top: desce + 1180 * r, height: 330 * r, child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000B1934), fundo])))),
                Positioned(left: 0, right: 0, top: desce + 1508 * r, bottom: 0, child: const ColoredBox(color: fundo)),
                Positioned(
                    left: 0,
                    right: 0,
                    top: desce,
                    child: PalcoResultado(estado: 'vitoria', avatarVoce: widget.avatar, avatarAdv: PartidaTreinoTela.avatarRival, nomeAdv: 'Rival', placar: valor, r: r, animar: Efeitos.ligados(context))),
                Positioned(
                  left: 64 * u,
                  right: 64 * u,
                  bottom: 46 * u + m.bottom,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    PainelResultado(
                      u: u,
                      alt: 400,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(50 * u, 30 * u, 50 * u, 30 * u),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text('VOCÊ JÁ SABE', style: barlow(50 * u, forte: true, cor: const Color(0xFFE2BC66))),
                          for (final l in VitoriaTreinoTela.licoes[widget.treino]!)
                            Row(children: [
                              Icon(Icons.check_circle_rounded, size: 62 * u, color: const Color(0xFF45D37C)),
                              SizedBox(width: 24 * u),
                              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(l, style: barlow(48 * u)))),
                            ]),
                        ]),
                      ),
                    ),
                    SizedBox(height: min(48 * u, 40)),
                    BotaoResultado(key: const Key('vitoria_continuar'), u: u, cor: CorResultado.verde, alt: 140, aoTocar: widget.aoContinuar, child: Text(widget.botao, style: barlow(58 * u, forte: true))),
                  ]),
                ),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}
