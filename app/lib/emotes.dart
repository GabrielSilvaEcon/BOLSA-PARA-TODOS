import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'mesa/mesa_nativa.dart' show avatarNaMesa;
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

/// Camada por cima da mesa com os balões de conversa que saem do avatar de quem mandou o emote. A lista para escolher abre em [lugar], que é o
/// espaço da boleta. Os emotes chegam pela consulta da partida (a cada segundo): a tela chama [EmotesPartidaState.receber].
class EmotesPartida extends StatefulWidget {
  const EmotesPartida({super.key, required this.api, required this.base, required this.lugar});
  final Api api;
  final String base; // /trade/salas/{id}
  final ValueNotifier<Widget?> lugar;

  @override
  State<EmotesPartida> createState() => EmotesPartidaState();
}

class EmotesPartidaState extends State<EmotesPartida> {
  int _visto = -1; // último seq já mostrado (o 1º lote só marca, para não repetir emotes antigos ao entrar)
  final _baloes = <_Balao>[];
  int _idBalao = 0;

  /// Mandou um: o servidor só aceita outro depois de 3 s.
  final _espera = ValueNotifier<bool>(false);
  Timer? _esperaT;

  @override
  void dispose() {
    _esperaT?.cancel();
    // a mesa ainda está na tela (fim da partida): fecha a lista depois deste quadro
    final lugar = widget.lugar;
    WidgetsBinding.instance.addPostFrameCallback((_) => lugar.value = null);
    super.dispose();
  }

  /// Abre/fecha a lista (chamado pelo botão de emotes da boleta).
  void alternar() {
    FocusManager.instance.primaryFocus?.unfocus(); // o teclado do valor não fica por cima da lista
    widget.lugar.value = widget.lugar.value != null ? null : PainelEmotes(espera: _espera, aoEscolher: _enviar, aoFechar: () => widget.lugar.value = null);
  }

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
    setState(() => _baloes
      ..removeWhere((x) => x.meu == meu) // uma fala por vez em cada lado
      ..add(b));
    if (!meu) Som.tocar('toque');
    Future.delayed(const Duration(milliseconds: 2900), () {
      if (mounted) setState(() => _baloes.remove(b));
    });
  }

  Future<void> _enviar(String e) async {
    if (_espera.value) return;
    widget.lugar.value = null;
    _espera.value = true;
    _esperaT = Timer(const Duration(seconds: 3), () => _espera.value = false);
    _mostrar(e, true);
    try {
      await widget.api.post('${widget.base}/emote', {'emote': e});
    } catch (_) {
      // limite de 3 s ou rede: o balão já apareceu para mim; não insiste
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(builder: (_, bc) {
          final w = bc.maxWidth;
          return Stack(children: [
            for (final b in _baloes)
              Positioned(
                key: ValueKey(b.id),
                left: b.meu ? 6 : null,
                right: b.meu ? null : 6,
                top: avatarNaMesa(w, meu: b.meu).base - 4,
                child: _BalaoView(emote: b.e, meu: b.meu, bico: w * .08 - 6, larg: math.min(230, w * .6)),
              ),
          ]);
        }),
      );
}

class _Balao {
  _Balao(this.id, this.e, this.meu);
  final int id;
  final String e;
  final bool meu;
}

/// A lista de emotes e frases, feita para caber exatamente no espaço da boleta.
class PainelEmotes extends StatefulWidget {
  const PainelEmotes({super.key, required this.espera, required this.aoEscolher, required this.aoFechar});
  final ValueNotifier<bool> espera;
  final void Function(String) aoEscolher;
  final VoidCallback aoFechar;

  @override
  State<PainelEmotes> createState() => _PainelEmotesState();
}

class _PainelEmotesState extends State<PainelEmotes> {
  bool _frases = false;

