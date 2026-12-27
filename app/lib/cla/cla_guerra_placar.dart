import 'package:flutter/material.dart' hide Text;

import '../idioma/pecas.dart';

import '../animacoes.dart' show Conta, Entrada;
import '../confirmacao.dart';
import '../api.dart';
import '../perfil_jogador.dart' show FotoPerfil;
import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_guerra_dados.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';

/// Placar dos clãs, os jogadores do meu clã e "Como funciona": dentro da aba GUERRA e na tela do placar.
class PlacarGuerra extends StatelessWidget {
  const PlacarGuerra({super.key, required this.api, required this.d, required this.u, this.eu = '', this.pessoas = const {}});
  final Api api;
  final DadosGuerra d;
  final double u;
  final String eu;
  final Map<String, Map> pessoas;

  @override
  Widget build(BuildContext context) {
    final rk = d.lista(d.e?['ranking']), meus = d.lista(d.meuCla['membros']), minimo = d.regras['min_jogadores'];
    Widget titulo(String t) => Padding(padding: EdgeInsets.fromLTRB(6 * u, 42 * u, 0, 22 * u), child: Align(alignment: Alignment.centerLeft, child: TextoOuro(t, tam: 41 * u)));
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      titulo('PLACAR DOS CLÃS'),
      if (rk.isEmpty) PainelGuerra(u: u, alt: 117 * u, child: Center(child: Text(d.aoVivo ? 'Ninguém operou ainda. Seja o primeiro!' : 'Nenhum clã jogou esta guerra.', key: const Key('gv_ranking_vazio'), style: rubik(33 * u, cor: apagadoGuerra)))),
      for (final (i, c) in rk.indexed) Entrada(key: ValueKey('gv_entra_${c['clan_id']}'), ordem: i, child: Padding(padding: EdgeInsets.only(bottom: 16 * u), child: _linhaCla(c, minimo, u))),
      if (meus.isNotEmpty) ...[
        titulo('MEU CLÃ NA GUERRA'),
        PainelGuerra(
          u: u,
          padding: EdgeInsets.symmetric(vertical: 8 * u),
          child: Column(children: [
            for (final (i, x) in meus.indexed) ...[
              if (i > 0) Container(height: 2 * u, margin: EdgeInsets.symmetric(horizontal: 34 * u), color: const Color(0xFF385A91)),
              _linhaJogador(x, u),
            ],
          ]),
        ),
      ],
      SizedBox(height: 36 * u),
      BotaoGuerra('COMO FUNCIONA', key: const Key('gv_regras'), alt: 103 * u, cor: CorBotao.azul, tam: 38 * u, icone: Icons.help_rounded, aoTocar: () => _regras(context)),
    ]);
  }

  Widget _linhaCla(Map c, Object? minimo, double u) {
    final meu = c['clan_id'] == d.clanId, pos = (c['posicao'] as num?)?.toInt() ?? 0, n = (c['jogadores'] as num?)?.toInt() ?? 0, lucro = c['lucro'] as num? ?? 0;
    return PainelGuerra(
      key: ValueKey('gv_rank_${c['clan_id']}'),
      u: u,
      ouro: meu,
      alt: 132 * u,
      padding: EdgeInsets.only(left: 22 * u, right: 34 * u),
      cores: meu ? const [Color(0xFF2F5997), Color(0xFF244889)] : null,
      child: Row(children: [
        SizedBox(
          width: 82 * u,
          child: Center(child: pos >= 1 && pos <= 3 ? Image.asset('assets/cla/medalha_$pos.webp', height: 84 * u, filterQuality: FilterQuality.medium, semanticLabel: '$posº') : Text('$posº', style: rubik(42 * u, p: FontWeight.w600, cor: apagadoGuerra))),
        ),
        SizedBox(width: 16 * u),
        SizedBox(width: 78 * u, height: 98 * u, child: FittedBox(child: BrasaoClan(brasao: c['brasao'] as String?, tamanho: 78 * u))),
        SizedBox(width: 24 * u),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text('${c['nome']}'.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(36 * u, p: FontWeight.w600))),
              if (meu) ...[SizedBox(width: 16 * u), EtiquetaOuro('SEU CLÃ', u: u, alt: 40, tam: 25)],
            ]),
            SizedBox(height: 5 * u),
            Text('$n jogador${n == 1 ? '' : 'es'}${c['qualificado'] == true ? '' : ' · precisa de $minimo para valer'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(30 * u, cor: apagadoGuerra)),
          ]),
        ),
        SizedBox(width: 16 * u),
        Conta(lucro, builder: (v) => Text(lucroGuerra(v), maxLines: 1, style: rubik(40 * u, p: FontWeight.w600, cor: corGuerra(lucro)))),
      ]),
    );
  }

  Widget _linhaJogador(Map x, double u) {
    final souEu = eu.isNotEmpty && x['email'] == eu, ops = (x['ops'] as num?)?.toInt() ?? 0, lucro = x['lucro'] as num?;
    return Container(
      height: 112 * u,
      padding: EdgeInsets.symmetric(horizontal: 34 * u),
      color: souEu ? const Color(0x33ECBA57) : null,
      child: Row(children: [
        FotoPerfil(pessoas[x['email']], api: api, tam: 84 * u),
        SizedBox(width: 24 * u),
        Expanded(child: Text(souEu ? 'Você' : '${x['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(37 * u, p: FontWeight.w500))),
        Text('$ops operaç${ops == 1 ? 'ão' : 'ões'}', style: rubik(30 * u, cor: apagadoGuerra)),
        SizedBox(width: 230 * u, child: Text(lucroGuerra(lucro), maxLines: 1, textAlign: TextAlign.right, style: rubik(36 * u, p: FontWeight.w600, cor: corGuerra(lucro)))),
      ]),
    );
  }

  void _regras(BuildContext context) {
    final r = d.regras;
    mostrarRecado(
      context,
      titulo: 'Como funciona',
      sinal: SinalConfirma.regras,
      corpo: (e) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final t in [
          'Todos os clãs disputam juntos, por 48 horas, com uma moeda do mercado do jogo. O preço é simulado, igual para todos.',
          'Cada jogador recebe a mesma banca de ${tcentavos(r['banca'] as num?)}, só para a guerra. Seu T\$ não é usado.',
          'Comprar ganha se o preço subir; vender ganha se cair. Cada abertura e cada fechamento custa ${'${r['custo_pct'] ?? 0}'.replaceAll('.', ',')}%.',
          'Você tem uma posição por vez: comprar mais soma a ela, e a ordem contrária reduz ou zera. O stop e o alvo valem mesmo com o jogo fechado.',
          'O placar soma o lucro e o prejuízo de todos os jogadores do clã que operaram. Vale a partir de ${r['min_jogadores']} jogador${r['min_jogadores'] == 1 ? '' : 'es'}.',
          'No fim, as posições abertas fecham sozinhas. Vence o clã que lucrar mais ou, se todos perderem, o que perder menos. Ele leva ${tcentavos(r['premio'] as num?)}, dividido entre quem jogou.',
        ])
          Padding(
            padding: EdgeInsets.only(bottom: 24 * e),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: EdgeInsets.only(top: 15 * e, right: 22 * e), child: Icon(Icons.circle, size: 16 * e, color: claOuroLetra)),
              Expanded(child: Text(t, style: letraConfirma(e, 36))),
            ]),
          ),
      ]),
    );
  }
}

