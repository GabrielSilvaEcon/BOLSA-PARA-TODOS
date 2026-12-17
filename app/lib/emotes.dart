import 'package:flutter/material.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'ds.dart';
import 'som.dart';

/// Os emotes do duelo online: GIFs animados do touro (os mesmos nomes do servidor, trader_online_dados.EMOTES).
/// O texto vai na leitura de tela; a figura já traz a palavra desenhada.
const emotesPartida = <String, String>{
  'boa': 'Boa!', 'kkk': 'KKK', 'hmm': 'Hmm...', 'serio': 'Sério?',
  'gg': 'GG', 'ez': 'EZ', 'bora': 'Bora!', 'calma': 'Calma',
  'lucro': 'Lucro!', 'to_the_moon': 'To the moon', 'surpresa': 'Surpresa', 'amor': 'Amei',
  'aff': 'Aff', 'shhh': 'Shhh', 'to_fora': 'Tô fora', 'proxima': 'Próxima',
};

String emoteGif(String e) => 'assets/emotes/$e.gif';

/// Frases rápidas: vão pelo mesmo caminho dos emotes (o servidor aceita estes nomes) e aparecem num balão de texto.
const frasesPartida = <String, String>{
  'f_sorte': 'Boa sorte!', 'f_trade': 'Bom trade!', 'f_stop': 'Stop!',
  'f_quase': 'Foi por pouco!', 'f_bomjogo': 'Bom jogo!', 'f_uau': 'Uau!',
};

/// Camada por cima da mesa: botão de emotes (abre a lista) e os balões que aparecem quando alguém manda um.
/// Os emotes chegam pela consulta da partida (a cada segundo): a tela chama [EmotesPartidaState.receber].
class EmotesPartida extends StatefulWidget {
  const EmotesPartida({super.key, required this.api, required this.base});
  final Api api;
  final String base; // /trade/salas/{id}

  @override
  State<EmotesPartida> createState() => EmotesPartidaState();
}

class EmotesPartidaState extends State<EmotesPartida> {
  int _visto = -1; // último seq já mostrado (o 1º lote só marca, para não repetir emotes antigos ao entrar)
  bool _aberto = false, _enviando = false;
  final _baloes = <_Balao>[];
  int _idBalao = 0;

  /// Abre/fecha a lista (chamado pelo botão de emotes da barra da mesa).
  void alternar() => setState(() => _aberto = !_aberto);

  void receber(List lista) {
    var maior = _visto;
    for (final x in lista) {
      if (x is! Map) continue;
      final seq = (x['seq'] as num?)?.toInt() ?? 0;
      if (seq <= _visto) continue;
      if (seq > maior) maior = seq;
      if (_visto >= 0 && x['voce'] != true) _mostrar('${x['e']}', false); // o meu já apareceu na hora em que mandei
    }
    if (_visto < 0) maior = lista.isEmpty ? 0 : maior;
    _visto = maior;
  }

