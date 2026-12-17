import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'mercado_treino.dart';
import 'passos.dart';

/// Progresso da Escola: guardado no aparelho (na hora) e na conta (`/escola`), para continuar de onde parou.
class ProgressoEscola {
  ProgressoEscola(this.api);
  final Api? api;

  String? modulo, passo;
  Set<String> concluido = {};
  bool pulou = false, jaJogou = false;
  int erros = 0;

  Future<void> carregar() async {
    try {
      final p = await SharedPreferences.getInstance();
      modulo = p.getString('escola_modulo');
      passo = p.getString('escola_passo');
      concluido = (p.getStringList('escola_concluido') ?? const []).toSet();
      pulou = p.getBool('escola_pulou') ?? false;
    } catch (_) {}
    try {
      final r = await api?.get('/escola');
      if (r != null) {
        concluido.addAll(((r['concluido'] as List?) ?? const []).map((e) => '$e'));
        modulo ??= r['modulo'] as String?;
        passo ??= r['passo'] as String?;
        pulou = pulou || r['pulou'] == true;
        jaJogou = r['ja_jogou'] == true;
        erros = (r['erros'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}
  }

  Future<void> salvar({String? modulo, String? passo, String? concluiu, bool? pulou, int? errosMais}) async {
    if (modulo != null) this.modulo = modulo;
    if (passo != null) this.passo = passo;
    if (concluiu != null) concluido.add(concluiu);
    if (pulou != null) this.pulou = pulou;
    if (errosMais != null) erros += errosMais;
    try {
      final p = await SharedPreferences.getInstance();
      if (this.modulo != null) await p.setString('escola_modulo', this.modulo!);
      if (this.passo != null) await p.setString('escola_passo', this.passo!);
      await p.setStringList('escola_concluido', concluido.toList());
      await p.setBool('escola_pulou', this.pulou);
    } catch (_) {}
    unawaited(api?.post('/escola', {
      'modulo': this.modulo,
      'passo': this.passo,
      'concluido': concluido.toList(),
      'pulou': this.pulou,
      'erros': erros,
    }).catchError((_) => <String, dynamic>{}));
  }
}

/// Condutor da partida guiada (módulos 2 e 3): qual passo está na tela, o que o conclui e quando o relógio anda.
/// Ouve o mercado de treino; percebe dificuldade (erros ou demora) e troca a explicação por uma mais simples.
class ControleEscola extends ChangeNotifier {
  ControleEscola(this.mercado, {this.passos = moduloPartida, this.progresso, this.foco, this.limiteDemora = const Duration(seconds: 20)}) {
    mercado.aoEvento = _evento;
    _entrar();
  }

  final MercadoTreino mercado;
  final List<PassoEscola> passos;
  final ProgressoEscola? progresso;
  final Duration limiteDemora;

  /// Veio do Mentor para treinar um ponto: os passos só de explicação antes dele são pulados (os de ação ficam, porque montam a operação).
  final String? foco;

  /// Este é o passo que o Mentor mandou treinar.
  bool get emFoco => foco != null && passo.id == foco;

  bool _pulaAteFoco(PassoEscola p) {
    if (foco == null) return false;
    final f = passos.indexWhere((x) => x.id == foco);
    return f > i && p.espera == null && p.velas == 0;
  }

  int i = 0;
  int _maisLonge = 0; // o passo mais adiante já alcançado (Voltar não desfaz o que foi feito no mercado)
  final Map<String, int> erros = {};
  final Set<String> _aconteceu = {};
  int _velasNoPasso = 0;
  int repeticao = 0; // muda a cada "Repetir": a camada refaz a animação
  bool terminou = false;
  Timer? _demora;
  bool _demorou = false;

  PassoEscola get passo => passos[i];

  /// Voltou para rever: o passo é só leitura (o que já foi feito no mercado continua feito).
  bool get revisao => i < _maisLonge;

  /// O jogador está com dificuldade neste passo (errou 2 vezes ou está demorando): mostra a dica e a mão maior.
  bool get dificuldade => (erros[passo.id] ?? 0) >= 2 || _demorou;

  String get texto => dificuldade && passo.dica != null ? '${passo.texto}\n\n💡 ${passo.dica}' : passo.texto;

  /// O passo deixa o relógio do treino andar?
  bool get _relogioLivre => passo.velas > 0 || (passo.solto && (passo.espera == 'saiu' || passo.espera == 'fim'));

  void _entrar() {
    _velasNoPasso = 0;
    _demorou = false;
    _demora?.cancel();
    final p = passo;
    if (!revisao && _pulaAteFoco(p)) {
      scheduleMicrotask(proximo);
      return;
    }
    mercado.rodando = !revisao && _relogioLivre && mercado.fase == 'replay';
    if (p.espera != null && !revisao) {
      _demora = Timer(limiteDemora, () {
        _demorou = true;
        notifyListeners();
      });
      // o que este passo espera já aconteceu (ex.: a partida acabou enquanto a operação fechava): segue
      if (_aconteceu.contains(p.espera) && (p.espera == 'fim' || p.espera == 'estrategia')) {
        scheduleMicrotask(proximo);
      }
    }
    progresso?.salvar(modulo: 'partida', passo: p.id);
    notifyListeners();
  }

  void _evento(String e, Map<String, dynamic> d) {
    _aconteceu.add(e);
    if (terminou) return;
    if (e == 'vela' && passo.velas > 0 && !revisao) {
      _velasNoPasso++;
      if (_velasNoPasso >= passo.velas) {
        proximo();
        return;
      }
    }
    if (e == 'fim') {
      // a partida acabou: o resultado explicado aparece (a tela da partida chama o fim do treino)
      terminou = true;
      mercado.rodando = false;
      _demora?.cancel();
      notifyListeners();
      return;
    }
    if (!revisao && passo.espera == e) {
      proximo();
      return;
    }
    notifyListeners();
  }

  /// A mesa recusou uma jogada (o tutorial conta como tentativa errada).
  void erro() {
    erros[passo.id] = (erros[passo.id] ?? 0) + 1;
    progresso?.salvar(errosMais: 1);
    notifyListeners();
  }

  void proximo() {
    if (i >= passos.length - 1) {
      notifyListeners();
      return;
    }
    i++;
    if (i > _maisLonge) _maisLonge = i;
    _entrar();
  }

  /// Continua de onde estava antes de voltar.
  void continuar() {
    i = _maisLonge;
    _entrar();
  }

  void voltar() {
    if (i == 0) return;
    i--;
    _entrar();
  }

  void repetir() {
    repeticao++;
    notifyListeners();
  }

  @override
  void dispose() {
    _demora?.cancel();
    mercado.aoEvento = null;
    super.dispose();
  }
}