  Widget _aba(String t, bool frases) {
    final sel = _frases == frases;
    return Semantics(
      button: true,
      selected: sel,
      child: GestureDetector(
        key: Key(frases ? 'emotes_aba_frases' : 'emotes_aba_emotes'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _frases = frases),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: sel ? const Color(0xFFF2B84B) : Colors.transparent, width: 2.5))),
          child: Text(t, textScaler: TextScaler.noScaling, style: TextStyle(color: sel ? const Color(0xFFFFE2A0) : Colors.white60, fontWeight: FontWeight.w900, fontSize: 14)),
        ),
      ),
    );
  }

  Widget _emotes() => LayoutBuilder(builder: (_, bc) {
        final col = (bc.maxWidth / 58).floor().clamp(5, 12);
        return GridView.count(
          key: const Key('emotes_grade'),
          crossAxisCount: col,
          padding: const EdgeInsets.only(bottom: 6),
          children: [
            for (final e in emotesPartida.entries)
              Semantics(
                button: true,
                label: e.value,
                child: Pressionavel(
                  key: Key('emote_${e.key}'),
                  aoTocar: () => widget.aoEscolher(e.key),
                  child: Padding(padding: const EdgeInsets.all(3), child: Image.asset(emoteGif(e.key), gaplessPlayback: true)),
                ),
              ),
          ],
        );
      });

  Widget _listaFrases() => LayoutBuilder(
        builder: (_, bc) => SingleChildScrollView(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in frasesPartida.entries)
              Pressionavel(
                key: Key('frase_${f.key}'),
                aoTocar: () => widget.aoEscolher(f.key),
                child: Container(
                  width: (bc.maxWidth - 8) / 2,
                  height: 32,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(color: const Color(0xFF111A3C), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF3E5390))),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(f.value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14))),
                ),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        builder: (_, t, c) => ClipRect(child: FractionalTranslation(translation: Offset(0, 1 - t), child: c)),
        child: Container(
          key: const Key('emotes_painel'),
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
          // o mesmo fundo da boleta: parece que ela virou a lista
          decoration: const BoxDecoration(
            color: Color(0xFF16223F),
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            border: Border(top: BorderSide(color: Color(0xFF2B3C6B), width: 1.5)),
          ),
          child: Column(children: [
            Row(children: [
              _aba('EMOTES', false),
              _aba('FRASES', true),
              const Spacer(),
              Semantics(
                button: true,
                label: 'Voltar para a boleta',
                child: GestureDetector(
                  key: const Key('emotes_fechar'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.aoFechar,
                  child: const SizedBox(width: 44, height: 34, child: Icon(Icons.close_rounded, color: Colors.white70, size: 24)),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            Expanded(
              child: ValueListenableBuilder<bool>(
                valueListenable: widget.espera,
                builder: (_, esp, c) => AnimatedOpacity(opacity: esp ? .4 : 1, duration: const Duration(milliseconds: 150), child: c),
                child: _frases ? _listaFrases() : _emotes(),
              ),
            ),
          ]),
        ),
      );
}

/// O balão de conversa: nasce no bico, encostado no avatar de quem falou, cresce com um pulo, balança de leve e some.
class _BalaoView extends StatelessWidget {
  const _BalaoView({required this.emote, required this.meu, required this.bico, required this.larg});
  final String emote;
  final bool meu;

  /// Distância do bico até a borda do lado do avatar e a largura máxima do balão.
  final double bico, larg;

  @override
  Widget build(BuildContext context) {
    final frase = frasesPartida[emote];
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 2800),
      builder: (_, t, c) {
        final entra = Curves.elasticOut.transform((t / .24).clamp(0.0, 1.0));
        final sai = Curves.easeIn.transform(((t - .9) / .1).clamp(0.0, 1.0)); // volta para dentro do avatar
        final esc = math.max(0.0, entra * (1 - sai));
        return Opacity(
          opacity: (1 - sai).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: esc,
            alignment: meu ? const Alignment(-.7, -1) : const Alignment(.7, -1),
            child: c,
          ),
        );
      },
      child: CustomPaint(
        painter: _FormaBalao(meu: meu, bico: bico),
        child: Padding(
          padding: frase != null ? const EdgeInsets.fromLTRB(16, _FormaBalao.altBico + 9, 16, 11) : const EdgeInsets.fromLTRB(9, _FormaBalao.altBico + 7, 9, 8),
          child: frase != null
              ? ConstrainedBox(
                  constraints: BoxConstraints(minWidth: bico + 24, maxWidth: larg),
                  child: Text(frase, key: const Key('balao_frase'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, height: 1.15, color: Color(0xFF13203F))),
                )
              : Semantics(label: emotesPartida[emote], child: Image.asset(emoteGif(emote), width: 112, height: 112, gaplessPlayback: true)),
        ),
      ),
    );
  }
}

class _FormaBalao extends CustomPainter {
  const _FormaBalao({required this.meu, required this.bico});
  final bool meu;
  final double bico;
  static const altBico = 15.0;

  @override
  void paint(Canvas c, Size s) {
    final x = meu ? bico : s.width - bico, d = meu ? 1.0 : -1.0;
    final corpo = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(0, altBico, s.width, s.height), const Radius.circular(20)));
    // o bico sobe até o avatar, levemente inclinado
    final ponta = Path()
      ..moveTo(x + 1 * d, altBico + 6)
      ..quadraticBezierTo(x + 2 * d, altBico * .5, x - 1 * d, 0)
      ..quadraticBezierTo(x + 15 * d, altBico * .35, x + 24 * d, altBico + 6)
      ..close();
    final f = Path.combine(PathOperation.union, corpo, ponta);
    c.drawShadow(f, Colors.black, 7, false);
    c.drawPath(f, Paint()..color = const Color(0xFFF7F9FF));
    c.drawPath(
        f,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = meu ? const Color(0xFF3E8BFF) : const Color(0xFFFF4D6D));
  }

  @override
  bool shouldRepaint(_FormaBalao o) => o.meu != meu || o.bico != bico;
}