  void _mostrar(String e, bool meu) {
    if ((!emotesPartida.containsKey(e) && !frasesPartida.containsKey(e)) || !mounted) return;
    final b = _Balao(++_idBalao, e, meu);
    setState(() => _baloes.add(b));
    if (!meu) Som.tocar('toque');
    Future.delayed(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _baloes.remove(b));
    });
  }

  Future<void> _enviar(String e) async {
    if (_enviando) return;
    setState(() {
      _aberto = false;
      _enviando = true;
    });
    _mostrar(e, true);
    try {
      await widget.api.post('${widget.base}/emote', {'emote': e});
    } catch (_) {
      // limite de 3 s ou rede: o balão já apareceu para mim; não insiste
    } finally {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _enviando = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      // balões: o do adversário no alto, o meu embaixo
      for (final b in _baloes)
        Positioned(
          left: 0,
          right: 0,
          top: b.meu ? null : 70,
          bottom: b.meu ? 150 : null,
          child: IgnorePointer(child: Center(child: _BalaoView(key: ValueKey(b.id), emote: b.e, meu: b.meu))),
        ),
      if (_aberto) Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => _aberto = false))),
      // botão (canto esquerdo, meio da tela) e a lista de emotes
      Positioned(
        left: Ds.e8,
        top: 0,
        bottom: 0,
        child: Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Offstage(                        // o botão agora fica na barra da mesa (meio); aqui só a lista
              child: Semantics(
              button: true,
              label: 'Emotes',
              child: Pressionavel(
                aoTocar: () => setState(() => _aberto = !_aberto),
                child: Opacity(
                  opacity: _enviando ? 0.45 : 0.9,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3E8BFF), Color(0xFF1B3FA8)]),
                      border: Border.all(color: const Color(0xCC9FD0FF), width: Ds.contorno),
                      boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 6, offset: Offset(0, 2))],
                    ),
                    child: const Text('😀', style: TextStyle(fontFamily: 'Baloo2', fontSize: 22)),
                  ),
                ),
              ),
            )),
            if (_aberto) ...[
              const SizedBox(width: Ds.e8),
              Container(
                width: 4 * 52 + 2 * Ds.e8 + 2 * Ds.contornoForte, // 4 emotes por linha
                padding: const EdgeInsets.all(Ds.e8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF21A2A6C), Color(0xF20A1238)]),
                  borderRadius: BorderRadius.circular(Ds.raioCard),
                  border: Border.all(color: const Color(0xCC5FA8FF), width: Ds.contornoForte),
                  boxShadow: const [BoxShadow(color: Color(0x882F8BFF), blurRadius: 14)],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // frases rápidas: duas colunas de pílulas
                  Wrap(spacing: 4, runSpacing: 4, children: [
                    for (final f in frasesPartida.entries)
                      Pressionavel(
                        key: Key('frase_${f.key}'),
                        aoTocar: () => _enviar(f.key),
                        child: Container(
                          width: (4 * 52 - 4) / 2,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2B4FB8),
                            borderRadius: BorderRadius.circular(Ds.raioPilula),
                            border: Border.all(color: const Color(0xFF9FD0FF), width: Ds.contorno),
                          ),
                          child: Text(f.value, style: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 12.5, color: Colors.white)),
                        ),
                      ),
                  ]),
                  const SizedBox(height: Ds.e8),
                  Wrap(children: [
                  for (final e in emotesPartida.entries)
                    Semantics(
                      button: true,
                      label: e.value,
                      child: Pressionavel(
                        aoTocar: () => _enviar(e.key),
                        child: SizedBox(
                          width: 52,
                          height: 52,
                          child: Padding(padding: const EdgeInsets.all(2), child: Image.asset(emoteGif(e.key), gaplessPlayback: true)),
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }
}

class _Balao {
  _Balao(this.id, this.e, this.meu);
  final int id;
  final String e;
  final bool meu;
}

/// Balão do emote: entra com um pulo, fica e some.
class _BalaoView extends StatelessWidget {
  const _BalaoView({super.key, required this.emote, required this.meu});
  final String emote;
  final bool meu;

  @override
  Widget build(BuildContext context) {
    final frase = frasesPartida[emote];
    final txt = frase ?? emotesPartida[emote]!;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 2500),
      builder: (_, t, c) {
        final entra = Curves.elasticOut.transform((t / 0.25).clamp(0.0, 1.0));
        final sai = t > 0.85 ? (1 - (t - 0.85) / 0.15) : 1.0;
        return Opacity(opacity: sai.clamp(0.0, 1.0), child: Transform.scale(scale: 0.4 + 0.6 * entra, child: c));
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(Ds.e8, Ds.e8, Ds.e16, Ds.e8),
        decoration: BoxDecoration(
          color: meu ? const Color(0xE61B3FA8) : const Color(0xE6A8321B),
          borderRadius: BorderRadius.circular(Ds.raioPilula),
          border: Border.all(color: Colors.white, width: Ds.contornoForte),
          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (frase != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Ds.e8, Ds.e4, 0, Ds.e4),
              child: Text(frase, key: const Key('balao_frase'), style: const TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w800, fontSize: 24, color: Colors.white, shadows: [Shadow(color: Color(0x99000000), offset: Offset(0, 2))])),
            )
          else
            Semantics(label: txt, child: Image.asset(emoteGif(emote), width: 96, height: 96, gaplessPlayback: true)),
          const SizedBox(width: Ds.e8),
          Text(meu ? 'Você' : 'Adversário', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xCCFFFFFF))),
        ]),
      ),
    );
  }
}
