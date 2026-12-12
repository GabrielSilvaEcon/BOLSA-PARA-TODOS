import 'package:audioplayers/audioplayers.dart';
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
  static Future<void> tocar(String nome, {String? canal}) async {
    if (!ligado.value) return;
    try {
      await somMisturado();
      final p = _players.putIfAbsent(canal ?? nome, () => AudioPlayer()..setReleaseMode(ReleaseMode.stop));
      await p.stop();
      await p.play(AssetSource('som/$nome.wav'), volume: 0.7, mode: PlayerMode.lowLatency);
    } catch (_) {}
  }
}

/// Trilha ambiente (assets/som/musica_ambiente.ogg, gerada por tools/som/gerar.py): toca em loop fora das partidas, com
/// entrada e saída suaves de volume. Para quando uma partida COMEÇA de fato (não no matchmaking) e volta ao sair dela.
/// Pausa quando o app vai para segundo plano. Nunca quebra o app: sem plugin (testes) ou sem áudio, fica muda.
class Musica with WidgetsBindingObserver {
  Musica._();
  static final _i = Musica._();
  static final ligada = ValueNotifier<bool>(true);
  static const _volume = 0.28;
  static AudioPlayer? _p;
  static int _partidas = 0; // partidas abertas agora (pode haver troca "jogar de novo")
  static bool _segundoPlano = false, _iniciada = false;
  static double _vol = 0;
  static int _geracao = 0; // cancela fades antigos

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

  /// A partida efetiva começou / terminou (a tela de busca de adversário NÃO chama isto).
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
    _segundoPlano = s != AppLifecycleState.resumed;
    _atualizar();
  }

  static bool get _deveTocar => _iniciada && ligada.value && _partidas == 0 && !_segundoPlano;

  static Future<void> _atualizar() async {
    final g = ++_geracao;
    try {
      if (_deveTocar) {
        if (_p == null) {
          await somMisturado();
          _p = AudioPlayer();
          await _p!.setReleaseMode(ReleaseMode.loop);
          await _p!.setVolume(0);
          await _p!.play(AssetSource('som/musica_ambiente.ogg'), volume: 0);
          _vol = 0;
        } else if (_p!.state != PlayerState.playing) {
          await _p!.resume(); // continua de onde parou (não reinicia a música)
        }
        await _fade(_volume, g, 1500);
      } else if (_p != null) {
        await _fade(0, g, 700);
        if (g == _geracao && !_deveTocar) await _p!.pause();
      }
    } catch (_) {}
  }

  static Future<void> _fade(double alvo, int g, int ms) async {
    const passos = 15;
    final ini = _vol;
    for (var k = 1; k <= passos; k++) {
      if (g != _geracao) return;
      _vol = ini + (alvo - ini) * k / passos;
      try {
        await _p?.setVolume(_vol);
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
    await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
  } catch (_) {}
}
