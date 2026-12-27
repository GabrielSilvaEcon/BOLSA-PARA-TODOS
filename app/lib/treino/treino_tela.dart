import 'package:flutter/material.dart' hide Semantics, Text;

import '../idioma/pecas.dart';

import '../api.dart';
import '../pecas_ouro.dart';
import '../treino_grafico.dart';
import 'partida_treino.dart';
import 'passos.dart';
import '../toque.dart';

/// TREINO: rever as duas partidas guiadas do começo de jogo e o Treino Gráfico. Aqui nada dá prêmio nem mexe no saldo ou no ranking, e dá para sair no meio.
Future<void> abrirTreino(BuildContext context, Api api, Object? avatar) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => TreinoTela(api: api, avatar: avatar)));

class TreinoTela extends StatelessWidget {
  const TreinoTela({super.key, required this.api, this.avatar});
  final Api api;
  final Object? avatar;

  void _partida(BuildContext context, Treino t) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (c) => PartidaTreinoTela(treino: t, avatar: avatar, aoContinuar: () => Navigator.of(c).pop(), aoSair: () => Navigator.of(c).pop())));

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    return Scaffold(
      backgroundColor: fundoNoite,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF112B5E), Color(0xFF133277), Color(0xFF102B60)], stops: [.1, .42, .8])),
        child: Column(children: [
          TopoMoldura(u: u, titulo: 'Treino', asset: 'assets/treino/titulo_treino.webp', larg: 378),
          Expanded(
            child: LayoutBuilder(
                    builder: (_, cs) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: cs.maxHeight),
                        child: Center(
                          child: SizedBox(
                            width: 1449 * u,
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              SizedBox(height: 52 * u),
                              _chamada(u),
                              Container(
                                  height: 4 * u,
                                  margin: EdgeInsets.fromLTRB(78 * u, 84 * u, 78 * u, 92 * u),
                                  decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x00CC953A), Color(0xFFCC953A), Color(0x00CC953A)]))),
                              Column(children: [
                                _etapa(u, 0, asset: 'lupa', titulo: 'Primeira partida', texto: 'Comprar ou vender, stop,\nalvo e zerar', aoTocar: () => _partida(context, Treino.primeira)),
                                _etapa(u, 1, asset: 'setas', titulo: 'Estratégia e setup', texto: 'Suporte, setup e stop\nnuma partida guiada', aoTocar: () => _partida(context, Treino.estrategia)),
                                _etapa(u, 2, asset: 'alvo', titulo: 'Treino Gráfico', texto: 'Marque linhas em gráficos\nsimulados e veja a correção', aoTocar: () => Navigator.of(context).push(rotaTreino(api))),
                              ]),
                              SizedBox(height: 166 * u),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          Container(height: 6 * u, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFBD852F), Color(0xFFDDA743), Color(0xFFBD852F)]))),
          Container(
            width: double.infinity,
            color: const Color(0xFF1C3875),
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
            child: Center(
              heightFactor: 1,
              child: SizedBox(
                width: 1449 * u,
                height: 198 * u,
                child: Row(children: [
                  SizedBox(width: 84 * u),
                  Image.asset('assets/treino/cadeado_grande.webp', width: 98 * u, filterQuality: FilterQuality.medium),
                  SizedBox(width: 34 * u),
                  Expanded(child: Text('Treino com T\$ 10.000 fictícios. Nada muda no seu saldo nem no ranking.', style: barlow(45.7 * u, cor: cinzaLetra))),
                  SizedBox(width: 90 * u),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _chamada(double u) => SizedBox(
          height: 440 * u,
          child: Stack(children: [
            Positioned(left: 112 * u, top: 0, width: 432 * u, height: 440 * u, child: Image.asset('assets/treino/monitor.webp', filterQuality: FilterQuality.medium)),
            textoArte(u, 'Quer treinar?', 80.5, cy: 88, l: 581, r: 60, forte: true),
            textoArte(u, 'Sem risco!', 80.5, cy: 177, l: 581, r: 60, forte: true),
            Positioned(left: 581 * u, right: 100 * u, top: 242 * u, child: Text('Refaça as partidas guiadas ou pratique em gráficos simulados, quantas vezes quiser.', style: barlow(49 * u, cor: cinzaLetra))),
          ]),
        );

  Widget _etapa(double u, int i, {required String asset, required String titulo, required String texto, required VoidCallback aoTocar}) {
    final conteudo = SizedBox(
      height: 315 * u,
      child: Stack(children: [
        Positioned(left: 47 * u, top: 57 * u, width: 200 * u, height: 200 * u, child: Image.asset('assets/treino/$asset.webp', filterQuality: FilterQuality.medium)),
        textoArte(u, titulo, 58, cy: 98, l: 274, r: 140, forte: true),
        Positioned(
          left: 274 * u,
          top: 143 * u,
          width: 700 * u,
          height: 116 * u,
          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: Text(texto, style: barlow(47 * u, cor: const Color(0xFFB1BFCF)))),
        ),
        Positioned(right: 38 * u, top: 111 * u, child: Icon(Icons.chevron_right_rounded, size: 92 * u, color: const Color(0xFFE6B549))),
      ]),
    );
    const escuro = Color(0xFFBD852F);
    return Semantics(
      button: true,
      child: Toque(
        key: Key('etapa_$i'),
        behavior: HitTestBehavior.opaque,
        onTap: aoTocar,
        child: SizedBox(
          height: (i == 2 ? 315 : 382) * u,
          child: Stack(clipBehavior: Clip.none, children: [
            if (i < 2) Positioned(left: 132 * u, top: 157 * u, width: 15 * u, height: 382 * u, child: const ColoredBox(color: escuro)),
            Positioned(left: 190 * u, top: 153 * u, width: 60 * u, height: 9 * u, child: const ColoredBox(color: escuro)),
            Positioned(left: 242 * u, top: 0, width: 1126 * u, child: PainelOuro(u: u, child: conteudo)),
            Positioned(
              left: 79 * u,
              top: 97 * u,
              child: Container(
                width: 120 * u,
                height: 120 * u,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD9A344), width: 6 * u),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1D3F83), Color(0xFF1B3674)]),
                ),
                child: Text('${i + 1}', textScaler: TextScaler.noScaling, style: barlow(67 * u, forte: true, cor: const Color(0xFFEBBA4D))),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
