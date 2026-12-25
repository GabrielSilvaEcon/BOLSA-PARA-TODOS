import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Efeitos sonoros curtos (gerados por tools/som/gerar.py). Nunca quebra o app: sem plugin (testes) ou sem áudio, fica mudo.
class Som {
  Som._();
  static final ligado = ValueNotifier<bool>(true);
  static final Map<String, AudioPlayer> _players = {};
  static bool _carregado = false;

  /// Lê a preferência salva (chamar uma vez ao abrir o app).
  static Future<void> iniciar() async {
    if (_carregado) return;
    _carregado = true;
    try {
      final sp = await SharedPreferences.getInstance();
      ligado.value = sp.getBool('som_ligado') ?? true;
    } catch (_) {}
  }

  static Future<void> definir(bool v) async {
    ligado.value = v;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('som_ligado', v);
    } catch (_) {}
  }

  /// Toca `assets/som/<nome>.wav`. Respeita o botão de som; falhas são engolidas.
  static Future<void> tocar(String nome, {String? canal, double volume = 0.7}) async {
    if (!ligado.value) return;
    try {
      await somMisturado();
      final p = _players.putIfAbsent(canal ?? nome, () => AudioPlayer()..setReleaseMode(ReleaseMode.stop));
      await p.stop();
      await p.play(AssetSource('som/$nome.wav'), volume: volume, mode: PlayerMode.lowLatency);
    } catch (_) {}
  }

  /// Corta um som comprido quando a pessoa sai da cena.
  static Future<void> parar(String canal) async {
    try {
      await _players[canal]?.stop();
    } catch (_) {}
  }

  /// Deixa sons já carregados (a primeira vez que um som toca no Android pode sair mudo enquanto ele carrega).
  static Future<void> preparar(List<String> nomes) async {
    for (final nome in nomes) {
      try {
        await somMisturado();
        final p = _players.putIfAbsent(nome, () => AudioPlayer()..setReleaseMode(ReleaseMode.stop));
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setSource(AssetSource('som/$nome.wav'));
      } catch (_) {}
    }
  }
}

/// Trilha sonora CONTÍNUA do jogo: a ambiente (assets/som/musica_ambiente.ogg) fora das partidas e a de batalha
/// (assets/som/musica_batalha.ogg, mais rápida) durante o Trade Game. Nunca para no meio: só troca de faixa com uma
/// passagem suave (uma sobe enquanto a outra desce). Só se cala se a pessoa desligar a música em Configurações ou se o
/// app for para segundo plano (fechado/minimizado). Nunca quebra o app: sem plugin (testes) ou sem áudio, fica muda.
class Musica with WidgetsBindingObserver {
  Musica._();
  static final _i = Musica._();
  static final ligada = ValueNotifier<bool>(true);
  static const _volAmb = 0.28, _volBat = 0.32;
  static final Map<String, AudioPlayer> _p = {};
  static final Map<String, double> _vol = {'ambiente': 0, 'batalha': 0};
  static int _partidas = 0; // partidas abertas agora (pode haver troca "jogar de novo")
  static bool _segundoPlano = false, _iniciada = false;
  static int _geracao = 0; // cancela passagens antigas

  /// Chamar uma vez ao entrar no ambiente principal do jogo.
  static Future<void> iniciar() async {
    if (_iniciada) return;
    _iniciada = true;
    try {
      final sp = await SharedPreferences.getInstance();
      ligada.value = sp.getBool('musica_ligada') ?? true;
    } catch (_) {}
    WidgetsBinding.instance.addObserver(_i);
    _atualizar();
  }

  static Future<void> definir(bool v) async {
    ligada.value = v;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('musica_ligada', v);
    } catch (_) {}
    _atualizar();
  }

  /// A partida efetiva começou / terminou (a tela de busca de adversário NÃO chama isto): troca para a trilha de batalha e volta.
  static void partidaComecou() {
    _partidas++;
    _atualizar();
  }

  static void partidaTerminou() {
    if (_partidas > 0) _partidas--;
    _atualizar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // "inactive" (aviso do sistema, barra de notificações, teclado, diálogo) NÃO cala a música: só sair do app de fato.
    final fora = s == AppLifecycleState.paused || s == AppLifecycleState.hidden || s == AppLifecycleState.detached;
    if (fora == _segundoPlano) return;
    _segundoPlano = fora;
    _atualizar();
  }

  static bool get _tocar => _iniciada && ligada.value && !_segundoPlano;
  static String get _faixa => _partidas > 0 ? 'batalha' : 'ambiente';

  static Future<AudioPlayer> _player(String f) async {
    final j = _p[f];
    if (j != null) return j;
    await somMisturado();
    final n = AudioPlayer();
    _p[f] = n;
    try {
      await n.setAudioContext(_contexto);           // não disputa o foco de áudio com os efeitos nem com a mesa
    } catch (_) {}
    await n.setReleaseMode(ReleaseMode.loop);
    await n.setVolume(0);
    await n.play(AssetSource('som/musica_$f.ogg'), volume: 0);
    return n;
  }

  static Future<void> _atualizar() async {
    final g = ++_geracao;
    try {
      if (!_tocar) {
        await Future.wait([for (final f in _p.keys) _fade(f, 0, g, 600)]);
        if (g == _geracao && !_tocar) {
          for (final x in _p.values) {
            await x.pause();
          }
        }
        return;
      }
      final atual = _faixa, outra = atual == 'batalha' ? 'ambiente' : 'batalha';
      final p = await _player(atual);
      if (p.state != PlayerState.playing) await p.resume(); // continua de onde parou (não reinicia)
      await Future.wait([
        _fade(atual, atual == 'batalha' ? _volBat : _volAmb, g, 1200),
        if (_p.containsKey(outra)) _fade(outra, 0, g, 1200),
      ]);
      if (g == _geracao && _p[outra] != null && _faixa != outra) await _p[outra]!.pause();
    } catch (_) {}
  }

  static Future<void> _fade(String f, double alvo, int g, int ms) async {
    const passos = 15;
    final ini = _vol[f] ?? 0;
    for (var k = 1; k <= passos; k++) {
      if (g != _geracao) return;
      _vol[f] = ini + (alvo - ini) * k / passos;
      try {
        await _p[f]?.setVolume(_vol[f]!);
      } catch (_) {}
      await Future<void>.delayed(Duration(milliseconds: ms ~/ passos));
    }
  }
}

