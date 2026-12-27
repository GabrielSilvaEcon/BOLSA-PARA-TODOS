import 'package:flutter/material.dart' hide Semantics, Text;

import '../api.dart';
import '../aviso.dart';
import '../idioma/pecas.dart';
import '../perfil_pecas.dart' show rubik;
import '../replay.dart';
import '../resultado_partida.dart' show ResultadoPartida;
import 'cla_troca.dart' show BotaoTroca;

/// Manda o replay do duelo [pid] no chat do meu clã. O placar sai do servidor; o app só diz qual partida. Não existe envio para amigos.
Future<void> Function() mandarReplayNoCla(Api api, String pid) => () => api.post('/trade/batalhas/$pid/cla');

/// ASSISTIR no cartão do chat: abre o replay do lado de quem mandou.
Future<void> abrirReplayDoCla(BuildContext context, Api api, String clanId, String mensagem) async {
  try {
    final r = await api.get('/clas/$clanId/chat/$mensagem/replay');
    if (!context.mounted) return;
    await abrirReplay(context, r['tela'] as Map,
        titulo: '${r['ativo'] ?? ''}', estado: '${r['resultado'] ?? ''}', eu: r['avatar_img'], pessoas: [if (r['adv'] case final Map a when a.isNotEmpty) a], dono: r['meu'] == true ? null : '${r['nome'] ?? 'Jogador'}');
  } catch (e) {
    if (context.mounted) avisar(context, motivoDoServidor(e) ?? 'Não consegui abrir o replay agora. Tente de novo.', tom: TomAviso.erro);
  }
}

/// O replay no meio da conversa do clã: resultado, ativo, placar dos dois e o botão ASSISTIR. Segurar abre denunciar e remover, como nas mensagens.
class CartaoReplay extends StatelessWidget {
  const CartaoReplay({super.key, required this.id, required this.nome, required this.r, required this.u, required this.ocupado, required this.aoTocar, required this.aoSegurar});
  final String id;

  /// Quem mandou ("Você" quando sou eu).
  final String nome;
  final Map r;
  final double u;
  final bool ocupado;
  final VoidCallback aoTocar, aoSegurar;

  static const _verde = Color(0xFF55D08C), _vermelho = Color(0xFFFF6A66), _apagado = Color(0xFFABBFD1);

  @override
  Widget build(BuildContext context) {
    final (titulo, cor) = switch (r['resultado']) { 'vitoria' => ('VITÓRIA', _verde), 'derrota' => ('DERROTA', _vermelho), 'empate' => ('EMPATE', Colors.white), _ => ('', Colors.white) };
    final ativo = '${r['ativo'] ?? ''}';
    Widget lado(String t, Object? v) {
      final n = (v as num?)?.toDouble() ?? 0;
      return Expanded(
        child: Column(children: [
          Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(33 * u, cor: _apagado)),
          SizedBox(height: 6 * u),
          FittedBox(fit: BoxFit.scaleDown, child: Text(ResultadoPartida.moeda(n), style: rubik(46 * u, p: FontWeight.w600, cor: n > 0 ? _verde : (n < 0 ? _vermelho : Colors.white)))),
        ]),
      );
    }

    return GestureDetector(
      onLongPress: aoSegurar,
      child: Container(
        key: Key('replay_cla_$id'),
        width: 783 * u,
        padding: EdgeInsets.all(28 * u),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30 * u),
          border: Border.all(color: const Color(0xFFC69846), width: 5 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF20437D), Color(0xFF23407E)]),
          boxShadow: [BoxShadow(color: const Color(0x80060E1A), blurRadius: 12 * u, offset: Offset(0, 6 * u))],
        ),
        child: MediaQuery.withNoTextScaling(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Replay do duelo', maxLines: 1, style: rubik(39.5 * u, p: FontWeight.w500, cor: const Color(0xFFE9BC4D))),
            SizedBox(height: 18 * u),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20 * u, vertical: 24 * u),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26 * u),
                border: Border.all(color: const Color(0xFF2C5A9F), width: 4 * u),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A508E), Color(0xFF274A8A)]),
              ),
              child: Column(children: [
                if (titulo.isNotEmpty) Text(titulo, style: rubik(52 * u, p: FontWeight.w700, cor: cor)),
                if (ativo.isNotEmpty) TextoLivre(ativo, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(35 * u, cor: _apagado)),
                SizedBox(height: 16 * u),
                Row(children: [
                  lado(nome, r['eu']),
                  Image.asset('assets/replay/xis.webp', width: 62 * u, filterQuality: FilterQuality.medium),
                  lado('Rival', r['adv']),
                ]),
              ]),
            ),
            SizedBox(height: 22 * u),
            SizedBox(width: 290 * u, height: 85 * u, child: BotaoTroca('ASSISTIR', key: Key('replay_ver_$id'), u: u, ocupado: ocupado, aoTocar: ocupado ? null : aoTocar)),
          ]),
        ),
      ),
    );
  }
}