/// O placar em tela cheia: aberto pelo troféu de quem está operando e por "VER PLACAR COMPLETO".
class ClaGuerraPlacar extends StatefulWidget {
  const ClaGuerraPlacar({super.key, required this.api, required this.clanId, this.eu = '', this.pessoas = const {}, this.inicial});
  final ClaApi api;
  final String clanId, eu;
  final Map<String, Map> pessoas;
  final DadosGuerra? inicial;
  @override
  State<ClaGuerraPlacar> createState() => _ClaGuerraPlacarState();
}

class _ClaGuerraPlacarState extends State<ClaGuerraPlacar> {
  late final _d = DadosGuerra(widget.api, widget.clanId)..e = widget.inicial?.e;
  @override
  void initState() {
    super.initState();
    _d.ligar();
  }

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaCla(z.maxWidth), lado = (z.maxWidth - 1189 * u) / 2 + 46 * u;
            return Column(children: [
              TopoCla(u: u, titulo: 'PLACAR'),
              Expanded(
                child: ListenableBuilder(
                  listenable: _d,
                  builder: (_, __) => _d.e == null
                      ? ClaEstado(carregando: _d.erro == null, erro: _d.erro, aoTentar: _d.carregar)
                      : RefreshIndicator(
                          onRefresh: _d.carregar,
                          child: ListView(padding: EdgeInsets.fromLTRB(lado, 0, lado, 34 * u + MediaQuery.paddingOf(context).bottom), children: [PlacarGuerra(api: widget.api.api, d: _d, u: u, eu: widget.eu, pessoas: widget.pessoas)]),
                        ),
                ),
              ),
            ]);
          }),
        ),
      );
}

/// A cor do miolo de cada moeda do jogo.
const _coresMoeda = {
  'NVRM': (Color(0xFFFFB02E), Color(0xFFD9640C)),
  'TRVU': (Color(0xFF9B7BFF), Color(0xFF4A2BC2)),
  'LMBV': (Color(0xFF38E0A6), Color(0xFF067A63)),
  'KZUL': (Color(0xFF4FB8FF), Color(0xFF1356C4)),
  'PXLU': (Color(0xFFFF6FA8), Color(0xFFB0176A)),
  'ZMBC': (Color(0xFFC1E645), Color(0xFF4E8A10)),
};

/// A moeda redonda do ativo sorteado, desenhada pelo jogo (moedas fictícias); [brilho] acende o contorno.
class MoedaGuerra extends StatelessWidget {
  const MoedaGuerra(this.simbolo, {super.key, required this.tam, this.brilho = true});
  final String simbolo;
  final double tam;
  final bool brilho;

  @override
  Widget build(BuildContext context) {
    final (clara, escura) = _coresMoeda[simbolo] ?? const (Color(0xFF4B7BD6), Color(0xFF1E4281));
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [if (brilho) BoxShadow(color: const Color(0x99F5B033), blurRadius: tam * .2)]),
      child: simbolo.isEmpty
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF0A8), Color(0xFFF5B52E), Color(0xFFA9640E), Color(0xFFFFD766)], stops: [0, .38, .78, 1])),
              child: Padding(
                padding: EdgeInsets.all(tam * .085),
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xAA5A3204), width: tam * .018), gradient: RadialGradient(center: const Alignment(-.35, -.45), radius: 1.05, colors: [clara, escura])),
                  child: Center(
                    child: Text(simbolo.substring(0, 1),
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(fontFamily: 'Lilita', fontSize: tam * .5, height: 1, color: Colors.white, shadows: [Shadow(color: const Color(0x99000000), offset: Offset(0, tam * .03), blurRadius: tam * .03)])),
                  ),
                ),
              ),
            ),
    );
  }
}