/// Som de cada seção do menu de baixo (0 Batalha, 1 Negociar, 2 Aprender, 3 Ranking, 4 Loja).
/// Um único canal: um som novo corta o anterior (sem sobreposição).
void somDaSecao(int aba) {
  const sons = ['sec_batalha', 'sec_negociar', 'sec_aprender', 'sec_ranking', 'sec_loja', 'sec_ranking', 'sec_negociar'];
  if (aba >= 0 && aba < sons.length) Som.tocar(sons[aba], canal: 'secao');
}

/// Efeitos e música tocam juntos: sem isso, no Android cada efeito "pega o foco de áudio" e pausa a trilha sonora.
bool _misturado = false;
Future<void> somMisturado() async {
  if (_misturado) return;
  _misturado = true;
  try {
    await AudioPlayer.global.setAudioContext(_contexto);
  } catch (_) {}
}

final AudioContext _contexto = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();

/// Som de "clique" em QUALQUER coisa tocável do app (botões, cartões, itens de lista, abas...), para a pessoa saber que
/// o toque pegou. Fica por fora de todas as telas: num toque curto (sem arrastar), procura no ponto tocado algo que
/// responde a toque e, se achar, toca o som. Arrastar/rolar não faz barulho. A mesa (página web) tem o próprio som.
class ToqueComSom extends StatefulWidget {
  const ToqueComSom({super.key, required this.child});
  final Widget child;

  @override
  State<ToqueComSom> createState() => _ToqueComSomState();
}

class _ToqueComSomState extends State<ToqueComSom> {
  final Map<int, (Offset, int)> _ini = {};

  static bool tocavel(BuildContext ctx, Offset pos) {
    final r = HitTestResult();
    try {
      WidgetsBinding.instance.hitTestInView(r, pos, View.of(ctx).viewId);
    } catch (_) {
      return false;
    }
    for (final e in r.path) {
      final t = e.target;
      if (t is RenderSemanticsGestureHandler && t.onTap != null) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) {
          _ini[e.pointer] = (e.position, DateTime.now().millisecondsSinceEpoch);
          if (tocavel(context, e.position)) _onda(e.position);  // na hora do encostar: um anel de luz no ponto tocado
        },
        onPointerCancel: (e) => _ini.remove(e.pointer),
        onPointerUp: (e) {
          final i = _ini.remove(e.pointer);
          if (i == null) return;
          final (p0, t0) = i;
          if ((e.position - p0).distance > 18 || DateTime.now().millisecondsSinceEpoch - t0 > 700) return;
          if (tocavel(context, p0)) Som.tocar('toque', canal: 'toque');
        },
        child: Stack(children: [
          widget.child,
          for (final o in _ondas) Positioned(left: o.$1.dx - 36, top: o.$1.dy - 36, child: _Onda(key: o.$2)),
        ]),
      );

  final List<(Offset, Key)> _ondas = [];
  void _onda(Offset pos) {
    final box = context.findRenderObject() as RenderBox?;
    final local = box == null ? pos : box.globalToLocal(pos);
    final k = UniqueKey();
    setState(() => _ondas.add((local, k)));
    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (mounted) setState(() => _ondas.removeWhere((x) => x.$2 == k));
    });
  }
}

/// Anel que cresce e some (≈0,4 s): o sinal visual de "toquei aqui".
class _Onda extends StatelessWidget {
  const _Onda({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 400),
          builder: (_, v, __) => Opacity(
            opacity: (1 - v) * 0.85,
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              child: Container(
                width: 18 + 54 * v,
                height: 18 + 54 * v,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF9FD0FF), width: 2.5 * (1 - v) + 0.5),
                  color: const Color(0x339FD0FF),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Sequência de acertos (saídas no lucro na mesa, respostas certas no Aprender): o aviso e o som de cada nível (a partir de 2 seguidas; 5 ou mais usa o som mais alto). Abaixo de 2: nada.
(String, String)? avisoSequencia(int seguidos) {
  if (seguidos < 2) return null;
  final txt = switch (seguidos) { 2 => '🔥 2 acertos seguidos!', 3 => '🔥🔥 3 acertos seguidos!', 4 => '🔥🔥🔥 4 seguidos! Mão quente!', _ => '👑 $seguidos acertos seguidos! Imparável!' };
  return (txt, 'seq_${seguidos.clamp(2, 5)}');
}

